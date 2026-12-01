/**
 * ── LAS CUENTAS QUE YA EXISTEN ──────────────────────────────────────────────
 *
 * Hay ~140 fichas de antes de que existiera el identificador único, más la del
 * dueño. Ninguna tiene arroba, y sin arroba no se las puede mencionar ni
 * distinguir en el buscador.
 *
 * **Este guión NO SE EJECUTA SOLO Y NO ESCRIBE NADA por defecto.** Sin
 * `--aplicar` sólo enseña lo que haría. La decisión es de Pau; esto es la
 * herramienta, no la orden.
 *
 * ── La recomendación, y por qué está partida en dos ─────────────────────────
 *
 * No todas las cuentas son la misma clase de cosa, y tratarlas igual es lo que
 * está mal:
 *
 *  · **Las de DEMOSTRACIÓN y las de QA** (`demo_*`, `esQA: true`) no las va a
 *    abrir nadie nunca. Si se espera a que "entren y la elijan", no la eligen
 *    jamás: se quedan sin arroba para siempre, no salen en las menciones y el
 *    buscador enseña filas a medias. A éstas se les GENERA a partir del nombre,
 *    y ya está. Es lo que hace este guión.
 *
 *  · **Las de PERSONAS de verdad** (la del dueño, y las que haya) NO. Una
 *    arroba generada es tu identidad puesta por otro: si a alguien le sale
 *    `@marta.ruiz2` sin haberlo pedido, o se la queda sin mirar o la cambia el
 *    primer día — y cambiarla gasta el único cambio libre. Peor todavía:
 *    generarla ocupa la buena. Si a Pau el guión le pone `@pau.olive` y él
 *    quería `@pauolivee`, resulta que ya no puede: la clave de confusión de las
 *    dos es la misma y se la ha quitado él mismo.
 *
 *    Para esas, lo que toca es **pedirla al entrar la próxima vez**: una hoja
 *    que no se puede saltar, con `CampoArroba` dentro y la propuesta de
 *    `proponArroba(nombre)` ya escrita en el campo. Se elige en tres segundos y
 *    es una elección, no una asignación. La pieza ya está hecha
 *    (`app/lib/widgets/campo_arroba.dart`); la hoja va donde vive el gate de
 *    onboarding, que hoy tiene agente dentro.
 *
 * Con `--todas` se hace también con las de personas. Está ahí porque puede
 * llegar el día en que se prefiera, pero no es lo recomendado.
 *
 * ── Cómo se resuelven los choques ───────────────────────────────────────────
 * Del nombre sale una propuesta (`Marta Ruiz` → `marta.ruiz`). Si la clave ya
 * está cogida, se prueba `marta.ruiz2`, `marta.ruiz3`… hasta [MAX_INTENTOS]. Y
 * si el nombre no da nada aprovechable (todo emoji, dos letras, una palabra
 * reservada), se cae a `moodi` + los seis primeros del uid, que no es bonito
 * pero es único y no le quita la suya a nadie.
 *
 * La reserva se hace con la MISMA transacción que usa la app
 * (`reservar` de `functions/arrobas.js`), no escribiendo a pelo: así el guión
 * no puede dejar un documento de reserva que diga una cosa y una ficha que diga
 * otra, ni saltarse la lista de reservadas.
 *
 * ── Cómo se corre ───────────────────────────────────────────────────────────
 * `firebase-admin` sólo está instalado dentro de `functions/`, así que hace
 * falta el `NODE_PATH` — es lo mismo que hacen `firebase/demo.sh` y los
 * guiones de `qa/`:
 *
 *   cd ~/moodi/firebase
 *   export NODE_PATH=firebase/functions/node_modules
 *   export FIRESTORE_EMULATOR_HOST=127.0.0.1:8181 GCLOUD_PROJECT=demo-moodi
 *
 *   node asignar-arrobas.js               # sólo enseña lo que haría
 *   node asignar-arrobas.js --aplicar     # lo hace (demostración y QA)
 *   node asignar-arrobas.js --aplicar --todas
 *
 * ── Y NO BASTA CON CORRERLO UNA VEZ ────────────────────────────────────────
 * Se corrió el 21-ago-2026 (101 puestas). La siguiente siembra dejó 39 fichas
 * sin arroba OTRA VEZ: los sembradores escriben la ficha con el SDK de admin y
 * `arroba` es un campo que sólo pone el alta. Por eso el motor vive aparte, en
 * `arrobas-auto.js`, y lo llaman además:
 *
 *   · `demo.sh`, como último paso de cada siembra;
 *   · `barrido-qa.sh`, cada 20 minutos, igual que el sello `esQA`.
 *
 * Esto de aquí es la pasada A MANO, con simulación. La red que de verdad
 * mantiene la casa son esos dos.
 */
const admin = require('firebase-admin');
admin.initializeApp({ projectId: process.env.GCLOUD_PROJECT || 'demo-moodi' });
const db = admin.firestore();

const { ponArrobasQueFalten } = require('./arrobas-auto');

const APLICAR = process.argv.includes('--aplicar');
const TODAS = process.argv.includes('--todas');
// Para los que lo llaman desde un cron: sólo la última línea, y sólo si ha
// hecho algo. Un registro que dice lo mismo cada 20 minutos no registra nada.
const CALLADO = process.argv.includes('--callado');

(async () => {
  const filas = [];
  const r = await ponArrobasQueFalten(db, {
    aplicar: APLICAR,
    todas: TODAS,
    alDecir: (t) => (CALLADO ? filas.push(t) : console.log(t)),
  });

  if (CALLADO) {
    if (r.puestas || r.fallos) {
      console.log(`arrobas: ${r.puestas} puestas · ${r.fallos} sin resolver`);
    }
    process.exit(0);
  }

  console.log(`\n${r.fichas} fichas · ${r.sinArroba} sin arroba · ${r.objetivo} a las que se les pondría`);
  if (!TODAS) {
    console.log(`   (${r.personas} de personas de verdad se quedan fuera A PROPÓSITO: se la eligen ellas al entrar)`);
  }
  console.log(APLICAR ? 'MODO APLICAR: esto ESCRIBE.\n' : 'SIMULACIÓN: no se escribe nada. Añade --aplicar.\n');
  console.log(`${APLICAR ? `${r.puestas} puestas` : 'nada escrito'} · ${r.fallos} sin resolver\n`);
  process.exit(0);
})().catch((e) => {
  console.error(e);
  process.exit(1);
});
