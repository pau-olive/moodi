/// El catálogo GRANDE de música de moodi: cientos de pistas libres servidas por
/// red, con su licencia a cuestas.
///
/// **Qué problema resuelve.** El selector tenía dos sitios de donde sacar
/// canciones y ninguno daba variedad: 46 pistas metidas dentro del paquete
/// (`assets/musica/`, 28 MB de APK) y una búsqueda contra Openverse que
/// devuelve 20 resultados por página como mucho y que indexa **Freesound**, que
/// es un banco de efectos de sonido, no de canciones. Abrías el selector y
/// salían dos pastillas.
///
/// **Cómo está resuelto.** Un fichero JSON generado a mano
/// (`tools/musica-catalogo.py`) con los datos de cada pista, y los mp3 sueltos
/// al lado, servidos desde la landing —que ya es pública, ya va por HTTPS y ya
/// contesta peticiones `Range`, que es lo que hace falta para poder saltar
/// dentro de una canción—. La app se baja el JSON al abrir el selector y los
/// mp3 sólo cuando suenan.
///
/// **Por qué así y no metiendo los mp3 dentro de la app.** Porque cientos de
/// mp3 dentro del paquete son cientos de megas que hay que descargar para
/// instalar moodi, se oigan o no. El JSON son unos pocos cientos de kB y se
/// guarda en el aparato una semana. Al paquete de la app no se le añade ni un
/// fichero.
///
/// **Licencias.** Sólo entra lo que se puede usar en un producto comercial:
/// CC0, dominio público y CC-BY. Ni `nc` (no comercial) ni `nd` (sin obra
/// derivada, y recortar a un minuto y ponerlo sobre una foto lo es) ni `sa`
/// (obligaría a licenciar la historia del usuario igual, y eso no se decide por
/// él). Y por descontado, **nada de música comercial**: ni una canción
/// conocida, ni de artista conocido, ni de sello. Que Instagram lo haga no es
/// un precedente; ellos pagan licencias millonarias.
library;

import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'i18n.dart';
import 'busqueda.dart';
import 'pixabay.dart';
/// De dónde se baja el catálogo. Mismo servidor que la landing pública, así que
/// no hace falta clave ni pasa por el emulador de Firebase.
const kCatalogoMusicaUrl = 'https://bemoodi.com/musica/catalogo.json';

const _kPrefsCatalogo = 'musica_catalogo_v1';
const _kCatalogoVive = Duration(days: 7);

/// Los grupos del selector, en el orden en que salen.
///
/// Son GÉNEROS y no ánimos porque el ánimo sólo lo trae una de las dos fuentes
/// (Incompetech lo publica en su campo `feel`; Internet Archive no lo tiene y
/// deducirlo del título sería inventarlo). El ánimo no se pierde: va en el
/// texto buscable de cada pista, así que escribir "tranquilo" o "alegre" en el
/// buscador encuentra lo que toca.
const kGruposMusica = <String>[
  'chill', 'ambiente', 'piano', 'clasica', 'electronica', 'jazz',
  'rock', 'urbano', 'fiesta', 'cine', 'acustica', 'mundo',
];

/// ── LOS NOMBRES DE LOS CAJONES, EN LOS CINCO IDIOMAS ─────────────────────
/// Eran tres mapas `const` de castellano suelto con una nota de «provisional,
/// los `.arb` los lleva otro». Ya no: las claves viven en los cinco `.arb` y
/// aquí sólo queda la LISTA de identificadores —que es dato, no texto— y la
/// función que traduce cada uno.
///
/// El identificador no se traduce nunca: es lo que viene en el JSON del
/// catálogo y lo que se guarda en la historia. Traducirlo lo rompería el día
/// que alguien abriera la app en otro idioma.

/// Los géneros que SE ENSEÑAN como chips, en su orden.
///
/// No son los doce de [kGruposMusica]: falta **`cine`** a propósito. Ese chip
/// decía casi lo mismo que el momento «De peli» de la fila de arriba, y un
/// filtro que repite la pestaña que tiene encima no filtra nada — sólo hace
/// dudar de si hacen lo mismo. El género sigue existiendo en el catálogo y en
/// el buscador; lo que se quita es el chip.
///
/// Los otros dos que chocaban se han RENOMBRADO en vez de quitarlos, porque sí
/// aportan dentro de su momento: «Chill» pasa a **Lo-fi** (que además es lo que
/// esas pistas son) y «Fiesta» pasa a **Dance**. Así ninguna palabra significa
/// dos cosas distintas en la misma pantalla.
const kGruposMusicaOrden = <String>[
  'chill', 'ambiente', 'piano', 'clasica', 'electronica', 'jazz',
  'rock', 'urbano', 'fiesta', 'acustica', 'mundo',
];

/// El nombre del género, en el idioma de quien mira.
String etiquetaGrupoMusica(AppLocalizations t, String id) => switch (id) {
  'chill' => t.musicGenreLofi,
  'ambiente' => t.musicGenreAmbient,
  'piano' => t.musicGenrePiano,
  'clasica' => t.musicGenreClassical,
  'electronica' => t.musicGenreElectronic,
  'jazz' => t.musicGenreJazz,
  'rock' => t.musicGenreRock,
  'urbano' => t.musicGenreUrban,
  'fiesta' => t.musicGenreDance,
  'cine' => t.musicGenreCinematic,
  'acustica' => t.musicGenreAcoustic,
  'mundo' => t.musicGenreWorld,
  // Un género que traiga el JSON y la app no conozca se enseña por su id antes
  // que desaparecer: el catálogo lo publica un script y puede ir por delante.
  _ => id,
};

/// **El MOMENTO: por lo que la gente busca de verdad.**
///
/// Nadie abre el selector pensando "quiero algo de género Contemporary con
/// ánimo Bouncy": piensa "algo de fiesta", "algo tranquilo", "algo de verano".
/// Ésta es la primera fila de pestañas, y el género pasa a ser el filtro fino
/// de debajo.
///
/// **Ninguno de estos seis se llama como un género, y no es casualidad.** Los
/// momentos son la navegación principal, así que cuando «Fiesta» y «Chill»
/// aparecían a la vez arriba (momento) y abajo (género) se renombraron los de
/// abajo —a Dance y Lo-fi—, y el chip «Cine» se quitó por decir lo mismo que el
/// momento «De peli». Al revés habría sido peor: cambiarle el nombre a la
/// navegación para salvar un filtro.
const kMomentosMusicaOrden = <String>[
  'fiesta', 'chill', 'verano', 'melancolia', 'energia', 'peli',
];

String etiquetaMomentoMusica(AppLocalizations t, String id) => switch (id) {
  'fiesta' => t.musicMomentParty,
  'chill' => t.musicMomentChill,
  'verano' => t.musicMomentSummer,
  'melancolia' => t.musicMomentMelancholy,
  'energia' => t.musicMomentEnergy,
  'peli' => t.musicMomentCinema,
  _ => id,
};

/// Los ánimos que trae el catálogo. No son pestañas: son palabras que el
/// buscador entiende, y se enseñan como atajos debajo del buscador.
const kAnimosMusicaOrden = <String>[
  'tranquilo', 'alegre', 'marchoso', 'intenso', 'oscuro', 'misterioso',
];

String etiquetaAnimoMusica(AppLocalizations t, String id) => switch (id) {
  'tranquilo' => t.musicMoodCalm,
  'alegre' => t.musicMoodHappy,
  'marchoso' => t.musicMoodGroovy,
  'intenso' => t.musicMoodIntense,
  'oscuro' => t.musicMoodDark,
  'misterioso' => t.musicMoodMysterious,
  _ => id,
};

/// El idioma con el que se indexa el catálogo para buscar.
///
/// Se guarda suelto porque el índice se construye en `_asienta`, que corre sin
/// `BuildContext` —también desde el refresco de fondo—. Lo pone el selector al
/// abrirse (`ponIdiomaCatalogoMusica`) y con eso basta: buscar «fête» encuentra
/// las de fiesta en francés, y «jazz» las encuentra en los cinco.
///
/// Si no está puesto, los cajones se indexan por su identificador en vez de por
/// su nombre. Se pierde buscar el género por su nombre traducido, no la
/// búsqueda: el título, el artista y las etiquetas de la pista siguen ahí.
AppLocalizations? _idioma;

void ponIdiomaCatalogoMusica(AppLocalizations t) {
  if (_idioma?.localeName == t.localeName) return;
  _idioma = t;
  // Con el idioma cambiado el índice que hay está escrito en el anterior.
  if (_pistas.isNotEmpty) _asienta(_pistas);
}

String _campoGrupo(String id) => _idioma == null ? id : etiquetaGrupoMusica(_idioma!, id);
String _campoMomento(String id) => _idioma == null ? id : etiquetaMomentoMusica(_idioma!, id);
String _campoAnimo(String id) => _idioma == null ? id : etiquetaAnimoMusica(_idioma!, id);

/// Una pista del catálogo con lo que la licencia obliga a arrastrar.
///
/// No es una clase nueva por gusto: [PixabayTrack] es lo que entienden el
/// editor y el visor, así que lo que viaja por la app sigue siendo eso. Esto es
/// el envoltorio con los datos de licencia que **no** pueden perderse por el
/// camino, porque son la prueba de que la pista se puede usar.
class PistaCatalogo {
  const PistaCatalogo({
    required this.track,
    required this.momento,
    required this.grupo,
    required this.animo,
    required this.licencia,
    required this.licenciaNombre,
    required this.credito,
    required this.origen,
    required this.tags,
  });

  final PixabayTrack track;

  /// Uno de [kMomentosMusicaOrden]. Es lo que manda en el selector.
  final String momento;

  /// Uno de [kGruposMusica].
  final String grupo;

  /// Uno de [kAnimosMusicaOrden], o vacío si la fuente no lo publica.
  final String animo;

  /// Código corto: `CC0`, `PD`, `CC-BY`.
  final String licencia;
  final String licenciaNombre;

  /// El texto de crédito EXACTO que pide la licencia, o vacío si no obliga a
  /// atribuir. En el de Incompetech no se cambia ni una coma: lo dicta su
  /// licencia palabra por palabra.
  final String credito;

  /// Enlace a la ficha original, para poder comprobar la licencia dentro de dos
  /// años.
  final String origen;

  /// Instrumentos, ánimo y descripción, todo junto. Es lo que hace que buscar
  /// "guitarra triste" o "misterioso" encuentre algo.
  final String tags;

  bool get exigeAtribucion => credito.isNotEmpty;

  factory PistaCatalogo.fromJson(Map<String, dynamic> j) => PistaCatalogo(
    track: PixabayTrack(
      id: (j['id'] ?? '') as String,
      titulo: (j['titulo'] ?? '') as String,
      artista: (j['artista'] ?? '') as String,
      previewUrl: (j['url'] ?? '') as String,
      duracion: ((j['dur'] ?? 0) as num).toInt(),
      fuente: 'catalogo',
      estilo: (j['grupo'] ?? '') as String,
    ),
    momento: (j['momento'] ?? '') as String,
    grupo: (j['grupo'] ?? '') as String,
    animo: (j['animo'] ?? '') as String,
    licencia: (j['lic'] ?? '') as String,
    licenciaNombre: (j['licNombre'] ?? '') as String,
    credito: (j['credito'] ?? '') as String,
    origen: (j['origen'] ?? '') as String,
    tags: (j['tags'] ?? '') as String,
  );

  Map<String, dynamic> toJson() => {
    'id': track.id,
    'titulo': track.titulo,
    'artista': track.artista,
    'url': track.previewUrl,
    'dur': track.duracion,
    'momento': momento,
    'grupo': grupo,
    'animo': animo,
    'lic': licencia,
    'licNombre': licenciaNombre,
    'credito': credito,
    'origen': origen,
    'tags': tags,
  };
}

/// El catálogo entero, ya cargado. Vacío mientras no se haya pedido.
List<PistaCatalogo> _pistas = const [];

/// El índice de búsqueda, construido UNA vez sobre el catálogo.
///
/// Se usa el motor compartido de `core/busqueda.dart` —el mismo que los moods y
/// las personas— y no un `contains` a mano: es lo que hace que "guitara" con
/// una sola erre encuentre las de guitarra y que "peli" encuentre las de cine.
IndiceBusqueda<PistaCatalogo>? _indice;

/// La licencia de una pista ya elegida, para poder enseñar el crédito sin tener
/// que arrastrarlo por medio programa.
final Map<String, PistaCatalogo> _porId = {};

PistaCatalogo? fichaDe(String idPista) => _porId[idPista];

/// La ficha a partir de la URL del mp3.
///
/// Hace falta porque una historia publicada **no guarda el id** de la canción:
/// guarda `musicaUrl` y `musicaTitulo` y nada más (ver `data/repo.dart`). Para
/// poder enseñar el crédito completo en el visor —que es lo que cierra la
/// condición de CC-BY— hay que poder volver de la URL a la ficha.
///
/// Devuelve `null` si el catálogo todavía no está cargado o si esa URL no es de
/// aquí (una pista de dentro de la app, o de Openverse). El visor lo tiene en
/// cuenta: sin ficha no ofrece el crédito, en vez de enseñar uno vacío.
PistaCatalogo? fichaPorUrl(String url) {
  if (url.isEmpty) return null;
  for (final p in _pistas) {
    if (p.track.previewUrl == url) return p;
  }
  return null;
}

/// Carga el catálogo si aún no lo está, sin que a quien llama le importe.
/// El visor lo necesita para poder enseñar el crédito de una historia ajena.
Future<void> aseguraCatalogo() async {
  if (_pistas.isEmpty) await catalogoMusica();
}

/// Trae el catálogo: de memoria, del aparato, o de la red.
///
/// No lanza nunca. Si no hay manera de conseguirlo devuelve lista vacía y el
/// selector se queda con las pistas de dentro de la app, que es exactamente
/// para lo que están.
Future<List<PistaCatalogo>> catalogoMusica({bool forzar = false}) async {
  if (_pistas.isNotEmpty && !forzar) return _pistas;

  if (!forzar) {
    final guardado = await _leerGuardado();
    if (guardado != null && guardado.isNotEmpty) {
      _asienta(guardado);
      // Se devuelve lo guardado y se refresca por detrás: abrir el selector no
      // puede depender de que el servidor conteste.
      unawaitedRefresco();
      return _pistas;
    }
  }

  final deRed = await _bajar();
  if (deRed != null && deRed.isNotEmpty) {
    _asienta(deRed);
    await _guardar(deRed);
  }
  return _pistas;
}

/// Refresco de fondo, sin que nadie lo espere.
void unawaitedRefresco() {
  _bajar().then((lista) {
    if (lista == null || lista.isEmpty) return;
    _asienta(lista);
    _guardar(lista);
  }).catchError((_) {});
}

void _asienta(List<PistaCatalogo> lista) {
  _pistas = lista;
  _porId
    ..clear()
    ..addEntries(lista.map((p) => MapEntry(p.track.id, p)));
  _indice = IndiceBusqueda<PistaCatalogo>(lista, (p) => [
    // El título pesa más que el resto: quien escribe "bossa" busca la canción
    // que se llama así antes que las diez que la mencionan de pasada.
    Campo(p.track.titulo, peso: 1.0),
    Campo(p.track.artista, peso: 0.7),
    Campo(_campoGrupo(p.grupo), peso: 0.6),
    Campo(_campoMomento(p.momento), peso: 0.6),
    Campo(_campoAnimo(p.animo), peso: 0.6),
    Campo(p.tags, peso: 0.45),
  ]);
}

Future<List<PistaCatalogo>?> _bajar() async {
  try {
    final r = await http.get(Uri.parse(kCatalogoMusicaUrl)).timeout(const Duration(seconds: 20));
    if (r.statusCode != 200) return null;
    return _parsea(utf8.decode(r.bodyBytes));
  } catch (_) {
    return null;
  }
}

List<PistaCatalogo> _parsea(String crudo) {
  final d = jsonDecode(crudo) as Map<String, dynamic>;
  return ((d['pistas'] as List?) ?? const [])
      .cast<Map<String, dynamic>>()
      .map(PistaCatalogo.fromJson)
      .where((p) => p.track.previewUrl.isNotEmpty && p.track.duracion > 0)
      .toList();
}

Future<void> _guardar(List<PistaCatalogo> lista) async {
  try {
    final p = await SharedPreferences.getInstance();
    await p.setString(_kPrefsCatalogo, jsonEncode({
      'ts': DateTime.now().millisecondsSinceEpoch,
      'pistas': lista.map((x) => x.toJson()).toList(),
    }));
  } catch (_) {
    // Que no quepa en el aparato no es motivo para no enseñar el catálogo.
  }
}

Future<List<PistaCatalogo>?> _leerGuardado() async {
  try {
    final p = await SharedPreferences.getInstance();
    final crudo = p.getString(_kPrefsCatalogo);
    if (crudo == null) return null;
    final d = jsonDecode(crudo) as Map<String, dynamic>;
    final ts = DateTime.fromMillisecondsSinceEpoch((d['ts'] as num).toInt());
    if (DateTime.now().difference(ts) > _kCatalogoVive) return null;
    return (d['pistas'] as List)
        .cast<Map<String, dynamic>>()
        .map(PistaCatalogo.fromJson)
        .toList();
  } catch (_) {
    return null;
  }
}

/// Las pistas de un grupo, o todas si `grupo` es nulo.
List<PistaCatalogo> pistasDelGrupo(String? grupo) =>
    grupo == null ? _pistas : [for (final p in _pistas) if (p.grupo == grupo) p];

/// Las pistas de un momento (fiesta, chill, verano…), o todas si es nulo.
///
/// Se llama así, y no `pistasDelMomento`, porque ese nombre ya lo tenía
/// `core/pixabay.dart` para otra cosa: las incluidas en la app que alimentaban
/// la pestaña "Del momento". Dos cosas distintas con el mismo nombre en dos
/// ficheros que se importan juntos son un error de compilación, no una manía.
List<PistaCatalogo> pistasPorMomento(String? momento) =>
    momento == null ? _pistas : [for (final p in _pistas) if (p.momento == momento) p];

/// Cuántos artistas distintos hay. Es el número que dice si el catálogo tiene
/// variedad de verdad: quinientas pistas de un solo compositor suenan a una
/// sola persona por buenas que sean.
int get artistasEnCatalogo => {for (final p in _pistas) p.track.artista}.length;

/// Busca en el catálogo con el motor compartido. Instantáneo: no hay petición
/// de red, el catálogo ya está en memoria.
Future<List<PistaCatalogo>> buscarEnCatalogo(
  String consulta, {
  String? grupo,
  String? momento,
  int limite = 120,
  bool Function()? cancelado,
}) async {
  final idx = _indice;
  if (idx == null) return const [];
  final r = await idx.buscaAsync(
    consulta,
    limite: limite,
    filtro: (grupo == null && momento == null)
        ? null
        : (p) => (grupo == null || p.grupo == grupo) && (momento == null || p.momento == momento),
    cancelado: cancelado,
  );
  return soloItems(r);
}

/// Cuántas pistas hay cargadas. Sale en el pie del selector: con un catálogo
/// que puede estar vacío por falta de red, decir cuántas hay es más honesto que
/// no decir nada.
int get pistasEnCatalogo => _pistas.length;
