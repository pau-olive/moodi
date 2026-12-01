#!/usr/bin/env bash
#
# UN SOLO COMANDO para dejar la gente de demostración de moodi como recién
# sembrada. Se puede ejecutar las veces que haga falta: los documentos tienen
# id fijo (`demo_laura`, `demo_l7`…) y se escriben con `merge`, así que NUNCA
# se duplica nadie — sólo se refresca lo que ya está.
#
#   ./demo.sh                      → siembra/refresca y los coloca junto a la
#                                     última persona real que haya usado la app
#   ./demo.sh 41.3919 2.1650       → los coloca alrededor de ESAS coordenadas
#   ./demo.sh --sin-fotos          → se salta las imágenes (rápido, y no hace
#                                     falta ni ImageMagick ni el emulador de
#                                     Storage); las caras que ya haya se quedan
#
# Qué hace, en orden:
#   1. seed.js           las 36 fichas: moods repartidos, estados del catálogo,
#                        moods propios, privados, chat cerrado, sin foto…
#   2. seed-fotos.js     avatares, historias (unas con música) y destacadas
#                        caducadas. Es el paso lento: dibuja cada imagen.
#   3. seed-social.js    seguimientos con el dueño (mutuos, de ida, de vuelta y
#                        una solicitud pendiente) y carpetas de destacados
#   4. refrescar-demo.js renueva moods (+6 h) e historias vivas (+24 h)
#   5. mover-demo.js     los recoloca (24 dentro de tus 500 m, 12 más allá)
#
# La app además los recoloca sola alrededor de quien entra y concede la
# ubicación (`syncDemoNeighbours`), así que esto es para dejar los datos sanos
# entre sesiones, no un requisito para cada prueba.
set -euo pipefail
cd "$(dirname "$0")"

# Las coordenadas van por argumento y hay que pasárselas tal cual a `seed.js` y
# a `mover-demo.js`. Los interruptores se apartan antes para que no lleguen ahí
# como si fueran una latitud.
FOTOS=1
COORDS=()
for a in "$@"; do
  case "$a" in
    --sin-fotos) FOTOS=0 ;;
    *) COORDS+=("$a") ;;
  esac
done

# ── UNA SIEMBRA CADA VEZ ───────────────────────────────────────────────────
#
# El cerrojo se coge AQUI y para toda la tanda, no en cada guion por separado.
# Si lo cogiera cada uno, dos `demo.sh` a la vez se irian turnando paso a paso
# —siembro yo, mueve el otro, pongo fotos yo— y el resultado seria el mismo
# desastre pero mas dificil de ver. Con `MOODI_SIEMBRA_LOCK` puesta, los
# guiones de dentro ven que ya esta cogido y siguen de largo (ver cerrojo.js).
#
# `flock -n`: si hay otra tanda en marcha no se espera, se dice y se sale. Y lo
# suelta el nucleo si esto muere, asi que no se queda pegado nunca.
if [ -z "${MOODI_SIEMBRA_LOCK:-}" ]; then
  # Nada de `exec ... || aviso`: `exec` sustituye a este shell, asi que el
  # `||` no llega a existir y la tanda se moria sin decir por que (salia un 1
  # pelado). Se llama a `flock` normal y se mira lo que devuelve.
  # El `|| estado=$?` no es adorno: arriba hay `set -e`, asi que sin el, el 1
  # de `flock` mata el guion en esta misma linea y el aviso de abajo no llega a
  # imprimirse nunca (salia un 1 pelado y a saber por que).
  estado=0
  flock -n /tmp/moodi-siembra.lock env MOODI_SIEMBRA_LOCK=1 bash "$(basename "$0")" "$@" || estado=$?
  # `flock -n` devuelve 1 sin ejecutar nada cuando el cerrojo esta cogido; la
  # tanda tambien puede devolver 1 por su cuenta. No se distinguen, asi que se
  # dice como pista y no como afirmacion.
  [ "$estado" -eq 1 ] && echo "(si no ha salido nada arriba, hay otra siembra en marcha: /tmp/moodi-siembra.lock)" >&2
  exit "$estado"
fi

NODE=$(command -v node || true)

[ -n "$NODE" ] || { echo "no encuentro node"; exit 1; }

export NODE_PATH="$(pwd)/functions/node_modules"
export FIRESTORE_EMULATOR_HOST=${FIRESTORE_EMULATOR_HOST:-127.0.0.1:8181}
export FIREBASE_AUTH_EMULATOR_HOST=${FIREBASE_AUTH_EMULATOR_HOST:-127.0.0.1:9099}
export FIREBASE_STORAGE_EMULATOR_HOST=${FIREBASE_STORAGE_EMULATOR_HOST:-127.0.0.1:9199}
export GCLOUD_PROJECT=${GCLOUD_PROJECT:-demo-moodi}

"$NODE" seed.js ${COORDS[@]+"${COORDS[@]}"}
if [ "$FOTOS" = 1 ]; then
  "$NODE" seed-fotos.js
else
  echo "(--sin-fotos: me salto seed-fotos.js)"
fi
"$NODE" seed-social.js
"$NODE" refrescar-demo.js
"$NODE" mover-demo.js ${COORDS[@]+"${COORDS[@]}"}

# La cuenta de demostración (demo@moodi.test), enredada con la gente sembrada.
"$NODE" cuenta-demo.js

# 6. LOS CONTADORES DEL PERFIL, cuadrados contando de verdad.
#
# `seed.js` los deja a cero al crear la ficha y `seed-social.js` siembra los
# seguimientos; quien los sube son los DISPARADORES (onSeguirCreado y compañía),
# que funcionan —comprobado: suben en 1 s y bajan en 1 s— pero llegan tarde a
# una siembra que escribe 49 seguimientos de golpe en un lote.
#
# Esto es la reconciliación, no el motor: cuenta los `follows` y los `likes` de
# verdad y deja la ficha cuadrada. Es idempotente y sólo escribe lo que no
# cuadra.
"$NODE" recontar-contadores.js --escribir

# 7. LA ARROBA, al final de la tanda.
#
# `arroba` es un campo que sólo escribe el ALTA. Los guiones de arriba crean las
# fichas con el SDK de admin, así que ninguna nace con arroba: se pusieron las
# 101 a mano y la siembra siguiente dejó 39 sin ninguna otra vez. Aquí, al
# final, cada siembra deja a su gente con identificador.
#
# Es idempotente y NUNCA toca a las personas de verdad (sólo `demo_*` y `esQA`):
# una arroba generada te ocupa la buena. Ver `arrobas-auto.js`.
"$NODE" asignar-arrobas.js --aplicar --callado
