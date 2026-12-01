/**
 * CERROJO COMPARTIDO DE LA SIEMBRA. Una operación sobre los datos de la demo
 * cada vez.
 *
 * ── Por qué ────────────────────────────────────────────────────────────────
 * Cinco agentes comparten el emulador y nada impedía que dos siembras
 * corrieran a la vez. Cuando pasa, se pisan de formas que luego nadie sabe
 * explicar: una apunta como «anteriores» las fotos que la otra acaba de subir
 * y se las lleva al terminar; una coloca a la gente alrededor del dueño y la
 * otra la manda a otro sitio a media faena. El resultado que ve él es su Home
 * diciendo «Nadie de aquí cerca ha publicado nada todavía» mientras la prueba,
 * y a los diez minutos vuelve sola. Nos ha costado el día entero.
 *
 * ── Por qué `flock` y no un fichero-testigo ───────────────────────────────
 * El cerrojo de `flock` lo suelta el NÚCLEO cuando el proceso muere, pase lo
 * que pase: `kill -9`, OOM, corte de luz. Un `lock.json` que se borra al
 * terminar se queda pegado en cuanto algo revienta, y entonces hay que ir a
 * mano a quitarlo — que es peor que no tener cerrojo, porque además hay que
 * saber que existe. Comprobado: al matar el proceso, el cerrojo queda libre.
 *
 * Como Node no expone `flock(2)`, el guion se relanza a sí mismo por debajo de
 * `flock -n`. La segunda vez ya viene con `MOODI_SIEMBRA_LOCK` puesta y sigue
 * de largo.
 *
 * ── Uso ────────────────────────────────────────────────────────────────────
 * Lo PRIMERO del fichero, antes de tocar nada:
 *
 *     require('./cerrojo.js').tomar(__filename);
 *
 * Con `-n` no se espera: si hay otra siembra en marcha se dice y se sale con
 * 1. Para un guion de siembra ésa es la respuesta útil — encadenar dos es
 * justo lo que no queremos—, y `demo.sh` los pasa en orden de todos modos.
 */
const { spawnSync } = require('node:child_process');

const FICHERO = '/tmp/moodi-siembra.lock';

function tomar(guion) {
  if (process.env.MOODI_SIEMBRA_LOCK) return;
  const r = spawnSync(
    'flock',
    ['-n', FICHERO, process.execPath, guion, ...process.argv.slice(2)],
    { stdio: 'inherit', env: { ...process.env, MOODI_SIEMBRA_LOCK: '1' } },
  );
  if (r.error) {
    console.error(`no se ha podido tomar el cerrojo (${FICHERO}): ${r.error.message}`);
    process.exit(1);
  }
  // `flock -n` devuelve 1 sin ejecutar nada cuando el cerrojo está cogido. El
  // guion también puede devolver 1 por su cuenta, así que esto no distingue
  // los dos casos: se avisa y punto, que el mensaje del guion ya habrá salido
  // por `stdio: inherit` si es que llegó a correr.
  if (r.status === 1) console.error(`(si no ha salido nada arriba, es que hay otra siembra en marcha: ${FICHERO})`);
  process.exit(r.status === null ? 1 : r.status);
}

module.exports = { tomar, FICHERO };
