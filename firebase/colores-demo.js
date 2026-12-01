/**
 * El color personal de la gente de la demostración.
 *
 * ── Por qué existe este fichero ───────────────────────────────────────────
 * `colorPerfil` sólo lo escribía el alta de la app (`repo.dart`), así que las
 * fichas que nacen por siembra se quedaban sin él: 92 de 103 cuentas no lo
 * tenían. Como quien no lo lleva cae al de por defecto, **casi todas las fichas
 * se veían moradas** y parecía un fallo de código. No lo era: era un dato que
 * no estaba.
 *
 * ── Por qué un mapa y no un hash ──────────────────────────────────────────
 * Tiene que ser ESTABLE por persona: si Nerea cambia de color en cada siembra,
 * las capturas de los agentes dejan de poder compararse entre vueltas. Un hash
 * del id sería estable, pero reparte a ciegas y salen manchas de cinco fichas
 * del mismo color seguidas.
 *
 * Este mapa se generó recorriendo la lista de `seed.js` EN SU ORDEN, que es el
 * orden por distancia, o sea el orden en que se ven en Cerca y en la tira de
 * Home. Repartiendo la paleta en rueda sobre ese orden salen 2-3 personas por
 * color y **nunca dos del mismo color seguidas**. Y al quedar escrito, ya no se
 * mueve aunque mañana se añada gente en medio.
 */

/** Las diez claves de `ColorPerfil` (app/lib/core/color_perfil.dart). */
const PALETA = [
  'violeta', 'azul', 'turquesa', 'verde', 'oliva',
  'naranja', 'rojo', 'rosa', 'ciruela', 'grafito',
];

/** id de `seed.js` (sin el `demo_`) → clave de color. */
const COLOR_DEMO = {
  nerea: 'violeta',
  sergi: 'azul',
  aitana: 'turquesa',
  laura: 'verde',
  bruno: 'oliva',
  rocio: 'naranja',
  javi: 'rojo',
  alex: 'rosa',
  pau: 'ciruela',
  gerard: 'grafito',
  ivan: 'violeta',
  marina: 'azul',
  hugo: 'turquesa',
  iris: 'verde',
  oculta: 'oliva',
  adria: 'naranja',
  l1: 'rojo',
  l2: 'rosa',
  l3: 'ciruela',
  l4: 'grafito',
  l5: 'violeta',
  l6: 'azul',
  l7: 'turquesa',
  l8: 'verde',
  l9: 'oliva',
  l10: 'naranja',
  l11: 'rojo',
  l12: 'rosa',
};

/**
 * El color de una persona de la demo. Quien no esté en el mapa —gente que
 * siembre otro script— cae en un color deducido de su id: no es el reparto
 * bonito, pero es estable y NO deja a nadie morado por descarte.
 */
function colorDe(id) {
  if (COLOR_DEMO[id]) return COLOR_DEMO[id];
  let h = 2166136261;
  for (const c of String(id)) { h ^= c.charCodeAt(0); h = Math.imul(h, 16777619); }
  return PALETA[Math.abs(h) % PALETA.length];
}

module.exports = { PALETA, COLOR_DEMO, colorDe };
