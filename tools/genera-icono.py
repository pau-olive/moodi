#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""EL ICONO DE LA APP: la misma «m» que se ve en la pantalla de entrada.

El dueño: *«la carátula ha de ser la del login»*. Hasta hoy la app llevaba el
icono de fábrica de Flutter — el pajarito azul — en Android, en iOS y en el
lanzador. Aquí se dibuja el de verdad, y se dibuja **con los mismos valores que
usa la pantalla**, no con una aproximación a ojo:

  · degradado `T.brandGradient` de `core/tokens.dart`: #9B5CFF -> #FF3E7F ->
    #FF8A3D, de la esquina de arriba a la izquierda a la de abajo a la derecha,
    con la parada del medio en 0,55;
  · la letra `m` en blanco, en **Poppins Bold**, que es la fuente de `T.display`;
  · esquinas redondeadas al mismo aire que el `T.brXl` del cuadrado del login.

Se generan los cinco tamaños de Android, el juego entero de iOS y el de 1024
que piden las dos tiendas para la ficha.

  python3 tools/genera-icono.py
"""
import os

from PIL import Image, ImageDraw, ImageFont

APP = str(__import__('pathlib').Path(__file__).resolve().parent.parent / 'app')
FUENTE = os.path.join(APP, 'assets/fonts/Poppins-Bold.ttf')

# Los tres colores del degradado y sus paradas, copiados de `tokens.dart`.
PARADAS = [(0.00, (0x9B, 0x5C, 0xFF)),
           (0.55, (0xFF, 0x3E, 0x7F)),
           (1.00, (0xFF, 0x8A, 0x3D))]


def _color(t):
    """El color del degradado en la posición `t` (0..1), interpolando."""
    for i in range(len(PARADAS) - 1):
        p0, c0 = PARADAS[i]
        p1, c1 = PARADAS[i + 1]
        if p0 <= t <= p1:
            k = 0 if p1 == p0 else (t - p0) / (p1 - p0)
            return tuple(round(a + (b - a) * k) for a, b in zip(c0, c1))
    return PARADAS[-1][1]


def icono(lado, redondeado=True, margen=0.0):
    """El icono, a `lado` píxeles.

    `margen` deja aire alrededor: iOS quiere el dibujo a sangre (0) y el icono
    adaptable de Android recorta un círculo, así que ahí hace falta margen o se
    come la letra.
    """
    # Se dibuja al cuádruple y se reduce: es la forma barata de que la curva de
    # las esquinas y el borde de la letra no salgan dentados.
    esc = 4
    n = lado * esc
    img = Image.new('RGBA', (n, n), (0, 0, 0, 0))

    # El degradado va en diagonal: para cada píxel, lo lejos que está de la
    # esquina de arriba a la izquierda medido sobre esa diagonal.
    grad = Image.new('RGB', (n, n))
    px = grad.load()
    for y in range(n):
        for x in range(n):
            px[x, y] = _color((x + y) / (2 * (n - 1)))

    lienzo = Image.new('L', (n, n), 0)
    d = ImageDraw.Draw(lienzo)
    m = int(n * margen)
    caja = [m, m, n - 1 - m, n - 1 - m]
    if redondeado:
        # 22,5 % del lado: el mismo aire que el cuadrado del login.
        d.rounded_rectangle(caja, radius=int((n - 2 * m) * 0.225), fill=255)
    else:
        d.rectangle(caja, fill=255)
    img.paste(grad, (0, 0), lienzo)

    # La «m», centrada de verdad: por la caja que ocupa, no por la línea base.
    dib = ImageDraw.Draw(img)
    tam = int((n - 2 * m) * 0.62)
    f = ImageFont.truetype(FUENTE, tam)
    x0, y0, x1, y1 = dib.textbbox((0, 0), 'm', font=f)
    dib.text(((n - (x1 - x0)) / 2 - x0, (n - (y1 - y0)) / 2 - y0),
             'm', font=f, fill=(255, 255, 255, 255))

    return img.resize((lado, lado), Image.LANCZOS)


def guarda(img, ruta, fondo=None):
    os.makedirs(os.path.dirname(ruta), exist_ok=True)
    if fondo is not None:
        # iOS no admite transparencia en los iconos: se aplana sobre blanco.
        plano = Image.new('RGB', img.size, fondo)
        plano.paste(img, (0, 0), img)
        plano.save(ruta)
    else:
        img.save(ruta)


# ── Android ────────────────────────────────────────────────────────────────
ANDROID = {'mdpi': 48, 'hdpi': 72, 'xhdpi': 96, 'xxhdpi': 144, 'xxxhdpi': 192}
for dpi, lado in ANDROID.items():
    guarda(icono(lado), f'{APP}/android/app/src/main/res/mipmap-{dpi}/ic_launcher.png')
print('Android: %d iconos' % len(ANDROID))

# ── iOS ────────────────────────────────────────────────────────────────────
IOS = [
    ('Icon-App-20x20@1x.png', 20), ('Icon-App-20x20@2x.png', 40), ('Icon-App-20x20@3x.png', 60),
    ('Icon-App-29x29@1x.png', 29), ('Icon-App-29x29@2x.png', 58), ('Icon-App-29x29@3x.png', 87),
    ('Icon-App-40x40@1x.png', 40), ('Icon-App-40x40@2x.png', 80), ('Icon-App-40x40@3x.png', 120),
    ('Icon-App-60x60@2x.png', 120), ('Icon-App-60x60@3x.png', 180),
    ('Icon-App-76x76@1x.png', 76), ('Icon-App-76x76@2x.png', 152),
    ('Icon-App-83.5x83.5@2x.png', 167),
    ('Icon-App-1024x1024@1x.png', 1024),
]
destino_ios = f'{APP}/ios/Runner/Assets.xcassets/AppIcon.appiconset'
if os.path.isdir(destino_ios):
    for nombre, lado in IOS:
        # iOS pone él las esquinas redondeadas: el fichero va CUADRADO. Si se
        # entrega ya redondeado, se ve un halo blanco en los cantos.
        guarda(icono(lado, redondeado=False), f'{destino_ios}/{nombre}', fondo=(255, 255, 255))
    print('iOS: %d iconos' % len(IOS))
else:
    print('iOS: no hay carpeta aqui (se genera en el Mac)')

# ── Web ────────────────────────────────────────────────────────────────────
#
# Los de la web estaban en ROSA PLANO, no con el degradado: el icono del
# navegador y el de la pantalla de inicio no se parecian al de la app. Se
# rehacen con el mismo dibujo que los demas.
#
# Los `maskable` van CUADRADOS y a sangre a proposito: Android les recorta la
# forma que quiera (circulo, cuadrado redondeado, gota) y si se entregan ya
# redondeados aparece un borde muerto alrededor.
WEB = [
    ('favicon.png', 32, True),
    ('icons/Icon-192.png', 192, True),
    ('icons/Icon-512.png', 512, True),
    ('icons/Icon-maskable-192.png', 192, False),
    ('icons/Icon-maskable-512.png', 512, False),
]
for nombre, lado, redondo in WEB:
    guarda(icono(lado, redondeado=redondo), f'{APP}/web/{nombre}')
print('Web: %d iconos' % len(WEB))

# ── El de 1024 para la ficha de las tiendas ────────────────────────────────
guarda(icono(1024, redondeado=False), 'moodi-icono-1024.png', fondo=(255, 255, 255))
print('ficha de tienda: moodi-icono-1024.png')
