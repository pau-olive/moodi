# Pegatinas del editor de historia — origen, licencia y cómo crecen

> Resumen para quien tenga prisa: **347 pegatinas, todas de Fluent Emoji de
> Microsoft, licencia MIT, uso comercial permitido.** Ni una de Instagram,
> Snapchat, TikTok, WhatsApp o Giphy. La atribución obligatoria de la MIT ya
> está en `lib/screens/legal.dart`.

## Origen y licencia

| | |
|---|---|
| **Obra** | Fluent Emoji — estilo **3D** |
| **Autor** | Microsoft Corporation |
| **Repositorio** | <https://github.com/microsoft/fluentui-emoji> |
| **Licencia** | **MIT** (<https://github.com/microsoft/fluentui-emoji/blob/main/LICENSE>) |
| **Uso comercial** | Sí |
| **Atribución obligatoria** | Sí: la MIT pide conservar el aviso de copyright y el texto de la licencia |
| **Qué se usa** | Los renders PNG de la carpeta `3D/` de cada emoji |
| **Cómo entran** | `tools/stickers-assets.py`, que los baja del repositorio oficial y los deja en `app/assets/stickers/` |

Es el **mismo set** que ya usan los adornos de los filtros de la cámara
(`app/assets/filtros/`, generados por `tools/filtros-assets.py`), así que las
pegatinas no añaden ninguna dependencia nueva ni una licencia más que vigilar:
es una sola obra, un solo autor y una sola licencia para las dos cosas.

Esto es lo que decide que ampliar el catálogo sea barato: **el set original
tiene más de mil emoji con la misma licencia y el mismo estilo**, así que pasar
de 38 a 347 no ha sido buscar material nuevo, sino coger más del mismo sitio.
Ninguna pegatina se ha dibujado a mano ni se ha sacado de ninguna otra parte, y
por eso ninguna desentona con las que ya había.

### El texto de la atribución en la app

> Adornos de los filtros de cámara y pegatinas de historias: Fluent Emoji
> © Microsoft Corporation, licencia MIT —
> https://github.com/microsoft/fluentui-emoji

## La regla, y lo que se ha rechazado

En moodi **sólo entra material CC0, CC-BY, MIT o de dominio público, y con la
licencia escrita en `docs/`**. Es la misma regla que ya se aplica a las fotos
de Openverse (ver `docs/openverse.md`) y a la música.

Lo que **no** entra, por muy fácil que sea:

- Los packs de stickers de **Instagram, Snapchat, TikTok o WhatsApp**: son obra
  protegida de esas empresas, y además las marcas están registradas. No es una
  zona gris, es infracción directa.
- **Giphy** y similares: la API tiene condiciones propias y el contenido es de
  terceros que no han licenciado nada para redistribuirlo dentro de otra app.
- Cualquier set de un banco de iconos **cuya licencia no se pueda enseñar**.
  Si de un asset no se puede señalar el fichero LICENSE, no se mete: la duda ya
  es motivo suficiente.

## Cómo está organizado (347 en 12 categorías)

| Categoría | Cuántas | Qué hay |
|---|---:|---|
| Caras | 50 | risa, guiño, flipando, llorando, empollón, vaquero, fantasma… |
| Amor | 32 | los corazones de todos los colores, besos, corazón en llamas |
| Gestos | 24 | pulgar, aplauso, saludo, músculo, ok, cuernos, selfie |
| Fiesta | 28 | fuego, brillos, confeti, copas, bola de discoteca, tarta, trofeo |
| Comida | 40 | pizza, sushi, tacos, helado, café, fresas, bubble tea |
| Música | 10 | notas, auriculares, micro, guitarra, saxo, tambor |
| Naturaleza | 32 | sol, luna, arcoíris, tormenta, ola, palmera, flores, seta |
| Deporte | 19 | fútbol, basket, tenis, boxeo, surf, yoga, bici |
| Animales | 52 | perro, gato, oso, unicornio, mariposa, delfín, dragón… |
| Viaje | 14 | avión, cohete, coche, mapa, mundo, chincheta, noria |
| Cosas | 30 | cámara, móvil, portátil, gafas de sol, gema, varita, dado |
| Símbolos | 16 | bocadillos, cerebro, gotas, prohibido, zzz |

El reparto no es caprichoso: son las cosas que la gente pone encima de una foto
en una app de salir y conocer gente. Las tres categorías más gordas —caras,
animales y comida— son las que más se usan en cualquier teclado de emoji, y por
eso están delante.

**Se cambian con una tira de pastillas horizontal**, no con un desplegable: un
menú esconde precisamente lo que hay que enseñar, que es que la hoja tiene doce
sitios donde mirar. La tira se arrastra también **con el ratón** porque el
`MoodiScrollBehavior` global (`lib/core/theme.dart`) declara el ratón como
aparato de arrastre; sin eso, en escritorio sólo se movería con la rueda.

**Y hay buscador**, porque doce categorías siguen siendo doce sitios donde
mirar: quien sabe que quiere un perro escribe "perro". Busca por el nombre en
castellano y por el nombre original en inglés (que va guardado en el catálogo
justo para esto), sin distinguir tildes, y pone delante lo que *empieza* por lo
escrito. No hace falta traducir 347 palabras a cinco idiomas para que la
búsqueda sirva a casi todo el mundo.

## El peso

Un render 3D de Fluent en PNG de 24 bits pesa unos 55 kB. Multiplicado por 347
serían **19 MB** de assets, que es inaceptable para una app que se abre en el
navegador. Por eso el generador hace dos cosas:

1. Escala a **224 px** de lado (la pegatina se pinta a ~120 px lógicos; 224
   cubre una pantalla de doble densidad y sobra). Los filtros van a 512 porque
   se pintan a pantalla completa; una pegatina, no.
2. Pasa cada PNG por **`pngquant --quality=65-92`**. Es cuantización con
   dithering: baja de ~55 kB a ~12 kB sin que se vea la diferencia. Por debajo
   de 65 empiezan a aparecer bandas en los degradados, que es justo lo que hace
   que estos emoji parezcan tridimensionales, así que ahí está el suelo.

Resultado: **4,0 MB para 347 pegatinas**, frente a los 2,1 MB que ocupaban las
38 de antes. Nueve veces más pegatinas por menos del doble de peso.

### Y ninguna se baja hasta que se va a ver

Lo importante no es cuánto ocupan en el servidor, sino cuánto tarda en abrirse
la app. **Cero de las 347 se descargan al arrancar.** En Flutter web cada
`Image.asset` es una petición HTTP al PNG suelto, y la rejilla de la hoja es un
`GridView.builder`, que sólo construye las casillas visibles. Abrir la hoja
pide la veintena que se ve; el resto llega según se va bajando o se cambia de
categoría, y el navegador se las guarda.

Por eso **no hay ni un `precacheImage` en el camino de las pegatinas, y no debe
haberlo**: bastaría uno en un `initState` para convertir los 4 MB en 4 MB de
descarga al abrir el editor.

## Añadir o quitar pegatinas

Un solo sitio: `tools/stickers_piezas.py`, que tiene la tabla
`(categoría, nombre del fichero, carpeta del emoji en Fluent, meneo)`.

```bash
python3 tools/stickers-assets.py     # hace falta ImageMagick, pngquant e internet
```

El generador baja lo que falte, recorta, escala, cuantiza, **borra los PNG que
ya no estén en la tabla** y reescribe el catálogo Dart
`app/lib/core/pegatinas_catalogo.dart`. La tabla y los ficheros del disco no
pueden desincronizarse porque son la misma fuente: una entrada sin fichero
sería un hueco en la hoja, y un fichero sin entrada sería peso muerto en el
build.

No hay que tocar `pubspec.yaml`: la carpeta entera está declarada como
directorio de assets.

## Pendiente

Los nombres de las doce categorías y los dos textos del buscador están **en el
código, provisionales, con los cinco idiomas a mano** (en
`app/lib/core/pegatinas_catalogo.dart` y `app/lib/screens/hoja_pegatinas.dart`).
No están en los `.arb` porque los ficheros de idiomas los lleva otro agente.
Cuando existan las claves `storyStickerCat*`, `storyStickerSearch` y
`storyStickerNoResults`, se sustituyen por `context.t...` y los dos mapas
provisionales desaparecen.
