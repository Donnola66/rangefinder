// Rangefinder – catalogo dei look e motore LUT 3D (porting del motore Swift)
// Emulazioni costruite a mano: non sono le ricette proprietarie dei marchi citati.

const S = (x, y) => [x, y];
const C = {
  neutralS: [S(0, 0), S(.25, .23), S(.5, .5), S(.75, .78), S(1, 1)],
  strongS: [S(0, 0), S(.2, .14), S(.5, .5), S(.8, .86), S(1, 1)],
  soft: [S(0, .015), S(.25, .25), S(.5, .5), S(.75, .755), S(1, .99)]
};
const BW = [.30, .59, .11];

function L(id, name, color, optics = {}, texture = {}, frame = 'none', aspect = null) {
  return { id, name, stack: { id, colors: [color], optics, texture, flash: null, frame, aspect } };
}

export const CATEGORIES = [
  { id: 'leica', title: 'LEICA' },
  { id: 'fuji', title: 'FUJIFILM' },
  { id: 'polaroid', title: 'POLAROID' },
  { id: 'film', title: 'PELLICOLA' },
  { id: 'hipsta', title: 'HIPSTA' }
];

export const LOOKS = {
  leica: [
    L('leica.standard', 'Standard', { temp: .04, sat: 1.04, curve: [S(0, 0), S(.2, .17), S(.5, .5), S(.8, .83), S(1, 1)], hsl: { red: [0, .05, 0], blue: [0, .05, 0] } }, { clarity: .35, vig: .12 }, { grain: .08, gsize: .8 }),
    L('leica.vivid', 'Vivid', { temp: .05, sat: 1.2, vib: .15, curve: C.strongS, hsl: { green: [-4, .1, 0], blue: [0, .15, 0] } }, { clarity: .4, vig: .15 }, { grain: .06 }),
    L('leica.natural', 'Natural', { sat: .96, curve: [S(0, .01), S(.25, .24), S(.5, .5), S(.75, .77), S(1, .99)] }, { clarity: .25, vig: .08 }),
    L('leica.classic', 'Classic', { temp: .07, sat: .82, curve: [S(0, .03), S(.25, .23), S(.5, .5), S(.75, .78), S(1, .97)], hsl: { red: [0, -.05, -.05], yellow: [0, -.1, 0], green: [-12, -.25, 0], blue: [-8, -.15, 0] }, sh: [200, .03], hi: [40, .04] }, { clarity: .3, vig: .18 }, { grain: .12 }),
    L('leica.contemporary', 'Contemporary', { temp: -.02, sat: .9, curve: [S(0, 0), S(.22, .19), S(.5, .5), S(.8, .83), S(1, .99)], hsl: { orange: [0, .05, 0], blue: [0, -.1, 0] }, sh: [190, .07], hi: [35, .05] }, { clarity: .4, vig: .15 }, { grain: .06 }),
    L('leica.eternal', 'Eternal', { temp: .02, sat: .72, curve: [S(0, .05), S(.2, .2), S(.5, .49), S(.8, .8), S(1, .95)], hsl: { red: [0, -.15, 0], orange: [0, .05, 0], green: [15, -.3, 0] }, sh: [185, .08], hi: [38, .06] }, { clarity: .2, vig: .2 }, { grain: .1 }),
    L('leica.chrome', 'Chrome', { sat: .92, curve: C.strongS, hsl: { red: [0, .1, -.1], green: [0, -.15, 0], blue: [-10, .1, -.15] } }, { clarity: .45, vig: .2 }, { grain: .1 }),
    L('leica.mono', 'Monochrom', { mono: BW, curve: [S(0, 0), S(.2, .16), S(.5, .5), S(.8, .84), S(1, 1)] }, { clarity: .45, vig: .15 }, { grain: .18, gsize: .9 }),
    L('leica.monohc', 'Mono HC', { mono: [.4, .5, .1], curve: [S(0, 0), S(.18, .08), S(.5, .5), S(.82, .93), S(1, 1)] }, { clarity: .55, vig: .25 }, { grain: .22 }),
    L('leica.selenium', 'Selenio', { mono: [.33, .56, .11], curve: C.neutralS, sh: [285, .05], hi: [30, .02], black: [.02, .015, .025] }, { clarity: .4, vig: .18 }, { grain: .15 }),
    L('leica.sepia', 'Seppia', { mono: BW, curve: C.soft, sh: [30, .1], hi: [42, .08], black: [.03, .03, .03], white: [.97, .97, .97] }, { clarity: .3, vig: .25 }, { grain: .15 }),
    L('leica.blue', 'Blu', { mono: BW, curve: C.neutralS, sh: [215, .1], hi: [200, .04] }, { clarity: .35, vig: .18 }, { grain: .12 })
  ],
  fuji: [
    L('fuji.provia', 'Provia', { sat: 1.06, curve: [S(0, 0), S(.25, .235), S(.5, .5), S(.75, .775), S(1, 1)], hsl: { blue: [0, .05, 0] } }, {}, { grain: .05 }),
    L('fuji.velvia', 'Velvia', { sat: 1.32, vib: .15, curve: [S(0, 0), S(.2, .15), S(.5, .5), S(.8, .86), S(1, 1)], hsl: { red: [0, .1, -.05], green: [-6, .2, 0], blue: [8, .25, -.1], magenta: [0, .2, 0] } }, { clarity: .2, vig: .05 }),
    L('fuji.astia', 'Astia', { temp: .02, sat: 1.08, curve: [S(0, .01), S(.25, .25), S(.5, .5), S(.75, .76), S(1, .99)], hsl: { orange: [0, -.05, .05], blue: [0, .1, 0] } }),
    L('fuji.cc', 'Classic Chrome', { temp: .01, sat: .78, curve: [S(0, 0), S(.18, .13), S(.5, .48), S(.8, .82), S(1, .98)], hsl: { red: [6, -.2, 0], orange: [0, -.1, 0], yellow: [-4, -.25, 0], green: [-14, -.35, 0], aqua: [0, -.2, 0], blue: [-12, -.25, -.1] }, sh: [200, .03] }, { vig: .1 }, { grain: .1 }),
    L('fuji.cn', 'Classic Neg', { sat: .85, curve: [S(0, .01), S(.2, .14), S(.5, .49), S(.8, .85), S(1, .97)], hsl: { red: [-8, 0, 0], orange: [-5, 0, 0], yellow: [-8, -.15, 0], green: [18, -.25, 0], blue: [0, -.1, 0] }, sh: [175, .07], hi: [30, .05], black: [.01, .02, .02] }, { vig: .08 }, { grain: .15, gcol: .2 }),
    L('fuji.nn', 'Nostalgic Neg', { temp: .06, curve: [S(0, .02), S(.25, .24), S(.5, .51), S(.75, .78), S(1, .98)], hsl: { red: [0, .1, 0], yellow: [0, .1, 0], blue: [0, -.1, 0] }, sh: [15, .03], hi: [40, .09] }, { vig: .1 }, { grain: .12 }),
    L('fuji.reala', 'Reala Ace', { sat: 1.04, curve: [S(0, 0), S(.25, .225), S(.5, .5), S(.75, .785), S(1, 1)], hsl: { green: [0, -.05, 0] } }),
    L('fuji.pronegHi', 'Pro Neg Hi', { sat: .95, curve: [S(0, 0), S(.25, .22), S(.5, .5), S(.75, .78), S(1, 1)], hsl: { orange: [0, -.03, .04] } }),
    L('fuji.pronegStd', 'Pro Neg Std', { sat: .9, curve: C.soft, hsl: { orange: [0, 0, .04] } }),
    L('fuji.eterna', 'Eterna', { sat: .65, curve: [S(0, .05), S(.25, .27), S(.5, .5), S(.75, .72), S(1, .93)], hsl: { orange: [0, .05, 0], green: [8, -.2, 0] }, sh: [190, .06] }, {}, { grain: .08 }),
    L('fuji.bleach', 'Bleach Bypass', { sat: .38, curve: [S(0, 0), S(.2, .12), S(.5, .5), S(.8, .88), S(1, 1)], sh: [200, .03] }, { clarity: .4, vig: .15 }, { grain: .12 }),
    L('fuji.acros', 'Acros', { mono: [.29, .61, .10], curve: [S(0, 0), S(.2, .155), S(.5, .5), S(.8, .85), S(1, 1)] }, { clarity: .3 }, { grain: .25, gsize: .9 }),
    L('fuji.acrosR', 'Acros+R', { mono: [.62, .33, .05], curve: [S(0, 0), S(.2, .15), S(.5, .5), S(.8, .86), S(1, 1)] }, { clarity: .3 }, { grain: .25, gsize: .9 }),
    L('fuji.acrosYe', 'Acros+Ye', { mono: [.42, .5, .08], curve: [S(0, 0), S(.2, .155), S(.5, .5), S(.8, .85), S(1, 1)] }, { clarity: .3 }, { grain: .25, gsize: .9 }),
    L('fuji.acrosG', 'Acros+G', { mono: [.22, .68, .10], curve: [S(0, 0), S(.2, .155), S(.5, .5), S(.8, .85), S(1, 1)] }, { clarity: .3 }, { grain: .25, gsize: .9 }),
    L('fuji.mono', 'Monochrome', { mono: BW, curve: C.neutralS }, {}, { grain: .1 }),
    L('fuji.sepia', 'Sepia', { mono: BW, curve: C.soft, sh: [32, .09], hi: [40, .07] }, {}, { grain: .1 })
  ],
  polaroid: [
    L('polaroid.600', '600', { temp: .08, tint: .04, sat: .88, curve: [S(0, .07), S(.25, .28), S(.5, .52), S(.75, .76), S(1, .94)], hsl: { red: [0, .05, 0], yellow: [0, .05, 0], green: [12, -.2, 0], blue: [-10, -.15, 0] }, sh: [200, .05], hi: [50, .08], black: [.06, .06, .09], white: [.97, .95, .88] }, { vig: .3, edge: .25, bloom: .25, hal: .05 }, { grain: .1, gcol: .3 }, 'polaroid', '1:1'),
    L('polaroid.sx70', 'SX-70', { temp: .14, sat: .75, curve: [S(0, .09), S(.25, .3), S(.5, .52), S(.75, .74), S(1, .92)], hsl: { green: [10, -.3, 0], blue: [0, -.25, 0] }, sh: [25, .07], hi: [45, .1], black: [.10, .07, .06], white: [.96, .92, .82] }, { vig: .35, edge: .45, bloom: .35 }, { grain: .12, gcol: .3 }, 'polaroid', '1:1'),
    L('polaroid.itype', 'i-Type', { temp: .05, curve: [S(0, .04), S(.25, .25), S(.5, .51), S(.75, .78), S(1, .97)], sh: [210, .04], hi: [45, .05], black: [.04, .04, .06] }, { vig: .2, bloom: .15 }, { grain: .08 }, 'polaroid', '1:1'),
    L('polaroid.bw', 'B&W', { mono: [.32, .58, .10], curve: [S(0, .06), S(.25, .27), S(.5, .52), S(.75, .77), S(1, .95)], sh: [220, .02], hi: [45, .03] }, { vig: .35, edge: .3, bloom: .15 }, { grain: .2 }, 'polaroid', '1:1'),
    L('polaroid.expired', 'Scaduta', { tint: .1, sat: .7, curve: [S(0, .1), S(.3, .32), S(.6, .6), S(1, .88)], rc: [S(0, .06), S(.5, .55), S(1, .98)], gc: [S(0, .05), S(.5, .5), S(1, .92)], bc: [S(0, .12), S(.5, .45), S(1, .85)], sh: [300, .06], hi: [55, .1] }, { vig: .45, edge: .3, bloom: .3 }, { grain: .25, gcol: .5, dust: .3, leak: { hue: 15, str: .5, corner: 'tr' } }, 'polaroid', '1:1')
  ],
  film: [
    L('film.portra400', 'Portra 400', { temp: .05, sat: .92, curve: [S(0, .02), S(.25, .245), S(.5, .51), S(.75, .77), S(1, .98)], hsl: { red: [0, -.08, 0], orange: [2, -.05, .05], green: [-6, -.15, 0], blue: [-6, -.1, 0] }, sh: [190, .03], hi: [40, .04] }, {}, { grain: .18, gcol: .2 }),
    L('film.gold200', 'Gold 200', { temp: .12, sat: 1.08, curve: [S(0, .02), S(.25, .24), S(.5, .51), S(.75, .79), S(1, .98)], hsl: { yellow: [-3, .15, 0] }, hi: [45, .07] }, { vig: .1 }, { grain: .18, gcol: .25 }),
    L('film.ektar', 'Ektar 100', { sat: 1.25, vib: .1, curve: C.neutralS, hsl: { red: [0, .15, 0], blue: [4, .2, 0] } }, {}, { grain: .06 }),
    L('film.kodachrome', 'Kodachrome', { sat: 1.15, curve: [S(0, 0), S(.2, .14), S(.5, .49), S(.8, .85), S(1, .99)], hsl: { red: [3, .15, -.08], yellow: [0, .2, 0], green: [-8, -.05, 0], blue: [-4, .1, -.12] }, sh: [220, .03] }, { vig: .12 }, { grain: .1 }),
    L('film.ektachrome', 'Ektachrome', { temp: -.04, sat: 1.12, curve: C.neutralS, hsl: { blue: [0, .2, 0] }, sh: [220, .03] }, {}, { grain: .05 }),
    L('film.cinestill', '800T', { temp: -.18, tint: .05, sat: .95, curve: [S(0, .02), S(.25, .23), S(.5, .5), S(.75, .79), S(1, .98)], sh: [195, .06] }, { hal: .7, bloom: .15 }, { grain: .25, gcol: .35 }),
    L('film.trix', 'Tri-X 400', { mono: BW, curve: [S(0, 0), S(.18, .11), S(.5, .5), S(.82, .89), S(1, 1)] }, { clarity: .3, vig: .15 }, { grain: .38, gsize: 1.3 }),
    L('film.hp5', 'HP5', { mono: [.32, .58, .10], curve: [S(0, .02), S(.25, .23), S(.5, .5), S(.75, .78), S(1, .99)] }, { vig: .1 }, { grain: .3, gsize: 1.2 })
  ]
};

// ---------- HIPSTA: obiettivo + pellicola + flash ----------

export const HIPSTA = {
  lenses: [
    { id: 'neutro', name: 'Neutro', color: {}, optics: {} },
    { id: 'aurelio', name: 'Aurelio', color: { temp: .15, sat: .85, curve: [S(0, .05), S(.5, .53), S(1, .96)], hi: [45, .08] }, optics: { vig: .35, edge: .3 } },
    { id: 'cobalto', name: 'Cobalto', color: { temp: -.2, sat: 1.1, curve: C.strongS, bc: [S(0, .08), S(1, 1)], sh: [220, .08] }, optics: { chroma: .004, vig: .3 } },
    { id: 'lomo', name: 'Lomo Rosso', color: { sat: 1.4, curve: [S(0, 0), S(.2, .13), S(.5, .5), S(.8, .88), S(1, 1)], rc: [S(0, 0), S(.5, .56), S(1, 1)] }, optics: { vig: .6, edge: .2 } },
    { id: 'ottone', name: 'Ottone', color: { temp: .2, tint: -.05, sat: .9, curve: [S(0, 0), S(.25, .22), S(.5, .5), S(.75, .79), S(1, 1)], sh: [30, .05], hi: [55, .1] }, optics: { vig: .4 } },
    { id: 'nebbia', name: 'Nebbia', color: { sat: .8, curve: [S(0, .12), S(.5, .55), S(1, .95)] }, optics: { bloom: .5, edge: .35, vig: .15 } },
    { id: 'plastica', name: 'Plastica', color: { sat: 1.15, curve: [S(0, 0), S(.25, .21), S(.5, .5), S(.75, .8), S(1, 1)] }, optics: { chroma: .008, edge: .8, vig: .55, bloom: .1 } },
    { id: 'kristall', name: 'Kristall', color: { temp: -.08, sat: 1.05, curve: [S(0, 0), S(.25, .22), S(.5, .5), S(.75, .79), S(1, 1)] }, optics: { clarity: .6, vig: .1 } },
    { id: 'meridiano', name: 'Meridiano', color: { temp: .25, sat: 1.1, curve: [S(0, .03), S(.5, .53), S(1, .98)], hi: [35, .1] }, optics: { bloom: .2, vig: .25 } },
    { id: 'notturno', name: 'Notturno', color: { exp: -.2, sat: .8, curve: [S(0, 0), S(.3, .2), S(.6, .58), S(1, .94)], sh: [195, .1] }, optics: { vig: .5 } },
    { id: 'cromo72', name: 'Cromo 72', color: { sat: 1.2, curve: C.strongS, rc: [S(0, 0), S(.25, .2), S(.75, .85), S(1, 1)], gc: [S(0, .05), S(.5, .55), S(1, .95)], bc: [S(0, .15), S(.5, .42), S(1, .8)] }, optics: { vig: .3 } },
    { id: 'ghiaccio', name: 'Ghiaccio', color: { temp: -.25, sat: .35, curve: [S(0, 0), S(.25, .21), S(.5, .5), S(.75, .8), S(1, 1)], sh: [210, .08] }, optics: { vig: .2 } },
    { id: 'ruggine', name: 'Ruggine', color: { temp: .1, sat: .6, curve: [S(0, .04), S(.5, .5), S(1, .93)], hsl: { orange: [0, .3, 0], green: [0, -.5, 0], blue: [0, -.6, 0] }, sh: [20, .05] }, optics: { vig: .3 } }
  ],
  films: [
    { id: 'nessuna', name: 'Nessuna', color: null, texture: {}, frame: 'none', square: false },
    { id: 'bianco', name: 'Bianco', color: null, texture: {}, frame: 'thinWhite', square: true },
    { id: 'istantanea', name: 'Istantanea', color: { sat: .95, black: [.04, .04, .04], white: [.97, .97, .97] }, texture: { grain: .1 }, frame: 'instant', square: true },
    { id: 'crema', name: 'Crema 69', color: { temp: .1, sat: .85, hi: [48, .06], black: [.06, .05, .03], white: [.97, .94, .86] }, texture: { grain: .12 }, frame: 'cream', square: true },
    { id: 'f35', name: '35 mm', color: null, texture: { grain: .15 }, frame: 'film35', square: true },
    { id: 'grana', name: 'Grana Grossa', color: { sat: .9 }, texture: { grain: .55, gsize: 1.6, dust: .5 }, frame: 'thickBlack', square: true },
    { id: 'fuga', name: 'Fuga di Luce', color: null, texture: { grain: .15, leak: { hue: 20, str: .6, corner: 'tr' } }, frame: 'thickBlack', square: true },
    { id: 'neropieno', name: 'Nero Pieno', color: { mono: [.35, .55, .10], curve: [S(0, 0), S(.2, .1), S(.5, .5), S(.8, .9), S(1, 1)] }, texture: { grain: .3 }, frame: 'thickBlack', square: true },
    { id: 'medio', name: 'Medio Formato', color: null, texture: { grain: .12 }, frame: 'rough', vig: .1, square: true },
    { id: 'polvere', name: 'Polvere', color: { black: [.05, .05, .05] }, texture: { grain: .25, dust: .6 }, frame: 'thinWhite', square: true },
    { id: 'ciano', name: 'Cianotipia', color: { mono: BW, curve: [S(0, .03), S(.5, .5), S(1, .97)], sh: [210, .15], hi: [200, .05] }, texture: { grain: .12 }, frame: 'cream', square: true },
    { id: 'seppia20', name: 'Seppia 1920', color: { mono: BW, curve: [S(0, .05), S(.5, .52), S(1, .93)], sh: [28, .12], hi: [42, .08] }, texture: { grain: .3, dust: .35 }, frame: 'rough', vig: .2, square: true }
  ],
  flashes: [
    { id: 'off', name: 'Nessuno', flash: null },
    { id: 'bianco', name: 'Bianco', flash: { color: [1, 1, 1], str: .35 } },
    { id: 'ambra', name: 'Ambra', flash: { color: [1, .7, .35], str: .45 } },
    { id: 'elettrico', name: 'Elettrico', flash: { color: [.35, .6, 1], str: .45 } },
    { id: 'rosa', name: 'Rosa', flash: { color: [1, .45, .7], str: .45 } },
    { id: 'acido', name: 'Acido', flash: { color: [.6, 1, .4], str: .4 } }
  ]
};

export function hipstaStack(lens, film, flash) {
  const colors = [lens.color];
  if (film.color) colors.push(film.color);
  const optics = { ...lens.optics, vig: (lens.optics.vig || 0) + (film.vig || 0) };
  return {
    id: `hipsta.${lens.id}.${film.id}.${flash.id}`,
    colorKey: `hipsta.${lens.id}.${film.id}`,
    colors, optics, texture: film.texture, flash: flash.flash,
    frame: film.frame, aspect: film.square ? '1:1' : null
  };
}

// ---------- Matematica del colore ----------

const LUMA = [.2126, .7152, .0722];
const clamp01 = x => x < 0 ? 0 : x > 1 ? 1 : x;
const s2l = c => c <= .04045 ? c / 12.92 : Math.pow((c + .055) / 1.055, 2.4);
const l2s = c => { c = Math.max(c, 0); return c <= .0031308 ? c * 12.92 : 1.055 * Math.pow(c, 1 / 2.4) - .055; };

export function hsv2rgb(h, s, v) {
  h = ((h % 360) + 360) % 360; s = clamp01(s); v = Math.max(v, 0);
  const c = v * s, x = c * (1 - Math.abs((h / 60) % 2 - 1)), m = v - c;
  const k = Math.floor(h / 60);
  const t = [[c, x, 0], [x, c, 0], [0, c, x], [0, x, c], [x, 0, c], [c, 0, x]][Math.min(k, 5)];
  return [t[0] + m, t[1] + m, t[2] + m];
}
function rgb2hsv(r, g, b) {
  const mx = Math.max(r, g, b), mn = Math.min(r, g, b), d = mx - mn;
  let h = 0;
  if (d > 1e-6) {
    if (mx === r) h = 60 * (((g - b) / d) % 6);
    else if (mx === g) h = 60 * ((b - r) / d + 2);
    else h = 60 * ((r - g) / d + 4);
  }
  if (h < 0) h += 360;
  return [h, mx > 1e-6 ? d / mx : 0, mx];
}
function hueVec(h) {
  const c = hsv2rgb(h, 1, 1), m = (c[0] + c[1] + c[2]) / 3;
  return [c[0] - m, c[1] - m, c[2] - m];
}

// Curva monotona Fritsch–Carlson
function curve(points) {
  if (!points || points.length < 2) return null;
  const p = [...points].sort((a, b) => a[0] - b[0]);
  const xs = p.map(q => q[0]), ys = p.map(q => q[1]), n = p.length;
  const d = [], m = new Array(n).fill(0);
  for (let i = 0; i < n - 1; i++) d.push((ys[i + 1] - ys[i]) / Math.max(xs[i + 1] - xs[i], 1e-6));
  m[0] = d[0]; m[n - 1] = d[n - 2];
  for (let i = 1; i < n - 1; i++) m[i] = d[i - 1] * d[i] <= 0 ? 0 : (d[i - 1] + d[i]) / 2;
  for (let i = 0; i < n - 1; i++) {
    if (d[i] === 0) { m[i] = 0; m[i + 1] = 0; continue; }
    const a = m[i] / d[i], b = m[i + 1] / d[i], s = a * a + b * b;
    if (s > 9) { const t = 3 / Math.sqrt(s); m[i] = t * a * d[i]; m[i + 1] = t * b * d[i]; }
  }
  return v => {
    if (v <= xs[0]) return ys[0];
    if (v >= xs[n - 1]) return ys[n - 1];
    let i = 0; while (i < n - 2 && v > xs[i + 1]) i++;
    const h = xs[i + 1] - xs[i], t = (v - xs[i]) / h, t2 = t * t, t3 = t2 * t;
    return (2 * t3 - 3 * t2 + 1) * ys[i] + (t3 - 2 * t2 + t) * h * m[i] + (-2 * t3 + 3 * t2) * ys[i + 1] + (t3 - t2) * h * m[i + 1];
  };
}

const BANDS = ['red', 'orange', 'yellow', 'green', 'aqua', 'blue', 'purple', 'magenta'];
const CENTERS = [0, 30, 60, 120, 180, 225, 270, 315];

function compile(r) {
  const t = r.temp || 0, ti = r.tint || 0;
  let g = [1 + .2 * t, 1 - .12 * ti, 1 - .2 * t];
  const gl = g[0] * LUMA[0] + g[1] * LUMA[1] + g[2] * LUMA[2];
  g = g.map(x => x / gl);
  const ex = Math.pow(2, r.exp || 0);
  let mono = null;
  if (r.mono) { const s = r.mono[0] + r.mono[1] + r.mono[2]; mono = r.mono.map(x => x / s); }
  const bands = BANDS.map(b => (r.hsl && r.hsl[b]) || [0, 0, 0]);
  const hasHSL = !!r.hsl;
  const sat = r.sat ?? 1, vib = r.vib || 0;
  const mc = curve(r.curve), rc = curve(r.rc), gc = curve(r.gc), bc = curve(r.bc);
  const sv = r.sh ? hueVec(r.sh[0]).map(x => x * r.sh[1] * 1.5) : [0, 0, 0];
  const hv = r.hi ? hueVec(r.hi[0]).map(x => x * r.hi[1] * 1.5) : [0, 0, 0];
  const split = !!(r.sh || r.hi);
  const bl = r.black || [0, 0, 0], wh = r.white || [1, 1, 1];

  return (R, G, B) => {
    let lr = s2l(R) * g[0] * ex, lg = s2l(G) * g[1] * ex, lb = s2l(B) * g[2] * ex;
    if (mono) { const y = mono[0] * lr + mono[1] * lg + mono[2] * lb; lr = lg = lb = y; }
    let r_ = clamp01(l2s(lr)), g_ = clamp01(l2s(lg)), b_ = clamp01(l2s(lb));
    if (!mono) {
      if (hasHSL) {
        const hsv = rgb2hsv(r_, g_, b_);
        if (hsv[1] >= 1e-4) {
          let tot = 0, dh = 0, ds = 0, dl = 0;
          for (let i = 0; i < 8; i++) {
            let d = Math.abs(hsv[0] - CENTERS[i]); if (d > 180) d = 360 - d;
            const w = Math.max(0, 1 - d / 60);
            if (w > 0) { tot += w; dh += w * bands[i][0]; ds += w * bands[i][1]; dl += w * bands[i][2]; }
          }
          if (tot > 0) {
            dh /= tot; ds /= tot; dl /= tot;
            const c = hsv2rgb(hsv[0] + dh, clamp01(hsv[1] * (1 + ds)), Math.max(0, hsv[2] * (1 + dl * hsv[1])));
            r_ = c[0]; g_ = c[1]; b_ = c[2];
          }
        }
      }
      if (sat !== 1 || vib !== 0) {
        const y = r_ * LUMA[0] + g_ * LUMA[1] + b_ * LUMA[2];
        const mx = Math.max(r_, g_, b_), mn = Math.min(r_, g_, b_);
        const s = mx > 1e-5 ? (mx - mn) / mx : 0;
        const f = Math.max(0, sat * (1 + vib * (1 - s)));
        r_ = clamp01(y + (r_ - y) * f); g_ = clamp01(y + (g_ - y) * f); b_ = clamp01(y + (b_ - y) * f);
      }
    }
    if (mc) { r_ = mc(r_); g_ = mc(g_); b_ = mc(b_); }
    if (rc) r_ = rc(r_);
    if (gc) g_ = gc(g_);
    if (bc) b_ = bc(b_);
    if (split) {
      const y = clamp01(r_ * LUMA[0] + g_ * LUMA[1] + b_ * LUMA[2]);
      const ws = (1 - y) * (1 - y), wh2 = y * y;
      r_ += sv[0] * ws + hv[0] * wh2; g_ += sv[1] * ws + hv[1] * wh2; b_ += sv[2] * ws + hv[2] * wh2;
    }
    r_ = bl[0] + clamp01(r_) * (wh[0] - bl[0]);
    g_ = bl[1] + clamp01(g_) * (wh[1] - bl[1]);
    b_ = bl[2] + clamp01(b_) * (wh[2] - bl[2]);
    return [clamp01(r_), clamp01(g_), clamp01(b_)];
  };
}

export const LUT_SIZE = 33;

/** LUT 3D 33³ RGBA float, R più veloce */
export function buildLUT(recipes) {
  const n = LUT_SIZE, fns = recipes.map(compile);
  const out = new Float32Array(n * n * n * 4);
  let i = 0;
  for (let b = 0; b < n; b++) for (let g = 0; g < n; g++) for (let r = 0; r < n; r++) {
    let c = [r / (n - 1), g / (n - 1), b / (n - 1)];
    for (const f of fns) c = f(c[0], c[1], c[2]);
    out[i++] = c[0]; out[i++] = c[1]; out[i++] = c[2]; out[i++] = 1;
  }
  return out;
}

// ---------- Cornici (misure relative al lato corto, come in FrameRenderer.swift) ----------

export function frameSpec(type, w, h) {
  const u = Math.min(w, h);
  const mat = (l, r, t, b, color, paper = 0, corner = 0, line = null) => ({ type, l: l * u, r: r * u, t: t * u, b: b * u, color, paper, corner: corner * u, line });
  switch (type) {
    case 'polaroid': return mat(.06, .06, .07, .30, [.95, .94, .91], .05, 0, [.80, .79, .76]);
    case 'instant': return mat(.05, .05, .05, .18, [.97, .97, .95], .03, 0, [.85, .85, .83]);
    case 'thinWhite': return mat(.035, .035, .035, .035, [1, 1, 1]);
    case 'cream': return mat(.05, .05, .05, .05, [.93, .89, .80], .07, .025);
    case 'thickBlack': return mat(.07, .07, .07, .07, [.03, .03, .03], 0, .008);
    case 'film35': return w >= h
      ? mat(.045, .045, .13, .13, [.04, .035, .03], 0, .012)
      : mat(.13, .13, .045, .045, [.04, .035, .03], 0, .012);
    case 'rough': return mat(.06, .06, .06, .06, [.02, .02, .02]);
    default: return { type: 'none', l: 0, r: 0, t: 0, b: 0, color: [0, 0, 0], paper: 0, corner: 0, line: null };
  }
}
