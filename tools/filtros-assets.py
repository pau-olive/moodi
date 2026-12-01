#!/usr/bin/env python3
"""Genera los PNG de los filtros de realidad aumentada de moodi.

Las piezas NO son dibujos nuestros: salen de **Fluent Emoji** de Microsoft
(https://github.com/microsoft/fluentui-emoji), que publica bajo **licencia MIT**
un set de emoji renderizados en 3D y exportados a PNG con transparencia. Son
justo lo que hacia falta: volumen, degradados y luces propias, en vez de
siluetas planas de un color.

De la mayoria se usa el PNG entero (la corona, las gafas, el corazon, las
flores). De dos hay que recortar, porque la pieza que interesa viene pegada a
una cara: las orejas de gato son la banda de arriba de `cat_face` y la aureola
es la banda de arriba de `smiling_face_with_halo`. El recorte es geometrico y
esta anotado abajo; no se retoca ni un pixel del arte original.

    python3 tools/filtros-assets.py     # deja los PNG en app/assets/filtros/

Hace falta ImageMagick (`magick`) y salida a internet. El resultado se
commitea: la app NO descarga nada en tiempo de ejecucion.
"""
import os
import subprocess
import sys
import urllib.parse
import urllib.request

BASE = "https://raw.githubusercontent.com/microsoft/fluentui-emoji/main/assets"
RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(RAIZ, "tools", "filtros-src", "f3d")
OUT = os.path.join(RAIZ, "app", "assets", "filtros")

# El original viene a 256x256. Se sube a 512 con Lanczos: no inventa detalle,
# pero el arte es todo degradados suaves y aguanta bien el aumento, y a pantalla
# completa una corona ocupa mas de 256 px de ancho.
LADO = 512

# fichero destino -> (carpeta del emoji en Fluent, recorte opcional WxH+X+Y
#                     sobre el PNG original de 256x256)
PIEZAS = {
    "corona": ("Crown", None),
    "gafas": ("Sunglasses", None),
    "corazon": ("Sparkling heart", None),
    "brillos": ("Sparkles", None),
    "flor-cerezo": ("Cherry blossom", None),
        "flor-roseton": ("Rosette", None),
    "flor-margarita": ("Blossom", "256x150+0+10"),   # sin el tallo
    # Las dos orejas de `cat_face` con su base, sin nada de la cabeza: por
    # debajo de y=70 empieza ya la frente del gato.
    "orejas-gato": ("Cat face", "256x70+0+0"),
    # El aro de `smiling_face_with_halo`, que va suelto por encima de la cara.
    "aureola": ("Smiling face with halo", "256x56+0+0"),
}


def bajar(carpeta):
    slug = carpeta.lower().replace(" ", "_")
    ruta = os.path.join(SRC, f"{slug}.png")
    if not os.path.exists(ruta):
        os.makedirs(SRC, exist_ok=True)
        url = f"{BASE}/{urllib.parse.quote(carpeta)}/3D/{slug}_3d.png"
        with urllib.request.urlopen(url, timeout=40) as r:
            open(ruta, "wb").write(r.read())
    return ruta


def main():
    os.makedirs(OUT, exist_ok=True)
    for nombre, (carpeta, recorte) in PIEZAS.items():
        origen = bajar(carpeta)
        destino = os.path.join(OUT, f"{nombre}.png")
        orden = ["magick", origen]
        if recorte:
            orden += ["-crop", recorte, "+repage"]
        # `-trim`: fuera el margen transparente. El anclaje de `core/filtros.dart`
        # cuenta con que el PNG esta ajustado a la forma.
        orden += ["-trim", "+repage", "-filter", "Lanczos",
                  "-resize", f"{LADO}x{LADO}", "-strip", destino]
        subprocess.run(orden, check=True)
        medida = subprocess.run(["identify", "-format", "%wx%h", destino],
                                capture_output=True, text=True).stdout
        print(f"{nombre:16s} <- {carpeta:26s} {medida}")


if __name__ == "__main__":
    sys.exit(main())
