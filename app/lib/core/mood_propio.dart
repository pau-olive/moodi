import 'emoji_builder.dart';
import 'mood.dart';

/// Un **mood propio**: el que se inventa el usuario, con su emoji y su frase.
///
/// ── Por qué NO es un séptimo valor del enum ──────────────────────────────
/// `Mood` es un enum `const` con seis valores y su paleta. Todo el producto
/// cuelga de él: `users.currentMood` guarda su clave, las reglas de Firestore
/// comprueban `currentMood != null` para dejarte ver a alguien, el filtro
/// "solo con mi mismo mood" los compara, el radar los pinta y cada historia
/// lleva el suyo. Un mood inventado no puede entrar ahí sin romper todo eso —
/// ni los perfiles ya guardados, que llevan una de las seis claves.
///
/// Así que un mood propio es una **capa encima de uno de los seis**: el
/// usuario elige emoji, frase y **familia**. La familia es la que viaja por la
/// app (visibilidad, filtro, radar, color); el emoji y la frase son lo que se
/// enseña. Es exactamente el trato que ya tienen los 1000 estados del catálogo
/// —una frase que cuelga de un mood y hereda su color—, con dos diferencias:
/// el texto lo escribe el usuario y lleva emoji delante.
///
/// ── Y por qué no se guarda en `currentEstado` ────────────────────────────
/// Porque ese campo **es un identificador**: `estadoPorTexto` resuelve la
/// frase contra el catálogo para deducir el mood y el color (docs/i18n.md §7).
/// Meter ahí texto libre haría que un estado inventado y uno del catálogo se
/// distinguieran sólo por si la búsqueda encuentra la frase o no, que es la
/// trampa que ese análisis pide no repetir. El mood propio vive en su propio
/// campo, `users.moodPropio`, y no se confunde con nada.
class MoodPropio {
  const MoodPropio({required this.emoji, required this.texto, required this.base, this.comp});

  /// Un solo emoji, validado con `esEmojiUnico`.
  ///
  /// **Sigue siendo obligatorio aunque haya `comp`**, y es lo que hace que el
  /// emoji por piezas sea retrocompatible: cualquier pantalla que hoy pinte
  /// este campo como texto sigue enseñando un emoji con sentido —el que más se
  /// parece a lo compuesto, ver `emojiAproximado`— sin saber nada de
  /// composiciones. Quien sepa pintarlas usa `comp`; quien no, degrada a este.
  final String emoji;

  /// La frase, tal y como la escribió su dueño. **No se traduce**: es de una
  /// persona, no de la interfaz.
  final String texto;

  /// Mood del que cuelga. De aquí salen el color y todo lo demás.
  final Mood base;

  /// El emoji **compuesto por piezas**, si se hizo con el constructor. `null`
  /// en los moods de antes (y en los que se escriben con el teclado), que es
  /// justo lo que permite que convivan los dos sin migrar nada.
  final EmojiComp? comp;

  Map<String, dynamic> toMap() => {
    'emoji': emoji,
    'texto': texto,
    'base': base.key,
    // Sólo si lo hay: un `comp: null` en cada documento es un campo más que
    // viaja en todas las consultas de Cerca para no decir nada.
    if (comp != null) 'comp': comp!.toMap(),
  };

  /// Devuelve `null` si el apunte está incompleto o su familia ya no existe:
  /// un mood propio a medias no debe pintar media pantalla.
  static MoodPropio? fromMap(Object? raw) {
    if (raw is! Map) return null;
    final emoji = (raw['emoji'] ?? '') as String;
    final texto = (raw['texto'] ?? '') as String;
    final base = Mood.fromKey(raw['base'] as String?);
    if (base == null || texto.trim().isEmpty || !esEmojiUnico(emoji)) return null;
    return MoodPropio(emoji: emoji, texto: texto.trim(), base: base, comp: EmojiComp.fromMap(raw['comp']));
  }

  /// Lo que se lee en un chip: "🎧 Modo cascos".
  String get etiqueta => '$emoji $texto';

  /// El mismo mood con otro emoji compuesto. El emoji de texto se recalcula
  /// solo: son la misma cara contada de dos maneras y no pueden separarse.
  MoodPropio conComp(EmojiComp? c) => MoodPropio(
    emoji: c == null ? emoji : emojiAproximado(c),
    texto: texto,
    base: base,
    comp: c,
  );
}

/// Tope de la frase. Es corto a propósito: cabe en un chip de una línea y en
/// una fila de Cerca, y de paso quita sitio a quien quiera usar su mood de
/// tablón de anuncios. Las reglas de Firestore lo repiten (el cliente no es
/// quien decide los límites).
const kMoodPropioMaxLen = 24;

// ── Validación del emoji ───────────────────────────────────────────────────
// A mano y sin dependencias. `package:characters` daría los grupos de grafemas
// hechos, pero para esto basta con mirar los puntos de código: un emoji es una
// secuencia de "principales" (la cara, el objeto) pegados con enlaces (ZWJ),
// selectores de variación, tonos de piel o el marco de tecla. Si aparece
// cualquier otra cosa —una letra, un espacio, un segundo emoji suelto— no vale.

bool _esPrincipal(int c) =>
    (c >= 0x1F000 && c <= 0x1FAFF) || // pictogramas, suplementarios y extendidos
    (c >= 0x2600 && c <= 0x27BF) || // símbolos varios y dingbats
    (c >= 0x2B00 && c <= 0x2BFF) || // flechas y formas
    (c >= 0x2190 && c <= 0x21FF) || // flechas
    (c >= 0x2300 && c <= 0x23FF) || // reloj, teclas de reproducción
    (c >= 0x2B50 && c <= 0x2B55) ||
    c == 0x203C ||
    c == 0x2049 ||
    c == 0x2122 ||
    c == 0x2139 ||
    c == 0x3030 ||
    c == 0x303D ||
    c == 0x3297 ||
    c == 0x3299;

bool _esBandera(int c) => c >= 0x1F1E6 && c <= 0x1F1FF;

bool _esPegamento(int c) =>
    c == 0xFE0F || // selector de variación (lo que hace emoji a un símbolo)
    c == 0xFE0E ||
    c == 0x200D || // ZWJ: 👨‍👩‍👧 y compañía
    c == 0x20E3 || // marco de tecla (1️⃣)
    (c >= 0x1F3FB && c <= 0x1F3FF) || // tonos de piel
    (c >= 0xE0020 && c <= 0xE007F); // etiquetas (banderas de región)

/// `true` si el texto es **un** emoji y nada más.
///
/// "Uno solo" no es "un punto de código": 👩🏽‍🚀 son cuatro y sigue siendo un
/// emoji. Lo que se comprueba es que haya al menos un principal, que todo lo
/// demás sea pegamento, que no empiece ni acabe en enlace y que no se cuelen
/// dos emojis pegados (dos principales sin ZWJ entre medias).
bool esEmojiUnico(String s) {
  final r = s.runes.toList();
  if (r.isEmpty || r.length > 12) return false;
  if (r.first == 0x200D || r.last == 0x200D) return false;

  // Bandera: exactamente dos indicadores regionales (🇪🇸) y nada más.
  if (_esBandera(r.first)) return r.length == 2 && _esBandera(r[1]);

  var principales = 0;
  for (var i = 0; i < r.length; i++) {
    final c = r[i];
    if (_esPrincipal(c)) {
      // Dos emojis seguidos son dos emojis, aunque quepan en el campo. Sólo se
      // admite otro principal si viene enlazado con ZWJ.
      if (principales > 0 && r[i - 1] != 0x200D) return false;
      principales++;
      continue;
    }
    if (_esPegamento(c)) continue;
    // Las teclas (1️⃣, #️⃣) empiezan por un ASCII y sólo valen con su marco.
    if (i == 0 && (c == 0x23 || c == 0x2A || (c >= 0x30 && c <= 0x39)) && r.contains(0x20E3)) {
      principales++;
      continue;
    }
    return false;
  }
  return principales > 0;
}

/// **El color de un mood propio: el de su bola.**
///
/// El orden es: la bola compuesta, o el emoji 3D si se escribió con el teclado,
/// y sólo si no hay ninguna de las dos, el mood del que cuelga.
///
/// Existe porque estas tres líneas estaban escritas en dos sitios (el chip de
/// `crear_mood` y la insignia del mapa) **y faltaban en un tercero**: la
/// tarjeta grande de la Home, que seguía pintándose con el color de la
/// FAMILIA. Y la familia no la elige nadie —se hereda en silencio del mood que
/// llevabas antes—, así que la tarjeta salía de un color que su dueño no había
/// escogido y no podía cambiar: una calavera blanca sobre una tarjeta rosa.
///
/// Ese es justo el fallo que produce una regla copiada: no se rompe donde está
/// escrita, se rompe donde nadie se acordó de escribirla.
ColoresBola coloresDeBolaOEmoji(EmojiComp? comp, String emoji, Mood base) =>
    comp != null
        ? coloresDeBola(comp)
        : coloresDe3d(emoji) ?? ColoresBola(base.solid, base.soft, base.on);

/// Lo mismo, cuando ya tienes el mood propio entero delante.
ColoresBola coloresDeMoodPropio(MoodPropio m) =>
    coloresDeBolaOEmoji(m.comp, m.emoji, m.base);

/// Deja la frase como se va a guardar: sin espacios de sobra, en una sola
/// línea y recortada al tope. Se aplica **antes** de validar y antes de
/// guardar, para que lo que se ve en la vista previa sea lo que se guarda.
String limpiaTextoMood(String s) {
  final una = s.replaceAll(RegExp(r'\s+'), ' ').trim();
  return una.length <= kMoodPropioMaxLen ? una : una.substring(0, kMoodPropioMaxLen).trim();
}
