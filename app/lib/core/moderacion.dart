// La MODERACIÓN del texto libre, **la mitad de la app**.
//
// ── Qué problema resuelve ────────────────────────────────────────────────────
// Un mood es un CARTEL PÚBLICO. No es un mensaje a un amigo: es lo único que ve
// de ti la gente que pasa a menos de 500 m, junto a tu cara y tu nombre. Lo
// escribe cualquiera, lo lee cualquiera, y hasta hoy no lo miraba nadie.
//
// ── Esto NO es el filtro ─────────────────────────────────────────────────────
// El filtro está en el servidor (`firebase/functions/moderacion.js`), y es el
// que manda. Esto de aquí es la BUENA EXPERIENCIA: poder decirte «así no va a
// poder ser» mientras escribes, sin ir a la red y sin dejarte pulsar Guardar
// para que se caiga después. Un filtro que viviera sólo aquí sería decorativo:
// un cliente hecho a mano escribe en `users/{uid}.moodPropio` sin pasar por
// ninguna pantalla.
//
// Es el mismo reparto de `arroba.dart` / `arrobas.js`. **Si tocas una regla
// aquí, tócala allí**: las dos mitades tienen que decir lo mismo, y quien lo
// comprueba es `app/test/moderacion_test.dart` (esta mitad) y
// `qa/moderacion-servidor.mjs` (la otra, contra el servidor de verdad).
//
// ── Las listas no están aquí ─────────────────────────────────────────────────
// Están en `firebase/functions/moderacion-listas.json`, que es un fichero de
// DATOS. De ahí sale `moderacion_listas.dart` con `node tools/genera-moderacion.mjs`.
// Ampliar el filtro no es tocar código. Ver `docs/moderacion.md`.

// ─────────────────────────────────────────────────────────────────────────────
// 1 · NORMALIZAR: deshacer los disfraces antes de comparar
// ─────────────────────────────────────────────────────────────────────────────
//
// Sin esto el filtro no vale nada: `PUTA`, `p u t a`, `p.u.t.a`, `pu7a`,
// `put@`, `putaaaa` y `pütá` son la misma palabra para quien la lee y siete
// cadenas distintas para un `contains`.
//
// ── Y EL DISFRAZ QUE CASI SE NOS COLA: Unicode ───────────────────────────────
// Una auditoría atacó esto el 21-ago-2026 y encontró que se colaban términos de
// nivel `grave` **cambiando una sola letra**: `mаricon` con la `a` cirílica
// (U+0430), idéntica a la vista. Las letras que no eran las nuestras se
// descartaban en silencio, así que la palabra no se transformaba: DESAPARECÍA,
// y con ella el insulto. Igual con el ancho completo (`ｍａｒｉｃｏｎ`), las
// matemáticas (`𝐦𝐚𝐫𝐢𝐜𝐨𝐧`) y las versalitas (`ᴘᴜᴛᴀ`).
//
// Tres capas, y hacen falta las tres:
//
//  1 · **Deshacer la decoración**: ancho completo, matemáticas, círculos.
//  2 · **Traducir los confundibles**: cirílicos, griegos, versalitas, voladas.
//  3 · **La red de lo no enumerado**: mezclar dentro de UNA palabra el alfabeto
//      latino con otro que sabe imitarlo no lo hace ningún idioma. Un mood en
//      cirílico está entero en cirílico; una `а` suelta en medio de una palabra
//      latina es alguien escondiéndose.
library;

import 'i18n.dart';
import 'moderacion_listas.dart';

/// Lo que sustituye a una letra en el teclado de cualquiera.
const Map<String, String> _leet = {
  '0': 'o', '1': 'i', '3': 'e', '4': 'a', '5': 's', '7': 't', '8': 'b', '9': 'g',
  '@': 'a', r'$': 's', '€': 'e', '!': 'i', '|': 'i', '+': 't', '(': 'c', '¢': 'c',
};

/// Los de arriba que NO son letra ni número: los que además parten palabras.
const List<String> _simbolos = ['@', r'$', '€', '!', '|', '+', '(', '¢'];

// Tabla de tildes a mano (Dart no trae normalización Unicode) y **la misma**
// que la del servidor, para que los dos lados digan exactamente lo mismo.
const String _con = 'áàäâãåéèëêíìïîóòöôõúùüûñçÿýšž';
const String _sin = 'aaaaaaeeeeiiiiooooouuuuncyysz';

bool _esLetra(String c) => (c.compareTo('a') >= 0 && c.compareTo('z') <= 0) || _con.contains(c);

/// Letras latinas en sentido amplio: las de siempre más los bloques con tildes,
/// cedillas y demás. Es lo que cuenta como «esto está en nuestro alfabeto».
bool _esLatina(int c) =>
    (c >= 0x61 && c <= 0x7a) ||
    (c >= 0x41 && c <= 0x5a) ||
    (c >= 0x00c0 && c <= 0x024f) ||
    (c >= 0x1e00 && c <= 0x1eff);

bool _esDigito(int c) => c >= 0x30 && c <= 0x39;

/// Escrituras que **no pueden imitar** al alfabeto latino.
///
/// Va como lista NEGRA a propósito: lo que no está aquí cuenta como
/// confundible, así que el bloque raro que se invente un atacante salta solo
/// sin haberlo enumerado. Lo único que hay que mantener al día son estas
/// escrituras de verdad, que son pocas y no cambian. Sin esto, `iPhone買った`
/// se bloquearía.
bool _esEscrituraLejana(int c) =>
    (c >= 0x0590 && c <= 0x05ff) || // hebreo
    (c >= 0x0600 && c <= 0x077f) || // árabe
    (c >= 0x0780 && c <= 0x07bf) || // thaana
    (c >= 0x0900 && c <= 0x0dff) || // índicas
    (c >= 0x0e00 && c <= 0x0fff) || // tailandés, lao, tibetano
    (c >= 0x10a0 && c <= 0x10ff) || // georgiano
    (c >= 0x1100 && c <= 0x11ff) || // jamo
    (c >= 0x1200 && c <= 0x137f) || // etíope
    (c >= 0x1780 && c <= 0x17ff) || // jemer
    (c >= 0x3040 && c <= 0x30ff) || // kana
    (c >= 0x3100 && c <= 0x312f) || // bopomofo
    (c >= 0x3400 && c <= 0x9fff) || // CJK
    (c >= 0xa000 && c <= 0xa4cf) || // yi
    (c >= 0xac00 && c <= 0xd7af) || // hangul
    (c >= 0xf900 && c <= 0xfaff) || // CJK compatibilidad
    (c >= 0x20000 && c <= 0x3ffff); // CJK extendido

/// Los confundibles, uno a uno. **La misma tabla que `moderacion.js`.**
/// Se comparan en minúscula, así que las mayúsculas ya vienen resueltas.
const Map<String, String> _confusables = {
  // cirílico
  'а': 'a', 'б': 'b', 'в': 'b', 'г': 'r', 'д': 'd', 'е': 'e', 'ё': 'e', 'ж': 'x',
  'з': 'z', 'и': 'u', 'й': 'u', 'к': 'k', 'л': 'n', 'м': 'm', 'н': 'h', 'о': 'o',
  'п': 'n', 'р': 'p', 'с': 'c', 'т': 't', 'у': 'y', 'ф': 'o', 'х': 'x', 'ц': 'u',
  'ч': 'y', 'ш': 'w', 'щ': 'w', 'ъ': 'b', 'ы': 'b', 'ь': 'b', 'э': 'e', 'ю': 'o',
  'я': 'r', 'і': 'i', 'ј': 'j', 'ѕ': 's', 'ԁ': 'd', 'ԛ': 'q', 'ѵ': 'v', 'ѡ': 'w',
  'ґ': 'r', 'ї': 'i', 'є': 'e', 'ѐ': 'e', 'ў': 'y',
  // griego
  'α': 'a', 'β': 'b', 'γ': 'y', 'δ': 'd', 'ε': 'e', 'ζ': 'z', 'η': 'n', 'θ': 'o',
  'ι': 'i', 'κ': 'k', 'λ': 'l', 'μ': 'u', 'µ': 'u', 'ν': 'v', 'ξ': 'e', 'ο': 'o',
  'π': 'n', 'ρ': 'p', 'σ': 'o', 'ς': 's', 'τ': 't', 'υ': 'u', 'φ': 'o', 'χ': 'x',
  'ψ': 'y', 'ω': 'w',
  // versalitas y letras voladas: latinas con otro cuerpo
  'ᴀ': 'a', 'ᴃ': 'b', 'ᴄ': 'c', 'ᴅ': 'd', 'ᴇ': 'e', 'ꜰ': 'f', 'ɢ': 'g', 'ʜ': 'h',
  'ɪ': 'i', 'ᴊ': 'j', 'ᴋ': 'k', 'ʟ': 'l', 'ᴍ': 'm', 'ɴ': 'n', 'ᴏ': 'o', 'ᴘ': 'p',
  'ꞯ': 'q', 'ʀ': 'r', 'ꜱ': 's', 'ᴛ': 't', 'ᴜ': 'u', 'ᴠ': 'v', 'ᴡ': 'w', 'ʏ': 'y',
  'ᴢ': 'z',
  'ᵃ': 'a', 'ᵇ': 'b', 'ᶜ': 'c', 'ᵈ': 'd', 'ᵉ': 'e', 'ᶠ': 'f', 'ᵍ': 'g', 'ʰ': 'h',
  'ⁱ': 'i', 'ʲ': 'j', 'ᵏ': 'k', 'ˡ': 'l', 'ᵐ': 'm', 'ⁿ': 'n', 'ᵒ': 'o', 'ᵖ': 'p',
  'ʳ': 'r', 'ˢ': 's', 'ᵗ': 't', 'ᵘ': 'u', 'ᵛ': 'v', 'ʷ': 'w', 'ˣ': 'x', 'ʸ': 'y',
  'ᶻ': 'z',
};

/// Los bloques de letras matemáticas: 26 mayúsculas y 26 minúsculas cada uno.
const List<int> _mateLetras = [
  0x1d400, 0x1d434, 0x1d468, 0x1d49c, 0x1d4d0, 0x1d504, 0x1d538,
  0x1d56c, 0x1d5a0, 0x1d5d4, 0x1d608, 0x1d63c, 0x1d670,
];

/// Y los de cifras, de diez en diez.
const List<int> _mateDigitos = [0x1d7ce, 0x1d7d8, 0x1d7e2, 0x1d7ec, 0x1d7f6];

/// Deshace la DECORACIÓN: ancho completo, matemáticas y letras en círculo. Son
/// letras latinas con otro dibujo, no otro alfabeto.
///
/// Las banderas (indicadores regionales 🇪🇸) se dejan a propósito: son emoji, no
/// letras, y convertirlas metería un `ES` dentro de cualquier mood con bandera.
int _desdecora(int c) {
  if (c >= 0xff01 && c <= 0xff5e) return c - 0xfee0;
  if (c >= 0x24b6 && c <= 0x24cf) return 0x41 + (c - 0x24b6);
  if (c >= 0x24d0 && c <= 0x24e9) return 0x61 + (c - 0x24d0);
  if (c >= 0x1f130 && c <= 0x1f149) return 0x41 + (c - 0x1f130);
  for (final s in _mateLetras) {
    if (c >= s && c < s + 26) return 0x41 + (c - s);
    if (c >= s + 26 && c < s + 52) return 0x61 + (c - s - 26);
  }
  for (final s in _mateDigitos) {
    if (c >= s && c < s + 10) return 0x30 + (c - s);
  }
  return c;
}

final RegExp _esLetraUnicode = RegExp(r'\p{L}', unicode: true);

/// La decoración, quitada del texto ENTERO y **antes de trocearlo en palabras**.
///
/// Tiene que ir antes, y ésa es la parte que se escapó a la primera: para
/// Unicode, `ⓟ` y `🄿` no son letras (son símbolos), así que el troceador las
/// tomaba por separadores y la palabra desaparecía antes de que nadie pudiera
/// mirarla. `ⓟⓤⓣⓐ` no era «una palabra rara», era CUATRO separadores seguidos.
///
/// En el servidor esto lo hace `normalize('NFKC')`, que Dart no tiene; de ahí
/// que la tabla exista y que sea la misma en los dos lados.
String _desdecoraTexto(String s) {
  final b = StringBuffer();
  for (final r in s.runes) {
    b.writeCharCode(_desdecora(r));
  }
  return b.toString();
}

/// Lo que sale de mirar una palabra: cómo se lee de verdad, y si venía
/// disfrazada.
class _Palabra {
  const _Palabra(this.texto, this.sospechosa);
  final String texto;
  final bool sospechosa;
}

/// Prepara UNA palabra: le quita la decoración, traduce los confundibles y
/// decide si eso era un DISFRAZ o el idioma de alguien.
///
/// ── La traducción se hace SIEMPRE ────────────────────────────────────────
/// Tanto en `mаricon` (mezcla) como en `привет` (todo cirílico). No cuesta
/// nada: antes, las letras que no eran las nuestras se descartaban, así que una
/// palabra entera en otro alfabeto se quedaba en la cadena vacía y no se
/// comparaba con nada. Traducirla sólo puede mejorar eso — si coincide con un
/// término, se bloquea; si no (`привет` → `npubet`), sigue su camino.
///
/// ── La SOSPECHA sólo la levanta la MEZCLA ────────────────────────────────
/// Escribir en ruso o en griego **no es sospechoso**: es escribir. Lo
/// sospechoso es mezclar los dos alfabetos DENTRO DE UNA MISMA PALABRA, que no
/// lo hace ningún idioma. Se probó marcar también la palabra entera en otro
/// alfabeto y se descartó: bloqueaba `привет` y `γεια σου`, y bloquear a quien
/// escribe en su idioma para tapar un ataque raro es el trato que este fichero
/// se pasa la vida evitando.
///
/// Y salta **aunque la letra rara no esté en la tabla**: ésa es la red que
/// cubre lo que no se ha enumerado.
_Palabra _preparaPalabra(String tk) {
  var latinas = 0;
  var confundibles = 0;
  final b = StringBuffer();
  for (final r in tk.runes) {
    final c = _desdecora(r);
    final s = String.fromCharCode(c).toLowerCase();
    final p = s.runes.first;
    if (_esLatina(p) || _esDigito(p) || _leet.containsKey(s)) {
      latinas++;
    } else if (_esLetraUnicode.hasMatch(s) && !_esEscrituraLejana(p)) {
      confundibles++;
    }
    b.write(_confusables[s] ?? s);
  }
  return _Palabra(b.toString(), latinas > 0 && confundibles > 0);
}

/// Reduce un trozo de texto a letras.
///
/// Con `laxo: false` se conservan las tildes y la `ñ`. **Eso es lo que salva a
/// `cono`**: el término de la lista es `coño` y con la `ñ` puesta no se parecen.
/// Con `laxo: true` se quitan, para cazar a quien escribe `pütá`; ahí es donde
/// manda [kModSeguras].
String canonModeracion(String s, {required bool laxo}) {
  final b = StringBuffer();
  // Por RUNAS y no por `split('')`: partir en unidades de 16 bits corta por la
  // mitad los emoji y las letras matemáticas, y de una `𝐚` salían dos mitades
  // que no son ninguna letra.
  for (final r in s.toLowerCase().runes) {
    final ch0 = String.fromCharCode(r);
    var ch = _leet[ch0] ?? ch0;
    if (laxo) {
      final i = _con.indexOf(ch);
      if (i >= 0) ch = _sin[i];
    }
    if (_esLetra(ch)) b.write(ch);
  }
  return b.toString();
}

/// ¿La palabra **es** el término, admitiendo letras estiradas?
///
/// No es `==` y no es `contains`. Cada tramo de letras iguales del término
/// tiene que estar en la palabra **al menos** tantas veces:
///
///   `puta` ⊂ `putaaaa`, `ppppputa`, `puuutaa`   → sí
///   `ass`  ⊂ `assss`                            → sí
///   `ass`  ⊄ `as`                               → NO  ← lo importante
///
/// Ese último caso es el motivo de escribir esto en vez de «colapsa las letras
/// repetidas y compara»: colapsar convierte `ass` en `as`, y entonces `as`
/// —palabra normal en castellano y en inglés— queda bloqueada para siempre.
///
/// Y compara la palabra ENTERA. Comparar por subcadena es el error clásico que
/// le da a estos filtros su fama de tontos: bloquea `disputa`, `reputación`,
/// `computadora`, `análisis`, `titular` y `Scunthorpe`.
bool coincideModeracion(String palabra, String termino) {
  var i = 0;
  var j = 0;
  while (j < termino.length) {
    final c = termino[j];
    var k = 0;
    while (j + k < termino.length && termino[j + k] == c) {
      k++;
    }
    var m = 0;
    while (i + m < palabra.length && palabra[i + m] == c) {
      m++;
    }
    if (m < k) return false;
    i += m;
    j += k;
  }
  return i == palabra.length;
}

/// La misma comparación perdonando el plural. Ahorra media lista.
bool _pega(String palabra, String termino) {
  if (coincideModeracion(palabra, termino)) return true;
  if (palabra.endsWith('es') && coincideModeracion(palabra.substring(0, palabra.length - 2), termino)) {
    return true;
  }
  if (palabra.endsWith('s') && coincideModeracion(palabra.substring(0, palabra.length - 1), termino)) {
    return true;
  }
  return false;
}

/// Un trozo de texto a mirar: en sus dos formas y si viene de pegar palabras.
class _Candidato {
  const _Candidato(this.estricto, this.laxo, this.compuesto);
  final String estricto;
  final String laxo;
  final bool compuesto;
}

/// Cuántas palabras seguidas se pegan como mucho. Un mood cabe en 24
/// caracteres: aunque se escriba letra a letra no pasa de una docena.
const int _ventana = 12;

final RegExp _separadores = RegExp(r'[^0-9\p{L}]+', unicode: true);

/// Todo lo que hay que mirar en un texto.
///
/// Dos variantes (con los símbolos como separadores y con los símbolos
/// convertidos en letras, para que `puta!` y `put@` caigan las dos) y de cada
/// una: cada palabra suelta **y cada tramo de palabras seguidas pegadas**.
///
/// El pegado es lo que caza `p u t a`, `p.u.t.a`, `mier da` y `te voy a matar`
/// sin abrir la puerta a los falsos positivos: lo pegado se compara ENTERO
/// contra el término, así que `dis puta` da `disputa`, que no es ningún
/// término, y `disputa` sigue siendo una palabra normal.
/// Lo que hay que mirar de un texto, y si venía disfrazado.
class _Cosecha {
  const _Cosecha(this.lista, this.sospechoso);
  final List<_Candidato> lista;
  final bool sospechoso;
}

_Cosecha _candidatos(String texto) {
  final vistos = <String, _Candidato>{};
  final base = _desdecoraTexto(texto);
  var duro = base;
  for (final s in _simbolos) {
    duro = duro.split(s).join(_leet[s]!);
  }
  var sospechoso = false;
  for (final variante in [base, duro]) {
    final tk = variante.split(_separadores).where((t) => t.isNotEmpty).toList();
    final limpios = <String>[];
    for (final t in tk) {
      final p = _preparaPalabra(t);
      if (p.sospechosa) sospechoso = true;
      limpios.add(p.texto);
    }
    for (var i = 0; i < limpios.length; i++) {
      var acc = '';
      for (var j = i; j < limpios.length && j - i < _ventana; j++) {
        acc += limpios[j];
        final est = canonModeracion(acc, laxo: false);
        if (est.isEmpty || vistos.containsKey(est)) continue;
        vistos[est] = _Candidato(est, canonModeracion(acc, laxo: true), j > i);
      }
    }
  }
  return _Cosecha(vistos.values.toList(), sospechoso);
}

// ─────────────────────────────────────────────────────────────────────────────
// 2 · LAS LISTAS, ya normalizadas
// ─────────────────────────────────────────────────────────────────────────────

/// Qué se hace con un texto. El orden **es** el de gravedad.
enum NivelModeracion {
  /// Adelante.
  limpio,

  /// Adelante, pero queda apuntado en el servidor. Palabras que son un insulto
  /// en un país y una palabra corriente en otro (`concha`, `coger`). No se
  /// bloquean: bloquear a media Hispanoamérica por hablar su idioma es peor que
  /// el problema que se resuelve.
  dudoso,

  /// **Un disfraz.** No se publica, y a diferencia del taco **se registra**: si
  /// alguien mezcla alfabetos dentro de una palabra es porque no quiere que la
  /// leamos, y precisamente por eso no puede quedar sin rastro.
  sospechoso,

  /// No se publica. Tacos e insultos.
  bloqueo,

  /// No se publica **y se registra** para que alguien lo mire. Odio, amenazas y
  /// contenido sexual con menores.
  grave,
}

NivelModeracion _nivelDe(String s) => switch (s) {
      'grave' => NivelModeracion.grave,
      'bloqueo' => NivelModeracion.bloqueo,
      'dudoso' => NivelModeracion.dudoso,
      _ => NivelModeracion.limpio,
    };

class _Termino {
  const _Termino(this.nivel, this.est, this.laxo);
  final NivelModeracion nivel;
  final String est;
  final String laxo;
}

List<_Termino> _construyeTerminos() {
  final out = <_Termino>[];
  void mete(NivelModeracion n, Map<String, List<String>> m) {
    for (final palabras in m.values) {
      for (final p in palabras) {
        final est = canonModeracion(p, laxo: false);
        if (est.isNotEmpty) out.add(_Termino(n, est, canonModeracion(p, laxo: true)));
      }
    }
  }

  mete(NivelModeracion.grave, kModGrave);
  mete(NivelModeracion.bloqueo, kModBloqueo);
  mete(NivelModeracion.dudoso, kModDudoso);
  return out;
}

final List<_Termino> _terminos = _construyeTerminos();

/// La red anti-tonterías, por las dos formas: `cono` y `coño` se escriben
/// distinto pero sin tildes son la misma, y lo que se pide es que `cono` no se
/// bloquee **nunca**, ni hoy ni el día que alguien amplíe las listas.
final Set<String> _seguras = {
  for (final p in kModSeguras) ...[
    canonModeracion(p, laxo: false),
    canonModeracion(p, laxo: true),
  ],
};

/// Los compuestos (`pu ta` pegado) sólo se comparan con términos de 4+ letras.
const int _minimoCompuesto = 4;

// ─────────────────────────────────────────────────────────────────────────────
// 3 · REVISAR
// ─────────────────────────────────────────────────────────────────────────────

/// Lo que sale de revisar un texto.
class ResultadoModeracion {
  const ResultadoModeracion(this.nivel, this.termino);
  static const limpio = ResultadoModeracion(NivelModeracion.limpio, null);

  final NivelModeracion nivel;

  /// La palabra de la LISTA que ha saltado, **no** lo que escribió el usuario.
  /// Sirve para afinar las listas leyendo los registros; no se enseña jamás en
  /// pantalla: dar la palabra prohibida es dar el manual de evasión.
  final String? termino;

  /// ¿Se puede publicar?
  bool get publicable =>
      nivel == NivelModeracion.limpio || nivel == NivelModeracion.dudoso;
}

/// Revisa un texto libre. Es lo único que hay que llamar desde una pantalla.
ResultadoModeracion revisaTexto(String texto) {
  final cosecha = _candidatos(texto);
  final cands = cosecha.lista;
  if (cands.isEmpty && !cosecha.sospechoso) return ResultadoModeracion.limpio;

  // El disfraz es el SUELO, no el techo: si además hay una palabra de la lista,
  // manda ella (y su nivel, que puede ser `grave`).
  var peor = cosecha.sospechoso
      ? const ResultadoModeracion(NivelModeracion.sospechoso, 'disfraz')
      : ResultadoModeracion.limpio;
  final tocados = <String>{};

  for (final c in cands) {
    // Las dos vueltas NO se miran igual, y el orden es toda la gracia:
    //
    //  1 · Con las tildes puestas. Aquí `coño` es `coño` y no se parece a nada
    //      normal, así que se compara SIEMPRE, esté o no `cono` en las seguras.
    //  2 · Sin tildes, para cazar a quien escribe `pütá`. Ahí sí manda la
    //      lista de seguras: es donde `cono` y `coño` se vuelven la misma
    //      palabra y donde un filtro descuidado se lleva por delante a los
    //      inocentes.
    final exento = _seguras.contains(c.estricto);
    final exentoLaxo = exento || _seguras.contains(c.laxo);

    for (final t in _terminos) {
      if (c.compuesto && t.est.length < _minimoCompuesto) continue;
      if (t.nivel.index <= peor.nivel.index) continue;
      if ((!exento && _pega(c.estricto, t.est)) || (!exentoLaxo && _pega(c.laxo, t.laxo))) {
        peor = ResultadoModeracion(t.nivel, t.est);
      }
    }
    // Las piezas de los combos SÍ se apuntan aunque la palabra sea «segura» por
    // separado: la gracia del combo es justo que las dos mitades lo sean.
    tocados.add(c.estricto);
  }

  for (final combo in kModCombos) {
    final nivel = _nivelDe(combo.nivel);
    if (nivel.index <= peor.nivel.index) continue;
    final hayA = combo.a.any((t) {
      final e = canonModeracion(t, laxo: false);
      return e.isNotEmpty && tocados.any((c) => _pega(c, e));
    });
    if (!hayA) continue;
    final hayB = combo.b.any((t) {
      final e = canonModeracion(t, laxo: false);
      return e.isNotEmpty && tocados.any((c) => _pega(c, e));
    });
    if (hayB) peor = ResultadoModeracion(nivel, 'combo:${combo.id}');
  }

  return peor;
}

/// **Qué se le dice a quien se le bloquea un mood.**
///
/// Vivía en `ModeracionTextos`, que era un catálogo de textos en castellano
/// paralelo a los `.arb`. Las frases ya están en los cinco idiomas; aquí queda
/// sólo la ELECCIÓN, que es lo que de verdad tiene lógica y por eso está junto
/// a [ResultadoModeracion] y no repartida en un `switch` por cada pantalla.
///
/// Las tres decisiones que hay detrás, porque importan más que el filtro:
///
///  1 · **No se dice qué palabra ha sido.** «No puedes escribir "X"» es un
///      manual de evasión con acuse de recibo: quien quiera colarlo sólo tiene
///      que probar hasta que el aviso cambie. Se dice QUE no se puede, no POR
///      QUÉ exactamente.
///  2 · **Tampoco un "error" seco.** Un mood rechazado sin explicación se lee
///      como una app rota, y quien lo escribió sin mala intención se queda sin
///      saber qué corregir. La frase dice DOS cosas: que eso no se va a
///      publicar y por qué existe la regla (lo lee gente que no te conoce).
///  3 · **Dos tonos, no uno.** Un taco y un insulto racista no merecen la misma
///      frase. Al taco se le invita a reescribir; a lo grave se le dice que va
///      contra las normas y no se le invita a nada.
///
/// El disfraz (`sospechoso`) comparte frase con el taco, y es lo correcto:
/// quien pegó sin querer un carácter raro sólo tiene que reescribirlo, y a
/// quien lo metió a propósito no hay que decirle que le hemos visto el truco.
String textoModeracion(AppLocalizations t, ResultadoModeracion r) => switch (r.nivel) {
      NivelModeracion.grave => t.moderacionGrave,
      NivelModeracion.bloqueo || NivelModeracion.sospechoso => t.moderacionBloqueo,
      _ => '',
    };
