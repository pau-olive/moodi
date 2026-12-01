/**
 * Le pone el color personal a la gente que ya está sembrada.
 *
 *   node color-demo.js             → sólo mira y cuenta (por defecto)
 *   node color-demo.js --escribir  → se lo pone
 *
 * `seed.js` ya lo escribe para las siembras nuevas, pero la gente que ya está
 * en la base se quedó sin él y hay que dárselo sin volver a sembrar (sembrar
 * de nuevo le reiniciaría el mood y el estado a todo el mundo).
 *
 * El reparto y el porqué, en `colores-demo.js`.
 */
process.env.FIRESTORE_EMULATOR_HOST ||= '127.0.0.1:8181';
process.env.GCLOUD_PROJECT ||= 'demo-moodi';

const { initializeApp } = require('firebase-admin/app');
const { getFirestore } = require('firebase-admin/firestore');
const { colorDe, PALETA } = require('./colores-demo.js');
initializeApp({ projectId: process.env.GCLOUD_PROJECT });
const db = getFirestore();

const ESCRIBIR = process.argv.includes('--escribir');

(async () => {
  const todos = await db.collection('users').get();
  // Por distancia al centro, que es el orden en que se ven: así la cuenta de
  // "rachas" de abajo dice algo de verdad y no del orden alfabético.
  const demo = todos.docs
    .filter((d) => d.id.startsWith('demo_'))
    .sort((a, b) => (a.get('lat') ?? 0) - (b.get('lat') ?? 0));

  let puestos = 0, yaTenian = 0;
  const cuenta = {};
  const orden = [];
  // En LOTE y no de una en una: son 76 fichas y de una en una tarda más de un
  // minuto y medio contra el emulador.
  let lote = db.batch(); let enLote = 0;
  for (const d of demo) {
    const color = colorDe(d.id.replace(/^demo_/, ''));
    cuenta[color] = (cuenta[color] || 0) + 1;
    orden.push(color);
    if (d.get('colorPerfil')) { yaTenian += 1; continue; }
    puestos += 1;
    if (!ESCRIBIR) continue;
    lote.update(d.ref, { colorPerfil: color });
    if (++enLote >= 400) { await lote.commit(); lote = db.batch(); enLote = 0; }
  }
  if (ESCRIBIR && enLote) await lote.commit();

  let peor = 1, run = 1;
  for (let i = 1; i < orden.length; i++) { run = orden[i] === orden[i - 1] ? run + 1 : 1; if (run > peor) peor = run; }

  console.log(`${demo.length} personas de la demo · ${yaTenian} ya tenían color · ${puestos} ${ESCRIBIR ? 'pintadas' : 'por pintar'}`);
  console.log(`reparto: ${PALETA.map((c) => `${c} ${cuenta[c] || 0}`).join(' · ')}`);
  console.log(`racha más larga del mismo color seguidas: ${peor}`);

  const sinColor = todos.docs.filter((d) => !d.id.startsWith('demo_') && !d.get('colorPerfil')).length;
  console.log(`fuera de la demo quedan ${sinColor} fichas sin color (cuentas de QA y del dueño)`);
  if (!ESCRIBIR && puestos) console.log('Para hacerlo: node color-demo.js --escribir');
  process.exit(0);
})();
