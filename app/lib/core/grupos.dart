/// **Los grupos: modelo y reglas del nombre.**
///
/// Un grupo de moodi es una conversación de varias personas que **dura**
/// (decisión del dueño, 21‑ago‑2026). Nombre, un mood que le da color, y de 2 a
/// 30 personas. Se entra sólo aceptando una invitación y se sale siempre, en
/// silencio. El diseño entero, con el porqué de cada cosa, está en
/// `docs/grupos.md`.
///
/// **Aquí NO hay ni un campo de ubicación, y no es un olvido.** El diseño
/// anterior anclaba el grupo a un punto; en un grupo permanente eso es un
/// `lat`/`lng` sellado para siempre en un documento que leen treinta personas, y
/// basta con que el grupo se llame «Los de casa» para que ese punto sea la casa
/// de alguien. El sitio vuelve en la fase 3 y vive en `sesionesGrupo`, un
/// documento aparte que caduca solo. Ver `docs/grupos.md` §3.2.
///
/// **Tampoco hay lista de miembros.** El documento del grupo lleva sólo
/// `miembrosCount`: un array de uids es tan legible como el documento que lo
/// contiene, y la pertenencia se comprueba con `exists()` sobre
/// `miembrosGrupo/{grupoId}_{uid}`. Las caras las sirve la invocable
/// `miembrosDeGrupo`. Ver `docs/grupos.md` §5.1.
library;

import 'models.dart';
import 'moderacion.dart';
import 'mood.dart';

/// Tope del nombre. Corto a propósito: es una fila de una lista, y un nombre
/// que no cabe se lee peor que uno que no se ha podido escribir entero.
const int kGrupoNombreMaxLen = 40;

/// Mínimo, para que «   » no sea un nombre.
const int kGrupoNombreMinLen = 2;

/// Tope de la descripción. Larga —es donde se explica de qué va el grupo— pero
/// no infinita: por encima de esto ya no se lee, se hojea.
const int kGrupoDescripcionMaxLen = 200;

/// Tope de gente. **No es un número redondo por gusto**: por encima de esto un
/// grupo deja de ser un grupo y es un canal, y eso es otro producto con otras
/// reglas. Lo aplica el servidor en transacción — una regla no puede contar
/// documentos.
const int kGrupoMaxMiembros = 30;

/// Administradores además del creador.
const int kGrupoMaxAdmins = 5;

/// **Cuánta gente se puede elegir DE GOLPE al crear.** Menos que el tope total
/// (`kGrupoMaxMiembros`), y a propósito:
///
///  · deja sitio para añadir después, que es lo normal — un grupo que nace en el
///    tope no admite a nadie más y hay que echar a alguien para invitar;
///  · una tanda de 20 invitaciones y 20 avisos en una sola invocable es trabajo
///    acotado; 30 empieza a ser una llamada larga que puede caducar a medias;
///  · y con más de veinte marcados, la propia pantalla de elegir deja de ser
///    usable: la tira de caras no cabe y ya no sabes a quién has puesto.
const int kGrupoMaxAlCrear = 20;

/// **Y el mínimo es UNO.** «Un grupo se crea con gente» (dueño, 21-ago-2026):
/// crear uno vacío para invitar después no es como lo espera nadie.
const int kGrupoMinAlCrear = 1;

/// Grupos vivos por persona. Red contra la lista inmanejable y contra el abuso.
const int kGrupoMaxPorPersona = 50;

/// Días sin un solo mensaje antes de que el grupo se duerma y salga de la lista
/// de Chat. Ver `docs/grupos.md` §3.1: 30 y no 7 porque un grupo que queda una
/// vez al mes no está muerto, está descansando.
const int kGrupoDiasParaDormir = 30;

/// Por qué falla un nombre de grupo. La pantalla lo traduce; aquí sólo el caso.
enum FalloNombreGrupo {
  /// Vacío o demasiado corto.
  corto,

  /// Pasa de [kGrupoNombreMaxLen].
  largo,

  /// Lleva una arroba. **No es una manía de formato**: «los que odian a @ana» es
  /// un ataque dirigido, con nombre y apellidos, en un texto público. Ver
  /// `docs/grupos.md` §4.2.
  arroba,

  /// El filtro de palabras lo ha tumbado. La pantalla avisa; el servidor decide
  /// (`onGrupoModerado`), que es el reparto de siempre en este proyecto.
  malsonante,
}

/// Revisa un nombre de grupo. `null` = adelante.
///
/// Se llama desde la pantalla para poder avisar mientras se escribe, y **la
/// misma comprobación la repite el servidor**: si sólo viviera aquí, un cliente
/// hecho a mano publicaría lo que quisiera.
FalloNombreGrupo? revisaNombreGrupo(String nombre) {
  final n = nombre.trim();
  if (n.length < kGrupoNombreMinLen) return FalloNombreGrupo.corto;
  if (n.length > kGrupoNombreMaxLen) return FalloNombreGrupo.largo;
  // La arroba se busca a pelo y no con `normalizaArroba`: lo que se prohíbe es
  // el signo, apunte a una arroba que existe o no. «@ana» y «@ana_2» son la
  // misma clase de mensaje aunque una de las dos no sea de nadie.
  if (n.contains('@')) return FalloNombreGrupo.arroba;
  if (!revisaTexto(n).publicable) return FalloNombreGrupo.malsonante;
  return null;
}

/// El mood a partir de su clave guardada. Sin clave o con una clave que ya no
/// existe sale [Mood.buenRollo], que es el neutro del catálogo: un grupo sin
/// color se pinta gris y parece roto.
Mood moodDeClave(Object? clave) => Mood.values.firstWhere(
      (m) => m.key == clave,
      orElse: () => Mood.buenRollo,
    );

/// **Un grupo, tal y como lo ve quien está dentro.**
class Grupo {
  const Grupo({
    required this.id,
    required this.nombre,
    required this.mood,
    required this.creador,
    this.admins = const [],
    this.miembrosCount = 0,
    this.fotoUrl,
    this.descripcion = '',
    this.lastMessage = '',
    this.lastSender,
    this.lastUpdate,
    this.unread = 0,
    this.dormido = false,
    this.createdAt,
  });

  final String id, nombre, creador;
  final Mood mood;

  /// Quién manda además del creador. Corto (tope [kGrupoMaxAdmins]) y sólo lo
  /// escribe el servidor.
  final List<String> admins;

  /// Cuántos son. **No hay lista**: ver la cabecera de este fichero.
  final int miembrosCount;

  /// La foto del grupo. Sin ella se pinta la inicial sobre el color del mood,
  /// que es lo que hacían todos hasta ahora — y por eso en la lista de Chat
  /// todos los grupos se veían iguales.
  final String? fotoUrl;

  /// De qué va el grupo. **Texto público que ven treinta personas**, así que
  /// pasa por el filtro de palabras, no admite arrobas y es denunciable con el
  /// mismo umbral que el nombre y la foto (`onDenunciaGrupo`).
  final String descripcion;

  final String lastMessage;
  final String? lastSender;
  final DateTime? lastUpdate;
  final int unread;

  /// 30 días sin un solo mensaje. Sale de la lista de Chat y se va a «Grupos
  /// dormidos»; **vuelve solo** en cuanto alguien escribe. No se borra nada.
  final bool dormido;

  /// Cuándo se creó. Hace falta para **ordenarlo en la lista de Chat cuando aún
  /// no tiene ningún mensaje**: crear el grupo es el último acontecimiento que
  /// ha tenido, así que es su marca de tiempo. Sin esto, un grupo recién creado
  /// se quedaba sin fecha y acababa al fondo de la lista o flotando arriba.
  final DateTime? createdAt;

  /// **Por qué se ordena este grupo en la lista de Chat.**
  ///
  /// El último mensaje si lo hay; si no, cuándo se creó. Es lo que permite que
  /// un grupo sea **un chat más**: entra en la misma lista, por hora, y sube o
  /// baja según lo que pase dentro. Un bloque fijo arriba hacía que un grupo de
  /// pruebas sin un solo mensaje saliera por encima de alguien que acababa de
  /// escribir, que es justo lo que chirriaba.
  DateTime? get cuando => lastUpdate ?? createdAt;

  /// ¿Manda esta persona? El creador siempre; los administradores, mientras lo
  /// sean. **El creador no es expulsable por nadie** — es la asimetría que
  /// impide el golpe de estado de tres administradores contra uno
  /// (`docs/grupos.md` §3.3).
  bool manda(String? uid) =>
      uid != null && (uid == creador || admins.contains(uid));

  bool esCreador(String? uid) => uid != null && uid == creador;

  static Grupo fromMap(String id, Map<String, dynamic> d) => Grupo(
        id: id,
        nombre: (d['nombre'] ?? '') as String,
        mood: moodDeClave(d['mood']),
        creador: (d['creador'] ?? '') as String,
        admins: List<String>.from((d['admins'] as List?) ?? const []),
        miembrosCount: ((d['miembrosCount'] ?? 0) as num).toInt(),
        fotoUrl: d['fotoUrl'] as String?,
        descripcion: (d['descripcion'] ?? '') as String,
        lastMessage: (d['lastMessage'] ?? '') as String,
        lastSender: d['lastSender'] as String?,
        lastUpdate: _fecha(d['lastUpdate']),
        unread: 0,
        dormido: (d['dormido'] ?? false) as bool,
        createdAt: _fecha(d['createdAt']),
      );

  Grupo conUnread(int n) => Grupo(
        id: id,
        nombre: nombre,
        mood: mood,
        creador: creador,
        admins: admins,
        miembrosCount: miembrosCount,
        fotoUrl: fotoUrl,
        descripcion: descripcion,
        lastMessage: lastMessage,
        lastSender: lastSender,
        lastUpdate: lastUpdate,
        unread: n,
        dormido: dormido,
        createdAt: createdAt,
      );
}

/// **Una invitación.** Es una OFERTA, no una entrada: no estás dentro hasta que
/// la aceptas, y aceptarla es escribir tu propia pertenencia (ver
/// `docs/grupos.md` §4.1).
///
/// Lleva **copias** del nombre, el mood y cuántos son, selladas por el servidor
/// al crearla. No es duplicar por duplicar: quien recibe la invitación **no es
/// miembro todavía**, así que las reglas no le dejan leer el grupo, y sin estas
/// copias la tarjeta de la invitación no podría decir ni a qué grupo te invitan.
/// Es el mismo patrón que `autorPrivado` en las fotos.
class InvitacionGrupo {
  const InvitacionGrupo({
    required this.grupoId,
    required this.de,
    required this.para,
    required this.nombre,
    required this.mood,
    this.deNombre = '',
    this.fotoUrl,
    this.descripcion = '',
    this.miembrosCount = 0,
    this.rechazada = false,
    this.createdAt,
  });

  final String grupoId, de, para, nombre;
  final Mood mood;

  /// **El retrato del grupo**, copiado por el servidor al invitarte: quién te
  /// invita, la foto y de qué va.
  ///
  /// No es duplicar por duplicar. Un invitado **no puede leer `grupos/{g}` ni
  /// sus mensajes** —las reglas los cierran a los miembros—, así que sin estas
  /// copias la invitación no podría decirte ni a qué grupo te invitan. Y decidir
  /// a ciegas es peor que no decidir.
  ///
  /// El precio de copiar es que se quede vieja, y se paga: cuando el grupo se
  /// renombra, cambia de foto o se le retira algo por denuncia, el servidor
  /// refresca las invitaciones pendientes (`refrescaInvitaciones`).
  final String deNombre, descripcion;
  final String? fotoUrl;

  final int miembrosCount;

  /// Rechazada. **No se borra al rechazarla**, y ahí está la gracia: mientras
  /// exista en este estado nadie de ese grupo puede volver a invitarte. Es lo
  /// que corta el «te invito cuarenta veces» (`docs/grupos.md` §3.3).
  final bool rechazada;

  final DateTime? createdAt;

  static InvitacionGrupo fromMap(String id, Map<String, dynamic> d) =>
      InvitacionGrupo(
        grupoId: (d['grupoId'] ?? '') as String,
        de: (d['de'] ?? '') as String,
        para: (d['para'] ?? '') as String,
        nombre: (d['nombre'] ?? '') as String,
        mood: moodDeClave(d['mood']),
        deNombre: (d['deNombre'] ?? '') as String,
        fotoUrl: d['fotoUrl'] as String?,
        descripcion: (d['descripcion'] ?? '') as String,
        miembrosCount: ((d['miembrosCount'] ?? 0) as num).toInt(),
        rechazada: d['estado'] == 'rechazada',
        createdAt: _fecha(d['createdAt']),
      );
}

/// **Una cara del grupo**: quien está dentro y quien está pendiente de
/// contestar. La sirve la invocable `miembrosDeGrupo`, nunca una consulta — el
/// documento del grupo no lleva la lista de uids (ver la cabecera del fichero).
///
/// Lleva nombre y foto y **nada más**. Ni ciudad ni posición: dentro de un grupo
/// no se enseña dónde está nadie.
class FichaMiembro {
  const FichaMiembro({
    required this.uid,
    required this.name,
    this.photoUrl,
    this.mood,
    this.esCreador = false,
    this.esAdmin = false,
    this.pendiente = false,
  });

  final String uid, name;
  final String? photoUrl;

  /// Su mood de hoy, o `null` si se le ha caducado. **Caducado cuenta como no
  /// tener**: es el mismo criterio de `AppUser.activeMood` y de `tieneMood` en
  /// las reglas. Enseñar el mood de ayer sería mentir, porque en moodi no tener
  /// mood significa algo.
  final Mood? mood;

  final bool esCreador, esAdmin;

  /// Invitado pero aún sin contestar. **La pantalla lo pinta apagado y con su
  /// reloj**: la cara está desde el primer segundo —así crear un grupo se siente
  /// como «los he añadido»— pero sin decir que está dentro cuando no lo está.
  /// Ver `docs/grupos.md` §3.4.
  final bool pendiente;

  static FichaMiembro fromMap(Map<String, dynamic> d) => FichaMiembro(
        uid: (d['uid'] ?? '') as String,
        name: (d['name'] ?? '') as String,
        photoUrl: d['photoUrl'] as String?,
        mood: Mood.fromKey(d['mood'] as String?),
        esCreador: (d['esCreador'] ?? false) as bool,
        esAdmin: (d['esAdmin'] ?? false) as bool,
        pendiente: (d['pendiente'] ?? false) as bool,
      );
}

/// **A quién conoces de un grupo al que te invitan.**
///
/// Es la única información sobre quién está dentro que se le puede dar a quien
/// todavía no es miembro, y por eso la calcula el servidor: son los miembros
/// que **ya están en tu vida** (les sigues, te siguen, o habláis). No revela a
/// nadie nuevo — de un grupo de treinta con un solo conocido, sabrás que está
/// ese uno y nada más. Ver `conocidosEnGrupo` en `firebase/functions/grupos.js`.
class ConocidosGrupo {
  const ConocidosGrupo(this.caras, this.total);

  final List<FichaMiembro> caras;

  /// Cuántos conocidos hay en total (las caras son sólo las tres primeras).
  final int total;

  static const vacio = ConocidosGrupo([], 0);
}

/// **Un mensaje del grupo, con lo suyo de la CITA.**
///
/// Envuelve a [Message] en vez de ampliarlo: `core/models.dart` lo tocan varios
/// agentes a la vez y meter tres campos que sólo usan los grupos allí es pedir
/// un conflicto. Todo lo demás del mensaje se lee de [m].
///
/// **La cita se guarda COPIADA**, no resuelta: si se resolviera leyendo el
/// mensaje citado, cada burbuja con cita costaría una lectura y un hilo con
/// veinte respuestas serían veinte por repintado. Es el mismo patrón que
/// `autorPrivado` en las fotos.
///
/// El precio de copiar —la cita no cambia si el original se edita o se borra—
/// **aquí es lo correcto**: una cita es lo que se dijo entonces. Ver
/// `firebase/grupos-mensajes.rules.borrador`.
class MensajeGrupo {
  const MensajeGrupo(this.m, {this.respondeA, this.respondeTexto = '', this.respondeAutor = ''});

  final Message m;

  /// El id del mensaje citado, o `null` si este mensaje no responde a nada.
  final String? respondeA;

  /// La copia corta de lo que decía (tope 120, que lo impone la regla) y de
  /// quién lo dijo.
  final String respondeTexto, respondeAutor;

  bool get responde => respondeA != null && respondeA!.isNotEmpty;

  static MensajeGrupo fromMap(String id, Map<String, dynamic> d) => MensajeGrupo(
        Message.fromMap(id, d),
        respondeA: d['respondeA'] as String?,
        respondeTexto: (d['respondeTexto'] ?? '') as String,
        respondeAutor: (d['respondeAutor'] ?? '') as String,
      );
}

/// Lo que hace falta para citar un mensaje al responderlo. Lo arma la pantalla
/// al elegir «Responder» y viaja hasta `enviarAGrupo`.
class CitaGrupo {
  const CitaGrupo({required this.id, required this.texto, required this.autor});

  final String id, texto, autor;

  /// El tope lo impone la regla (120), **y no es cosmético**: sin él,
  /// `respondeTexto` sería un segundo campo de texto libre de 1000 caracteres
  /// por mensaje, o sea una puerta para saltarse la moderación, que mira `text`.
  /// Se recorta aquí para que el servidor no tenga que denegar nada.
  String get textoRecortado =>
      texto.length <= 120 ? texto : '${texto.substring(0, 119)}…';

  String get autorRecortado =>
      autor.length <= 60 ? autor : autor.substring(0, 60);
}

/// Las fechas llegan como `Timestamp` de Firestore, pero este fichero no importa
/// `cloud_firestore` a propósito: es `core/`, lo usan las pruebas y no tiene por
/// qué arrastrar el SDK. `toDate()` por pato.
DateTime? _fecha(Object? v) {
  if (v == null) return null;
  try {
    return (v as dynamic).toDate() as DateTime;
  } catch (_) {
    return null;
  }
}
