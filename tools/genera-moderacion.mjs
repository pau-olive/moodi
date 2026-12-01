/**
 * De `firebase/functions/moderacion-listas.json` a
 * `app/lib/core/moderacion_listas.dart`.
 *
 *   node tools/genera-moderacion.mjs
 *
 * ── Por qué hay un generador y no dos listas escritas a mano ─────────────────
 * Porque el filtro vive en dos sitios a la vez —el servidor decide, la app
 * avisa mientras escribes— y dos listas a mano se desincronizan el primer día
 * que alguien añade una palabra. Con la arroba se asumió esa duplicación (son
 * cuarenta palabras que no cambian); aquí no se puede: la lista de moderación
 * SE AMPLÍA, es su naturaleza, y quien la amplía no tiene por qué saber Dart.
 *
 * Así que hay UN fichero de datos, el JSON, y de él sale la copia de la app.
 * `app/test/moderacion_test.dart` vuelve a leer el JSON y compara: si alguien
 * edita el JSON y no pasa por aquí, el test falla y lo dice.
 */
import { readFileSync, writeFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

const RAIZ = dirname(dirname(fileURLToPath(import.meta.url)));
const ORIGEN = join(RAIZ, 'firebase', 'functions', 'moderacion-listas.json');
const DESTINO = join(RAIZ, 'app', 'lib', 'core', 'moderacion_listas.dart');

const listas = JSON.parse(readFileSync(ORIGEN, 'utf8'));

const cadena = (s) => `'${String(s).replace(/\\/g, '\\\\').replace(/'/g, "\\'").replace(/\$/g, '\\$')}'`;
const lista = (xs, sangria) => `[\n${xs.map((x) => `${sangria}  ${cadena(x)},`).join('\n')}\n${sangria}]`;
const mapa = (m, sangria) => `{\n${Object.entries(m)
  .map(([k, v]) => `${sangria}  ${cadena(k)}: ${lista(v, `${sangria}  `)},`)
  .join('\n')}\n${sangria}}`;

const combos = (listas.combos || []).map((c) => `  ComboModeracion(
    id: ${cadena(c.id)},
    nivel: ${cadena(c.nivel || 'grave')},
    a: ${lista(c.a || [], '    ')},
    b: ${lista(c.b || [], '    ')},
  ),`).join('\n');

const salida = `// GENERADO por \`tools/genera-moderacion.mjs\`. **NO SE EDITA A MANO.**
//
// Las listas de moderación de moodi viven en UN solo sitio:
//
//     firebase/functions/moderacion-listas.json
//
// Ese fichero es datos, no código: añadir o quitar una palabra es editar una
// línea. Después:
//
//     node tools/genera-moderacion.mjs      (regenera este fichero)
//     ~/moodi/publicar.sh                   (compila y publica)
//
// El servidor lee el JSON directamente (\`firebase/functions/moderacion.js\`);
// la app lee esta copia, que existe sólo para poder avisar mientras se escribe
// sin ir a la red. \`app/test/moderacion_test.dart\` compara las dos y falla si
// esta copia se ha quedado vieja.
library;

/// Dos listas que por separado no dicen nada y juntas sí. Ver el JSON.
class ComboModeracion {
  const ComboModeracion({required this.id, required this.nivel, required this.a, required this.b});

  final String id;
  final String nivel;
  final List<String> a;
  final List<String> b;
}

/// Versión del fichero de datos. Sube cuando cambie la FORMA, no las palabras.
const int kModVersion = ${listas.version || 1};

/// Tacos e insultos. Se bloquean y ya está.
const Map<String, List<String>> kModBloqueo = ${mapa(listas.bloqueo, '')};

/// Odio, amenazas y menores. Se bloquean **y se registran**.
const Map<String, List<String>> kModGrave = ${mapa(listas.grave, '')};

/// Regionalismos: insulto aquí, palabra normal allá. **Se dejan pasar** y se
/// apuntan.
const Map<String, List<String>> kModDudoso = ${mapa(listas.dudoso, '')};

/// La red anti-tonterías: palabras normales que no se bloquean nunca.
const List<String> kModSeguras = ${lista(listas.seguras || [], '')};

/// Los combos.
const List<ComboModeracion> kModCombos = [
${combos}
];
`;

writeFileSync(DESTINO, salida);
console.log(`escrito ${DESTINO} (${salida.length} bytes)`);
