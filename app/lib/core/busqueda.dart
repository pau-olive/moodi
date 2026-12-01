// Motor de búsqueda compartido de moodi.
//
// **Por qué existe.** Hasta ahora cada pantalla se inventaba su buscador:
// `buscarEstados` (core/estados.dart) hacía `contains` sobre 1.439 moods,
// `seguidores.dart` hacía `name.toLowerCase().contains(q)` sobre personas, y
// sólo la hoja de pegatinas (`buscarPegatinas`) hacía algo decente —quitar
// tildes y ordenar poniendo delante lo que empieza por lo escrito—. Resultado:
// escribir "tiste" no encontraba "Triste", "cafe" no encontraba "Café" en la
// mitad de las pantallas y "birra" no encontraba nada en ninguna.
//
// Este fichero es ese buscador, una sola vez, para moods y para personas. La
// referencia de calidad es el de pegatinas; lo que añade encima es:
//
//  1. **Puntuación** en vez de sí/no, así que se puede ORDENAR por lo parecido
//     que es cada resultado y no por el orden en que estaba en la lista.
//  2. **Erratas** por distancia de edición, con el umbral atado a la longitud:
//     en una palabra de 4 letras dos erratas ya son otra palabra, en una de 10
//     no lo son.
//  3. **Sinónimos** ([kSinonimos]), que es lo que hace que "birra" encuentre
//     cerveza y "peli" encuentre cine. Sin esto "que encuentre todo" no se
//     cumple, porque la gente no escribe la palabra del catálogo.
//  4. **Un índice precalculado** ([IndiceBusqueda]) para que teclear sobre
//     miles de moods no normalice miles de cadenas en cada pulsación.
//
// **Lo que NO hace, a propósito**: no encuentra de todo. Un buscador que
// devuelve algo para cualquier cosa que escribas no es un buscador. Todos los
// trozos de la consulta tienen que coincidir con algo (semántica Y, no O), las
// palabras de tres letras o menos no admiten erratas —"sol" y "sal" son
// palabras distintas, no una errata— y los sinónimos sólo saltan con la
// palabra entera, no con un trozo.

import 'dart:math' as math;

// ─────────────────────────────────────────────────────────────────────────────
// 1 · Normalizar
// ─────────────────────────────────────────────────────────────────────────────

const String _con = 'áàäâãåéèëêíìïîóòöôõøúùüûñçÿýšž';
const String _sin = 'aaaaaaeeeeiiiioooooouuuuncyysz';

/// Minúsculas, sin tildes, sin signos y con los espacios colapsados.
///
/// Es la clave con la que se compara TODO: lo que escribe quien busca y lo que
/// hay en el catálogo. "Café con leche!" y "CAFE  CON LECHE" son la misma
/// cadena en cuanto pasan por aquí. Los signos se convierten en espacio en vez
/// de borrarse, para que "rock'n'roll" siga siendo tres palabras y no una.
String normaliza(String s) {
  final b = StringBuffer();
  var espacioPendiente = false;
  for (final r in s.toLowerCase().runes) {
    final c = String.fromCharCode(r);
    final i = _con.indexOf(c);
    final ch = i >= 0 ? _sin[i] : c;
    final esUtil = (ch.codeUnitAt(0) >= 0x61 && ch.codeUnitAt(0) <= 0x7a) ||
        (ch.codeUnitAt(0) >= 0x30 && ch.codeUnitAt(0) <= 0x39);
    if (esUtil) {
      if (espacioPendiente && b.isNotEmpty) b.write(' ');
      espacioPendiente = false;
      b.write(ch);
    } else {
      espacioPendiente = true;
    }
  }
  return b.toString();
}

/// **Sólo quitar tildes y bajar a minúsculas**, sin tocar nada más.
///
/// Es el hermano pobre de [normaliza] y hace falta de verdad: [normaliza]
/// convierte en espacio todo lo que no sea letra o número, y eso está bien para
/// buscar por palabras pero no para un `contains` sobre un nombre o sobre el
/// rótulo de una pegatina, donde el guion y el apóstrofo forman parte de lo que
/// se compara.
///
/// Estaba escrito dos veces, las dos como `_plano`: en `core/radar.dart` (con
/// la tabla de mayúsculas acentuadas repetida a mano, aunque ya bajaba a
/// minúsculas) y en `core/pegatinas.dart` (con una tabla más corta). Comparten
/// [_con]/[_sin] con [normaliza], así que una letra nueva entra una sola vez.
String sinTildes(String s) {
  final b = StringBuffer();
  for (final r in s.toLowerCase().runes) {
    final c = String.fromCharCode(r);
    final i = _con.indexOf(c);
    b.write(i >= 0 ? _sin[i] : c);
  }
  return b.toString().trim();
}

/// Parte una cadena YA normalizada en palabras.
List<String> palabrasDe(String normalizada) =>
    normalizada.isEmpty ? const <String>[] : normalizada.split(' ');

// ─────────────────────────────────────────────────────────────────────────────
// 2 · Erratas
// ─────────────────────────────────────────────────────────────────────────────

/// Cuántas erratas se le perdonan a una palabra de `n` letras.
///
/// La escala es lo importante: con umbral fijo de 2, "sol" encontraría "sal",
/// "sur", "col" y "gol", y el buscador dejaría de significar nada. Con umbral
/// atado a la longitud, las palabras cortas exigen puntería y las largas
/// perdonan.
int umbralErratas(int n) {
  if (n <= 3) return 0;
  if (n <= 5) return 1;
  if (n <= 8) return 2;
  return 3;
}

/// Distancia de Levenshtein acotada: en cuanto se sabe que pasa de `tope`
/// devuelve `tope + 1` y deja de calcular. Sobre miles de candidatos el corte
/// temprano es la diferencia entre buscar y bloquear la interfaz.
int distancia(String a, String b, int tope) {
  if (a == b) return 0;
  if ((a.length - b.length).abs() > tope) return tope + 1;
  if (a.isEmpty) return b.length;
  if (b.isEmpty) return a.length;

  var previa = List<int>.generate(b.length + 1, (i) => i);
  var actual = List<int>.filled(b.length + 1, 0);

  for (var i = 1; i <= a.length; i++) {
    actual[0] = i;
    var mejorFila = actual[0];
    final ca = a.codeUnitAt(i - 1);
    // Sólo hace falta mirar la banda diagonal de anchura `tope`.
    final desde = math.max(1, i - tope);
    final hasta = math.min(b.length, i + tope);
    for (var j = 1; j <= b.length; j++) {
      if (j < desde || j > hasta) {
        actual[j] = tope + 1;
        continue;
      }
      final coste = ca == b.codeUnitAt(j - 1) ? 0 : 1;
      var v = math.min(actual[j - 1] + 1, previa[j] + 1);
      v = math.min(v, previa[j - 1] + coste);
      actual[j] = v;
      if (v < mejorFila) mejorFila = v;
    }
    if (mejorFila > tope) return tope + 1;
    final tmp = previa;
    previa = actual;
    actual = tmp;
  }
  final d = previa[b.length];
  return d > tope ? tope + 1 : d;
}

/// Distancia de la consulta al MEJOR PREFIJO de la palabra.
///
/// Es lo que hace que un trozo mal escrito siga valiendo: "conc" no es prefijo
/// de "conocer" ni cabe en su distancia normal (sobran tres letras), pero está
/// a una errata del prefijo "cono". Sin esto, escribir a medias y con un dedo
/// torcido no encuentra nada.
int distanciaPrefijo(String q, String palabra, int tope) {
  if (q.isEmpty) return 0;
  if (palabra.length < q.length - tope) return tope + 1;
  // Fila 0 = `j`, no ceros. Con ceros el principio de la palabra salía gratis y
  // esto medía la distancia a la mejor SUBCADENA, no al mejor prefijo: "tiste"
  // encontraba "En el denTISTA" y "TurISTEando". Encontrar por el medio de una
  // palabra Y con erratas es demasiado perdonar.
  var previa = List<int>.generate(palabra.length + 1, (j) => j);
  var actual = List<int>.filled(palabra.length + 1, 0);
  for (var i = 1; i <= q.length; i++) {
    actual[0] = i;
    var mejorFila = actual[0];
    final cq = q.codeUnitAt(i - 1);
    for (var j = 1; j <= palabra.length; j++) {
      final coste = cq == palabra.codeUnitAt(j - 1) ? 0 : 1;
      var v = math.min(actual[j - 1] + 1, previa[j] + 1);
      v = math.min(v, previa[j - 1] + coste);
      actual[j] = v;
      if (v < mejorFila) mejorFila = v;
    }
    if (mejorFila > tope) return tope + 1;
    final tmp = previa;
    previa = actual;
    actual = tmp;
  }
  var mejor = tope + 1;
  for (var j = 0; j <= palabra.length; j++) {
    if (previa[j] < mejor) mejor = previa[j];
  }
  return mejor > tope ? tope + 1 : mejor;
}

// ─────────────────────────────────────────────────────────────────────────────
// 3 · Sinónimos
// ─────────────────────────────────────────────────────────────────────────────

/// El diccionario, en un solo sitio y pensado para ampliarse.
///
/// Cada línea es un **grupo de cosas que quieren decir lo mismo**, mezclando
/// los cinco idiomas de la app (es, en, fr, it, ca) y el habla real: "birra",
/// "peli", "curro", "depre". No hay idioma por término a propósito —quien
/// busca escribe en el idioma que le sale, a veces mezclado, y separar por
/// idioma sólo serviría para no encontrar—.
///
/// **Para ampliar**: añadir la palabra al grupo que le toque, o un grupo nuevo
/// al final. Se normaliza sola (tildes, mayúsculas), así que se escribe como se
/// escriba. Un término puede estar en varios grupos: hereda los dos.
const List<List<String>> kSinonimos = <List<String>>[
  // ── Bebida ────────────────────────────────────────────────────────────────
  ['cerveza', 'cervezas', 'birra', 'birras', 'caña', 'cañas', 'cervesa', 'beer',
   'beers', 'pint', 'bière', 'biere', 'cervecita', 'tercio'],
  ['vino', 'vinos', 'vi', 'wine', 'vin', 'copa', 'copas', 'tinto', 'vermut',
   'vermú', 'vermouth'],
  ['tomar algo', 'beber', 'copas', 'drink', 'drinks', 'prendre un verre',
   'bere', 'beure', 'chupito', 'chupitos', 'shot'],
  // ── Café y comida ─────────────────────────────────────────────────────────
  ['cafe', 'cafes', 'cafelito', 'coffee', 'café', 'caffè', 'caffe', 'cortado',
   'capuchino', 'cappuccino', 'cafeteria', 'desayuno', 'desayunar', 'brunch',
   'esmorzar', 'colacao'],
  ['comer', 'comida', 'almuerzo', 'almorzar', 'food', 'eat', 'manger',
   'mangiare', 'menjar', 'dinar', 'lunch', 'papeo', 'jalar'],
  ['cenar', 'cena', 'dinner', 'diner', 'dîner', 'sopar', 'cenita'],
  ['tapas', 'tapeo', 'picar', 'pintxos', 'aperitivo', 'vermut', 'raciones'],
  ['restaurante', 'resto', 'restaurant', 'ristorante', 'bar', 'terraza',
   'terrassa', 'bares'],
  ['helado', 'helados', 'ice cream', 'gelato', 'gelat', 'glace', 'polo'],
  // ── Salir y planes ────────────────────────────────────────────────────────
  ['fiesta', 'fiestas', 'festa', 'fête', 'fete', 'party', 'juerga', 'farra',
   'marcha', 'guateque', 'sarao', 'fiestón', 'festes'],
  ['salir', 'sortir', 'uscire', 'go out', 'night out', 'salida', 'callejear'],
  ['discoteca', 'disco', 'club', 'clubbing', 'boite', 'sala', 'after',
   'afterparty', 'bailar', 'ballar', 'ballare', 'danser', 'dance', 'baile'],
  ['quedar', 'quedada', 'plan', 'planes', 'meet', 'meetup', 'hang out',
   'trobar', 'vedersi', 'se voir'],
  ['conocer', 'conocer gente', 'gente', 'people', 'friends', 'amigos',
   'amigas', 'colegas', 'panda', 'socializar', 'coneixer', 'conèixer',
   'conoscere', 'rencontrer', 'nuevos amigos'],
  // ── Ocio ──────────────────────────────────────────────────────────────────
  ['cine', 'peli', 'pelis', 'pelicula', 'peliculas', 'movie', 'movies', 'film',
   'films', 'cinema', 'cinéma', 'netflix', 'serie', 'series',
   'pelis en casa'],
  ['musica', 'music', 'musique', 'musica dal vivo', 'musiqueta', 'cancion',
   'canciones', 'song', 'songs', 'playlist', 'spotify'],
  ['concierto', 'conciertos', 'concert', 'concerts', 'concerto', 'gig',
   'festival', 'festivales', 'directo', 'live', 'dj', 'techno', 'rock',
   'reggaeton'],
  ['juego', 'juegos', 'jugar', 'game', 'games', 'gaming', 'videojuegos',
   'consola', 'partida', 'jocs', 'giochi', 'jeux', 'play'],
  ['compras', 'comprar', 'shopping', 'tiendas', 'shop', 'mercado', 'mercat',
   'mercato', 'marché', 'marche', 'rebajas'],
  ['leer', 'lectura', 'libro', 'libros', 'read', 'reading', 'llibre', 'livre',
   'libro', 'biblioteca'],
  ['museo', 'museos', 'exposicion', 'exposiciones', 'museum', 'musée', 'musee',
   'expo', 'arte', 'galeria'],
  // ── Deporte y aire libre ──────────────────────────────────────────────────
  ['deporte', 'deportes', 'gym', 'gimnasio', 'esport', 'sport', 'sports',
   'palestra', 'entrenar', 'entreno', 'training', 'workout', 'ejercicio',
   'fitness', 'pesas', 'crossfit'],
  ['correr', 'corriendo', 'running', 'run', 'footing', 'córrer', 'corsa',
   'courir', 'maraton', 'trotar'],
  ['bici', 'bicicleta', 'ciclismo', 'bike', 'biking', 'cycling', 'vélo',
   'velo', 'bicicletta', 'spinning'],
  ['pasear', 'paseo', 'caminar', 'andar', 'walk', 'walking', 'passeig',
   'passeggiata', 'promenade', 'vuelta', 'dar una vuelta'],
  ['montaña', 'montana', 'senderismo', 'hiking', 'trekking', 'ruta',
   'muntanya', 'montagne', 'montagna', 'excursion', 'excursión'],
  ['playa', 'platja', 'beach', 'plage', 'spiaggia', 'mar', 'piscina', 'pool',
   'bañarse', 'banarse', 'chiringuito'],
  ['futbol', 'fútbol', 'football', 'soccer', 'partido', 'futbolin', 'calcio',
   'baloncesto', 'basket', 'padel', 'pádel', 'tenis'],
  ['viaje', 'viajar', 'travel', 'trip', 'voyage', 'viatge', 'viaggio',
   'escapada', 'turismo', 'vacaciones', 'holidays', 'vacances'],
  // ── Ánimo ─────────────────────────────────────────────────────────────────
  ['triste', 'tristeza', 'trist', 'sad', 'sadness', 'pena', 'bajon', 'bajón',
   'depre', 'deprimido', 'deprimida', 'melancolico', 'melancólico', 'down',
   'llorar', 'mustio'],
  ['feliz', 'felicidad', 'contento', 'contenta', 'alegre', 'alegria',
   'alegría', 'happy', 'joy', 'felice', 'feliç', 'heureux', 'eufórico',
   'euforico', 'animado', 'de buen rollo'],
  ['relax', 'relajado', 'relajada', 'tranqui', 'tranquilo', 'tranquila',
   'tranquil', 'tranquille', 'tranquillo', 'chill', 'chilling', 'calma',
   'calmado', 'descansar', 'descanso', 'sofa', 'sofá', 'manta', 'zen',
   'relaxat', 'détente', 'detente'],
  ['estres', 'estrés', 'estresado', 'estresada', 'stress', 'stressed',
   'ansiedad', 'ansioso', 'ansiosa', 'agobio', 'agobiado', 'angustia',
   'nervioso', 'nervios', 'angoixa', 'ansia', 'quemado'],
  ['enfadado', 'enfadada', 'enfado', 'cabreado', 'cabreada', 'angry', 'rabia',
   'mosqueado', 'enfadat', 'arrabbiato', 'énervé', 'enerve', 'furioso',
   'mala leche'],
  ['aburrido', 'aburrida', 'aburrimiento', 'bored', 'boring', 'avorrit',
   'annoiato', 'ennui', 'sin plan', 'palo', 'muermo'],
  ['cansado', 'cansada', 'cansat', 'tired', 'agotado', 'agotada', 'fatigado',
   'stanco', 'fatigué', 'fatigue', 'reventado', 'muerto', 'ko'],
  ['dormir', 'sueño', 'sueno', 'sleep', 'sleepy', 'cama', 'siesta', 'nap',
   'dormire', 'dormir', 'roncar', 'sobar'],
  ['amor', 'enamorado', 'enamorada', 'love', 'amore', 'amour', 'ligar',
   'ligue', 'cita', 'date', 'crush', 'flirtear', 'flirt', 'romantico',
   'romántico', 'pareja', 'rollo'],
  ['solo', 'sola', 'soledad', 'alone', 'lonely', 'sol', 'solitario',
   'sin compañia', 'sin compania'],
  // ── Rutina ────────────────────────────────────────────────────────────────
  ['trabajo', 'trabajando', 'curro', 'currando', 'currar', 'work', 'working',
   'boulot', 'feina', 'lavoro', 'oficina', 'ofi', 'turno', 'guardia',
   'teletrabajo'],
  ['estudiar', 'estudio', 'estudiando', 'study', 'studying', 'examen',
   'examenes', 'exámenes', 'apuntes', 'biblio', 'estudiar', 'uni',
   'universidad', 'clase', 'clases'],
  ['casa', 'en casa', 'home', 'casita', 'a casa', 'maison', 'plan de casa'],
  ['cumpleaños', 'cumpleanos', 'cumple', 'birthday', 'aniversario',
   'aniversari', 'compleanno', 'anniversaire', 'celebrar', 'celebracion',
   'brindis', 'tarta'],
  ['cocinar', 'cocina', 'cooking', 'cuisine', 'cucinare', 'cuinar', 'receta',
   'hornear', 'reposteria'],
  ['mascota', 'perro', 'perrete', 'gato', 'dog', 'cat', 'gos', 'chien',
   'cane', 'gatto', 'michi', 'sacar al perro'],
];

/// Índice plano término → todos los términos de sus grupos. Se calcula una vez.
final Map<String, List<String>> _indiceSinonimos = _construyeSinonimos();

Map<String, List<String>> _construyeSinonimos() {
  final m = <String, Set<String>>{};
  for (final grupo in kSinonimos) {
    final norm = [for (final t in grupo) normaliza(t)]..removeWhere((t) => t.isEmpty);
    for (final t in norm) {
      (m[t] ??= <String>{}).addAll(norm.where((o) => o != t));
    }
  }
  return {for (final e in m.entries) e.key: e.value.toList(growable: false)};
}

/// Los sinónimos de un término (ya normalizado). Vacío si no está en el
/// diccionario. Público para poder probarlo y para depurar desde la consola.
List<String> sinonimosDe(String termino) =>
    _indiceSinonimos[normaliza(termino)] ?? const <String>[];

/// Cuántos términos distintos conoce el diccionario. Sale en las pruebas para
/// que se note cuando alguien amplía [kSinonimos].
int get terminosSinonimos => _indiceSinonimos.length;

// ─────────────────────────────────────────────────────────────────────────────
// 4 · Puntuación
// ─────────────────────────────────────────────────────────────────────────────

/// Los escalones de puntuación, de más a menos parecido. Constantes con nombre
/// y no números sueltos porque el ORDEN entre ellos es la regla de negocio:
/// exacto > empieza-por > contiene > sinónimo > errata. Los sinónimos van por
/// delante de las erratas a propósito: un sinónimo es algo que alguien escribió
/// en [kSinonimos] sabiendo lo que hacía, y una errata es una suposición.
abstract final class Puntos {
  static const double exacto = 1.0;
  static const double empiezaCampo = 0.92;
  static const double palabraExacta = 0.88;
  static const double empiezaPalabra = 0.80;
  static const double contiene = 0.66;
  static const double errata = 0.58; // menos 0.10 por errata extra
  static const double errataPrefijo = 0.46; // menos 0.08 por errata extra

  /// Lo que un acierto por sinónimo conserva del acierto directo.
  ///
  /// El valor está elegido para que un sinónimo EXACTO (0.88 × 0.72 = 0.63)
  /// gane a una errata (0.58) y pierda contra cualquier literal. Es lo que hace
  /// que "birra" saque primero "Cerveza y charla" y no "En la barra", que está
  /// a una letra de "birra" y no tiene nada que ver. Saber que birra es cerveza
  /// es un dato; que barra sea birra es una corazonada.
  static const double factorSinonimo = 0.72;

  /// A partir de este acierto literal ya no se miran sinónimos: ninguno puede
  /// pasar de `1.0 × factorSinonimo`, así que buscarlos sería gastar por nada.
  static const double techoSinonimo = empiezaPalabra;

  /// Por debajo de esto no se considera resultado. Sube el listón por encima de
  /// la peor errata de prefijo con 3 fallos (0.30) para que el ruido no entre.
  static const double minimo = 0.28;
}

/// Puntúa un término suelto contra un campo ya normalizado.
///
/// Devuelve 0 si no hay nada que rascar. `palabras` es el campo ya partido,
/// que viene precalculado en el índice para no partirlo en cada pulsación.
///
/// `erratas: false` se queda sólo con lo literal. Es lo que se usa al probar
/// los SINÓNIMOS: el sinónimo salió del diccionario tal cual, así que buscar
/// además erratas suyas es adivinar sobre lo adivinado —y cuesta una distancia
/// de edición por palabra, por sinónimo y por elemento, que sobre miles es lo
/// único que se nota—.
double puntuaTermino(String q, String campo, List<String> palabras,
    {bool erratas = true}) {
  if (q.isEmpty || campo.isEmpty) return 0;
  if (campo == q) return Puntos.exacto;
  if (campo.startsWith(q)) return Puntos.empiezaCampo;

  var mejor = 0.0;
  for (final w in palabras) {
    if (w == q) return Puntos.palabraExacta;
    if (w.startsWith(q)) mejor = math.max(mejor, Puntos.empiezaPalabra);
  }
  if (mejor > 0) return mejor;

  if (campo.contains(q)) return Puntos.contiene;
  if (!erratas) return 0;

  // A partir de aquí ya es adivinar: erratas.
  final tope = umbralErratas(q.length);
  if (tope == 0) return 0;

  for (final w in palabras) {
    final d = distancia(q, w, tope);
    if (d <= tope) {
      mejor = math.max(mejor, Puntos.errata - 0.10 * (d - 1));
    }
  }
  if (mejor > 0) return mejor;

  // Y el último cartucho: un trozo mal escrito del principio de una palabra.
  for (final w in palabras) {
    if (w.length <= q.length) continue;
    final d = distanciaPrefijo(q, w, tope);
    if (d > 0 && d <= tope) {
      mejor = math.max(mejor, Puntos.errataPrefijo - 0.08 * (d - 1));
    }
  }
  return mejor;
}

// ─────────────────────────────────────────────────────────────────────────────
// 5 · El índice y la búsqueda
// ─────────────────────────────────────────────────────────────────────────────

/// Un campo buscable de un elemento, con el peso que tiene.
///
/// El peso es lo que hace que coincidir con el NOMBRE de una persona valga más
/// que coincidir con su biografía: la misma palabra, distinta importancia.
class Campo {
  const Campo(this.texto, {this.peso = 1.0});
  final String texto;
  final double peso;
}

/// Atajo para el caso normal: una lista de textos, todos con el mismo peso.
List<Campo> campos(Iterable<String?> textos, {double peso = 1.0}) =>
    [for (final t in textos) if (t != null && t.isNotEmpty) Campo(t, peso: peso)];

/// Un resultado, con lo que puntuó. Se ordena por [puntos], de más a menos.
class Resultado<T> {
  const Resultado(this.item, this.puntos);
  final T item;
  final double puntos;
  @override
  String toString() => 'Resultado($item, ${puntos.toStringAsFixed(2)})';
}

class _Doc<T> {
  _Doc(this.item, this.campos, this.pesos, this.palabras);
  final T item;
  final List<String> campos; // ya normalizados
  final List<double> pesos;
  final List<List<String>> palabras;
}

/// La consulta ya masticada: sus términos, y los términos de sus sinónimos ya
/// partidos en palabras.
///
/// Lo de partirlos aquí no es manía: se hace UNA vez por consulta y no una vez
/// por consulta y elemento. Partiendo dentro del bucle, buscar "birra" sobre
/// 1.439 moods partía la misma docena de sinónimos 1.439 veces.
class Consulta {
  Consulta._(this.texto, this.terminos, this.expansiones, this.expansionFrase);

  factory Consulta(String bruta) {
    final n = normaliza(bruta);
    final t = palabrasDe(n);
    return Consulta._(n, t, [for (final x in t) _tokensSinonimos(x)],
        t.length > 1 ? _tokensSinonimos(n) : const <String>[]);
  }

  final String texto;
  final List<String> terminos;

  /// Por cada término, las palabras sueltas de todos sus sinónimos, sin repes.
  final List<List<String>> expansiones;

  /// Lo mismo para la consulta ENTERA, que también puede estar en el
  /// diccionario como expresión ("tomar algo", "conocer gente").
  final List<String> expansionFrase;

  bool get vacia => terminos.isEmpty;
}

List<String> _tokensSinonimos(String termino) {
  final syn = _indiceSinonimos[termino];
  if (syn == null) return const <String>[];
  final out = <String>{};
  for (final s in syn) {
    out.addAll(palabrasDe(s));
  }
  out.remove(termino);
  return out.toList(growable: false);
}

double _puntuaDoc<T>(Consulta c, _Doc<T> d) {
  // Primero, la consulta ENTERA contra el campo: "buen rollo" tiene que poder
  // ganar a la media de "buen" y "rollo" por separado.
  var mejorFrase = 0.0;
  if (c.terminos.length > 1) {
    for (var i = 0; i < d.campos.length; i++) {
      final p = puntuaTermino(c.texto, d.campos[i], d.palabras[i]) * d.pesos[i];
      if (p > mejorFrase) mejorFrase = p;
    }
    // Y la frase entera también puede ser un sinónimo ("tomar algo").
    for (final t in c.expansionFrase) {
      for (var i = 0; i < d.campos.length; i++) {
        final p = puntuaTermino(t, d.campos[i], d.palabras[i], erratas: false) *
            d.pesos[i] *
            Puntos.factorSinonimo;
        if (p > mejorFrase) mejorFrase = p;
      }
    }
  }

  // Y ahora término a término, con Y: si UNO no encuentra nada, no hay
  // resultado. Es lo que impide que "cafe marte" saque todos los cafés.
  var suma = 0.0;
  for (var k = 0; k < c.terminos.length; k++) {
    final q = c.terminos[k];
    var mejor = 0.0;
    for (var i = 0; i < d.campos.length; i++) {
      final p = puntuaTermino(q, d.campos[i], d.palabras[i]) * d.pesos[i];
      if (p > mejor) mejor = p;
    }
    if (mejor < Puntos.techoSinonimo) {
      // Sin un literal fuerte, se prueban los sinónimos, ya rebajados. El corte
      // por `techoSinonimo` no es sólo velocidad: por encima de él el literal
      // gana seguro, y recorrer quince sinónimos para descartarlos es tiempo
      // tirado en cada pulsación.
      for (final t in c.expansiones[k]) {
        for (var i = 0; i < d.campos.length; i++) {
          final p = puntuaTermino(t, d.campos[i], d.palabras[i], erratas: false) *
              d.pesos[i] *
              Puntos.factorSinonimo;
          if (p > mejor) mejor = p;
        }
        if (mejor >= Puntos.techoSinonimo) break;
      }
    }
    if (mejor < Puntos.minimo) return mejorFrase >= Puntos.minimo ? mejorFrase : 0;
    suma += mejor;
  }
  final media = suma / c.terminos.length;
  return math.max(media, mejorFrase);
}

/// Un catálogo preparado para que buscar sobre él sea barato.
///
/// Normaliza y parte los campos UNA vez, al construirlo, no en cada pulsación.
/// Sobre los 1.439 moods eso son 1.439 normalizaciones ahorradas por letra
/// tecleada, que es exactamente la diferencia entre un buscador que responde y
/// uno que se atasca.
class IndiceBusqueda<T> {
  IndiceBusqueda(Iterable<T> items, List<Campo> Function(T) extrae)
      : _docs = [
          for (final it in items)
            () {
              final cs = extrae(it);
              final norm = [for (final c in cs) normaliza(c.texto)];
              return _Doc<T>(
                it,
                norm,
                [for (final c in cs) c.peso],
                [for (final n in norm) palabrasDe(n)],
              );
            }(),
        ];

  final List<_Doc<T>> _docs;

  int get longitud => _docs.length;

  /// Busca y devuelve ORDENADO por puntuación, de más parecido a menos.
  ///
  /// Con la consulta vacía devuelve la lista entera en su orden original: la
  /// hoja de moods se abre enseñando de todo, igual que hacía `buscarEstados`.
  List<Resultado<T>> busca(
    String consulta, {
    int limite = 0,
    bool Function(T)? filtro,
  }) {
    final c = Consulta(consulta);
    if (c.vacia) {
      final todos = <Resultado<T>>[];
      for (final d in _docs) {
        if (filtro != null && !filtro(d.item)) continue;
        todos.add(Resultado(d.item, 0));
        if (limite > 0 && todos.length >= limite) break;
      }
      return todos;
    }
    final out = <Resultado<T>>[];
    for (final d in _docs) {
      if (filtro != null && !filtro(d.item)) continue;
      final p = _puntuaDoc(c, d);
      if (p >= Puntos.minimo) out.add(Resultado(d.item, p));
    }
    _ordena(out);
    return limite > 0 && out.length > limite ? out.sublist(0, limite) : out;
  }

  /// Igual que [busca] pero troceada, para no bloquear la interfaz.
  ///
  /// Cede el hilo cada `lote` elementos. En Flutter web no hay isolates de
  /// verdad (`compute` corre en el mismo hilo), así que la única forma de que
  /// teclear sobre miles de elementos no dé tirones es esta: trabajar a
  /// ratitos. `cancelado` deja abandonar a media búsqueda cuando quien escribe
  /// ya ha pulsado otra tecla —lo normal— y devuelve lista vacía.
  Future<List<Resultado<T>>> buscaAsync(
    String consulta, {
    int limite = 0,
    bool Function(T)? filtro,
    bool Function()? cancelado,
    int lote = 400,
  }) async {
    final c = Consulta(consulta);
    if (c.vacia) return busca(consulta, limite: limite, filtro: filtro);
    final out = <Resultado<T>>[];
    for (var i = 0; i < _docs.length; i++) {
      if (i > 0 && i % lote == 0) {
        await Future<void>.delayed(Duration.zero);
        if (cancelado?.call() ?? false) return const [];
      }
      final d = _docs[i];
      if (filtro != null && !filtro(d.item)) continue;
      final p = _puntuaDoc(c, d);
      if (p >= Puntos.minimo) out.add(Resultado(d.item, p));
    }
    if (cancelado?.call() ?? false) return const [];
    _ordena(out);
    return limite > 0 && out.length > limite ? out.sublist(0, limite) : out;
  }
}

void _ordena<T>(List<Resultado<T>> l) {
  // Estable a propósito: a igualdad de puntos manda el orden del catálogo, que
  // es el que alguien decidió a mano. El `sort` de Dart no garantiza establidad,
  // así que se ordenan las POSICIONES y se desempata por la de origen.
  final idx = <int>[for (var i = 0; i < l.length; i++) i];
  idx.sort((a, b) {
    final c = l[b].puntos.compareTo(l[a].puntos);
    return c != 0 ? c : a.compareTo(b);
  });
  final copia = <Resultado<T>>[for (final i in idx) l[i]];
  l.setAll(0, copia);
}

/// Búsqueda de un solo uso, sin índice: para listas pequeñas que cambian en
/// cada build (los 20 seguidores que hay en pantalla, las personas cerca).
/// Montar un índice para 30 elementos cuesta más de lo que ahorra.
List<Resultado<T>> buscaEn<T>(
  String consulta,
  Iterable<T> items,
  List<Campo> Function(T) extrae, {
  int limite = 0,
}) =>
    IndiceBusqueda<T>(items, extrae).busca(consulta, limite: limite);

/// Sólo los elementos, sin la puntuación. El 90 % de las pantallas quiere esto.
List<T> soloItems<T>(List<Resultado<T>> r) => [for (final x in r) x.item];

// ─────────────────────────────────────────────────────────────────────────────
// 6 · Teclear sin tirones
// ─────────────────────────────────────────────────────────────────────────────

/// Un antirrebote de andar por casa para los `onChanged` del buscador.
///
/// Sin esto, escribir "conciertos" son once búsquedas completas; con 120 ms de
/// espera son una o dos. Se usa junto a `cancelado:` de [IndiceBusqueda.buscaAsync]
/// para que la búsqueda vieja se abandone en cuanto llega una letra nueva.
class AntiRebote {
  AntiRebote({this.espera = const Duration(milliseconds: 120)});
  final Duration espera;
  int _generacion = 0;

  /// Lanza [accion] pasada la espera, salvo que llegue otra llamada antes.
  /// Devuelve una función `cancelado()` lista para pasársela a `buscaAsync`.
  bool Function() pide(void Function() accion) {
    final mia = ++_generacion;
    Future<void>.delayed(espera, () {
      if (mia == _generacion) accion();
    });
    return () => mia != _generacion;
  }

  /// Marca todo lo pendiente como caducado (al cerrar la pantalla).
  void cancela() => _generacion++;
}
