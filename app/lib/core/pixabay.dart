import 'dart:convert';
import 'dart:math';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

/// Música libre de derechos para las historias (S·Música).
///
/// **Dos catálogos y una sola interfaz.** Arriba de todo está Pixabay Music,
/// que es lo que pedía el encargo original; debajo, Openverse (el buscador de
/// obra abierta de WordPress), que indexa audio **CC0** de Freesound y no pide
/// clave ninguna. La pantalla no sabe cuál está usando: llama a
/// [buscarMusica] y le llegan [PixabayTrack].
///
/// **Por qué el respaldo.** Pixabay pide una clave gratuita para su API
/// (pixabay.com/api/docs/) y en este proyecto **no hay ninguna dada de alta
/// todavía**. Antes eso dejaba el buscador muerto: sin clave, cero resultados
/// y un cartel. Ahora, sin clave, se busca en Openverse — que responde con
/// `Access-Control-Allow-Origin: *`, o sea que vale también servido en web— y
/// la pantalla funciona de verdad. En cuanto alguien dé de alta la clave,
/// Pixabay pasa a ser el catálogo principal sin tocar una línea de interfaz:
///
///   flutter build web --dart-define=PIXABAY_API_KEY=tu_clave
const kPixabayApiKey = String.fromEnvironment('PIXABAY_API_KEY');

bool get pixabayConfigurado => kPixabayApiKey.isNotEmpty;

/// Antes esto decidía si la música existía o no. Ya no: siempre hay catálogo
/// (Openverse sin clave y, en el peor de los casos, las pistas de la app).
/// Se deja porque `screens/musica.dart` distingue en un pie de página de qué
/// catálogo viene lo que se está mirando, y eso al usuario le interesa poco
/// pero al que depura, mucho.
bool get musicaDisponible => true;

/// ⚠️ El endpoint de Pixabay. Su documentación pública describe con detalle
/// los buscadores de imágenes (`/api/`) y de vídeo (`/api/videos/`); el de
/// música sigue el mismo patrón de producto pero **no se ha podido verificar
/// en vivo** (la web de Pixabay responde 403 a las peticiones de servidor).
/// Si al dar de alta la clave la ruta resultara ser otra, se cambian sólo
/// `_kEndpointPixabay` y `PixabayTrack._dePixabay`: el resto del flujo
/// (recorte, sticker, adjuntar, reproducir) no depende de esto.
const _kEndpointPixabay = 'https://pixabay.com/api/music/';

/// Openverse: buscador de obra con licencia abierta. Se filtra a `license=cc0`
/// —dominio público: uso comercial y **sin atribución obligatoria**— para que
/// una historia de moodi no arrastre condiciones que el usuario no ha leído.
///
/// ⚠️ **El tope de anónimo es el TAMAÑO DE PÁGINA, no el número de búsquedas.**
/// Esto estuvo mal diagnosticado mucho tiempo —se creía un cupo de 5 por hora—
/// y por eso el buscador no funcionó nunca: se pedía `page_size=30` y Openverse
/// contestaba `401` **siempre, desde la primera petición**. Medido con curl
/// contra la API el 20-ago-2026:
///
///   page_size=5  → 200      page_size=21 → 401
///   page_size=20 → 200      page_size=30 → 401
///
/// O sea que sin credenciales se puede buscar todo lo que se quiera, pero de 20
/// en 20. De ahí [_kOpenversePaginaAnon]: es el máximo que responde en anónimo,
/// no un número elegido a ojo.
///
/// Las dos redes de debajo se quedan igual, porque siguen haciendo falta cuando
/// no hay conexión: los resultados se **guardan en el aparato** durante medio
/// día (`_kPrefsCache`), y cuando ni eso hay se cae a las pistas incluidas en la
/// app con un aviso en pantalla — nunca a una lista vacía y nunca fingiendo que
/// esas son "lo del momento".
///
/// **Con credenciales** el tope de página sube (se comprobó `page_size=30` en
/// 200 con testigo) y el cupo pasa a 100 peticiones por minuto. Cómo darlas de
/// alta, paso a paso, en `docs/openverse.md`. Resumen: `POST` a
/// `https://api.openverse.org/v1/auth_tokens/register/` devuelve el par en el
/// acto, y se pasan al compilar — **nunca se escriben en el repo**:
///
///   flutter build web --dart-define=OPENVERSE_CLIENT_ID=… \
///                     --dart-define=OPENVERSE_CLIENT_SECRET=…
const _kEndpointOpenverse = 'https://api.openverse.org/v1/audio/';
const _kOpenverseId = String.fromEnvironment('OPENVERSE_CLIENT_ID');
const _kOpenverseSecret = String.fromEnvironment('OPENVERSE_CLIENT_SECRET');

/// Máximo de resultados por página **en anónimo**. Pedir 21 o más es un `401`
/// seguro (ver el aviso de arriba), así que esto no es una preferencia: es el
/// límite de la API.
const _kOpenversePaginaAnon = 20;

/// Lo que se pide **con testigo**. Más que el tope de anónimo, pero sin
/// pasarse: el filtro de `.mp3` y de duración mínima se lleva unas pocas de
/// cada página y con 40 sobra para llenar la lista.
const _kOpenversePaginaConTestigo = 40;

/// Una canción del catálogo.
class PixabayTrack {
  const PixabayTrack({
    required this.id,
    required this.titulo,
    required this.artista,
    required this.previewUrl,
    required this.duracion,
    this.portadaUrl = '',
    this.fuente = 'openverse',
    this.estilo = '',
  });

  /// Identificador dentro de su catálogo. Es texto y no número porque
  /// Openverse usa uuid y Pixabay enteros.
  final String id;

  final String titulo;

  /// Quién la firma. En Freesound/Openverse es el nombre de la cuenta que la
  /// subió; en las pistas incluidas en la app, "moodi".
  final String artista;

  /// URL del mp3. Se guarda TAL CUAL en la historia: no hay descarga ni
  /// recodificación, es la misma URL la que suena en el visor.
  ///
  /// Las pistas que viajan dentro de la app llevan el prefijo `asset:` y su
  /// ruta relativa a `assets/` (ver [esAsset]).
  final String previewUrl;

  /// Duración total de la pista, en segundos.
  final int duracion;

  /// Miniatura de portada, si el catálogo da alguna. Casi nunca: el audio de
  /// Freesound no tiene carátula. Cuando falta, la portada se **dibuja** a
  /// partir del identificador (ver `core/sticker_musica.dart`), que da una
  /// imagen estable por canción en vez de un cuadro gris.
  final String portadaUrl;

  /// `pixabay` · `openverse` · `moodi` (las incluidas en la app).
  final String fuente;

  /// Familia de sonido: `chill` · `electronica` · `pop` · `urbano` · `cine` ·
  /// `fiesta`. Sólo lo llevan las pistas incluidas en la app, y sirve para
  /// **repartirlas por pestañas**: sin esto, "Para ti" y "Del momento" serían
  /// la misma lista barajada dos veces.
  ///
  /// El catálogo de red no lo trae —ni Openverse ni Pixabay etiquetan por
  /// género de forma fiable— y ahí se queda vacío, que es lo honesto.
  final String estilo;

  /// Las pistas que viajan dentro del paquete de la app. Hay que reproducirlas
  /// con `AssetSource` y no con `UrlSource`, y por eso se marcan en la propia
  /// URL: el visor de historias recibe una cadena y nada más, así que la pista
  /// de qué es tiene que ir dentro de la cadena.
  bool get esAsset => previewUrl.startsWith('asset:');

  /// La ruta que espera `AssetSource` (relativa a `assets/`).
  String get rutaAsset => previewUrl.substring('asset:'.length);

  Map<String, dynamic> toJson() => {
    'id': id,
    'titulo': titulo,
    'artista': artista,
    'url': previewUrl,
    'dur': duracion,
    'portada': portadaUrl,
    'fuente': fuente,
    'estilo': estilo,
  };

  factory PixabayTrack.fromJson(Map<String, dynamic> j) => PixabayTrack(
    id: (j['id'] ?? '') as String,
    titulo: (j['titulo'] ?? '') as String,
    artista: (j['artista'] ?? '') as String,
    previewUrl: (j['url'] ?? '') as String,
    duracion: ((j['dur'] ?? 0) as num).toInt(),
    portadaUrl: (j['portada'] ?? '') as String,
    fuente: (j['fuente'] ?? 'openverse') as String,
    estilo: (j['estilo'] ?? '') as String,
  );

  factory PixabayTrack._dePixabay(Map<String, dynamic> j) => PixabayTrack(
    id: '${j['id']}',
    titulo: _limpiarTitulo((j['name'] ?? j['tags'] ?? 'Pixabay') as String),
    artista: (j['user'] ?? 'Pixabay') as String,
    previewUrl: (j['audio'] ?? j['previewURL'] ?? j['audio_url'] ?? '') as String,
    duracion: ((j['duration'] ?? 0) as num).toInt(),
    portadaUrl: (j['userImageURL'] ?? '') as String,
    fuente: 'pixabay',
  );

  factory PixabayTrack._deOpenverse(Map<String, dynamic> j) => PixabayTrack(
    id: '${j['id']}',
    titulo: _limpiarTitulo((j['title'] ?? '') as String),
    artista: (j['creator'] ?? '') as String,
    // Openverse da la duración en milisegundos.
    previewUrl: (j['url'] ?? '') as String,
    duracion: (((j['duration'] ?? 0) as num) / 1000).round(),
    portadaUrl: (j['thumbnail'] ?? '') as String,
    fuente: 'openverse',
  );
}

/// Los títulos de Freesound vienen a menudo con la extensión del fichero
/// original pegada ("Chill Lofi Melody Loop 95 BPM.wav") y con la coletilla
/// entre corchetes del remezclador. Se limpian aquí y no en la pantalla porque
/// es un defecto del catálogo, no de cómo se pinta.
String _limpiarTitulo(String s) {
  var t = s.trim().replaceAll(RegExp(r'\.(wav|mp3|aiff?|flac|ogg)$', caseSensitive: false), '');
  t = t.replaceAll(RegExp(r'\[[^\]]*\]'), ' ').replaceAll(RegExp(r'\s+'), ' ').trim();
  return t.isEmpty ? s.trim() : t;
}

class PixabayError implements Exception {
  const PixabayError(this.mensaje);
  final String mensaje;
  @override
  String toString() => mensaje;
}

/// Busca canciones por texto. Consulta vacía ⇒ lista vacía (no es un error:
/// la pantalla ya enseña las recomendadas cuando no se ha escrito nada).
Future<List<PixabayTrack>> buscarMusica(String query) async {
  final q = query.trim();
  if (q.isEmpty) return const [];
  if (pixabayConfigurado) {
    try {
      return await _buscarPixabay(q);
    } catch (e) {
      // Con clave dada de alta pero endpoint equivocado (ver el aviso de
      // arriba) el buscador seguiría funcionando por Openverse en vez de
      // quedarse en blanco. Es un respaldo, no un disimulo: la pantalla marca
      // de qué catálogo viene cada lista.
      return _buscarOpenverse(q);
    }
  }
  return _buscarOpenverse(q);
}

/// Nombre viejo de [buscarMusica]. Se conserva porque el flujo de subida del
/// perfil ya lo llamaba así.
Future<List<PixabayTrack>> buscarMusicaPixabay(String query) => buscarMusica(query);

Future<List<PixabayTrack>> _buscarPixabay(String q) async {
  final uri = Uri.parse(_kEndpointPixabay).replace(queryParameters: {
    'key': kPixabayApiKey,
    'q': q,
    'safesearch': 'true',
  });
  final r = await http.get(uri).timeout(const Duration(seconds: 12));
  if (r.statusCode != 200) throw PixabayError('Pixabay devolvió ${r.statusCode}.');
  final d = jsonDecode(r.body) as Map<String, dynamic>;
  final hits = (d['hits'] as List?) ?? const [];
  return hits
      .cast<Map<String, dynamic>>()
      .map(PixabayTrack._dePixabay)
      .where((t) => t.previewUrl.isNotEmpty)
      .toList();
}

/// El testigo de Openverse, si hay credenciales de compilación. Se pide una
/// vez y se guarda mientras dure la sesión: el testigo vale un día entero y
/// pedir uno nuevo en cada búsqueda gastaría el cupo que se intenta ahorrar.
String? _testigoOpenverse;

Future<Map<String, String>> _cabecerasOpenverse() async {
  if (_kOpenverseId.isEmpty || _kOpenverseSecret.isEmpty) return const {};
  if (_testigoOpenverse != null) return {'Authorization': 'Bearer $_testigoOpenverse'};
  try {
    final r = await http.post(
      Uri.parse('https://api.openverse.org/v1/auth_tokens/token/'),
      body: {
        'client_id': _kOpenverseId,
        'client_secret': _kOpenverseSecret,
        'grant_type': 'client_credentials',
      },
    ).timeout(const Duration(seconds: 10));
    if (r.statusCode == 200) {
      _testigoOpenverse = (jsonDecode(r.body) as Map<String, dynamic>)['access_token'] as String?;
    }
  } catch (_) {
    // Sin testigo se sigue como anónimo: menos cupo, pero funciona.
  }
  return _testigoOpenverse == null ? const {} : {'Authorization': 'Bearer $_testigoOpenverse'};
}

Future<http.Response> _pedirOpenverse(String q, int cuantas, Map<String, String> cabeceras) {
  final uri = Uri.parse(_kEndpointOpenverse).replace(queryParameters: {
    'license': 'cc0',
    'q': q,
    'page_size': '$cuantas',
  });
  return http.get(uri, headers: cabeceras).timeout(const Duration(seconds: 15));
}

Future<List<PixabayTrack>> _buscarOpenverse(String q, {int? cuantas}) async {
  final cabeceras = await _cabecerasOpenverse();
  final conTestigo = cabeceras.isNotEmpty;
  final tope = conTestigo ? _kOpenversePaginaConTestigo : _kOpenversePaginaAnon;
  // El tope MANDA sobre lo que pida quien llama: pasarse es un 401 garantizado
  // y con él se cae toda la búsqueda, no sólo las últimas canciones.
  final pedidas = (cuantas ?? tope).clamp(1, tope);

  var r = await _pedirOpenverse(q, pedidas, cabeceras);

  // Un 401 con testigo no es "no tienes permiso", es casi siempre el testigo
  // caducado (dura 12 h) o revocado. Se tira y se reintenta como anónimo con el
  // tamaño que sabemos que responde: mejor 20 canciones que ninguna.
  if ((r.statusCode == 401 || r.statusCode == 403) &&
      (conTestigo || pedidas > _kOpenversePaginaAnon)) {
    _testigoOpenverse = null;
    r = await _pedirOpenverse(q, _kOpenversePaginaAnon, const {});
  }

  if (r.statusCode != 200) throw PixabayError('Openverse devolvió ${r.statusCode}.');
  final d = jsonDecode(r.body) as Map<String, dynamic>;
  final res = (d['results'] as List?) ?? const [];
  return res
      .cast<Map<String, dynamic>>()
      .map(PixabayTrack._deOpenverse)
      // Sin mp3 no hay nada que sonar, y por debajo de 5 s no es una canción
      // sino un efecto de sonido: el catálogo de Freesound tiene de todo.
      .where((t) => t.previewUrl.toLowerCase().contains('.mp3') && t.duracion >= 5)
      .toList();
}

/// Semillas de las pestañas. No son "algoritmo": son listas de géneros con las
/// que se pide al catálogo, barajadas. Se dice tal cual en el resumen del
/// trabajo para no vender recomendación personalizada donde no la hay.
const _semillasParaTi = [
  'chill lofi loop',
  'acoustic guitar loop',
  'ambient piano',
  'summer ukulele',
  'soft jazz loop',
  'dreamy synth pad',
];

const _semillasDelMomento = [
  'electro pop loop',
  'hip hop beat',
  'upbeat dance loop',
  'trap beat loop',
  'house groove loop',
  'cinematic epic',
];

/// "Para ti": una semilla al azar del bloque tranquilo. Al azar de verdad —no
/// hay perfil de escucha en moodi y fingirlo sería mentir—, pero estable
/// dentro de la misma apertura del panel porque la pantalla guarda el
/// resultado.
Future<List<PixabayTrack>> musicaParaTi() => _porSemilla(_semillasParaTi);

/// "Del momento": el bloque de géneros movidos. Ni Openverse ni el buscador de
/// Pixabay exponen "lo más escuchado", así que esto **no** es un ranking; es
/// una selección de lo que suena en historias, y se dice así en el pie.
Future<List<PixabayTrack>> musicaDelMomento() => _porSemilla(_semillasDelMomento);

Future<List<PixabayTrack>> _porSemilla(List<String> semillas) async {
  final r = Random();
  final q = semillas[r.nextInt(semillas.length)];
  final lista = await buscarMusica(q);
  lista.shuffle(r);
  return lista;
}

// ── Reparto de las pistas incluidas por pestaña ─────────────────────────────

/// Las incluidas de estos estilos, barajadas.
List<PixabayTrack> pistasMoodiDe(List<String> estilos, {int? semilla}) {
  final lista = kPistasMoodi.where((t) => estilos.contains(t.estilo)).toList();
  lista.shuffle(semilla == null ? Random() : Random(semilla));
  return lista;
}

/// Lo tranquilo, para "Para ti": chill, pop e indie.
///
/// **No es recomendación personalizada y no se vende como tal.** moodi no
/// guarda qué escuchas, así que no hay perfil del que tirar. Lo que hay es un
/// criterio dicho en voz alta: en "Para ti" va lo que acompaña una foto sin
/// taparla, y en "Del momento" lo que la anima.
List<PixabayTrack> get pistasParaTi => pistasMoodiDe(const ['chill', 'pop']);

/// Lo movido, para "Del momento": electrónica, urbano, fiesta y cine.
List<PixabayTrack> get pistasDelMomento =>
    pistasMoodiDe(const ['electronica', 'urbano', 'fiesta', 'cine']);

// ── Red de seguridad del catálogo ───────────────────────────────────────────

const _kPrefsCache = 'musica_cache_';
const _kCacheVive = Duration(hours: 12);

/// Lo que pide de verdad la pantalla: una lista de canciones para una pestaña,
/// con su procedencia, sin que le pueda explotar en la cara.
///
/// `deCache` y `deRespaldo` no son adorno: la pestaña "Del momento" enseñando
/// las cinco pistas de la app **sin decirlo** sería una mentira pequeña pero
/// mentira. Con esto la pantalla puede poner el pie que corresponde.
class ListaMusica {
  const ListaMusica(this.canciones, {this.deCache = false, this.deRespaldo = false});

  final List<PixabayTrack> canciones;
  final bool deCache, deRespaldo;
}

/// Trae la lista de una pestaña con las dos redes puestas: caché del aparato y,
/// por debajo, las pistas incluidas.
Future<ListaMusica> listaDePestana(
  String clave,
  Future<List<PixabayTrack>> Function() traer, {
  List<PixabayTrack>? respaldo,
}) async {
  try {
    final lista = await traer();
    if (lista.isNotEmpty) {
      await _guardarCache(clave, lista);
      return ListaMusica(lista);
    }
  } catch (e) {
    // A propósito no se relanza: quedarse sin catálogo no puede dejar la
    // pantalla en blanco.
  }
  final cache = await _leerCache(clave);
  if (cache != null && cache.isNotEmpty) return ListaMusica(cache, deCache: true);
  // El respaldo de cada pestaña son las incluidas **de su estilo**, no el
  // catálogo entero: si "Para ti" y "Del momento" cayeran a la misma lista, el
  // aviso de "esto es lo que llevo dentro" sería verdad pero las dos pestañas
  // enseñarían lo mismo y parecería que no hacen nada.
  return ListaMusica(respaldo ?? kPistasMoodi, deRespaldo: true);
}

Future<void> _guardarCache(String clave, List<PixabayTrack> lista) async {
  try {
    final p = await SharedPreferences.getInstance();
    await p.setString('$_kPrefsCache$clave', jsonEncode({
      'ts': DateTime.now().millisecondsSinceEpoch,
      'items': lista.take(30).map((t) => t.toJson()).toList(),
    }));
  } catch (_) {
    // Que no se pueda guardar la caché no es motivo para no enseñar la lista.
  }
}

Future<List<PixabayTrack>?> _leerCache(String clave) async {
  try {
    final p = await SharedPreferences.getInstance();
    final crudo = p.getString('$_kPrefsCache$clave');
    if (crudo == null) return null;
    final d = jsonDecode(crudo) as Map<String, dynamic>;
    final ts = DateTime.fromMillisecondsSinceEpoch((d['ts'] as num).toInt());
    if (DateTime.now().difference(ts) > _kCacheVive) return null;
    return (d['items'] as List)
        .cast<Map<String, dynamic>>()
        .map(PixabayTrack.fromJson)
        .toList();
  } catch (_) {
    return null;
  }
}

// ── Pistas que viajan dentro de la app ──────────────────────────────────────

/// Las canciones incluidas en el paquete (`assets/musica/`).
///
/// Existen por dos motivos. Uno: **la canción predeterminada**. Una historia
/// sin música elegida sale igualmente con música, una de estas al azar, y por
/// eso son varias — con una sola, moodi sonaría siempre igual. Dos: son la red
/// de seguridad del catálogo. Si el buscador no responde (sin red, sin clave,
/// Openverse caído), la pestaña "De moodi" sigue teniendo canciones de verdad.
///
/// Todas son **CC0** (dominio público): uso comercial permitido y **sin
/// atribución obligatoria**. Procedencia y licencia, pista a pista, en
/// `assets/musica/README.md`.
/// Las canciones incluidas en el paquete (`assets/musica/`).
///
/// **Son 46 y no cinco.** Empezaron siendo cinco, como red de seguridad por si
/// el buscador de red no respondía, y eso es exactamente lo que se veía: el
/// dueño abría el selector y le salían dos pastillas. Cuando el catálogo en
/// línea no contesta —sin conexión, o Openverse caído— estas pistas **son** el
/// catálogo, no un respaldo, así que tienen que dar para elegir.
///
/// Existen por dos motivos. Eran tres: el primero era **la canción
/// predeterminada**, la que llevaba una historia cuando no se elegía ninguna.
/// Ya no hay tal cosa —una historia sin música elegida sale sin música— y con
/// ella se fue `pistaPorDefecto()`. Quedan:
///
///  1. **El catálogo cuando no hay red.** Sin conexión —o con Openverse caído—
///     esto es lo único que suena.
///  2. **El reparto por pestañas.** Cada una lleva su `estilo`, y de ahí salen
///     "Para ti" (lo tranquilo) y "Del momento" (lo movido) sin inventarse un
///     algoritmo de recomendación que no existe.
///
/// Todas son **CC0 1.0** (dominio público): uso comercial permitido y **sin
/// atribución obligatoria**. Procedencia y licencia, pista a pista, en
/// `assets/musica/README.md`. El script que las trae, en
/// `tools/musica-assets.py`.
const kPistasMoodi = <PixabayTrack>[
  PixabayTrack(
    id: 'moodi-lofi-melody',
    titulo: 'Chill Lofi Melody',
    artista: 'holizna',
    previewUrl: 'asset:musica/moodi-lofi-melody.mp3',
    duracion: 40,
    fuente: 'moodi',
    estilo: 'chill',
  ),
  PixabayTrack(
    id: 'moodi-lofi-organo',
    titulo: 'Lofi Jazz Organ',
    artista: 'holizna',
    previewUrl: 'asset:musica/moodi-lofi-organo.mp3',
    duracion: 40,
    fuente: 'moodi',
    estilo: 'chill',
  ),
  PixabayTrack(
    id: 'moodi-guitarra-lofi',
    titulo: 'Lofi Guitar',
    artista: 'holizna',
    previewUrl: 'asset:musica/moodi-guitarra-lofi.mp3',
    duracion: 38,
    fuente: 'moodi',
    estilo: 'chill',
  ),
  PixabayTrack(
    id: 'moodi-piano-ambiente',
    titulo: 'Jazzy Ambient Piano',
    artista: 'Erokia',
    previewUrl: 'asset:musica/moodi-piano-ambiente.mp3',
    duracion: 43,
    fuente: 'moodi',
    estilo: 'chill',
  ),
  PixabayTrack(
    id: 'moodi-lofi-space-electric',
    titulo: 'Space Electric Guitar',
    artista: 'f-r-a-g-i-l-e',
    previewUrl: 'asset:musica/moodi-lofi-space-electric.mp3',
    duracion: 43,
    fuente: 'moodi',
    estilo: 'chill',
  ),
  PixabayTrack(
    id: 'moodi-piano-ambient-piano',
    titulo: 'Ambient Piano',
    artista: 'deleted_user_11009121',
    previewUrl: 'asset:musica/moodi-piano-ambient-piano.mp3',
    duracion: 11,
    fuente: 'moodi',
    estilo: 'chill',
  ),
  PixabayTrack(
    id: 'moodi-ambiente-synth-lead',
    titulo: 'Synth Lead',
    artista: 'EX-AN',
    previewUrl: 'asset:musica/moodi-ambiente-synth-lead.mp3',
    duracion: 20,
    fuente: 'moodi',
    estilo: 'chill',
  ),
  PixabayTrack(
    id: 'moodi-ambiente-atmosphere-trance',
    titulo: 'Atmosphere Trance',
    artista: 'Johnnie_Holiday',
    previewUrl: 'asset:musica/moodi-ambiente-atmosphere-trance.mp3',
    duracion: 35,
    fuente: 'moodi',
    estilo: 'chill',
  ),
  PixabayTrack(
    id: 'moodi-electro-pop',
    titulo: 'Electro Pop',
    artista: 'frankum',
    previewUrl: 'asset:musica/moodi-electro-pop.mp3',
    duracion: 23,
    fuente: 'moodi',
    estilo: 'electronica',
  ),
  PixabayTrack(
    id: 'moodi-house-electro-base',
    titulo: 'Electro Base',
    artista: 'frankum',
    previewUrl: 'asset:musica/moodi-house-electro-base.mp3',
    duracion: 32,
    fuente: 'moodi',
    estilo: 'electronica',
  ),
  PixabayTrack(
    id: 'moodi-house-electrohouse-cheesy',
    titulo: 'ElectroHouse Cheesy',
    artista: 'RutgerMuller',
    previewUrl: 'asset:musica/moodi-house-electrohouse-cheesy.mp3',
    duracion: 61,
    fuente: 'moodi',
    estilo: 'electronica',
  ),
  PixabayTrack(
    id: 'moodi-house-deep-chords',
    titulo: 'Deep Chords',
    artista: 'LogicMoon',
    previewUrl: 'asset:musica/moodi-house-deep-chords.mp3',
    duracion: 16,
    fuente: 'moodi',
    estilo: 'electronica',
  ),
  PixabayTrack(
    id: 'moodi-house-find-me',
    titulo: 'Find Me In The Sky',
    artista: 'Stereo Surgeon',
    previewUrl: 'asset:musica/moodi-house-find-me.mp3',
    duracion: 20,
    fuente: 'moodi',
    estilo: 'electronica',
  ),
  PixabayTrack(
    id: 'moodi-house-house-bassline',
    titulo: 'House Bassline',
    artista: 'Teacoma',
    previewUrl: 'asset:musica/moodi-house-house-bassline.mp3',
    duracion: 15,
    fuente: 'moodi',
    estilo: 'electronica',
  ),
  PixabayTrack(
    id: 'moodi-house-modern-day',
    titulo: 'Modern Day House',
    artista: 'jlitt77',
    previewUrl: 'asset:musica/moodi-house-modern-day.mp3',
    duracion: 30,
    fuente: 'moodi',
    estilo: 'electronica',
  ),
  PixabayTrack(
    id: 'moodi-techno-dub-techno',
    titulo: 'Dub Techno',
    artista: 'The-Sacha-Rush',
    previewUrl: 'asset:musica/moodi-techno-dub-techno.mp3',
    duracion: 11,
    fuente: 'moodi',
    estilo: 'electronica',
  ),
  PixabayTrack(
    id: 'moodi-techno-techno',
    titulo: 'Techno Loop',
    artista: 'mariakova',
    previewUrl: 'asset:musica/moodi-techno-techno.mp3',
    duracion: 10,
    fuente: 'moodi',
    estilo: 'electronica',
  ),
  PixabayTrack(
    id: 'moodi-techno-brutal-dell',
    titulo: 'Brutal Dell Hard Techno',
    artista: 'gis_sweden',
    previewUrl: 'asset:musica/moodi-techno-brutal-dell.mp3',
    duracion: 21,
    fuente: 'moodi',
    estilo: 'electronica',
  ),
  PixabayTrack(
    id: 'moodi-techno-happy-techno',
    titulo: 'Happy Techno',
    artista: 'szegvari',
    previewUrl: 'asset:musica/moodi-techno-happy-techno.mp3',
    duracion: 15,
    fuente: 'moodi',
    estilo: 'electronica',
  ),
  PixabayTrack(
    id: 'moodi-synth-synthwave',
    titulo: 'Synthwave',
    artista: 'Wax_vibe',
    previewUrl: 'asset:musica/moodi-synth-synthwave.mp3',
    duracion: 45,
    fuente: 'moodi',
    estilo: 'electronica',
  ),
  PixabayTrack(
    id: 'moodi-synth-analog-bass',
    titulo: 'Analog Bass Melody',
    artista: 'Johnnie_Holiday',
    previewUrl: 'asset:musica/moodi-synth-analog-bass.mp3',
    duracion: 16,
    fuente: 'moodi',
    estilo: 'electronica',
  ),
  PixabayTrack(
    id: 'moodi-guitarra-lofi-acoustic',
    titulo: 'LoFi Acoustic Guitar',
    artista: 'Dpath',
    previewUrl: 'asset:musica/moodi-guitarra-lofi-acoustic.mp3',
    duracion: 10,
    fuente: 'moodi',
    estilo: 'pop',
  ),
  PixabayTrack(
    id: 'moodi-pop-dream-pop',
    titulo: 'Dream Pop SoulGaze',
    artista: 'Dpath',
    previewUrl: 'asset:musica/moodi-pop-dream-pop.mp3',
    duracion: 17,
    fuente: 'moodi',
    estilo: 'pop',
  ),
  PixabayTrack(
    id: 'moodi-pop-carnivals-tuned',
    titulo: 'Carnivals Barbershop',
    artista: 'espae',
    previewUrl: 'asset:musica/moodi-pop-carnivals-tuned.mp3',
    duracion: 54,
    fuente: 'moodi',
    estilo: 'pop',
  ),
  PixabayTrack(
    id: 'moodi-indie-mx-guitar',
    titulo: 'MX Guitar',
    artista: 'GrowingUp',
    previewUrl: 'asset:musica/moodi-indie-mx-guitar.mp3',
    duracion: 16,
    fuente: 'moodi',
    estilo: 'pop',
  ),
  PixabayTrack(
    id: 'moodi-indie-vocalchior-guitar',
    titulo: 'Vocal Choir Guitar',
    artista: 'GrowingUp',
    previewUrl: 'asset:musica/moodi-indie-vocalchior-guitar.mp3',
    duracion: 16,
    fuente: 'moodi',
    estilo: 'pop',
  ),
  PixabayTrack(
    id: 'moodi-hiphop-hip-hop',
    titulo: 'Hip Hop Beats',
    artista: 'finetune_music_studios',
    previewUrl: 'asset:musica/moodi-hiphop-hip-hop.mp3',
    duracion: 54,
    fuente: 'moodi',
    estilo: 'urbano',
  ),
  PixabayTrack(
    id: 'moodi-hiphop-nigh-detroit',
    titulo: 'Nigh in Detroit 2',
    artista: 'knarmahfox',
    previewUrl: 'asset:musica/moodi-hiphop-nigh-detroit.mp3',
    duracion: 17,
    fuente: 'moodi',
    estilo: 'urbano',
  ),
  PixabayTrack(
    id: 'moodi-trap-simple-trap',
    titulo: 'Simple Trap',
    artista: 'nesmartu',
    previewUrl: 'asset:musica/moodi-trap-simple-trap.mp3',
    duracion: 46,
    fuente: 'moodi',
    estilo: 'urbano',
  ),
  PixabayTrack(
    id: 'moodi-trap-return-hip',
    titulo: 'The Return',
    artista: 'PaynesBeats',
    previewUrl: 'asset:musica/moodi-trap-return-hip.mp3',
    duracion: 13,
    fuente: 'moodi',
    estilo: 'urbano',
  ),
  PixabayTrack(
    id: 'moodi-trap-hip-hop',
    titulo: 'Hip-Hop Beat 7',
    artista: 'Cloud-10',
    previewUrl: 'asset:musica/moodi-trap-hip-hop.mp3',
    duracion: 15,
    fuente: 'moodi',
    estilo: 'urbano',
  ),
  PixabayTrack(
    id: 'moodi-trap-vintage-trap',
    titulo: 'Vintage Trap Beat',
    artista: 'Teacoma',
    previewUrl: 'asset:musica/moodi-trap-vintage-trap.mp3',
    duracion: 23,
    fuente: 'moodi',
    estilo: 'urbano',
  ),
  PixabayTrack(
    id: 'moodi-trap-trap-melody',
    titulo: 'Trap Melody',
    artista: 'FreeSampleMelodies',
    previewUrl: 'asset:musica/moodi-trap-trap-melody.mp3',
    duracion: 14,
    fuente: 'moodi',
    estilo: 'urbano',
  ),
  PixabayTrack(
    id: 'moodi-cine-epic-end',
    titulo: 'Epic End',
    artista: 'DneproMan',
    previewUrl: 'asset:musica/moodi-cine-epic-end.mp3',
    duracion: 12,
    fuente: 'moodi',
    estilo: 'cine',
  ),
  PixabayTrack(
    id: 'moodi-cine-epic-intro',
    titulo: 'Epic Intro',
    artista: 'MichaelMalong',
    previewUrl: 'asset:musica/moodi-cine-epic-intro.mp3',
    duracion: 16,
    fuente: 'moodi',
    estilo: 'cine',
  ),
  PixabayTrack(
    id: 'moodi-cine-orchestral-score',
    titulo: 'Orchestral Score',
    artista: 'WelvynZPorterSamples',
    previewUrl: 'asset:musica/moodi-cine-orchestral-score.mp3',
    duracion: 45,
    fuente: 'moodi',
    estilo: 'cine',
  ),
  PixabayTrack(
    id: 'moodi-orquesta-orchestral-1of5',
    titulo: 'Orchestral 1',
    artista: 'Quilt',
    previewUrl: 'asset:musica/moodi-orquesta-orchestral-1of5.mp3',
    duracion: 32,
    fuente: 'moodi',
    estilo: 'cine',
  ),
  PixabayTrack(
    id: 'moodi-orquesta-orchestral-5of5',
    titulo: 'Orchestral 5',
    artista: 'Quilt',
    previewUrl: 'asset:musica/moodi-orquesta-orchestral-5of5.mp3',
    duracion: 19,
    fuente: 'moodi',
    estilo: 'cine',
  ),
  PixabayTrack(
    id: 'moodi-epico-oni-battoman',
    titulo: 'Oni Battoman',
    artista: 'Kojiro.Miura',
    previewUrl: 'asset:musica/moodi-epico-oni-battoman.mp3',
    duracion: 21,
    fuente: 'moodi',
    estilo: 'cine',
  ),
  PixabayTrack(
    id: 'moodi-disco-disco-funk',
    titulo: 'Disco Funk Remix 2',
    artista: 'josefpres',
    previewUrl: 'asset:musica/moodi-disco-disco-funk.mp3',
    duracion: 32,
    fuente: 'moodi',
    estilo: 'fiesta',
  ),
  PixabayTrack(
    id: 'moodi-disco-disco-funk-2',
    titulo: 'Disco Funk Simple Mix',
    artista: 'josefpres',
    previewUrl: 'asset:musica/moodi-disco-disco-funk-2.mp3',
    duracion: 32,
    fuente: 'moodi',
    estilo: 'fiesta',
  ),
  PixabayTrack(
    id: 'moodi-disco-disco-funk-3',
    titulo: 'Disco Funk Remix 3',
    artista: 'josefpres',
    previewUrl: 'asset:musica/moodi-disco-disco-funk-3.mp3',
    duracion: 32,
    fuente: 'moodi',
    estilo: 'fiesta',
  ),
  PixabayTrack(
    id: 'moodi-funk-bar-sparse',
    titulo: 'Sparse Rhythm Guitar',
    artista: 'CrashBulb',
    previewUrl: 'asset:musica/moodi-funk-bar-sparse.mp3',
    duracion: 11,
    fuente: 'moodi',
    estilo: 'fiesta',
  ),
  PixabayTrack(
    id: 'moodi-fiesta-upbeat',
    titulo: 'Upbeat Loop',
    artista: 'mistermender',
    previewUrl: 'asset:musica/moodi-fiesta-upbeat.mp3',
    duracion: 58,
    fuente: 'moodi',
    estilo: 'fiesta',
  ),
  PixabayTrack(
    id: 'moodi-fiesta-pixel',
    titulo: 'Pixel Song #10',
    artista: 'hmmm101',
    previewUrl: 'asset:musica/moodi-fiesta-pixel.mp3',
    duracion: 35,
    fuente: 'moodi',
    estilo: 'fiesta',
  ),
  PixabayTrack(
    id: 'moodi-club-dance-lofi',
    titulo: 'Dance Lofi Minimal Techno',
    artista: 'szegvari',
    previewUrl: 'asset:musica/moodi-club-dance-lofi.mp3',
    duracion: 30,
    fuente: 'moodi',
    estilo: 'fiesta',
  ),
];


// Aquí vivía `pistaPorDefecto()`, que devolvía una de las incluidas al azar
// para que una historia sin música elegida saliera igualmente con música. Se
// ha quitado con la función que la llamaba: ahora una historia sin música
// elegida sale SIN MÚSICA. Ver el motivo en `screens/editor_historia.dart`,
// en `initState`.

// ── Canciones guardadas ─────────────────────────────────────────────────────

const _kPrefsGuardadas = 'musica_guardadas';

/// Las canciones que el usuario ha marcado con el marcador. Alimentan la
/// pestaña "Guardadas".
///
/// Viven en `shared_preferences` y no en Firestore a propósito: es una
/// comodidad del aparato ("esta me la guardo para la próxima historia"), no un
/// dato del perfil que nadie más deba ver. Si algún día se quiere que viajen
/// entre teléfonos, el sitio es `usuarios/{uid}`, no aquí.
Future<List<PixabayTrack>> musicaGuardada() async {
  final p = await SharedPreferences.getInstance();
  final crudo = p.getStringList(_kPrefsGuardadas) ?? const [];
  final out = <PixabayTrack>[];
  for (final s in crudo) {
    try {
      out.add(PixabayTrack.fromJson(jsonDecode(s) as Map<String, dynamic>));
    } catch (_) {
      // Un apunte corrupto no puede vaciar la lista entera.
    }
  }
  return out;
}

/// Guarda o desguarda. Devuelve `true` si ha quedado guardada.
Future<bool> alternarMusicaGuardada(PixabayTrack t) async {
  final p = await SharedPreferences.getInstance();
  final lista = await musicaGuardada();
  final ya = lista.any((x) => x.id == t.id);
  final nueva = ya ? lista.where((x) => x.id != t.id).toList() : [t, ...lista];
  await p.setStringList(_kPrefsGuardadas, nueva.map((x) => jsonEncode(x.toJson())).toList());
  return !ya;
}

// ── Reglas del fragmento ────────────────────────────────────────────────────

/// Tope del fragmento que se adjunta a una historia: 30 s, el máximo que pide
/// el encargo. El mínimo lo pone la interfaz (`screens/musica.dart`).
const kMusicaFragmentoMax = 30;
const kMusicaFragmentoMin = 5;
const kMusicaFragmentoPorDefecto = 20;

/// Las duraciones que ofrece el botón redondo del editor de sticker. No es un
/// deslizador: en Instagram son unos pocos valores y girar entre ellos con un
/// toque es más rápido que apuntar a un slider con el dedo.
const kMusicaDuraciones = [5, 10, 15, 20, 30];
