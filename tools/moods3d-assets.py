#!/usr/bin/env python3
"""Genera el CATALOGO DE EMOJIS 3D del creador de mood.

Por que existe
--------------
El mood propio empezo siendo **una sola bola** que se componia por piezas
(color, ojos, boca, anadidos). Esta bien para hacerse una cara, pero un mood no
siempre es una cara: es un cafe, un concierto, un gato, una ola. Con una unica
forma no habia manera de decir eso, asi que el creador pasa a ofrecer tambien un
**catalogo grande de emojis en 3D** y la bola se queda como una pestana mas.

Origen y licencia
-----------------
Fluent Emoji de Microsoft (https://github.com/microsoft/fluentui-emoji),
licencia **MIT**, uso comercial permitido. Estilo **3D**: renders con volumen,
degradado y luz propia. Es el MISMO set que ya usan `tools/filtros-assets.py` y
`tools/stickers-assets.py`, asi que la app no suma ni una dependencia ni una
licencia nueva. La cache de descargas se comparte con ellos
(`tools/filtros-src/f3d/`).

Por que WEBP y no PNG
---------------------
Son cientos de ficheros, no treinta y ocho. En PNG a 160 px el paquete se iba a
~9 MB; en WebP con perdida se queda en la quinta parte y a 160 px no se
distingue. En web ademas **no se descargan todos**: Flutter web sirve los
assets por HTTP y solo pide los que se pintan, asi que abrir el creador cuesta
la pestana que se este mirando, no el catalogo entero.

Por que 160 px
--------------
El sitio mas grande donde se pinta un emoji de mood es la vista previa del
creador (~130 px logicos). Las casillas del selector son de 58 y el chip de la
lista, de 21. A 160 px hay margen para pantallas al doble de densidad sin
cargar con el cuadruple de bytes.

Que deja
--------
  app/assets/moods3d/<codepoints>.webp   una imagen por emoji
  app/lib/core/emojis3d.dart             el catalogo, GENERADO: no editar a mano

El color de cada emoji tambien sale de aqui. Un mood propio se pinta en chips de
colores (fondo lavado, borde, texto) y ese color tiene que salir del emoji, como
ya salia de la bola: se calcula aqui, a partir de los propios pixeles, y viaja
en el catalogo como un entero. Calcularlo en la app obligaria a decodificar la
imagen antes de poder pintar un chip de 21 px.

    python3 tools/moods3d-assets.py

Hace falta ImageMagick (`magick`) y salida a internet. El resultado se commitea:
la app NO descarga nada en tiempo de ejecucion.
"""
import colorsys
import json
import os
import subprocess
import sys
import urllib.parse
import urllib.request

RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(RAIZ, "tools", "filtros-src", "f3d")
OUT = os.path.join(RAIZ, "app", "assets", "moods3d")
DART = os.path.join(RAIZ, "app", "lib", "core", "emojis3d.dart")
CACHE_ARBOL = os.path.join(RAIZ, "tools", "filtros-src", "fluent-arbol.json")
CACHE_META = os.path.join(RAIZ, "tools", "filtros-src", "fluent-meta.json")

BASE = "https://raw.githubusercontent.com/microsoft/fluentui-emoji/main/"
ARBOL = "https://api.github.com/repos/microsoft/fluentui-emoji/git/trees/main?recursive=1"
LADO = 160
CALIDAD = 82

# ── Las pestanas del selector ──────────────────────────────────────────────
#
# Se listan por el PROPIO EMOJI y no por el nombre en ingles del set: el nombre
# se equivoca en silencio ("Smiling face with sunglasses" contra "Smiling face
# with sun glasses") y el glifo no. El guion resuelve glifo -> carpeta contra
# los metadatos del repositorio y avisa de lo que no encuentre.
#
# "Caras" no se lista: son TODO el grupo "Smileys & Emotion" de Fluent menos los
# corazones, que van en su pestana. Son 169 y todos valen para un mood, asi que
# elegir a mano solo serviria para dejarse fuera la mitad.
CORAZONES = "❤️ 🧡 💛 💚 💙 💜 🖤 🤍 🤎 🩷 🩵 🩶 💔 ❣️ 💕 💞 💓 💗 💖 💘 💝 💟 ❤️‍🔥 ❤️‍🩹 💌 💋"

# Las caras salen en orden Unicode, y en Unicode las primeras son la calavera y
# la cara con el ceño fruncido: quien abre el creador se encuentra una fila de
# calaveras, muertos y demonios antes que una sola sonrisa. Estas van DELANTE,
# en el orden en que se piensan, y el resto detras tal cual. No se recorta nada:
# lo que cambia es por donde se empieza a mirar.
CARAS_PRIMERO = (
    "😀 😃 😄 😁 😅 😂 🤣 🥹 😊 😇 🙂 🙃 😉 😌 😍 🥰 😘 😗 😙 😚 😋 😛 😜 🤪 😝 "
    "🤗 🤭 🫢 🤫 🤔 🫡 🤐 🤨 😐 😑 😶 🙄 😏 😒 😞 😔 😟 😕 🙁 ☹️ 😣 😖 😫 😩 🥺 "
    "😢 😭 😤 😠 😡 🤬 🤯 😳 🥵 🥶 😱 😨 😰 😥 😓 🤗 🤤 😴 😪 😵 🤢 🤮 🤧 😷 🤒 "
    "🤕 🥴 😎 🤓 🧐 🥳 🤩 😈 👻 💀 👽 🤖 😺 🙈 🙉 🙊"
)

GESTOS = (
    "👍 👎 👏 🙌 👋 🤝 🙏 ✌️ 🤞 🤟 🤘 🤙 👌 🤌 👊 ✊ 💪 🫶 🫰 🤳 ✍️ 👀 🧠 🫀 "
    "💃 🕺 🏃 🚶 🧘 🏄 🏊 🚴 🤸 🤷 🤦 🙋 🙅 💁 👯 🛌"
)

ANIMALES = (
    "🐶 🐱 🦊 🐻 🐼 🐨 🐯 🦁 🐮 🐷 🐸 🐵 🙈 🙉 🙊 🐔 🐧 🐦 🐤 🦆 🦅 🦉 🦇 🐺 🐗 "
    "🐴 🦄 🦓 🦌 🐰 🐭 🐹 🦔 🦥 🦦 🐢 🐍 🐲 🐳 🐬 🐟 🐠 🦈 🐙 🦋 🐝 🐞 🐌 🕷️ 🦀 "
    "🐘 🦒 🦘 🦭 🐕 🐈 🐎 🦜 🦩 🐊"
)

COMIDA = (
    "🍕 🍔 🌭 🌮 🌯 🍟 🍿 🥐 🥖 🧀 🥗 🍣 🍜 🍝 🍤 🍙 🍱 🥟 🍦 🍩 🍪 🎂 🧁 🍰 🍫 "
    "🍬 🍭 🍎 🍌 🍓 🍒 🍇 🍉 🍑 🥑 🥥 🍍 ☕ 🍵 🧋 🥤 🍺 🍻 🍷 🍸 🍹 🥂 🍾 🧊 🍯"
)

FIESTA = (
    "🎉 🎊 🎈 🎁 🎀 🪩 🎆 🎇 ✨ 🎃 🎄 🎅 🍀 🎯 🎲 🎮 🕹️ 🎰 🎱 ⚽ 🏀 🏈 ⚾ 🎾 🏐 "
    "🏓 🏸 🥊 🏆 🥇 🥈 🥉 🎖️ 🎤 🎧 🎵 🎶 🎸 🎹 🥁 🎺 🎷 🪕 🎬 🎭 🎨 🎪 🎢 🎡 🎠"
)

COSAS = (
    "🌹 🌻 🌸 🌺 🌷 🍁 🌵 🌴 🌲 🌱 🍄 ☀️ ⛅ ☁️ 🌧️ ⛈️ ❄️ ⛄ 🌈 🌙 🌝 🌞 ⭐ 🌟 💫 "
    "☄️ 🌊 🔥 ⚡ 💧 🌪️ 🌍 🚀 ✈️ 🚗 🚲 🛵 🏝️ 🏔️ 🗺️ 📍 🏠 💡 🔑 📱 💻 📷 📚 ✏️ "
    "💰 💎 🎓 👑 🕶️ 👟 👜 🛍️ ⏰ 🔔 🧸 🪄 🔮 🧿 ⚓ 🎒 "
    # 🚫 es la cara de "No molestar" (core/mood.dart): el unico de los seis
    # moods de la app cuyo pictograma no salia de ningun grupo tematico.
    "🚫"
)

# clave i18n de la pestana -> lista de emojis. "caras" se rellena solo.
PESTANAS = [
    ("caras", None),
    ("corazones", CORAZONES.split()),
    ("gestos", GESTOS.split()),
    ("animales", ANIMALES.split()),
    ("comida", COMIDA.split()),
    ("fiesta", FIESTA.split()),
    ("cosas", COSAS.split()),
]


def baja(url, binario=True):
    with urllib.request.urlopen(url, timeout=60) as r:
        return r.read() if binario else r.read().decode()


def arbol():
    """Todas las rutas del repositorio, en una sola peticion y cacheadas."""
    if not os.path.exists(CACHE_ARBOL):
        os.makedirs(os.path.dirname(CACHE_ARBOL), exist_ok=True)
        open(CACHE_ARBOL, "wb").write(baja(ARBOL))
    return json.load(open(CACHE_ARBOL))


def metadatos():
    """`carpeta -> metadata.json` de los 1595 emojis. Tarda un minuto la primera
    vez y luego sale de la cache; de aqui salen el glifo y el grupo."""
    if os.path.exists(CACHE_META):
        return json.load(open(CACHE_META))
    import concurrent.futures as cf

    rutas = [e["path"] for e in arbol()["tree"] if e["path"].endswith("metadata.json")]

    def uno(p):
        for _ in range(3):
            try:
                return p, json.loads(baja(BASE + urllib.parse.quote(p), False))
            except Exception:  # noqa: BLE001
                pass
        return p, None

    out = {}
    with cf.ThreadPoolExecutor(24) as ex:
        for p, j in ex.map(uno, rutas):
            if j:
                out[p.split("/")[1]] = j
    json.dump(out, open(CACHE_META, "w"))
    return out


def normaliza(g):
    """El mismo emoji se escribe con y sin selector de variacion (`FE0F`), y los
    tonos de piel no cuentan para saber de que emoji se trata."""
    return "".join(c for c in g if c != "️" and not (0x1F3FB <= ord(c) <= 0x1F3FF))


def png3d(carpeta, rutas3d):
    """La ruta del render 3D de esa carpeta. Los emojis con tono de piel llevan
    un nivel mas (`Default/3D/...`), asi que se prefiere ese."""
    ops = rutas3d.get(carpeta, [])
    if not ops:
        return None
    porDefecto = [p for p in ops if "/Default/" in p]
    return sorted(porDefecto or ops)[0]


def color(ruta):
    """El color con el que se pintan los chips de ese mood.

    Media de los pixeles **pesada por opacidad**: lo transparente no cuenta, y
    lo casi blanco o casi negro tampoco (el brillo especular y la sombra los
    lleva CUALQUIER render del set, asi que no distinguen un emoji de otro). Al
    final se le sube la saturacion y se le fija la luminosidad a una franja
    util: un chip lavado a partir de un gris se queda en gris.
    """
    txt = subprocess.run(
        ["magick", ruta, "-resize", "12x12!", "-depth", "8", "txt:-"],
        capture_output=True, text=True, check=True).stdout
    sr = sg = sb = peso = 0.0
    for linea in txt.splitlines()[1:]:
        if "srgba(" not in linea and "srgb(" not in linea:
            continue
        crudo = linea.split("(", 1)[1].split(")", 1)[0]
        n = [float(x.strip().rstrip("%")) for x in crudo.split(",")]
        r, g, b = n[0], n[1], n[2]
        a = n[3] if len(n) > 3 else 255.0
        if a <= 1.0:  # viene como 0..1
            a *= 255.0
        if a < 128:
            continue
        h, l, s = colorsys.rgb_to_hls(r / 255, g / 255, b / 255)
        if l > 0.93 or l < 0.10:
            continue
        p = (a / 255.0) * (0.25 + s)  # lo saturado manda sobre lo gris
        sr += r * p
        sg += g * p
        sb += b * p
        peso += p
    if peso == 0:
        return 0xFFFF6FA5  # rosa moodi: mejor eso que un chip gris
    h, l, s = colorsys.rgb_to_hls(sr / peso / 255, sg / peso / 255, sb / peso / 255)
    s = min(1.0, max(0.55, s * 1.35))
    l = min(0.62, max(0.42, l))
    r, g, b = colorsys.hls_to_rgb(h, l, s)
    return 0xFF000000 | (round(r * 255) << 16) | (round(g * 255) << 8) | round(b * 255)


def codepoints(glifo):
    """El nombre del fichero: los puntos de codigo en hexadecimal separados por
    guion, que es lo unico estable de un emoji (`1f525`, `2764-fe0f-200d-1f525`).
    En la app se calcula igual, asi que no hace falta llevar el nombre en el
    catalogo."""
    return "-".join(f"{ord(c):x}" for c in glifo)


def main():
    os.makedirs(OUT, exist_ok=True)
    meta = metadatos()

    rutas3d = {}
    for e in arbol()["tree"]:
        p = e["path"]
        if p.startswith("assets/") and "/3D/" in p and p.endswith(".png"):
            rutas3d.setdefault(p.split("/")[1], []).append(p)

    # glifo normalizado -> carpeta
    porGlifo = {}
    for carpeta, v in meta.items():
        g = v.get("glyph")
        if g:
            porGlifo.setdefault(normaliza(g), carpeta)

    caras = sorted(
        (v["glyph"], c) for c, v in meta.items()
        if v.get("group") == "Smileys & Emotion" and v.get("glyph")
    )
    sinCorazon = set(normaliza(x) for x in CORAZONES.split())
    listaCaras = [g for g, _ in caras if normaliza(g) not in sinCorazon]
    # Las conocidas primero (ver CARAS_PRIMERO) y el resto detras en su orden.
    # Se cruza contra lo que hay de verdad en el set en vez de fiarse de la
    # lista: si Fluent renombra o retira uno, sale del catalogo solo y no deja
    # un hueco. `dict.fromkeys` quita repetidos conservando el orden.
    orden = {}
    for i, g in enumerate(dict.fromkeys(CARAS_PRIMERO.split())):
        orden[normaliza(g)] = i
    listaCaras.sort(key=lambda g: (orden.get(normaliza(g), len(orden)),))

    pestanas = [(k, listaCaras if v is None else v) for k, v in PESTANAS]

    hechos, fallos, cat = {}, [], []
    for clave, glifos in pestanas:
        salida = []
        for g in glifos:
            n = normaliza(g)
            carpeta = porGlifo.get(n)
            ruta = png3d(carpeta, rutas3d) if carpeta else None
            if not ruta:
                fallos.append((clave, g, carpeta or "SIN CARPETA"))
                continue
            nombre = codepoints(g)
            destino = os.path.join(OUT, f"{nombre}.webp")
            if nombre not in hechos:
                cache = os.path.join(SRC, os.path.basename(ruta))
                if not os.path.exists(cache):
                    os.makedirs(SRC, exist_ok=True)
                    datos = baja(BASE + urllib.parse.quote(ruta))
                    if not datos.startswith(b"\x89PNG"):
                        fallos.append((clave, g, f"{ruta} no es un PNG"))
                        continue
                    open(cache, "wb").write(datos)
                subprocess.run(
                    ["magick", cache, "-trim", "+repage", "-filter", "Lanczos",
                     "-resize", f"{LADO}x{LADO}", "-background", "none",
                     "-gravity", "center", "-extent", f"{LADO}x{LADO}",
                     "-quality", str(CALIDAD), "-define", "webp:method=6",
                     "-strip", destino],
                    check=True)
                hechos[nombre] = color(cache)
            salida.append((g, nombre))
        cat.append((clave, salida))
        print(f"{clave:12s} {len(salida):4d} emojis")

    if fallos:
        print("\nNO se han podido resolver:")
        for c, g, e in fallos:
            print(f"  [{c}] {g!r}: {e}")

    total = sum(len(v) for _, v in cat)
    peso = sum(os.path.getsize(os.path.join(OUT, f)) for f in os.listdir(OUT) if f.endswith(".webp"))
    print(f"\n{total} emojis en {len(cat)} pestanas · {peso / 1024 / 1024:.2f} MB en disco")

    escribeDart(cat, hechos)
    print(f"catalogo -> {DART}")
    return 1 if fallos else 0


CABECERA = '''// GENERADO por tools/moods3d-assets.py — NO editar a mano.
//
// El catalogo de emojis 3D del creador de mood: renders de Fluent Emoji
// (Microsoft, licencia MIT) que viven en `assets/moods3d/` como WebP de 160 px.
// Procedencia, criterio de seleccion y por que WebP, en la cabecera del guion.
//
// De cada emoji se guardan dos cosas y ninguna mas: el propio caracter —que es
// lo que se escribe en `users.moodPropio.emoji`, sin tocar el modelo— y **su
// color**, sacado de sus pixeles al generarlo. El color viaja aqui porque los
// chips de mood se pintan con el (fondo lavado, borde, texto) y deducirlo en la
// app obligaria a decodificar la imagen antes de poder pintar un chip de 21 px.
//
// El nombre del fichero NO se guarda: sale del propio emoji con `rutaEmoji3d`.
library;

/// Una pestana del selector. `clave` es la de i18n (`emoji3dTabCaras`...).
class Emojis3dGrupo {
  const Emojis3dGrupo(this.clave, this.emojis);

  final String clave;
  final List<String> emojis;
}
'''


def escribeDart(cat, colores):
    ls = [CABECERA, "\n/// El catalogo, en el orden en que salen las pestanas.\n"]
    ls.append("const kEmojis3d = <Emojis3dGrupo>[\n")
    for clave, items in cat:
        ls.append(f"  Emojis3dGrupo('{clave}', <String>[\n")
        for i in range(0, len(items), 6):
            fila = " ".join(f"'{g}'," for g, _ in items[i:i + 6])
            ls.append(f"    {fila}\n")
        ls.append("  ]),\n")
    ls.append("];\n")
    ls.append("\n/// Color de cada emoji, sacado de sus propios pixeles.\n")
    ls.append("const kColores3d = <String, int>{\n")
    vistos = {}
    for _, items in cat:
        for g, nombre in items:
            vistos[g] = colores[nombre]
    for g, c in vistos.items():
        ls.append(f"  '{g}': 0x{c:08X},\n")
    ls.append("};\n")
    open(DART, "w").write("".join(ls))


if __name__ == "__main__":
    sys.exit(main())
