/**
 * ¿Le ha cambiado algún barrido el nombre a la gente de la demostración?
 *
 *   node nombres-demo.js             → sólo mira y cuenta (por defecto)
 *   node nombres-demo.js --reparar   → les devuelve el suyo
 *
 * ── Por qué existe ─────────────────────────────────────────────────────────
 * Los guiones de `qa/` escriben con permisos de administrador: se saltan las
 * reglas y pueden escribir sobre CUALQUIER ficha. En un solo día pasó tres
 * veces: la cuenta del dueño acabó llamándose «wdawd» y luego «Alex Ruiz», su
 * biografía se sustituyó por una de prueba, y a `demo_nour` la renombraron a
 * «QA Maqueta». Ninguno de los tres se enteró nadie hasta que el dueño abrió la
 * app y vio un nombre que no era el suyo.
 *
 * Prevenirlo del todo no se puede desde aquí —quien escribe como admin escribe
 * lo que quiere—, así que esto es la RED: se compara lo que hay con lo que dice
 * `seed.js`, que es la verdad sobre quién es quién. Las listas se IMPORTAN, no
 * se copian: una copia se queda vieja el día que alguien añada una persona.
 *
 * Sale barato pasarlo a menudo. Detecta en un segundo algo que tardó un día en
 * verse.
 */
process.env.FIRESTORE_EMULATOR_HOST ||= '127.0.0.1:8181';
process.env.GCLOUD_PROJECT ||= 'demo-moodi';

const { initializeApp } = require('firebase-admin/app');
const { getFirestore } = require('firebase-admin/firestore');
const { PEOPLE, PEOPLE_LEJOS } = require('./seed.js');

initializeApp({ projectId: process.env.GCLOUD_PROJECT });
const db = getFirestore();

const REPARAR = process.argv.includes('--reparar');

/**
 * La ficha del DUEÑO también se comprueba, y por lo mismo.
 *
 * Diez barridos de `qa/` escriben sobre `users/{el dueño}` —le cambian el mood,
 * la franja de edad, si es privado, la biografía— porque su cuenta es la única
 * que siempre está sembrada y da menos trabajo que crearse una. Casi todos la
 * devuelven como estaba; basta con que uno se olvide de un campo para que él
 * abra la app y vea algo que no es suyo. Pasó con `perfil-estetica.mjs`, que
 * restaura la biografía y el mood pero no el NOMBRE.
 *
 * Arreglarlo de raíz es que cada barrido use su propia cuenta fija, y eso hay
 * que hacerlo barrido a barrido y en fichero ajeno. Mientras tanto, esto lo
 * detecta en un segundo. Sólo se miran los campos que son SUYOS y que ningún
 * barrido tiene por qué cambiar: el nombre. El mood o la privacidad se los
 * cambian a propósito y volver a ponerlos sería pelearse con ellos.
 */
const DUENO = process.env.MOODI_ANCLA_UID || 'demo_pau';
const NOMBRE_DUENO = process.env.MOODI_DUENO_NOMBRE || 'Pau';

async function revisaDueno() {
  const d = await db.doc(`users/${DUENO}`).get();
  if (!d.exists) { console.log('   · el dueño no tiene ficha (¿emulador recién arrancado?)'); return 0; }
  const ahora = d.get('name');
  if (ahora === NOMBRE_DUENO) return 0;
  console.log(`   · EL DUEÑO: se llama "${ahora}" y debería llamarse "${NOMBRE_DUENO}"${REPARAR ? '' : '   (en seco)'}`);
  if (REPARAR) await db.doc(`users/${DUENO}`).update({ name: NOMBRE_DUENO }).catch((e) => console.log(`     no se ha podido: ${e.message}`));
  return 1;
}

(async () => {
  const debidos = new Map();
  for (const p of [...PEOPLE, ...PEOPLE_LEJOS]) debidos.set(`demo_${p.id}`, p.name);

  let mal = 0, sin = 0;
  for (const [uid, nombre] of debidos) {
    const d = await db.doc(`users/${uid}`).get();
    if (!d.exists) { sin += 1; continue; }
    const ahora = d.get('name');
    if (ahora === nombre) continue;
    mal += 1;
    console.log(`   · ${uid}: se llama "${ahora}" y debería llamarse "${nombre}"${REPARAR ? '' : '   (en seco)'}`);
    if (!REPARAR) continue;
    // Sólo el nombre. Lo demás (mood, posición, fotos) es cosa de las siembras
    // y aquí no se toca: esto repara UNA cosa y se nota si se pasa de lista.
    await db.doc(`users/${uid}`).update({ name: nombre }).catch((e) => {
      console.log(`     no se ha podido: ${e.message}`);
      mal -= 1;
    });
  }

  const duenoMal = await revisaDueno();
  console.log(`${debidos.size} personas de la demo · ${sin} sin ficha (¿falta sembrar?) · ${mal + duenoMal} con el nombre cambiado`);
  if (!REPARAR && (mal + duenoMal)) console.log('Para devolvérselo: node nombres-demo.js --reparar');
  process.exit(0);
})();
