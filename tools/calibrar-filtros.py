#!/usr/bin/env python3
"""Banco de pruebas de la colocacion de las piezas de los filtros.

Replica EXACTAMENTE la matriz de `_pegar` de `app/lib/core/filtros.dart` en
Python y compone las piezas sobre un fotograma real con los landmarks reales
(/tmp/frame.png + /tmp/landmarks.json, que deja `dump-landmarks.mjs`). Asi se
pueden afinar posiciones, tamanos y sombras en segundos en vez de recompilar
Flutter en cada intento; cuando los numeros estan bien, se copian al Dart.

    node qa/dump-landmarks.mjs        # deja /tmp/frame.png y /tmp/landmarks.json
    python3 tools/calibrar-filtros.py corona [segundo]   # y mira /tmp/hoja.png

Cada hoja sale con la MISMA cara en seis posturas (girada a los dos lados,
media vuelta a cada lado, de frente y ladeada) y recortada a la cabeza a
resolucion nativa, que es la unica forma de ver si un adorno esta puesto donde
toca. El segundo argumento es el instante del bucle de animacion.
"""
import json
import math
import sys

import numpy as np
from PIL import Image, ImageFilter

import os

# Se pueden apuntar a otro fotograma (`FRAME=... LM=... python3 ...`) para
# calibrar sobre una cara ya ladeada de verdad en vez de inclinarla a mano.
FRAME = os.environ.get("FRAME", "/tmp/frame.png")
LM = os.environ.get("LM", "/tmp/landmarks.json")
PIEZAS = str(__import__("pathlib").Path(__file__).resolve().parent.parent / "app" / "assets" / "filtros")

MP_SIEN_I, MP_SIEN_D, MP_FRENTE, MP_BARBILLA = 234, 454, 10, 152

DIST_CAMARA = 4.2
SIGNO_GIRO = -1.0
SIGNO_CABECEO = -1.0


def pose(puntos, giro, cabeceo, forzar_giro=None, forzar_cabeceo=None,
         forzar_incl=None):
    a = np.array(puntos[MP_SIEN_I], float)
    b = np.array(puntos[MP_SIEN_D], float)
    v = b - a
    if v[0] < 0:
        v = -v
    incl = math.atan2(v[1], v[0]) if forzar_incl is None else forzar_incl
    radio = np.linalg.norm(v) / 2
    medio = (a + b) / 2
    arriba = np.array([math.sin(incl), -math.cos(incl)])
    centro = medio + arriba * (radio * 0.18)
    g = giro if forzar_giro is None else forzar_giro
    p = cabeceo if forzar_cabeceo is None else forzar_cabeceo
    return dict(centro=centro, radio=radio, incl=incl,
                giro=g * SIGNO_GIRO, cabeceo=p * SIGNO_CABECEO)


def rz(a):
    c, s = math.cos(a), math.sin(a)
    return np.array([[c, -s, 0, 0], [s, c, 0, 0], [0, 0, 1, 0], [0, 0, 0, 1]], float)


def rx(a):
    c, s = math.cos(a), math.sin(a)
    return np.array([[1, 0, 0, 0], [0, c, -s, 0], [0, s, c, 0], [0, 0, 0, 1]], float)


def ry(a):
    c, s = math.cos(a), math.sin(a)
    return np.array([[c, 0, s, 0], [0, 1, 0, 0], [-s, 0, c, 0], [0, 0, 0, 1]], float)


def tr(x, y, z):
    m = np.eye(4)
    m[0, 3], m[1, 3], m[2, 3] = x, y, z
    return m


def matriz(po, x, y, z, giro_propio, inclina_propia, escala):
    d = po["radio"] * DIST_CAMARA
    persp = np.eye(4)
    persp[3, 2] = 1 / d
    m = tr(po["centro"][0], po["centro"][1], 0) @ persp
    m = m @ rz(po["incl"]) @ rx(po["cabeceo"]) @ ry(po["giro"])
    m = m @ tr(x * po["radio"], -y * po["radio"], -z * po["radio"])
    m = m @ rz(giro_propio) @ rx(inclina_propia)
    m = m @ np.diag([escala, escala, escala, 1.0])
    return m


def proyecta(m, p):
    v = m @ np.array([p[0], p[1], 0, 1.0])
    return (v[0] / v[3], v[1] / v[3])


def homografia(src, dst):
    """Coeficientes que quiere PIL: mapean el destino al origen."""
    A, B = [], []
    for (sx, sy), (dx, dy) in zip(src, dst):
        A.append([dx, dy, 1, 0, 0, 0, -sx * dx, -sx * dy])
        B.append(sx)
        A.append([0, 0, 0, dx, dy, 1, -sy * dx, -sy * dy])
        B.append(sy)
    return np.linalg.solve(np.array(A, float), np.array(B, float))


def pegar(base, pieza, po, x, y, z, ancho, ancla=(0.5, 0.5),
          giro_propio=0.0, inclina_propia=0.0, opacidad=1.0,
          sombra=0.0, sombra_desp=(0.0, -0.10), giro_gastado=0.0):
    """Mismo contrato que `_pegar` en Dart. `sombra` > 0 dibuja antes la
    silueta de la pieza en negro, difuminada y un poco mas abajo/atras: es la
    sombra de contacto que hace que el adorno se apoye en vez de flotar."""
    w, h = pieza.size
    escala = ancho * po["radio"] / w
    ox, oy = -w * ancla[0], -h * ancla[1]
    esquinas = [(ox, oy), (ox + w, oy), (ox + w, oy + h), (ox, oy + h)]

    def quad(dx, dy, dz, extra):
        po2 = dict(po)
        po2["giro"] = po["giro"] - giro_gastado
        m = matriz(po2, x + dx, y + dy, z + dz, giro_propio, inclina_propia,
                   escala * extra)
        return [proyecta(m, p) for p in esquinas]

    if sombra > 0:
        # La silueta se arma banda a banda: negro puro en RGB y el alfa de la
        # pieza difuminado. (Difuminar la RGBA entera y luego tocar el alfa
        # dejaba un recuadro gris, que era peor que no poner sombra.)
        neg = Image.new("L", pieza.size, 0)
        alfa = pieza.getchannel("A").filter(ImageFilter.GaussianBlur(w * 0.09))
        alfa = alfa.point(lambda v: int(v * sombra))
        silueta = Image.merge("RGBA", (neg, neg, neg, alfa))
        _quad_paste(base, silueta, quad(sombra_desp[0], sombra_desp[1], -0.05, 0.97))

    if opacidad < 1:
        a = pieza.getchannel("A").point(lambda v: int(v * opacidad))
        pieza = pieza.copy()
        pieza.putalpha(a)
    _quad_paste(base, pieza, quad(0, 0, 0, 1.0))


def _quad_paste(base, pieza, dst):
    w, h = pieza.size
    src = [(0, 0), (w, 0), (w, h), (0, h)]
    coef = homografia(src, dst)
    capa = pieza.transform(base.size, Image.PERSPECTIVE, coef,
                           resample=Image.BICUBIC)
    base.alpha_composite(capa)


def cargar(nombre):
    return Image.open(f"{PIEZAS}/{nombre}.png").convert("RGBA")


def escena(po, dibujar):
    base = Image.open(FRAME).convert("RGBA")
    dibujar(base, po)
    return base


def recorte_cabeza(im, po):
    """Un cuadro apretado alrededor de la cabeza, a resolucion nativa: mirar
    hojas de 360 px de ancho no sirve para decidir si un adorno esta bien
    puesto, no se ve nada."""
    cx, cy = po["centro"]
    r = po["radio"]
    caja = (int(cx - 3.0 * r), int(cy - 3.6 * r), int(cx + 3.0 * r), int(cy + 2.6 * r))
    caja = (max(0, caja[0]), max(0, caja[1]), min(im.width, caja[2]), min(im.height, caja[3]))
    return im.crop(caja)


def hoja(imgs, etiquetas, destino):
    from PIL import ImageDraw
    alto = max(i.height for i in imgs)
    an = max(i.width for i in imgs)
    out = Image.new("RGB", (an * len(imgs), alto + 22), (24, 24, 30))
    d = ImageDraw.Draw(out)
    for i, im in enumerate(imgs):
        out.paste(im.convert("RGB"), (i * an, 22))
        d.text((i * an + 6, 5), etiquetas[i], fill=(150, 255, 190))
    out.save(destino)
    print(destino, etiquetas)


# ── Los filtros, con los mismos numeros que el Dart ────────────────────────

def reglas(base, po, t=0.0):
    """Diagnostico: marca el centro del craneo y una escalera de alturas en
    unidades de radio, para ver de un vistazo a que altura esta el pelo."""
    from PIL import ImageDraw
    d = ImageDraw.Draw(base)
    for y in [-0.6, -0.3, 0, 0.3, 0.6, 0.9, 1.1, 1.3, 1.5, 1.8, 2.1]:
        m = matriz(po, 0, y, 0, 0, 0, 1)
        p0 = proyecta(m, (-po["radio"] * 1.3, 0))
        p1 = proyecta(m, (po["radio"] * 1.3, 0))
        d.line([p0, p1], fill=(0, 255, 128, 255), width=2)
        d.text((p1[0] + 4, p1[1] - 7), f"{y:+.1f}", fill=(0, 255, 128, 255))
    for x in [-1.3, -1, 0, 1, 1.3]:
        m = matriz(po, x, 0, 0, 0, 0, 1)
        d.line([proyecta(m, (0, -po["radio"] * 2.1)),
                proyecta(m, (0, po["radio"] * 0.7))], fill=(255, 64, 128, 255), width=2)


GIRO_VISTA = math.radians(32)
UMBRAL = 0.20


def vista3d(nombre, giro):
    """Misma regla que en Dart: se elige la vista renderizada segun hacia
    donde mire la cabeza y se devuelve el giro que YA lleva dentro.

    `giro` es el de la pose (ya con SIGNO_GIRO aplicado), y lo que se devuelve
    esta en ese mismo convenio: si no, al restarlo el adorno gira el doble en
    vez de la mitad. Estaba mal y por eso las vistas laterales salian de canto.
    """
    if giro < -UMBRAL:
        return cargar(nombre + "-izq"), -GIRO_VISTA
    if giro > UMBRAL:
        return cargar(nombre + "-der"), GIRO_VISTA
    return cargar(nombre + "-frente"), 0.0


def corona(base, po, t=0.0):
    img, gastado = vista3d("corona", po["giro"])
    pegar(base, img, po, 0, 1.16 + math.sin(t * 1.9) * 0.020, 0.02, 2.45,
          ancla=(0.5, 0.86), giro_propio=math.sin(t * 1.55) * 0.045,
          sombra=0.34, giro_gastado=gastado)


def orejas(base, po, t=0.0):
    img, gastado = vista3d("orejas-conejo", po["giro"])
    pegar(base, img, po, 0, 1.14, -0.02, 1.95,
          ancla=(0.5, 0.97), giro_propio=math.sin(t * 1.75) * 0.055,
          sombra=0.26, giro_gastado=gastado)


def gafas(base, po, t=0.0):
    img, gastado = vista3d("gafas", po["giro"])
    pegar(base, img, po, 0, 0.02, 0.62, 2.20, sombra=0.20,
          sombra_desp=(0, -0.05), giro_gastado=gastado)


def auriculares(base, po, t=0.0):
    img, gastado = vista3d("auriculares", po["giro"])
    pegar(base, img, po, 0, 0.52 + math.sin(t * 3.1) * 0.018, -0.05, 3.95,
          ancla=(0.5, 0.5), sombra=0.24, giro_gastado=gastado)


def sombrero(base, po, t=0.0):
    img, gastado = vista3d("sombrero", po["giro"])
    pegar(base, img, po, 0, 0.94 + math.sin(t * 1.7) * 0.018, 0.02, 2.05,
          ancla=(0.5, 0.95), giro_propio=math.sin(t * 1.35) * 0.05,
          sombra=0.32, giro_gastado=gastado)


def aureola(base, po, t=0.0):
    img, gastado = vista3d("aureola", po["giro"])
    pegar(base, img, po, 0, 2.05 + math.sin(t * 1.5) * 0.07, -0.10, 1.80,
          inclina_propia=1.05, giro_gastado=gastado)


def corazones(base, po, t=0.0):
    for lado in (-1.0, 1.0):
        latido = 1 + 0.11 * math.sin(t * 3.4 + (math.pi if lado > 0 else 0))
        pegar(base, cargar("corazon"), po, lado * 0.40, 0.02, 0.66, 0.58 * latido,
              giro_propio=lado * 0.12, sombra=0.22, sombra_desp=(0, -0.04))
    pegar(base, cargar("brillos"), po, 0.92, 0.86, 0.40, 0.44,
          giro_propio=t * 0.6, opacidad=0.75 + 0.25 * math.sin(t * 2.2))


def flores(base, po, t=0.0):
    nombres = ["flor-cerezo", "flor-margarita", "flor-roseton", "flor-margarita", "flor-cerezo"]
    tam = [0.38, 0.46, 0.55, 0.46, 0.38]
    for i in range(5):
        u = (i / 4) * 2 - 1
        ang = u * 1.15
        pegar(base, cargar(nombres[i]), po,
              math.sin(ang) * 1.02, math.cos(ang) * 1.42, 0.16, tam[i],
              giro_propio=ang * 0.7 + math.sin(t * 1.9 + i) * 0.07,
              sombra=0.20, sombra_desp=(0, -0.05))


DIBUJOS = dict(reglas=reglas, corona=corona, orejas=orejas, gafas=gafas,
               auriculares=auriculares, sombrero=sombrero, aureola=aureola,
               corazones=corazones, flores=flores)

if __name__ == "__main__":
    d = json.load(open(LM))
    puntos = d["puntos"]
    modo = sys.argv[1] if len(sys.argv) > 1 else "corona"
    # Las tres posturas que pide el dueno (de frente, girada y ladeada) mas los
    # medios giros, que es donde se cambia de vista renderizada.
    posturas = [
        (-0.85, 0.0, "girada izq"),
        (-0.40, 0.0, "medio izq"),
        (0.0, 0.0, "de frente"),
        (0.40, 0.0, "medio der"),
        (0.85, 0.0, "girada der"),
    ]
    # Con una cara ladeada de verdad (FRAME/LM apuntando a ella) no hay que
    # inclinar nada a mano: la inclinacion sale ya de sus sienes.
    if os.environ.get("LADEADA"):
        posturas = [(-0.5, None, "girada"), (0.0, None, "de frente"), (0.5, None, "girada")]
    if modo == "reglas":
        posturas = [(0.0, 0.0, "de frente")]
    t = float(sys.argv[2]) if len(sys.argv) > 2 else 0.0
    imgs, etiquetas = [], []
    for g, incl, nombre in posturas:
        po = pose(puntos, d["giro"], d["cabeceo"], forzar_giro=g, forzar_incl=incl)
        base = Image.open(FRAME).convert("RGBA")
        DIBUJOS[modo](base, po, t)
        imgs.append(recorte_cabeza(base, po))
        etiquetas.append(nombre)
    hoja(imgs, etiquetas, "/tmp/hoja.png")
