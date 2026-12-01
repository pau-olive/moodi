/**
 * Siembra la gente de demostración de moodi en el emulador.
 *
 *   node seed.js            → siembra en el punto por defecto
 *   node seed.js 41.39 2.16 → siembra alrededor de esas coordenadas
 *
 * ── Qué se siembra y por qué así ───────────────────────────────────────────
 * 36 personas: 24 dentro de los 500 m (las que salen en Cerca y en el mapa) y
 * 12 más lejos (las bolitas anónimas de la vista amplia).
 *
 * El reparto NO es decorativo: cada cosa que el producto sabe hacer tiene que
 * tener a alguien que la enseñe, porque una demo en la que todo el mundo se
 * parece no deja juzgar nada. Con 27 personas casi todas de "Fiesta" y con el
 * mismo chip, la lista de Cerca era una fila repetida veinte veces.
 *
 *   · LOS SEIS MOODS repartidos (4-5 por mood; No molestar sólo dos, que
 *     además NO deben salir en Cerca: están para probar la regla).
 *   · FRASES DE ESTADO distintas, todas del catálogo real
 *     (`app/lib/core/estados.dart`). Van en `currentEstado`, que es el
 *     identificador con el que la app resuelve la frase contra el catálogo.
 *   · MOODS PROPIOS por los DOS caminos, que se pintan distinto: cuatro con
 *     bola 3D compuesta (`moodPropio.comp`) y cuatro con un emoji del catálogo
 *     3D (`moodPropio` SIN `comp`). Ver `core/mood_propio.dart`.
 *   · PERFILES PRIVADOS (5) en las cuatro situaciones posibles respecto al
 *     dueño: mutuo, sólo él a ella, sólo ella a él, y sin relación. Es lo que
 *     hace que se vea la diferencia entre contenido visible y contenido
 *     oculto. Quién sigue a quién lo siembra `seed-social.js`.
 *   · CHAT CERRADO (4 con `chatSoloSeguidores`), unos a los que el dueño sigue
 *     —y entonces puede escribir— y otros no —y sale el candado—.
 *   · EDADES de 19 a 52, nombres y descripciones con voz propia, y TRES
 *     personas SIN FOTO de perfil (`demoSinFoto`), que es un caso real que hay
 *     que poder ver.
 *
 * Las historias y las fotos las pone `seed-fotos.js`; los seguimientos y las
 * carpetas de destacados, `seed-social.js`. Los tres entran por `./demo.sh`.
 *
 * Se puede relanzar las veces que haga falta: los ids son fijos y con prefijo
 * `demo_` (que es lo que salva a estas cuentas del barrido de QA — el criterio
 * es el ID, no el campo `demo`; ver `docs/qa-cuentas.md`) y se escribe con
 * `merge`, así que nunca se duplica nadie.
 */
// El cerrojo, SOLO al llamarlo a mano. `cerrojo.js` funciona relanzando el
// guion por debajo de `flock`, asi que si se tomara al importarlo, un
// `require('./seed.js')` para leer las listas volveria a arrancar seed.js como
// programa principal y sembraria de rebote. Paso: se movio la demo entera a
// las coordenadas por defecto por leer una lista.
if (require.main === module) require('./cerrojo.js').tomar(__filename);

process.env.FIRESTORE_EMULATOR_HOST ||= '127.0.0.1:8181';
process.env.FIREBASE_AUTH_EMULATOR_HOST ||= '127.0.0.1:9099';

const { initializeApp } = require('firebase-admin/app');
const { getFirestore, Timestamp, FieldValue } = require('firebase-admin/firestore');

const { colorDe } = require('./colores-demo.js');
initializeApp({ projectId: process.env.GCLOUD_PROJECT || 'demo-moodi' });
const db = getFirestore();

const BASE_LAT = Number(process.argv[2]) || 41.3919;
const BASE_LNG = Number(process.argv[3]) || 2.1650;

// Metros → grados (aprox. suficiente para 500 m).
const M_LAT = 1 / 111320;
const mLng = (lat) => 1 / (111320 * Math.cos((lat * Math.PI) / 180));

/** Coloca a alguien a `meters` del centro, en un ángulo estable. */
function place(meters, bearingDeg) {
  const b = (bearingDeg * Math.PI) / 180;
  return {
    lat: BASE_LAT + meters * Math.cos(b) * M_LAT,
    lng: BASE_LNG + meters * Math.sin(b) * mLng(BASE_LAT),
  };
}

// ── Atajos para el mood propio ─────────────────────────────────────────────
//
// Dos caminos, y los dos tienen que verse en la lista y en el mapa:
//
//  · `bola(...)` → emoji COMPUESTO por piezas (`comp`), la bola 3D que se hace
//    en el constructor. `emoji` sigue siendo obligatorio: es el respaldo que
//    pinta quien no sabe de composiciones (ver `MoodPropio.emoji`).
//  · `emoji3d(...)` → uno del catálogo de Fluent Emoji (`core/emojis3d.dart`),
//    SIN `comp`. Es el otro camino del creador de mood.
//
// Los índices de `comp` van dentro de los topes del catálogo de piezas
// (kEmojiTonos 10, kEmojiOjos 12, kEmojiBocas 11, kEmojiExtras 12, 3 extras
// como mucho); si algún día se recortan, `EmojiComp.fromMap` los satura y
// sigue pintando una bola, no un hueco.
const bola = (texto, base, t, o, b, x = []) => ({
  emoji: '🙂',
  texto,
  base,
  comp: { t, o, b, x },
});
const emoji3d = (emoji, texto, base) => ({ emoji, texto, base });

// ── El reparto ─────────────────────────────────────────────────────────────
//
// Las descripciones son lo primero que se lee en la ficha, así que cada una
// dice algo concreto de esa persona esta noche. Con frases intercambiables
// ("Buen rollo y conversación") las 36 fichas se leen como una sola y no se
// puede juzgar la pantalla.
//
// `estado` sale del catálogo de `core/estados.dart` y cuelga del MISMO mood
// que la persona: un estado de Fiesta en alguien de Relax hereda el color
// equivocado y la fila se lee mal.
//
// `metros` y `rumbo` reparten a la gente por los tres tramos (corto, medio y
// largo): si estuvieran todos a 20 m, las filas dirían todas "a 50 m" y la
// pantalla no enseñaría nada del sistema de tramos. Ojo: `mover-demo.js` los
// recoloca con su propio reparto cuando la demo se ancla a alguien; esto es la
// foto de partida.
const PEOPLE = [
  // ── Quiero conocer gente ────────────────────────────────────────────────
  {
    id: 'nerea', name: 'Nerea', age: 19, mood: 'conocer_gente',
    estado: 'Primera vez aquí', metros: 12, rumbo: 60,
    bio: 'Primera noche fuera desde los exámenes. Que alguien me diga dónde va la gente.',
  },
  {
    id: 'sergi', name: 'Sergi', age: 31, mood: 'conocer_gente',
    estado: 'Nuevo en la ciudad', metros: 34, rumbo: 95,
    bio: 'Llegué en marzo y todavía no sé pedir un cortado en catalán. Enséñame el barrio.',
  },
  {
    id: 'aitana', name: 'Aitana', age: 22, mood: 'conocer_gente',
    estado: 'Dame conversación', metros: 44, rumbo: 10,
    bio: 'Hablo con todo el mundo, es un defecto. Si te aburres, ven.',
    moodPropio: bola('Modo saludar', 'conocer_gente', 2, 4, 3, [1]),
  },
  {
    // Sin foto de perfil Y privada: dos casos raros en la misma ficha, a
    // propósito. Ella sigue al dueño pero él a ella no, así que su contenido
    // tiene que salir CERRADO (ver `seed-social.js`).
    id: 'nour', name: 'Nour', age: 26, mood: 'conocer_gente',
    estado: '¿Quién anda por aquí?', metros: 150, rumbo: 300,
    bio: 'Acabo de mudarme a tres calles de aquí y no conozco a nadie todavía.',
    profilePrivate: true, sinFoto: true,
  },

  // ── Fiesta ──────────────────────────────────────────────────────────────
  {
    id: 'laura', name: 'Laura', age: 24, mood: 'fiesta',
    estado: '¡Este temazo!', metros: 18, rumbo: 20,
    bio: 'Techno hasta que enciendan las luces. Vengo con Marina y no pensamos sentarnos.',
  },
  {
    id: 'bruno', name: 'Bruno', age: 27, mood: 'fiesta',
    estado: 'Cerveza en mano', metros: 95, rumbo: 200,
    bio: 'De Gràcia, salgo casi todos los findes y siempre acabo en el mismo bar. Hoy no.',
  },
  {
    id: 'rocio', name: 'Rocío', age: 20, mood: 'fiesta',
    estado: 'Bailando', metros: 190, rumbo: 250,
    bio: 'Bailo fatal y me da exactamente igual.',
    moodPropio: emoji3d('🥳', 'Cumpleaños ajeno', 'fiesta'),
  },
  {
    id: 'javi', name: 'Javi', age: 26, mood: 'fiesta',
    estado: 'Entrada conseguida', metros: 480, rumbo: 330,
    bio: 'Si suena house me perdéis. Estaré delante de la cabina.',
  },
  {
    // Chat cerrado y el dueño NO la sigue: tiene que salir el candado.
    id: 'txell', name: 'Txell', age: 29, mood: 'fiesta',
    estado: 'Cumpleaños', metros: 260, rumbo: 40,
    bio: 'Cumplo treinta el lunes y lo estoy alargando desde el jueves.',
    chatSoloSeguidores: true,
    moodPropio: emoji3d('🎂', 'Treinta y sigo', 'fiesta'),
  },

  // ── Buen rollo ──────────────────────────────────────────────────────────
  {
    id: 'alex', name: 'Alex', age: 34, mood: 'buen_rollo',
    estado: 'Caña al sol', metros: 120, rumbo: 220,
    bio: 'Sin prisa: una birra, una conversación larga y a casa andando.',
  },
  {
    id: 'pau', name: 'Pau', age: 29, mood: 'buen_rollo',
    estado: 'Finde redondo', metros: 160, rumbo: 120,
    bio: 'Vengo del concierto con el subidón puesto y nadie con quien gastarlo.',
  },
  {
    // Privada y SIN relación con el dueño: su contenido queda oculto. Es el
    // contraste directo con Claudia, que es privada pero mutua.
    id: 'lucia', name: 'Lucía', age: 38, mood: 'buen_rollo',
    estado: 'Cotilleo sano', metros: 260, rumbo: 260,
    bio: 'Vengo a escuchar: hablar ya hablo todo el día en el trabajo.',
    profilePrivate: true,
  },
  {
    id: 'gerard', name: 'Gerard', age: 45, mood: 'buen_rollo',
    estado: 'Cine con amigos', metros: 300, rumbo: 80,
    bio: 'Salgo poco y con los mismos de siempre. Hoy me han dejado tirado.',
    moodPropio: bola('Plan de barrio', 'buen_rollo', 6, 1, 8, [0, 4]),
  },

  // ── After ───────────────────────────────────────────────────────────────
  {
    id: 'ivan', name: 'Iván', age: 25, mood: 'after',
    estado: 'Una más y a casa', metros: 390, rumbo: 190,
    bio: 'Cierran a las tres y yo empiezo a las tres. Decidme dónde sigue.',
  },
  {
    id: 'marina', name: 'Marina', age: 23, mood: 'after',
    estado: 'Sigo despierta', metros: 470, rumbo: 150,
    bio: 'La que propone el after y la que luego se arrepiente. Hoy también.',
    moodPropio: bola('La última, va', 'after', 8, 7, 2, [3]),
  },
  {
    // Chat cerrado, y él SÍ sigue al dueño — pero el dueño a él no. Seguir en
    // un solo sentido no abre la conversación hacia él: el candado se queda.
    id: 'bilal', name: 'Bilal', age: 32, mood: 'after',
    estado: 'Buscando taxi', metros: 210, rumbo: 330,
    bio: 'Salgo de currar cuando los demás vuelven a casa. Aquí estoy.',
    chatSoloSeguidores: true,
  },
  {
    // Chat cerrado y el dueño SÍ la sigue: aquí la conversación está abierta.
    id: 'saray', name: 'Saray', age: 21, mood: 'after',
    estado: 'Charla de madrugada', metros: 430, rumbo: 10,
    bio: 'Lo mejor de la noche pasa a las seis, sentados en un bordillo.',
    chatSoloSeguidores: true,
    moodPropio: emoji3d('🍹', 'Modo bordillo', 'after'),
  },

  // ── Relax ───────────────────────────────────────────────────────────────
  {
    // Privada y MUTUA con el dueño: su contenido sí se ve. El caso bueno.
    id: 'claudia', name: 'Claudia', age: 41, mood: 'relax',
    estado: 'Café en la terraza', metros: 430, rumbo: 280,
    bio: 'Terraza, vino y que no haya que hablar a gritos. No pido más.',
    profilePrivate: true,
  },
  {
    // Privada y el dueño la sigue (aceptado), pero ella a él no. También se ve.
    id: 'dani', name: 'Dani', age: 33, mood: 'relax',
    estado: 'Rato tranquilo', metros: 490, rumbo: 300,
    bio: 'Modo tranquilo. He venido a que me cuenten cosas.',
    profilePrivate: true,
  },
  {
    // Privada, chat cerrado y con la solicitud del dueño PENDIENTE de aceptar.
    id: 'emma', name: 'Emma', age: 36, mood: 'relax',
    estado: 'Móvil boca abajo', metros: 230, rumbo: 170,
    bio: 'He salido a que me dé el aire, no a hablar. Pero si insistes.',
    profilePrivate: true, chatSoloSeguidores: true,
  },
  {
    id: 'hugo', name: 'Hugo', age: 52, mood: 'relax',
    estado: 'Domingo lento', metros: 350, rumbo: 120,
    bio: 'A mi edad ya sé que lo mejor de salir es volver pronto.',
    sinFoto: true,
    moodPropio: bola('Sin prisa', 'relax', 4, 10, 5),
  },
  {
    id: 'iris', name: 'Iris', age: 28, mood: 'relax',
    estado: 'Sin ruido', metros: 140, rumbo: 250,
    bio: 'Vengo del turno de noche del hospital. Hoy sólo quiero sentarme.',
    moodPropio: emoji3d('☕', 'Descafeinado', 'relax'),
  },

  // ── No molestar ─────────────────────────────────────────────────────────
  // NO deben aparecer en Cerca. Están para probar la regla, y son dos y no uno
  // para que se note que la ausencia es sistemática y no un caso suelto.
  {
    id: 'oculta', name: 'Nadia', age: 28, mood: 'no_molestar',
    estado: 'No molestar', metros: 15, rumbo: 45,
    bio: 'Hoy no, gracias. Mañana igual.',
  },
  {
    id: 'adria', name: 'Adrià', age: 40, mood: 'no_molestar',
    estado: 'Ocupado', metros: 80, rumbo: 140,
    bio: 'De guardia hasta las ocho. Ni me escribáis.',
  },
];

/// Gente de LEJOS, la que sólo se ve en la vista amplia del radar (anónima).
///
/// Van en tres grupos y no sueltos a propósito: la vista amplia sólo enseña
/// una zona si hay al menos tres personas en ella (k-anonimato), así que doce
/// personas repartidas al azar por 2 km no se verían **nunca** y parecería que
/// la pantalla está rota. Cada grupo comparte anillo y cuña.
///
/// Los ids `demo_l1`…`demo_l12` no son cosméticos: `mover-demo.js` los lee para
/// devolver a cada uno a SU hueco de la lista `LEJOS` cuando recoloca la demo.
///
/// Ninguno entra en Cerca: están todos a más de 500 m.
const PEOPLE_LEJOS = [
  // Grupo 1 · a unos 700-800 m, casi todos de fiesta ⇒ zona "Fiesta".
  { id: 'l1', name: 'Ona', age: 24, mood: 'fiesta', estado: 'Sábado noche', metros: 700, rumbo: 25, bio: 'Cumpleaños de una amiga. Somos ocho y ya vamos tarde.' },
  { id: 'l2', name: 'Roc', age: 30, mood: 'fiesta', estado: 'Va a ser larga', metros: 740, rumbo: 30, bio: 'Salgo poco, pero cuando salgo, salgo.' },
  { id: 'l3', name: 'Sara', age: 22, mood: 'fiesta', estado: 'Botellón', metros: 780, rumbo: 35, bio: 'Vengo del preestreno y quiero seguir en algún sitio.' },
  { id: 'l4', name: 'Guim', age: 25, mood: 'buen_rollo', estado: 'Con la peña', metros: 820, rumbo: 40, bio: 'Buen rollo y poco más. No busco nada raro.' },
  // Grupo 2 · a 1,3-1,5 km, afters ⇒ zona "After".
  { id: 'l5', name: 'Nil', age: 26, mood: 'after', estado: 'Hasta que salga el sol', metros: 1300, rumbo: 205, bio: 'El after es un estado mental.' },
  { id: 'l6', name: 'Berta', age: 19, mood: 'after', estado: 'Quedan pocos', metros: 1350, rumbo: 210, bio: 'Aún no me he tomado la primera y ya sé cómo acaba.' },
  { id: 'l7', name: 'Marc', age: 35, mood: 'after', estado: 'Hambre de after', metros: 1420, rumbo: 215, bio: 'Vengo de currar en una barra. Ahora me toca a mí.' },
  { id: 'l8', name: 'Idoia', age: 21, mood: 'relax', estado: 'Con poca energía', metros: 1480, rumbo: 220, bio: 'Bajo el ritmo y subo la conversación.' },
  // Grupo 3 · a 1,6-1,8 km, empatados ⇒ zona sin mood claro (mezcla).
  { id: 'l9', name: 'Teo', age: 42, mood: 'relax', estado: 'Con sueño', metros: 1600, rumbo: 295, bio: 'Paseo, hablo un rato y me vuelvo pronto.', sinFoto: true },
  { id: 'l10', name: 'Ari', age: 24, mood: 'relax', estado: 'Viendo una serie', metros: 1680, rumbo: 300, bio: 'Noche de manta o de terraza, según me pilles.' },
  { id: 'l11', name: 'Vega', age: 37, mood: 'conocer_gente', estado: 'Recién llegada', metros: 1740, rumbo: 305, bio: 'Nueva en el barrio y con cero contactos.' },
  { id: 'l12', name: 'Jon', age: 23, mood: 'conocer_gente', estado: 'Con mis amigos', metros: 1800, rumbo: 310, bio: 'Vengo con mi hermano, que no conoce a nadie.' },
];

const TODOS = [...PEOPLE, ...PEOPLE_LEJOS];


/**
 * Manda las escrituras en tandas pequeñas y reintenta las que se pasan de
 * tiempo.
 *
 * Tandas de 10 y no de 500: lo que se busca no es ir rápido, es que **ninguna
 * tanda tarde tanto como para caducar** cuando la máquina está apretada. Y el
 * reintento es con espera creciente, porque si el emulador va justo, insistir
 * al momento sólo añade presión.
 *
 * Si una tanda no sale ni al tercer intento se lanza, y bien lanzado: seguir
 * con la mitad de la gente sembrada es peor que no sembrar — deja la
 * demostración a medias y con pinta de estar bien.
 */
async function escribirPorTandas(escrituras, tanda = 10, intentos = 3) {
  for (let i = 0; i < escrituras.length; i += tanda) {
    const trozo = escrituras.slice(i, i + tanda);
    for (let n = 1; ; n++) {
      try {
        const b = db.batch();
        for (const [ref, datos] of trozo) b.set(ref, datos, { merge: true });
        await b.commit();
        break;
      } catch (e) {
        if (n >= intentos) throw e;
        console.log(`  (el emulador va justo: reintento ${n} de la tanda ${i / tanda + 1})`);
        await new Promise((r) => setTimeout(r, 2000 * n));
      }
    }
  }
}

async function main() {
  const now = Timestamp.now();
  // ── LAS ESCRITURAS SE JUNTAN AQUÍ Y SE MANDAN EN TROZOS ────────────────
  //
  // Antes era un `db.batch()` de 36 fichas y un solo `commit()`. Con el
  // emulador cargado —veinte agentes trabajando encima, carga 25— ese commit se
  // pasa de los 60 s y revienta con DEADLINE_EXCEEDED.
  //
  // Y eso NO se queda en «esta siembra ha fallado»: `demo.sh` lleva
  // `set -euo pipefail`, así que si esto revienta, **los pasos 2 a 7 no llegan
  // a ejecutarse nunca** —fotos, seguimientos, destacados, contadores,
  // arrobas—. Es exactamente como la demostración acabó sin una sola cara y sin
  // un solo seguimiento: no es que nadie los sembrara, es que la tanda moría
  // antes de llegar y el fallo salía como un muro de traza que nadie leía.
  const escrituras = [];
  const batch = { set: (ref, datos) => escrituras.push([ref, datos]) };

  for (const [i, p] of TODOS.entries()) {
    const { lat, lng } = place(p.metros, p.rumbo);
    const birth = new Date();
    birth.setFullYear(birth.getFullYear() - p.age);
    batch.set(db.doc(`users/demo_${p.id}`), {
      name: p.name,
      // El color personal. Lo escribía SÓLO el alta de la app, así que la gente
      // sembrada se quedaba sin él y caía toda al de por defecto: 92 de 103
      // fichas sin color, casi todas moradas, y con pinta de fallo de código.
      // El reparto va por el orden de esta lista —que es el orden por
      // distancia, o sea el orden en que se ven— para que no salgan manchas del
      // mismo color seguidas. Ver `colores-demo.js`.
      colorPerfil: colorDe(p.id),
      city: 'Barcelona',
      address: `Carrer de Mallorca, ${10 + p.metros} · Barcelona`,
      bio: p.bio,
      birthDate: Timestamp.fromDate(birth),
      // OJO: aquí NO va `photoUrl`. Este script se relanza para refrescar la
      // demo y va con `merge`, así que escribir `photoUrl: null` le borraba la
      // cara a todas las fichas y había que volver a pasar `seed-fotos.js`.
      // Quien pone (y quita) las fotos es ese script; éste no las toca.
      currentMood: p.mood,
      currentEstado: p.estado,
      moodUpdatedAt: now,
      moodExpiresAt: Timestamp.fromMillis(Date.now() + 6 * 3600 * 1000),
      // El mood propio se BORRA si esta persona no lleva: con `merge`, no
      // escribirlo dejaría para siempre el de una siembra anterior y el
      // reparto de "unos sí y otros no" se iría perdiendo pasada a pasada.
      moodPropio: p.moodPropio ?? FieldValue.delete(),
      // Los dos interruptores de privacidad, SIEMPRE explícitos por lo mismo:
      // no estar el campo es ser público / tener el chat abierto, y con
      // `merge` un `true` viejo sobreviviría a un reparto nuevo.
      profilePrivate: p.profilePrivate === true,
      chatSoloSeguidores: p.chatSoloSeguidores === true,
      visibility: true,
      shareLocation: true,
      blocked: [],
      lat,
      lng,
      lastOnline: Timestamp.fromMillis(Date.now() - Math.floor(Math.random() * 8) * 60000),
      consentAt: now,
      demo: true,
      // Quién se queda SIN foto de perfil. Lo lee `seed-fotos.js`, que además
      // le borra el `photoUrl` que pudiera tener de una siembra anterior.
      demoSinFoto: p.sinFoto === true,
      // `lejos` = va colocado en la franja anónima (500 m - 2 km) y NO se
      // arrastra al radio de Cerca cuando entra alguien. Ver syncDemoNeighbours.
      lejos: p.metros > 500,
      connections: 12 + Math.floor(Math.random() * 90),
      moodsCount: 5 + Math.floor(Math.random() * 40),
      aftersCount: Math.floor(Math.random() * 14),

      // ── LOS CAMPOS QUE SÓLO ESCRIBÍA EL ALTA ────────────────────────────
      //
      // Todo lo de aquí abajo lo escribe `repo.dart` al crear una cuenta de
      // verdad y esta siembra NO lo escribía. Ya ha mordido tres veces —con
      // `colorPerfil` (todas las fichas del mismo violeta), con la arroba
      // (fichas a medias en el buscador) y con estos contadores (perfiles a
      // cero)—, así que la ficha sembrada nace ahora con la MISMA FORMA que la
      // del alta. La lista completa de qué escribe cada camino está en
      // `docs/campos-de-la-ficha.md`.

      // LOS DOS PELIGROSOS. Un documento SIN estos campos se cae de la consulta
      // de Cerca sin dar ningún error, porque Firestore descarta en una
      // desigualdad los documentos que no tienen el campo por el que se filtra.
      // Hoy las 36 fichas los tienen, pero NO porque se sembraran: se los puso
      // a mano `migrar-franja-edad.js` una vez. La siguiente persona de
      // demostración que se añadiera nacería invisible, y nadie lo notaría.
      verMeEdadMin: 18,
      verMeEdadMax: 120,

      // Los contadores del perfil. A cero y no ausentes: la ficha los lee de
      // aquí, y «no consta» se pinta igual de vacío que un cero pero además no
      // se puede sumar. Los valores de verdad los pone `seed-social.js` (por
      // los disparadores) y los cuadra `recontar-contadores.js`, que corre al
      // final de `demo.sh`.
      seguidoresCount: 0,
      seguidosCount: 0,
      likesCount: 0,
      heartsCount: 0,

      // La fecha de alta. El panel de administración ordena por ella y cuenta
      // «altas de hoy» con ella, y un documento sin el campo se cae del
      // `orderBy` en silencio: el listado llegó a enseñar 2 personas de 145.
      // Se siembra escalonada hacia atrás para que la gráfica no salga como una
      // barra única, que sería igual de falso que no tenerla.
      createdAt: Timestamp.fromMillis(Date.now() - (i + 1) * 36 * 3600e3),

      // NO se escribe `photoUrl` a propósito: es de `seed-fotos.js`, y como
      // esto va con `merge: true`, ponerlo aquí le borraría el avatar a todo el
      // mundo en cada resiembra.
    }, { merge: true });
  }

  await escribirPorTandas(escrituras);

  const cuenta = (f) => TODOS.filter(f).length;
  const porMood = {};
  for (const p of TODOS) porMood[p.mood] = (porMood[p.mood] || 0) + 1;

  console.log(`Sembradas ${TODOS.length} personas alrededor de ${BASE_LAT}, ${BASE_LNG}`);
  console.log(`  · ${PEOPLE.length} dentro de 500 m · ${PEOPLE_LEJOS.length} más lejos (anónimas en la vista amplia)`);
  console.log(`  · moods: ${Object.entries(porMood).map(([k, v]) => `${k} ${v}`).join(' · ')}`);
  console.log(`  · ${cuenta((p) => p.moodPropio?.comp)} con bola 3D compuesta · ${cuenta((p) => p.moodPropio && !p.moodPropio.comp)} con emoji del catálogo 3D`);
  console.log(`  · ${cuenta((p) => p.profilePrivate)} perfiles privados · ${cuenta((p) => p.chatSoloSeguidores)} con el chat sólo para seguidores`);
  console.log(`  · ${cuenta((p) => p.sinFoto)} sin foto de perfil · 2 en No molestar (no deben salir en Cerca)`);
  console.log('  · falta pasar `seed-fotos.js` (caras e historias) y `seed-social.js` (seguimientos y destacados)');
}

// Sembrar SOLO cuando se llama a este fichero a mano. Sin esta guarda, un
// `require('./seed.js')` para leer la lista de personas ejecutaba la siembra
// entera de rebote, que es de las sorpresas mas caras que hay.
if (require.main === module) {
  main().then(() => process.exit(0)).catch((e) => {
    console.error(e);
    process.exit(1);
  });
}

// Las dos listas son la VERDAD sobre quien es quien en la demostracion: quien
// quiera comprobar si a alguien le han cambiado el nombre por ahi (pasa: los
// barridos de QA escriben con permisos de admin) tiene que poder leerlas sin
// copiarlas, porque una copia se queda vieja el dia que se toque esta.
module.exports = { PEOPLE, PEOPLE_LEJOS };
