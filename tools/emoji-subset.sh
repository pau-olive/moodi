#!/usr/bin/env bash
#
# Regenera la fuente de emoji que embarca moodi.
#
# ── Por qué existe esto ──────────────────────────────────────────────────
#
# Flutter web con CanvasKit no usa las fuentes del sistema, así que sin una
# fuente de emoji dentro de la app los emojis salen como cuadraditos. La de
# referencia es NotoColorEmoji (Google, licencia SIL Open Font, uso comercial
# permitido), pero entera son 10,6 MB y eso se paga en CADA carga de la web.
#
# Aquí se recorta a los emojis que moodi usa de verdad. La lista NO se escribe
# aquí: se saca de `app/lib/screens/chat_emoji.dart` (`kEmojisMoodi`) y de los
# emojis sueltos de `app/lib/screens/historia.dart`, así que no puede quedarse
# vieja. Para añadir un emoji: mételo en `kEmojisMoodi` y vuelve a correr esto.
#
#   tools/emoji-subset.sh
#
# Hace falta `fonttools` (en Debian: apt install python3-fonttools).
#
# Trampa aprendida: NO se le puede pasar `--no-subset-tables+=CBDT,CBLC` para
# "no tocar" los bitmaps de color. Además de no ahorrar nada, fonttools revienta
# al recompilar el índice ("Data must be consecutive in indexSubTable offset
# formats"). Dejándole subsetear también esas tablas funciona y es lo que
# recorta de verdad: de 10,6 MB a unos cientos de KB.

set -euo pipefail
cd "$(dirname "$0")/.."

FUENTE=/tmp/NotoColorEmoji.ttf
SALIDA=app/assets/fonts/NotoColorEmoji-moodi.ttf
ORIGEN="https://github.com/googlefonts/noto-emoji/raw/main/fonts/NotoColorEmoji.ttf"

# El paquete de Debian no instala el ejecutable `pyftsubset`, sólo el módulo.
python3 -c 'import fontTools.subset' 2>/dev/null || {
  echo "falta fonttools (apt install python3-fonttools)"; exit 1; }
SUBSET=(python3 -m fontTools.subset)
[ -f "$FUENTE" ] || { echo "bajando NotoColorEmoji…"; curl -sL --max-time 300 -o "$FUENTE" "$ORIGEN"; }

# Los emojis se sacan de TODO el código de la app, no de una lista escrita a
# mano: `chat_emoji.dart` (los stickers), `core/mood_propio.dart` y
# `core/emoji_builder.dart` (el creador de moods), `screens/historia.dart`,
# los "📍" de los editores… y lo que venga. Así ningún emoji nuevo de ningún
# agente se queda fuera sin que nadie se entere. Se miran también los ficheros
# generados de l10n, que es donde acaban los emojis de los `.arb`.
UNICODES=$(python3 - <<'PY'
import os, re
codigos = set()
for raiz, _, ficheros in os.walk('app/lib'):
    for f in ficheros:
        if not f.endswith('.dart'):
            continue
        txt = open(os.path.join(raiz, f), encoding='utf-8', errors='ignore').read()
        for ch in txt:
            c = ord(ch)
            # Los bloques donde viven los emojis. Se dejan fuera las tildes, las
            # comillas tipográficas y demás puntuación, que la fuente no tiene.
            if (0x1F000 <= c <= 0x1FAFF) or (0x2600 <= c <= 0x27BF) or \
               (0x2B00 <= c <= 0x2BFF) or c in (0x203C, 0x2049, 0x2122, 0x2139):
                codigos.add(c)
# Las piezas invisibles que acompañan a algunos emojis.
codigos.update({0xFE0F, 0x200D, 0x20E3})
print(','.join('U+%04X' % c for c in sorted(codigos)))
PY
)

echo "emojis en el subconjunto: $(echo "$UNICODES" | tr ',' '\n' | wc -l)"

"${SUBSET[@]}" "$FUENTE" \
  --unicodes="$UNICODES" \
  --output-file="$SALIDA" \
  --drop-tables+=DSIG \
  --no-hinting

ls -la "$SALIDA"
echo "Recuerda: la licencia va en app/assets/fonts/OFL-NotoColorEmoji.txt"
