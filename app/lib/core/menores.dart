// LO QUE UN MENOR NO PUEDE PONERSE: fiesta, after y alcohol.
//
// Pau, 11-nov-2026: «quita los moods de fiesta a menores». Quien tiene de 14 a
// 17 años no ve ni puede ponerse:
//  · los moods base `fiesta` y `after`, con todos sus estados;
//  · ningún estado ni texto que nombre alcohol o garito, sea de la familia que
//    sea («Cerveza y charla» cuelga de conocerGente, «Vermut al sol» de
//    buenRollo).
//
// Esto es la capa de la APP: que no se ofrezca y que, si se escribe, se diga
// por qué no. Las que MANDAN son las otras dos —las reglas (`moodApto` en
// firestore.rules) y el servidor (`moodPermitido` en functions/mundos.js)—, y
// las tres usan el MISMO patrón, carácter a carácter (lo vigila
// `test/menores_test.dart`).
//
// Falla cerrado como el resto de los mundos: sólo un ADULTO confirmado (su
// ficha dice `adulto`, o su fecha da 18+) ve todo.
import 'estados.dart';
import 'models.dart';
import 'mood.dart';

/// Las familias que sólo existen para adultos.
const kMoodsSoloAdultos = {Mood.fiesta, Mood.after};

/// Términos de alcohol y garito. Se aplica sobre el texto EN MINÚSCULAS y sin
/// quitar tildes (las reglas no saben quitarlas), así que las variantes con
/// tilde van dentro. Sin barras invertidas: así se copia tal cual a una cadena
/// de las reglas.
const kPatronAlcohol =
    r'(^|[^a-z0-9áéíóúüñ])(copas?|copichuelas?|cañas?|cañitas?|birras?|birrita|cerve[a-záéíóúñ]*|vinos?|vinitos?|vinac[oa]s?|vermu[a-záéíóúñ]*|vermú[a-záéíóúñ]*|chupitos?|cubatas?|cubalibres?|botell[oó]n[a-záéíóúñ]*|botell[ií]n[a-záéíóúñ]*|alcohol[a-záéíóúñ]*|tequilas?|garitos?|resac[a-záéíóúñ]*|discotecas?|afters?|whisk[a-záéíóúñ]*|vodka|ginebra|gin|gintonics?|mojitos?|sangr[ií]as?|kalimotxo|calimocho|c[oó]ctel[a-záéíóúñ]*|cocktails?|pubs?|borrach[a-záéíóúñ]*|cerveceo|bebercio|copeo|priva|privar|barra)([^a-z0-9áéíóúüñ]|$)';

final RegExp _reAlcohol = RegExp(kPatronAlcohol);

/// ¿Nombra alcohol o garito?
bool textoConAlcohol(String? texto) => texto != null && _reAlcohol.hasMatch(texto.toLowerCase());

/// ¿Es [yo] un adulto confirmado? Sin ficha, o sin mundo ni fecha, NO.
bool esAdultoConfirmado(AppUser? yo) {
  if (yo == null) return false;
  final mundo = yo.mundo ?? (yo.birthDate == null ? null : mundoDeEdad(yo.age));
  return mundo == kMundoAdulto;
}

/// ¿Puede ponerse este mood base?
bool moodApto(Mood? m, {required bool adulto}) => adulto || m == null || !kMoodsSoloAdultos.contains(m);

/// ¿Puede ponerse este estado del catálogo?
bool estadoApto(Estado e, {required bool adulto}) =>
    adulto || (!kMoodsSoloAdultos.contains(e.mood) && !textoConAlcohol(e.texto));

/// ¿Puede escribir este texto (mood propio, frase de una historia, nombre de
/// un grupo)?
bool textoApto(String? texto, {required bool adulto}) => adulto || !textoConAlcohol(texto);

/// Las familias que se le ofrecen.
List<Mood> moodsPara({required bool adulto}) =>
    [for (final m in Mood.values) if (moodApto(m, adulto: adulto)) m];

/// El catálogo que se le ofrece, en el orden de siempre.
List<Estado> estadosPara({required bool adulto}) =>
    adulto ? estados : [for (final e in estados) if (estadoApto(e, adulto: adulto)) e];

/// Lo que lanza la app si, aun así, algo intenta ponerle a un menor un mood o
/// un texto de los de adultos. La pantalla lo traduce a `moodSoloAdultos`.
class MoodSoloAdultos implements Exception {
  const MoodSoloAdultos();
  @override
  String toString() => 'MoodSoloAdultos';
}
