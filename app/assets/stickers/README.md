# Pegatinas del editor de historia

> **La documentación completa —licencia, categorías, peso, cómo se amplía— está
> en [`docs/pegatinas.md`](../../../docs/pegatinas.md).** Aquí queda lo justo
> para saber qué son estos ficheros sin salir de la carpeta.

Las pegatinas que se pegan sobre una historia (botón del emoji sonriente en el
editor) **no son emoji escritos como texto**. Antes sí lo eran —una capa de
texto con un corazón dentro— y ahí estaba el fallo que reportó el dueño: *"al
colocar emojis y todo se pueden mover pero no salen en pantalla"*.

No era cosa del editor. **Flutter web no trae fuente de emoji en color**, así
que el glifo se pinta como un hueco: la pegatina se colocaba, se podía
arrastrar y escalar, y era invisible. Es exactamente el mismo problema que ya
tuvieron los adornos de los filtros de la cámara, y se ha resuelto igual: no
depender de la fuente del navegador y llevar el dibujo dentro de la app.

## Origen y licencia

| | |
|---|---|
| **Obra** | Fluent Emoji — estilo **3D** |
| **Autor** | Microsoft Corporation |
| **Repositorio** | <https://github.com/microsoft/fluentui-emoji> |
| **Licencia** | **MIT** (<https://github.com/microsoft/fluentui-emoji/blob/main/LICENSE>) |
| **Uso comercial** | Sí |
| **Atribución obligatoria** | La MIT pide conservar el aviso de copyright y el texto de la licencia |

Es el **mismo set** que ya usan los filtros de la cámara
(`app/assets/filtros/`), así que esto no añade ninguna dependencia nueva ni una
licencia más que vigilar.

El estilo "3D" de Fluent son renders tridimensionales exportados a PNG con
transparencia: tienen volumen, degradados y luces propias. Eso es lo que hace
que se lean como objetos y no como pegatinas planas, que es lo que pedía el
dueño al hablar de "emojis 3D".

**No hay ni un asset de Instagram, Snapchat, TikTok, WhatsApp, Giphy ni de
ninguna plataforma comercial.** Ese material está protegido. Lo de aquí es
código abierto con licencia verificable.

### Dónde va la atribución en la app

La MIT obliga a incluir el aviso de copyright y la licencia en las
distribuciones. Va en la misma línea que ya hace falta para los filtros
(`lib/screens/legal.dart`), y sirve la misma frase:

> Adornos de los filtros de cámara y pegatinas de historias: Fluent Emoji
> © Microsoft Corporation, licencia MIT —
> https://github.com/microsoft/fluentui-emoji

## Qué hay aquí

**347 PNG** con transparencia, a **224 px** de lado y cuantizados con
`pngquant` (~12 kB cada uno; sin cuantizar serían ~55 kB y el paquete pasaría
de 4 MB a 19 MB). Los filtros van a 512 porque se pintan a pantalla completa;
una pegatina se pone a ~120 px lógicos y con 224 sobra hasta en pantalla de
doble densidad.

Están repartidas en **12 categorías**, que son las pestañas de la hoja del
editor: caras (50), amor (32), gestos (24), fiesta (28), comida (40), música
(10), naturaleza (32), deporte (19), animales (52), viaje (14), cosas (30) y
símbolos (16).

Antes eran 38 en una rejilla plana y el dueño lo dijo sin rodeos: *"los
stickers, esto hay muy pocos, hay que hacer más"*. Con 347, la rejilla plana
sería igual de inútil, así que la hoja lleva **tira de categorías y buscador**:
ver `app/lib/screens/hoja_pegatinas.dart`.

## Las animaciones

El meneo de cada una vive en la tabla `tools/stickers_piezas.py` y se pinta en
`app/lib/core/pegatinas.dart`. Hay cuatro meneos, todos **cortos y lentos a
propósito**: son adornos sobre una foto, y si dan saltos se comen la foto.

| Meneo | Qué hace | Ejemplos |
|---|---|---|
| `latido` | Crece y encoge un poco | corazones, fuego, rayo |
| `flotar` | Sube y baja despacio | globos, luna, cohete |
| `vaiven` | Se balancea unos grados | risa, copas, trébol |
| `vuelta` | Gira entera | bola de discoteca, sol, mundo |

**Se mueven en el editor, no en la historia publicada.** Una historia se guarda
como una imagen aplanada y una imagen no se mueve. Al publicar, el editor para
las animaciones, deja pasar un fotograma y captura la **postura de reposo**
(ver `_aplanar` en `screens/editor_historia.dart`), que es la que el usuario
tenía delante cuando decidió que le gustaba. Para que se movieran también en la
historia habría que guardar las pegatinas como datos aparte —cuál, dónde, de
qué tamaño— en vez de aplanarlas, y volver a pintarlas en el visor.

## Añadir o quitar pegatinas

1. Añade (o quita) la fila en `PIEZAS`, en **`tools/stickers_piezas.py`**:
   categoría, nombre del fichero, nombre de la carpeta del emoji en Fluent
   Emoji y meneo.
2. `python3 tools/stickers-assets.py` (hace falta ImageMagick, `pngquant` y
   salida a internet la primera vez).

El generador deja el PNG aquí, borra los huérfanos y **reescribe el catálogo
Dart** `app/lib/core/pegatinas_catalogo.dart`. No hay que editar ninguna lista
a mano, y no hace falta tocar `pubspec.yaml`: la carpeta entera está declarada
como directorio de assets.
