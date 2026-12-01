#!/usr/bin/env python3
"""Genera los PNG de las PEGATINAS del editor de historia de moodi.

Por que existen estos ficheros
------------------------------
Antes las pegatinas del editor eran **emoji escritos como texto** ('❤️', '🔥',
'✨'...). En movil se veian; en web **no salia nada**. No era un fallo del
editor: Flutter web no trae fuente de emoji en color, asi que el glifo se pinta
como un hueco. La pegatina existia y se podia arrastrar, pero era invisible.
Es exactamente el mismo problema que ya tuvieron los filtros de la camara.

La solucion es la misma que alli: no depender de la fuente del navegador y
llevar las pegatinas como **imagenes propias** dentro de la app.

Origen y licencia
-----------------
Fluent Emoji de Microsoft (https://github.com/microsoft/fluentui-emoji),
licencia **MIT**, estilo **3D**: renders tridimensionales exportados a PNG con
transparencia. Tienen volumen, degradados y luces propias, que es lo que hace
que se lean como objetos y no como siluetas planas. Es el mismo set que ya usa
`tools/filtros-assets.py`, asi que la app no suma una dependencia nueva.

**Nada mas entra aqui.** Ni Instagram, ni Snapchat, ni TikTok, ni Giphy: ese
material esta protegido. Si de un set no se puede acreditar la licencia, no se
mete.

Que hace
--------
    python3 tools/stickers-assets.py

1. Baja (o reusa de la cache `tools/filtros-src/f3d/`) el PNG 3D de cada pieza
   declarada en `tools/stickers_piezas.py`.
2. Lo recorta, lo escala a 224 px y **lo pasa por `pngquant`**: un render 3D en
   PNG de 24 bits pesa ~55 kB y cuantizado se queda en ~12 kB sin que se note
   a simple vista. Con casi 350 pegatinas eso son ~15 MB de diferencia en el
   build, asi que no es un detalle.
3. **Escribe el catalogo Dart** `app/lib/core/pegatinas_catalogo.dart` a partir
   de la misma tabla. Asi la lista que pinta la app y los ficheros que hay en
   el disco no pueden desincronizarse: son la misma fuente.

Hace falta ImageMagick (`magick`), `pngquant` y salida a internet la primera
vez. El resultado se commitea: la app NO descarga nada en tiempo de ejecucion.

Anadir o quitar una pegatina = tocar `tools/stickers_piezas.py` y volver a
ejecutar esto. No hay que tocar `pubspec.yaml`: la carpeta entera esta
declarada como directorio de assets.
"""
import os
import shutil
import subprocess
import sys
import urllib.parse
import urllib.request

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from stickers_piezas import CATEGORIAS, PIEZAS  # noqa: E402

BASE = "https://raw.githubusercontent.com/microsoft/fluentui-emoji/main/assets"
RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(RAIZ, "tools", "filtros-src", "f3d")
OUT = os.path.join(RAIZ, "app", "assets", "stickers")
DART = os.path.join(RAIZ, "app", "lib", "core", "pegatinas_catalogo.dart")

# 224 y no 512 como los filtros: una pegatina se pone a ~120 px logicos, no a
# pantalla completa, y son casi cuarenta veces mas. A 224 se ve nitida hasta en
# pantalla de doble densidad y el paquete entero cabe en pocos MB.
LADO = 224

# Rango de calidad de pngquant. Por debajo de 65 empiezan a verse bandas en los
# degradados, que es justo lo que hace que estos emoji parezcan 3D.
CALIDAD = "65-92"


def _slugs(carpeta):
    """Las formas en que Fluent Emoji nombra el fichero de una carpeta.

    Unas veces conserva el guion medio ("heart-eyes") y otras lo convierte en
    guion bajo, y la cache de `tools/` tiene ficheros de las dos epocas.
    """
    con_guion = carpeta.lower().replace(" ", "_")
    sin_guion = con_guion.replace("-", "_")
    return [con_guion, sin_guion]


def bajar(carpeta, reintentar=False):
    """Devuelve la ruta del PNG 3D del emoji, bajandolo si no estaba en cache.

    `reintentar` tira el fichero de cache y lo vuelve a pedir: la cache viene de
    otro generador y arrastra algun PNG truncado que ImageMagick no sabe abrir.
    """
    for slug in _slugs(carpeta):
        for sufijo in ("_3d", "_3d_default", ""):
            ruta = os.path.join(SRC, f"{slug}{sufijo}.png")
            if os.path.exists(ruta):
                if not reintentar:
                    return ruta
                os.remove(ruta)
    slug_guion, slug = _slugs(carpeta)
    os.makedirs(SRC, exist_ok=True)
    # Los emoji con tono de piel (manos, personas) no cuelgan directamente de
    # la carpeta: llevan un nivel mas con la variante, y el fichero cambia de
    # nombre. Se prueban todas las formas conocidas.
    urls = [
        f"{BASE}/{urllib.parse.quote(carpeta)}/3D/{slug_guion}_3d.png",
        f"{BASE}/{urllib.parse.quote(carpeta)}/3D/{slug}_3d.png",
        f"{BASE}/{urllib.parse.quote(carpeta)}/Default/3D/{slug}_3d_default.png",
        f"{BASE}/{urllib.parse.quote(carpeta)}/Default/3D/{slug_guion}_3d_default.png",
    ]
    datos = ultimo = None
    for url in urls:
        try:
            with urllib.request.urlopen(url, timeout=40) as r:
                datos = r.read()
            break
        except Exception as e:  # noqa: BLE001
            ultimo = e
    if datos is None:
        raise ultimo
    # Un 404 de GitHub llega como excepcion, pero un HTML de cortesia no: si no
    # empieza por la firma PNG, no es un PNG.
    if not datos.startswith(b"\x89PNG"):
        raise ValueError(f"lo que ha llegado de {url} no es un PNG")
    ruta = os.path.join(SRC, f"{slug_guion}_3d.png")
    open(ruta, "wb").write(datos)
    return ruta


def convertir(origen, destino):
    # `-trim`: fuera el margen transparente, para que la pegatina ocupe de
    # verdad el sitio que se le da al colocarla.
    subprocess.run(
        ["magick", origen, "-trim", "+repage", "-filter", "Lanczos",
         "-resize", f"{LADO}x{LADO}", "-strip", destino],
        check=True,
    )
    subprocess.run(
        ["pngquant", f"--quality={CALIDAD}", "--speed", "1", "--force",
         "--skip-if-larger", "--output", destino, destino],
        check=False,  # si no baja de tamano deja el original, y bien esta
    )


DART_CABECERA = '''// GENERADO por tools/stickers-assets.py — no editar a mano.
//
// El catalogo de pegatinas del editor de historia: {n} renders 3D de
// **Fluent Emoji** (Microsoft, licencia MIT), agrupados en {c} categorias.
// Procedencia y licencia completas en `app/assets/stickers/README.md`.
//
// Se genera en vez de escribirse a mano porque la lista de aqui y los PNG de
// `assets/stickers/` tienen que ser exactamente lo mismo: una pegatina en la
// lista sin fichero es un hueco en la hoja, y un fichero sin entrada es peso
// muerto en el build. Para cambiar el catalogo se toca
// `tools/stickers_piezas.py` y se vuelve a ejecutar el generador.

import 'pegatinas.dart';

/// Una categoria de la tira de la hoja de pegatinas.
class CategoriaPegatinas {{
  const CategoriaPegatinas(this.clave, this.etiquetas);

  /// Identificador estable, el que llevan las pegatinas.
  final String clave;

  /// El nombre visible por idioma: es, en, fr, it, ca.
  ///
  /// **Provisional**: vive aqui y no en los `.arb` porque los ficheros de
  /// idiomas los lleva otro agente. Cuando existan las claves
  /// `storyStickerCat<Clave>` esto se sustituye por `context.t...`.
  final Map<String, String> etiquetas;

  String etiqueta(String idioma) => etiquetas[idioma] ?? etiquetas['es']!;
}}

const kCategoriasPegatinas = <CategoriaPegatinas>[
'''


def escribir_dart(piezas):
    lineas = [DART_CABECERA.format(n=len(piezas), c=len(CATEGORIAS))]
    for clave, (es, en, fr, it, ca) in CATEGORIAS:
        lineas.append(
            f"  CategoriaPegatinas('{clave}', {{"
            f"'es': '{es}', 'en': '{en}', 'fr': '{fr}', 'it': '{it}', 'ca': '{ca}'}}),\n"
        )
    lineas.append("];\n\n")
    lineas.append(
        "/// Todas las pegatinas, en el orden en que salen dentro de su categoria.\n"
        "const kPegatinas = <Pegatina>[\n"
    )
    por_cat = {c: [] for c, _ in CATEGORIAS}
    for cat, nombre, carpeta, baile in piezas:
        por_cat[cat].append((nombre, carpeta, baile))
    for clave, _ in CATEGORIAS:
        lineas.append(f"  // {clave}\n")
        for nombre, carpeta, baile in por_cat[clave]:
            b = f", baile: Baile.{baile}" if baile else ""
            ing = carpeta.replace("'", "\\'")
            lineas.append(f"  Pegatina('{nombre}', '{clave}', '{ing}'{b}),\n")
    lineas.append("];\n")
    open(DART, "w").write("".join(lineas))


def main():
    os.makedirs(OUT, exist_ok=True)
    hechas, fallos = [], []
    for cat, nombre, carpeta, baile in PIEZAS:
        destino = os.path.join(OUT, f"{nombre}.png")
        try:
            origen = bajar(carpeta)
        except Exception as e:  # noqa: BLE001 - se quiere seguir con las demas
            fallos.append((nombre, carpeta, str(e)))
            continue
        try:
            convertir(origen, destino)
        except subprocess.CalledProcessError:
            # PNG de cache roto: se vuelve a pedir a GitHub y se reintenta una vez.
            try:
                convertir(bajar(carpeta, reintentar=True), destino)
            except Exception as e:  # noqa: BLE001
                fallos.append((nombre, carpeta, str(e)))
                continue
        hechas.append((cat, nombre, carpeta, baile))
        print(f"{nombre:22s} <- {carpeta:34s} {os.path.getsize(destino) // 1024} kB")

    # Fuera lo que ya no esta en la tabla: si no, quedan PNG huerfanos pesando
    # en el build para siempre.
    vivos = {f"{n}.png" for _, n, _, _ in hechas} | {"README.md"}
    for f in sorted(os.listdir(OUT)):
        if f not in vivos:
            os.remove(os.path.join(OUT, f))
            print(f"  (fuera) {f}")

    escribir_dart(hechas)
    total = sum(os.path.getsize(os.path.join(OUT, f)) for f in os.listdir(OUT))
    print(f"\n{len(hechas)} pegatinas · {total / 1024 / 1024:.2f} MB en {OUT}")
    print(f"catalogo Dart escrito en {DART}")
    if fallos:
        print("\nNO se han podido bajar (no entran en el catalogo):")
        for nombre, carpeta, e in fallos:
            print(f"  {nombre:22s} ({carpeta}): {e}")
        return 1
    return 0


if __name__ == "__main__":
    if not shutil.which("pngquant"):
        sys.exit("hace falta pngquant (apt install pngquant)")
    sys.exit(main())
