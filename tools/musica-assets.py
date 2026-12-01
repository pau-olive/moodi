#!/usr/bin/env python3
"""Vendoriza en `app/assets/musica/` las pistas CC0 de la pestaña "De moodi".

El selector de musica de la app tiene una pestaña propia ("De moodi") que NO
busca en internet: sale de los mp3 que hay commiteados en esa carpeta. Con 5
pistas se notaba muchisimo que era siempre lo mismo, asi que este script las
sube a una treintena larga, repartidas por estilo.

De donde salen
--------------
De **Openverse** (el buscador de obra abierta de WordPress) filtrando
`license=cc0`, que es como se consiguieron las 5 primeras. Openverse indexa
**Freesound**, y lo que se descarga es la previsualizacion en mp3 de 128 kbps
que sirve el CDN de Freesound: pequeña, ya comprimida y con la misma licencia
que el original. Pixabay Music, que era el encargo inicial, responde 403 desde
el servidor (ver el README de la carpeta).

**Solo CC0 1.0**: uso comercial permitido, obra derivada permitida y atribucion
NO obligatoria. Aun asi el script escribe la procedencia de cada pista, porque
poder volver a comprobarlo dentro de dos años vale mas que el ahorro.

Cupo de la API
--------------
Sin credenciales, Openverse deja ~5 peticiones por hora y no admite
`page_size` mayor que 20. Con credenciales sube a 100 por minuto y 50
resultados por pagina. Registrar una aplicacion es automatico y el token sirve
al momento (el correo de verificacion no hace falta para leer), asi que el
script se registra solo la primera vez y se guarda el token en la cache. Si
algo falla, cae a modo anonimo con paginas de 20, que tambien funciona, solo
que mas despacio.

Bajarse los mp3 del CDN de Freesound NO gasta cupo de la API.

    python3 tools/musica-assets.py                  # busca, filtra, descarga y valida
    python3 tools/musica-assets.py --estilo fiesta  # rellena solo un estilo
    python3 tools/musica-assets.py --seco            # enseña que cogeria, sin bajar nada
    python3 tools/musica-assets.py --listar          # lo que ya hay en disco

Es reejecutable: lo que ya esta descargado y es valido no se vuelve a bajar, y
las respuestas de la API se cachean en /tmp para no quemar cupo mientras se
afinan los filtros. Al terminar imprime la tabla que va al README (y la linea
`fichero | titulo | autor | duracion | estilo` que necesita `pixabay.dart`).

No hace falta tocar `pubspec.yaml`: la carpeta entera esta declarada como
directorio de assets.
"""
import json
import os
import re
import sys
import time
import unicodedata
import urllib.error
import urllib.parse
import urllib.request

API = "https://api.openverse.org/v1"
RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(RAIZ, "app", "assets", "musica")
CACHE = "/tmp/moodi-musica-cache"

# Datos del registro de la aplicacion en Openverse. Solo se usa para pedir el
# token; no da acceso a nada mas que a leer el catalogo publico.
APP_NOMBRE = "moodi-musica-assets"
APP_CORREO = __import__("os").environ.get("OPENVERSE_CORREO", "tu-correo@example.com")

# --- limites de cada fichero -------------------------------------------------
# Son previsualizaciones de 128 kbps: 1,5 MB son ~95 segundos, de sobra para un
# loop. El tope existe para que la carpeta entera no engorde el APK.
PESO_MAX = 1_500_000
DUR_MIN = 10.0     # menos de 10 s no es una cancion, es un efecto
DUR_MAX = 300.0
TOPE_CARPETA = 35_000_000

# --- reparto por estilo ------------------------------------------------------
# `estilo` es la etiqueta que consume la app para agrupar; `genero` es solo la
# palabra que va en el nombre del fichero, para que `ls` se lea bien.
# Se hacen varias busquedas por estilo a proposito: una sola consulta devuelve
# casi siempre el mismo pack del mismo autor, y lo que se buscaba era variedad.
BUSQUEDAS = [
    # (estilo, genero, consulta, cuantas coger)
    # Van INTERCALADAS por estilo a proposito. El tope de peso de la carpeta
    # corta el recorrido cuando se llena, asi que si las de un estilo fueran
    # todas seguidas al final (le paso a `fiesta`) ese estilo se quedaria a
    # cero. Intercaladas, el presupuesto se reparte solo.
    ("chill",       "lofi",     "chill lofi loop",              4),
    ("electronica", "house",    "electro house loop",           3),
    ("pop",         "guitarra", "acoustic guitar pop loop",     3),
    ("urbano",      "hiphop",   "hip hop beat loop",            3),
    ("cine",        "cine",     "cinematic epic orchestral",    3),
    ("fiesta",      "disco",    "disco funk bass groove",       2),

    ("chill",       "piano",    "ambient piano loop",           2),
    ("electronica", "techno",   "techno loop",                  2),
    ("pop",         "pop",      "pop chord progression",        2),
    ("urbano",      "trap",     "trap beat loop",               3),
    ("cine",        "orquesta", "orchestral strings emotional", 2),
    ("fiesta",      "fiesta",   "happy upbeat music loop",      3),

    ("chill",       "chill",    "chillout downtempo relax",     2),
    ("electronica", "synth",    "synthwave retro synth loop",   2),
    ("pop",         "indie",    "indie folk acoustic music",    2),
    ("urbano",      "boombap",  "boom bap rap instrumental",    2),
    ("cine",        "epico",    "epic cinematic music loop",    2),
    ("fiesta",      "club",     "club electronic dance music",  2),

    ("chill",       "ambiente", "calm ambient music loop",      2),
    ("electronica", "electro",  "electronic music loop melody", 2),
    ("pop",         "ukelele",  "ukulele happy melody",         2),
    ("fiesta",      "latino",   "latin reggaeton loop",         2),
    ("fiesta",      "dance",    "dance party upbeat loop",      2),
    ("fiesta",      "funk",     "funky bass guitar groove",      2),
    ("fiesta",      "reggaeton","reggaeton dembow beat",         2),
    ("fiesta",      "salsa",    "salsa latin brass music",       2),
]

# Ninguna pista puede repetir autor mas de esto. Sin el tope, medio catalogo
# acaba siendo del mismo usuario de Freesound (holizna y frankum tienen packs
# enormes) y la pestaña vuelve a sonar toda igual.
TOPE_POR_AUTOR = 3

# --- que se descarta ---------------------------------------------------------
# Freesound es sobre todo un banco de EFECTOS. Estas palabras en el titulo
# delatan grabacion de campo, foley o sonido suelto, que es justo lo que no
# queremos aunque la busqueda diga "loop".
VETO = (
    "noise", "field recording", "fieldrecording", "ambience", "ambiance",
    "foley", "sfx", "sound effect", "one shot", "oneshot", "one-shot",
    "kick", "snare", "hihat", "hi-hat", "clap", "crash", "cymbal", "tom ",
    "impact", "riser", "whoosh", "swoosh", "glitch", "static", "hum",
    "rain", "wind", "thunder", "water", "birds", "crowd", "traffic", "engine",
    "footstep", "door", "vocal chop", "acapella", "speech", "voice over",
    "test", "experiment", "untitled", "drone",
    # sonidos de produccion que se colaban con titulo de "loop": golpes,
    # transiciones y colas de trailer que no son una cancion.
    "blast", "sting", "alarm", "siren", "beep", "click", "scratch",
    "reverse", "transition", "sweep", "buzz", "drumroll", "roll ",
    " fill", "outro", "horn", "sub ", " sub", "drop ", "boom", "hit ",
    "advertisement", "jingle", "montage", "vocal sample", "gated vocal",
)

# Pistas que superaban los filtros pero, vistas una a una, no valen: efectos
# de trailer, grooves de bateria sola o titulos que no dicen que es la pista.
# Se apuntan por su pagina de Freesound para que no vuelvan a entrar.
EXCLUIDAS = {
    "https://freesound.org/people/jocmusic/sounds/482686",        # War Horn Blast: efecto
    "https://freesound.org/people/Reg1n0ld/sounds/500659",        # Trailer Sub: cola de trailer
    "https://freesound.org/people/RutgerMuller/sounds/50719",     # bateria sola
    "https://freesound.org/people/RutgerMuller/sounds/50720",     # bateria sola, del mismo pack
    "https://freesound.org/people/noirenex/sounds/159398",        # "Intro Synth": 9 s de cortinilla
    "https://freesound.org/people/DerwentSharpe/sounds/195856",   # "minor - 3b": sin saber que es
    "https://freesound.org/people/YellowTree/sounds/438901",      # "Ambient Loop" colada en trap
    "https://freesound.org/people/deleted_user_984625/sounds/69611",  # "Mix0786BPM"
    "https://freesound.org/people/PearceWilsonKing/sounds/256140",    # "Horror Piano hits"
    "https://freesound.org/people/hello_flowers/sounds/31094",        # "Organ_B1": una nota
    "https://freesound.org/people/waveplaySFX/sounds/187522",         # "[FX] ambient echo": efecto
    "https://freesound.org/people/DneproMan/sounds/234347",           # cierre de trailer
    "https://freesound.org/people/DneproMan/sounds/234348",           # cierre de trailer
    "https://freesound.org/people/Quilt/sounds/37736",                # pad suelto de 11 s
    "https://freesound.org/people/RutgerMuller/sounds/50721",         # bateria sola
    "https://freesound.org/people/RutgerMuller/sounds/50722",         # bateria sola
    "https://freesound.org/people/NovaSoundTechnology/sounds/118750", # bateria sola
    "https://freesound.org/people/Kodack/sounds/395037",              # guitarra chill colada en hiphop
    "https://freesound.org/people/CyberMad/sounds/572539",            # titulo "synth" a secas
    "https://freesound.org/people/BaDoink/sounds/561380",             # guitarra colada en cine
    # Tanda de relleno: `chill` y `electronica` ya estaban servidos y estas no
    # aportaban nada (cortinillas de intro, notas sueltas o titulos que no
    # dicen que es la pista).
    "https://freesound.org/people/hello_flowers/sounds/31097",        # "Organ_B4"
    "https://freesound.org/people/hello_flowers/sounds/31888",        # "Cliche Techno Intro"
    "https://freesound.org/people/deleted_user_14795591/sounds/678941",  # piano dramatico suelto
    "https://freesound.org/people/Vrymaa/sounds/722402",              # "Vestigium"
    "https://freesound.org/people/Vrymaa/sounds/722595",              # "Triumphus 1"
    "https://freesound.org/people/joesacco/sounds/161948",            # sonido de sintetizador, no pista
    "https://freesound.org/people/Engie201/sounds/459152",            # titulo que no procede
    "https://freesound.org/people/moonheart/sounds/208991",           # "intro-industry"
    "https://freesound.org/people/DylanTheFish/sounds/442181",        # "Ambient Space 4" colada en techno
    "https://freesound.org/people/levelclearer/sounds/241431",        # "intro_aivengo"
    "https://freesound.org/people/rap2h/sounds/615745",               # "charlette 320 ternary"
    "https://freesound.org/people/GrowingUp/sounds/350247",           # percusion sola
    # Ultima tanda de descartes, ya con la carpeta casi llena: sonidos sueltos
    # (una nota de organo, un pluck, un bajo), bateria sin nada mas encima y
    # colas de trailer con nombre de cancion.
    "https://freesound.org/people/waveplaySFX/sounds/187515",         # "[FX] ambient echo 1"
    "https://freesound.org/people/memz/sounds/325141",                # "Pretty Pluck Sound"
    "https://freesound.org/people/stefannicolaebarbu/sounds/189507",  # bateria sola
    "https://freesound.org/people/Dodgy%20C/sounds/264802",           # nombre ilegible
    "https://freesound.org/people/Reg1n0ld/sounds/500657",            # "Deep": cola de trailer
    "https://freesound.org/people/Reg1n0ld/sounds/500653",            # "Bone Raiser": efecto
    "https://freesound.org/people/hello_flowers/sounds/31101",        # "Organ_C4": una nota
    "https://freesound.org/people/hello_flowers/sounds/31098",        # "Organ_C1": una nota
    "https://freesound.org/people/envirOmaniac2/sounds/398941",       # "HappyLoop" de 13 s
    "https://freesound.org/people/iscence/sounds/65516",              # "deep-bass-wave": bajo suelto
    "https://freesound.org/people/holizna/sounds/629138",             # bateria lofi sola
    "https://freesound.org/people/Johnnie_Holiday/sounds/678722",     # "ATMO Zen pad": pad suelto
    "https://freesound.org/people/magundah14/sounds/188097",          # "Electro beat" sin mas
    "https://freesound.org/people/rekks888/sounds/342616",            # "STORY 1" de 11 s
    "https://freesound.org/people/josefpres/sounds/572397",           # mismo loop de disco ya incluido
    "https://freesound.org/people/BuytheField/sounds/404351",         # "Ballad": de fiesta no tiene nada
    "https://freesound.org/people/staticpony1/sounds/343384",         # "Guitar Pluck": sonido, no pista
    "https://freesound.org/people/PaynesBeats/sounds/371680",         # "Clean": el titulo no dice nada
    "https://freesound.org/people/furbyguy/sounds/365187",            # 8 s: por debajo del minimo
    # holizna ya pone tres pistas de las de la tanda original; estas dos mas
    # rompian el tope por autor y hacian que `chill` sonase a un solo disco.
    "https://freesound.org/people/holizna/sounds/629170",
    "https://freesound.org/people/holizna/sounds/629174",
}

# ...y estas confirman que hay musica de verdad detras (se mira en las
# etiquetas de Freesound, que suelen estar bien puestas).
MUSICALES = {
    "music", "musical", "loop", "loops", "melody", "melodic", "beat", "beats",
    "groove", "chord", "chords", "harmony", "instrumental", "song", "track",
    "bpm", "piano", "guitar", "synth", "synthesizer", "bass", "drums",
    "ambient", "electronic", "orchestral", "strings", "pad", "arpeggio",
}

# Las 5 que ya estaban commiteadas desde el primer encargo. Se listan por su
# pagina de Freesound para que el script no las vuelva a bajar con otro nombre
# (y para no renombrar lo que la app ya referencia).
YA_VENDORIZADAS = {
    "https://freesound.org/people/holizna/sounds/629147": "moodi-lofi-melody.mp3",
    "https://freesound.org/people/holizna/sounds/629154": "moodi-lofi-organo.mp3",
    "https://freesound.org/people/holizna/sounds/629150": "moodi-guitarra-lofi.mp3",
    "https://freesound.org/people/Erokia/sounds/414813": "moodi-piano-ambiente.mp3",
    "https://freesound.org/people/frankum/sounds/208520": "moodi-electro-pop.mp3",
}

# Palabras que no aportan nada al nombre del fichero (el genero ya va aparte).
RELLENO = {
    "loop", "loops", "bpm", "wav", "mp3", "aiff", "flac", "sample", "samples",
    "beat", "beats", "music", "musical", "track", "song", "pack", "the", "a",
    "of", "and", "in", "on", "with", "for", "to", "my", "no", "vol", "part",
    "mix", "version", "final", "new", "free", "cc0", "hq", "lq", "stereo",
    "mono", "bpm120", "remix", "edit", "short", "long", "full",
}


# ---------------------------------------------------------------------------
# Utilidades
# ---------------------------------------------------------------------------
def slug(texto):
    """`Lofi Jazz Organ 95 BPM.wav` -> `jazz-organ`."""
    texto = unicodedata.normalize("NFKD", texto)
    texto = texto.encode("ascii", "ignore").decode("ascii").lower()
    palabras = [p for p in re.split(r"[^a-z0-9]+", texto) if p]
    # fuera relleno y numeros sueltos (los BPM no dicen nada en un `ls`)
    palabras = [p for p in palabras if p not in RELLENO and not p.isdigit()]
    return "-".join(palabras[:2]) or "pista"


def titulo_util(titulo):
    """Descarta titulos que no dicen que es la pista (`Mix0786BPM`, `3b`...).

    Si el nombre no se entiende no hay forma de comprobar la pista dentro de
    dos años, y en el selector queda una entrada que no significa nada.
    """
    fichas = re.split(r"[^A-Za-z0-9]+", titulo)
    fichas = [f for f in fichas if f]
    if not fichas:
        return False
    # una mezcla larga de letras y numeros (`mix0786bpm`) es ruido, no un nombre
    for f in fichas:
        if len(f) >= 6 and any(c.isdigit() for c in f) and any(c.isalpha() for c in f):
            return False
    return any(f.isalpha() and len(f) >= 4 for f in fichas)


def limpiar_titulo(titulo):
    """Titulo corto y sin barras verticales (el informe va separado por `|`)."""
    t = re.sub(r"\.(wav|mp3|aiff|aif|flac|ogg)$", "", titulo.strip(), flags=re.I)
    t = t.replace("|", "-")
    t = re.sub(r"\s+", " ", t).strip(" -_")
    return t[:48].strip(" -_")


def pedir(url, cabeceras=None, datos=None, binario=False, reintentos=3):
    """GET/POST con reintento. Openverse corta a veces con 429/502."""
    for intento in range(reintentos):
        try:
            req = urllib.request.Request(url, data=datos, headers=cabeceras or {})
            req.add_header("User-Agent", "moodi-musica-assets/1.0")
            with urllib.request.urlopen(req, timeout=60) as r:
                cuerpo = r.read()
            return cuerpo if binario else json.loads(cuerpo)
        except urllib.error.HTTPError as e:
            # 401 = se acabo el cupo anonimo; no vale la pena insistir.
            if e.code in (400, 401, 403, 404):
                raise
            time.sleep(2 * (intento + 1))
        except Exception:
            time.sleep(2 * (intento + 1))
    raise RuntimeError(f"no se pudo pedir {url}")


def token():
    """Token de Openverse: de la cache, del entorno, o registrando la app.

    Devuelve None si no se consigue; entonces se tira en modo anonimo.
    """
    if os.environ.get("OPENVERSE_TOKEN"):
        return os.environ["OPENVERSE_TOKEN"]
    ruta = os.path.join(CACHE, "token.json")
    if os.path.exists(ruta):
        guardado = json.load(open(ruta))
        if guardado.get("caduca", 0) > time.time() + 300:
            return guardado["access_token"]
    try:
        cred_ruta = os.path.join(CACHE, "credenciales.json")
        if os.path.exists(cred_ruta):
            cred = json.load(open(cred_ruta))
        else:
            cred = pedir(
                f"{API}/auth_tokens/register/",
                {"Content-Type": "application/json"},
                json.dumps({"name": APP_NOMBRE,
                            "description": "Vendorizado de pistas CC0 para moodi",
                            "email": APP_CORREO}).encode(),
            )
            json.dump(cred, open(cred_ruta, "w"))
        tk = pedir(
            f"{API}/auth_tokens/token/", None,
            urllib.parse.urlencode({
                "client_id": cred["client_id"],
                "client_secret": cred["client_secret"],
                "grant_type": "client_credentials",
            }).encode(),
        )
        tk["caduca"] = time.time() + tk.get("expires_in", 0)
        json.dump(tk, open(ruta, "w"))
        return tk["access_token"]
    except Exception as e:
        print(f"  aviso: sin token ({e}); se sigue en modo anonimo", file=sys.stderr)
        return None


def buscar(consulta, tk):
    """Una busqueda en Openverse, cacheada en disco para no quemar cupo."""
    os.makedirs(CACHE, exist_ok=True)
    ruta = os.path.join(CACHE, re.sub(r"\W+", "_", consulta) + ".json")
    if os.path.exists(ruta):
        return json.load(open(ruta))["results"]
    tam = 50 if tk else 20
    url = f"{API}/audio/?" + urllib.parse.urlencode({
        "license": "cc0", "q": consulta, "page_size": tam,
    })
    datos = pedir(url, {"Authorization": f"Bearer {tk}"} if tk else None)
    json.dump(datos, open(ruta, "w"))
    return datos["results"]


# ---------------------------------------------------------------------------
# Validacion del mp3: cabecera + duracion real recorriendo las tramas
# ---------------------------------------------------------------------------
# No hay ffprobe ni mutagen en el servidor, asi que la duracion se saca a mano.
# Es mejor que dividir el peso entre el bitrate: asi tambien sirve de
# comprobacion de que el fichero es un mp3 entero y no un HTML de error con
# extension mp3.
_BITRATES_V1L3 = [0, 32, 40, 48, 56, 64, 80, 96, 112, 128, 160, 192, 224, 256, 320, 0]
_BITRATES_V2L3 = [0, 8, 16, 24, 32, 40, 48, 56, 64, 80, 96, 112, 128, 144, 160, 0]
_FRECUENCIAS = {3: [44100, 48000, 32000], 2: [22050, 24000, 16000], 0: [11025, 12000, 8000]}


def duracion(ruta):
    """Segundos de audio del mp3, o None si el fichero no es un mp3 valido."""
    datos = open(ruta, "rb").read()
    if len(datos) < 512:
        return None
    i = 0
    if datos[:3] == b"ID3":                       # etiqueta ID3v2 al principio
        # el tamaño va en 4 bytes "syncsafe" (7 bits utiles cada uno)
        i = 10 + ((datos[6] & 0x7F) << 21 | (datos[7] & 0x7F) << 14 |
                  (datos[8] & 0x7F) << 7 | (datos[9] & 0x7F))
    elif datos[0] != 0xFF:
        return None                               # ni ID3 ni sincronismo: no es mp3
    muestras, hz, tramas = 0, 0, 0
    while i + 4 <= len(datos):
        if datos[i] != 0xFF or (datos[i + 1] & 0xE0) != 0xE0:
            i += 1                                # basura entre tramas: seguir buscando
            continue
        ver = (datos[i + 1] >> 3) & 0x03          # 3=MPEG1, 2=MPEG2, 0=MPEG2.5
        capa = (datos[i + 1] >> 1) & 0x03         # 1 = capa III
        ib = (datos[i + 2] >> 4) & 0x0F
        ifrec = (datos[i + 2] >> 2) & 0x03
        pad = (datos[i + 2] >> 1) & 0x01
        if capa != 1 or ver == 1 or ifrec == 3 or ib in (0, 15):
            i += 1
            continue
        bitrate = (_BITRATES_V1L3 if ver == 3 else _BITRATES_V2L3)[ib] * 1000
        hz = _FRECUENCIAS[ver][ifrec]
        # capa III: 1152 muestras por trama en MPEG1, 576 en MPEG2/2.5
        por_trama = 1152 if ver == 3 else 576
        largo = (por_trama // 8) * bitrate // hz + pad
        if largo < 24:
            i += 1
            continue
        muestras += por_trama
        tramas += 1
        i += largo
    if tramas < 10 or not hz:
        return None
    return muestras / hz


def descargar(url, destino):
    """Baja el mp3 y lo valida. Si no cuela, borra y devuelve None."""
    try:
        cuerpo = pedir(url, binario=True)
    except Exception as e:
        print(f"    no se pudo bajar: {e}")
        return None
    # Un HTML de error tambien "se baja bien": hay que mirar los primeros bytes.
    if not (cuerpo[:3] == b"ID3" or (cuerpo[0] == 0xFF and (cuerpo[1] & 0xE0) == 0xE0)):
        print("    descartado: no empieza por cabecera mp3")
        return None
    open(destino, "wb").write(cuerpo)
    seg = duracion(destino)
    if seg is None or not (DUR_MIN <= seg <= DUR_MAX):
        print(f"    descartado: duracion {seg}")
        os.remove(destino)
        return None
    return seg


# ---------------------------------------------------------------------------
def candidatos(res, vistos_url, vistos_titulo):
    """Filtra un resultado de la API. Devuelve None si no sirve."""
    if res.get("filetype") != "mp3" or not res.get("url"):
        return None
    if res.get("license") != "cc0":               # cinturon y tirantes
        return None
    if res.get("mature"):
        return None
    peso = res.get("filesize") or 0
    if peso and peso > PESO_MAX:
        return None
    ms = res.get("duration") or 0
    if ms and not (DUR_MIN * 1000 <= ms <= DUR_MAX * 1000):
        return None
    titulo = (res.get("title") or "").strip()
    bajo = titulo.lower()
    if any(v in bajo for v in VETO):
        return None
    if not titulo_util(titulo):
        return None
    etiquetas = {t["name"].lower() for t in (res.get("tags") or [])}
    if not (etiquetas & MUSICALES):
        return None
    landing = res.get("foreign_landing_url") or ""
    if landing in YA_VENDORIZADAS or landing in EXCLUIDAS or landing in vistos_url:
        return None
    clave = re.sub(r"\W+", "", bajo)
    if clave in vistos_titulo:                    # mismo loop resubido
        return None
    return {
        "titulo": limpiar_titulo(titulo),
        "autor": res.get("creator") or "desconocido",
        "url": res["url"],
        "landing": landing,
        "clave": clave,
    }


def leer_readme():
    """Lee la tabla del README y devuelve {url de origen: fichero}.

    El README es la lista oficial de procedencias, asi que tambien sirve de
    memoria del script: lo que ya esta apuntado ahi no se vuelve a descargar,
    aunque la busqueda lo devuelva otra vez.
    """
    ruta = os.path.join(OUT, "README.md")
    if not os.path.exists(ruta):
        return {}
    out = {}
    for linea in open(ruta, encoding="utf-8"):
        celdas = [c.strip() for c in linea.strip().strip("|").split("|")]
        if len(celdas) >= 5 and celdas[0].startswith("`") and celdas[-1].startswith("http"):
            out[celdas[-1]] = (celdas[0].strip("`"), celdas[2])
    return out


def existentes():
    """Los mp3 que ya hay en la carpeta, con su duracion medida."""
    if not os.path.isdir(OUT):
        return {}
    out = {}
    for f in sorted(os.listdir(OUT)):
        if f.endswith(".mp3"):
            out[f] = duracion(os.path.join(OUT, f))
    return out


def main():
    os.makedirs(OUT, exist_ok=True)
    os.makedirs(CACHE, exist_ok=True)
    if "--listar" in sys.argv:
        for f, seg in existentes().items():
            print(f"{f} | {seg:.0f}s")
        return 0

    # El README manda: lo que ya esta apuntado ahi no se vuelve a bajar, y sus
    # autores cuentan para el tope de TOPE_POR_AUTOR (si no, al reejecutar se
    # acabaria con seis pistas del mismo usuario de Freesound).
    apuntadas = leer_readme()
    YA_VENDORIZADAS.update({u: f for u, (f, _) in apuntadas.items()})
    # `--estilo X` rellena un solo grupo. Sirve cuando uno se queda corto (a
    # `fiesta` le paso: es el ultimo del reparto y se quedaba sin presupuesto)
    # sin volver a remover los que ya estan bien servidos.
    solo = None
    if "--estilo" in sys.argv:
        solo = sys.argv[sys.argv.index("--estilo") + 1]
    seco = "--seco" in sys.argv          # no descarga: solo dice que cogeria
    tk = token()
    print(f"Openverse: {'con token (100 peticiones/min)' if tk else 'anonimo (5/hora)'}")

    ya = set(os.listdir(OUT))
    vistos_url, vistos_titulo = set(), set()
    por_autor = {}
    for _fich, _autor in apuntadas.values():
        por_autor[_autor] = por_autor.get(_autor, 0) + 1
    fichas = []
    peso = sum(os.path.getsize(os.path.join(OUT, f)) for f in ya if f.endswith(".mp3"))

    for estilo, genero, consulta, cuantas in BUSQUEDAS:
        if solo and estilo != solo:
            continue
        print(f"\n[{estilo}/{genero}] {consulta}")
        try:
            resultados = buscar(consulta, tk)
        except Exception as e:
            print(f"  busqueda fallida: {e}")
            continue
        cogidas = 0
        for res in resultados:
            if cogidas >= cuantas or peso >= TOPE_CARPETA:
                break
            c = candidatos(res, vistos_url, vistos_titulo)
            if not c:
                continue
            # variedad de autores: si ya hay TOPE_POR_AUTOR de este, se salta
            if por_autor.get(c["autor"], 0) >= TOPE_POR_AUTOR:
                continue
            nombre = f"moodi-{genero}-{slug(c['titulo'])}.mp3"
            n = 2
            while nombre in ya:
                nombre = f"moodi-{genero}-{slug(c['titulo'])}-{n}.mp3"
                n += 1
            destino = os.path.join(OUT, nombre)
            print(f"  {nombre}  <- {c['titulo']} ({c['autor']})")
            if seco:
                cogidas += 1
                vistos_url.add(c["landing"])
                por_autor[c["autor"]] = por_autor.get(c["autor"], 0) + 1
                continue
            seg = descargar(c["url"], destino)
            if seg is None:
                continue
            if os.path.getsize(destino) > PESO_MAX:
                print("    descartado: pesa demasiado")
                os.remove(destino)
                continue
            ya.add(nombre)
            vistos_url.add(c["landing"])
            vistos_titulo.add(c["clave"])
            por_autor[c["autor"]] = por_autor.get(c["autor"], 0) + 1
            peso += os.path.getsize(destino)
            cogidas += 1
            fichas.append({"fichero": nombre, "titulo": c["titulo"],
                           "autor": c["autor"], "segundos": round(seg),
                           "estilo": estilo, "origen": c["landing"]})

    # El manifiesto es lo que se copia al README y a `kPistasMoodi`.
    manifiesto = os.path.join(CACHE, "manifiesto.json")
    json.dump(fichas, open(manifiesto, "w"), indent=1, ensure_ascii=False)

    print(f"\n--- {len(fichas)} pistas nuevas, {len(ya)} en total, "
          f"{peso / 1e6:.1f} MB ---\n")
    print("Filas para el README:")
    for f in fichas:
        print(f"| `{f['fichero']}` | {f['titulo']} | {f['autor']} | CC0 1.0 | {f['origen']} |")
    print("\nLineas para el codigo:")
    for f in fichas:
        print(f"{f['fichero']} | {f['titulo']} | {f['autor']} | {f['segundos']} | {f['estilo']}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
