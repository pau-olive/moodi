import 'color_perfil.dart';
import 'estados.dart';
import 'mood_propio.dart';
import 'i18n.dart';
import 'mood.dart';

DateTime? _ts(dynamic v) {
  if (v == null) return null;
  if (v is DateTime) return v;
  try {
    return v.toDate() as DateTime; // Timestamp de Firestore
  } catch (_) {
    return null;
  }
}

/// Un corazón RECIBIDO, tal y como llega a la bandeja.
///
/// [deUid] es el REMITE, y es `null` cuando no lo hay. Los dos casos conviven a
/// propósito y no hace falta ninguna migración para distinguirlos:
///
///  · los corazones dados **desde que el remite existe** traen `fromUser` en su
///    recibo (`heartHits`), y la bandeja enseña quién fue;
///  · los de **antes** no lo traen, y no se puede saber quién los dio: el
///    recibo se escribió sin remite justamente para que no se pudiera. No es
///    una limitación que haya que arreglar, es la promesa que se les hizo a
///    quienes los dieron. Se cuentan, sin nombre.
///
/// [cuando] no es el instante del corazón sino el de su FRANJA DE REVELADO (el
/// cuarto de hora siguiente). Eso ya era así antes del remite y se queda: con
/// el segundo exacto bastaría recordar quién te estaba mirando.
class CorazonRecibido {
  const CorazonRecibido({required this.cuando, this.deUid});

  final DateTime cuando;

  /// Quién lo dio, o `null` si el recibo es de los antiguos (sin remite).
  final String? deUid;

  bool get conRemite => deUid != null && deUid!.isNotEmpty;
}

// El color personal vive en su propio fichero: la paleta, el degradado y la
// comprobación de contraste van juntos. Ver `core/color_perfil.dart`.

/// LA EDAD MÍNIMA PARA TENER CUENTA: 14 años.
///
/// Hasta el 11-nov-2026 moodi era sólo para mayores de 18. Desde entonces se
/// entra con 14 (LOPDGDD art. 7: desde los 14 el menor consiente él mismo el
/// tratamiento de sus datos), pero en DOS MUNDOS ESTANCOS: los de 14 a 17 sólo
/// ven, encuentran y contactan a gente de 14 a 17, y los adultos sólo a
/// adultos. Lo aplican el servidor y las reglas, no esta app; aquí sólo se
/// pinta. La misma cifra está en `tieneEdadMinima` (firestore.rules) y en
/// `EDAD_MINIMA` (firebase/functions/mundos.js).
const kEdadMinima = 14;

/// La mayoría de edad: aquí se pasa del mundo de los menores al de los adultos.
const kMayoriaEdad = 18;

/// El máximo de la franja. Es un tope, no una edad real: significa "y de ahí
/// para arriba".
const kEdadMaxima = 120;

/// Los dos mundos. Los escribe SÓLO el servidor en `users/{uid}.mundo`.
const kMundoMenor = 'menor';
const kMundoAdulto = 'adulto';

/// Los años cumplidos a [hoy] de quien nació en [nacimiento].
int edadEn(DateTime nacimiento, [DateTime? hoy]) {
  final h = hoy ?? DateTime.now();
  var a = h.year - nacimiento.year;
  if (h.month < nacimiento.month || (h.month == nacimiento.month && h.day < nacimiento.day)) a--;
  return a;
}

/// El mundo que corresponde a una edad; `null` por debajo de [kEdadMinima]
/// (no hay cuenta).
String? mundoDeEdad(int edad) =>
    edad >= kMayoriaEdad ? kMundoAdulto : (edad >= kEdadMinima ? kMundoMenor : null);

/// LA FRANJA DE «QUIÉN ME VE» DE CADA MUNDO.
///
/// La de un menor está CLAVADA a 14-17: no se puede abrir a adultos ni cerrar
/// (las reglas sólo admiten exactamente eso). La de un adulto es la de siempre,
/// de 18 a [kEdadMaxima], configurable en Ajustes. Que las dos no se toquen es
/// parte de lo que mantiene los mundos separados (ver la regla de `list` de
/// `users` en firestore.rules).
({int min, int max}) franjaDelMundo(String? mundo) => mundo == kMundoMenor
    ? (min: kEdadMinima, max: kMayoriaEdad - 1)
    : (min: kMayoriaEdad, max: kEdadMaxima);

/// Lee `qaEnUso.hasta` de una ficha. Devuelve 0 si no hay arriendo o viene mal
/// formado: sin arriendo válido, la sesión no es de pruebas.
int _qaHasta(Object? v) {
  if (v is! Map) return 0;
  final h = v['hasta'];
  if (h is int) return h;
  if (h is num) return h.toInt();
  if (h is String) return int.tryParse(h) ?? 0;
  return 0;
}

class AppUser {
  AppUser({
    required this.uid,
    required this.name,
    required this.city,
    required this.bio,
    required this.birthDate,
    this.arroba,
    this.photoUrl,
    this.mood,
    this.estado = '',
    this.moodPropio,
    this.moodUpdatedAt,
    this.moodExpiresAt,
    this.visibility = true,
    this.shareLocation = true,
    this.bluetooth = true,
    this.profilePrivate = false,
    this.chatSoloSeguidores = false,
    this.blocked = const [],
    this.lat,
    this.lng,
    this.lastOnline,
    this.consentAt,
    this.connections = 0,
    this.moodsCount = 0,
    this.aftersCount = 0,
    this.heartsCount = 0,
    this.seguidoresCount,
    this.seguidosCount,
    this.likesCount,
    this.esQA = false,
    this.qaHasta = 0,
    this.verMeEdadMin = kMayoriaEdad,
    this.verMeEdadMax = kEdadMaxima,
    this.mundo,
    this.fondo,
    this.moodRetiradoNivel,
    // Sin color elegido, el que sale de SU uid y no uno fijo para todos. Va
    // aquí —en el constructor, no en cada sitio que construye una ficha—
    // porque es el único punto por el que pasan TODAS: la lea quien la lea y
    // la siembre quien la siembre. Ver `ColorPerfil.porUid`.
    ColorPerfil? colorPerfil,
  }) : colorPerfil = colorPerfil ?? ColorPerfil.porUid(uid);

  final String uid;
  final String name;

  /// EL IDENTIFICADOR ÚNICO (`@pauolivee`). Ver `core/arroba.dart`.
  ///
  /// Es lo otro que [name] no es: [name] se repite —hay muchas Martas—, esto
  /// no se repite en toda la app. Uno es lo que se lee y el otro lo que apunta
  /// a una persona sin ambigüedad.
  ///
  /// `null` en las cuentas anteriores a esto, y hay que contar con ello en
  /// todas partes: no se pinta nada donde no hay, no se enseña una `@` suelta.
  /// Lo pone el servidor (`reservarArroba`) y las reglas lo dejan congelado
  /// para el cliente, así que esto es SÓLO de lectura.
  final String? arroba;

  final String city;

  /// Descripción del perfil. Esta SÍ la ven los demás.
  final String bio;
  final DateTime? birthDate;

  /// Cuenta de un barrido de QA (`qa/cuenta-qa.mjs` la sella al crearla).
  ///
  /// No es cosmético: la app NO se la enseña a quien no está de pruebas. Los
  /// barridos le ponen al navegador las coordenadas del dueño para poder ver a
  /// la gente de demostración, así que cada cuenta de QA nace a SEIS METROS de
  /// él y le acababa saliendo en Home y en Cerca — la última vez, de tarjeta
  /// grande y la primera de todas. Ver `watchNearby` en `data/repo.dart`.
  final bool esQA;

  /// Hasta cuándo hay un barrido usando esta cuenta (`qaEnUso.hasta`, en ms).
  ///
  /// Sirve para lo contrario que [esQA]. La cuenta del DUEÑO no es de pruebas,
  /// pero hay cinco barridos que entran con ella: mientras uno la tiene
  /// arrendada, esa sesión sí ve las cuentas de QA, y en cuanto el arriendo
  /// caduca vuelve a ser la cuenta de una persona y deja de verlas. Es lo que
  /// permite que él no vea basura sin dejar ciegos a los barridos.
  final int qaHasta;

  /// ¿Esta sesión es de pruebas ahora mismo?
  bool get actorQA => esQA || qaHasta > DateTime.now().millisecondsSinceEpoch;

  final String? photoUrl;
  final Mood? mood;

  /// Frase corta que matiza el mood ('Cumpleaños'). Se guarda el texto y no
  /// un índice: si el catálogo cambia de orden, lo elegido sigue valiendo.
  final String estado;

  /// El mood que se ha inventado el usuario (emoji + frase). Vive en su propio
  /// campo y NO en `currentEstado`: ese campo es el identificador con el que se
  /// resuelve el catálogo de 1000, y meter ahí texto libre es la trampa que
  /// docs/i18n.md §7 pide no repetir. Ver `core/mood_propio.dart`.
  final MoodPropio? moodPropio;
  final DateTime? moodUpdatedAt;
  final DateTime? moodExpiresAt;
  final bool visibility;
  final bool shareLocation;

  /// PERFIL PRIVADO (Ajustes → Privacidad). Por norma todo el mundo lo tiene
  /// público: esto es lo que hay que encender a mano, y por eso el valor por
  /// defecto es `false` aquí y también al leer el documento — una cuenta vieja
  /// sin el campo es pública, que es lo que era antes de que esto existiera.
  ///
  /// Privado NO es invisible. Lo que tapa es el CONTENIDO (historias,
  /// destacados y fotos) para quien no te sigue; el nombre, la foto y el mood
  /// se siguen viendo, porque son justo lo que hace falta para decidir si
  /// seguir a alguien y lo que sostiene a Cerca.
  ///
  /// Y no tiene nada que ver con el retirado "Ocultar mi perfil": aquél te
  /// sacaba de Cerca. En Cerca se sigue apareciendo igual.
  final bool profilePrivate;

  /// QUIÉN TE PUEDE ESCRIBIR (Ajustes → Privacidad). Es el segundo interruptor
  /// y NO tiene nada que ver con `profilePrivate`: aquél decide quién VE tu
  /// contenido, éste decide quién puede HABLARTE. Se combinan los cuatro
  /// estados.
  ///
  /// Por norma está ABIERTO (`false`), igual que el perfil es público: una
  /// cuenta sin el campo es una cuenta a la que puede escribir cualquiera, que
  /// es lo que era antes de que esto existiera.
  ///
  /// Encendido, quien NO te siga no puede ni mandarte una solicitud de mood.
  /// La excepción son las personas a las que sigues tú: seguir a alguien ya es
  /// declarar interés, y dejarle ver tu contenido sin que pueda contestarte
  /// sería una trampa.
  ///
  /// Lo que este interruptor NO toca es la VÍA DIRECTA: quien te sigue te abre
  /// conversación sin solicitud, la tengas puesta o no. Es coherente, no una
  /// fuga: el interruptor dice "sólo me escribe quien me sigue", y quien te
  /// sigue es justamente el que entra.
  ///
  /// Un "sigue" pendiente de aceptar NO cuenta, ni aquí ni para el directo. Lo
  /// impone el servidor, en la regla de `create` de `likes` (`puedeEscribirA` y
  /// `entraDirecto`, firestore.rules); la pantalla sólo lo explica antes de
  /// tiempo.
  final bool chatSoloSeguidores;

  /// Dejarse detectar por Bluetooth (Ajustes → Privacidad).
  final bool bluetooth;
  final List<String> blocked;
  final double? lat;
  final double? lng;
  final DateTime? lastOnline;
  final DateTime? consentAt;
  final int connections, moodsCount, aftersCount;

  /// Corazones RECIBIDOS. Lo lleva el servidor (`onHeartCreated` /
  /// `onHeartDeleted`) y las reglas no dejan al cliente escribirlo: es un
  /// agregado, no una preferencia.
  final int heartsCount;

  /// CONTADORES DE LA FICHA (seguidores, seguidos y "me gusta" recibidos).
  ///
  /// Son `int?` y no `int` a propósito: `null` significa **"todavía no consta"**
  /// —una cuenta anterior al trigger que los mantiene, o un servidor sin las
  /// Functions desplegadas— y eso NO es lo mismo que cero. Con cero la pantalla
  /// afirmaría "no te sigue nadie", que es una afirmación que no nos consta; con
  /// `null` cae al recuento por agregación (`Repo.contadoresDeRespaldo`) en vez
  /// de mentir. Es el mismo criterio que `Repo.contarMeGustaDe`.
  ///
  /// Los lleva el servidor (`onSeguirCreado` / `onSeguirAceptado` /
  /// `onSeguirBorrado` y `onMeGustaCreado` / `onMeGustaBorrado`, en
  /// firebase/functions/index.js) y las reglas no dejan al cliente escribirlos,
  /// igual que con `heartsCount`: son agregados, no preferencias.
  final int? seguidoresCount, seguidosCount, likesCount;

  /// A QUÉ FRANJA DE EDAD SALES (Ajustes). Ojo, va al revés de lo que uno
  /// espera de un filtro: no recorta a quién ves tú, recorta a quién le sales.
  ///
  /// De serie no filtra nada dentro de tu mundo ([franjaDelMundo]) — como el
  /// resto de ajustes de privacidad, que empiezan abiertos. Para un adulto el
  /// mínimo NUNCA baja de 18, y la de un menor está clavada a 14-17: lo
  /// imponen las reglas, no sólo el selector.
  ///
  /// **Lo aplica el servidor**, no la pantalla: la consulta de Cerca lleva los
  /// dos filtros y la regla de `list` de `users` los exige (ver
  /// `Repo.watchNearby` y `firestore.rules`). Un cliente hecho a mano que los
  /// quite no se lleva más gente: se lleva un error de permisos.
  final int verMeEdadMin, verMeEdadMax;

  /// EL MUNDO de esta persona: [kMundoMenor] (14-17) o [kMundoAdulto] (18+).
  /// Lo escribe SÓLO el servidor (`mundos.sellarMundoDe`), y las reglas no
  /// dejan que el cliente lo ponga ni lo cambie. `null` en el rato entre el alta
  /// y que el servidor lo selle (o en una cuenta anterior al relleno).
  final String? mundo;

  /// ¿Está en el mundo de los menores? Manda el sello del servidor; mientras no
  /// lo haya, lo que diga su fecha de nacimiento. Sólo sirve para PINTAR (qué
  /// franja enseñar, qué tira pedir): quien decide de verdad son las reglas.
  bool get esMenor => (mundo ?? (birthDate == null ? null : mundoDeEdad(age))) == kMundoMenor;

  /// La foto de fondo de la cabecera, si la hay. `null` = sólo el color, que
  /// es lo que tiene todo el mundo hasta que elige una. Ver `FondoPerfil`.
  final FondoPerfil? fondo;

  /// POR QUÉ te retiraron el mood, si te lo retiraron. Lo escribe el servidor
  /// (`firebase/functions/denuncias.js`), nunca el cliente.
  ///
  /// `'denuncia'` es el único que se puede reclamar: tres personas distintas lo
  /// denunciaron en 24 h y el mood se guardó entero por si era un error. Lo que
  /// retiró el filtro de palabras no se reclama — ahí no hay nada que discutir.
  /// `null` = no te han retirado nada, que es lo normal.
  final String? moodRetiradoNivel;

  /// ¿Hay algo que reclamar? Es lo que enciende el aviso del perfil.
  bool get moodRetiradoPorDenuncia => moodRetiradoNivel == 'denuncia';

  /// EL COLOR PERSONAL: manda en la cabecera del perfil y en el aro del avatar.
  /// Lo elige cada uno al darse de alta y se cambia en Ajustes. Es IDENTIDAD;
  /// no confundir con el color del mood, que es ESTADO. Ver `ColorPerfil`.
  ///
  /// Nunca es null: quien no eligió tiene el de por defecto, porque un perfil
  /// sin color sería un perfil roto.
  final ColorPerfil colorPerfil;

  int get age {
    final b = birthDate;
    if (b == null) return 0;
    return edadEn(b);
  }

  /// Un mood caducado no cuenta aunque el doc no se haya limpiado todavía.
  Mood? get activeMood {
    final e = moodExpiresAt;
    if (mood == null) return null;
    if (e != null && e.isBefore(DateTime.now())) return null;
    return mood;
  }

  /// El estado vive colgado del mood: si el mood ha caducado, la frase tampoco
  /// vale. Devuelve null si el texto guardado ya no está en el catálogo, para
  /// que un estado retirado no rompa la pantalla.
  Estado? get activeEstado => activeMood == null ? null : estadoPorTexto(estado);

  /// Igual que `activeEstado`, y por lo mismo: el mood inventado cuelga del
  /// mood: si el mood ha caducado, lo inventado tampoco vale.
  MoodPropio? get activeMoodPropio => activeMood == null ? null : moodPropio;

  /// ¿Está la ficha lista para entrar en la app? Es lo que mira el portero
  /// (`_Gate`, main.dart) para decidir entre el alta y la app.
  ///
  /// **Tiene que pedir EXACTAMENTE lo que pide el alta, ni un campo más.** La
  /// ciudad ya no se pregunta, y la DESCRIPCIÓN tampoco: dejó de ser
  /// obligatoria (nadie sabe qué escribir sobre sí mismo en su primera
  /// pantalla; se rellena luego en Editar perfil). Mientras esto siguió
  /// exigiendo `bio`, el alta escribía la ficha en Firestore y el portero la
  /// daba por incompleta: el botón "Entrar" se quedaba girando para siempre y
  /// **no se podía crear ninguna cuenta**. Si algún día se quita otro campo del
  /// alta, hay que quitarlo también de aquí.
  bool get isComplete => name.isNotEmpty && birthDate != null && consentAt != null;

  static AppUser fromMap(String uid, Map<String, dynamic> d) => AppUser(
    uid: uid,
    name: (d['name'] ?? '') as String,
    arroba: d['arroba'] as String?,
    city: (d['city'] ?? '') as String,
    esQA: d['esQA'] == true,
    qaHasta: _qaHasta(d['qaEnUso']),
    bio: (d['bio'] ?? '') as String,
    birthDate: _ts(d['birthDate']),
    photoUrl: d['photoUrl'] as String?,
    mood: Mood.fromKey(d['currentMood'] as String?),
    estado: (d['currentEstado'] ?? '') as String,
    moodPropio: MoodPropio.fromMap(d['moodPropio']),
    moodUpdatedAt: _ts(d['moodUpdatedAt']),
    moodExpiresAt: _ts(d['moodExpiresAt']),
    visibility: (d['visibility'] ?? true) as bool,
    shareLocation: (d['shareLocation'] ?? true) as bool,
    bluetooth: (d['bluetooth'] ?? true) as bool,
    profilePrivate: (d['profilePrivate'] ?? false) as bool,
    chatSoloSeguidores: (d['chatSoloSeguidores'] ?? false) as bool,
    blocked: List<String>.from((d['blocked'] ?? const []) as List),
    lat: (d['lat'] as num?)?.toDouble(),
    lng: (d['lng'] as num?)?.toDouble(),
    lastOnline: _ts(d['lastOnline']),
    consentAt: _ts(d['consentAt']),
    connections: (d['connections'] ?? 0) as int,
    moodsCount: (d['moodsCount'] ?? 0) as int,
    aftersCount: (d['aftersCount'] ?? 0) as int,
    heartsCount: (d['heartsCount'] ?? 0) as int,
    seguidoresCount: (d['seguidoresCount'] as num?)?.toInt(),
    seguidosCount: (d['seguidosCount'] as num?)?.toInt(),
    likesCount: (d['likesCount'] as num?)?.toInt(),
    // Sin el campo, sin filtrar: es lo que eran las cuentas de antes de que
    // esto existiera. Ver `firebase/migrar-franja-edad.js`, que se lo escribe
    // a todo el mundo — porque un documento SIN el campo se cae de la consulta
    // de Cerca, que filtra por él.
    verMeEdadMin: (d['verMeEdadMin'] as num?)?.toInt() ?? kMayoriaEdad,
    verMeEdadMax: (d['verMeEdadMax'] as num?)?.toInt() ?? kEdadMaxima,
    mundo: d['mundo'] is String ? d['mundo'] as String : null,
    // Sin clave, o con una que no conocemos, el que sale de su uid — que NO
    // es el mismo para todos. Ver `ColorPerfil.desde` y `ColorPerfil.porUid`.
    // Esto es lo que arregla que las ~140 fichas sembradas (ninguna escribe
    // `colorPerfil`) salieran todas del mismo violeta.
    colorPerfil: ColorPerfil.desde(d['colorPerfil'], uid: uid),
    fondo: FondoPerfil.desde(d),
    moodRetiradoNivel: d['moodRetiradoNivel'] as String?,
  );
}

/// LA FOTO DE FONDO DE LA CABECERA DEL PERFIL.
///
/// El bloque de color de arriba del perfil puede llevar una foto tuya detrás.
/// No sustituye al color: se pinta ENCIMA de él, así que quitarla devuelve el
/// color que esa persona eligió (que siempre existe — sin elegir, sale de su
/// uid; ver `ColorPerfil.porUid`), y nunca un violeta por defecto.
///
/// **Se guarda el encuadre, no un recorte.** Se sube la foto tal cual la
/// devuelve el selector —ya reescalada y comprimida por `image_picker`— y
/// aparte tres números: hacia dónde está corrida ([x], [y]) y cuánto está
/// acercada ([zoom]). Las alternativas eran peores: renderizar el recorte en
/// el cliente sólo sabe sacar PNG (una foto en PNG pesa cinco veces más que en
/// JPEG, y esto se descarga cada vez que alguien abre el perfil), y guardar el
/// original entero sin encuadre deja la cara cortada en la mitad de las fotos.
///
/// [x] e [y] son un `Alignment` (-1 a 1) sobre una foto puesta con
/// `BoxFit.cover`: mueven la foto por el eje que sobra. [zoom] la acerca por
/// encima de eso. **Quien pinta esto es una sola pieza** (`CabeceraPerfilColor`)
/// y el editor enseña ESA MISMA pieza mientras se encuadra, que es lo único
/// que garantiza que lo que se ve al ajustar sea lo que queda guardado.
class FondoPerfil {
  const FondoPerfil({required this.url, this.ruta, this.x = 0, this.y = 0, this.zoom = 1});

  /// La URL guardada, TAL CUAL está en Firestore. Quien la pinta la pasa por
  /// `urlFoto` para reapuntarla al almacenamiento por el que se esté mirando
  /// la app, igual que con `photoUrl`.
  final String url;

  /// La ruta dentro del bucket. Hace falta para BORRAR el fichero al quitar la
  /// foto: sin ella se quedaría ahí para siempre. Las fichas de antes de que
  /// esto existiera no la tienen, y entonces sólo se olvida la URL.
  final String? ruta;

  final double x, y, zoom;

  /// Saturados a mano. Aquí no se construye el `Alignment` de Flutter a
  /// propósito: `models.dart` no importa material y no tiene por qué — es la
  /// pieza que pinta la que lo arma. Lo que sí se hace aquí es SATURAR, para
  /// que un valor inventado por un cliente hecho a mano descoloque la foto en
  /// vez de romper la pantalla.
  double get xSaturado => x.clamp(-1.0, 1.0);
  double get ySaturado => y.clamp(-1.0, 1.0);
  double get zoomSaturado => zoom.clamp(1.0, 4.0);

  /// Lee los campos sueltos de la ficha. Van planos —`fondoUrl`, `fondoX`…— y
  /// no en un mapa, por lo mismo que `photoUrl` y `colorPerfil`: es lo que ya
  /// saben leer las herramientas y las siembras.
  ///
  /// Sin URL no hay fondo. Es el único campo imprescindible: los otros tres
  /// tienen un valor razonable (centrada y sin acercar), así que una ficha a
  /// medias enseña la foto centrada en vez de no enseñar nada.
  static FondoPerfil? desde(Map<String, dynamic> d) {
    final url = d['fondoUrl'] as String?;
    if (url == null || url.isEmpty) return null;
    return FondoPerfil(
      url: url,
      ruta: d['fondoRuta'] as String?,
      x: (d['fondoX'] as num?)?.toDouble() ?? 0,
      y: (d['fondoY'] as num?)?.toDouble() ?? 0,
      zoom: (d['fondoZoom'] as num?)?.toDouble() ?? 1,
    );
  }
}

/// Por qué camino puedes llegar a hablar con alguien.
///
/// Desde el 15-ago-2026 hay DOS, y el que decide cuál es el seguimiento. Antes
/// sólo había uno (la solicitud de mood), y por eso conviene tenerlo escrito:
/// seguir sigue sirviendo para VER, pero ahora además abre la puerta de HABLAR
/// en un solo sentido — quien sigue escribe a quien es seguido.
enum ViaContacto {
  /// Le sigues: puedes escribirle y ya. La conversación se abre sin que la otra
  /// persona tenga que aceptar nada.
  directo,

  /// No le sigues: hay que mandarle la SOLICITUD DE MOOD de siempre, y decide
  /// ella.
  solicitud,

  /// Tiene puesto "solo me escribe quien me sigue" y no hay ninguna relación de
  /// seguimiento entre vosotros: no se le puede ni solicitar.
  cerrado,
}

/// En qué punto estás con alguien a quien quieres seguir.
///
/// SEGUIR NO ES PODER HABLAR, y conviene tenerlo escrito aquí porque es lo que
/// más se confunde: seguir sirve para VER SU CONTENIDO. La conversación la
/// abre la solicitud de mood (`Like`), que es otra cosa y va por su lado.
/// Ninguna de las dos habilita a la otra.
enum EstadoSeguimiento {
  /// Ni le sigues ni has pedido nada.
  no,

  /// Se lo has pedido y aún no ha contestado. Sólo pasa con perfiles privados;
  /// con uno público el seguimiento nace ya activo.
  pendiente,

  /// Le sigues: ves su contenido.
  siguiendo,
}

/// Un "sigue" tal cual está en el servidor (`follows/{from}_{to}`).
class Seguimiento {
  const Seguimiento({required this.from, required this.to, required this.estado, this.createdAt});

  final String from, to;
  final EstadoSeguimiento estado;
  final DateTime? createdAt;

  /// Un estado desconocido se lee como `pendiente` y no como `siguiendo`: si
  /// algún día se añade otro (rechazado, silenciado…), un cliente viejo tiene
  /// que quedarse corto de permisos, nunca pasarse.
  static Seguimiento fromMap(String id, Map<String, dynamic> d) => Seguimiento(
    from: (d['from'] ?? '') as String,
    to: (d['to'] ?? '') as String,
    estado: (d['state'] ?? '') == 'activo' ? EstadoSeguimiento.siguiendo : EstadoSeguimiento.pendiente,
    createdAt: _ts(d['createdAt']),
  );
}

/// Proyección segura de otra persona: nunca lleva lat/long, solo metros ya
/// bucketizados de cara a la UI.
class NearbyUser {
  NearbyUser({
    required this.uid,
    required this.name,
    this.arroba,
    required this.age,
    required this.city,
    required this.bio,
    required this.mood,
    required this.meters,
    required this.lastOnline,
    this.estadoTexto = '',
    this.moodPropio,
    this.photoUrl,
    this.moodSent = false,
    this.hasChat = false,
    this.chatId,
    this.viaBle = false,
    this.hearts = 0,
    this.heartGiven = false,
    this.birthday = false,
    this.lat,
    this.lng,
  });

  final String uid, name, city, bio;

  /// El identificador único de esa persona. Ver [AppUser.arroba]. `null` en las
  /// cuentas de antes de que existiera: donde no hay, no se pinta nada.
  final String? arroba;

  final int age;
  final Mood? mood;
  final double meters;
  final DateTime? lastOnline;

  /// La frase del catálogo que lleva puesta (`users.currentEstado`), ya
  /// resuelta contra el catálogo y vacía si su mood ha caducado. Es lo que
  /// permite contar en Home qué se lleva ahora mismo por aquí.
  final String estadoTexto;

  /// Su mood inventado, si lo tiene. Ver `core/mood_propio.dart`.
  final MoodPropio? moodPropio;

  /// Foto principal del perfil (`users.photoUrl`). `null` = sin foto, y
  /// entonces el avatar cae al marcador con la inicial de siempre.
  final String? photoUrl;

  /// `moodSent` = le he mandado la SOLICITUD de mood y está pendiente.
  /// `heartGiven` = le he dado un corazón. Son cosas distintas: el corazón no
  /// pide nada ni abre chat, sólo suma en su contador.
  final bool moodSent, hasChat, heartGiven;
  final String? chatId;

  /// Corazones que ha recibido esta persona (su `users.heartsCount`).
  final int hearts;

  /// Detectado por Bluetooth: está en el mismo sitio, diga lo que diga el GPS.
  final bool viaBle;

  /// Cumple años HOY. Sale de `users.birthDate` (día y mes), que ya se pide en
  /// el alta. Se calcula en el repositorio y aquí llega hecho: es un sí/no, no
  /// la fecha, que no tiene por qué salir del servidor.
  final bool birthday;

  /// Dónde está, si se sabe. Lo baja ya la consulta de Cerca —hace falta para
  /// medir la distancia—, así que esto no publica nada nuevo: lo pone al
  /// alcance del mapa, que es quien lo necesita.
  ///
  /// **El mapa no lo pinta tal cual**: lo redondea antes a una celda de 50 m
  /// (`posAproximada` en `core/lejos.dart`). Sobre calles con nombre el punto
  /// exacto de alguien es su portal, y la lista nunca ha dicho más que "a
  /// menos de 50 m". `null` en quien entra sólo por Bluetooth: no tiene GPS
  /// que valga, por eso entra por Bluetooth.
  final double? lat, lng;

  // Distancia y actividad son texto de pantalla, así que reciben el
  // `AppLocalizations`: son getters de un modelo, y un modelo no tiene
  // `BuildContext` del que sacar el idioma (ver docs/i18n.md).
  // Si el Bluetooth la ve, está AQUÍ: el BLE llega a unas decenas de metros,
  // así que la detección por aire es más fiable que el GPS y no hace falta
  // corroborarla con los metros. Antes se exigía además `meters < 20`; con un
  // radio de 500 m ese resto habría enseñado "a 500 m · Bluetooth" a alguien
  // que está en tu misma barra, que es una contradicción en la misma línea.
  String distancia(AppLocalizations t) =>
      viaBle ? t.distanceHereShort : distanceBucket(t, meters);

  String distanciaLarga(AppLocalizations t) =>
      viaBle ? t.distanceHereLong : distanceBucketLong(t, meters);

  double get angle => radarAngle(uid);
  /// Anillo del radar. Quien entra por Bluetooth va al anillo interior por el
  /// mismo motivo que su fila dice "aquí": el aire manda sobre el GPS.
  int get ring => viaBle ? 0 : distanceRing(meters);

  String actividad(AppLocalizations t) {
    final l = lastOnline;
    if (l == null) return t.activityWhileAgo;
    final m = DateTime.now().difference(l).inMinutes;
    if (m < 1) return t.activityNow;
    if (m < 60) return t.activityMinutesAgo(m);
    return t.activityHoursAgo((m / 60).floor());
  }

  NearbyUser copyWith({
    bool? moodSent,
    bool? hasChat,
    String? chatId,
    bool? viaBle,
    int? hearts,
    bool? heartGiven,
  }) => NearbyUser(
    uid: uid,
    name: name,
    age: age,
    city: city,
    bio: bio,
    mood: mood,
    meters: meters,
    lastOnline: lastOnline,
    estadoTexto: estadoTexto,
    moodPropio: moodPropio,
    photoUrl: photoUrl,
    moodSent: moodSent ?? this.moodSent,
    hasChat: hasChat ?? this.hasChat,
    chatId: chatId ?? this.chatId,
    viaBle: viaBle ?? this.viaBle,
    hearts: hearts ?? this.hearts,
    heartGiven: heartGiven ?? this.heartGiven,
    birthday: birthday,
    lat: lat,
    lng: lng,
  );
}

enum LikeStatus { pending, accepted, ignored }

class Like {
  Like({
    required this.id,
    required this.from,
    required this.to,
    required this.status,
    this.createdAt,
    this.fromName = '',
    this.fromMood,
    this.mensaje = '',
  });

  final String id, from, to;
  final LikeStatus status;
  final DateTime? createdAt;
  final String fromName;
  final Mood? fromMood;

  /// Mensaje corto y opcional que se manda junto con la solicitud de mood.
  /// Vacío = no se escribió nada, que es lo normal.
  final String mensaje;

  static Like fromMap(String id, Map<String, dynamic> d) => Like(
    id: id,
    from: d['fromUser'] as String,
    to: d['toUser'] as String,
    status: LikeStatus.values.firstWhere((s) => s.name == (d['status'] ?? 'pending'), orElse: () => LikeStatus.pending),
    createdAt: _ts(d['createdAt']),
    fromName: (d['fromName'] ?? '') as String,
    fromMood: Mood.fromKey(d['fromMood'] as String?),
    mensaje: (d['mensaje'] ?? '') as String,
  );
}

/// Tope del mensaje corto que acompaña a una solicitud de mood. Mismo criterio
/// que el resto de textos libres cortos de la app (moodPropio.texto): el
/// servidor lo comprueba también, en `firestore.rules`.
const kMensajeMoodMaxLen = 140;

/// Modo de la conversación, al estilo del "modo desaparición" de Instagram.
///
/// Va por CONVERSACIÓN y no por mensaje a propósito: un hilo mitad temporal
/// mitad fijo no hay forma de enseñarlo sin ambigüedad, y el usuario necesita
/// saber de un vistazo qué pasa con lo que está a punto de escribir. Además
/// así el servidor puede sellar cada mensaje con el modo que tenía el chat en
/// ese momento y comprobarlo en las reglas: el cliente no puede mentir.
enum ChatMode { fijo, temporal }

/// El valor por defecto es `fijo`: un chat sin el campo (los de antes de esta
/// función) nunca debe interpretarse como que borra mensajes.
ChatMode chatModeFrom(dynamic v) => v == 'temporal' ? ChatMode.temporal : ChatMode.fijo;

/// De dónde viene una conversación. Ver `Chat.origen`.
enum ChatOrigen {
  /// Hubo solicitud de mood y alguien la aceptó. El camino de siempre.
  solicitud,

  /// Quien la abrió SIGUE al otro, así que no hizo falta pedir permiso.
  directo,
}

ChatOrigen chatOrigenFrom(Object? v) =>
    v == 'directo' ? ChatOrigen.directo : ChatOrigen.solicitud;

/// QUÉ era el último mensaje de la conversación, para la vista previa de la
/// lista de chats.
///
/// Existe porque hasta hoy el resumen lo escribía el SERVIDOR ya redactado
/// ("Nota de voz") y se quedaba guardado en `lastMessage` para siempre: a un
/// inglés le salía "You: Nota de voz". El servidor ya no redacta, sella este
/// código, y la frase la pone la app en el idioma de quien mira.
///
/// [ChatUltimo.texto] es el caso en el que no hay nada que traducir: lo escribió
/// una persona y se pinta `lastMessage` tal cual. Es también lo que sale en los
/// chats de ANTES de este cambio, que no traen el campo — y ahí `lastMessage`
/// lleva el castellano de siempre, que es exactamente lo que se veía. Los chats
/// viejos, por tanto, no se rompen: se quedan como estaban.
enum ChatUltimo { texto, foto, voz, unaVez }

ChatUltimo chatUltimoFrom(Object? v) => switch (v) {
  'foto' => ChatUltimo.foto,
  'voz' => ChatUltimo.voz,
  'unaVez' => ChatUltimo.unaVez,
  _ => ChatUltimo.texto,
};

class Chat {
  Chat({
    required this.id,
    required this.users,
    required this.otherUid,
    required this.otherName,
    this.otherMood,
    this.lastMessage = '',
    this.lastKind = ChatUltimo.texto,
    this.lastSender,
    this.lastUpdate,
    this.unread = 0,
    this.opened = false,
    this.mode = ChatMode.fijo,
    this.origen = ChatOrigen.solicitud,
    this.abiertoPor,
    this.aceptadoPor,
  });

  final String id;
  final List<String> users;
  final String otherUid, otherName;
  final Mood? otherMood;
  final String lastMessage;

  /// Qué era el último mensaje. La vista previa lo traduce; ver [ChatUltimo].
  final ChatUltimo lastKind;

  final String? lastSender;
  final DateTime? lastUpdate;
  final int unread;
  final bool opened;

  /// Sólo lo cambia la callable `setChatMode`; las reglas no dejan al cliente
  /// escribir este campo.
  final ChatMode mode;

  /// POR QUÉ existe esta conversación. Lo sella el servidor al crearla
  /// (`createChat`) y no se vuelve a tocar; las reglas no dejan al cliente
  /// escribirlo, así que nadie puede falsear su origen.
  ///
  /// Los chats creados ANTES de que existiera el camino directo no traen el
  /// campo y se leen como `solicitud`: es como nacieron todos hasta ahora.
  final ChatOrigen origen;

  /// En un chat DIRECTO, quién de los dos lo abrió (el que sigue al otro). En
  /// uno de solicitud no significa nada y vale `null`.
  ///
  /// Hace falta porque el directo es asimétrico: quien escribe sabe por qué
  /// puede hacerlo, y quien lo recibe no tiene ni idea de por qué le aparece
  /// esa conversación. Con esto cada lado puede leer la nota que le toca.
  final String? abiertoPor;

  /// En un chat de SOLICITUD, quién de los dos dijo que sí. Lo sella el
  /// servidor al crearlo, igual que `origen` y `abiertoPor`.
  ///
  /// Vale `null` cuando no hubo aceptación de nadie: en el cruce instantáneo
  /// (los dos se habían mandado la solicitud a la vez) pidieron los dos, y en
  /// un chat directo no hubo solicitud ninguna. También es `null` en los chats
  /// creados antes de que existiera el campo, que es justo el caso en el que
  /// conviene quedarse con la nota de siempre y no inventarse nada.
  final String? aceptadoPor;

  bool get esTemporal => mode == ChatMode.temporal;

  bool get esDirecto => origen == ChatOrigen.directo;

  /// ¿Este chat directo lo abrí yo? Falso también en los de solicitud.
  bool loAbri(String? miUid) => esDirecto && miUid != null && abiertoPor == miUid;

  /// ¿Fui YO quien aceptó la solicitud? Falso en los directos, en el cruce
  /// instantáneo y en los chats viejos sin el campo: en todos esos casos no
  /// hay un "yo acepté" que contar.
  bool loAcepte(String? miUid) =>
      !esDirecto && miUid != null && aceptadoPor == miUid;

  bool get isNew => !opened && lastMessage.isEmpty;
}

class Message {
  Message({
    required this.id,
    required this.sender,
    required this.text,
    this.createdAt,
    this.read = false,
    this.pending = false,
    this.mode = ChatMode.fijo,
    this.system = false,
    this.evento = '',
    this.actor = '',
    this.fotoUrl,
    this.unaVez = false,
    this.abiertaAt,
    this.caducaAt,
    this.caducadaAt,
    this.sharedTitle,
    this.sharedThumbUrl,
    this.sharedKind,
    this.videoUrl,
    this.videoPath,
    this.videoDuracion = 0,
    this.audioUrl,
    this.audioPath,
    this.audioMs = 0,
  });

  final String id, sender, text;
  final DateTime? createdAt;
  final bool read, pending;

  /// Modo con el que nació el mensaje. Lo sella el remitente pero las reglas
  /// exigen que coincida con el del chat, así que es fiable: es lo que mira el
  /// servidor para decidir si lo borra cuando la otra persona lo ha visto.
  final ChatMode mode;

  /// Aviso del sistema dentro del hilo ("X ha activado el modo temporal").
  /// Lo escribe sólo el servidor: `sender == 'system'` nunca pasa las reglas.
  final bool system;

  /// QUÉ aviso del sistema es, en código: `modoTemporal` | `modoFijo`. Y
  /// [actor], el nombre de quien lo hizo.
  ///
  /// Estos dos campos son los que permiten que el aviso se lea en el idioma de
  /// cada uno. Antes el servidor guardaba la frase entera en castellano y ahí se
  /// quedaba: la ven LOS DOS lados del chat, hablen el idioma que hablen, y no
  /// se puede volver a traducir un texto ya escrito.
  ///
  /// Vacíos en los avisos de ANTES de este cambio. Cuando lo están, el hilo
  /// pinta [text] tal cual (el castellano que se guardó), que es lo que se veía:
  /// los mensajes viejos siguen legibles y no aparece ningún hueco.
  final String evento, actor;

  /// FOTO NORMAL del chat: la URL de descarga, que es lo que pinta la burbuja.
  /// En una foto de **ver una vez** esto es SIEMPRE null y no es un olvido: si
  /// hubiera una URL en el documento habría miniatura, y una foto que se
  /// previsualiza ya no es de ver una vez.
  final String? fotoUrl;

  /// Foto de ver una vez. El mensaje lo escribe el SERVIDOR (las reglas no
  /// dejan al cliente poner este campo), así que el modo no se puede falsear.
  final bool unaVez;

  /// Cuándo se abrió la foto de ver una vez. En cuanto tiene valor, el fichero
  /// y los bytes ya NO existen en el servidor: lo que queda es el rastro.
  final DateTime? abiertaAt;

  /// Cuándo caduca la foto de ver una vez si nadie la abre.
  ///
  /// El servidor lo borra del documento en cuanto ha hecho la limpieza, para
  /// que la barrida no vuelva a mirar el mismo mensaje. Por eso hay dos
  /// campos: éste es la fecha límite y `caducadaAt` es el sello de que ya pasó.
  final DateTime? caducaAt;

  /// Sello que deja la barrida del servidor al caducar una foto sin abrir.
  final DateTime? caducadaAt;

  /// CONTENIDO COMPARTIDO (miniatura + reproducir + reenviar) — reservado
  /// para cuando exista una función real de compartir contenido (reel,
  /// historia…) dentro de un chat. HOY ningún flujo de la app escribe estos
  /// tres campos: no hay `sendMessage`/callable que los rellene, así que en
  /// producción `esCompartido` siempre es `false`. Se parsean ya para no
  /// tener que volver a tocar el modelo el día que esa función se construya
  /// de verdad (ver `_BurbujaCompartido` en `chat_foto.dart`).
  final String? sharedTitle, sharedThumbUrl, sharedKind;

  /// VÍDEO del chat. Mismo reparto que en `Foto` y por el mismo motivo:
  /// `fotoUrl` sigue llevando **la portada** (y por eso un mensaje con vídeo es
  /// también `esFotoNormal`, y la burbuja de siempre lo pinta sin enterarse de
  /// nada), y `videoUrl` es lo que sólo llevan los vídeos. `videoPath` es la
  /// ruta del fichero en el bucket, para que `onMessageDeleted` se lleve los
  /// dos ficheros cuando el mensaje desaparece.
  ///
  /// Nunca en una foto de VER UNA VEZ: ésas no tienen URL ninguna, ni de
  /// portada ni de vídeo, porque una miniatura previsualizable ya no es de ver
  /// una vez.
  final String? videoUrl, videoPath;

  /// Duración en segundos, para el contador de la burbuja. 0 = no se sabe.
  final int videoDuracion;

  bool get esTemporal => mode == ChatMode.temporal;

  /// Foto normal, la que se ve en el hilo como miniatura. Un vídeo también lo
  /// es: su portada es una foto normal y corriente.
  bool get esFotoNormal => (fotoUrl ?? '').isNotEmpty;

  /// NOTA DE VOZ: la URL del audio, su ruta en el bucket y cuánto dura.
  ///
  /// La duración va EN EL MENSAJE y no se saca del fichero a propósito: la
  /// burbuja tiene que poder escribir "0:07" antes de bajarse un solo byte,
  /// que es lo que permite abrir una conversación llena de notas sin
  /// descargarlas todas. La mide quien graba, que es quien la sabe.
  ///
  /// `audioPath` viaja igual que `fotoPath` y por lo mismo: para que el
  /// servidor sepa qué fichero borrar cuando el mensaje desaparezca (purga del
  /// modo temporal, bloqueo, borrado de cuenta). Ver `onMessageDeleted`.
  final String? audioUrl, audioPath;
  final int audioMs;

  /// Nota de voz. Se mira la URL y no la duración: sin URL no hay nada que
  /// reproducir, y con URL siempre hay algo que oír aunque la duración
  /// llegara a cero.

  /// El mensaje lleva un vídeo. `fotoUrl` es su portada.
  bool get esNotaVoz => (audioUrl ?? '').isNotEmpty;

  bool get esVideo => (videoUrl ?? '').isNotEmpty;

  /// Ver comentario de `sharedTitle` — hoy nunca es `true` en producción.
  bool get esCompartido => (sharedThumbUrl ?? '').isNotEmpty;

  /// Caducada sin que nadie la abriera. Se mira también la fecha por delante
  /// del sello del servidor por lo mismo que en `Foto.viva`: en el emulador no
  /// corre pub/sub y la barrida no dispara, así que el hilo tiene que saber
  /// decirlo por su cuenta. No es esconder nada — el borrado de verdad lo hace
  /// el servidor igual — es no ofrecer un sobre que ya no se puede abrir.
  bool get caducada {
    if (!unaVez || abiertaAt != null) return false;
    if (caducadaAt != null) return true;
    final c = caducaAt;
    return c != null && c.isBefore(DateTime.now());
  }

  static Message fromMap(String id, Map<String, dynamic> d) => Message(
    id: id,
    sender: d['sender'] as String,
    text: (d['text'] ?? '') as String,
    createdAt: _ts(d['createdAt']),
    read: (d['read'] ?? false) as bool,
    mode: chatModeFrom(d['mode']),
    system: d['kind'] == 'system',
    evento: (d['evento'] ?? '') as String,
    actor: (d['actor'] ?? '') as String,
    fotoUrl: d['fotoUrl'] as String?,
    unaVez: (d['unaVez'] ?? false) as bool,
    abiertaAt: _ts(d['abiertaAt']),
    caducaAt: _ts(d['caducaAt']),
    caducadaAt: _ts(d['caducadaAt']),
    sharedTitle: d['sharedTitle'] as String?,
    sharedThumbUrl: d['sharedThumbUrl'] as String?,
    sharedKind: d['sharedKind'] as String?,
    audioUrl: d['audioUrl'] as String?,
    audioPath: d['audioPath'] as String?,
    audioMs: ((d['audioMs'] ?? 0) as num).toInt(),
    videoUrl: d['videoUrl'] as String?,
    videoPath: d['videoPath'] as String?,
    videoDuracion: (d['videoDuracion'] ?? 0) as int,
  );
}

/// `incoming`/`accepted` son de la SOLICITUD de mood; `heart`, del corazón,
/// que no espera respuesta y por eso no tiene aviso de vuelta.
/// `etiqueta` es el aviso de "te han etiquetado en una historia". Va aparte de
/// los demás porque es el ÚNICO de esta lista en el que hace falta poder actuar
/// YA: sin aprobación previa, la etiqueta ya está publicada cuando llega el
/// aviso, así que la fila tiene que llevar a quitársela. Ver `home.dart`.
///
/// Un cliente viejo lo lee como `message` (`orElse` de [Notif.fromMap]) y no se
/// rompe: enseña el texto de respaldo que sella el servidor.
enum NotifKind { incoming, accepted, heart, message, expired, etiqueta }

class Notif {
  Notif({
    required this.id,
    required this.kind,
    required this.text,
    required this.at,
    this.read = false,
    this.fromUid,
    this.fromName = '',
    this.mood,
    this.chatId,
    this.tipo = '',
    this.nombre = '',
    this.extracto = '',
    this.fotoId,
    this.grupoId,
    this.cuantosSellados = 0,
  });

  final String id;
  final NotifKind kind;

  /// La frase ya redactada **en castellano** que escribió el servidor. Se sigue
  /// usando, pero sólo como respaldo: ver [tipo].
  final String text;

  /// QUÉ aviso es, en código (`moodRecibido`, `mensajeVoz`…), con [nombre] y
  /// [extracto] como datos sueltos.
  ///
  /// Igual que en el chat: el servidor no sabe en qué idioma lee quien recibe el
  /// aviso, y además el documento se queda guardado. Con el código, la lista de
  /// avisos monta la frase en el idioma de cada uno.
  ///
  /// Vacío en los avisos de antes de este cambio; entonces se pinta [text].
  final String tipo;
  final String nombre, extracto;
  final DateTime at;
  final bool read;
  final String? fromUid, chatId;
  final String fromName;
  final Mood? mood;

  /// La historia de la que habla el aviso. Sólo la llevan los de
  /// `etiquetaRecibida`, y es lo que permite abrirla desde la fila y —lo que
  /// importa— QUITARSE desde ahí mismo, sin tener que ir a buscarla.
  final String? fotoId;

  /// El grupo del que habla el aviso. Lo llevan los seis de grupo
  /// (`grupoInvitacion`, `grupoMensaje`, `grupoUnido`, `grupoExpulsado`,
  /// `grupoAdmin`, `grupoMando`) y es lo que permite abrirlo desde la fila.
  final String? grupoId;

  /// Cuántos sucesos resume este aviso, **según el servidor**.
  ///
  /// No confundir con el `cuantos` de la fila de Avisos: aquél lo cuenta la app
  /// juntando avisos iguales; éste viene sellado dentro del documento porque el
  /// servidor ya los agrupa antes de escribirlo.
  ///
  /// Sólo dos lo traen, y **sólo uno se pinta**:
  ///  · `grupoMensaje` sí — son mensajes que quedan por leer, y el número dice
  ///    cuántos;
  ///  · `grupoUnido` no — «Ana se ha unido, y 3 más» no quiere decir nada. Es
  ///    un hecho, no una cuenta de cosas por hacer. Se sella igual por si algún
  ///    día sirve para medir insistencia.
  final int cuantosSellados;

  static Notif fromMap(String id, Map<String, dynamic> d) => Notif(
    id: id,
    kind: NotifKind.values.firstWhere((k) => k.name == (d['kind'] ?? 'message'), orElse: () => NotifKind.message),
    text: (d['text'] ?? '') as String,
    at: _ts(d['createdAt']) ?? DateTime.now(),
    read: (d['read'] ?? false) as bool,
    fromUid: d['fromUid'] as String?,
    fromName: (d['fromName'] ?? '') as String,
    mood: Mood.fromKey(d['mood'] as String?),
    chatId: d['chatId'] as String?,
    tipo: (d['tipo'] ?? '') as String,
    nombre: (d['nombre'] ?? '') as String,
    extracto: (d['extracto'] ?? '') as String,
    fotoId: d['fotoId'] as String?,
    grupoId: d['grupoId'] as String?,
    cuantosSellados: (d['cuantos'] as num?)?.toInt() ?? 0,
  );
}

class NotifPrefs {
  const NotifPrefs({
    this.onIncoming = true,
    this.onAccepted = true,
    this.onHeart = true,
    this.onMessage = true,
    this.onExpiring = false,
    this.sound = true,
    this.vibration = true,
    this.dndDay = true,
  });

  final bool onIncoming, onAccepted, onHeart, onMessage, onExpiring, sound, vibration, dndDay;

  Map<String, dynamic> toMap() => {
    'onIncoming': onIncoming,
    'onAccepted': onAccepted,
    'onHeart': onHeart,
    'onMessage': onMessage,
    'onExpiring': onExpiring,
    'sound': sound,
    'vibration': vibration,
    'dndDay': dndDay,
  };

  static NotifPrefs fromMap(Map<String, dynamic>? d) {
    if (d == null) return const NotifPrefs();
    return NotifPrefs(
      onIncoming: (d['onIncoming'] ?? true) as bool,
      onAccepted: (d['onAccepted'] ?? true) as bool,
      onHeart: (d['onHeart'] ?? true) as bool,
      onMessage: (d['onMessage'] ?? true) as bool,
      onExpiring: (d['onExpiring'] ?? false) as bool,
      sound: (d['sound'] ?? true) as bool,
      vibration: (d['vibration'] ?? true) as bool,
      dndDay: (d['dndDay'] ?? true) as bool,
    );
  }

  NotifPrefs copyWith({
    bool? onIncoming,
    bool? onAccepted,
    bool? onHeart,
    bool? onMessage,
    bool? onExpiring,
    bool? sound,
    bool? vibration,
    bool? dndDay,
  }) => NotifPrefs(
    onIncoming: onIncoming ?? this.onIncoming,
    onAccepted: onAccepted ?? this.onAccepted,
    onHeart: onHeart ?? this.onHeart,
    onMessage: onMessage ?? this.onMessage,
    onExpiring: onExpiring ?? this.onExpiring,
    sound: sound ?? this.sound,
    vibration: vibration ?? this.vibration,
    dndDay: dndDay ?? this.dndDay,
  );
}

/// Ventana temporal de actividad.
///
/// Se calcula con `users.lastOnline`, que es lo único temporal que la app
/// escribe de verdad de cada persona: lo refresca `touch()` y cada escritura de
/// posición. No hay "visto por última vez" más fino, así que el filtro no
/// promete más de lo que el dato aguanta.
// AQUÍ VIVÍA `ActivityWindow` (Cualquiera · Ahora mismo · Última hora · Hoy),
// el filtro de actividad de la hoja de Cerca. Lo retiró el dueño el
// 21-ago-2026 ("elimina este filtro"), y se ha ido ENTERO —enum, campo y
// predicado— y no sólo su fila: un filtro que se puede aplicar y ya no se
// puede quitar es peor que no tenerlo.
//
// Lo que hacía sigue estando donde importa: `watchNearby` (data/repo.dart)
// descarta por su cuenta a quien lleve más de 24 h sin dar señales. Esto sólo
// afinaba DENTRO de ese día.

/// Extremos del filtro de edad. El tope es **abierto**: al llegar arriba se lee
/// como "60+" y deja de cortar por arriba, para que nadie mayor desaparezca de
/// la lista sin que se haya pedido explícitamente.
///
/// Es el filtro de A QUIÉN VES en Cerca, y sólo tiene sentido en el mundo de
/// los adultos: a un menor Cerca sólo le trae gente de 14 a 17 (lo decide el
/// servidor), y la hoja de filtrar no le enseña este control.
const kEdadMin = kMayoriaEdad, kEdadMax = 60;

/// Radio máximo del producto: 500 m.
const kRadioMax = 500.0;

/// Filtro de Cerca (S22).
///
/// Es un objeto **puro**: sabe decidir por sí mismo si una persona entra o no
/// (`matches`) y cuántos criterios hay puestos (`activeCount`). Está así a
/// propósito — la hoja de filtrar necesita contar en vivo cuánta gente quedaría
/// con un borrador que todavía no se ha aplicado, y eso sólo se puede hacer si
/// el predicado vive fuera de la consulta.
class NearbyFilter {
  const NearbyFilter({
    this.mood,
    this.maxMeters = kRadioMax,
    this.minAge = kEdadMin,
    this.maxAge = kEdadMax,
  });

  final Mood? mood;
  final double maxMeters;

  /// Rango de edad. Sale de `users.birthDate`, obligatorio en el alta. El
  /// suelo es 18 porque es un filtro del mundo de los adultos (ver [kEdadMin]);
  /// en el suelo NO corta, que es lo que deja ver a los menores en el suyo.
  final int minAge, maxAge;

  // AQUÍ VIVÍAN `sameMoodOnly` ("Solo con mi mismo mood") y `onlyWithMood`
  // ("Solo con mood puesto"), y los retiró el dueño el 21-ago-2026: "quita
  // esto". Es su criterio de todo el día — si un filtro se puede desactivar y
  // la pantalla sigue teniendo sentido sin él, sobra.
  //
  // Se BORRAN LOS CAMPOS, no se esconden los interruptores, y ésa es la parte
  // importante: mientras el campo exista, alguien puede quedarse con el filtro
  // puesto y SIN interruptor con el que quitarlo — filtrando en la sombra sin
  // entender por qué no ve a nadie. Es la misma medicina que se aplicó a
  // `activity`, `onlyBluetooth` y `hideSent`.

  /// El tope de edad sólo corta si no está arriba del todo ("60+").
  bool get _topeEdadAbierto => maxAge >= kEdadMax;

  /// Cuántos criterios hay puestos. Es lo que se enseña en el botón de filtrar
  /// y lo que decide si se ofrece "Quitar filtros".
  int get activeCount {
    var n = 0;
    if (mood != null) n++;
    if (maxMeters < kRadioMax) n++;
    if (minAge > kEdadMin || !_topeEdadAbierto) n++;
    return n;
  }

  bool get isEmpty => activeCount == 0;

  /// ¿Entra esta persona?
  ///
  /// `myMood` ya no se usa para nada: lo pedía "solo con mi mismo mood", que se
  /// retiró. Se mantiene en la firma porque lo pasan varias pantallas y
  /// quitarlo es un cambio aparte; no filtra nada.
  ///
  /// Ya no recibe un reloj (`now`): lo pedía el filtro de ACTIVIDAD, que se
  /// retiró. Ningún criterio de los que quedan depende de la hora.
  bool matches(NearbyUser p, {Mood? myMood}) {
    // El Bluetooth manda sobre la distancia: si te ve por el aire estáis en el
    // mismo sitio aunque el GPS diga 200 m. Mismo criterio que la consulta.
    //
    // (El interruptor "Solo por Bluetooth" se retiró de la hoja de filtrar por
    // decisión del dueño, 21-ago-2026, junto con "Ocultar a quien ya envié
    // mood". El Bluetooth sigue mandando aquí; lo que ya no hay es la forma de
    // pedir SÓLO Bluetooth.)
    //
    // Se compara el TRAMO (50/200/500), que es lo único que la app enseña, y
    // no los metros crudos: con metros, un tope corto dejaba pasar a gente cuya
    // fila decía "a 50 m" —el tramo más corto—, y el recuento contradecía a la
    // lista sin que ninguno de los dos estuviera mal.
    if (!p.viaBle && distanceBucketMeters(p.meters) > maxMeters) return false;

    if (mood != null && p.mood != mood) return false;

    // `age` vale 0 cuando no hay fecha de nacimiento (no debería pasar: el alta
    // la exige). Ante la duda no se esconde a nadie por edad desconocida.
    //
    // El suelo NO corta, igual que el techo abierto: sólo se mira el mínimo si
    // se ha subido por encima de [kEdadMin]. Antes cortaba siempre por debajo
    // de 18, y con menores dentro eso dejaba a un menor sin NADIE en Cerca (su
    // lista sólo trae gente de 14 a 17, y el filtro de serie la vaciaba).
    if (p.age > 0) {
      if (minAge > kEdadMin && p.age < minAge) return false;
      if (!_topeEdadAbierto && p.age > maxAge) return false;
    }

    return true;
  }

  NearbyFilter copyWith({
    Mood? mood,
    bool clearMood = false,
    double? maxMeters,
    int? minAge,
    int? maxAge,
  }) => NearbyFilter(
    mood: clearMood ? null : (mood ?? this.mood),
    maxMeters: maxMeters ?? this.maxMeters,
    minAge: minAge ?? this.minAge,
    maxAge: maxAge ?? this.maxAge,
  );
}

/// Una foto subida por alguien.
///
/// Hay dos clases y lo que las separa NO es el fichero, es el **sentido**:
///
///  · `perfil`  — permanente. Es tu galeria: esta ahi hasta que la quites, y
///    una de ellas es la principal (`users.photoUrl`), la que sale de avatar.
///  · `historia` — caduca a las 24 h, como en Instagram. Pasado ese plazo el
///    servidor la borra de verdad (`expireStories`), no se esconde en el
///    cliente.
///
/// Y sobre las historias hay DOS marcas que antes estaban confundidas en una
/// sola y ahora son campos distintos. Confundirlas era el fallo: publicar
/// destacaba, cuando destacar tiene que ser un acto aparte.
///
///  · `archivar` — **sobrevivir a las 24 h, en privado**. La historia deja de
///    ser una historia viva (ya no sale en el anillo ni cuenta como novedad) y
///    no se borra: se queda en TU archivo (S·Archivo), que sólo ves tú. No es
///    un estado que se elija: lo llevan TODAS las historias publicadas desde la
///    app, porque lo tuyo no se tira. El campo existe porque el servidor
///    necesita distinguirlas de las que sí se purgan (las de ver una vez, y las
///    publicadas antes de que esto existiera). Se sella al publicar y no se
///    puede cambiar después: si se pudiera, se rescataría de la purga una
///    historia que ya caducó sin marcar.
///  · `destacada` — **enseñarla en el perfil**, como destacada: círculo, visor
///    a pantalla completa y etiqueta. Es un acto deliberado y posterior (el
///    diamante del visor, el menú de la foto, o meterla en una carpeta de
///    destacados). Publicar NO la marca.
///
/// Una destacada también sobrevive a la purga, igual que antes: lo que se ve en
/// el perfil no se puede borrar por debajo. Pero lo contrario ya no se cumple —
/// archivar no destaca.
enum FotoKind { perfil, historia }

class Foto {
  Foto({
    required this.id,
    required this.userId,
    required this.url,
    required this.path,
    required this.kind,
    this.createdAt,
    this.expiresAt,
    this.principal = false,
    this.destacada = false,
    this.archivar = false,
    this.mood,
    this.moodPropio,
    this.frase = '',
    this.soloCerca = false,
    this.unaVez = false,
    this.musicaTitulo,
    this.musicaUrl,
    this.musicaInicio = 0,
    this.musicaDuracion = 0,
    this.videoUrl,
    this.videoPath,
    this.videoDuracion = 0,
    this.sinSonido = false,
    this.etiquetas = const [],
  });

  final String id, userId, url;

  /// Ruta dentro del bucket (`users/{uid}/perfil/…`). Es lo que borra el
  /// servidor cuando desaparece el apunte, y lo que hace que las reglas de
  /// Storage sepan de quién es el fichero sin mirar metadatos.
  final String path;

  final FotoKind kind;
  final DateTime? createdAt;

  /// Sólo en las historias. Que el campo NO exista en las fotos de perfil es a
  /// propósito: la función programada busca `expiresAt <= ahora` y así se salta
  /// las de perfil sin necesidad de un índice compuesto.
  final DateTime? expiresAt;

  /// Foto principal del perfil (la del avatar). Solo una.
  final bool principal;

  /// La historia se ENSEÑA en el perfil como destacada. Acto deliberado y
  /// posterior a publicarla; publicar no la marca (ver [FotoKind]).
  final bool destacada;

  /// La historia se GUARDA en tu archivo privado cuando caduque, en vez de
  /// borrarse. No la enseña en ningún sitio: el archivo sólo lo ves tú.
  ///
  /// Lo llevan todas las historias publicadas desde la app: no hay interruptor
  /// que lo decida. Se sella al publicar y no se toca después (las reglas no
  /// dejan): poder marcarlo a posteriori sería rescatar de la purga una
  /// historia que ya caducó sin marcar.
  final bool archivar;

  /// Mood con el que se publicó la foto (S71: la rejilla es obligatoria).
  ///
  /// Va en la foto y no se lee del autor a propósito: el mood de una persona
  /// caduca a las 8 h y la historia dura 24, así que a media noche la foto
  /// heredaría un mood que ya no existe — o peor, otro distinto.
  final Mood? mood;

  /// El **mood propio** con el que se publicó, entero: emoji, frase y —si la
  /// hay— la bola compuesta. Ver [MoodPropio].
  ///
  /// Se guarda la COMPOSICIÓN y no una referencia a "Mis moods" a propósito, y
  /// es la única forma de que esto no se rompa: un mood propio se puede editar
  /// y se puede borrar de "Mis moods", y con una referencia la historia se
  /// quedaría apuntando a algo que ya no existe — sin cara y sin frase que
  /// pintar. Copiarlo aquí es lo mismo que hace [mood] con el mood de la app:
  /// una historia es la foto de un momento, y el mood es parte de ese momento.
  ///
  /// `null` en tres casos que no son lo mismo pero se pintan igual: la historia
  /// se publicó con un mood de los seis de la app, se publicó antes de que esto
  /// se guardara, o el que la publicó no tenía mood propio. Quien pinta cae
  /// entonces al [mood] de la foto (ver `historia.dart`).
  final MoodPropio? moodPropio;

  /// Frase opcional que acompaña a la foto (S71).
  final String frase;

  /// "Solo para quien está cerca": la foto sólo se enseña a menos de 500 m,
  /// el mismo radio que Cerca.
  final bool soloCerca;

  /// Historia **de ver una vez**: cada persona la abre una sola vez y no hay
  /// miniatura que pintar. No tiene `url` — los bytes no pasan por el cliente
  /// que la sube ni se sirven por una URL con token, salen sólo de la callable
  /// `abrirHistoriaUnaVez`. Es el mismo mecanismo que la foto de ver una vez
  /// del chat, y por el mismo motivo (ver el README).
  final bool unaVez;

  /// Música de fondo (S·Pixabay Music), opcional. `musicaUrl` es el mp3 de
  /// vista previa que da la API de Pixabay (gratis, libre de derechos);
  /// `musicaInicio` y `musicaDuracion` son el fragmento elegido, en segundos,
  /// que es lo que suena en bucle mientras dura la diapositiva.
  final String? musicaTitulo, musicaUrl;
  final int musicaInicio, musicaDuracion;

  /// VÍDEO. `url` sigue siendo obligatorio y lleva **la portada** (un fotograma
  /// del vídeo, subido como imagen normal); `videoUrl` sólo lo llevan los
  /// vídeos. Se hace así a propósito y no al revés: todos los visores que hoy
  /// existen pintan `url` como imagen, así que un vídeo publicado antes de que
  /// sepan reproducirlo se ve como una foto fija — feo, pero no roto. El día
  /// que el visor sepa, mira `esVideo` y cambia la imagen por el reproductor.
  ///
  /// `videoPath` es la ruta en el bucket del fichero de vídeo, igual que `path`
  /// lo es de la portada: es lo que le dice al servidor qué segundo fichero
  /// tiene que borrar cuando desaparece el apunte (ver `onFotoDeleted`).
  final String? videoUrl, videoPath;

  /// Duración del vídeo en segundos, para pintar el contador sin tener que
  /// cargar el fichero. 0 = no se sabe (o no es un vídeo).
  final int videoDuracion;

  /// El vídeo se publicó **silenciado a propósito**.
  ///
  /// Es una decisión de quien publica, no una propiedad del fichero: el mp4
  /// conserva su audio y lo que se apaga es el volumen al verlo. Va aparte de
  /// la música porque son dos cosas distintas que hasta hoy se confundían — la
  /// única forma de callar un vídeo era ponerle una canción encima, así que
  /// quien había grabado la conversación de la mesa de al lado no tenía salida
  /// salvo publicar con música que no quería.
  ///
  /// Falso en todas las historias de antes de esto, que es lo mismo que "suena
  /// como se grabó".
  final bool sinSonido;

  /// **Quién sale etiquetado**, por uid. Es el ESPEJO de la colección
  /// `etiquetas`, y lo escribe SÓLO el servidor (`onEtiquetaCreada` /
  /// `onEtiquetaBorrada` en firebase/functions/etiquetas.js): las reglas
  /// prohíben el campo al crear la foto y el `update` del cliente sólo deja
  /// `principal` y `destacada`.
  ///
  /// Por qué el espejo y no una consulta a `etiquetas`: quien MIRA la historia
  /// no puede leer esa colección —sólo la leen las dos partes de cada
  /// etiqueta—, y aunque pudiera, una consulta por foto en el visor sería una
  /// lectura más por diapositiva. Aquí viene ya dentro del documento que el
  /// visor ya se ha bajado.
  ///
  /// Se guardan UIDS y no nombres a propósito: un nombre copiado se queda viejo
  /// en cuanto esa persona se lo cambia. El visor resuelve la ficha por uid
  /// (`fichaDeProvider`, que cachea), igual que hace la lista de avisos.
  ///
  /// Vacío en todas las historias de antes de esta función, que es lo mismo que
  /// "no hay nadie etiquetado".
  final List<String> etiquetas;

  bool get tieneMusica => (musicaUrl ?? '').isNotEmpty;

  /// La historia es un VÍDEO. Quien pinte `url` sin mirar esto sigue viendo la
  /// portada, que es justo lo que se busca.
  bool get esVideo => (videoUrl ?? '').isNotEmpty;

  bool get esHistoria => kind == FotoKind.historia;

  /// Historia todavía viva. En el emulador no corre pub/sub y la programada no
  /// dispara, así que el cliente no puede fiarse sólo de que el documento
  /// exista — mismo criterio que `AppUser.activeMood`. No es esconder nada: el
  /// borrado de verdad lo hace el servidor; esto sólo evita enseñar algo que ya
  /// no vale.
  bool get viva {
    final e = expiresAt;
    return esHistoria && e != null && e.isAfter(DateTime.now());
  }

  // Aquí vivía `esDestacadaCaducada` (`esHistoria && destacada && !viva`). Se
  // ha quitado: no lo llamaba nadie y su explicación decía que la historia
  // sobrevive "por estar destacada", que ya sólo es media verdad — también
  // sobrevive por `archivar`. Es exactamente la condición SIN `!archivar` que
  // provocó el aviso rojo que asustaba, esperando a que alguien la reutilizara
  // y repitiera el fallo. Lo que hay que mirar es [enArchivo], justo debajo.

  /// Historia caducada que sobrevive **en el archivo** porque se publicó
  /// marcada para guardarla. Es lo que hace que quitarla de destacadas no sea
  /// irreversible: sigue estando, sólo deja de enseñarse.
  bool get enArchivo => esHistoria && archivar && !viva;

  /// Cuánto le queda, para el "12 h" del círculo. Recibe el
  /// `AppLocalizations` porque el modelo no tiene contexto (ver docs/i18n.md).
  String restante(AppLocalizations t) {
    final e = expiresAt;
    if (e == null) return "";
    final m = e.difference(DateTime.now()).inMinutes;
    if (m <= 0) return t.storyHighlighted;
    if (m < 60) return t.timeLeftMinutes(m);
    return t.timeLeftHours((m / 60).floor());
  }

  static Foto fromMap(String id, Map<String, dynamic> d) => Foto(
    id: id,
    userId: (d['userId'] ?? '') as String,
    url: (d['url'] ?? '') as String,
    path: (d['path'] ?? '') as String,
    kind: d['kind'] == 'historia' ? FotoKind.historia : FotoKind.perfil,
    createdAt: _ts(d['createdAt']),
    expiresAt: _ts(d['expiresAt']),
    principal: (d['principal'] ?? false) as bool,
    destacada: (d['destacada'] ?? false) as bool,
    archivar: (d['archivar'] ?? false) as bool,
    mood: Mood.fromKey(d['mood'] as String?),
    moodPropio: MoodPropio.fromMap(d['moodPropio']),
    frase: (d['frase'] ?? '') as String,
    soloCerca: (d['soloCerca'] ?? false) as bool,
    unaVez: (d['unaVez'] ?? false) as bool,
    musicaTitulo: d['musicaTitulo'] as String?,
    musicaUrl: d['musicaUrl'] as String?,
    musicaInicio: (d['musicaInicio'] ?? 0) as int,
    musicaDuracion: (d['musicaDuracion'] ?? 0) as int,
    videoUrl: d['videoUrl'] as String?,
    videoPath: d['videoPath'] as String?,
    videoDuracion: (d['videoDuracion'] ?? 0) as int,
    sinSonido: (d['sinSonido'] ?? false) as bool,
    // Lo que venga que no sea una lista de textos se cae en silencio: el visor
    // enseña lo que hay antes que romperse entero por un campo raro.
    etiquetas: (d['etiquetas'] is List)
        ? (d['etiquetas'] as List).whereType<String>().where((u) => u.isNotEmpty).toList()
        : const <String>[],
  );
}

/// Alguien que ha visto tu historia (S·Vistas). `at` es cuándo, y sólo lo
/// puede leer el dueño de la historia — ver `firestore.rules`.
class VistaHistoria {
  const VistaHistoria({required this.uid, required this.nombre, this.photoUrl, this.at});

  final String uid, nombre;
  final String? photoUrl;
  final DateTime? at;

  static VistaHistoria fromMap(String uid, Map<String, dynamic> d) => VistaHistoria(
    uid: uid,
    nombre: (d['nombre'] ?? '') as String,
    photoUrl: d['photoUrl'] as String?,
    at: _ts(d['at']),
  );
}

/// Alguien que le ha dado **me gusta** a tu historia (S·MeGusta).
///
/// Es primo hermano de `VistaHistoria` a propósito: se guarda igual (una
/// subcolección de `fotos/{id}`, un documento por persona, con nombre y foto ya
/// copiados para no tener que leer su ficha al pintar la lista) y sólo lo lee
/// el dueño de la historia — ver `firestore.rules`.
///
/// No confundir con el CORAZÓN de la ficha (`giveHeart`), que es anónimo, va a
/// la persona y no a una foto, y sólo cuenta. Éste lleva remite y es por
/// historia.
class MeGustaHistoria {
  const MeGustaHistoria({required this.uid, required this.nombre, this.photoUrl, this.at});

  final String uid, nombre;
  final String? photoUrl;
  final DateTime? at;

  static MeGustaHistoria fromMap(String uid, Map<String, dynamic> d) => MeGustaHistoria(
    uid: uid,
    nombre: (d['nombre'] ?? '') as String,
    photoUrl: d['photoUrl'] as String?,
    at: _ts(d['at']),
  );
}

/// Un "destacado" con nombre: una colección propia de historias del usuario,
/// como los highlights de Instagram. Vive en la colección `destacados`, ligada
/// al dueño, y sólo referencia `fotoIds` de historias que YA están marcadas
/// `destacada` (ver `Foto`) — agrupar es una capa encima del archivo de
/// siempre, no un almacén de fotos aparte.
class Destacado {
  const Destacado({
    required this.id,
    required this.userId,
    required this.nombre,
    this.portadaFotoId,
    this.portadaUrl,
    this.portadaFotoUrl,
    this.fotoIds = const [],
    this.createdAt,
    this.archivada = false,
  });

  final String id, userId, nombre;

  /// Foto que hace de portada del círculo. `null` = se usa la primera de
  /// `fotoIds` que siga existiendo.
  final String? portadaFotoId;

  /// Portada COMPUESTA por el usuario: la imagen que sale del editor de portada
  /// (encuadre dentro del círculo, giro y fotos superpuestas), ya renderizada a
  /// PNG y subida a Storage. Manda sobre `portadaFotoId`.
  ///
  /// Se guarda la imagen YA COMPUESTA y no los parámetros de la composición a
  /// propósito: el círculo se pinta en tres sitios distintos (la fila del
  /// perfil, la pantalla de edición y el "Compartir en…", que además la manda
  /// fuera de la app como bytes) y con parámetros los tres tendrían que
  /// reinterpretarlos igual — el primero que se olvidara enseñaría otra cosa.
  /// Con un PNG, lo que se ve es lo que hay.
  final String? portadaUrl;

  /// La URL de la historia que hace de portada, **ya resuelta y guardada aquí**.
  ///
  /// Existe porque `portadaFotoId` sola no basta para pintar: quien pinta la
  /// fila tiene que encontrar esa historia entre las que ha cargado, y si no
  /// está (todavía no ha llegado el stream, se sacó del grupo, se borró) el
  /// destacado sale SIN portada — que es de donde venía la estrella gris. Con
  /// la URL dentro del documento, un destacado siempre tiene algo que enseñar.
  ///
  /// La escriben `Repo.crearDestacado` y `Repo.actualizarFotosDestacado` solas:
  /// nadie tiene que acordarse. Manda menos que `portadaUrl` (la compuesta) y
  /// más que buscar la foto por id.
  final String? portadaFotoUrl;
  final List<String> fotoIds;
  final DateTime? createdAt;

  /// Archivado: sigue existiendo (no se pierden las historias ni el nombre)
  /// pero no se pinta en la fila del perfil. Es reversible, a diferencia de
  /// borrarlo.
  final bool archivada;

  static Destacado fromMap(String id, Map<String, dynamic> d) => Destacado(
    id: id,
    userId: (d['userId'] ?? '') as String,
    nombre: (d['nombre'] ?? '') as String,
    portadaFotoId: d['portadaFotoId'] as String?,
    portadaUrl: d['portadaUrl'] as String?,
    portadaFotoUrl: d['portadaFotoUrl'] as String?,
    fotoIds: List<String>.from((d['fotoIds'] ?? const []) as List),
    createdAt: _ts(d['createdAt']),
    archivada: (d['archivada'] ?? false) as bool,
  );

  Map<String, dynamic> toMap() => {
    'userId': userId,
    'nombre': nombre,
    if (portadaFotoId != null) 'portadaFotoId': portadaFotoId,
    if (portadaUrl != null) 'portadaUrl': portadaUrl,
    if (portadaFotoUrl != null) 'portadaFotoUrl': portadaFotoUrl,
    'fotoIds': fotoIds,
    'archivada': archivada,
  };
}

/// Tope del nombre de un destacado. Mismo criterio que el resto de textos
/// libres cortos, comprobado también en `firestore.rules`.
const kDestacadoNombreMaxLen = 24;

/// Lo que dura una historia. 24 h, como las de Instagram.
const kHistoriaDura = Duration(hours: 24);

/// Lo que puede durar un VÍDEO grabado con el disparador (mantener pulsado).
/// Es el mismo tope que ya aplica la cámara con su aro de progreso; vive aquí
/// para que la capa de datos y la pantalla no puedan discrepar.
const kVideoDura = Duration(seconds: 20);

/// Lo que aguanta una foto de **ver una vez** sin que nadie la abra.
///
/// 24 h, el mismo plazo que la historia y que la red de seguridad del modo
/// temporal (`purgeEphemeralMessages`). Se elige así a propósito: en esta app
/// ya hay un solo plazo que aprenderse, y meter un segundo ("las de ver una
/// vez son 6 h") sólo añadiría reglas que nadie recuerda. Y encaja con el
/// producto: moodi es para cuando sales, así que una foto mandada a las tres
/// de la madrugada tiene que seguir ahí cuando el otro despierte — pero no al
/// día siguiente por la noche.
const kUnaVezDura = Duration(hours: 24);

/// Tope de la foto de ver una vez. Es más bajo que el de las demás (8 MB)
/// porque estos bytes NO van a Storage desde el móvil: suben y bajan dentro de
/// una callable, y ahí el tope duro son 10 MB ya en base64 (≈ +33 %). Con 4 MB
/// el peor caso se queda en ~5,4 MB y aún sobra sitio. Una foto de móvil ya
/// reescalada a 1440 px pesa muy por debajo de eso.
const kUnaVezMaxBytes = 4 * 1024 * 1024;
