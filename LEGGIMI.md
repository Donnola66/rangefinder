# Rangefinder: fotocamera con look Leica, Fujifilm, Polaroid, pellicola e Hipsta

App iOS nativa (Swift, SwiftUI, AVFoundation, Core Image su Metal).
Il look viene applicato dal vivo nel mirino con la **stessa pipeline** usata per lo scatto a piena risoluzione: quello che vedi è quello che salvi.

## Installazione sul tuo iPhone

Requisiti: un Mac con **Xcode 16 o successivo**, un iPhone con **iOS 17 o successivo** e un Apple ID (va bene quello gratuito).

1. Decomprimi lo zip e apri `Rangefinder.xcodeproj`.
2. Seleziona il progetto **Rangefinder**, poi il target **Rangefinder** e la scheda **Signing & Capabilities**.
   - **Team**: scegli il tuo Apple ID (se non c'è: Xcode › Settings › Accounts › +).
   - **Bundle Identifier**: cambia `com.example.rangefinder` con un nome univoco, per esempio `com.dax.rangefinder`.
3. Collega l'iPhone con il cavo e selezionalo in alto come destinazione (non il simulatore: lì la fotocamera non c'è).
4. Sull'iPhone attiva **Impostazioni › Privacy e sicurezza › Modalità sviluppatore**. Il telefono si riavvia.
5. In Xcode premi **▶︎ Run** (⌘R).
6. Al primo avvio, se compare un messaggio sullo sviluppatore non attendibile, vai in **Impostazioni › Generali › VPN e gestione dispositivi** e autorizza il tuo profilo.

Con un Apple ID gratuito l'app resta firmata 7 giorni: dopo basta ripetere Run da Xcode. Con l'Apple Developer Program a pagamento la firma dura un anno.

Il target è già compilato con ottimizzazioni anche in Debug, così la generazione delle LUT e l'anteprima restano fluide.

### Se il progetto non si apre (Xcode più vecchio)
Crea in Xcode un nuovo progetto iOS › App (SwiftUI) chiamato `Rangefinder`, elimina i file `ContentView.swift` e `…App.swift` generati, trascina dentro le cartelle `App`, `Camera`, `Processing` e `UI` e il catalogo `Assets.xcassets`. Nelle Info del target aggiungi:
- `Privacy - Camera Usage Description`
- `Privacy - Photo Library Additions Usage Description`

Imposta poi il deployment target su iOS 17.

## Uso (come la Fotocamera di iOS)

| Gesto / controllo | Funzione |
|---|---|
| Tocco sul mirino | messa a fuoco ed esposizione sul punto |
| Trascinamento verticale dopo il tocco | compensazione dell'esposizione (icona del sole) |
| Pizzico | zoom continuo |
| Pulsanti .5 / 1× / 2 / 3 (o 5) | cambio obiettivo, come su iPhone |
| Scorrimento orizzontale sul mirino | categoria precedente o successiva |
| LEICA · FUJIFILM · POLAROID · PELLICOLA · HIPSTA | categorie dei look |
| Miniature | anteprima live di ogni look, aggiornata dalla fotocamera |
| ⚡︎ in alto a sinistra | flash: spento, automatico, acceso |
| 4:3 / 3:2 / 1:1 / 16:9 | formato (bloccato su 1:1 per Polaroid e Hipsta con cornice) |
| Icona dei cursori | intensità del look, grana, vignettatura |
| Ingranaggio | risoluzione (12, 24 o 48 MP secondo il modello), salvataggio dell'originale, griglia |

Le icone ruotano quando giri il telefono in orizzontale e la foto viene salvata con l'orientamento corretto.
Il risultato viene salvato in Foto in formato **HEIC Display P3** con i dati EXIF dello scatto. Se vuoi, l'app salva anche l'originale senza filtro.

## I look

- **Leica**: Standard, Vivid, Natural, Classic, Contemporary, Eternal, Chrome, Monochrom, Mono HC, Selenio, Seppia, Blu
- **Fujifilm**: Provia, Velvia, Astia, Classic Chrome, Classic Neg, Nostalgic Neg, Reala Ace, Pro Neg Hi e Std, Eterna, Bleach Bypass, Acros con filtri R, Ye e G, Monochrome, Sepia
- **Polaroid**: 600, SX-70, i-Type, B&W, Scaduta (con cornice istantanea)
- **Pellicola**: Portra 400, Gold 200, Ektar 100, Kodachrome, Ektachrome, 800T (con halation rossa), Tri-X 400, HP5
- **Hipsta**: sistema combinabile **obiettivo + pellicola + flash**, come Hipstamatic, con 13 obiettivi, 12 pellicole o cornici (35 mm con perforazioni, carta crema, istantanea, bordo nero irregolare, polvere, fughe di luce…) e 6 flash colorati

Sono emulazioni costruite a mano con curve, colore selettivo HSL, split toning, matrici di canale, grana, bloom, halation, aberrazione cromatica, sfocatura ai bordi e vignettatura. Non sono le ricette proprietarie di Leica, Fujifilm o Hipstamatic, che non sono pubbliche. Per questo i nomi del sistema Hipsta sono originali.

## Struttura del codice

```
Rangefinder/
├─ App/          RangefinderApp, CameraViewModel (stato, scatto, sviluppo, salvataggio)
├─ Camera/       CameraManager (AVFoundation), PreviewRenderer (mirino Metal)
├─ Processing/   ColorMath, ColorRecipe + LUTBuilder (LUT 3D 33³),
│                LookEngine (pipeline effetti), FrameRenderer (cornici),
│                LookCatalog (Leica/Fuji/Polaroid/Pellicola), HipstaKit
└─ UI/           CameraScreen, Components
```

### Aggiungere o ritoccare un look
Apri `Processing/LookCatalog.swift` e copia un blocco `look(...)`. I parametri principali sono:
- `color`: temperature, tint, saturation, vibrance, curve, redCurve, greenCurve, blueCurve, hsl (per banda di tinta), shadowTint e highlightTint (split toning), black e white (neri sbiaditi), monochrome (pesi R, G, B per il bianco e nero)
- `optics`: clarity, vignette, edgeBlur, chromatic, bloom, halation
- `texture`: grain, grainSize, grainColor, dust, lightLeak
- `frame` e `aspect`: cornice e formato forzato

Quando ricompili, il nuovo look compare subito con la sua miniatura live.
