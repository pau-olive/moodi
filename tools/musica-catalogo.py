#!/usr/bin/env python3
"""Construye el CATALOGO GRANDE de musica de moodi. Dos fuentes, licencia limpia.

Por que existe
--------------
El selector de musica tenia dos cosas y ninguna daba variedad: 46 pistas
metidas dentro del paquete (`assets/musica/`, 28 MB de APK) y una busqueda
contra Openverse que devuelve 20 resultados por pagina como mucho y que indexa
**Freesound**, que es un banco de EFECTOS DE SONIDO, no de canciones. El
encargo pedia "todo tipo de musica gratis y legal, aunque sea una chapuza,
pero que suene en la app con la historia".

La chapuza es esta: se pesca de dos catalogos que no piden clave, se recorta
cada pista a un minuto con ffmpeg, el mp3 se deja en la carpeta de la landing
—que ya es publica, ya va por HTTPS y ya sirve peticiones Range— y al lado se
escribe un `catalogo.json`. La app se baja ese JSON al abrir el selector (unos
cientos de kB) y los mp3 solo cuando suenan. **En el paquete de la app no
entra ni un fichero nuevo.**

Las dos fuentes, y por que estas
--------------------------------
1. **Incompetech** (Kevin MacLeod, incompetech.com). ~1.442 piezas, TODAS con
   la misma licencia **CC-BY 4.0**, canciones enteras (mediana ~3 min) y con
   metadatos que aqui valen oro: genero, ANIMO ("feel"), bpm e instrumentos.
   Su propio `llms.txt` publica el catalogo en JSON y bendice la descarga en
   lote. Es el nucleo de calidad.
2. **Internet Archive** (colecciones `netlabels`, `audio_music`, `musopen`).
   Decenas de miles de pistas, sin clave ni cupo, pero con licencia POR ITEM:
   hay que filtrar. Es la variedad.

Lo que se descarto, y por que (comprobado el 21-ago-2026):
  * **Pixabay**: no tiene endpoint de audio, sus terminos prohiben la copia en
    lote y la clausula "Standalone" prohibe justo este uso.
  * **Jamendo**: sus terminos de API reservan el uso comercial a un acuerdo de
    pago, y la mayoria del catalogo es BY-NC-ND.
  * **Free Music Archive**: cerro su API y prohibe el enlace directo.
  * **Musopen**: 403 de Cloudflare, y 5 descargas al dia en el plan gratis.
    Lo suyo esta espejado en Internet Archive, que si se deja.
  * **ccMixter**: 10.288 pistas comerciales, pero exige `Referer` y su sitio no
    tiene TLS. Queda como reserva si hiciera falta mas volumen.

Licencias: que entra y que no
-----------------------------
Entra:
  * `publicdomain/zero` (CC0) y `publicdomain/mark` -> sin condiciones.
  * `licenses/by/*` (CC-BY) -> hay que citar al autor.

NO entra:
  * `nc` (no comercial): moodi aspira a ser un producto.
  * `nd` (sin obra derivada): recortar a un minuto y montarlo sobre una foto ES
    obra derivada.
  * **`sa` (CompartirIgual), a proposito.** Es la decision menos obvia: CC-BY-SA
    permite el uso comercial, asi que "cabria". Pero obliga a publicar la obra
    derivada bajo la misma licencia, y la obra derivada aqui es LA HISTORIA DEL
    USUARIO. Meter SA seria decidir por el la licencia de sus fotos sin
    contarselo. Se pierden unas 2.400 referencias de Internet Archive y se
    duerme tranquilo.

Y la linea que no se cruza: **nada de musica comercial**. Ni una cancion
conocida, ni de artista conocido, ni de sello. Que Instagram o TikTok lo hagan
no es un precedente: ellos pagan licencias millonarias a las discograficas.

Uso
---
    python3 tools/musica-catalogo.py                    # las dos fuentes
    python3 tools/musica-catalogo.py --fuente incompetech
    python3 tools/musica-catalogo.py --grupo chill --grupo jazz
    python3 tools/musica-catalogo.py --por-grupo 40
    python3 tools/musica-catalogo.py --seco             # que cogeria, sin bajar

Es reejecutable: lo que ya esta en disco y en el JSON no se vuelve a bajar.
"""
import argparse
import json
import os
import re
import subprocess
import sys
import time
import unicodedata
import urllib.parse
import urllib.request
from concurrent.futures import ThreadPoolExecutor

RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(RAIZ, "landing", "musica")
BASE_PUBLICA = "https://bemoodi.com/musica"
UA = "moodi-catalogo/1.0 (+https://bemoodi.com)"

# Segundos que se guardan de cada pista. El fragmento que se puede pegar a una
# historia son 30 s como mucho (`kMusicaFragmentoMax`), asi que con 60 s sobra
# para poder elegir DONDE empieza sin arrastrar canciones de 40 MB. A 128 kbps
# cada pista pesa ~950 kB.
SEGUNDOS = 60
# Se empieza pasado el arranque: casi ninguna cancion entra a saco en el
# segundo 0, y una pista con quince segundos de silencio delante parece rota.
DESDE = 25

# ── Los grupos ──────────────────────────────────────────────────────────────
# Son a la vez la ETIQUETA que ve el usuario en el selector y, para Internet
# Archive, la consulta con la que se pesca.
GRUPOS = {
    "chill":       "lofi OR chillout OR downtempo OR chill OR mellow OR relax",
    "ambiente":    "ambient OR drone OR meditation OR soundscape OR atmospheric",
    "piano":       "piano OR keyboard OR pianoforte",
    "clasica":     "classical OR baroque OR symphony OR sonata OR orchestra OR mozart OR bach",
    "electronica": "electronic OR techno OR house OR synth OR idm OR electro OR trance",
    "jazz":        "jazz OR blues OR swing OR soul OR ragtime",
    "rock":        "rock OR indie OR punk OR garage OR metal",
    "urbano":      '"hip hop" OR rap OR beats OR funk OR breakbeat OR dub',
    "fiesta":      'dance OR disco OR party OR upbeat OR "drum and bass" OR groove',
    "cine":        "cinematic OR soundtrack OR orchestral OR epic OR trailer OR score",
    "acustica":    "acoustic OR guitar OR folk OR bluegrass OR country",
    "mundo":       "world OR latin OR reggae OR afro OR flamenco OR celtic OR tango",
}

# El ANIMO. Incompetech lo trae de fabrica en su campo `feel`; es lo unico que
# hace posible ofrecer "musica alegre" y no solo "musica de rock". Las pistas
# de Internet Archive no lo traen y se quedan sin animo: preferible a
# inventarselo por el titulo.
ANIMOS = {
    "tranquilo":  ("Relaxed", "Calming", "Calm"),
    "alegre":     ("Bright", "Bouncy", "Uplifting", "Humorous"),
    "marchoso":   ("Grooving", "Driving", "Action"),
    "intenso":    ("Intense", "Aggressive", "Epic"),
    "oscuro":     ("Dark", "Somber"),
    "misterioso": ("Mysterious", "Mystical", "Eerie", "Unnerving", "Suspenseful"),
}
_ANIMO_DE = {f.lower(): a for a, fs in ANIMOS.items() for f in fs}

# Genero de Incompetech (`genre.json`) -> grupo de moodi.
GENERO_INCOMPETECH = {
    "4": "clasica", "5": "acustica", "7": "electronica", "13": "electronica",
    "22": "cine", "20": "cine", "23": "cine", "10": "cine",
    "11": "jazz", "3": "jazz",
    "19": "rock",
    "8": "urbano", "26": "urbano",
    "6": "fiesta", "15": "fiesta", "21": "fiesta", "14": "fiesta",
    "9": "fiesta", "16": "fiesta",
    "25": "mundo", "2": "mundo", "12": "mundo", "18": "mundo",
    "24": "ambiente",
}

COLECCIONES = "collection:netlabels OR collection:audio_music OR collection:musopen"

# Descargas mínimas que tiene que tener un item de Internet Archive para
# entrar. Ver el comentario de `buscar_ia`.
MINIMO_DESCARGAS = 2000

# El filtro de licencia va DENTRO de la consulta, no despues. Filtrando en
# casa, de cada 100 items que traia la busqueda sobrevivian 3. Aqui el buscador
# de Internet Archive ya devuelve solo lo aprovechable. `by-sa` NO esta (ver
# arriba) y las combinaciones `nc`/`nd` no empiezan por estas rutas, asi que no
# entran; aun asi `licencia_de` lo vuelve a comprobar en casa.
FILTRO_LICENCIA = r"licenseurl:(*publicdomain* OR *licenses\/by\/*)"

LICENCIAS = {
    "publicdomain/zero": ("CC0", "Dominio p\u00fablico (CC0 1.0)", False),
    "publicdomain/mark": ("PD", "Dominio p\u00fablico", False),
    "licenses/by/": ("CC-BY", "Creative Commons Atribuci\u00f3n", True),
}


def licencia_de(url):
    """(codigo, nombre, exige_atribucion), o None si esa licencia no vale."""
    if not url:
        return None
    u = url.lower()
    # Primero los NO: `by-nc-sa` contiene `by-` y colaria si se mirase al reves.
    if "-nc" in u or "-nd" in u or "-sa" in u or "/nc" in u:
        return None
    for trozo, dato in LICENCIAS.items():
        if trozo in u:
            return dato
    return None


def pide(url, intentos=3):
    for i in range(intentos):
        try:
            req = urllib.request.Request(url, headers={"User-Agent": UA})
            with urllib.request.urlopen(req, timeout=45) as r:
                return json.load(r)
        except Exception as e:
            if i == intentos - 1:
                print(f"   ! {url[:70]}… {e}", file=sys.stderr)
                return None
            time.sleep(2 + 3 * i)


def limpia_titulo(s):
    s = re.sub(r"\.(mp3|ogg|flac|wav)$", "", (s or "").strip(), flags=re.I)
    # El "03 - " y el "01 " de delante: son el numero de corte de un disco
    # subido a granel, y en el selector delatan que eso no es una cancion
    # elegida sino el trozo de un volcado.
    s = re.sub(r"^\d{1,2}\s*[-._)]?\s+", "", s)
    s = re.sub(r"\s+", " ", s.replace("_", " ")).strip()
    return s[:70]


def slug(s):
    s = unicodedata.normalize("NFKD", s).encode("ascii", "ignore").decode()
    return re.sub(r"[^a-zA-Z0-9]+", "-", s).strip("-").lower()[:52] or "pista"


# ── Fuente 1 · Incompetech ──────────────────────────────────────────────────

def candidatos_incompetech(grupos, por_grupo):
    """El catalogo entero de Kevin MacLeod, repartido por genero y con animo."""
    piezas = pide("https://incompetech.com/music/royalty-free/pieces.json")
    if not piezas:
        return []
    por = {g: [] for g in grupos}
    for p in piezas:
        grupo = GENERO_INCOMPETECH.get(str(p.get("genre")), "cine")
        feel = [f.strip() for f in (p.get("feel") or "").split(",") if f.strip()]
        animo = next((_ANIMO_DE[f.lower()] for f in feel if f.lower() in _ANIMO_DE), "")
        instr = p.get("instruments") or ""
        # Un solo piano con animo tranquilo es "piano" aunque Incompetech lo
        # tenga clasificado de banda sonora: en el selector, "piano" es lo que
        # la gente busca cuando quiere algo asi.
        if "piano" in instr.lower() and len(instr.split(",")) <= 2:
            grupo = "piano"
        elif animo == "tranquilo" and grupo in ("cine", "ambiente", "electronica"):
            grupo = "chill"
        if grupo not in por:
            continue
        titulo = limpia_titulo(p.get("title"))
        if not titulo:
            continue
        por[grupo].append({
            "id": "km-" + slug(titulo),
            "titulo": titulo,
            "artista": "Kevin MacLeod",
            "grupo": grupo,
            "animo": animo,
            "lic": "CC-BY",
            "licNombre": "Creative Commons Atribuci\u00f3n 4.0",
            "atribuir": True,
            # El texto de atribucion que exige Incompetech, literal. No es
            # negociable ni se reescribe "mas bonito": lo pide asi su licencia.
            "credito": f"Music: {titulo} by Kevin MacLeod (incompetech.com), "
                       "Licensed under Creative Commons: By Attribution 4.0",
            "origen": "https://incompetech.com/music/royalty-free/music.html",
            "tags": " ".join(x for x in (instr, ", ".join(feel), p.get("description") or "") if x)[:180],
            "_url": "https://incompetech.com/music/royalty-free/mp3-royaltyfree/"
                    + urllib.parse.quote(p["filename"]),
        })
    out = []
    for g, lista in por.items():
        # Barajado estable: el mismo catalogo da siempre el mismo reparto, pero
        # no salen las 40 del mismo disco por orden alfabetico.
        lista.sort(key=lambda x: slug(x["titulo"])[::-1])
        out.extend(lista[: por_grupo])
    return out


# ── Fuente 2 · Internet Archive ─────────────────────────────────────────────

def buscar_ia(consulta, cuantos):
    q = f"mediatype:audio AND ({COLECCIONES}) AND {FILTRO_LICENCIA} AND ({consulta})"
    # `downloads` y `avg_rating` son el ÚNICO filtro de calidad que hay aquí.
    # Internet Archive no cura nada: en `netlabels` conviven discos que se ha
    # bajado media internet y maquetas que no ha oído nadie, y sin este corte
    # el catálogo se llena de relleno. Es exactamente lo que pedía el encargo:
    # mejor 200 que apetezca poner que 2.000 de relleno.
    campos = "".join(f"&fl%5B%5D={c}" for c in
                     ("identifier", "title", "creator", "licenseurl", "downloads", "avg_rating"))
    out, vistos_autor, pagina = [], {}, 1
    # Se piden mas de los que hacen falta porque muchos items se caen luego:
    # sin mp3 aprovechable, o del mismo autor que ya tiene dos.
    while len(out) < cuantos * 3 and pagina <= 4:
        url = (f"https://archive.org/advancedsearch.php?q={urllib.parse.quote(q)}"
               f"{campos}&rows=100&page={pagina}&output=json&sort%5B%5D=downloads+desc")
        d = pide(url)
        if not d or "response" not in d or not d["response"]["docs"]:
            break
        for doc in d["response"]["docs"]:
            lic = licencia_de(doc.get("licenseurl"))
            if not lic:
                continue
            autor = doc.get("creator") or ""
            if isinstance(autor, list):
                autor = autor[0] if autor else ""
            # Sin autor de verdad no entra: no hay a quien citar, y en la ficha
            # de la cancion "Internet Archive" o "Various Artists" no es nadie.
            if autor.strip().lower() in ("", "internet archive", "various artists",
                                         "unknown", "unknown artist", "va"):
                continue
            # Tope de dos items por autor: sin esto un netlabel prolifico se
            # come el grupo entero y "variedad" deja de significar nada.
            clave = autor.lower().strip()
            if clave and vistos_autor.get(clave, 0) >= 2:
                continue
            vistos_autor[clave] = vistos_autor.get(clave, 0) + 1
            # El corte de popularidad. 2.000 descargas no es "famoso", pero sí
            # es "alguien lo ha buscado y se lo ha llevado": basta para separar
            # lo que se escucha de lo que sólo está subido.
            try:
                bajadas = int(doc.get("downloads") or 0)
            except (TypeError, ValueError):
                bajadas = 0
            if bajadas < MINIMO_DESCARGAS:
                continue
            doc["_lic"], doc["_autor"] = lic, autor or "Internet Archive"
            doc["_bajadas"] = bajadas
            out.append(doc)
        pagina += 1
    return out


def pistas_de_item(item, max_por_item=2):
    """Los mp3 aprovechables: ni cortes de 10 s ni charlas de media hora."""
    d = pide(f"https://archive.org/metadata/{item['identifier']}")
    if not d or not d.get("files"):
        return []
    out = []
    for f in d["files"]:
        if "MP3" not in (f.get("format") or "").upper():
            continue
        try:
            dur = float(f.get("length") or 0)
        except (TypeError, ValueError):
            # Algunos vienen como "3:45" en vez de en segundos.
            try:
                dur = sum(float(p) * 60 ** i
                          for i, p in enumerate(reversed(str(f.get("length")).split(":"))))
            except ValueError:
                dur = 0
        if not (45 <= dur <= 900):
            continue
        nombre = limpia_titulo(f.get("title") or f.get("name"))
        if nombre:
            out.append({"nombre": nombre,
                        "url": f"https://archive.org/download/{item['identifier']}/"
                               + urllib.parse.quote(f["name"])})
        if len(out) >= max_por_item:
            break
    return out


def candidatos_ia(grupos, por_grupo, hilos):
    out = []
    for nombre in grupos:
        items = buscar_ia(GRUPOS[nombre], por_grupo)
        print(f"   [ia:{nombre}] {len(items)} items con licencia buena")
        del_grupo = []
        with ThreadPoolExecutor(max_workers=hilos) as ex:
            for item, pistas in zip(items, ex.map(pistas_de_item, items)):
                for p in pistas:
                    del_grupo.append({
                        "id": f"ia-{slug(item['identifier'])[:34]}-{slug(p['nombre'])[:20]}",
                        "titulo": p["nombre"],
                        "artista": limpia_titulo(item["_autor"]),
                        "grupo": nombre,
                        "animo": "",
                        "lic": item["_lic"][0],
                        "licNombre": item["_lic"][1],
                        "atribuir": item["_lic"][2],
                        "credito": (f"{p['nombre']} — {item['_autor']} "
                                    f"({item['_lic'][0]}), archive.org")
                                   if item["_lic"][2] else "",
                        "origen": f"https://archive.org/details/{item['identifier']}",
                        "tags": nombre,
                        # Cuánta gente se lo ha bajado del Archive. Se guarda
                        # para poder subir el listón más adelante sin volver a
                        # pescar: el dato ya está en el catálogo.
                        "bajadas": item.get("_bajadas", 0),
                        "_url": p["url"],
                    })
                if len(del_grupo) >= por_grupo * 2:
                    break
        out.extend(del_grupo)
    return out



# ── Fuente 3 · Free Music Archive (artistas curados a mano) ─────────────────
#
# Esta fuente existe porque las otras dos fallan justo en lo que importa. Las
# senales de popularidad de Internet Archive miden AUDIOLIBROS: al ordenar el
# audio CC-BY por descargas, el top son sermones, podcasts y LibriVox, no
# musica. Y las 433 de Incompetech, siendo buenas, son de un solo compositor y
# suenan a "libreria gratis de 2012".
#
# Aqui se va al reves: no se pesca en un monton, se eligen ARTISTAS uno a uno,
# se comprueba su licencia a mano y se baja su obra. Es curacion humana, que es
# lo unico que separa "hay mucho" de "hay algo que apetezca poner".
#
# FMA permite exactamente esto y prohibe lo otro (freemusicarchive.org/app-developers):
# "We do not allow hotlinking... You are allowed to use FMA music provided you
# host it on your own server". Que es lo que se hace: se descarga y se sirve
# desde el nuestro.
# Los CHARTS de FMA: lo que de verdad escucha la gente.
#
# Tres ejes que se combinan en la URL: periodo x criterio x genero. Se recorren
# todas las combinaciones y se juntan las pistas distintas — cada pagina trae
# 20, y como los tres criterios no coinciden, la mezcla da variedad de AUTORES,
# que es justo lo que le faltaba al catalogo.
FMA_PERIODOS = ["all", "this-year", "this-month"]
FMA_CRITERIOS = ["listens", "downloads", "favorites"]
FMA_GENEROS = {
    "Electronic": "electronica", "Hip-Hop": "urbano", "Jazz": "jazz",
    "Rock": "rock", "Pop": "fiesta", "Classical": "clasica",
    "Folk": "acustica", "Country": "acustica", "Blues": "jazz",
    "Soul-RB": "urbano", "International": "mundo", "Instrumental": "cine",
    "Experimental": "ambiente",
}

# Licencias que se aceptan aqui, con el mismo criterio que el resto del fichero.
FMA_LICENCIAS = {
    "publicdomain/zero": ("CC0", "Dominio p\u00fablico (CC0 1.0)", False),
    "publicdomain/mark": ("PD", "Dominio p\u00fablico", False),
    "licenses/by/": ("CC-BY", "Creative Commons Atribuci\u00f3n", True),
}


def _licencia_fma(pagina_pista):
    """La licencia sale de la PAGINA de la pista: el chart no la trae.

    Es una peticion mas por cancion, y merece la pena: sin esto entrarian las
    `by-nc` y las `by-nd`, que son mas de la mitad de FMA.
    """
    for enlace in re.findall(r"creativecommons\.org/(?:licenses|publicdomain)/[a-z0-9./-]*",
                             pagina_pista, re.I):
        u = enlace.lower()
        if "-nc" in u or "-nd" in u or "-sa" in u:
            return None
        for trozo, dato in FMA_LICENCIAS.items():
            if trozo in u:
                return dato
    return None


def _texto(url, intentos=2):
    for i in range(intentos):
        try:
            req = urllib.request.Request(url, headers={"User-Agent": UA})
            with urllib.request.urlopen(req, timeout=30) as r:
                return r.read().decode("utf-8", "replace")
        except Exception:
            if i == intentos - 1:
                return ""
            time.sleep(2)
    return ""


def candidatos_fma(grupos, tope=400, hilos=6):
    """Las pistas mejor valoradas de FMA, con la licencia comprobada una a una."""
    crudas = {}
    for genero, grupo in FMA_GENEROS.items():
        if grupo not in grupos:
            continue
        for periodo in FMA_PERIODOS:
            for criterio in FMA_CRITERIOS:
                url = (f"https://freemusicarchive.org/music/charts/{periodo}"
                       f"?sort={criterio}&genre={urllib.parse.quote(genero)}")
                for bloque in re.findall(r"data-track-info='(\{.*?\})'", _texto(url), re.S):
                    try:
                        d = json.loads(bloque)
                    except ValueError:
                        continue
                    if not d.get("fileUrl") or d["id"] in crudas:
                        continue
                    d["_grupo"] = grupo
                    crudas[d["id"]] = d
        print(f"   [fma:{genero}] acumuladas {len(crudas)}")

    lista = list(crudas.values())[:tope]
    out = []
    with ThreadPoolExecutor(max_workers=hilos) as ex:
        for d, pagina in zip(lista, ex.map(lambda x: _texto(x.get("url", "")), lista)):
            lic = _licencia_fma(pagina)
            if not lic:
                continue
            titulo = limpia_titulo(d.get("title"))
            artista = limpia_titulo(d.get("artistName")) or "FMA"
            if not titulo:
                continue
            out.append({
                "id": f"fma-{slug(artista)[:18]}-{slug(titulo)[:24]}",
                "titulo": titulo,
                "artista": artista,
                "grupo": d["_grupo"],
                "animo": "",
                "lic": lic[0],
                "licNombre": lic[1],
                "atribuir": lic[2],
                "credito": f"{titulo} — {artista} ({lic[0]}), freemusicarchive.org" if lic[2] else "",
                "origen": d.get("url", ""),
                "tags": d.get("albumTitle") or "",
                "_url": d["fileUrl"],
            })
    print(f"   [fma] {len(out)} con licencia buena de {len(lista)} miradas")
    return out



# ── El MOMENTO: por lo que la gente busca, no por genero academico ──────────
#
# Nadie abre el selector pensando "quiero Contemporary con feel Bouncy": piensa
# "algo de fiesta", "algo tranquilo", "algo de verano". El genero se queda —hace
# falta para ordenar el catalogo y para buscar— pero lo que manda en la primera
# fila de pestanas es esto.
#
# Cada pista cae en UN momento, por orden de prioridad: la primera regla que
# encaja gana. Se calcula de lo que ya se sabe (genero, animo, instrumentos,
# titulo del disco), asi que reclasificar no cuesta ni una descarga.
MOMENTOS = ["fiesta", "verano", "chill", "melancolia", "energia", "peli"]

_VERANO = ("summer", "beach", "tropical", "surf", "reggae", "bossa", "samba",
           "ukulele", "hawai", "caribb", "sunny", "sunshine", "island", "verano")


def momento_de(t):
    """El momento de una pista, o cadena vacia si ninguno encaja bien."""
    texto = f"{t.get('titulo', '')} {t.get('tags', '')}".lower()
    grupo, animo = t.get("grupo", ""), t.get("animo", "")

    # Verano primero: manda lo que dice la pista de si misma. Una bossa alegre
    # es verano aunque su genero sea "mundo" y su animo "alegre", que tambien
    # encajarian en fiesta.
    if any(p in texto for p in _VERANO):
        return "verano"
    # Fiesta: lo que se pone para animar. Genero movido + animo movido.
    if grupo in ("fiesta", "urbano", "electronica") and animo in ("marchoso", "alegre", ""):
        return "fiesta"
    if animo == "marchoso":
        return "fiesta"
    # Energia: lo que empuja sin ser de fiesta — rock, epico, intenso.
    if animo == "intenso" or grupo == "rock":
        return "energia"
    # Melancolia: lo bajo de animo. Va ANTES que chill porque un piano oscuro
    # no es "chill": es otra cosa y se busca por otra palabra.
    if animo in ("oscuro", "misterioso"):
        return "melancolia"
    # Chill: lo tranquilo, que es el uso mas comun de todos.
    if animo == "tranquilo" or grupo in ("chill", "ambiente", "piano", "jazz", "acustica"):
        return "chill"
    # Peli: lo que suena a banda sonora.
    if grupo in ("cine", "clasica"):
        return "peli"
    return "chill"


# ── Bajar y recortar ────────────────────────────────────────────────────────

def recorta(url, destino):
    """Baja SOLO el minuto que interesa y lo deja a 128 kbps.

    `-ss` DELANTE del `-i` hace que ffmpeg pida por Range y no se traiga la
    cancion entera: bajar 40 MB para quedarse con 1 es lo que llena el disco y
    convierte esto en cosa de horas.
    """
    tmp = destino + ".parte"
    cmd = ["ffmpeg", "-nostdin", "-loglevel", "error", "-y",
           "-user_agent", UA, "-referer", "https://bemoodi.com/",
           "-ss", str(DESDE), "-i", url, "-t", str(SEGUNDOS),
           "-vn", "-map_metadata", "-1",
           "-c:a", "libmp3lame", "-b:a", "128k", "-ar", "44100", "-ac", "2",
           # El `-f mp3` es obligatorio: el temporal acaba en `.parte` y ffmpeg
           # elige el formato por la extension; sin esto contesta "Unable to
           # choose an output format" y no baja NADA. Se escribe a un temporal
           # para que un corte a media descarga no deje un mp3 mocho servido.
           "-f", "mp3", tmp]
    try:
        r = subprocess.run(cmd, capture_output=True, timeout=240)
    except subprocess.TimeoutExpired:
        r = None
    if r is None or r.returncode != 0 or not os.path.exists(tmp) or os.path.getsize(tmp) < 150_000:
        if os.path.exists(tmp):
            os.remove(tmp)
        return None
    dur = duracion(tmp)
    if dur < 30:
        os.remove(tmp)
        return None
    os.replace(tmp, destino)
    return dur


def duracion(fichero):
    try:
        r = subprocess.run(["ffprobe", "-v", "error", "-show_entries", "format=duration",
                            "-of", "default=nw=1:nk=1", fichero],
                           capture_output=True, text=True, timeout=30)
        return float(r.stdout.strip() or 0)
    except Exception:
        return 0


def libre_gb():
    st = os.statvfs(OUT)
    return st.f_bavail * st.f_frsize / 1e9


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--grupo", action="append", help="solo estos grupos")
    ap.add_argument("--fuente", action="append", choices=["incompetech", "ia", "fma"])
    ap.add_argument("--por-grupo", type=int, default=40)
    ap.add_argument("--seco", action="store_true")
    ap.add_argument("--reclasificar", action="store_true",
                    help="solo recalcula el momento de cada pista y reescribe el JSON")
    ap.add_argument("--hilos", type=int, default=6)
    ap.add_argument("--minimo-libre", type=float, default=2.5,
                    help="GB de disco por debajo de los cuales se para")
    args = ap.parse_args()

    grupos = [g for g in GRUPOS if not args.grupo or g in args.grupo]
    fuentes = args.fuente or ["incompetech", "ia", "fma"]
    os.makedirs(OUT, exist_ok=True)

    ruta_json = os.path.join(OUT, "catalogo.json")
    catalogo = {}
    if os.path.exists(ruta_json):
        try:
            with open(ruta_json) as f:
                for t in json.load(f)["pistas"]:
                    if os.path.exists(os.path.join(OUT, t["fichero"])):
                        catalogo[t["id"]] = t
        except Exception:
            pass
    print(f"{len(catalogo)} pistas ya en disco · {libre_gb():.1f} GB libres")

    if args.reclasificar:
        fuentes = []

    candidatos = []
    if "incompetech" in fuentes:
        candidatos += candidatos_incompetech(grupos, args.por_grupo)
    if "ia" in fuentes:
        candidatos += candidatos_ia(grupos, args.por_grupo, args.hilos)
    if "fma" in fuentes:
        candidatos += candidatos_fma(grupos, hilos=args.hilos)

    # Cuantas faltan por grupo, contando lo que ya hay.
    tengo = {}
    for t in catalogo.values():
        tengo[t["grupo"]] = tengo.get(t["grupo"], 0) + 1
    cola, cupo = [], dict(tengo)
    for c in candidatos:
        if c["id"] in catalogo:
            continue
        g = c["grupo"]
        if cupo.get(g, 0) >= args.por_grupo * (2 if len(fuentes) > 1 else 1):
            continue
        cupo[g] = cupo.get(g, 0) + 1
        cola.append(c)

    print(f"{len(cola)} candidatos nuevos")
    if args.seco:
        for c in cola:
            print(f"   ~ {c['grupo']:12} {c['lic']:6} {c['animo']:11} "
                  f"{c['artista'][:20]:22} {c['titulo'][:40]}")
        return

    parado = False

    def baja(c):
        if parado:
            return c, None
        return c, recorta(c["_url"], os.path.join(OUT, c["id"] + ".mp3"))

    hechas = 0
    with ThreadPoolExecutor(max_workers=args.hilos) as ex:
        for c, dur in ex.map(baja, cola):
            if dur is None:
                continue
            c.pop("_url", None)
            c["fichero"] = c["id"] + ".mp3"
            c["dur"] = int(dur)
            c["url"] = f"{BASE_PUBLICA}/{c['fichero']}"
            catalogo[c["id"]] = c
            hechas += 1
            if hechas % 25 == 0:
                print(f"   … {hechas} bajadas · {libre_gb():.1f} GB libres")
                if libre_gb() < args.minimo_libre:
                    print("   ! poco disco: se para aqui")
                    parado = True

    for t in catalogo.values():
        t["momento"] = momento_de(t)
    pistas = sorted(catalogo.values(), key=lambda t: (t["grupo"], t["artista"].lower()))
    with open(ruta_json, "w") as f:
        json.dump({"version": 1, "generado": time.strftime("%Y-%m-%d"),
                   "fuentes": ["Incompetech (Kevin MacLeod, CC-BY 4.0)",
                               "Internet Archive (netlabels, audio_music, musopen)"],
                   "pistas": pistas}, f, ensure_ascii=False, separators=(",", ":"))

    bytes_totales = sum(os.path.getsize(os.path.join(OUT, t["fichero"])) for t in pistas)
    porgrupo, porlic, poranimo = {}, {}, {}
    for t in pistas:
        porgrupo[t["grupo"]] = porgrupo.get(t["grupo"], 0) + 1
        porlic[t["lic"]] = porlic.get(t["lic"], 0) + 1
        poranimo[t["animo"] or "(sin animo)"] = poranimo.get(t["animo"] or "(sin animo)", 0) + 1
    print(f"\n{len(pistas)} pistas ({hechas} nuevas) · {bytes_totales/1e6:.0f} MB en disco · "
          f"catalogo.json {os.path.getsize(ruta_json)/1024:.0f} kB · {libre_gb():.1f} GB libres")
    print("  grupo:   ", ", ".join(f"{k} {v}" for k, v in sorted(porgrupo.items())))
    print("  licencia:", ", ".join(f"{k} {v}" for k, v in sorted(porlic.items())))
    print("  animo:   ", ", ".join(f"{k} {v}" for k, v in sorted(poranimo.items())))
    pormom = {}
    for t in pistas:
        pormom[t.get("momento", "?")] = pormom.get(t.get("momento", "?"), 0) + 1
    print("  momento: ", ", ".join(f"{k} {v}" for k, v in sorted(pormom.items())))
    # El numero que de verdad importa cuando lo que se busca es variedad: un
    # catalogo de 500 pistas de un solo compositor suena a una sola persona.
    print(f"  ARTISTAS DISTINTOS: {len(set(t['artista'] for t in pistas))}")


if __name__ == "__main__":
    main()
