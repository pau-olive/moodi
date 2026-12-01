# Música incluida en moodi

Las pistas de esta carpeta son la **canción predeterminada** de una historia
(cuando el usuario no elige ninguna, sale una de estas al azar) y el contenido
de la pestaña **"De moodi"** del selector de música. Ver
`app/lib/core/pixabay.dart` (`kPistasMoodi`, `pistaPorDefecto`).

## Licencia

**Todas son CC0 1.0 (dominio público).** Eso significa: uso comercial
permitido, obra derivada permitida y **atribución NO obligatoria**. Aun así se
apunta aquí la procedencia, porque saber de dónde salió cada fichero es lo que
permite volver a comprobarlo dentro de dos años.

Texto completo de la licencia: https://creativecommons.org/publicdomain/zero/1.0/

## Por qué no son de Pixabay Music

El encargo pedía vendorizar pistas de Pixabay Music. No se ha podido: la web y
la API de Pixabay responden **403** a las peticiones hechas desde el servidor
(sin navegador y sin clave de API dada de alta), así que no había forma de
descargar los ficheros ni de comprobar la licencia de cada uno.

En su lugar se han sacado de **Openverse** (el buscador de obra abierta de
WordPress) filtrando por `license=cc0`, que indexa el catálogo de **Freesound**.
La condición del encargo —licencia de uso comercial y sin atribución
obligatoria— se cumple igual, y de hecho CC0 es más permisiva que la licencia
propia de Pixabay. Openverse es además el catálogo que usa el buscador de la
app cuando no hay clave de Pixabay configurada (ver `core/pixabay.dart`), así
que las pistas incluidas y las que se buscan vienen del mismo sitio.

## Por qué ya no son cinco

Al principio había 5 pistas y con 5 la pestaña "De moodi" se agotaba a la
primera: sonaba siempre lo mismo y la canción por defecto se repetía cada dos
historias. Ahora hay **46**, repartidas por estilo, porque cada estilo alimenta
una parte distinta del selector y lo que se buscaba era **variedad percibida**,
no cantidad.

El reparto actual es: `chill` 8, `electronica` 13, `pop` 5, `urbano` 7,
`cine` 6 y `fiesta` 7. No está clavado a partes iguales y no pasa nada: manda
lo que el catálogo CC0 da de sí. De música electrónica y de loops de hip hop
hay muchísimo en Freesound; de pop cantado y de salsa o reggaeton, casi nada,
y antes que rellenar con cosas que no son lo que dicen ser se ha preferido
dejar el grupo más corto.

**Ningún autor aporta más de tres pistas.** Freesound tiene packs enormes de un
mismo usuario, y sin ese tope media pestaña acababa sonando igual aunque
hubiera cuarenta ficheros: el problema original no era el número, era la
repetición.

## Cómo se consiguen

Con `tools/musica-assets.py`, que hace todo el trabajo y es reejecutable:
busca en Openverse por estilo, filtra, descarga del CDN de Freesound y
**valida** cada mp3 (que empiece por cabecera mp3 de verdad y no sea un HTML de
error, y que la duración salga de recorrer las tramas, no de estimarla).

    python3 tools/musica-assets.py                  # todo
    python3 tools/musica-assets.py --estilo fiesta  # rellenar solo un grupo
    python3 tools/musica-assets.py --seco           # qué cogería, sin bajar nada

Ese script es también donde están escritas las reglas de descarte —palabras de
veto, duración mínima, peso máximo, tope por autor y la lista de pistas
rechazadas una a una—, así que cualquier ajuste de criterio se hace ahí y no a
mano.

La tabla de abajo **no es decorativa**: el script la lee para saber qué está ya
vendorizado y no volver a bajarlo, y para contar cuántas pistas lleva cada
autor. Si se añade una pista a mano, hay que apuntarla aquí.

## Las pistas

Ordenadas por estilo. Todos los ficheros son las previsualizaciones en mp3 de
128 kbps que sirve el CDN de Freesound, sin recodificar: entre 10 y 61
segundos cada una, ~29 MB en total.

### chill

| Fichero | Título original | Autor | Licencia | Origen |
|---|---|---|---|---|
| `moodi-lofi-melody.mp3` | Chill Lofi Melody Loop 95 BPM | holizna | CC0 1.0 | https://freesound.org/people/holizna/sounds/629147 |
| `moodi-lofi-organo.mp3` | Lofi Jazz Organ Loop 95 BPM | holizna | CC0 1.0 | https://freesound.org/people/holizna/sounds/629154 |
| `moodi-guitarra-lofi.mp3` | Lofi Guitar Loop EM 119 BPM | holizna | CC0 1.0 | https://freesound.org/people/holizna/sounds/629150 |
| `moodi-piano-ambiente.mp3` | Hakren - Jazzy Ambient Piano Mansion (Erokia Remix 1) | Erokia | CC0 1.0 | https://freesound.org/people/Erokia/sounds/414813 |
| `moodi-lofi-space-electric.mp3` | Space Electric Guitar Riff, Chill | f-r-a-g-i-l-e | CC0 1.0 | https://freesound.org/people/f-r-a-g-i-l-e/sounds/496743 |
| `moodi-piano-ambient-piano.mp3` | ambient piano loop 85bpm | deleted_user_11009121 | CC0 1.0 | https://freesound.org/people/deleted_user_11009121/sounds/506692 |
| `moodi-ambiente-synth-lead.mp3` | Synth Lead | EX-AN | CC0 1.0 | https://freesound.org/people/EX-AN/sounds/561505 |
| `moodi-ambiente-atmosphere-trance.mp3` | Atmosphere Trance (Naden style music) | Johnnie_Holiday | CC0 1.0 | https://freesound.org/people/Johnnie_Holiday/sounds/590140 |

### electronica

| Fichero | Título original | Autor | Licencia | Origen |
|---|---|---|---|---|
| `moodi-electro-pop.mp3` | electro-pop 01 loop | frankum | CC0 1.0 | https://freesound.org/people/frankum/sounds/208520 |
| `moodi-house-electro-base.mp3` | Electro base x1 | frankum | CC0 1.0 | https://freesound.org/people/frankum/sounds/337309 |
| `moodi-house-electrohouse-cheesy.mp3` | ElectroHouse Cheesy | RutgerMuller | CC0 1.0 | https://freesound.org/people/RutgerMuller/sounds/51278 |
| `moodi-house-deep-chords.mp3` | deep chords 120 | LogicMoon | CC0 1.0 | https://freesound.org/people/LogicMoon/sounds/175378 |
| `moodi-house-find-me.mp3` | Find Me In The Sky Synth Loop | Stereo Surgeon | CC0 1.0 | https://freesound.org/people/Stereo%20Surgeon/sounds/261321 |
| `moodi-house-house-bassline.mp3` | House Beat Sample with Bassline | Teacoma | CC0 1.0 | https://freesound.org/people/Teacoma/sounds/350334 |
| `moodi-house-modern-day.mp3` | Modern day House/Pop Sound | jlitt77 | CC0 1.0 | https://freesound.org/people/jlitt77/sounds/353414 |
| `moodi-techno-dub-techno.mp3` | Dub Techno Loop | The-Sacha-Rush | CC0 1.0 | https://freesound.org/people/The-Sacha-Rush/sounds/462918 |
| `moodi-techno-techno.mp3` | Sample techno loop | mariakova | CC0 1.0 | https://freesound.org/people/mariakova/sounds/488830 |
| `moodi-techno-brutal-dell.mp3` | Brutal Dell Hard Techno Loop | gis_sweden | CC0 1.0 | https://freesound.org/people/gis_sweden/sounds/564397 |
| `moodi-techno-happy-techno.mp3` | Happy techno loop | szegvari | CC0 1.0 | https://freesound.org/people/szegvari/sounds/517893 |
| `moodi-synth-synthwave.mp3` | Synthwave | Wax_vibe | CC0 1.0 | https://freesound.org/people/Wax_vibe/sounds/550337 |
| `moodi-synth-analog-bass.mp3` | Analog bass melody | Johnnie_Holiday | CC0 1.0 | https://freesound.org/people/Johnnie_Holiday/sounds/683848 |

### pop

| Fichero | Título original | Autor | Licencia | Origen |
|---|---|---|---|---|
| `moodi-guitarra-lofi-acoustic.mp3` | LoFi Acoustic Guitar Loop 97bpm | Dpath | CC0 1.0 | https://freesound.org/people/Dpath/sounds/704681 |
| `moodi-pop-dream-pop.mp3` | Dream Pop SoulGaze Chord Progression | Dpath | CC0 1.0 | https://freesound.org/people/Dpath/sounds/704695 |
| `moodi-pop-carnivals-tuned.mp3` | Carnivals Tuned Barbershop Style Vox 112 bpm | espae | CC0 1.0 | https://freesound.org/people/espae/sounds/703657 |
| `moodi-indie-mx-guitar.mp3` | MX Guitar | GrowingUp | CC0 1.0 | https://freesound.org/people/GrowingUp/sounds/350223 |
| `moodi-indie-vocalchior-guitar.mp3` | Vocal Choir Guitar | GrowingUp | CC0 1.0 | https://freesound.org/people/GrowingUp/sounds/350036 |

### urbano

| Fichero | Título original | Autor | Licencia | Origen |
|---|---|---|---|---|
| `moodi-hiphop-hip-hop.mp3` | Hip Hop Beats Loop 110 BPM - DJ RDS | finetune_music_studios | CC0 1.0 | https://freesound.org/people/finetune_music_studios/sounds/641196 |
| `moodi-hiphop-nigh-detroit.mp3` | Nigh in Detroit 2 | knarmahfox | CC0 1.0 | https://freesound.org/people/knarmahfox/sounds/100769 |
| `moodi-trap-simple-trap.mp3` | simple trap beat with deep bass | nesmartu | CC0 1.0 | https://freesound.org/people/nesmartu/sounds/352409 |
| `moodi-trap-return-hip.mp3` | The Return (Hip-Hop Loop) | PaynesBeats | CC0 1.0 | https://freesound.org/people/PaynesBeats/sounds/351445 |
| `moodi-trap-hip-hop.mp3` | Hip-Hop Beat 7 | Cloud-10 | CC0 1.0 | https://freesound.org/people/Cloud-10/sounds/535835 |
| `moodi-trap-vintage-trap.mp3` | Vintage Trap Beat | Teacoma | CC0 1.0 | https://freesound.org/people/Teacoma/sounds/519491 |
| `moodi-trap-trap-melody.mp3` | Trap Melody | FreeSampleMelodies | CC0 1.0 | https://freesound.org/people/FreeSampleMelodies/sounds/509126 |

### cine

| Fichero | Título original | Autor | Licencia | Origen |
|---|---|---|---|---|
| `moodi-cine-epic-end.mp3` | Epic End 1 | DneproMan | CC0 1.0 | https://freesound.org/people/DneproMan/sounds/210545 |
| `moodi-cine-epic-intro.mp3` | Epic Intro | MichaelMalong | CC0 1.0 | https://freesound.org/people/MichaelMalong/sounds/360740 |
| `moodi-cine-orchestral-score.mp3` | Orchestral Score - Violin Solo 1 | WelvynZPorterSamples | CC0 1.0 | https://freesound.org/people/WelvynZPorterSamples/sounds/621852 |
| `moodi-orquesta-orchestral-1of5.mp3` | Orchestral 1of5 | Quilt | CC0 1.0 | https://freesound.org/people/Quilt/sounds/32080 |
| `moodi-orquesta-orchestral-5of5.mp3` | Orchestral 5of5 | Quilt | CC0 1.0 | https://freesound.org/people/Quilt/sounds/32084 |
| `moodi-epico-oni-battoman.mp3` | Oni Battoman | Kojiro.Miura | CC0 1.0 | https://freesound.org/people/Kojiro.Miura/sounds/455418 |

### fiesta

| Fichero | Título original | Autor | Licencia | Origen |
|---|---|---|---|---|
| `moodi-disco-disco-funk.mp3` | Disco funk loops 001 remix 2 | josefpres | CC0 1.0 | https://freesound.org/people/josefpres/sounds/569377 |
| `moodi-disco-disco-funk-2.mp3` | Disco funk loops 001 simple mix 1 | josefpres | CC0 1.0 | https://freesound.org/people/josefpres/sounds/567487 |
| `moodi-disco-disco-funk-3.mp3` | Disco funk loops 001 remix 3 | josefpres | CC0 1.0 | https://freesound.org/people/josefpres/sounds/572397 |
| `moodi-funk-bar-sparse.mp3` | 85 BPM 4-Bar Loop Sparse Rhythm Guitar Bass | CrashBulb | CC0 1.0 | https://freesound.org/people/CrashBulb/sounds/773468 |
| `moodi-fiesta-upbeat.mp3` | Upbeat loop | mistermender | CC0 1.0 | https://freesound.org/people/mistermender/sounds/512340 |
| `moodi-fiesta-pixel.mp3` | Pixel Song #10 | hmmm101 | CC0 1.0 | https://freesound.org/people/hmmm101/sounds/335625 |
| `moodi-club-dance-lofi.mp3` | Dance Lofi Minimal Techno - 60 BPM | szegvari | CC0 1.0 | https://freesound.org/people/szegvari/sounds/579576 |

## Añadir o quitar pistas

1. Deja el `.mp3` en esta carpeta (o deja que lo haga `tools/musica-assets.py`).
2. Añádela a `kPistasMoodi` en `app/lib/core/pixabay.dart` (id, título, autor,
   `previewUrl: 'asset:musica/<fichero>.mp3'` y duración en segundos).
3. Apúntala en la tabla de su estilo con su licencia y su enlace de origen.

Si lo que quieres es **quitar** una porque no encaja, bórrala de aquí y añade
su enlace de origen a `EXCLUIDAS` en `tools/musica-assets.py`; si no, la
siguiente ejecución te la vuelve a bajar.

No hace falta tocar `pubspec.yaml`: la carpeta entera está declarada como
directorio de assets.
