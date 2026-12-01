/// **Los grupos, del lado de los datos.**
///
/// Va en una **extensión sobre `Repo`** y en `Provider` propios, no dentro de
/// `data/repo.dart` ni de `state.dart`. No es preferencia de estilo: esos dos
/// ficheros los está tocando media plantilla ahora mismo y meter 200 líneas
/// dentro es garantizar un conflicto. Una extensión da exactamente la misma
/// llamada (`ref.read(repoProvider).crearGrupo(...)`) sin tocar el fichero.
///
/// El diseño está en `docs/grupos.md`. Los dos invariantes que se notan aquí:
///
///  · **«¿En qué grupos estoy?» es `where('uid','==',yo)` sobre
///    `miembrosGrupo`** — una igualdad, CERO `get`, sin tope de documentos. Con
///    una subcolección sería una consulta de grupo de colecciones cuya regla
///    tendría que abrir el grupo padre por cada documento devuelto, o sea el
///    tope de 10 y la lista vacía. Ya pasó con la tira de historias.
///  · **El grupo no lo crea el cliente.** Ni el grupo, ni la invitación, ni el
///    veto, ni los administradores: todo eso pasa por una invocable, porque hay
///    que moderar, contar y sellar en la misma transacción.
library;

import 'dart:async';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/backend.dart';
import '../core/grupos.dart';
import '../core/models.dart';
import '../core/mood.dart';
import '../state.dart';
import 'repo.dart';

extension GruposRepo on Repo {
  /// Los grupos en los que estoy, ya resueltos y ordenados por actividad.
  ///
  /// Dos saltos, y el primero es el barato: la lista de mis pertenencias (una
  /// igualdad, cero `get` en las reglas) y luego el documento de cada grupo, que
  /// es un `get` suelto por grupo — no una consulta de lista, así que el tope de
  /// 10 no aplica. Es exactamente lo que ya hace `watchChats()` yendo a buscar
  /// la ficha del otro de cada conversación.
  ///
  /// **Los dormidos se quedan fuera.** Un grupo sin un mensaje en 30 días sale
  /// de la lista de Chat y se va a su cajón; vuelve solo en cuanto alguien
  /// escribe, porque el servidor le quita la marca. Ver `docs/grupos.md` §3.1.
  Stream<List<Grupo>> watchGrupos({bool dormidos = false}) {
    final u = uid;
    if (u == null) return Stream.value(const []);
    return db
        .collection('miembrosGrupo')
        .where('uid', isEqualTo: u)
        .snapshots()
        .asyncMap((s) async {
      final out = <Grupo>[];
      for (final m in s.docs) {
        final gid = (m.data()['grupoId'] ?? '') as String;
        if (gid.isEmpty) continue;
        final g = await db.doc('grupos/$gid').get();
        final d = g.data();
        if (d == null) continue;
        if (((d['dormido'] ?? false) as bool) != dormidos) continue;
        final sinLeer = ((d['unread'] as Map?)?[u] ?? 0) as num;
        out.add(Grupo.fromMap(g.id, d).conUnread(sinLeer.toInt()));
      }
      // Por el último acontecimiento: el último mensaje, o cuándo se creó si
      // todavía no hay ninguno. Ver `Grupo.cuando`.
      out.sort((a, b) =>
          (b.cuando ?? DateTime(0)).compareTo(a.cuando ?? DateTime(0)));
      return out;
    });
  }

  /// Un grupo suelto, en vivo. Lo usa su pantalla: de aquí cuelgan la cabecera y
  /// quién manda, y esos cambian sin que llegue ningún mensaje (te nombran
  /// administrador, alguien renombra el grupo). Está aparte de [watchGrupos]
  /// por lo mismo que `watchChatMode` está aparte de `watchChats`: esa lista
  /// encadena un `get` por grupo con `asyncMap`, que es secuencial, y entre que
  /// el servidor escribe y la lista vuelve a emitir pasan segundos.
  Stream<Grupo?> watchGrupo(String grupoId) =>
      db.doc('grupos/$grupoId').snapshots().map(
            (s) => s.data() == null ? null : Grupo.fromMap(s.id, s.data()!),
          );

  Stream<List<MensajeGrupo>> watchMensajesGrupo(String grupoId) => db
      .collection('grupos/$grupoId/mensajes')
      .orderBy('createdAt')
      .snapshots()
      .map((s) => s.docs.map((d) => MensajeGrupo.fromMap(d.id, d.data())).toList());

  /// Escribe en el grupo. Va directo a Firestore y no por una invocable: es el
  /// camino caliente y la regla ya lo sostiene entero (`esMiembro` con un solo
  /// `exists`, `sender == uid()`, tope de 1000 y `hasOnly` para que nadie cuele
  /// un `kind: 'system'` haciéndose pasar por el servidor).
  Future<void> enviarAGrupo(String grupoId, String texto, {CitaGrupo? cita}) async {
    final u = uid;
    final t = texto.trim();
    if (u == null || t.isEmpty) return;
    await db.collection('grupos/$grupoId/mensajes').add({
      'sender': u,
      'text': t,
      'createdAt': FieldValue.serverTimestamp(),
      // Los tres campos de la cita van JUNTOS o no va ninguno: la regla lo
      // exige (`respondeOk`), y con razón — media cita no se puede pintar.
      if (cita != null) ...{
        'respondeA': cita.id,
        'respondeTexto': cita.textoRecortado,
        'respondeAutor': cita.autorRecortado,
      },
    });
  }

  /// Borrar un mensaje **tuyo**. La regla mira `resource.data.sender`, o sea lo
  /// escrito en el documento y no lo que manda el cliente, así que esto sólo
  /// funciona con los propios. Los avisos del sistema los firma
  /// `sender: 'system'`, que no es el uid de nadie: **no se pueden borrar**, y
  /// por eso el rastro de una expulsión no se puede tapar.
  Future<void> borrarMensajeGrupo(String grupoId, String mensajeId) =>
      db.doc('grupos/$grupoId/mensajes/$mensajeId').delete();

  /// Marca el grupo como leído. Lo único que el cliente puede escribir en el
  /// documento del grupo, y las reglas lo dejan en `hasOnly(['unread'])`.
  Future<void> marcarGrupoLeido(String grupoId) async {
    final u = uid;
    if (u == null) return;
    try {
      await db.doc('grupos/$grupoId').update({'unread.$u': 0});
    } catch (_) {
      // Si el documento aún no está o la regla dice que no, no pasa nada: es
      // una cortesía, no un dato. Reventar aquí cerraría la pantalla.
    }
  }

  // ── Lo que pasa por el servidor ───────────────────────────────────────

  /// Crea el grupo **con gente dentro**. Devuelve su id.
  ///
  /// `uids` no es opcional y el servidor exige al menos uno: «un grupo se crea
  /// con gente» (corrección del dueño, 21-ago-2026). Crearlo vacío para invitar
  /// después no es como lo espera nadie.
  ///
  /// **Lo que el servidor escribe para esa gente son INVITACIONES, no
  /// pertenencias**, y eso no se negocia: a nadie se le mete en un grupo. La
  /// pantalla lo enseña como «los he añadido» —salen sus caras desde el primer
  /// segundo— pero sin mentir: las que aún no han aceptado salen apagadas y con
  /// su reloj. Ver `docs/grupos.md` §3.4.
  ///
  /// Va en UNA llamada y no en una por persona: el bloqueo hay que mirarlo en
  /// los dos sentidos y sólo el servidor ve el lado de la otra persona. A quien
  /// no se pueda invitar se salta en silencio y el grupo se crea igual — que la
  /// creación entera falle porque uno de los diez te tiene bloqueado sería
  /// además contarte que te tiene bloqueado.
  Future<String> crearGrupo({
    required String nombre,
    required Mood mood,
    required List<String> uids,
  }) async {
    await exigeMoodApto(base: mood, textos: [nombre]);
    final r = await Backend.callable(fns, 'crearGrupo')
        .call({'nombre': nombre.trim(), 'mood': mood.key, 'uids': uids});
    return (r.data as Map)['grupoId'] as String;
  }

  /// Quién está dentro y quién está pendiente de contestar.
  ///
  /// Por invocable y no por consulta: sin array `miembros` en el documento del
  /// grupo, un `list` obligaría a la regla a hacer un `exists` POR DOCUMENTO
  /// DEVUELTO —treinta accesos contra un tope de diez, o sea la lista vacía—.
  /// Es el mismo motivo por el que `radarLejano` es una invocable.
  Future<({List<FichaMiembro> dentro, List<FichaMiembro> pendientes})>
      miembrosDeGrupo(String grupoId) async {
    final r = await Backend.callable(fns, 'miembrosDeGrupo')
        .call({'grupoId': grupoId});
    final d = (r.data as Map);
    List<FichaMiembro> lee(String k) => [
          for (final m in (d[k] as List? ?? const []))
            FichaMiembro.fromMap(Map<String, dynamic>.from(m as Map)),
        ];
    return (dentro: lee('miembros'), pendientes: lee('pendientes'));
  }

  /// Invita a alguien. Quien invita tiene que ser miembro; el servidor comprueba
  /// el bloqueo, el veto, el tope de 30 y que no haya ya una invitación
  /// rechazada — rechazar cierra la puerta (`docs/grupos.md` §3.3).
  Future<void> invitarAGrupo(String grupoId, String uidInvitado) =>
      Backend.callable(fns, 'invitarAGrupo')
          .call({'grupoId': grupoId, 'uid': uidInvitado});

  /// Las invitaciones que me han llegado y no he contestado.
  ///
  /// **Una invitación y una pertenencia al mismo grupo no pueden convivir**: si
  /// ya estás dentro, no hay nada que aceptar. Normalmente lo garantiza el
  /// servidor —`onMiembroGrupoCreado` consume la invitación al entrar— pero eso
  /// es un DISPARADOR, y un disparador que no corre deja el rastro para siempre:
  /// nadie vuelve a mirar esa invitación nunca más.
  ///
  /// Y pasó. En la lista del dueño salía «Terracitas» **dos veces**: una fila de
  /// invitación y otra del grupo, porque su pertenencia se sembró a mano
  /// mientras las funciones estaban caídas y la invitación se quedó huérfana.
  /// El barrido `qa/grupos-sanear.mjs` limpia lo que ya hay; esto es la red que
  /// impide que se vuelva a ver, corra el disparador o no.
  ///
  /// Se cruza contra `miembrosGrupo`, que es un `where('uid','==',yo)` que esta
  /// pantalla ya tiene cargado: **cero consultas nuevas**.
  Stream<List<InvitacionGrupo>> watchInvitacionesGrupo() {
    final u = uid;
    if (u == null) return Stream.value(const []);
    final mias = db.collection('miembrosGrupo').where('uid', isEqualTo: u).snapshots();
    final invs = db
        .collection('invitacionesGrupo')
        .where('para', isEqualTo: u)
        .where('estado', isEqualTo: 'pendiente')
        .snapshots();
    return invs.asyncMap((s) async {
      final dentro = {
        for (final d in (await mias.first).docs) (d.data()['grupoId'] ?? '') as String,
      };
      return s.docs
          .map((d) => InvitacionGrupo.fromMap(d.id, d.data()))
          .where((i) => !dentro.contains(i.grupoId))
          .toList();
    });
  }

  /// **Aceptar es escribir tu propia pertenencia**, y por eso no hay invocable:
  /// el id determinista `{grupoId}_{uid}` y la regla `uid == uid()` son
  /// exactamente lo que garantiza que nadie pueda meter a nadie. Si esto fuera
  /// una invocable, el candado dependería del código del servidor en vez de la
  /// regla, que es más débil.
  Future<void> aceptarInvitacionGrupo(String grupoId) async {
    final u = uid;
    if (u == null) return;
    await db.doc('miembrosGrupo/${grupoId}_$u').set({
      'grupoId': grupoId,
      'uid': u,
      'joinedAt': FieldValue.serverTimestamp(),
    });
  }

  /// Rechazar. **No borra la invitación**: la deja en `rechazada`, que es lo que
  /// impide que te vuelvan a invitar a ese grupo.
  Future<void> rechazarInvitacionGrupo(String grupoId) async {
    final u = uid;
    if (u == null) return;
    await db
        .doc('invitacionesGrupo/${grupoId}_$u')
        .update({'estado': 'rechazada'});
  }

  // ── Administrar el grupo (fase 2) ─────────────────────────────────────
  //
  // Todo por invocable, y no es burocracia: cada una de estas cosas toca
  // campos que las reglas le prohíben al cliente (`nombre`, `admins`) o exige
  // comprobaciones que una regla no puede hacer (el tope de administradores,
  // que el nombre pase el filtro). El reparto es el de siempre: la pantalla
  // avisa, el servidor decide.

  /// Cambiar el nombre. Vuelve a pasar por moderación y por la prohibición de
  /// arrobas, igual que al crearlo — un grupo se puede renombrar después para
  /// colar lo que no coló al principio.
  Future<void> renombrarGrupo(String grupoId, String nombre) =>
      Backend.callable(fns, 'renombrarGrupo')
          .call({'grupoId': grupoId, 'nombre': nombre.trim()});

  /// Expulsar. **Es veto**: quien sale por aquí no puede volver a entrar por su
  /// cuenta. Lo levanta [levantarVetoGrupo], y sólo quien creó el grupo.
  Future<void> expulsarDeGrupo(String grupoId, String uid) =>
      Backend.callable(fns, 'expulsarDeGrupo')
          .call({'grupoId': grupoId, 'uid': uid});

  Future<void> levantarVetoGrupo(String grupoId, String uid) =>
      Backend.callable(fns, 'levantarVetoGrupo')
          .call({'grupoId': grupoId, 'uid': uid});

  /// Nombrar administrador. Puede hacerlo quien manda; **quitarlo, sólo quien
  /// creó el grupo** — si un administrador pudiera degradar a otro, tres se
  /// quedarían con el grupo de un cuarto en dos toques.
  Future<void> nombrarAdminGrupo(String grupoId, String uid) =>
      Backend.callable(fns, 'nombrarAdminGrupo')
          .call({'grupoId': grupoId, 'uid': uid});

  Future<void> quitarAdminGrupo(String grupoId, String uid) =>
      Backend.callable(fns, 'quitarAdminGrupo')
          .call({'grupoId': grupoId, 'uid': uid});

  /// **Silenciar es de cada uno**, así que va directo a tu cajón privado
  /// (`users/{uid}/private/notifPrefs`), que las reglas cierran a su dueño. No
  /// vive en el documento del grupo a propósito: ahí sería un dato que ven los
  /// otros veintinueve, o sea publicar «a este grupo lo tengo callado», que es
  /// de las cosas que uno silencia justo para no decir.
  ///
  /// Silenciar **no** saca el grupo de la lista ni deja de contar sin leer:
  /// sólo quita el aviso, y el filtro lo aplica el servidor
  /// (`onMensajeGrupoCreado`) — un aviso que llega y se esconde al pintarlo ya
  /// ha sonado.
  Future<void> silenciarGrupo(String grupoId, bool silenciar) async {
    final u = uid;
    if (u == null) return;
    await db.doc('users/$u/private/notifPrefs').set({
      'gruposSilenciados': silenciar
          ? FieldValue.arrayUnion([grupoId])
          : FieldValue.arrayRemove([grupoId]),
    }, SetOptions(merge: true));
  }

  /// Qué grupos tengo callados. En vivo, para que el interruptor de la pantalla
  /// no se quede mintiendo tras cambiarlo desde otro sitio.
  Stream<Set<String>> watchGruposSilenciados() {
    final u = uid;
    if (u == null) return Stream.value(const {});
    return db.doc('users/$u/private/notifPrefs').snapshots().map(
          (s) => Set<String>.from(
              (s.data()?['gruposSilenciados'] as List?) ?? const []),
        );
  }

  /// **A quién conoces de este grupo.** Lo calcula el servidor: el cliente no
  /// puede leer los miembros de un grupo en el que no está, y dárselos para que
  /// cruce sería dárselos. Ver `conocidosEnGrupo` en `grupos.js`.
  Future<ConocidosGrupo> conocidosEnGrupo(String grupoId) async {
    try {
      final r = await Backend.callable(fns, 'conocidosEnGrupo')
          .call({'grupoId': grupoId});
      final d = r.data as Map;
      return ConocidosGrupo(
        [
          for (final m in (d['conocidos'] as List? ?? const []))
            FichaMiembro.fromMap(Map<String, dynamic>.from(m as Map)),
        ],
        ((d['total'] ?? 0) as num).toInt(),
      );
    } catch (_) {
      // Que esto falle no puede impedir aceptar una invitación: es información
      // de más, no un requisito. Sin ella la tarjeta se queda como estaba.
      return ConocidosGrupo.vacio;
    }
  }

  /// La foto del grupo. Sube el fichero a **tu propia carpeta** —la única que
  /// las reglas de Storage te dejan escribir— y le pasa la URL al servidor, que
  /// comprueba que mandas y que la ruta es tuya.
  ///
  /// `bytes` nulo = quitar la foto.
  Future<void> ponerFotoGrupo(
    String grupoId, {
    Uint8List? bytes,
    String contentType = 'image/jpeg',
  }) async {
    if (bytes == null) {
      await Backend.callable(fns, 'ponerFotoGrupo')
          .call({'grupoId': grupoId, 'fotoUrl': null});
      return;
    }
    final subida =
        await fotos.subir(bytes: bytes, contentType: contentType, carpeta: 'perfil');
    await Backend.callable(fns, 'ponerFotoGrupo').call({
      'grupoId': grupoId,
      'fotoUrl': subida.url,
      'fotoPath': subida.ruta,
    });
  }

  /// La descripción del grupo. Vacía = quitarla. La modera el servidor, igual
  /// que el nombre: es texto público que ven treinta personas.
  Future<void> ponerDescripcionGrupo(String grupoId, String descripcion) =>
      Backend.callable(fns, 'ponerDescripcionGrupo')
          .call({'grupoId': grupoId, 'descripcion': descripcion.trim()});

  /// Denunciar el grupo. Reusa `reports/{id}`, que ya existe y ya lo mira quien
  /// modera; no se estrena una colección paralela para lo mismo.
  ///
  /// El `targetUser` es **quien lo creó**, y no es un apaño: la regla exige un
  /// `targetUser` y el grupo no es una persona, pero de un grupo responde quien
  /// lo montó y le puso el nombre. El `grupoId` va aparte para que quien lo
  /// mire sepa de qué grupo se habla.
  ///
  /// La regla también exige `targetUser != uid()`, así que **quien creó el grupo
  /// no puede denunciarlo**: la pantalla no le enseña el botón.
  Future<void> denunciarGrupo(String grupoId, String creador) async =>
      db.collection('reports').add({
        'fromUser': uid,
        'targetUser': creador,
        'reason': 'grupo',
        'context': 'grupo',
        'grupoId': grupoId,
        'createdAt': FieldValue.serverTimestamp(),
      });

  /// Salir. **Siempre se puede, y no avisa a nadie**: ni mensaje en el hilo ni
  /// aviso. Una salida que grita no es una salida (`docs/grupos.md` §4.3).
  Future<void> salirDeGrupo(String grupoId) async {
    final u = uid;
    if (u == null) return;
    await db.doc('miembrosGrupo/${grupoId}_$u').delete();
  }
}

// ── Providers ───────────────────────────────────────────────────────────

/// Mis grupos vivos, ordenados por actividad. Los pinta `SeccionGrupos` en la
/// lista de Chat.
final gruposProvider = StreamProvider<List<Grupo>>((ref) {
  ref.watch(authStateProvider);
  return ref.watch(repoProvider).watchGrupos();
});

/// Los dormidos, para el cajón del final de la lista.
final gruposDormidosProvider = StreamProvider<List<Grupo>>((ref) {
  ref.watch(authStateProvider);
  return ref.watch(repoProvider).watchGrupos(dormidos: true);
});

final grupoProvider = StreamProvider.family<Grupo?, String>(
  (ref, id) => ref.watch(repoProvider).watchGrupo(id),
);

final mensajesGrupoProvider = StreamProvider.family<List<MensajeGrupo>, String>(
  (ref, id) => ref.watch(repoProvider).watchMensajesGrupo(id),
);

/// A quién conoces de un grupo. `family` y cacheado: la tarjeta de la
/// invitación lo pide una vez y no en cada repintado.
final conocidosGrupoProvider = FutureProvider.family<ConocidosGrupo, String>(
  (ref, id) => ref.watch(repoProvider).conocidosEnGrupo(id),
);

final gruposSilenciadosProvider = StreamProvider<Set<String>>((ref) {
  ref.watch(authStateProvider);
  return ref.watch(repoProvider).watchGruposSilenciados();
});

final invitacionesGrupoProvider = StreamProvider<List<InvitacionGrupo>>((ref) {
  ref.watch(authStateProvider);
  return ref.watch(repoProvider).watchInvitacionesGrupo();
});


/// **Con quién puedes hacer un grupo**: gente con la que YA tienes relación.
///
/// Tres fuentes, y las tres están ya cargadas en memoria — esto **no estrena ni
/// una consulta**: las conversaciones abiertas (`chatsProvider`), a quién sigues
/// y quién te sigue. Lo único que se pide al servidor son las fichas, y con
/// `fichasDe`, que va documento a documento a propósito: un `whereIn` sobre
/// `users` cae en `allow list`, que exige mood vigente, y la lista entera se
/// caería vacía y sin explicación el día que a alguien se le caducara el mood
/// mirando esta pantalla. Ya se pagó una vez.
///
/// **Quien hayas bloqueado no sale.** El otro sentido —quien te haya bloqueado a
/// ti— no se puede mirar desde el cliente (su `blocked` no es legible), así que
/// lo aplica el servidor al invitar: se salta en silencio. Contarlo en pantalla
/// sería contarte que esa persona te tiene bloqueado.
final candidatosGrupoProvider = FutureProvider<List<AppUser>>((ref) async {
  final yo = ref.watch(authStateProvider).value?.uid;
  if (yo == null) return const [];
  final repo = ref.watch(repoProvider);
  final bloqueados = ref.watch(meProvider).value?.blocked ?? const <String>[];

  final chats = ref.watch(chatsProvider);
  final siguiendo = ref.watch(siguiendoProvider);
  final seguidores = ref.watch(seguidoresProvider);
  // MIENTRAS ALGUNA FUENTE NO HA LLEGADO, ESTO NO ES «NO CONOCES A NADIE».
  // Antes una fuente aún cargando contaba como vacía: con el servidor lento la
  // pantalla decía «Todavía no sigues a nadie ni tienes conversaciones» a quien
  // sí las tenía, y no salía de ahí. Un futuro que no se cumple deja el provider
  // en `loading` (esqueletos); en cuanto la fuente emite, el `watch` lo
  // reconstruye. Una fuente con ERROR no bloquea: cuenta como vacía. Mismo
  // truco que `nearbyProvider` en `state.dart`.
  bool pendiente(AsyncValue<Object?> a) => !a.hasValue && !a.hasError;
  if (pendiente(chats) || pendiente(siguiendo) || pendiente(seguidores)) {
    return Completer<List<AppUser>>().future;
  }

  final uids = <String>{
    for (final c in chats.value ?? const <Chat>[]) c.otherUid,
    ...(siguiendo.value ?? const {}).keys,
    ...(seguidores.value ?? const <String>{}),
  }..removeWhere((u) => u == yo || bloqueados.contains(u));

  if (uids.isEmpty) return const [];
  final fichas = await repo.fichasDe(uids.toList());
  final out = fichas.values.whereType<AppUser>().toList();
  // Por nombre: es una lista para buscar a alguien, no un ranking. El orden por
  // actividad haría que la misma persona saltara de sitio entre dos aperturas.
  out.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
  return out;
});

/// Las caras del grupo, dentro y pendientes. `family` por grupo y refrescable:
/// la tira se repinta cuando alguien acepta.
final fichasGrupoProvider = FutureProvider.family<
    ({List<FichaMiembro> dentro, List<FichaMiembro> pendientes}), String>(
  (ref, id) async {
    // Se ata al contador para que aceptar una invitación repinte la tira sin que
    // nadie tenga que acordarse de invalidar nada.
    ref.watch(grupoProvider(id));
    return ref.watch(repoProvider).miembrosDeGrupo(id);
  },
);
