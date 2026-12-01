/**
 * LA CUENTA DE DEMOSTRACIÓN: entrar y que la app ya esté llena.
 *
 *   node firebase/cuenta-demo.js
 *
 * El dueño: *«haz un falso real con un perfil ya rellenado, más usuarios y
 * funcionando, y entrando sin el real»*.
 *
 * Esto crea (o rehace) una cuenta con el perfil TERMINADO — nombre, arroba,
 * descripción, fecha, mood vivo y sitio— y la enreda con la gente que ya está
 * sembrada: la siguen unos cuantos, ella sigue a otros. Al entrar con ella no
 * hay alta que rellenar y las pantallas tienen datos de verdad que enseñar,
 * que es de lo que se trata.
 *
 *   correo:      demo@moodi.test
 *   contraseña:  demo-moodi-123
 *
 * **Va contra el EMULADOR** (proyecto `demo-moodi`), nunca contra producción.
 *
 * El uid es `demo_pau` a propósito: `limpiar-qa.js` salva lo que empieza por
 * `demo_`, y el disparador `onUsuarioCreado` no le pone el sello de QA que la
 * escondería de todas las pantallas. Ver `firebase/alta-usuario.js`.
 */
module.paths.push(require('path').join(__dirname, 'functions', 'node_modules'));

process.env.FIRESTORE_EMULATOR_HOST ||= '127.0.0.1:8181';
process.env.FIREBASE_AUTH_EMULATOR_HOST ||= '127.0.0.1:9099';
process.env.GCLOUD_PROJECT ||= 'demo-moodi';

const { initializeApp } = require('firebase-admin/app');
const { getFirestore, Timestamp } = require('firebase-admin/firestore');
const { getAuth } = require('firebase-admin/auth');
initializeApp({ projectId: 'demo-moodi' });
const db = getFirestore();
const auth = getAuth();

const UID = 'demo_pau';
const CORREO = 'demo@moodi.test';
const CLAVE = 'demo-moodi-123';

(async () => {
  // ── 1. La cuenta ────────────────────────────────────────────────────────
  await auth.deleteUser(UID).catch(() => {});
  await auth.createUser({
    uid: UID,
    email: CORREO,
    emailVerified: true,
    password: CLAVE,
    displayName: 'Pau',
  });

  // ── 2. Dónde está: en medio de la gente sembrada ────────────────────────
  //
  // No se inventa una posición: se coge la MEDIA de la gente que ya hay, así
  // que la cuenta cae donde está el grupo y las pantallas de «a 500 m» tienen
  // a quien enseñar. Poner una coordenada a mano es como acaba uno con una
  // demo vacía en medio del campo.
  const gente = await db.collection('users').get();
  let sx = 0, sy = 0, n = 0;
  const vecinos = [];
  gente.forEach((d) => {
    if (!d.id.startsWith('demo_') || d.id === UID) return;
    const v = d.data();
    if (typeof v.lat !== 'number' || typeof v.lng !== 'number') return;
    sx += v.lat; sy += v.lng; n++;
    vecinos.push({ uid: d.id, nombre: v.name, privado: v.visibility === false });
  });
  const lat = n ? sx / n : 41.3919;
  const lng = n ? sy / n : 2.1650;

  const ahora = new Date();
  await db.doc(`users/${UID}`).set({
    name: 'Pau',
    bio: 'Cerveza, terraza y música que no sea reguetón.',
    city: '',
    email: CORREO,
    visibility: true,
    shareLocation: true,
    verMeEdadMin: 18,
    verMeEdadMax: 120,
    birthDate: Timestamp.fromDate(new Date(1996, 7, 12)),
    consentAt: Timestamp.fromDate(ahora),
    createdAt: Timestamp.fromDate(ahora),
    lastOnline: Timestamp.fromDate(ahora),
    photoUrl: null,
    blocked: [],
    connections: 0, moodsCount: 4, aftersCount: 1,
    seguidoresCount: 0, seguidosCount: 0, likesCount: 0, heartsCount: 0,
    currentEstado: 'Buscando plan para esta noche',
    moodPropio: null,
    currentMood: 'fiesta',
    moodUpdatedAt: Timestamp.fromDate(ahora),
    // Ocho horas: si caduca, la cuenta deja de ver a nadie y de aparecer, y la
    // demo se queda muda sin que se entienda por qué.
    moodExpiresAt: Timestamp.fromDate(new Date(ahora.getTime() + 8 * 3600 * 1000)),
    lat, lng,
  }, { merge: true });

  // ── 3. La arroba ────────────────────────────────────────────────────────
  await db.doc(`arrobas/pau`).set({ uid: UID, at: Timestamp.fromDate(ahora) }).catch(() => {});
  await db.doc(`users/${UID}`).set({ arroba: 'pau', arrobaClave: 'pau' }, { merge: true });

  // ── 4. Enredada con la gente ────────────────────────────────────────────
  //
  // Un perfil a cero seguidores no es «un perfil nuevo», es un perfil que
  // parece roto. Se siguen doce y la siguen ocho, todos de la siembra.
  const sigue = vecinos.slice(0, 12);
  const siguen = vecinos.slice(12, 20);
  const lote = db.batch();
  for (const v of sigue) {
    lote.set(db.doc(`follows/${UID}_${v.uid}`), {
      from: UID, to: v.uid, state: 'activo', at: Timestamp.fromDate(ahora),
    });
  }
  for (const v of siguen) {
    lote.set(db.doc(`follows/${v.uid}_${UID}`), {
      from: v.uid, to: UID, state: 'activo', at: Timestamp.fromDate(ahora),
    });
  }
  await lote.commit();

  console.log('CUENTA DE DEMOSTRACIÓN lista');
  console.log('   correo:     %s', CORREO);
  console.log('   contraseña: %s', CLAVE);
  console.log('   uid:        %s', UID);
  console.log('   sitio:      %s, %s (la media de %d personas sembradas)',
    lat.toFixed(5), lng.toFixed(5), n);
  console.log('   sigue a %d · la siguen %d', sigue.length, siguen.length);
  console.log('\\nLos contadores los cuadra el disparador; si no, '
    + 'node firebase/recontar-contadores.js');
})().catch((e) => { console.error(e.message); process.exit(1); });
