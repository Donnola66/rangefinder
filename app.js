import { CATEGORIES, LOOKS, HIPSTA, hipstaStack, buildLUT, LUT_SIZE, frameSpec, hsv2rgb } from './looks.js';

const $ = id => document.getElementById(id);
const video = $('video');
const canvas = $('view');

// ---------------- Stato (con memoria locale) ----------------
const saved = (() => { try { return JSON.parse(localStorage.getItem('rf.state') || '{}'); } catch { return {}; } })();
const state = Object.assign({
  cat: 'leica',
  sel: { leica: 'leica.standard', fuji: 'fuji.cc', polaroid: 'polaroid.600', film: 'film.portra400' },
  lens: 'aurelio', film: 'crema', flash: 'off', tab: 'lens',
  aspect: '4:3', adj: { intensity: 1, grain: 1, vignette: 1, ev: 0 },
  grid: false, autoSave: true, quality: 0.92, facing: 'environment'
}, saved);
const persist = () => { try { localStorage.setItem('rf.state', JSON.stringify(state)); } catch { } };

let zoom = 1;
let stream = null, track = null;
let lenses = [];          // {kind:'ultra'|'wide'|'tele'|'front', id}
let currentDevice = null; // deviceId attivo
let newFrame = false, dirty = true, running = false;
let orientation = 0;      // 0 verticale, 90 / -90 orizzontale, 180 capovolto
const photos = [];        // {url, file, saved}
let viewIndex = 0;

// ---------------- WebGL ----------------
const gl = canvas.getContext('webgl2', { antialias: false, premultipliedAlpha: false, alpha: false });

const VS = `#version 300 es
in vec2 a; void main(){ gl_Position = vec4(a, 0., 1.); }`;

const FS = `#version 300 es
precision highp float;
precision highp sampler3D;
uniform sampler2D uSrc; uniform sampler3D uLut;
uniform vec2 uOut; uniform vec4 uTotal, uContent, uCrop;
uniform float uMirror, uSrcShort, uFlipY, uLutAmt, uExposure;
uniform float uClarity, uVig, uEdge, uChroma, uBloom, uHal;
uniform vec3 uFlashC; uniform float uFlash;
uniform vec2 uLeakP; uniform vec3 uLeakC, uLeakC2; uniform float uLeak;
uniform float uGrain, uGrainSize, uGrainCol, uDust, uSeed;
uniform int uFrame; uniform vec3 uFrameC, uLineC; uniform float uCorner, uPaper, uLine;
out vec4 o;

float hash(vec2 p){ vec3 p3 = fract(vec3(p.xyx) * .1031); p3 += dot(p3, p3.yzx + 33.33); return fract((p3.x + p3.y) * p3.z); }
float vnoise(vec2 p){ vec2 i = floor(p), f = fract(p); f = f*f*(3.-2.*f);
  return mix(mix(hash(i), hash(i+vec2(1,0)), f.x), mix(hash(i+vec2(0,1)), hash(i+vec2(1,1)), f.x), f.y); }
vec3 s2l(vec3 c){ return mix(c/12.92, pow((c+.055)/1.055, vec3(2.4)), step(.04045, c)); }
vec3 l2s(vec3 c){ c = max(c, 0.); return mix(c*12.92, 1.055*pow(c, vec3(1./2.4))-.055, step(.0031308, c)); }
vec3 grade(vec3 c){ c = clamp(c, 0., 1.); return mix(c, texture(uLut, c*(32./33.) + .5/33.).rgb, uLutAmt); }
vec3 screen(vec3 a, vec3 b){ return 1. - (1.-a)*(1.-clamp(b, 0., 1.)); }
vec3 softlight(vec3 d, vec3 s){
  vec3 D = mix(sqrt(d), ((16.*d-12.)*d+4.)*d, step(d, vec3(.25)));
  return mix(d - (1.-2.*s)*d*(1.-d), d + (2.*s-1.)*(D-d), step(.5, s)); }
float sdRB(vec2 p, vec2 b, float r){ vec2 q = abs(p) - b + r; return length(max(q, 0.)) + min(max(q.x, q.y), 0.) - r; }
float lodFor(float frac){ return log2(max(1., uSrcShort*frac)); }

vec3 photo(vec2 q, vec2 qp, vec2 cs, float sh, float lg){
  vec2 uv = uCrop.xy + vec2(uMirror > .5 ? 1.-q.x : q.x, q.y) * uCrop.zw;
  vec3 c;
  if (uChroma > 0.) {
    vec2 c0 = uCrop.xy + uCrop.zw*.5, d = uv - c0;
    c = vec3(texture(uSrc, uv).r, texture(uSrc, c0 + d/(1.+uChroma*.5)).g, texture(uSrc, c0 + d/(1.+uChroma)).b);
  } else c = texture(uSrc, uv).rgb;
  if (uEdge > 0.) {
    float m = smoothstep(sh*.28, lg*.62, length(qp - cs*.5));
    c = mix(c, textureLod(uSrc, uv, m*lodFor(.012*uEdge*2.5)).rgb, m);
  }
  if (uClarity > 0.) { vec3 b = textureLod(uSrc, uv, lodFor(.012) + 1.).rgb; c = clamp(c + (c-b)*uClarity*.8, 0., 1.); }
  if (uExposure != 0.) c = l2s(s2l(c)*exp2(uExposure));
  c = grade(c);
  if (uBloom > 0.) c = screen(c, grade(textureLod(uSrc, uv, lodFor(.03)).rgb)*uBloom*.45);
  if (uHal > 0.) { vec3 hb = textureLod(uSrc, uv, lodFor(.02)).rgb; float h = smoothstep(.62, .95, dot(hb, vec3(.2126,.7152,.0722))); c = screen(c, vec3(1., .22, .08)*h*uHal); }
  if (uVig > 0.) { float dg = length(cs)*.5; c *= mix(1., 1.-uVig, smoothstep(dg*.45, dg*1.05, length(qp - cs*.5))); }
  if (uFlash > 0.) { float g = max(0., 1. - length(qp - vec2(cs.x*.5, cs.y*.45))/(lg*.75)); c = screen(c, uFlashC*uFlash*g); }
  if (uLeak > 0.) { float d = length(qp - uLeakP*cs); c = screen(c, uLeakC*max(0., 1.-d/(lg*.65))); c = screen(c, uLeakC2*max(0., 1.-d/(lg*.25))); }
  if (uGrain > 0.) {
    float px = max(1., sh/1400.*uGrainSize);
    vec2 gp = qp/px + uSeed*vec2(17.3, 31.7);
    vec3 n;
    if (px > 1.5) { n = vec3(vnoise(gp), vnoise(gp+71.), vnoise(gp+143.)); n = .5 + (n-.5)*1.7; }
    else { vec2 i = floor(gp); n = vec3(hash(i), hash(i+71.), hash(i+143.)); }
    vec3 ch = mix(vec3(n.x), n, uGrainCol);
    c = softlight(clamp(c, 0., 1.), clamp(.5 + (ch-.5)*min(uGrain, 1.2)*.7, 0., 1.));
  }
  if (uDust > 0.) {
    float cell = max(2., sh/320.);
    float h = hash(floor(qp/cell) + floor(uSeed*13.));
    if (h > .9985) { float d = length(fract(qp/cell) - .5); c = screen(c, vec3(uDust)*smoothstep(.45, .1, d)); }
  }
  return clamp(c, 0., 1.);
}

void main(){
  vec2 p = vec2(gl_FragCoord.x, uFlipY > .5 ? gl_FragCoord.y : uOut.y - gl_FragCoord.y);
  if (p.x < uTotal.x || p.y < uTotal.y || p.x > uTotal.x + uTotal.z || p.y > uTotal.y + uTotal.w) { o = vec4(0,0,0,1); return; }
  vec2 cs = uContent.zw; float sh = min(cs.x, cs.y), lg = max(cs.x, cs.y);
  vec2 qp = p - uContent.xy, q = qp/cs, ctr = uContent.xy + cs*.5;

  vec3 fc = uFrameC;
  if (uPaper > 0.) fc *= 1. - uPaper*hash(floor((p - uTotal.xy)/max(1., uTotal.z/900.)) + 7.);
  if (uFrame == 6) {
    bool land = cs.x >= cs.y;
    vec2 lp = p - uTotal.xy;
    float band = land ? uContent.y - uTotal.y : uContent.x - uTotal.x;
    float along = land ? lp.x : lp.y, across = land ? lp.y : lp.x, ext = land ? uTotal.w : uTotal.z;
    if (across < band || across > ext - band) {
      float ac = across < band ? band*.5 : ext - band*.5;
      float hl = band*.30, hs = band*.42, per = hl*1.85;
      float t = mod(along, per) - per*.5;
      vec2 hp = land ? vec2(t, across - ac) : vec2(across - ac, t);
      vec2 hb = land ? vec2(hl, hs)*.5 : vec2(hs, hl)*.5;
      fc = mix(vec3(.92, .90, .84), fc, smoothstep(-.75, .75, sdRB(hp, hb, hs*.18)));
    }
  }
  if (uLine > 0. && sdRB(p - ctr, cs*.5 + uLine, 0.) < 0.) fc = uLineC;

  float mask = uFrame == 0 ? 1. : 1. - smoothstep(-.75, .75, sdRB(p - ctr, cs*.5, uCorner));
  if (uFrame == 7) {
    vec2 dd = min(qp, cs - qp);
    float base = clamp((min(dd.x, dd.y) - sh*.012)/(sh*.016) + .5, 0., 1.);
    float v = base*.5 + .15 + vnoise(p/max(1., sh/260.))*.2;
    mask = clamp((v - .5)*12. + .5, 0., 1.);
  }
  if (mask <= 0.) { o = vec4(fc, 1.); return; }
  o = vec4(mix(fc, photo(q, qp, cs, sh, lg), mask), 1.);
}`;

function compileProgram() {
  const sh = (type, src) => {
    const s = gl.createShader(type); gl.shaderSource(s, src); gl.compileShader(s);
    if (!gl.getShaderParameter(s, gl.COMPILE_STATUS)) throw new Error(gl.getShaderInfoLog(s));
    return s;
  };
  const p = gl.createProgram();
  gl.attachShader(p, sh(gl.VERTEX_SHADER, VS));
  gl.attachShader(p, sh(gl.FRAGMENT_SHADER, FS));
  gl.bindAttribLocation(p, 0, 'a');
  gl.linkProgram(p);
  if (!gl.getProgramParameter(p, gl.LINK_STATUS)) throw new Error(gl.getProgramInfoLog(p));
  return p;
}

let prog, U = {}, srcTex, fbo;
const lutCache = new Map();
const FRAME_ID = { none: 0, polaroid: 1, instant: 2, thinWhite: 3, cream: 4, thickBlack: 5, film35: 6, rough: 7 };

function initGL() {
  prog = compileProgram();
  gl.useProgram(prog);
  const names = ['uSrc', 'uLut', 'uOut', 'uTotal', 'uContent', 'uCrop', 'uMirror', 'uSrcShort', 'uFlipY', 'uLutAmt', 'uExposure',
    'uClarity', 'uVig', 'uEdge', 'uChroma', 'uBloom', 'uHal', 'uFlashC', 'uFlash', 'uLeakP', 'uLeakC', 'uLeakC2', 'uLeak',
    'uGrain', 'uGrainSize', 'uGrainCol', 'uDust', 'uSeed', 'uFrame', 'uFrameC', 'uLineC', 'uCorner', 'uPaper', 'uLine'];
  for (const n of names) U[n] = gl.getUniformLocation(prog, n);
  const buf = gl.createBuffer();
  gl.bindBuffer(gl.ARRAY_BUFFER, buf);
  gl.bufferData(gl.ARRAY_BUFFER, new Float32Array([-1, -1, 3, -1, -1, 3]), gl.STATIC_DRAW);
  gl.enableVertexAttribArray(0);
  gl.vertexAttribPointer(0, 2, gl.FLOAT, false, 0, 0);
  srcTex = gl.createTexture();
  gl.activeTexture(gl.TEXTURE0);
  gl.bindTexture(gl.TEXTURE_2D, srcTex);
  gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MIN_FILTER, gl.LINEAR_MIPMAP_LINEAR);
  gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MAG_FILTER, gl.LINEAR);
  gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_S, gl.CLAMP_TO_EDGE);
  gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_T, gl.CLAMP_TO_EDGE);
  gl.uniform1i(U.uSrc, 0);
  gl.uniform1i(U.uLut, 1);
  fbo = gl.createFramebuffer();
}

function lutTexture(stack) {
  const key = stack.colorKey || stack.id;
  let t = lutCache.get(key);
  if (t) return t;
  const data = buildLUT(stack.colors);
  t = gl.createTexture();
  gl.activeTexture(gl.TEXTURE1);
  gl.bindTexture(gl.TEXTURE_3D, t);
  gl.texParameteri(gl.TEXTURE_3D, gl.TEXTURE_MIN_FILTER, gl.LINEAR);
  gl.texParameteri(gl.TEXTURE_3D, gl.TEXTURE_MAG_FILTER, gl.LINEAR);
  for (const w of [gl.TEXTURE_WRAP_S, gl.TEXTURE_WRAP_T, gl.TEXTURE_WRAP_R]) gl.texParameteri(gl.TEXTURE_3D, w, gl.CLAMP_TO_EDGE);
  gl.texImage3D(gl.TEXTURE_3D, 0, gl.RGBA16F, LUT_SIZE, LUT_SIZE, LUT_SIZE, 0, gl.RGBA, gl.FLOAT, data);
  gl.activeTexture(gl.TEXTURE0);
  lutCache.set(key, t);
  return t;
}

function uploadVideo() {
  if (video.readyState < 2 || !video.videoWidth) return false;
  gl.activeTexture(gl.TEXTURE0);
  gl.bindTexture(gl.TEXTURE_2D, srcTex);
  gl.pixelStorei(gl.UNPACK_FLIP_Y_WEBGL, false);
  gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGBA, gl.RGBA, gl.UNSIGNED_BYTE, video);
  gl.generateMipmap(gl.TEXTURE_2D);
  return true;
}

// ---------------- Geometria: ritaglio + cornice ----------------
const RATIO = { '4:3': 4 / 3, '3:2': 1.5, '1:1': 1, '16:9': 16 / 9 };

function geometry(vw, vh, aspect, z, frameType, box, toSource) {
  const r = RATIO[aspect] || 4 / 3;
  let cw = vw, ch = vh;
  if (vw >= vh) { if (vw / vh > r) cw = vh * r; else ch = vw / r; }
  else { if (vh / vw > r) ch = vw * r; else cw = vh / r; }
  cw /= z; ch /= z;
  const crop = [(vw - cw) / 2 / vw, (vh - ch) / 2 / vh, cw / vw, ch / vh];
  const f = frameSpec(frameType, cw, ch);
  const tw = cw + f.l + f.r, th = ch + f.t + f.b;
  let s, ow, oh;
  if (toSource) { s = Math.min(1, 4096 / Math.max(tw, th)); ow = Math.round(tw * s); oh = Math.round(th * s); }
  else { s = Math.min(box[0] / tw, box[1] / th); ow = box[0]; oh = box[1]; }
  const ox = (ow - tw * s) / 2, oy = (oh - th * s) / 2;
  return { crop, srcShort: Math.min(cw, ch), out: [ow, oh], s, f,
    total: [ox, oy, tw * s, th * s], content: [ox + f.l * s, oy + f.t * s, cw * s, ch * s] };
}

const LEAK_POS = { tl: [0, 0], tr: [1, 0], bl: [0, 1], br: [1, 1], left: [0, .4], right: [1, .6] };

function draw(target, g, stack, opts) {
  const [ow, oh] = g.out;
  gl.bindFramebuffer(gl.FRAMEBUFFER, target);
  gl.viewport(0, 0, ow, oh);
  gl.useProgram(prog);
  gl.activeTexture(gl.TEXTURE1);
  gl.bindTexture(gl.TEXTURE_3D, lutTexture(stack));
  gl.activeTexture(gl.TEXTURE0);
  gl.bindTexture(gl.TEXTURE_2D, srcTex);

  const o = stack.optics || {}, t = stack.texture || {}, f = g.f;
  const adj = opts.adj;
  gl.uniform2f(U.uOut, ow, oh);
  gl.uniform4f(U.uTotal, ...g.total);
  gl.uniform4f(U.uContent, ...g.content);
  gl.uniform4f(U.uCrop, ...g.crop);
  gl.uniform1f(U.uMirror, opts.mirror ? 1 : 0);
  gl.uniform1f(U.uSrcShort, g.srcShort);
  gl.uniform1f(U.uFlipY, opts.flipY ? 1 : 0);
  gl.uniform1f(U.uLutAmt, adj.intensity);
  gl.uniform1f(U.uExposure, adj.ev);
  gl.uniform1f(U.uClarity, o.clarity || 0);
  gl.uniform1f(U.uVig, (o.vig || 0) * adj.vignette);
  gl.uniform1f(U.uEdge, o.edge || 0);
  gl.uniform1f(U.uChroma, o.chroma || 0);
  gl.uniform1f(U.uBloom, o.bloom || 0);
  gl.uniform1f(U.uHal, o.hal || 0);
  const fl = stack.flash;
  gl.uniform3f(U.uFlashC, ...(fl ? fl.color : [0, 0, 0]));
  gl.uniform1f(U.uFlash, fl ? fl.str : 0);
  const lk = t.leak;
  if (lk) {
    const c1 = hsv2rgb(lk.hue, .85, 1).map(x => x * lk.str), c2 = hsv2rgb(lk.hue + 20, .5, 1).map(x => x * lk.str);
    gl.uniform2f(U.uLeakP, ...(LEAK_POS[lk.corner] || [1, 0]));
    gl.uniform3f(U.uLeakC, ...c1); gl.uniform3f(U.uLeakC2, ...c2); gl.uniform1f(U.uLeak, 1);
  } else gl.uniform1f(U.uLeak, 0);
  gl.uniform1f(U.uGrain, (t.grain || 0) * adj.grain);
  gl.uniform1f(U.uGrainSize, t.gsize || 1);
  gl.uniform1f(U.uGrainCol, t.gcol || 0);
  gl.uniform1f(U.uDust, adj.grain > 0 ? (t.dust || 0) : 0);
  gl.uniform1f(U.uSeed, opts.seed);
  gl.uniform1i(U.uFrame, FRAME_ID[f.type] || 0);
  gl.uniform3f(U.uFrameC, ...f.color);
  gl.uniform1f(U.uCorner, f.corner * g.s);
  gl.uniform1f(U.uPaper, f.paper || 0);
  if (f.line) {
    gl.uniform1f(U.uLine, Math.max(1, Math.min(g.content[2], g.content[3]) * .0015));
    gl.uniform3f(U.uLineC, ...f.line);
  } else gl.uniform1f(U.uLine, 0);
  gl.drawArrays(gl.TRIANGLES, 0, 3);
}

// ---------------- Look corrente ----------------
function currentStack() {
  if (state.cat === 'hipsta') {
    const l = HIPSTA.lenses.find(x => x.id === state.lens) || HIPSTA.lenses[0];
    const f = HIPSTA.films.find(x => x.id === state.film) || HIPSTA.films[0];
    const x = HIPSTA.flashes.find(x => x.id === state.flash) || HIPSTA.flashes[0];
    return hipstaStack(l, f, x);
  }
  const list = LOOKS[state.cat];
  return (list.find(l => l.id === state.sel[state.cat]) || list[0]).stack;
}
function currentTitle() {
  if (state.cat === 'hipsta') {
    const p = [HIPSTA.lenses.find(x => x.id === state.lens)?.name, HIPSTA.films.find(x => x.id === state.film)?.name];
    if (state.flash !== 'off') p.push(HIPSTA.flashes.find(x => x.id === state.flash)?.name);
    return p.filter(Boolean).join(' · ');
  }
  const cat = CATEGORIES.find(c => c.id === state.cat).title;
  const l = LOOKS[state.cat].find(l => l.id === state.sel[state.cat]) || LOOKS[state.cat][0];
  return `${cat} ${l.name}`;
}
const effectiveAspect = () => currentStack().aspect || state.aspect;
const isMirrored = () => state.facing === 'user';

// ---------------- Loop di anteprima ----------------
function loop() {
  requestAnimationFrame(loop);
  if (!running) return;
  const dpr = Math.min(window.devicePixelRatio || 1, 3);
  const w = Math.round(canvas.clientWidth * dpr), h = Math.round(canvas.clientHeight * dpr);
  if (!w || !h) return;
  if (canvas.width !== w || canvas.height !== h) { canvas.width = w; canvas.height = h; dirty = true; }
  if (newFrame) { if (uploadVideo()) dirty = true; newFrame = false; }
  if (!dirty || !video.videoWidth) return;
  dirty = false;
  const stack = currentStack();
  const g = geometry(video.videoWidth, video.videoHeight, effectiveAspect(), zoom, stack.frame, [w, h], false);
  draw(null, g, stack, { adj: state.adj, mirror: isMirrored(), flipY: false, seed: Math.random() * 100 });
}

function watchFrames() {
  if (video.requestVideoFrameCallback) {
    const cb = () => { newFrame = true; video.requestVideoFrameCallback(cb); };
    video.requestVideoFrameCallback(cb);
  } else {
    setInterval(() => { newFrame = true; }, 33);
  }
}

// ---------------- Miniature live ----------------
const THUMB = 112;
let thumbTex = null, lastThumbs = 0;
function ensureThumbTarget() {
  if (thumbTex) return;
  thumbTex = gl.createTexture();
  gl.bindTexture(gl.TEXTURE_2D, thumbTex);
  gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGBA, THUMB, THUMB, 0, gl.RGBA, gl.UNSIGNED_BYTE, null);
  gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MIN_FILTER, gl.LINEAR);
  gl.bindTexture(gl.TEXTURE_2D, srcTex);
}
function stripStacks() {
  if (state.cat !== 'hipsta') return LOOKS[state.cat].map(l => ({ id: l.id, stack: l.stack }));
  const lens = HIPSTA.lenses.find(x => x.id === state.lens) || HIPSTA.lenses[0];
  const film = HIPSTA.films.find(x => x.id === state.film) || HIPSTA.films[0];
  const none = HIPSTA.films[0], off = HIPSTA.flashes[0], neutral = HIPSTA.lenses[0];
  if (state.tab === 'lens') return HIPSTA.lenses.map(l => ({ id: 'L.' + l.id, stack: hipstaStack(l, none, off) }));
  if (state.tab === 'film') return HIPSTA.films.map(f => ({ id: 'F.' + f.id, stack: hipstaStack(neutral, f, off) }));
  return HIPSTA.flashes.map(x => ({ id: 'X.' + x.id, stack: hipstaStack(lens, film, x) }));
}
function renderThumbs(force) {
  const now = performance.now();
  if (!running || !video.videoWidth || (!force && now - lastThumbs < 2000)) return;
  lastThumbs = now;
  ensureThumbTarget();
  gl.bindFramebuffer(gl.FRAMEBUFFER, fbo);
  gl.framebufferTexture2D(gl.FRAMEBUFFER, gl.COLOR_ATTACHMENT0, gl.TEXTURE_2D, thumbTex, 0);
  const px = new Uint8Array(THUMB * THUMB * 4);
  const adj = { intensity: 1, grain: 0, vignette: 1, ev: state.adj.ev };
  for (const item of stripStacks()) {
    const el = document.querySelector(`.chip[data-id="${CSS.escape(item.id)}"] canvas`);
    if (!el) continue;
    const g = geometry(video.videoWidth, video.videoHeight, '1:1', 1, item.stack.frame, [THUMB, THUMB], false);
    draw(fbo, g, item.stack, { adj, mirror: isMirrored(), flipY: true, seed: 1 });
    gl.readPixels(0, 0, THUMB, THUMB, gl.RGBA, gl.UNSIGNED_BYTE, px);
    el.getContext('2d').putImageData(new ImageData(new Uint8ClampedArray(px), THUMB, THUMB), 0, 0);
  }
  gl.bindFramebuffer(gl.FRAMEBUFFER, null);
  dirty = true;
}
setInterval(() => renderThumbs(false), 500);

// ---------------- Fotocamera ----------------
function classify(label) {
  const s = label || '';
  if (/front|anterior|frontal|avant|vorder|truedepth/i.test(s)) return 'front';
  if (/ultra/i.test(s)) return 'ultra';
  if (/tele/i.test(s)) return 'tele';
  if (/dual|doppi|triple|tripl|dop/i.test(s)) return 'virtual';
  return 'wide';
}

async function startCamera(deviceId) {
  if (stream) stream.getTracks().forEach(t => t.stop());
  const res = { width: { ideal: 3840 }, height: { ideal: 2880 } };
  const video_c = deviceId ? { deviceId: { exact: deviceId }, ...res } : { facingMode: state.facing, ...res };
  try {
    stream = await navigator.mediaDevices.getUserMedia({ audio: false, video: video_c });
  } catch (e) {
    stream = await navigator.mediaDevices.getUserMedia({ audio: false, video: deviceId ? { deviceId: { exact: deviceId } } : { facingMode: state.facing } });
  }
  video.srcObject = stream;
  await video.play().catch(() => { });
  track = stream.getVideoTracks()[0];
  const set = track.getSettings ? track.getSettings() : {};
  currentDevice = set.deviceId || deviceId || null;
  if (set.facingMode) state.facing = set.facingMode === 'user' ? 'user' : 'environment';
  else if (classify(track.label) === 'front') state.facing = 'user';

  if (!lenses.length) {
    const devs = (await navigator.mediaDevices.enumerateDevices()).filter(d => d.kind === 'videoinput');
    lenses = devs.map(d => ({ id: d.deviceId, kind: classify(d.label) }));
    // Preferisci l'obiettivo grandangolare fisico invece della fotocamera virtuale
    const wide = lenses.find(l => l.kind === 'wide');
    if (!deviceId && state.facing === 'environment' && wide && wide.id !== currentDevice && classify(track.label) === 'virtual') {
      return startCamera(wide.id);
    }
  }
  const caps = track.getCapabilities ? track.getCapabilities() : {};
  $('bTorch').hidden = !caps.torch;
  $('sRes').textContent = `${video.videoWidth || set.width || '?'} × ${video.videoHeight || set.height || '?'}`;
  buildZoom();
  dirty = true;
  setTimeout(() => renderThumbs(true), 400);
}

function lensOf(kind) { return lenses.find(l => l.kind === kind); }
function buildZoom() {
  const z = $('zoom');
  const pills = [];
  if (state.facing === 'environment') {
    const ultra = lensOf('ultra'), wide = lensOf('wide') || lensOf('virtual'), tele = lensOf('tele');
    if (ultra) pills.push({ label: '.5', dev: ultra.id, zoom: 1 });
    pills.push({ label: '1', dev: wide ? wide.id : currentDevice, zoom: 1 });
    pills.push({ label: '2', dev: wide ? wide.id : currentDevice, zoom: 2 });
    if (tele) pills.push({ label: 'T', dev: tele.id, zoom: 1 });
  }
  z.style.display = pills.length > 1 ? 'flex' : 'none';
  const active = pills.filter(p => p.dev === currentDevice && zoom >= p.zoom - .01).pop() || pills.find(p => p.dev === currentDevice);
  z.innerHTML = pills.map((p, i) => {
    const on = p === active;
    const txt = on ? (p.zoom === 1 && zoom < 1.05 ? p.label : (zoom * (p.label === '.5' ? .5 : 1)).toFixed(1).replace(/\.0$/, '').replace(/^0/, '')) + '×' : p.label;
    return `<button data-i="${i}" class="${on ? 'on' : ''}"><span class="rot">${txt}</span></button>`;
  }).join('');
  z.querySelectorAll('button').forEach(b => b.onclick = async () => {
    const p = pills[+b.dataset.i];
    haptic();
    zoom = p.zoom;
    if (p.dev && p.dev !== currentDevice) await startCamera(p.dev);
    buildZoom(); applyRotation(); dirty = true;
  });
  applyRotation();
}

// ---------------- Scatto ----------------
let captureTex = null;
function capture() {
  if (!running || !video.videoWidth) return;
  haptic();
  uploadVideo();
  const stack = currentStack();
  const g = geometry(video.videoWidth, video.videoHeight, effectiveAspect(), zoom, stack.frame, null, true);
  const [w, h] = g.out;
  if (!captureTex) captureTex = gl.createTexture();
  gl.bindTexture(gl.TEXTURE_2D, captureTex);
  gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGBA, w, h, 0, gl.RGBA, gl.UNSIGNED_BYTE, null);
  gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MIN_FILTER, gl.LINEAR);
  gl.bindTexture(gl.TEXTURE_2D, srcTex);
  gl.bindFramebuffer(gl.FRAMEBUFFER, fbo);
  gl.framebufferTexture2D(gl.FRAMEBUFFER, gl.COLOR_ATTACHMENT0, gl.TEXTURE_2D, captureTex, 0);
  draw(fbo, g, stack, { adj: state.adj, mirror: isMirrored(), flipY: true, seed: Math.random() * 100 });
  const px = new Uint8ClampedArray(w * h * 4);
  gl.readPixels(0, 0, w, h, gl.RGBA, gl.UNSIGNED_BYTE, px);
  gl.bindFramebuffer(gl.FRAMEBUFFER, null);

  const c = document.createElement('canvas');
  c.width = w; c.height = h;
  c.getContext('2d').putImageData(new ImageData(px, w, h), 0, 0);
  let out = c;
  if (orientation === 90 || orientation === -90 || orientation === 180) {
    out = document.createElement('canvas');
    const quarter = orientation !== 180;
    out.width = quarter ? h : w; out.height = quarter ? w : h;
    const x = out.getContext('2d');
    x.translate(out.width / 2, out.height / 2);
    x.rotate(-orientation * Math.PI / 180);
    x.drawImage(c, -w / 2, -h / 2);
  }
  const dataURL = out.toDataURL('image/jpeg', state.quality);
  const bin = atob(dataURL.split(',')[1]);
  const bytes = new Uint8Array(bin.length);
  for (let i = 0; i < bin.length; i++) bytes[i] = bin.charCodeAt(i);
  const stamp = new Date();
  const name = `Rangefinder_${stamp.getFullYear()}${String(stamp.getMonth() + 1).padStart(2, '0')}${String(stamp.getDate()).padStart(2, '0')}_${String(stamp.getHours()).padStart(2, '0')}${String(stamp.getMinutes()).padStart(2, '0')}${String(stamp.getSeconds()).padStart(2, '0')}.jpg`;
  const file = new File([bytes], name, { type: 'image/jpeg' });
  const photo = { url: URL.createObjectURL(file), file, saved: false };
  photos.push(photo);
  viewIndex = photos.length - 1;
  $('thumbImg').src = photo.url;
  $('bThumb').classList.add('has');
  updateBadge();
  blink();
  dirty = true;
  if (state.autoSave) share(photo);
}

async function share(photo) {
  try {
    if (navigator.canShare && navigator.canShare({ files: [photo.file] })) {
      await navigator.share({ files: [photo.file] });
      photo.saved = true;
      updateBadge();
    } else {
      openViewer();
      toast('Tieni premuta la foto e scegli “Aggiungi a Foto”');
    }
  } catch (e) {
    if (e && e.name !== 'AbortError') toast('Condivisione non disponibile: tieni premuta la foto');
  }
}

function updateBadge() {
  const n = photos.filter(p => !p.saved).length;
  const b = $('badge');
  b.textContent = n; b.classList.toggle('on', n > 0);
}

// ---------------- UI ----------------
function haptic() { try { navigator.vibrate && navigator.vibrate(8); } catch { } }
function blink() {
  const b = $('blink'); b.classList.add('on');
  setTimeout(() => b.classList.remove('on'), 70);
}
let toastT;
function toast(msg) {
  const t = $('toast'); t.textContent = msg; t.classList.add('on');
  clearTimeout(toastT); toastT = setTimeout(() => t.classList.remove('on'), 2600);
}

function renderCats() {
  const nav = $('cats');
  nav.innerHTML = CATEGORIES.map(c => `<button data-c="${c.id}" class="${c.id === state.cat ? 'on' : ''}">${c.title}</button>`).join('');
  nav.querySelectorAll('button').forEach(b => b.onclick = () => setCategory(b.dataset.c));
  requestAnimationFrame(() => nav.querySelector('.on')?.scrollIntoView({ inline: 'center', block: 'nearest', behavior: 'smooth' }));
}
function setCategory(c) {
  if (c === state.cat) return;
  state.cat = c; persist(); haptic();
  renderCats(); renderStrip(); refreshTop(); dirty = true;
  setTimeout(() => renderThumbs(true), 30);
}

function stripItems() {
  if (state.cat !== 'hipsta') return LOOKS[state.cat].map(l => ({ id: l.id, name: l.name }));
  if (state.tab === 'lens') return HIPSTA.lenses.map(l => ({ id: 'L.' + l.id, name: l.name }));
  if (state.tab === 'film') return HIPSTA.films.map(f => ({ id: 'F.' + f.id, name: f.name }));
  return HIPSTA.flashes.map(x => ({ id: 'X.' + x.id, name: x.name }));
}
function selectedId() {
  if (state.cat !== 'hipsta') return state.sel[state.cat];
  return state.tab === 'lens' ? 'L.' + state.lens : state.tab === 'film' ? 'F.' + state.film : 'X.' + state.flash;
}
function renderStrip() {
  $('tabs').classList.toggle('on', state.cat === 'hipsta');
  document.querySelectorAll('#tabs button').forEach(b => b.classList.toggle('on', b.dataset.tab === state.tab));
  const sel = selectedId();
  const strip = $('strip');
  strip.innerHTML = stripItems().map(it =>
    `<button class="chip${it.id === sel ? ' on' : ''}" data-id="${it.id}"><canvas class="rot" width="${THUMB}" height="${THUMB}"></canvas><b>${it.name}</b></button>`).join('');
  strip.querySelectorAll('.chip').forEach(ch => ch.onclick = () => selectItem(ch.dataset.id));
  requestAnimationFrame(() => strip.querySelector('.on')?.scrollIntoView({ inline: 'center', block: 'nearest' }));
  applyRotation();
}
function selectItem(id) {
  haptic();
  if (state.cat === 'hipsta') {
    const raw = id.slice(2);
    if (state.tab === 'lens') state.lens = raw; else if (state.tab === 'film') state.film = raw; else state.flash = raw;
  } else state.sel[state.cat] = id;
  persist();
  document.querySelectorAll('.chip').forEach(c => c.classList.toggle('on', c.dataset.id === id));
  document.querySelector('.chip.on')?.scrollIntoView({ inline: 'center', block: 'nearest', behavior: 'smooth' });
  refreshTop(); dirty = true;
  if (state.cat === 'hipsta') setTimeout(() => renderThumbs(true), 30);
}

function refreshTop() {
  $('title').textContent = currentTitle().toUpperCase();
  const forced = currentStack().aspect;
  const b = $('bAspect');
  b.textContent = forced || state.aspect;
  b.disabled = !!forced;
}

function applyRotation() {
  document.querySelectorAll('.rot').forEach(el => { el.style.transform = `rotate(${orientation}deg)`; });
}

// Orientamento dal giroscopio (serve per salvare dritte le foto fatte in orizzontale)
function onMotion(e) {
  const a = e.accelerationIncludingGravity;
  if (!a || a.x == null) return;
  let o = orientation;
  if (Math.abs(a.y) > Math.abs(a.x) + 2) o = a.y < 0 ? 0 : 180;
  else if (Math.abs(a.x) > Math.abs(a.y) + 2) o = a.x < 0 ? 90 : -90;
  // Su Android il segno degli assi è invertito
  if (/Android/i.test(navigator.userAgent) && o !== orientation) o = o === 0 ? 180 : o === 180 ? 0 : -o;
  if (o !== orientation) { orientation = o; applyRotation(); }
}

// Gesti sul mirino: verticale = esposizione, orizzontale = categoria, pizzico = zoom
function setupGestures() {
  const st = $('stage');
  const pts = new Map();
  let start = null, pinch0 = 0, zoom0 = 1, mode = null, evTimer;
  st.addEventListener('pointerdown', e => {
    if (e.target.closest('#zoom,#adj')) return;
    pts.set(e.pointerId, [e.clientX, e.clientY]);
    st.setPointerCapture(e.pointerId);
    if (pts.size === 1) { start = { x: e.clientX, y: e.clientY, ev: state.adj.ev }; mode = null; }
    if (pts.size === 2) { const [a, b] = [...pts.values()]; pinch0 = Math.hypot(a[0] - b[0], a[1] - b[1]); zoom0 = zoom; mode = 'pinch'; }
  });
  st.addEventListener('pointermove', e => {
    if (!pts.has(e.pointerId)) return;
    pts.set(e.pointerId, [e.clientX, e.clientY]);
    if (mode === 'pinch' && pts.size === 2) {
      const [a, b] = [...pts.values()];
      zoom = Math.max(1, Math.min(8, zoom0 * Math.hypot(a[0] - b[0], a[1] - b[1]) / pinch0));
      buildZoom(); dirty = true; return;
    }
    if (!start || pts.size !== 1) return;
    const dx = e.clientX - start.x, dy = e.clientY - start.y;
    if (!mode && Math.hypot(dx, dy) > 12) mode = Math.abs(dy) > Math.abs(dx) ? 'ev' : 'swipe';
    if (mode === 'ev') {
      state.adj.ev = Math.max(-2, Math.min(2, start.ev - dy / 120));
      syncAdj(); $('ev').classList.add('on'); dirty = true;
      clearTimeout(evTimer); evTimer = setTimeout(() => $('ev').classList.remove('on'), 1500);
    }
  });
  const end = e => {
    if (!pts.has(e.pointerId)) return;
    pts.delete(e.pointerId);
    if (mode === 'swipe' && start && pts.size === 0) {
      const dx = e.clientX - start.x;
      if (Math.abs(dx) > 60) {
        const i = CATEGORIES.findIndex(c => c.id === state.cat) + (dx < 0 ? 1 : -1);
        if (CATEGORIES[i]) setCategory(CATEGORIES[i].id);
      }
    }
    if (mode === 'ev') persist();
    if (pts.size === 0) { start = null; mode = null; }
  };
  st.addEventListener('pointerup', end);
  st.addEventListener('pointercancel', end);
}

function syncAdj() {
  const a = state.adj;
  $('aInt').value = Math.round(a.intensity * 100); $('oInt').textContent = Math.round(a.intensity * 100);
  $('aGrain').value = Math.round(a.grain * 100); $('oGrain').textContent = Math.round(a.grain * 100);
  $('aVig').value = Math.round(a.vignette * 100); $('oVig').textContent = Math.round(a.vignette * 100);
  $('aEv').value = Math.round(a.ev * 10); $('oEv').textContent = (a.ev >= 0 ? '+' : '') + a.ev.toFixed(1);
  $('evv').textContent = (a.ev >= 0 ? '+' : '') + a.ev.toFixed(1);
}

function setupUI() {
  renderCats(); renderStrip(); refreshTop(); syncAdj();
  $('grid').classList.toggle('on', state.grid);

  document.querySelectorAll('#tabs button').forEach(b => b.onclick = () => {
    state.tab = b.dataset.tab; persist(); renderStrip(); setTimeout(() => renderThumbs(true), 30);
  });
  $('bAspect').onclick = () => {
    const order = ['4:3', '3:2', '1:1', '16:9'];
    state.aspect = order[(order.indexOf(state.aspect) + 1) % order.length];
    persist(); refreshTop(); dirty = true;
  };
  $('bAdj').onclick = () => { $('adj').classList.toggle('on'); $('bAdj').classList.toggle('on'); };
  const bind = (id, key, div) => $(id).oninput = e => { state.adj[key] = +e.target.value / div; syncAdj(); dirty = true; persist(); };
  bind('aInt', 'intensity', 100); bind('aGrain', 'grain', 100); bind('aVig', 'vignette', 100); bind('aEv', 'ev', 10);
  $('aReset').onclick = () => { state.adj = { intensity: 1, grain: 1, vignette: 1, ev: 0 }; syncAdj(); persist(); dirty = true; };

  $('bTorch').onclick = async () => {
    const on = !$('bTorch').classList.contains('on');
    try { await track.applyConstraints({ advanced: [{ torch: on }] }); $('bTorch').classList.toggle('on', on); }
    catch { toast('Luce non disponibile'); }
  };
  $('shutter').onclick = capture;
  $('bFlip').onclick = async () => {
    haptic();
    state.facing = state.facing === 'user' ? 'environment' : 'user';
    zoom = 1; persist();
    const target = state.facing === 'user' ? lensOf('front') : (lensOf('wide') || lensOf('virtual'));
    await startCamera(target ? target.id : null);
  };
  $('bThumb').onclick = () => { if (photos.length) openViewer(); };

  // Visualizzatore
  $('vClose').onclick = () => $('viewer').classList.remove('on');
  $('vSave').onclick = () => share(photos[viewIndex]);
  $('vPrev').onclick = () => { if (viewIndex > 0) { viewIndex--; showPhoto(); } };
  $('vNext').onclick = () => { if (viewIndex < photos.length - 1) { viewIndex++; showPhoto(); } };
  $('vDel').onclick = () => {
    const p = photos.splice(viewIndex, 1)[0]; if (p) URL.revokeObjectURL(p.url);
    updateBadge();
    if (!photos.length) { $('viewer').classList.remove('on'); $('bThumb').classList.remove('has'); return; }
    viewIndex = Math.min(viewIndex, photos.length - 1); showPhoto();
    $('thumbImg').src = photos[photos.length - 1].url;
  };

  // Impostazioni
  $('bSet').onclick = () => $('settings').classList.add('on');
  $('sClose').onclick = () => $('settings').classList.remove('on');
  $('sAuto').checked = state.autoSave;
  $('sAuto').onchange = e => { state.autoSave = e.target.checked; persist(); };
  $('sGrid').checked = state.grid;
  $('sGrid').onchange = e => { state.grid = e.target.checked; $('grid').classList.toggle('on', state.grid); persist(); };
  $('sQ').value = String(state.quality);
  $('sQ').onchange = e => { state.quality = +e.target.value; persist(); };

  setupGestures();
  window.addEventListener('resize', () => { dirty = true; });
  document.addEventListener('visibilitychange', () => {
    if (document.hidden) { if (stream) stream.getTracks().forEach(t => t.stop()); stream = null; }
    else if (running) startCamera(currentDevice).catch(() => startCamera(null));
  });
}
function openViewer() { viewIndex = photos.length - 1; showPhoto(); $('viewer').classList.add('on'); }
function showPhoto() {
  const p = photos[viewIndex]; if (!p) return;
  $('vPic').src = p.url;
  $('vCount').textContent = `${viewIndex + 1} di ${photos.length}${p.saved ? ' · salvata' : ''}`;
}

// ---------------- Avvio ----------------
async function boot() {
  const standalone = window.navigator.standalone || matchMedia('(display-mode: standalone)').matches;
  const ios = /iPhone|iPad|iPod/.test(navigator.userAgent);
  if (ios && !standalone) $('install').classList.add('on');
  if (!gl) { $('go').textContent = 'WebGL2 non disponibile'; $('go').disabled = true; return; }
  try { initGL(); } catch (e) { console.error(e); $('go').textContent = 'Errore grafico'; return; }
  setupUI();
  watchFrames();
  requestAnimationFrame(loop);
  if ('serviceWorker' in navigator && location.protocol === 'https:') navigator.serviceWorker.register('sw.js').catch(() => { });

  $('go').onclick = async () => {
    try {
      if (window.DeviceMotionEvent && typeof DeviceMotionEvent.requestPermission === 'function') {
        DeviceMotionEvent.requestPermission().then(r => { if (r === 'granted') addEventListener('devicemotion', onMotion); }).catch(() => { });
      } else addEventListener('devicemotion', onMotion);
      await startCamera(null);
      running = true;
      $('start').classList.add('off');
      // Prepara in anticipo le LUT della categoria corrente
      setTimeout(() => { for (const it of stripStacks()) lutTexture(it.stack); }, 50);
    } catch (e) {
      console.error(e);
      toast('Accesso alla fotocamera negato: abilitalo in Impostazioni › Safari › Fotocamera');
    }
  };
}
boot();
