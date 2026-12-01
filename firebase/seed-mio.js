/**
 * Siembra HISTORIAS y DESTACADOS en las cuentas REALES (las de Pau, no las
 * `demo_*`), para poder probar en el propio perfil los paneles de "quién la ha
 * visto", los "me gusta" y las carpetas de historias destacadas.
 *
 *   node seed-mio.js            → todas las cuentas reales no-QA
 *   node seed-mio.js <uid>      → sólo esa
 *
 * No genera imágenes nuevas: reutiliza las que ya subió `seed-fotos.js` al
 * emulador de Storage, creando documentos `fotos` nuevos que apuntan a las
 * mismas URLs. Para probar la interfaz da igual de quién sea la cara, y así no
 * hace falta ImageMagick ni volver a subir nada.
 *
 * Es idempotente: borra antes lo que haya sembrado con `mio: true`.
 */
process.env.FIRESTORE_EMULATOR_HOST ||= '127.0.0.1:8181';
process.env.FIREBASE_AUTH_EMULATOR_HOST ||= '127.0.0.1:9099';
process.env.FIREBASE_STORAGE_EMULATOR_HOST ||= '127.0.0.1:9199';

const { initializeApp } = require('firebase-admin/app');
const { getFirestore, Timestamp } = require('firebase-admin/firestore');

initializeApp({ projectId: 'demo-moodi' });
const db = getFirestore();

const H = 3600 * 1000;

/** Cuentas de usar y tirar de las pruebas automáticas: no son de nadie. */
const esQA = (n) => /^(qa|test|prueba)\b/i.test((n || '').trim());

async function limpiar(uid) {
  for (const col of ['fotos', 'destacados']) {
    const q = await db.collection(col).where('userId', '==', uid).where('mio', '==', true).get();
    for (const d of q.docs) await d.ref.delete();
  }
}

async function main() {
  const soloUid = process.argv[2];

  // De dónde copiamos las imágenes: las historias ya sembradas de la demo.
  // Sólo las de la SIEMBRA de demostración (`demo: true`). Antes cogía
  // cualquier `kind == historia`, y ahí caen también los documentos que este
  // mismo guion dejó en pasadas anteriores (`mio: true`): si el emulador de
  // Storage se reinició por medio, esos apuntan a ficheros que ya no existen
  // y se copiaban URLs muertas —403 al pintarlas— en bucle, siembra tras
  // siembra. Las `demo: true` acaban de subirse en `seed-fotos.js`.
  const pool = await db.collection('fotos').where('kind', '==', 'historia').where('demo', '==', true).limit(40).get();
  if (pool.empty) {
    console.error('No hay historias de demo de las que copiar. Lanza antes `node seed-fotos.js`.');
    process.exit(1);
  }
  // Se copia la URL, pero el `path` de la foto de demostracion se guarda en
  // `pathPrestado`, NO en `path`. Es la pieza que evita que este guion se pegue
  // un tiro en el pie:
  //
  // el fichero de Storage lo borra siempre el servidor, en el disparador
  // `onFotoDeleted` (functions/index.js), que borra lo que haya en el `path` del
  // apunte borrado. Como estos apuntes REUTILIZAN la imagen de la demostracion,
  // ponerles su `path` hacia que el `limpiar()` de la pasada siguiente borrase el
  // fichero COMPARTIDO: las historias de la demo se quedaban con la URL viva pero
  // sin fichero detras (403 al pintarlas) y habia que resembrarlo todo. Paso el
  // 14-ago-2026. Sin `path`, el disparador no tiene nada que borrar y la imagen
  // prestada sigue siendo de quien la subio.
  //
  // `pathPrestado` queda solo para poder rastrear de donde salio cada una: no lo
  // mira nadie mas, y sobre todo no lo mira `onFotoDeleted`.
  const imgs = pool.docs.map((d) => ({ url: d.get('url'), path: d.get('path') }));

  const users = await db.collection('users').get();
  const destino = users.docs.filter((d) => {
    if (soloUid) return d.id === soloUid;
    return !d.id.startsWith('demo_') && d.get('demo') !== true && !esQA(d.get('name'));
  });

  if (!destino.length) {
    console.error('No he encontrado ninguna cuenta real a la que sembrar.');
    process.exit(1);
  }

  for (const u of destino) {
    const uid = u.id;
    await limpiar(uid);

    const ahora = Date.now();
    const ids = [];

    // 1) Tres historias VIVAS (caducan dentro de 24 h desde su publicación),
    //    para ver la tira, el visor y el panel de estadísticas.
    const vivas = [
      { horas: 5, frase: 'Probando moodi' },
      { horas: 2 },
      { horas: 1, frase: 'Esto tira' },
    ];
    for (let i = 0; i < vivas.length; i++) {
      const im = imgs[(i * 3) % imgs.length];
      const r = await db.collection('fotos').add({
        userId: uid,
        url: im.url,
        pathPrestado: im.path,
        kind: 'historia',
        mio: true,
        mood: u.get('currentMood') || 'fiesta',
        frase: vivas[i].frase || '',
        destacada: false,
        createdAt: Timestamp.fromMillis(ahora - vivas[i].horas * H),
        expiresAt: Timestamp.fromMillis(ahora + (24 - vivas[i].horas) * H),
      });
      ids.push(r.id);
    }

    // 2) Seis historias YA CADUCADAS (sin `expiresAt`, como las deja el
    //    caducador): son las que alimentan el archivo y las que se pueden
    //    meter en una carpeta de destacadas.
    const viejas = [];
    // Qué URL tiene cada historia caducada, para poder sembrar la portada de
    // los destacados con su URL además de con su id.
    const urlDe = {};
    for (let i = 0; i < 6; i++) {
      const im = imgs[(i * 5 + 1) % imgs.length];
      const hace = 30 + i * 14;
      const r = await db.collection('fotos').add({
        userId: uid,
        url: im.url,
        pathPrestado: im.path,
        kind: 'historia',
        mio: true,
        mood: u.get('currentMood') || 'fiesta',
        frase: i === 0 ? 'La del sábado' : '',
        destacada: true,
        createdAt: Timestamp.fromMillis(ahora - hace * H),
        caducadaAt: Timestamp.fromMillis(ahora - (hace - 24) * H),
      });
      viejas.push(r.id);
      urlDe[r.id] = im.url;
    }

    // 3) Dos carpetas de destacadas, que es lo que se quiere poder abrir y
    //    editar desde el perfil. La portada va con id Y con URL, como la
    //    escribe la app desde que ningún destacado nace sin portada (ver
    //    `Destacado.portadaFotoUrl`): sembrando sólo el id, los datos de
    //    prueba eran de una versión que la app ya no produce.
    await db.collection('destacados').add({
      userId: uid,
      nombre: 'Finde',
      mio: true,
      portadaFotoId: viejas[0],
      portadaFotoUrl: urlDe[viejas[0]],
      fotoIds: viejas.slice(0, 3),
      archivada: false,
      createdAt: Timestamp.fromMillis(ahora - 40 * H),
    });
    await db.collection('destacados').add({
      userId: uid,
      nombre: 'Conciertos',
      mio: true,
      portadaFotoId: viejas[3],
      portadaFotoUrl: urlDe[viejas[3]],
      fotoIds: viejas.slice(3, 6),
      archivada: false,
      createdAt: Timestamp.fromMillis(ahora - 20 * H),
    });

    // 4) Vistas y me gusta sobre la historia viva más reciente, para que los
    //    paneles de "quién la ha visto" y "me gusta" tengan algo que enseñar.
    const demos = await db.collection('users').where('demo', '==', true).limit(6).get();
    const ultima = ids[ids.length - 1];
    let n = 0;
    for (const d of demos.docs) {
      await db.doc(`fotos/${ultima}/vistas/${d.id}`).set({
        uid: d.id,
        nombre: d.get('name') ?? '?',
        photoUrl: d.get('photoUrl') ?? null,
        at: Timestamp.fromMillis(ahora - (n + 1) * 7 * 60 * 1000),
      });
      // A la mitad, además, un me gusta.
      if (n % 2 === 0) {
        await db.doc(`fotos/${ultima}/megusta/${d.id}`).set({
          uid: d.id,
          nombre: d.get('name') ?? '?',
          photoUrl: d.get('photoUrl') ?? null,
          at: Timestamp.fromMillis(ahora - (n + 1) * 5 * 60 * 1000),
        });
      }
      n++;
    }

    console.log(`${u.get('name') || uid}: 3 vivas + 6 caducadas, 2 destacadas, ${n} vistas.`);
  }
}

main().then(() => process.exit(0));
