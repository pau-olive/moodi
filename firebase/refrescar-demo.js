// Mantiene viva la gente de demostración.
//
// El mood caduca al amanecer (esa es la regla del producto), y los de la
// siembra no se lo vuelven a poner solos: unas horas después de sembrar, Cerca
// sale vacía y con ella las historias y los destacados. Para una demo que se
// abre a cualquier hora eso es fatal, así que este script les renueva el mood,
// la última conexión y la caducidad de sus historias. Lo llama un temporizador
// de systemd cada media hora; no crea nada, solo refresca lo que ya existe.
require('./cerrojo.js').tomar(__filename);

process.env.FIRESTORE_EMULATOR_HOST ||= '127.0.0.1:8181';
process.env.GCLOUD_PROJECT ||= 'demo-moodi';

const { initializeApp } = require('firebase-admin/app');
const { getFirestore, Timestamp, FieldValue } = require('firebase-admin/firestore');

initializeApp({ projectId: 'demo-moodi' });
const db = getFirestore();

const HORAS_MOOD = 6;
const HORAS_HISTORIA = 24;

async function main() {
  const ahora = Date.now();
  const users = await db.collection('users').get();

  let gente = 0;
  let lote = db.batch();
  for (const doc of users.docs) {
    if (!doc.id.startsWith('demo_')) continue;      // sólo la gente de demo
    if (!doc.get('currentMood')) continue;          // quien no tiene mood, se queda sin él
    lote.update(doc.ref, {
      moodExpiresAt: Timestamp.fromMillis(ahora + HORAS_MOOD * 3600 * 1000),
      lastOnline: FieldValue.serverTimestamp(),
    });
    gente++;
  }
  await lote.commit();

  // Las historias vivas se renuevan; las caducadas destacadas se quedan como
  // están (son el archivo del perfil y no deben revivir).
  const fotos = await db.collection('fotos').get();
  let historias = 0;
  lote = db.batch();
  for (const doc of fotos.docs) {
    if (!doc.id.startsWith('demo_') && !String(doc.get('userId') || '').startsWith('demo_')) continue;
    if (doc.get('kind') !== 'historia') continue;
    if (!doc.get('expiresAt')) continue;            // destacada ya caducada: no se toca
    lote.update(doc.ref, { expiresAt: Timestamp.fromMillis(ahora + HORAS_HISTORIA * 3600 * 1000) });
    historias++;
  }
  await lote.commit();

  console.log(`Refrescados ${gente} moods y ${historias} historias de demostración.`);
}

main().catch((e) => {
  console.error('no se pudo refrescar la demo:', e.message);
  process.exit(1);
});
