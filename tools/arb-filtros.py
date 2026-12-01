#!/usr/bin/env python3
"""Anade las claves de los filtros nuevos a los cinco .arb, justo detras de
`filterCorona`, y quita las de los filtros que se han caido del catalogo."""
import io
import os
import re

RAIZ = os.path.expanduser("~/moodi/app/lib/l10n")

NUEVAS = {
    "es": {
        "filterComic": ("Comic", "Filtro de estilo: contraste y color muy subidos, vineta y grano; la foto entera cambia de aspecto."),
        "filterNeon": ("Neon", "Filtro de estilo: duotono violeta y cian con halo de luz."),
        "filterSueno": ("Sueno", "Filtro de estilo: pastel suave con halo y grano."),
        "filterAureola": ("Aureola", "Filtro de realidad aumentada: aro de angel flotando sobre la cabeza."),
    },
    "en": {
        "filterComic": ("Comic", "Style filter: heavy contrast and colour, vignette and grain."),
        "filterNeon": ("Neon", "Style filter: violet and cyan duotone with a light bloom."),
        "filterSueno": ("Dream", "Style filter: soft pastel with bloom and grain."),
        "filterAureola": ("Halo", "AR filter: an angel halo floating above the head."),
    },
    "ca": {
        "filterComic": ("Comic", "Filtre d'estil: contrast i color molt pujats, vinyeta i gra."),
        "filterNeon": ("Neo", "Filtre d'estil: duoto violeta i cian amb halo de llum."),
        "filterSueno": ("Somni", "Filtre d'estil: pastel suau amb halo i gra."),
        "filterAureola": ("Aureola", "Filtre de realitat augmentada: anell d'angel flotant sobre el cap."),
    },
    "fr": {
        "filterComic": ("BD", "Filtre de style : contraste et couleurs poussés, vignettage et grain."),
        "filterNeon": ("Néon", "Filtre de style : duoton violet et cyan avec halo lumineux."),
        "filterSueno": ("Rêve", "Filtre de style : pastel doux avec halo et grain."),
        "filterAureola": ("Auréole", "Filtre de réalité augmentée : auréole d'ange au-dessus de la tête."),
    },
    "it": {
        "filterComic": ("Fumetto", "Filtro di stile: contrasto e colore spinti, vignettatura e grana."),
        "filterNeon": ("Neon", "Filtro di stile: duotono viola e ciano con alone di luce."),
        "filterSueno": ("Sogno", "Filtro di stile: pastello morbido con alone e grana."),
        "filterAureola": ("Aureola", "Filtro di realta aumentata: aureola d'angelo sopra la testa."),
    },
}

# Filtros que ya no existen: sus adornos eran dibujos a mano y no habia pieza
# libre decente para rehacerlos.
FUERA = ["filterCuernos", "filterBigote", "filterPerrito"]


def bloque(clave, valor, descripcion, con_descripcion):
    """El .arb plantilla (`app_es.arb`) lleva un `@clave` con la descripcion
    detras de cada texto; las traducciones NO, ahi solo va el par clave/valor."""
    linea = f'  "{clave}": "{valor}",\n'
    if not con_descripcion:
        return linea
    return linea + f'  "@{clave}": {{\n    "description": "{descripcion}"\n  }},\n'


for idioma, claves in NUEVAS.items():
    ruta = os.path.join(RAIZ, f"app_{idioma}.arb")
    texto = io.open(ruta, encoding="utf-8").read()
    if '"filterAureola"' in texto:
        print(f"{idioma}: ya estaba hecho")
        continue
    plantilla = '"@filterCorona"' in texto

    for clave in FUERA:
        if plantilla:
            patron = re.compile(
                r'\n  "' + clave + r'": ".*?",\n  "@' + clave + r'": \{.*?\n  \},', re.S)
        else:
            patron = re.compile(r'\n  "' + clave + r'": ".*?",')
        nuevo, n = patron.subn("", texto)
        if n:
            texto = nuevo
        else:
            print(f"  aviso: no estaba {clave} en {idioma}")

    if plantilla:
        ancla = re.search(r'\n  "@filterCorona": \{.*?\n  \},\n', texto, re.S)
    else:
        ancla = re.search(r'\n  "filterCorona": ".*?",\n', texto)
    if not ancla:
        raise SystemExit(f"no encuentro filterCorona en {ruta}")
    inserto = "".join(bloque(k, v[0], v[1], plantilla) for k, v in claves.items())
    texto = texto[: ancla.end()] + inserto + texto[ancla.end():]
    io.open(ruta, "w", encoding="utf-8").write(texto)
    print(f"{idioma}: +{len(claves)} claves")
