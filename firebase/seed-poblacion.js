/**
 * POBLACIÓN DE PRUEBA del dueño: gente + LA SITUACIÓN que quiere probar.
 *
 *   node seed-poblacion.js            → siembra / refresca (idempotente)
 *   node seed-poblacion.js --limpiar  → se lleva SOLO lo suyo
 *   node seed-poblacion.js --sin-fotos → salta las imágenes (rápido)
 *
 * ── Qué es esto y en qué se diferencia de `seed.js` ────────────────────────
 * `seed.js` siembra las 36 personas de DEMOSTRACIÓN: sirven para enseñar el
 * producto. Esto siembra 30 personas más cuyo único motivo de existir es que
 * el dueño pueda EJERCITAR la app desde su cuenta: no basta con que haya
 * gente, tiene que existir la situación —una solicitud sin contestar, una
 * historia a medio ver, un chat con dos sin leer, un corazón de hace seis
 * días—. Una población en la que todo está en su estado feliz no deja probar
 * nada.
 *
 * ── El prefijo, y por qué NO es un capricho ────────────────────────────────
 * Los ids van con `demo_pp_` (pp = población de pruebas). Empiezan por `demo_`
 * a la fuerza y por dos motivos que no se pueden esquivar:
 *
 *  1. `onUsuarioCreado` SELLA con `esQA: true` toda ficha que nazca en el
 *     emulador y no sea el dueño ni empiece por `demo_`. Y una ficha con ese
 *     sello NO LE SALE AL DUEÑO en ninguna pantalla. Sin el prefijo, esta
 *     siembra entera sería invisible para él, sin ningún error que lo contara.
 *  2. `limpiar-qa.js` decide qué es basura POR EL ID: lo que no empieza por
 *     `demo_` se lo lleva el barrido. Sin el prefijo, esta gente duraría 20
 *     minutos.
 *
 * Y el `pp_` de después es lo que los hace distinguibles para poder limpiarlos
 * sin tocar la demo. Además cada ficha lleva `poblacionPruebas: true` y cada
 * documento que se escribe fuera de `users` lleva `pruebaPau: true`: el
 * `--limpiar` borra POR ESO, nunca por un barrido general.
 *
 * ── Se construye al lado y se cambia el puntero al final ───────────────────
 * Nada se borra al empezar. Todos los documentos tienen id FIJO y se escriben
 * con `merge`, así que una resiembra sustituye en el sitio: en ningún instante
 * hay un hueco donde la app se vea vacía. Es la lección de `seed-fotos.js`.
 *
 * ── Los campos que sólo escribe el alta ────────────────────────────────────
 * `verMeEdadMin`/`Max`, `visibility`, `shareLocation`, `createdAt`,
 * `colorPerfil` y los contadores van SIEMPRE. Una ficha sin la franja de edad
 * se cae de Cerca sin dar ningún error (Firestore descarta en una desigualdad
 * los documentos que no tienen el campo). Ver `docs/campos-de-la-ficha.md`.
 */
if (require.main === module) require('./cerrojo.js').tomar(__filename);

process.env.FIRESTORE_EMULATOR_HOST ||= '127.0.0.1:8181';
process.env.FIREBASE_AUTH_EMULATOR_HOST ||= '127.0.0.1:9099';
process.env.FIREBASE_STORAGE_EMULATOR_HOST ||= '127.0.0.1:9199';
process.env.GCLOUD_PROJECT ||= 'demo-moodi';

const { spawnSync } = require('node:child_process');
// OJO al orden: `seed-fotos.js` hace el `initializeApp` (con bucket de
// Storage) al importarse, así que se requiere ANTES de pedir Firestore. Se
// reutilizan sus DIBUJOS en vez de copiarlos: una copia se queda vieja el día
// que se toquen y entonces las caras de una siembra y las de la otra dejan de
// parecerse.
const dibujos = require('./seed-fotos.js');
const { getFirestore, Timestamp, FieldValue } = require('firebase-admin/firestore');
const db = getFirestore();

const LIMPIAR = process.argv.includes('--limpiar');
const SIN_FOTOS = process.argv.includes('--sin-fotos');

const DUENO = process.env.MOODI_ANCLA_UID || 'demo_pau';
const MARCA = 'pruebaPau';            // sello de todo lo que NO es una ficha
const PREFIJO = 'demo_pp_';           // sello de las fichas
const H = 3600 * 1000;
const D = 24 * H;
const u = (slug) => PREFIJO + slug;
const haceH = (h) => Timestamp.fromMillis(Date.now() - h * H);
const haceD = (d) => Timestamp.fromMillis(Date.now() - d * D);
const espera = (ms) => new Promise((r) => setTimeout(r, ms));

// ── LA GENTE ───────────────────────────────────────────────────────────────
//
// `cerca: true` = dentro de los 500 m (sale en Cerca y en el mapa con cara y
// nombre). El resto va a la franja anónima.
//
// CUÁNTOS CERCA, y por qué no todos: la Home recorta la gente cercana a 30
// (tope de `whereIn` de Firestore). La demo ya pone 24 dentro del radio, así
// que aquí van 12 y no 30: con más, la lista se llenaría de gente nueva y
// echaría de Cerca a la de demostración, que es la que enseña los moods.
//
// Las frases salen del catálogo real (`app/lib/core/estados.dart`): un estado
// que no esté en él no se resuelve y la fila se lee mal.
const GENTE = [
  // ── Cerca ──────────────────────────────────────────────────────────────
  { slug: 'abril', name: 'Abril', edad: 27, mood: 'conocer_gente', estado: 'Abierta a planes', color: 'violeta', cerca: true,
    bio: 'Salgo casi cada jueves y siempre acabo en la misma plaza. Estoy abierta a que me saquen de ahí.' },
  { slug: 'hector', name: 'Héctor', edad: 34, mood: 'buen_rollo', estado: 'Caña al sol', color: 'azul', cerca: true,
    bio: 'Trabajo desde casa y a las siete necesito ver a alguien que no sea mi gato.' },
  { slug: 'noa', name: 'Noa', edad: 22, mood: 'fiesta', estado: 'Bailando', color: 'turquesa', cerca: true,
    bio: 'Segundo de Bellas Artes. Salgo a bailar y a mirar a la gente, en ese orden.' },
  { slug: 'omar', name: 'Omar', edad: 31, mood: 'after', estado: 'Buscando taxi', color: 'verde', cerca: true,
    privado: true,
    bio: 'Cocinero. Cuando cierro, la ciudad ya está en la parte buena de la noche.' },
  { slug: 'carla', name: 'Carla', edad: 29, mood: 'relax', estado: 'Café en la terraza', color: 'oliva', cerca: true,
    privado: true,
    bio: 'Prefiero una terraza con cuatro personas que un local con cuarenta.' },
  { slug: 'ruben', name: 'Rubén', edad: 38, mood: 'buen_rollo', estado: 'Cine con amigos', color: 'naranja', cerca: true,
    sinFoto: true, sinBio: true },
  { slug: 'yaiza', name: 'Yaiza', edad: 24, mood: 'fiesta', estado: '¡Este temazo!', color: 'rojo', cerca: true,
    bio: 'Pincho los sábados en un sitio pequeño de Sants. Entre semana soy otra persona.',
    moodPropio: { emoji: '🙂', texto: 'Modo cabina', base: 'fiesta', comp: { t: 3, o: 6, b: 4, x: [2] } } },
  { slug: 'dario', name: 'Darío', edad: 41, mood: 'relax', estado: 'Sin ruido', color: 'rosa', cerca: true,
    bio: 'Cuarenta y uno y por fin sin ganas de demostrar nada. Se está muy bien aquí.',
    moodPropio: { emoji: '🌙', texto: 'Media luz', base: 'relax' } },
  { slug: 'elena', name: 'Elena', edad: 26, mood: 'conocer_gente', estado: 'Nueva en la ciudad', color: 'ciruela', cerca: true,
    chatCerrado: true,
    bio: 'Llevo tres semanas aquí y conozco a mis compañeros de piso y a nadie más.' },
  { slug: 'tomas', name: 'Tomás', edad: 45, mood: 'no_molestar', estado: 'Ocupado', color: 'grafito', cerca: true,
    bio: 'De guardia. No es personal.' },
  // SIN MOOD: exactamente como los deja `expireMoods` al caducar (currentMood
  // y moodExpiresAt a null). NO deben salir en Cerca ni en el mapa.
  { slug: 'pepa', name: 'Pepa', edad: 33, mood: null, color: 'violeta', cerca: true,
    bio: 'Hoy no he puesto mood. A ver si mañana.' },
  { slug: 'zoe', name: 'Zoe', edad: 19, mood: 'after', estado: 'Charla de madrugada', color: 'azul', cerca: true,
    bio: 'Primer año fuera de casa. Todavía me parece increíble poder volver a las seis.' },

  // ── Lejos (franja anónima, 500 m - 2 km) ───────────────────────────────
  { slug: 'manu', name: 'Manu', edad: 28, mood: 'fiesta', estado: 'Sábado noche', color: 'turquesa',
    bio: 'Vengo de currar doce horas. Hoy me lo he ganado.' },
  { slug: 'alba', name: 'Alba', edad: 35, mood: 'relax', estado: 'Rato tranquilo', color: 'verde',
    bio: 'Enfermera. Mi finde empieza el martes, así que salgo cuando no sale nadie.' },
  { slug: 'kevin', name: 'Kevin', edad: 21, mood: 'conocer_gente', estado: 'Vengo solo', color: 'oliva',
    bio: 'He venido solo a propósito, a ver qué pasa.' },
  { slug: 'sofia', name: 'Sofía', edad: 30, mood: 'buen_rollo', estado: 'Buenas vibras', color: 'naranja',
    privado: true,
    bio: 'Cuento poco de mí por aquí, pero en persona no callo.' },
  { slug: 'ines', name: 'Inés', edad: 44, mood: 'relax', estado: 'Tranquila', color: 'rojo',
    sinBio: true },
  { slug: 'lluc', name: 'Lluc', edad: 23, mood: 'after', estado: 'Última copa', color: 'rosa',
    sinFoto: true,
    bio: 'Estudio de día, sirvo copas de noche y duermo cuando puedo.' },
  { slug: 'greta', name: 'Greta', edad: 26, mood: 'fiesta', estado: 'Modo fiesta', color: 'ciruela',
    bio: 'Alemana, llevo dos años aquí y ya me quejo del metro como una local.' },
  { slug: 'raul', name: 'Raúl', edad: 39, mood: 'buen_rollo', estado: 'De buenas', color: 'grafito',
    bio: 'Padre de dos, una noche libre al mes. Hoy es la noche.' },
  { slug: 'mireia', name: 'Mireia', edad: 20, mood: 'conocer_gente', estado: 'Buscando plan', color: 'violeta',
    bio: 'De Girona, aquí de exámenes. Alguien que me diga dónde se cena tarde.' },
  { slug: 'xavi', name: 'Xavi', edad: 37, mood: 'after', estado: 'Modo after', color: 'azul',
    bio: 'Ya no aguanto los afters, pero sigo yendo. La esperanza es lo último.' },
  { slug: 'luna', name: 'Luna', edad: 25, mood: 'fiesta', estado: 'Fiesta total', color: 'turquesa',
    bio: 'Guardo todo lo que hago. Mi perfil es medio diario, medio álbum.' },
  { slug: 'enzo', name: 'Enzo', edad: 32, mood: 'relax', estado: 'Modo relax', color: 'verde',
    bio: 'Argentino en Poblenou. Mate, playa y poco más.' },
  { slug: 'paula', name: 'Paula', edad: 29, mood: 'buen_rollo', estado: 'Sonriendo', color: 'oliva',
    bio: 'Organizo los planes de mi grupo desde 2014. Alguien tiene que hacerlo.' },
  { slug: 'said', name: 'Said', edad: 36, mood: 'conocer_gente', estado: 'Ganas de charla', color: 'naranja',
    bio: 'Me mudé por trabajo y estoy rehaciendo el círculo desde cero.' },
  { slug: 'vera', name: 'Vera', edad: 48, mood: 'relax', estado: 'Con poca energía', color: 'rojo',
    privado: true, sinFoto: true,
    bio: 'A los cuarenta y ocho una sale menos, pero sale mejor.' },
  { slug: 'nico', name: 'Nico', edad: 22, mood: 'after', estado: 'Una más y a casa', color: 'rosa',
    bio: 'Siempre digo la última y nunca es la última.' },
  { slug: 'chloe', name: 'Chloe', edad: 27, mood: 'fiesta', estado: 'Bailando', color: 'ciruela',
    bio: 'Francesa, bailarina, y sí, bailo también cuando no me pagan.' },
  { slug: 'gonzalo', name: 'Gonzalo', edad: 52, mood: 'buen_rollo', estado: 'Caña al sol', color: 'grafito',
    bio: 'Vengo del barrio de toda la vida. Conozco a media calle y a nadie de aquí dentro.' },
  // Segunda persona SIN MOOD, para que se vea que la ausencia es sistemática
  // y no un caso suelto (mismo criterio que los dos "No molestar" de la demo).
  { slug: 'aleix', name: 'Aleix', edad: 31, mood: null, color: 'violeta',
    bio: 'Hoy me quedo en casa.' },
];

// ── LAS RELACIONES CON EL DUEÑO ────────────────────────────────────────────
//
// Los cuatro cruces del seguimiento, y los dos sentidos de la solicitud.
//
// AVISO IMPORTANTE, comprobado en su ficha: el perfil del dueño es PÚBLICO
// (`profilePrivate` ni siquiera está en su documento). Con perfil público un
// seguimiento hacia él NACE ACEPTADO, así que por el camino de la app nunca
// habría una solicitud que aprobar. Las de `PIDEN_SEGUIRME` se escriben aquí
// DIRECTAMENTE en `pendiente` con el SDK de admin, que se salta las reglas.
// Se ven y se pueden aceptar; lo que no se puede es reproducirlas desde la app
// sin poner su perfil en privado.
const ME_SIGUEN = ['abril', 'ruben', 'noa', 'kevin', 'manu', 'greta', 'chloe', 'nico', 'gonzalo', 'yaiza', 'sofia', 'alba'];
const SIGO = ['abril', 'ruben', 'hector', 'dario', 'luna', 'paula', 'sofia', 'alba', 'enzo'];
const PIDO_SEGUIR = ['omar', 'vera'];      // solicitud MÍA sin contestar (privados)
const PIDEN_SEGUIRME = ['carla', 'raul', 'ines'];  // solicitudes que él tiene que aceptar

// Seguimientos entre ellos: sin esto cada ficha que se abre dice "0 seguidores".
const ENTRE_ELLOS = [
  ['noa', 'abril'], ['abril', 'noa'], ['yaiza', 'noa'], ['zoe', 'noa'], ['chloe', 'noa'],
  ['manu', 'yaiza'], ['greta', 'yaiza'], ['luna', 'yaiza'], ['yaiza', 'luna'],
  ['hector', 'dario'], ['dario', 'hector'], ['enzo', 'dario'], ['gonzalo', 'hector'],
  ['paula', 'said'], ['said', 'paula'], ['mireia', 'said'], ['kevin', 'mireia'],
  ['alba', 'ines'], ['ines', 'alba'], ['vera', 'alba'], ['carla', 'alba'],
  ['nico', 'xavi'], ['xavi', 'nico'], ['lluc', 'xavi'], ['zoe', 'lluc'],
  ['raul', 'gonzalo'], ['sofia', 'raul'], ['omar', 'zoe'], ['elena', 'mireia'],
  ['pepa', 'elena'], ['aleix', 'enzo'], ['tomas', 'ruben'],
];

// ── CORAZONES ──────────────────────────────────────────────────────────────
//
// El corazón se escribe en `hearts/{de}_{a}` y el RECIBO lo crea el servidor
// (`onHeartCreated`), que además calcula el `revealAt` a partir del
// `createdAt`: por eso los de hace días salen ya revelados y el de hoy todavía
// no. Repartirlos en el tiempo no es decorado — en la pantalla de Corazones
// hay una cifra de HOY y otra de TOTALES, y con todo sembrado hoy salen
// iguales y no se puede juzgar si el corte por días funciona.
//
// `anonimo: true` = después se le quita el remite al recibo, que es como son
// los corazones de antes de que el recibo llevara `fromUser`. Los dos casos
// tienen que estar: la pantalla los pinta distinto (con cara o contados).
const CORAZONES_RECIBIDOS = [
  { de: 'abril', horas: 2 },
  { de: 'noa', horas: 5 },
  { de: 'kevin', horas: 9 },
  { de: 'manu', horas: 26 },
  { de: 'greta', horas: 30, anonimo: true },
  { de: 'chloe', horas: 34, anonimo: true },
  { de: 'sofia', horas: 52 },
  { de: 'nico', horas: 76 },
  { de: 'yaiza', horas: 100, anonimo: true },
  { de: 'gonzalo', horas: 120 },
  { de: 'alba', horas: 145 },
  { de: 'mireia', horas: 170, anonimo: true },
];
const CORAZONES_DADOS = [
  { a: 'hector', horas: 4 }, { a: 'alba', horas: 28 }, { a: 'nico', horas: 50 },
  { a: 'luna', horas: 96 }, { a: 'dario', horas: 150 },
];

// ── SOLICITUDES DE MOOD (lo que abre el chat) ──────────────────────────────
const SOLICITUDES_RECIBIDAS = [
  { de: 'noa', mensaje: '¿Sales esta noche por aquí?', min: 8 },
  { de: 'mireia', mensaje: '', min: 55 },
  { de: 'kevin', mensaje: 'Te he visto en el mapa 👋', min: 190 },
  { de: 'raul', mensaje: '', min: 400 },
  { de: 'chloe', mensaje: 'Me encanta tu mood de hoy', min: 1500 },
];
const SOLICITUDES_ENVIADAS = [       // mías, sin contestar
  { a: 'greta', mensaje: '¿Nos tomamos algo?', min: 120 },
  { a: 'xavi', mensaje: '', min: 900 },
];

// ── CONVERSACIONES ─────────────────────────────────────────────────────────
//
// `mio: true` = lo escribo yo (el dueño). `leido` decide si cuenta como no
// leído. Las horas son HACIA ATRÁS desde ahora: un hilo entero de "hace 2
// minutos" no deja juzgar ni el orden de la lista ni los separadores de día.
const CHATS = [
  {
    con: 'abril', modo: 'fijo', abierto: true, origen: 'solicitud', aceptadoPor: 'dueno',
    mensajes: [
      { h: 50, mio: false, texto: '¡Hola! Al final sí que salgo el jueves' },
      { h: 49, mio: true, texto: 'Perfecto, yo también. ¿Sobre las nueve?' },
      { h: 48, mio: false, texto: 'Nueve y media mejor, que salgo tarde de currar' },
      { h: 47, mio: true, texto: 'Hecho' },
      { h: 5, mio: false, texto: 'Oye, ¿seguimos con el plan?', sinLeer: true },
      { h: 4, mio: false, texto: 'Que me han dicho que hay un sitio nuevo en Sants', sinLeer: true },
    ],
  },
  {
    con: 'ruben', modo: 'fijo', abierto: true, origen: 'directo', abiertoPor: 'dueno',
    mensajes: [
      { h: 200, mio: true, texto: 'Buenas, ¿tú también vas a lo del sábado?' },
      { h: 199, mio: false, texto: 'Sí, con dos amigos. ¿Te apuntas?' },
      { h: 198, mio: true, texto: 'Me apunto' },
      { h: 150, mio: false, texto: 'Te paso la ubicación cuando lo confirmen' },
      { h: 120, mio: false, texto: 'Confirmado, a las once' },
      { h: 119, mio: true, texto: 'Ahí estaré' },
    ],
  },
  {
    con: 'hector', modo: 'fijo', abierto: false, origen: 'solicitud', aceptadoPor: 'otro',
    mensajes: [
      { h: 12, mio: false, texto: '¡Gracias por aceptar!' },
      { h: 11, mio: false, texto: '¿Conoces algún sitio tranquilo por la zona?', sinLeer: true },
    ],
  },
  {
    // MODO TEMPORAL: el hilo se pone oscuro y lo que se lee desaparece. Los
    // mensajes se dejan SIN LEER a propósito: al ponerle el `unread` a cero,
    // `onChatRead` borra los temporales del otro — que es justo lo que hay que
    // poder ver pasar, pero después de haberlo visto llegar.
    con: 'zoe', modo: 'temporal', abierto: false, origen: 'solicitud', aceptadoPor: 'dueno',
    mensajes: [
      { h: 3, mio: false, texto: 'Esto se borra solo, ¿no?', sinLeer: true },
      { h: 2, mio: true, texto: 'Eso dice' },
      { h: 1, mio: false, texto: 'Pues mejor', sinLeer: true },
    ],
  },
  {
    // Fotos: una normal (se queda) y una de VER UNA VEZ SIN ABRIR (el sobre).
    con: 'noa', modo: 'fijo', abierto: true, origen: 'solicitud', aceptadoPor: 'dueno',
    mensajes: [
      { h: 20, mio: false, texto: '¡Mira dónde acabé ayer!' },
      { h: 20, mio: false, foto: true },
      { h: 6, mio: false, unaVez: true, sinLeer: true },
      { h: 5, mio: true, texto: 'Ábrela tú primero, que me da cosa' },
    ],
  },
];

// ── HISTORIAS ──────────────────────────────────────────────────────────────
//
// El caso que hay que poder ver no es "hay historias": es el aro. Gente con
// historia SIN VER (aro de color), gente con historia YA VISTA (aro gris) y
// alguien con DOS, una vista y otra no —que es el que decide si el aro mira
// "alguna sin ver" o "todas vistas"—.
const HISTORIAS = {
  abril: [{ horas: 4, frase: 'Empezando el jueves', vista: false }],
  hector: [{ horas: 7, frase: 'Terraza y a casa', vista: true }],
  noa: [{ horas: 9, frase: 'Antes de salir', vista: true }, { horas: 2, frase: 'Y esto no para', vista: false }],
  yaiza: [{ horas: 3, frase: 'Cabina llena', vista: false, etiquetaAlDueno: true }],
  zoe: [{ horas: 5, vista: false, musica: true }],
  sofia: [{ horas: 6, frase: 'Sólo para los míos', vista: false }],   // privada y mutua ⇒ SE VE
  carla: [{ horas: 8, frase: 'Esto no lo ve cualquiera', vista: false }], // privada sin relación ⇒ NO se ve
  manu: [{ horas: 11, vista: false }],
  luna: [{ horas: 1, frase: 'Directo', vista: false }],
};

// Destacadas ya caducadas (sin `expiresAt`, como las deja `expireStories`) y
// la carpeta CON PORTADA que las recoge.
const DESTACADAS = {
  luna: [
    { dias: 3, frase: 'Sant Joan' }, { dias: 6 }, { dias: 11, frase: 'La verbena' },
    { dias: 20, frase: 'Nochevieja' },
  ],
  dario: [{ dias: 8, frase: 'El camino de mayo' }, { dias: 15 }],
  abril: [{ dias: 5, frase: 'La escapada' }],
};
const CARPETAS = {
  luna: [{ id: 'verano', nombre: 'Verano', cuantas: 2 }, { id: 'noches', nombre: 'Noches', cuantas: 2 }],
  dario: [{ id: 'montana', nombre: 'Montaña', cuantas: 2 }],
};

// ── GRUPOS ─────────────────────────────────────────────────────────────────
const GRUPOS = [
  {
    id: 'pp_g_jueves', nombre: 'Ruta de los jueves', mood: 'buen_rollo', creador: 'dario',
    dentro: ['dario', 'paula', 'hector'], conDueno: true,
    mensajes: [
      { h: 30, de: 'dario', texto: '¿Repetimos el del jueves pasado?' },
      { h: 28, de: 'paula', texto: 'Yo me apunto, pero un poco más tarde' },
      { h: 5, de: 'hector', texto: 'Por mí bien. ¿Quedamos en la plaza?' },
    ],
  },
  {
    // El dueño tiene INVITACIÓN pendiente: sale la fila de invitaciones.
    id: 'pp_g_terracitas', nombre: 'Terracitas', mood: 'relax', creador: 'elena',
    dentro: ['elena', 'said', 'enzo'], invitarDueno: true,
    mensajes: [
      { h: 40, de: 'elena', texto: 'He encontrado una terraza nueva en Gràcia' },
      { h: 39, de: 'enzo', texto: 'Pásame la ubi' },
    ],
  },
];

// ══════════════════════════════════════════════════════════════════════════
// Mecánica
// ══════════════════════════════════════════════════════════════════════════

/**
 * Escrituras en tandas pequeñas y con reintento, igual que en `seed.js` y por
 * el mismo motivo: el emulador va a rachas (de 8 ms a varios segundos) y una
 * tanda de 36 fichas ya se pasó de los 60 s una vez. Lo que se busca no es ir
 * rápido, es que ninguna tanda tarde tanto como para caducar.
 */
async function porTandas(escrituras, tanda = 10, intentos = 4) {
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
        await espera(1500 * n);
      }
    }
  }
}

/** Un `set` suelto, con la misma paciencia. */
async function set(ref, datos, intentos = 4) {
  for (let n = 1; ; n++) {
    try { return await ref.set(datos, { merge: true }); }
    catch (e) { if (n >= intentos) throw e; await espera(1200 * n); }
  }
}

const chatIdCon = (otro) => [DUENO, otro].sort().join('_');

// ══════════════════════════════════════════════════════════════════════════
// LIMPIEZA — sólo lo suyo, y por identificador
// ══════════════════════════════════════════════════════════════════════════
/**
 * Nada de barridos ni de prefijos a ojo. Se borra:
 *  · las fichas cuyo id empieza por `demo_pp_` (y sólo ésas),
 *  · todo documento que lleve el sello `pruebaPau: true`,
 *  · y los ficheros de Storage que nombren esos documentos, ANTES que el
 *    apunte: al revés quedaría un JPEG que ya no nombra nadie, que es la
 *    basura que no encuentra ni borra nunca nadie.
 */
async function borrarPorMarca(col) {
  const s = await db.collection(col).where(MARCA, '==', true).get();
  for (const d of s.docs) {
    for (const campo of ['path', 'fotoPath', 'videoPath', 'audioPath']) {
      const p = d.get(campo);
      if (p) await dibujos.bucket.file(p).delete({ ignoreNotFound: true }).catch(() => {});
    }
    await d.ref.delete().catch(() => {});
  }
  return s.size;
}

async function limpiar() {
  let n = {};
  // Los mensajes y las vistas van por grupo de colección: cuelgan de chats,
  // grupos y fotos que también se van, pero un documento padre borrado NO se
  // lleva sus subcolecciones (Firestore no borra en cascada) y se quedarían
  // ahí para siempre, invisibles y contando.
  for (const cg of ['messages', 'mensajes', 'vistas']) {
    const s = await db.collectionGroup(cg).where(MARCA, '==', true).get();
    for (const d of s.docs) {
      for (const campo of ['fotoPath', 'videoPath', 'audioPath']) {
        const p = d.get(campo);
        if (p) await dibujos.bucket.file(p).delete({ ignoreNotFound: true }).catch(() => {});
      }
      await d.ref.delete().catch(() => {});
    }
    n[cg] = s.size;
  }
  for (const col of ['fotos', 'destacados', 'follows', 'likes', 'hearts', 'heartHits',
    'heartLedger', 'grupos', 'miembrosGrupo', 'invitacionesGrupo', 'etiquetas',
    'notifications', 'chats']) {
    n[col] = await borrarPorMarca(col);
  }
  // Y las fichas, por id. Sus fotos de perfil ya se han ido con `fotos`.
  const users = await db.collection('users').get();
  let fichas = 0;
  for (const d of users.docs) {
    if (!d.id.startsWith(PREFIJO)) continue;
    // La subcolección privada de cada ficha, que tampoco cae sola.
    for (const sub of ['misMoods', 'private']) {
      const s = await d.ref.collection(sub).get();
      for (const x of s.docs) await x.ref.delete().catch(() => {});
    }
    await d.ref.delete().catch(() => {});
    fichas++;
  }
  console.log(`Limpiado: ${fichas} fichas ${PREFIJO}* y ` +
    Object.entries(n).filter(([, v]) => v).map(([k, v]) => `${v} ${k}`).join(' · '));
  console.log('  · no se ha tocado nada de la demo (`demo_` sin `pp_`) ni del dueño.');
}

// ══════════════════════════════════════════════════════════════════════════
// SIEMBRA
// ══════════════════════════════════════════════════════════════════════════
async function sembrar() {
  const dueno = await db.doc(`users/${DUENO}`).get();
  if (!dueno.exists) {
    console.error(`No existe la cuenta ${DUENO}. Pásame el uid de quien mira la app (MOODI_ANCLA_UID).`);
    process.exit(1);
  }
  const base = { lat: dueno.get('lat') ?? 41.3919, lng: dueno.get('lng') ?? 2.1650 };
  const mLat = 1 / 111320;
  const mLng = 1 / (111320 * Math.cos((base.lat * Math.PI) / 180));
  const duenoPub = dueno.get('profilePrivate') === true;

  // ── 1 · LAS FICHAS ──────────────────────────────────────────────────────
  const escrituras = [];
  GENTE.forEach((p, i) => {
    const metros = p.cerca ? 25 + ((i * 83) % 44) * 10 : 620 + ((i * 137) % 13) * 105;
    const rumbo = ((i * 151) % 360) * (Math.PI / 180);
    const nace = new Date();
    nace.setFullYear(nace.getFullYear() - p.edad);
    escrituras.push([db.doc(`users/${u(p.slug)}`), {
      name: p.name,
      colorPerfil: p.color,
      city: 'Barcelona',
      bio: p.sinBio ? '' : p.bio,
      birthDate: Timestamp.fromDate(nace),
      // SIN MOOD = exactamente lo que deja `expireMoods`: los dos a null.
      currentMood: p.mood ?? null,
      currentEstado: p.mood ? p.estado : '',
      moodUpdatedAt: p.mood ? haceH(1 + (i % 5)) : null,
      moodExpiresAt: p.mood ? Timestamp.fromMillis(Date.now() + 6 * H) : null,
      // Se BORRA si esta persona no lleva: con `merge`, no escribirlo dejaría
      // para siempre el de una siembra anterior.
      moodPropio: p.moodPropio ?? FieldValue.delete(),
      profilePrivate: p.privado === true,
      chatSoloSeguidores: p.chatCerrado === true,
      visibility: true,
      shareLocation: true,
      blocked: [],
      lat: base.lat + metros * Math.cos(rumbo) * mLat,
      lng: base.lng + metros * Math.sin(rumbo) * mLng,
      lastOnline: Timestamp.fromMillis(Date.now() - ((i * 7) % 50) * 60000),
      consentAt: haceD(20 + i),
      // `demo: true` los hace ciudadanos de primera de la demo: `demo.sh` los
      // mueve con los demás y les renueva el mood, así que no se caducan solos
      // entre sesión y sesión. `lejos` es lo que le dice a `mover-demo.js` que
      // NO los arrastre al radio de Cerca.
      demo: true,
      demoSinFoto: p.sinFoto === true,
      lejos: !p.cerca,
      poblacionPruebas: true,
      connections: 8 + ((i * 13) % 70),
      moodsCount: 3 + ((i * 11) % 45),
      aftersCount: (i * 5) % 15,
      // Los dos peligrosos: sin ellos la ficha se cae de Cerca y NADA falla.
      verMeEdadMin: 18,
      verMeEdadMax: 120,
      seguidoresCount: 0,
      seguidosCount: 0,
      likesCount: 0,
      heartsCount: 0,
      // Escalonada hacia atrás: el listado del panel ordena por ella y una
      // barra única sería igual de falsa que no tener el campo.
      createdAt: Timestamp.fromMillis(Date.now() - (i + 3) * 29 * H),
    }]);
  });
  await porTandas(escrituras);
  console.log(`· ${GENTE.length} fichas (${GENTE.filter((p) => p.cerca).length} dentro de 500 m, ${GENTE.filter((p) => !p.cerca).length} en la franja anónima)`);

  // ── 2 · CARAS E HISTORIAS ───────────────────────────────────────────────
  let nFotos = 0;
  const fotoDe = {};      // slug → [ids de sus historias, más nueva primero]
  if (!SIN_FOTOS) {
    for (const p of GENTE) {
      const uid = u(p.slug);
      const privado = p.privado === true;
      if (p.sinFoto) {
        await db.doc(`users/${uid}`).update({ photoUrl: FieldValue.delete() }).catch(() => {});
      } else {
        const ruta = `users/${uid}/perfil/pp-${p.slug}.jpg`;
        const url = await dibujos.subir(ruta, dibujos.avatar(uid));
        await set(db.doc(`fotos/pp_perfil_${p.slug}`), {
          userId: uid, kind: 'perfil', principal: true,
          createdAt: haceD(10), autorPrivado: privado,
          url, path: ruta, [MARCA]: true,
        });
        // El puntero se cambia AQUÍ, con la foto nueva ya subida: el avatar
        // salta de una a otra sin pasar por ninguna.
        await db.doc(`users/${uid}`).update({ photoUrl: url });
        nFotos++;
      }

      const mood = p.mood || 'relax';
      const vivas = HISTORIAS[p.slug] || [];
      for (let i = 0; i < vivas.length; i++) {
        const s = vivas[i];
        const id = `pp_h_${p.slug}_${i}`;
        const ruta = `users/${uid}/historias/${id}.jpg`;
        const url = await dibujos.subir(ruta, dibujos.historia(`${uid}:${i}`, mood));
        await set(db.doc(`fotos/${id}`), {
          userId: uid, kind: 'historia',
          createdAt: haceH(s.horas),
          expiresAt: Timestamp.fromMillis(Date.now() + (24 - s.horas) * H),
          mood, frase: s.frase || '', destacada: false,
          // SIN `autorPrivado` la historia NO SALE EN LA TIRA de Home: la
          // consulta pide `autorPrivado == false` y un apunte sin el campo no
          // entra en ella nunca.
          autorPrivado: privado,
          ...(s.musica ? {
            musicaTitulo: 'Slow Sunrise',
            musicaUrl: 'https://cdn.pixabay.com/audio/2023/07/02/audio_2c2c2c2c2c.mp3',
            musicaInicio: 24, musicaDuracion: 15,
          } : {}),
          url, path: ruta, [MARCA]: true,
        });
        // Aro GRIS: el apunte de vista lo escribe normalmente `verHistoria`.
        if (s.vista) {
          await set(db.doc(`fotos/${id}/vistas/${DUENO}`), {
            uid: DUENO, nombre: dueno.get('name') || '', photoUrl: dueno.get('photoUrl') || null,
            at: haceH(Math.max(0.2, s.horas - 1)), [MARCA]: true,
          });
        }
        if (s.etiquetaAlDueno) {
          // El disparador `onEtiquetaCreada` escribe el espejo en la foto y
          // manda el aviso. Se deja que lo haga él: escribir `fotos.etiquetas`
          // a mano se saltaría el aviso, que es lo que hay que poder ver.
          await set(db.doc(`etiquetas/${id}_${DUENO}`), {
            fotoId: id, autor: uid, etiquetado: DUENO,
            createdAt: haceH(s.horas), [MARCA]: true,
          });
        }
        nFotos++;
      }

      // Destacadas ya caducadas: sin `expiresAt`, que es lo que las deja en el
      // perfil para siempre.
      const viejas = DESTACADAS[p.slug] || [];
      fotoDe[p.slug] = [];
      for (let i = 0; i < viejas.length; i++) {
        const v = viejas[i];
        const id = `pp_d_${p.slug}_${i}`;
        const ruta = `users/${uid}/historias/${id}.jpg`;
        const url = await dibujos.subir(ruta, dibujos.historia(`${uid}:d:${i}`, mood));
        await set(db.doc(`fotos/${id}`), {
          userId: uid, kind: 'historia',
          createdAt: haceD(v.dias),
          caducadaAt: haceD(v.dias - 1),
          mood, frase: v.frase || '', destacada: true,
          autorPrivado: privado, url, path: ruta, [MARCA]: true,
        });
        fotoDe[p.slug].push(id);
        nFotos++;
      }
    }
    // Carpetas de destacados CON PORTADA.
    for (const [slug, carpetas] of Object.entries(CARPETAS)) {
      const uid = u(slug);
      const suyas = fotoDe[slug] || [];
      let i = 0;
      for (const c of carpetas) {
        const trozo = suyas.slice(i, i + c.cuantas);
        i += c.cuantas;
        if (!trozo.length) continue;
        await set(db.doc(`destacados/pp_${slug}_${c.id}`), {
          userId: uid, nombre: c.nombre,
          fotoIds: trozo, portadaFotoId: trozo[0],
          autorPrivado: (GENTE.find((g) => g.slug === slug) || {}).privado === true,
          archivada: false, createdAt: haceD(2), [MARCA]: true,
        });
      }
    }
  }
  console.log(`· ${nFotos} imágenes${SIN_FOTOS ? ' (saltadas: --sin-fotos)' : ''}`);

  // ── 3 · SEGUIMIENTOS ────────────────────────────────────────────────────
  const sigue = [];
  const seguir = (from, to, state, horas) => {
    if (from === to) return;
    sigue.push([db.doc(`follows/${from}_${to}`), {
      from, to, state,
      createdAt: haceH(horas),
      ...(state === 'activo' ? { acceptedAt: haceH(Math.max(1, horas - 2)) } : {}),
      [MARCA]: true,
    }]);
  };
  ME_SIGUEN.forEach((s, i) => seguir(u(s), DUENO, 'activo', 300 - i * 11));
  SIGO.forEach((s, i) => seguir(DUENO, u(s), 'activo', 280 - i * 13));
  PIDO_SEGUIR.forEach((s, i) => seguir(DUENO, u(s), 'pendiente', 9 + i * 20));
  PIDEN_SEGUIRME.forEach((s, i) => seguir(u(s), DUENO, 'pendiente', 5 + i * 14));
  ENTRE_ELLOS.forEach(([a, b], i) => seguir(u(a), u(b), 'activo', 400 - i * 5));
  await porTandas(sigue);
  console.log(`· ${sigue.length} seguimientos · ${ME_SIGUEN.length} le siguen · ${SIGO.length} sigue él · ${PIDO_SEGUIR.length} solicitudes suyas sin contestar · ${PIDEN_SEGUIRME.length} esperando su respuesta`);

  // ── 4 · CORAZONES ───────────────────────────────────────────────────────
  //
  // Se escriben de uno en uno y con una pausa: cada uno despierta a
  // `onHeartCreated`, que escribe el recibo y el libro. Un lote de golpe deja
  // al emulador con doce disparadores encima y alguno llega tarde.
  for (const c of CORAZONES_RECIBIDOS) {
    await set(db.doc(`hearts/${u(c.de)}_${DUENO}`), {
      fromUser: u(c.de), toUser: DUENO, createdAt: haceH(c.horas), [MARCA]: true,
    });
  }
  for (const c of CORAZONES_DADOS) {
    await set(db.doc(`hearts/${DUENO}_${u(c.a)}`), {
      fromUser: DUENO, toUser: u(c.a), createdAt: haceH(c.horas), [MARCA]: true,
    });
  }
  // Y AHORA SE ESPERA AL SERVIDOR, con paciencia y comprobando.
  //
  // Una espera fija no vale: el emulador va a rachas (medido, de 8 ms a varios
  // segundos por escritura) y con doce disparadores encima llega a tardar
  // medio minuto. Con `await espera(4000)` el libro estaba vacío, no se sellaba
  // ni un recibo, y --limpiar se habría dejado doce recibos sin dueño en la
  // bandeja del dueño para siempre. Se pregunta por el libro hasta que esté.
  const libros = [
    ...CORAZONES_RECIBIDOS.map((c) => `${u(c.de)}_${DUENO}`),
    ...CORAZONES_DADOS.map((c) => `${DUENO}_${u(c.a)}`),
  ];
  for (let intento = 1; intento <= 20; intento++) {
    const hechos = await Promise.all(libros.map((id) => db.doc(`heartLedger/${id}`).get()));
    if (hechos.every((d) => d.exists)) break;
    if (intento === 20) console.log('  (ojo: el servidor no ha acabado de apuntar todos los corazones)');
    await espera(3000);
  }
  // El SELLO en los recibos, y el anonimato de unos cuantos. El recibo lo crea
  // el servidor con id aleatorio, así que hay que ir a buscarlo por el libro
  // (`heartLedger`), que sí tiene id determinista. Sin este paso, `--limpiar`
  // no sabría qué recibos son suyos y los dejaría ahí para siempre.
  let recibos = 0;
  const todos = [
    ...CORAZONES_RECIBIDOS.map((c) => ({ from: u(c.de), to: DUENO, anonimo: c.anonimo })),
    ...CORAZONES_DADOS.map((c) => ({ from: DUENO, to: u(c.a) })),
  ];
  for (const c of todos) {
    const libro = await db.doc(`heartLedger/${c.from}_${c.to}`).get();
    if (!libro.exists) continue;
    await libro.ref.set({ [MARCA]: true }, { merge: true }).catch(() => {});
    const hit = libro.get('hitId');
    if (!hit) continue;
    await db.doc(`heartHits/${hit}`).set({
      [MARCA]: true,
      // Los ANÓNIMOS: recibo sin remite, como los de antes de que llevara
      // `fromUser`. La pantalla los pinta contados y sin nombre, y ése es un
      // caso que tiene que estar porque no se puede reproducir dando un
      // corazón hoy.
      ...(c.anonimo ? { fromUser: FieldValue.delete() } : {}),
    }, { merge: true }).catch(() => {});
    recibos++;
  }
  console.log(`· ${CORAZONES_RECIBIDOS.length} corazones recibidos (${CORAZONES_RECIBIDOS.filter((c) => c.anonimo).length} anónimos, el resto con remite) · ${CORAZONES_DADOS.length} dados · ${recibos} recibos sellados`);

  // ── 5 · SOLICITUDES DE MOOD ─────────────────────────────────────────────
  const nombreDe = {};
  for (const p of GENTE) nombreDe[p.slug] = p;
  for (const s of SOLICITUDES_RECIBIDAS) {
    const p = nombreDe[s.de];
    await set(db.doc(`likes/${u(s.de)}_${DUENO}`), {
      fromUser: u(s.de), toUser: DUENO, status: 'pending',
      fromName: p.name, fromMood: p.mood || 'conocer_gente',
      mensaje: s.mensaje,
      createdAt: Timestamp.fromMillis(Date.now() - s.min * 60000), [MARCA]: true,
    });
  }
  for (const s of SOLICITUDES_ENVIADAS) {
    const p = nombreDe[s.a];
    await set(db.doc(`likes/${DUENO}_${u(s.a)}`), {
      fromUser: DUENO, toUser: u(s.a), status: 'pending',
      fromName: dueno.get('name') || '', fromMood: dueno.get('currentMood') || 'conocer_gente',
      mensaje: s.mensaje,
      createdAt: Timestamp.fromMillis(Date.now() - s.min * 60000), [MARCA]: true,
    });
  }
  console.log(`· ${SOLICITUDES_RECIBIDAS.length} solicitudes de chat esperando su respuesta · ${SOLICITUDES_ENVIADAS.length} suyas sin contestar`);

  // ── 6 · CONVERSACIONES ──────────────────────────────────────────────────
  //
  // Las `likes` en 'accepted' son lo que hace que la conversación exista por
  // el camino de siempre: las crea `onLikeCreated` → `createChat`, con la
  // misma forma y el mismo id determinista. Después se le vuelve a poner al
  // documento del chat lo que tiene que decir: los disparadores de cada
  // mensaje lo dejan con `lastUpdate` de AHORA, y entonces los cinco hilos
  // salen a la misma hora y la lista no enseña nada.
  for (const c of CHATS) {
    const otro = u(c.con);
    await set(db.doc(`likes/${otro}_${DUENO}`), {
      fromUser: otro, toUser: DUENO, status: 'accepted',
      fromName: nombreDe[c.con].name, fromMood: nombreDe[c.con].mood || 'conocer_gente',
      createdAt: haceH(c.mensajes[0].h + 2), resolvedAt: haceH(c.mensajes[0].h + 1),
      [MARCA]: true,
    });
  }
  await espera(9000);

  let nMensajes = 0;
  for (const c of CHATS) {
    const otro = u(c.con);
    const id = chatIdCon(otro);
    await set(db.doc(`chats/${id}`), {
      users: [DUENO, otro].sort(),
      names: { [DUENO]: dueno.get('name') || '', [otro]: nombreDe[c.con].name },
      createdAt: haceH(c.mensajes[0].h + 1),
      mode: c.modo,
      origen: c.origen,
      abiertoPor: c.abiertoPor === 'dueno' ? DUENO : c.abiertoPor ? otro : null,
      aceptadoPor: c.aceptadoPor === 'dueno' ? DUENO : c.aceptadoPor ? otro : null,
      [MARCA]: true,
    });
    for (let i = 0; i < c.mensajes.length; i++) {
      const m = c.mensajes[i];
      const mid = `pp_m_${String(i).padStart(2, '0')}`;
      const ref = db.doc(`chats/${id}/messages/${mid}`);
      const comun = {
        sender: m.mio ? DUENO : otro,
        text: m.texto || '',
        createdAt: haceH(m.h),
        // Lo MÍO nunca cuenta como no leído para mí; de lo suyo, sólo lo que
        // se marque. `read` es lo que decide qué borra el modo temporal.
        read: m.mio ? true : !m.sinLeer,
        mode: c.modo,
        [MARCA]: true,
      };
      if (m.foto) {
        const ruta = `chat/${id}/${mid}.jpg`;
        const url = SIN_FOTOS ? null : await dibujos.subir(ruta, dibujos.historia(`${id}:${i}`, nombreDe[c.con].mood || 'fiesta'));
        if (url) { comun.fotoUrl = url; comun.fotoPath = ruta; }
      }
      if (m.unaVez) {
        // De ver una vez y SIN ABRIR: el sobre cerrado. No lleva URL a
        // propósito —los bytes viven en `unavez/`, que está cerrada a todos
        // los clientes— y `caducaAt` va al futuro para que no se la lleve la
        // caducidad de las 24 h antes de que él llegue a abrirla.
        const ruta = `unavez/${id}/${mid}.jpg`;
        if (!SIN_FOTOS) await dibujos.subir(ruta, dibujos.historia(`${id}:uv:${i}`, 'after'));
        comun.unaVez = true;
        comun.fotoPath = ruta;
        comun.caducaAt = Timestamp.fromMillis(Date.now() + 20 * H);
      }
      await set(ref, comun);
      nMensajes++;
    }
  }
  // Que los disparadores acaben de manosear el documento del chat ANTES de
  // dejarlo como tiene que quedar. Si no, gana el último `update` de ellos.
  await espera(12000);
  for (const c of CHATS) {
    const otro = u(c.con);
    const id = chatIdCon(otro);
    const ultimo = c.mensajes[c.mensajes.length - 1];
    const sinLeer = c.mensajes.filter((m) => !m.mio && m.sinLeer).length;
    const resumen = ultimo.unaVez ? 'Foto de ver una vez' : ultimo.foto ? 'Foto' : (ultimo.texto || '');
    const tipo = ultimo.unaVez ? 'unaVez' : ultimo.foto ? 'foto' : 'texto';
    const temporal = c.modo === 'temporal' && !ultimo.unaVez;
    await set(db.doc(`chats/${id}`), {
      lastMessage: temporal ? '' : resumen,
      lastKind: temporal ? null : tipo,
      lastSender: ultimo.mio ? DUENO : otro,
      lastUpdate: haceH(ultimo.h),
      unread: { [DUENO]: sinLeer, [otro]: 0 },
      opened: c.abierto === true,
      mode: c.modo,
    });
  }
  console.log(`· ${CHATS.length} conversaciones (${nMensajes} mensajes): ${CHATS.filter((c) => c.mensajes.some((m) => m.sinLeer)).length} con mensajes sin leer · 1 en modo temporal · 1 foto normal · 1 de ver una vez sin abrir`);

  // ── 7 · GRUPOS ──────────────────────────────────────────────────────────
  for (const g of GRUPOS) {
    await set(db.doc(`grupos/${g.id}`), {
      nombre: g.nombre, mood: g.mood, creador: u(g.creador),
      admins: [], dormido: false,
      createdAt: haceD(6), [MARCA]: true,
    });
    const dentro = [...g.dentro.map(u), ...(g.conDueno ? [DUENO] : [])];
    for (const m of dentro) {
      // `onMiembroGrupoCreado` sube `miembrosCount` y retira la invitación:
      // se le deja hacer su trabajo en vez de escribir el contador a mano.
      await set(db.doc(`miembrosGrupo/${g.id}_${m}`), {
        grupoId: g.id, uid: m, joinedAt: haceD(5), [MARCA]: true,
      });
    }
    if (g.invitarDueno) {
      await set(db.doc(`invitacionesGrupo/${g.id}_${DUENO}`), {
        grupoId: g.id, de: u(g.creador), para: DUENO, estado: 'pendiente',
        nombre: g.nombre, mood: g.mood, miembrosCount: g.dentro.length,
        createdAt: haceH(14), [MARCA]: true,
      });
    }
    for (let i = 0; i < g.mensajes.length; i++) {
      const m = g.mensajes[i];
      await set(db.doc(`grupos/${g.id}/mensajes/pp_m_${String(i).padStart(2, '0')}`), {
        sender: u(m.de), text: m.texto, createdAt: haceH(m.h), [MARCA]: true,
      });
    }
  }
  await espera(9000);
  for (const g of GRUPOS) {
    const ultimo = g.mensajes[g.mensajes.length - 1];
    await set(db.doc(`grupos/${g.id}`), {
      lastMessage: ultimo.texto, lastSender: u(ultimo.de), lastUpdate: haceH(ultimo.h),
      ...(g.conDueno ? { [`unread.${DUENO}`]: 2 } : {}),
    });
  }
  console.log(`· ${GRUPOS.length} grupos: 1 con él dentro (con mensajes sin leer) · 1 con invitación pendiente`);

  // ── 8 · LO QUE HAY QUE CUADRAR DESPUÉS ──────────────────────────────────
  //
  // Los contadores del perfil y la arroba. Los dos son campos que sólo escribe
  // un camino (los disparadores y el alta) y que una siembra por lote deja
  // atrás; los dos tienen ya su guion de reconciliación y es el mismo que
  // corre `demo.sh` al final de su tanda. Se llaman con el cerrojo ya tomado
  // (`MOODI_SIEMBRA_LOCK`), que si no se quedarían esperando a este mismo
  // proceso.
  const env = { ...process.env, MOODI_SIEMBRA_LOCK: '1' };
  for (const [guion, args] of [
    ['recontar-contadores.js', ['--escribir']],
    ['asignar-arrobas.js', ['--aplicar', '--callado']],
  ]) {
    const r = spawnSync(process.execPath, [`${__dirname}/${guion}`, ...args], { stdio: 'inherit', env, cwd: __dirname });
    if (r.status !== 0) console.log(`  (ojo: ${guion} ha devuelto ${r.status}; los contadores o las arrobas pueden quedar cortos)`);
  }

  console.log('');
  console.log(`Población de prueba lista alrededor de ${base.lat.toFixed(5)}, ${base.lng.toFixed(5)}.`);
  if (!duenoPub) {
    console.log('AVISO: el perfil del dueño es PÚBLICO. Por el camino de la app nadie le');
    console.log('       manda una solicitud de seguimiento (nacen aceptadas). Las');
    console.log(`       ${PIDEN_SEGUIRME.length} pendientes van escritas directamente para que la pantalla`);
    console.log('       de solicitudes tenga algo que enseñar; para reproducirlas de');
    console.log('       verdad hay que poner su perfil en privado.');
  }
}

(LIMPIAR ? limpiar() : sembrar())
  .then(() => process.exit(0))
  .catch((e) => { console.error(e); process.exit(1); });
