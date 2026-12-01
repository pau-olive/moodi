# Piezas de los filtros de realidad aumentada

Los adornos que los filtros de la cámara (S70) pegan sobre la cara **no son
formas pintadas con código sobre un `Canvas`**. Cada uno es un **objeto 3D** —
unos de bancos libres, otros modelados a medida aquí— renderizado a PNG con
transparencia desde varios ángulos (girado a la izquierda, de frente, girado a
la derecha; los cascos además a ±62°).

Qué vistas tiene cada pieza y a cuántos grados está cada una lo dice
`vistas.json`, que **genera el propio `tools/render3d.mjs`**: así los ángulos
están escritos en un solo sitio (`tools/modelos.json`) y no en tres.

**No hay ni un asset de Instagram, Snapchat ni TikTok**, ni de ninguna otra
plataforma comercial: ese material está protegido y no se puede usar. Todo lo
de aquí tiene licencia verificable y permite uso comercial.

## Los modelos 3D (Poly Pizza)

Cinco piezas, cada una × 3 vistas = 15 PNG. La ficha de cada modelo, con su
licencia, está también en `tools/modelos.json`, que es de donde tira el
generador.

| Pieza | Modelo | Autor | Licencia | Ficha |
|---|---|---|---|---|
| `corona-*.png` | Crown | Poly by Google | CC-BY 3.0 | <https://poly.pizza/m/0seQ0mn72s5> |
| `gafas-*.png` | Glasses | iPoly3D | CC0 | <https://poly.pizza/m/LYEp20yfFh> |
| `aureola-*.png` | Halo | Poly by Google | CC-BY 3.0 | <https://poly.pizza/m/5jiuuz7sOV_> |
| `orejas-conejo-*.png` | Bunny ears | Poly by Google | CC-BY 3.0 | <https://poly.pizza/m/8JXxwJPbL6K> |
| `sombrero-*.png` | Top Hat | Olivia Wynn | CC-BY 3.0 | <https://poly.pizza/m/5D_ieYZ0HUp> |

(El modelo `Headphones` de CreativeTrio, CC0, sigue en `tools/modelos.json`
como `auriculares-polypizza` pero **ya no se empaqueta**: se sustituyó por
geometría propia, ver abajo.)

En `tools/modelos.json` hay además cuatro modelos más ya localizados y
probados (`corona-quaternius` de Quaternius CC0, `gafas-fiesta` de iPoly3D CC0,
`orejas-gato` y `cuerno` de Poly by Google CC-BY) que **no se empaquetan**: se
renderizan a `tools/render-3d/` para poder compararlos sin engordar la app, y
son la despensa de la galería de "descargar más".

### Atribución obligatoria (CC-BY)

Las CC0 no piden nada. Las **CC-BY 3.0 sí**: hay que citar autor, título y
licencia allá donde se distribuya la app. El texto va en la pantalla de
créditos:

> Adornos de los filtros de cámara: "Crown", "Halo", "Bunny ears" por Poly by
> Google y "Top Hat" por Olivia Wynn, vía Poly Pizza, licencia CC-BY 3.0
> (<https://creativecommons.org/licenses/by/3.0/>). "Glasses" por iPoly3D, CC0.

## Las piezas modeladas a medida (nuestras)

Cuatro piezas **no salen de ningún banco**: están modeladas en
`tools/piezas3d.mjs` con geometría de verdad (cápsulas y esferas deformadas
vértice a vértice, toros, cilindros) y pasan por el MISMO renderizador que las
demás — materiales PBR, luces de estudio y las mismas vistas. Son obra propia,
sin licencia de terceros que citar.

| Pieza | Qué es | Por qué a medida |
|---|---|---|
| `perro-orejas-*.png` | Las dos orejas caídas | No hay modelo libre decente de orejas de perro sueltas: los de cabeza de perro vienen enteros y recortar canta |
| `perro-nariz-*.png` | El hocico | Ídem |
| `perro-lengua-*.png` | La lengua | Ídem |
| `auriculares-*.png` | Cascos de diadema | El modelo libre se veía de juguete y era chato: al girar la cabeza una cazoleta se plantaba en mitad de la cara |

Los cascos llevan además una **cabeza invisible** dentro del modelo (un
elipsoide con `colorWrite: false`, que escribe profundidad pero no color): no
sale en el PNG, pero tapa la cazoleta del lado de allá y el trozo de diadema que
pasa por detrás. Es lo que hace que la vista de perfil sea creíble, porque una
imagen plana pegada sobre la cara no puede ocultar nada por sí sola.

## Las piezas planas (Fluent Emoji)

Tres filtros (`corazones`, `flores`) usan adornos que **no tienen delante ni
detrás** —un corazón o una flor se ven igual desde cualquier lado—, así que no
necesitan modelo 3D ni tres vistas. Son PNG del set **Fluent Emoji estilo 3D**
de Microsoft (repositorio <https://github.com/microsoft/fluentui-emoji>,
licencia **MIT**, uso comercial permitido, conservando el aviso de copyright):
`corazon.png`, `brillos.png`, `flor-cerezo.png`,
`flor-margarita.png` (sin el tallo) y `flor-roseton.png`.

> Fluent Emoji © Microsoft Corporation, licencia MIT —
> <https://github.com/microsoft/fluentui-emoji>

## Cómo se regeneran

    node tools/render3d.mjs

Lee `tools/modelos.json`; de cada entrada se baja el `.glb` o, si trae
`generador`, construye la pieza con `tools/piezas3d.mjs`. Luego la pinta con
three.js dentro de un Chromium headless (materiales PBR, entorno de estudio, luz clave + relleno +
contraluz), y exporta las vistas que pida la entrada (`SOLO=perro-orejas node
tools/render3d.mjs` para rehacer una sola). Los renders en crudo se quedan en
`tools/render-3d/`; sólo los marcados `empaquetar` pasan a esta carpeta, y
pasan **recortados con la misma caja para las tres vistas** — si se recortara
cada una por su silueta, el mismo ancla caería en un punto distinto de cada
vista y el adorno pegaría un salto justo al cambiar de vista al girar la
cabeza.

**La app no descarga nada en tiempo de ejecución**: los PNG van commiteados y
viajan dentro del bundle.

## Por qué tres vistas y no un motor 3D

No hace falta renderizar en el móvil para que un filtro parezca tridimensional.
MediaPipe ya nos dice hacia dónde mira la cabeza; con el objeto fotografiado
desde tres ángulos basta con elegir la vista que toca y rematar el resto del
giro con la perspectiva del plano (`_pegar`, en `core/filtros.dart`). Un motor
3D en el navegador costaría batería y una dependencia más para una diferencia
que no se ve.

## Lo que NO se encontró

- **bigote**: nada libre decente suelto.
- **máscara**: las que hay son de superhéroe con textura pobre y a tamaño de
  cara se ve el polígono.
