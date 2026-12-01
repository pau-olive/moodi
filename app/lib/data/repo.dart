import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/foundation.dart' show debugPrint, defaultTargetPlatform;

import '../core/backend.dart';
import '../core/color_perfil.dart';
import '../core/lejos.dart';
import '../core/mis_moods.dart';
import '../core/menores.dart';
import '../core/models.dart';
import '../core/mood.dart';
import '../core/mood_propio.dart';
import 'fotos.dart';

/// Media caja de la consulta de Cerca, en grados. 0,0050° de latitud son unos
/// 556 m y 0,0067° de longitud otros 556 m en Barcelona: lo justo por encima
/// del radio de 500 m para que el error del GPS no borre a nadie del borde.
///
/// Se ajustan al radio y no "con holgura" porque una caja es un cuadrado y el
/// radio es un círculo: por las esquinas siempre entra gente de más lejos
/// (hasta 556·raíz(2) = 786 m). Cuanto más ancha la caja, más gente de fuera
/// del radio baja al móvil sin necesidad.
///
/// **Estos dos números están también en `firestore.rules`.** Son el contrato
/// entre la consulta y la regla: si dejan de coincidir, Cerca se queda sin
/// permiso en vez de quedarse sin gente, que es el fallo que se quiere.
const kCajaLat = 0.0050;
const kCajaLng = 0.0067;


double _haversine(double aLat, double aLng, double bLat, double bLng) {
  const r = 6371000.0;
  final dLat = (bLat - aLat) * math.pi / 180;
  final dLng = (bLng - aLng) * math.pi / 180;
  final la = aLat * math.pi / 180, lb = bLat * math.pi / 180;
  final h =
      math.sin(dLat / 2) * math.sin(dLat / 2) + math.sin(dLng / 2) * math.sin(dLng / 2) * math.cos(la) * math.cos(lb);
  return 2 * r * math.asin(math.min(1, math.sqrt(h)));
}

class Repo {
  Repo(this.db, this.auth, this.fns);

  final FirebaseFirestore db;
  final FirebaseAuth auth;
  final FirebaseFunctions fns;

  /// Almacén de fotos (Storage por REST). Ver `data/fotos.dart`.
  late final Fotos fotos = Fotos(auth);

  String? get uid => auth.currentUser?.uid;

  // ── LAS HISTORIAS QUE ACABO DE VER, ANTES DE QUE EL SERVIDOR CONTESTE ──
  //
  // El dueño: «tardan un montón en marcarse como visto». Se midió dos veces en
  // la lista de Cerca, mismo código y mismo día (21-ago), cerrando el visor con
  // el ratón tras mirar la historia cinco segundos:
  //
  //     vuelta 1 · el aro ya estaba gris al reaparecer la lista →     0 ms
  //     vuelta 2 · con la lista delante, esperó                → 6.470 ms
  //
  // Ésa es la historia entera: **no es lento siempre, es que no depende de
  // nosotros**. Apuntar la vista es una callable (`verHistoria`) que en el
  // servidor hace tres lecturas y una escritura, y sólo DESPUÉS el apunte
  // vuelve por el `collectionGroup` de `vistas`. Cuando el viaje va rápido cabe
  // entero mientras miras la historia y no se nota nada; cuando el backend va
  // cargado —o el móvil va con datos malos, que es lo mismo visto desde aquí—
  // se ven seis segundos de aro rosa sobre algo que acabas de mirar. Y no hay
  // animación que lo disimule: los cuatro sitios pintan el aro con un
  // `Container` normal.
  //
  // Con la primera medida sola se decidió no hacer nada, y estuvo mal: era una
  // muestra afortunada. Lo que hay que mirar en una espera no es la media, es
  // la cola.
  //
  // Aquí se corta el nudo: **tú acabas de verla, así que ya se sabe**. El id
  // entra en este cajón al instante, `watchHistoriasVistas` lo suma a lo que
  // diga el servidor, y las cuatro pantallas se enteran a la vez porque las
  // cuatro beben del mismo sitio.
  //
  // ── POR QUÉ AQUÍ Y NO EN CADA PANTALLA ────────────────────────────────
  // Porque son cuatro —rejilla de Home, Cerca, mapa y ficha— y en dos semanas
  // serían cuatro versiones que se comportan distinto. Esto es dato, no
  // pintura: su sitio es la capa de datos.
  //
  // ── Y POR QUÉ SE DESHACE SI FALLA ─────────────────────────────────────
  // Si la callable no llega (sin red, historia caducada), el id SALE del cajón
  // y el aro vuelve a color. Dejarlo gris sería maquillaje: al recargar la app
  // volvería a estar sin ver, sin que nadie haya hecho nada, y eso es peor que
  // haber esperado. Gris quiere decir «apuntado», no «visto de pasada».
  final Set<String> _vistasRecientes = <String>{};
  final StreamController<void> _vistasRecientesCambio = StreamController<void>.broadcast();

  // ── Perfil ────────────────────────────────────────────────────────────
  Stream<AppUser?> watchMe() {
    final u = uid;
    if (u == null) return Stream.value(null);
    // ── NO MANDAR AL ALTA CON LO QUE DIGA LA CACHÉ ───────────────────────
    //
    // Con la red lenta (o el servidor tardón), Firestore se rinde a los 10 s
    // («client is offline») y emite lo que tenga en CACHÉ. En web, o en un
    // aparato recién instalado, la caché está vacía: sale «la ficha no existe»,
    // `_Gate` lo lee como cuenta sin terminar y planta «¿Quién eres?» a alguien
    // que ya estaba dado de alta. Cazado el 6-nov con la pasada de regresión:
    // a los 13,9 s salía el alta y a los 15,6 s, al llegar el servidor, la Home.
    //
    // Regla: una ficha que falta o está a medias sólo se cree si la dice el
    // SERVIDOR. Mientras tanto no se emite nada y `_Gate` sigue en el splash.
    // Una ficha completa sí vale desde la caché (así se entra sin red).
    //
    // `includeMetadataChanges` hace falta para enterarse de que el servidor
    // confirma lo mismo que la caché (eso es sólo un cambio de metadatos y, sin
    // él, no llegaría nunca y se quedaría en el splash). Para no multiplicar
    // las emisiones, un cambio que sólo es de metadatos se deja pasar
    // únicamente si el anterior se había retenido.
    var retenido = false;
    var primero = true;
    Map<String, dynamic>? ultimo;
    return db.doc('users/$u').snapshots(includeMetadataChanges: true).where((s) {
      final datos = s.data();
      final completa = datos != null && AppUser.fromMap(s.id, datos).isComplete;
      if (s.metadata.isFromCache && !completa) {
        retenido = true;
        return false;
      }
      if (!primero && !retenido && _mismoValor(datos, ultimo)) return false;
      primero = false;
      retenido = false;
      ultimo = datos;
      return true;
    }).map((s) {
      final yo = s.exists ? AppUser.fromMap(s.id, s.data()!) : null;
      // De paso, y sin una lectura de más: así se sabe si el sello del token
      // (edad y MUNDO) se ha quedado viejo o aún no está. Ver
      // `asegurarSelloMundo`, en la sección de la franja de edad, más abajo.
      recordarMiFicha(yo);
      return yo;
    });
  }

  /// Crea la ficha del alta.
  ///
  /// `phone` y `email` son datos de CONTACTO y no van en este documento: la
  /// ficha de `users/{uid}` la puede leer cualquier sesión (así salen el nombre
  /// y el mood en la cabecera de un chat), así que meter ahí el teléfono sería
  /// repartirlo a toda la app. Se guardan en `users/{uid}/private/contacto`,
  /// que las reglas cierran a su dueño — el mismo cajón donde ya viven las
  /// preferencias de avisos. Ver `guardarContacto`.
  Future<void> createProfile({
    required String name,
    required DateTime birthDate,
    String bio = '',
    ColorPerfil? color,
    String? phone,
    String? email,
  }) async {
    final u = uid;
    if (u == null) return;
    // El MUNDO sale de la fecha (menores 14-17 / adultos 18+). El campo
    // `mundo` NO se escribe aquí —lo pone el servidor y las reglas no dejan
    // que lo traiga el cliente—, pero sí lo que depende de él, porque las
    // reglas de `create` lo exigen tal cual: la franja (14-17 fija para un
    // menor) y el perfil privado de serie para un menor.
    final mundo = mundoDeEdad(edadEn(birthDate));
    final franja = franjaDelMundo(mundo);
    await db.doc('users/$u').set({
      'name': name.trim(),
      'city': '',
      'bio': bio.trim(),
      'birthDate': Timestamp.fromDate(birthDate),
      'photoUrl': null,
      'currentMood': null,
      'currentEstado': '',
      'moodUpdatedAt': null,
      'moodExpiresAt': null,
      'visibility': true,
      'shareLocation': true,
      'blocked': <String>[],
      'lastOnline': FieldValue.serverTimestamp(),
      'consentAt': FieldValue.serverTimestamp(),
      'createdAt': FieldValue.serverTimestamp(),
      'connections': 0,
      'moodsCount': 0,
      'aftersCount': 0,
      // La franja de edad a la que sales, de serie SIN FILTRAR. Se escribe
      // aquí y no se deja para cuando alguien la toque: la consulta de Cerca
      // filtra por estos dos campos, y un documento que no los lleve se cae de
      // la lista entera. Las reglas de `create` los exigen por lo mismo.
      'verMeEdadMin': franja.min,
      'verMeEdadMax': franja.max,
      // Un menor estrena el perfil PRIVADO: sólo ve sus fotos quien él acepte.
      // Luego lo puede abrir en Ajustes, y aun abierto sólo lo ven menores.
      if (mundo == kMundoMenor) 'profilePrivate': true,
      // El color personal se elige en el alta; si por lo que sea no llegó, el
      // que sale de SU uid —no un violeta para todos—. Nadie estrena cuenta
      // con la cabecera sin pintar ni igual que la de al lado.
      'colorPerfil': (color ?? ColorPerfil.porUid(u)).clave,
    }, SetOptions(merge: true));

    // El contacto va DESPUÉS de la ficha y en su propio `try`, y esto NO es un
    // detalle de estilo: es el arreglo de haber roto el alta el 14-ago-2026.
    //
    // Estaba al revés —contacto primero, ficha después— y cuando la ficha se
    // quedaba sin permiso (un nombre de más de 20 caracteres, que es lo que
    // comprueba la regla de `users`), la cuenta acababa con un cajón
    // `private/contacto` escrito y SIN `users/{uid}`: la persona entraba, la
    // pantalla se quedaba en «Crea tu perfil» y en la base de datos había un
    // fantasma. Se encontraron cuatro.
    //
    // Ahora manda la ficha: si falla, se lanza y no se escribe nada más. Y si
    // lo que falla es el contacto, **la cuenta ya existe** y no se pierde: un
    // teléfono se vuelve a escribir, una cuenta a medias no se arregla sola.
    try {
      await guardarContacto(phone: phone, email: email);
    } catch (e) {
      debugPrint('la ficha se creó pero el contacto no se pudo guardar: $e');
    }
  }

  /// Guarda el contacto en el cajón privado de la cuenta.
  ///
  /// **Dónde y por qué ahí.** `users/{uid}/private/contacto`: las reglas dejan
  /// leer y escribir ahí SÓLO a su dueño, mientras que el documento de la ficha
  /// lo lee cualquiera con sesión. Un teléfono es un dato personal de los que
  /// molestan de verdad cuando se escapan, así que no comparte sitio con el
  /// nombre y la descripción, que están hechos para enseñarse.
  ///
  /// **`phoneVerified` va a `false` y no se toca.** El número lo escribe
  /// la persona y NO se comprueba por SMS (decisión de producto: cuesta dinero
  /// por mensaje y añade fricción en el alta). El campo existe para que quien
  /// lo lea mañana sepa que es un dato declarado, y para que el día que se
  /// verifique haya dónde apuntarlo.
  ///
  /// Se borra con la cuenta: `deleteAccount` hace `recursiveDelete` del
  /// documento de usuario, que se lleva las subcolecciones.
  Future<void> guardarContacto({String? phone, String? email}) async {
    final u = uid;
    if (u == null) return;
    if (phone == null && email == null) return;
    final datos = <String, Object?>{'updatedAt': FieldValue.serverTimestamp()};
    if (phone != null) {
      datos['phone'] = phone;
      datos['phoneVerified'] = false;
    }
    if (email != null) datos['email'] = email;
    await db.doc('users/$u/private/contacto').set(datos, SetOptions(merge: true));
  }

  /// El contacto guardado (o `null` si nunca se guardó nada).
  Future<Map<String, dynamic>?> leerContacto() async {
    final u = uid;
    if (u == null) return null;
    final s = await db.doc('users/$u/private/contacto').get();
    return s.data();
  }

  Future<void> updateProfile({String? name, String? bio}) async {
    final u = uid;
    if (u == null) return;
    await db.doc('users/$u').update({if (name != null) 'name': name.trim(), if (bio != null) 'bio': bio.trim()});
  }

  Future<void> setVisibility(bool v) async => db.doc('users/$uid').update({'visibility': v});
  Future<void> setShareLocation(bool v) async => db.doc('users/$uid').update({'shareLocation': v});
  Future<void> setBluetooth(bool v) async => db.doc('users/$uid').update({'bluetooth': v});

  /// Publica el testigo BLE de esta sesión para que los demás lo resuelvan.
  Future<void> setBleToken(String token) async {
    final u = uid;
    if (u == null) return;
    await db.doc('users/$u').update({'bleToken': token, 'bleTokenAt': FieldValue.serverTimestamp()});
  }

  /// Testigos vistos por el aire → uids. Lo contesta el SERVIDOR
  /// (`resolverBle`), no una consulta de `users` desde aquí.
  ///
  /// Antes era un `list` con `bleToken in [...]`, pero desde los dos mundos
  /// (menores 14-17 / adultos 18+) esa consulta no puede pasar las reglas: el
  /// `list` de `users` exige la franja de edad, que es lo que impide que un
  /// adulto liste a un menor y al revés. El servidor aplica lo mismo que Cerca
  /// —tu mundo, el bloqueo en los dos sentidos, visible y con mood— y sólo
  /// devuelve `testigo → uid`; las fichas se leen luego de una en una, y esa
  /// lectura vuelve a pasar por la regla (mundo y bloqueo).
  ///
  /// Si el servidor falla se devuelve vacío: sin Bluetooth se sigue viendo a
  /// quien dé el GPS, y nadie del otro mundo se cuela por un error.
  Future<Map<String, String>> resolveBleTokens(Set<String> tokens) async {
    if (tokens.isEmpty) return const {};
    final out = <String, String>{};
    final list = tokens.toList();
    try {
      for (var i = 0; i < list.length; i += 60) {
        final chunk = list.sublist(i, (i + 60).clamp(0, list.length));
        final r = await Backend.callable(fns, 'resolverBle').call(<String, dynamic>{'tokens': chunk});
        final uids = ((r.data as Map?)?['uids'] as Map?) ?? const {};
        uids.forEach((t, u) {
          if (t is String && u is String) out[t] = u;
        });
      }
    } catch (e) {
      debugPrint('no se pudieron resolver los testigos Bluetooth: $e');
    }
    return out;
  }

  Future<void> touch() async {
    final u = uid;
    if (u == null) return;
    try {
      await db.doc('users/$u').update({'lastOnline': FieldValue.serverTimestamp()});
    } catch (_) {}
  }

  Future<void> updateLocation(double lat, double lng, {double? accuracy}) async {
    final u = uid;
    if (u == null) return;
    await db.doc('users/$u').update({'lat': lat, 'lng': lng, 'lastOnline': FieldValue.serverTimestamp()});

    // ── EL PUNTO FINO, A UN CAJÓN CERRADO ────────────────────────────────
    //
    // Paso 1 de sacar las coordenadas exactas de `users/{uid}`, que es un
    // documento que LEE CUALQUIERA con sesión: se lo baja entero la consulta de
    // Cerca. Mientras el punto exacto viva ahí, cualquier cliente hecho a mano
    // tiene la posición de todo el que tenga cerca, con la precisión del GPS.
    //
    // `users/{uid}/private/pos` lo cierran las reglas a su dueño —es el mismo
    // cajón donde ya viven el teléfono y las preferencias de avisos—, así que
    // aquí el punto fino deja de ser público sin que nadie note nada.
    //
    // Es ADITIVO A PROPÓSITO: `lat`/`lng` se quedan donde están y todo lo que
    // los usa sigue funcionando igual. Lo que hace es dejar el terreno listo
    // para el paso 2 (que la distancia deje de calcularse en el cliente) y el
    // paso 3 (borrarlos de `users`), que son decisiones de producto y no se
    // toman aquí.
    //
    // El servidor deriva de esto la CELDA (`celdaLat`/`celdaLng` en la ficha,
    // ver `onPosicionFina` en functions/index.js) y no se calcula en el
    // cliente: la celda lleva un ruido estable por persona y tiene que salir
    // igual en los dos lados. Con una sola implementación no puede haber dos
    // resultados.
    await db.doc('users/$u/private/pos').set({
      'lat': lat,
      'lng': lng,
      // El marcador `?` en vez de `if (… != null)`: es lo que pide el
      // analizador y hace lo mismo (sin precisión, no va la clave).
      'accuracy': ?accuracy,
      'at': FieldValue.serverTimestamp(),
    });

    // Historial de posiciones. Sólo el servidor puede leerlo: las reglas lo
    // hacen ilegible para cualquier cliente, incluido el propio dueño desde la
    // app. Si esto fuera consultable por otros usuarios sería un rastreador.
    await db.collection('positions').add({
      'userId': u,
      'lat': lat,
      'lng': lng,
      // El marcador `?` en vez de `if (… != null)`: es lo que pide el
      // analizador y hace lo mismo (sin precisión, no va la clave).
      'accuracy': ?accuracy,
      'at': FieldValue.serverTimestamp(),
    });
  }

  // ── Mood ──────────────────────────────────────────────────────────────
  /// `estado` es la frase del catálogo que acompaña al mood. Poner un mood a
  /// secas la borra: la frase vieja no describe el mood nuevo.
  /// La última red de la APP antes de escribir un mood: un menor (o alguien de
  /// quien aún no se sabe que es adulto) no se pone fiesta/after ni un texto
  /// con alcohol. Las pantallas ya no se lo ofrecen; esto es para lo que se
  /// cuele por otro camino, y lanza [MoodSoloAdultos] para que la pantalla
  /// diga por qué en vez de un «no se pudo» genérico. Quien manda de verdad
  /// son las reglas y el servidor (ver `core/menores.dart`).
  Future<void> exigeMoodApto({Mood? base, List<String?> textos = const []}) async {
    var yo = _miFichaCache;
    final u = uid;
    if (yo == null && u != null) {
      final d = (await db.doc('users/$u').get()).data();
      if (d != null) yo = AppUser.fromMap(u, d);
    }
    final adulto = esAdultoConfirmado(yo);
    if (!moodApto(base, adulto: adulto) || !textos.every((t) => textoApto(t, adulto: adulto))) {
      throw const MoodSoloAdultos();
    }
  }

  Future<void> setMood(Mood m, {String? estado}) async {
    final u = uid;
    if (u == null) return;
    await exigeMoodApto(base: m, textos: [estado]);
    final now = DateTime.now();
    final exp = moodExpiry(now);
    await db.doc('users/$u').update({
      'currentMood': m.key,
      'currentEstado': estado ?? '',
      'moodUpdatedAt': Timestamp.fromDate(now),
      'moodExpiresAt': Timestamp.fromDate(exp),
      'moodsCount': FieldValue.increment(1),
    });
    await db.collection('moods').add({
      'userId': u,
      'mood': m.key,
      'estado': estado ?? '',
      'createdAt': Timestamp.fromDate(now),
      'expiresAt': Timestamp.fromDate(exp),
    });
  }

  /// Cambia sólo la frase, sin tocar el mood ni su caducidad. Va aparte de
  /// `setMood` porque retocar el texto no es poner un mood nuevo: si pasara
  /// por ahí, `moodsCount` subiría con cada cambio de estado.
  Future<void> setEstado(String? texto) async {
    await exigeMoodApto(textos: [texto]);
    await db.doc('users/$uid').update({'currentEstado': texto ?? ''});
  }

  /// Guarda (o retira, con `null`) el **mood inventado** por el usuario.
  ///
  /// Va aparte de `setMood` por lo mismo que `setEstado`: cambiar la frase no
  /// es poner un mood nuevo y no debe renovar la caducidad ni inflar
  /// `moodsCount`. Y va a su propio campo, no a `currentEstado`, que es el
  /// identificador del catálogo (docs/i18n.md §7).
  ///
  /// **Va por el servidor y no por una escritura directa.** El texto de un mood
  /// lo lee gente que no te conoce a 500 m, así que quien decide si se publica
  /// es la callable `ponerMoodPropio` (`firebase/functions/moderacion.js`), que
  /// filtra las palabras ANTES de escribir. Escribir aquí el documento a mano
  /// dejaba el mood publicado durante el segundo que tarda el disparador en
  /// retirarlo, y sobre todo dejaba la comprobación al alcance de cualquier
  /// cliente hecho a mano.
  ///
  /// Lanza si el servidor lo rechaza (`invalid-argument`); quien llama ya lo
  /// envuelve en un `try`.
  Future<void> setMoodPropio(Map<String, dynamic>? m) async {
    // Quitar un mood inventado que no existe no es trabajo: se lo ahorra al
    // servidor. Y no es solo eficiencia: cada mood del catálogo pasa por aquí
    // con `null` justo después de guardarse, así que cualquier tropiezo de la
    // callable (red, despliegue) salía como «no se pudo guardar el mood» con el
    // mood ya guardado (6-nov-2026, producción sin funciones desplegadas).
    if (m == null) {
      final u = uid;
      if (u == null) return;
      final d = (await db.doc('users/$u').get()).data();
      if (d == null || (d['moodPropio'] == null && d['moodPropioClave'] == null)) return;
    }
    if (m != null) {
      await exigeMoodApto(base: Mood.fromKey(m['base'] as String?), textos: [m['texto'] as String?]);
    }
    await Backend.callable(fns, 'ponerMoodPropio').call({'mood': m});
  }

  /// Denuncia el mood de otra persona. Ver `firebase/functions/denuncias.js`:
  /// con tres denunciantes DISTINTOS sobre el mismo texto en 24 h, el servidor
  /// lo retira solo. El texto denunciado no se manda desde aquí a propósito —
  /// lo lee el servidor de la ficha— para que tres cuentas no puedan ponerse de
  /// acuerdo en un texto inventado.
  Future<void> denunciarMood(String other) async => db.collection('reports').add({
    'fromUser': uid,
    'targetUser': other,
    'reason': 'mood',
    'context': 'mood',
    'createdAt': FieldValue.serverTimestamp(),
  });

  /// Reclama el mood que te han retirado tres denuncias. Devuelve los días que
  /// ese texto queda inmune, o lanza `failed-precondition` si no procede.
  Future<int> reclamarMood() async {
    final r = await Backend.callable(fns, 'reclamarMood').call({});
    final d = (r.data as Map?)?['dias'];
    return d is int ? d : 7;
  }

  // ── Mis moods (el cajón de moods propios reutilizables) ───────────────
  /// Los moods que el usuario se ha guardado, del más nuevo al más viejo.
  ///
  /// Van en una subcolección **privada** (`users/{uid}/misMoods`) y no en el
  /// documento del usuario: ese documento lo lee cualquiera con sesión y lo
  /// baja entero la consulta de Cerca. Veinte moods guardados dentro serían
  /// veinte moods de más viajando en cada consulta, y además públicos — el
  /// cajón de alguien no es asunto de quien lo tiene cerca.
  Stream<List<MoodGuardado>> watchMisMoods() {
    final u = uid;
    if (u == null) return Stream.value(const []);
    return db
        .collection('users/$u/misMoods')
        .orderBy('createdAt', descending: true)
        .limit(kMisMoodsMax)
        .snapshots()
        .map((s) {
      final out = <MoodGuardado>[];
      for (final d in s.docs) {
        final m = MoodPropio.fromMap(d.data());
        // Un apunte corrupto (sin familia, sin texto) se salta en vez de
        // tumbar la lista entera: el cajón tiene que abrirse siempre.
        if (m != null) {
          out.add(MoodGuardado(id: d.id, mood: m, at: (d.data()['createdAt'] as Timestamp?)?.toDate()));
        }
      }
      return out;
    });
  }

  /// Guarda un mood en el cajón. Devuelve el id.
  Future<String> addMiMood(MoodPropio m) async {
    final u = uid;
    if (u == null) return '';
    final ref = await db.collection('users/$u/misMoods').add({
      ...m.toMap(),
      'createdAt': FieldValue.serverTimestamp(),
    });
    return ref.id;
  }

  Future<void> deleteMiMood(String id) async {
    final u = uid;
    if (u == null) return;
    await db.doc('users/$u/misMoods/$id').delete();
  }

  Future<void> clearMood() async => db.doc('users/$uid').update({
    'currentMood': null,
    'currentEstado': '',
    'moodUpdatedAt': null,
    'moodExpiresAt': null,
  });

  // ── Cerca ─────────────────────────────────────────────────────────────
  /// Predicado de visibilidad: visible, sin No molestar, dentro del radio, no
  /// soy yo, sin bloqueo en ninguna dirección y activo hace poco.
  Stream<List<NearbyUser>> watchNearby(
    AppUser me,
    NearbyFilter filter,
    Set<String> sentTo,
    Map<String, String> chatsWith, {
    Map<String, double> bleMeters = const {},
    Set<String> heartsGiven = const {},
  }) {
    // RECIPROCIDAD (handoff S13): el mood se pide cada día y sin mood puesto no
    // ves a nadie —igual que sin mood no apareces tú—. Se corta aquí, antes de
    // consultar: así ni siquiera se pide la lista de usuarios (las reglas
    // tampoco la darían, ver `allow list` en firestore.rules).
    if (me.activeMood == null) return Stream.value(const []);

    // Sin ubicación aún se puede ver a quien detecte el Bluetooth.
    final hasGps = me.lat != null && me.lng != null && me.shareLocation;
    if (!hasGps && bleMeters.isEmpty) return Stream.value(const []);

    // La consulta se ciñe a una CAJA alrededor de ti, no a la colección entera.
    // No es una optimización: es que las coordenadas de la gente de lejos —la
    // que sale agregada en el mapa— no tienen por qué llegar nunca al móvil.
    // Antes bajaba `users` de golpe y el recorte por distancia se hacía aquí:
    // la pantalla pintaba lo correcto, pero el `lat`/`lng` exacto de todo el
    // mundo ya estaba dentro del teléfono, y eso es justo lo que el mapa
    // promete no dar. Lo de fuera del radio se pide agregado y sin uid con
    // `zonasLejanas`.
    //
    // La caja va algo más ancha que el radio para que nadie se caiga del borde
    // por el error del GPS; el recorte fino sigue siendo el haversine de abajo.
    // **Las reglas exigen exactamente esta misma caja**: un cliente parcheado
    // que quite los `where` no se lleva los datos, se lleva un error de
    // permisos. Si se cambian estos márgenes, hay que cambiarlos en
    // `firestore.rules` a la vez.
    //
    // Y la CAJA no es lo único que la regla exige: si tu edad viene sellada en
    // el token (ver `edadDelToken`), la consulta tiene que traer además los dos
    // filtros de la franja. Es lo que hace que "a qué edades salgo" lo aplique
    // el servidor y no la pantalla: sin los filtros, la regla deniega la lista
    // entera. Por eso la consulta se monta DESPUÉS de resolver el sello, y no
    // antes con un valor a medias.
    // ── DESDE EL 10-NOV-2026 LA LISTA LA DA EL SERVIDOR (`cercaDe`) ─────────
    // Lo de arriba sobre la caja y la franja de edad sigue siendo verdad, pero
    // ya no lo aplica esta consulta: lo aplica la callable `cercaDe`
    // (firebase/functions/index.js), con las MISMAS condiciones y además el
    // BLOQUEO en los dos sentidos, que las reglas no pueden imponer en un
    // `list` (ver `match /users/{u}` en firestore.rules y seguridad.md §5).
    // La posición y la edad las saca el servidor de tu ficha: aquí no se manda
    // nada. Se pierde el «en vivo» de un `snapshots()`, y se recupera a medias
    // con un refresco cada [kCercaRefresco] y al volver a la pantalla o a la
    // app (`refrescarCerca`, ver `nearbyProvider` en state.dart).
    //
    // El `list` de `users` sigue abierto en las reglas porque la 1.0.4 de
    // Google Play aún monta Cerca con él; cerrarlo es el paso siguiente.
    Stream<List<MapEntry<String, Map<String, dynamic>>>> fuente;
    if (hasGps) {
      fuente = _cercaDelServidor(me);
    } else {
      // Sólo Bluetooth (sin GPS o sin compartir ubicación): no hay caja que
      // pedir, así que no se pide ninguna lista. Se leen una a una las fichas
      // de quien te ha detectado el aire, que es lo único que se puede ver sin
      // posición. Se relee cada vez que cambia lo que oye el Bluetooth.
      fuente = Stream.fromFuture(_fichasSueltas(bleMeters.keys));
    }
    // El aire manda sobre el GPS: quien te detecta por Bluetooth sale aunque su
    // ficha caiga fuera de la caja o no tenga posición. Esas pocas se piden de
    // una en una, que es una lectura suelta y sí está permitida.
    if (hasGps && bleMeters.isNotEmpty) {
      fuente = fuente.asyncMap((l) async {
        final vistos = l.map((e) => e.key).toSet();
        l.addAll(await _fichasSueltas(bleMeters.keys.where((u) => !vistos.contains(u))));
        return l;
      });
    }

    return fuente.map((docs) {
      final out = <NearbyUser>[];
      final cutoff = DateTime.now().subtract(const Duration(hours: 24));

      for (final doc in docs) {
        if (doc.key == me.uid) continue;
        final other = AppUser.fromMap(doc.key, doc.value);

        // La consulta ya sólo trae gente visible, pero las fichas que se piden
        // sueltas por Bluetooth no pasan por ella: se comprueba aquí también.
        if (!other.visibility) continue;

        if (me.blocked.contains(other.uid) || other.blocked.contains(me.uid)) continue;

        // LAS CUENTAS DE LOS BARRIDOS DE QA NO SE LE ENSEÑAN A UNA PERSONA.
        //
        // Los barridos le ponen al navegador las coordenadas del dueño para
        // poder ver a la gente de demostración, así que cada cuenta que crean
        // nace a SEIS METROS de él. Moverlas lejos después no sirve: nacen
        // nuevas cada dos por tres. La última que le salió, «QA Autor», era la
        // tarjeta grande y la primera de «Moods de la zona».
        //
        // El filtro va AQUÍ y no en la consulta por dos motivos: un `where`
        // sobre un campo que la mayoría de fichas no tienen se las dejaría
        // fuera a todas (Firestore descarta los documentos sin el campo), y
        // porque desde aquí sale también la tira de Home — `uidsCercaProvider`
        // se construye sobre esta misma lista, así que con una línea se arregla
        // en los dos sitios.
        //
        // Y NO es «esconder las de QA a todo el mundo», que dejaría ciegos a
        // los propios barridos y nos daría falsos negativos, que es peor que la
        // basura: depende de QUIÉN mira. Una sesión de pruebas las ve; una
        // persona, no. Ver `AppUser.actorQA`.
        if (doc.value['esQA'] == true && !me.actorQA) continue;

        final mood = other.activeMood;
        // La otra mitad de la reciprocidad: quien no tiene mood vivo no aparece
        // para nadie. `activeMood` ya devuelve null si ha caducado, así que un
        // mood de anoche tampoco cuenta — el mood se pide cada día.
        if (mood == null) continue;
        if (mood.hides) continue; // No molestar oculta
        final last = other.lastOnline;
        if (last != null && last.isBefore(cutoff)) continue;

        // El Bluetooth manda: si te detecta, estáis en el mismo sitio aunque
        // el GPS falle por dentro del local. Y da igual que sean 60 m.
        final ble = bleMeters[other.uid];
        double d;
        if (ble != null) {
          d = ble;
        } else {
          if (!hasGps) continue;
          if (other.lat == null || other.lng == null) continue;
          if (!other.shareLocation) continue;
          d = _haversine(me.lat!, me.lng!, other.lat!, other.lng!);
          if (d > filter.maxMeters) continue;
        }

        // (Aquí filtraba también `sameMoodOnly`. Se retiró con su interruptor:
        // ver el comentario de `NearbyFilter`. Se quita TAMBIÉN de la consulta
        // y no sólo de la hoja — si el recorte se quedara aquí, seguiría
        // recortando para siempre y sin nada que apagar.)
        if (filter.mood != null && mood != filter.mood) continue;

        out.add(
          NearbyUser(
            uid: other.uid,
            name: other.name,
            arroba: other.arroba,
            age: other.age,
            city: other.city,
            bio: other.bio,
            mood: mood,
            meters: d,
            lastOnline: other.lastOnline,
            photoUrl: urlFoto(other.photoUrl),
            estadoTexto: other.activeEstado?.texto ?? '',
            moodPropio: other.activeMoodPropio,
            moodSent: sentTo.contains(other.uid),
            hasChat: chatsWith.containsKey(other.uid),
            chatId: chatsWith[other.uid],
            viaBle: ble != null,
            // Los corazones RECIBIDOS de otra persona ya no se publican: un
            // contador ajeno que se puede vigilar en vivo dice cuándo le llega
            // uno a quién. Aquí va cero a propósito.
            hearts: 0,
            heartGiven: heartsGiven.contains(other.uid),
            // Cumpleaños de verdad: día y mes de `birthDate`. El contador de
            // Home lo sacaba de `uid.hashCode % 4`, o sea que "cumplía años"
            // una cuarta parte de la gente todos los días del año.
            birthday: other.birthDate != null &&
                other.birthDate!.month == DateTime.now().month &&
                other.birthDate!.day == DateTime.now().day,
            // Para el mapa. Ya estaban aqui: son las que acaban de medir la
            // distancia. El mapa las redondea a 50 m antes de pintar nada
            // (ver `core/lejos.dart`).
            lat: other.lat,
            lng: other.lng,
          ),
        );
      }

      out.sort((a, b) {
        final c = a.meters.compareTo(b.meters);
        if (c != 0) return c;
        return (b.lastOnline ?? DateTime(0)).compareTo(a.lastOnline ?? DateTime(0));
      });
      return out;
    });
  }

  /// Cada cuánto se vuelve a pedir Cerca al servidor mientras alguien la mira.
  /// Cada llamada cuesta 1 lectura + las fichas de tu caja (ver `cercaDe`), y
  /// producción va en el plan Spark: 50.000 lecturas al día para todos.
  static const kCercaRefresco = Duration(seconds: 60); // 60 y no 30: producción va en plan Spark (50.000 lecturas/día) y cada vuelta cuesta 1 + vecinos (10-nov-2026)

  final _cercaPide = StreamController<void>.broadcast();
  ({DateTime t, String clave, List<MapEntry<String, Map<String, dynamic>>> lista})? _cercaUltima;

  /// Vuelve a pedir Cerca YA, sin esperar al siguiente refresco. Lo llaman
  /// volver a la pestaña, volver a la app y tirar para refrescar.
  void refrescarCerca() {
    _cercaUltima = null;
    _cercaPide.add(null);
  }

  /// La lista de `cercaDe`, pedida al empezar, cada [kCercaRefresco] y cada
  /// vez que alguien llama a [refrescarCerca].
  ///
  /// `nearbyProvider` rehace este stream cada vez que cambia algo tuyo (la
  /// ficha, una lectura del Bluetooth, un mood enviado…), y eso pueden ser
  /// varias veces por minuto. Por eso, si la última respuesta es reciente y
  /// sigues en el mismo sitio con el mismo mood, se reutiliza en vez de volver
  /// a llamar: cada llamada son lecturas, y el servidor además frena a quien
  /// llama demasiado.
  ///
  /// Si una llamada falla se queda lo último que hubiera; si falla la primera,
  /// se reintenta a los pocos segundos (sin emitir una lista vacía, que en
  /// pantalla sería un «no hay nadie cerca» falso).
  Stream<List<MapEntry<String, Map<String, dynamic>>>> _cercaDelServidor(AppUser me) {
    final clave = '${me.lat!.toStringAsFixed(4)},${me.lng!.toStringAsFixed(4)},${me.activeMood?.name}';
    late final StreamController<List<MapEntry<String, Map<String, dynamic>>>> ctl;
    Timer? periodico, reintento;
    StreamSubscription<void>? pedidos;
    var ocupado = false;

    Future<void> pide() async {
      if (ocupado || ctl.isClosed) return;
      ocupado = true;
      try {
        final r = await Backend.callable(fns, 'cercaDe').call(<String, dynamic>{});
        final personas = ((r.data as Map?)?['personas'] as List?) ?? const [];
        final lista = <MapEntry<String, Map<String, dynamic>>>[
          for (final p in personas)
            if (p is Map && p['uid'] is String && p['d'] is Map)
              MapEntry(p['uid'] as String, _deCercaDe(p['d'] as Map)),
        ];
        _cercaUltima = (t: DateTime.now(), clave: clave, lista: lista);
        if (!ctl.isClosed) ctl.add(List.of(lista));
      } catch (e) {
        debugPrint('cercaDe: $e');
        if (_cercaUltima == null && !ctl.isClosed) {
          reintento?.cancel();
          reintento = Timer(const Duration(seconds: 5), pide);
        }
      } finally {
        ocupado = false;
      }
    }

    ctl = StreamController(
      onListen: () {
        final u = _cercaUltima;
        if (u != null && u.clave == clave && DateTime.now().difference(u.t) < const Duration(seconds: 15)) {
          ctl.add(List.of(u.lista));
        } else {
          pide();
        }
        periodico = Timer.periodic(kCercaRefresco, (_) => pide());
        pedidos = _cercaPide.stream.listen((_) => pide());
      },
      onCancel: () {
        periodico?.cancel();
        reintento?.cancel();
        pedidos?.cancel();
      },
    );
    return ctl.stream;
  }

  /// Lo que manda `cercaDe` de cada ficha, pasado a lo que espera
  /// `AppUser.fromMap`: las fechas llegan en milisegundos (un `Timestamp` no
  /// viaja bien por una callable) y los mapas, sin tipar.
  static Map<String, dynamic> _deCercaDe(Map raw) {
    Object? limpia(Object? v) => v is Map
        ? {for (final e in v.entries) '${e.key}': limpia(e.value)}
        : v is List
            ? [for (final x in v) limpia(x)]
            : v;
    final d = <String, dynamic>{for (final e in raw.entries) '${e.key}': limpia(e.value)};
    for (final k in const ['birthDate', 'moodUpdatedAt', 'moodExpiresAt', 'lastOnline']) {
      final v = d[k];
      d[k] = v is num ? DateTime.fromMillisecondsSinceEpoch(v.toInt()) : null;
    }
    return d;
  }

  /// Fichas concretas, de una en una.
  ///
  /// Existe por el Bluetooth: leer un documento suelto (`get`) sí está
  /// permitido —de ahí salen ya el nombre y el mood de una conversación—,
  /// mientras que recorrer la colección (`list`) es la consulta de Cerca y
  /// tiene que ir con su caja. El tope de 20 es para que un escaneo raro no
  /// dispare veinte mil lecturas.
  Future<List<MapEntry<String, Map<String, dynamic>>>> _fichasSueltas(Iterable<String> uids) async {
    final ids = uids.where((u) => u.isNotEmpty).take(20).toList();
    if (ids.isEmpty) return [];
    final snaps = await Future.wait(ids.map((u) => db.doc('users/$u').get()));
    return [
      for (final s in snaps)
        if (s.data() case final d?) MapEntry(s.id, d),
    ];
  }

  Future<NearbyUser?> personById(String otherUid, AppUser me) async {
    final s = await db.doc('users/$otherUid').get();
    if (!s.exists) return null;
    final o = AppUser.fromMap(s.id, s.data()!);
    // El corazón NO se mira aquí. `hearts` sólo lo lee su remitente y la regla
    // deniega la lectura exista o no el documento (es lo que impide usarla de
    // oráculo), así que este `get` tumbaba la ficha entera con un error de
    // permisos en cuanto no le habías dado un corazón a esa persona. Quien
    // pinta la ficha ya lo resuelve con `heartsGivenProvider`, que es además el
    // que se mantiene al día al darlo y quitarlo.
    final d = (me.lat != null && o.lat != null) ? _haversine(me.lat!, me.lng!, o.lat!, o.lng!) : 50.0;
    return NearbyUser(
      uid: o.uid,
      name: o.name,
      arroba: o.arroba,
      age: o.age,
      city: o.city,
      bio: o.bio,
      mood: o.activeMood,
      meters: d,
      lastOnline: o.lastOnline,
      photoUrl: urlFoto(o.photoUrl),
      estadoTexto: o.activeEstado?.texto ?? '',
      moodPropio: o.activeMoodPropio,
      hearts: 0, // ver watchNearby: los corazones recibidos son privados
      heartGiven: false, // lo resuelve heartsGivenProvider en la ficha
      lat: o.lat,
      lng: o.lng,
    );
  }

  // ── Solicitud de mood ─────────────────────────────────────────────────
  /// Envía la SOLICITUD de mood: queda pendiente hasta que la otra persona la
  /// acepta, y sólo entonces nace el chat. No confundir con el corazón.
  Future<void> sendMood(String toUid, AppUser me, {String mensaje = ''}) async {
    final u = uid;
    if (u == null) return;
    final m = mensaje.trim();
    await db.doc('likes/${u}_$toUid').set({
      'fromUser': u,
      'toUser': toUid,
      'status': 'pending',
      'createdAt': FieldValue.serverTimestamp(),
      'fromName': me.name,
      'fromMood': me.activeMood?.key,
      if (m.isNotEmpty) 'mensaje': m.substring(0, m.length.clamp(0, kMensajeMoodMaxLen)),
    });
  }

  /// VÍA DIRECTA: abre conversación con alguien A QUIEN SIGUES, sin solicitud.
  ///
  /// Por dentro es la misma solicitud de mood de siempre, sólo que NACE ya
  /// aceptada. Que no sea un camino aparte es a propósito: el chat lo sigue
  /// creando sólo el servidor (`onLikeCreated` → `createChat`), con la misma
  /// forma y el mismo id determinista, así que no hay dos maneras de que exista
  /// una conversación. Quien comprueba el seguimiento es el motor de reglas
  /// (`entraDirecto`), no esto: mandar 'accepted' sin seguirle se deniega.
  ///
  /// Devuelve el id del chat cuando ya existe, para poder entrar en él. Se
  /// espera al documento porque lo escribe la Function y tarda su momento; si
  /// no llega a tiempo se devuelve el id igual (es determinista) y la pantalla
  /// del chat se encontrará el documento en cuanto aparezca.
  Future<String?> abrirChatDirecto(String toUid, AppUser me) async {
    final u = uid;
    if (u == null || u == toUid) return null;
    final id = chatIdCon(toUid);
    // Si ya había una solicitud MÍA pendiente, estorba: `set` sobre ella sería
    // un update y las reglas sólo dejan actualizar a quien la recibe. Se retira
    // primero (retirar la propia sí se puede) y se escribe la directa. Si ya
    // estaba aceptada, el borrado se deniega y el `set` también — pero entonces
    // el chat ya existe, que es justo lo que se quería.
    try {
      await db.doc('likes/${u}_$toUid').delete();
    } catch (_) {}
    try {
      await db.doc('likes/${u}_$toUid').set({
        'fromUser': u,
        'toUser': toUid,
        'status': 'accepted',
        'createdAt': FieldValue.serverTimestamp(),
        'resolvedAt': FieldValue.serverTimestamp(),
        'fromName': me.name,
        'fromMood': me.activeMood?.key,
      });
    } catch (_) {}
    // Se PREGUNTA en vez de escuchar, a propósito. Un `snapshots().firstWhere(...)
    // .timeout(...)` parece más limpio y tiene una fuga: el `timeout` corta el
    // Future pero NO cancela la suscripción de debajo, así que cada vez que la
    // Function tardara más de la cuenta quedaría un listener vivo para siempre
    // contra el documento. Con varias fichas seguidas eso es una escucha
    // permanente por cada intento fallido.
    //
    // Y la pregunta va DENTRO de un try. Mientras el chat no existe, leerlo no
    // devuelve "no está": devuelve PERMISSION_DENIED. La regla de `chats` es
    // `uid() in resource.data.users`, y en un documento que no existe
    // `resource` es nulo, así que la condición ni siquiera se puede evaluar.
    // Sin este try, la primerísima vuelta del bucle reventaba, la excepción
    // subía hasta la ficha y el botón se quedaba en un "no se pudo": la
    // conversación se abría igual (la crea la Function) pero NUNCA se entraba
    // en ella. Un fallo aquí es sólo "todavía no está", que es justo lo que se
    // está esperando.
    for (var i = 0; i < 24; i++) {
      try {
        if ((await db.doc('chats/$id').get()).exists) return id;
      } catch (_) {}
      await Future<void>.delayed(const Duration(milliseconds: 500));
    }
    return id;
  }

  /// El id del chat con alguien. Es determinista —los dos uid ordenados y
  /// unidos por "_"— y tiene que calcularse EXACTAMENTE igual que en las
  /// Functions (`chatIdFor`, firebase/functions/index.js): si los dos lados no
  /// coinciden, se crearían dos conversaciones para el mismo par.
  String? chatIdCon(String otroUid) {
    final u = uid;
    if (u == null) return null;
    final par = [u, otroUid]..sort();
    return par.join('_');
  }

  /// Solicitudes que yo he enviado (para pintar la acción como "enviada").
  Stream<Set<String>> watchSent() {
    final u = uid;
    if (u == null) return Stream.value(const {});
    return db
        .collection('likes')
        .where('fromUser', isEqualTo: u)
        .snapshots()
        .map((s) => s.docs.map((d) => d.data()['toUser'] as String).toSet());
  }

  /// Solicitudes de mood entrantes pendientes de responder.
  Stream<List<Like>> watchIncoming() {
    final u = uid;
    if (u == null) return Stream.value(const []);
    return db
        .collection('likes')
        .where('toUser', isEqualTo: u)
        .where('status', isEqualTo: 'pending')
        .snapshots()
        .map((s) => s.docs.map((d) => Like.fromMap(d.id, d.data())).toList());
  }

  /// Retira una solicitud de mood que aún no han contestado. No avisa a nadie:
  /// igual que ignorar, retirarla es invisible para la otra persona.
  Future<void> cancelMood(String toUid) async {
    final u = uid;
    if (u == null) return;
    await db.doc('likes/${u}_$toUid').delete();
  }

  Future<void> acceptLike(String likeId) async =>
      db.doc('likes/$likeId').update({'status': 'accepted', 'resolvedAt': FieldValue.serverTimestamp()});
  Future<void> ignoreLike(String likeId) async =>
      db.doc('likes/$likeId').update({'status': 'ignored', 'resolvedAt': FieldValue.serverTimestamp()});

  // ── Corazones ─────────────────────────────────────────────────────────
  /// Da un corazón. Es SÓLO un contador: no manda ninguna solicitud, no abre
  /// chat y no hay nada que aceptar.
  ///
  /// El id es determinista (`{yo}_{el otro}`), así que darle mil veces al botón
  /// escribe siempre el mismo documento y el contador sube una vez y una sola.
  /// Quien lo apunta es el servidor, y lo apunta ANÓNIMO: al otro le llega un
  /// recibo sin remite y con el retardo de la franja. Desde aquí no se puede
  /// tocar nada de eso.
  Future<void> giveHeart(String toUid) async {
    final u = uid;
    if (u == null) return;
    await db.doc('hearts/${u}_$toUid').set({
      'fromUser': u,
      'toUser': toUid,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  /// Retira el corazón. Si aún no se había revelado, el recibo desaparece; si
  /// ya se reveló, el contador del otro NO baja — un número que parpadea es una
  /// forma de hacer señales, y delata el momento.
  Future<void> removeHeart(String toUid) async {
    final u = uid;
    if (u == null) return;
    await db.doc('hearts/${u}_$toUid').delete();
  }

  /// Corazones RECIBIDOS ya revelados. No hay remite que devolver: cada recibo
  /// es una fecha y nada más, porque el servidor no guarda en él quién lo dio.
  ///
  /// Se consulta cada minuto en vez de escuchar en vivo, y por dos razones. La
  /// técnica: el filtro `revealAt <= ahora` se congela con la consulta, así que
  /// un `snapshots()` no traería nunca los recibos que se van revelando. La de
  /// fondo: un contador que salta en el mismo segundo en que alguien te da un
  /// corazón es justo la pista que aquí no puede existir.
  Stream<List<CorazonRecibido>> watchHeartHits() async* {
    final u = uid;
    if (u == null) {
      yield const [];
      return;
    }
    Future<List<CorazonRecibido>> leer() async {
      try {
        return await _leerRecibos(u);
      } catch (e) {
        // Que esto reviente en silencio es lo peor que puede pasar aquí: la
        // pantalla cae al `?? const []` de arriba y enseña "Aún no tienes
        // corazones" — una bandeja vacía es indistinguible de una bandeja
        // rota. Se deja dicho en la consola.
        debugPrint('no se pudieron leer los corazones recibidos: $e');
        return const [];
      }
    }

    yield await leer();
    yield* Stream.periodic(const Duration(minutes: 1)).asyncMap((_) => leer());
  }

  /// El MARGEN del corte de `revealAt`, y no es un detalle: sin él la bandeja
  /// de corazones se queda VACÍA para todo el mundo, siempre.
  ///
  /// La regla de `heartHits` exige `resource.data.revealAt <= request.time`. En
  /// una consulta de lista, el motor no comprueba eso documento a documento:
  /// comprueba que **el tope de la consulta** lo garantice. Y el tope lo pone
  /// el cliente con su propio reloj. Si el reloj del cliente va aunque sea un
  /// pelo por delante del servidor, el tope cae en el futuro, el motor no puede
  /// demostrar que todo lo devuelto cumple la regla, y deniega LA CONSULTA
  /// ENTERA. Medido contra el emulador el 21-ago-2026: con el tope en "ahora"
  /// devuelve las 4 filas; con el tope 2 segundos por delante, 403.
  ///
  /// Lo que se veía era lo peor posible: no un error, sino "Aún no tienes
  /// corazones" — una bandeja rota y una bandeja vacía se pintan igual.
  ///
  /// Un minuto de margen se lo traga la propia mecánica: `revealAt` ya va
  /// redondeado a cuartos de hora, así que atrasar el corte 60 s no esconde
  /// nada que fuera a verse antes.
  static const kMargenRevelado = Duration(minutes: 4);//EXPERIMENTO

  Future<List<CorazonRecibido>> _leerRecibos(String u) async {
      final s = await db
          .collection('heartHits')
          .where('toUser', isEqualTo: u)
          .where('revealAt',
              isLessThanOrEqualTo: Timestamp.fromDate(DateTime.now().subtract(kMargenRevelado)))
          .orderBy('revealAt', descending: true)
          .limit(500)
          .get();
      return s.docs.map((d) {
        final m = d.data();
        // `fromUser` sólo está en los recibos NUEVOS. Que falte no es un error
        // ni un dato a medias: es un corazón de los que se dieron cuando el
        // recibo no llevaba remite. Ver `CorazonRecibido`.
        return CorazonRecibido(
          cuando: (m['revealAt'] as Timestamp).toDate(),
          deUid: m['fromUser'] as String?,
        );
      }).toList();
  }

  /// A quién le he dado corazón (para pintarlo lleno y poder quitarlo).
  Stream<Set<String>> watchHeartsGiven() {
    final u = uid;
    if (u == null) return Stream.value(const {});
    return db
        .collection('hearts')
        .where('fromUser', isEqualTo: u)
        .snapshots()
        .map((s) => s.docs.map((d) => d.data()['toUser'] as String).toSet());
  }

  // ── Seguir ────────────────────────────────────────────────────────────
  //
  // SEGUIR NO ES PODER HABLAR. Seguir sirve para VER EL CONTENIDO de alguien
  // (sus historias, sus destacados, sus fotos). La conversación la abre la
  // SOLICITUD DE MOOD (`sendMoodRequest`), que vive más abajo y no se toca
  // desde aquí. Ninguna de las dos habilita a la otra, a propósito.
  //
  // Y no tiene nada que ver con Cerca: allí la gente sale por cercanía y mood.
  // Seguir a alguien no le hace aparecer, ni dejar de seguirle le quita.
  //
  // El documento es `follows/{from}_{to}`: un id determinista, como en
  // `hearts` y en `likes`. Así no puede haber dos "sigues" del mismo par, y
  // las reglas pueden exigir que el `from` seas tú comparándolo con el id.

  /// Empieza a seguir a alguien.
  ///
  /// Si su perfil es PÚBLICO el seguimiento nace activo; si es PRIVADO nace
  /// pendiente y es una solicitud, que sólo esa persona puede aceptar. Quién
  /// decide eso no es este método: las reglas releen `profilePrivate` del
  /// destinatario y rechazan la escritura si el estado no cuadra con él. Aquí
  /// se manda el que toca para no provocar un error evitable, pero mentir no
  /// sirve de nada.
  Future<void> seguir(String toUid, {required bool privado}) async {
    final u = uid;
    if (u == null || u == toUid) return;
    final doc = db.doc('follows/${u}_$toUid');

    // ── SE MIRA ANTES DE ESCRIBIR ───────────────────────────────────────
    //
    // Las reglas sólo dejan CREAR este documento: modificarlo es cosa de quien
    // te sigue, que es quien acepta. Un `set` sobre uno que ya existe no es un
    // `create`, es un `update`, y se lleva un 403 → «No se ha podido hacer».
    //
    // Y eso pasa de verdad: si el botón y el servidor se desincronizan (visto:
    // botón en «Seguir» con el documento ya en `activo`), la persona pulsa
    // «Seguir» sobre alguien a quien YA sigue y ve un error sin haber hecho
    // nada raro. Seguir a quien ya sigues no es un fallo: es que no hay nada
    // que hacer.
    //
    // ── PERO SI NO SE PUEDE MIRAR, SE ESCRIBE IGUAL ─────────────────────
    //
    // Este mismo `get` llegó a romper `seguir()` del todo. Sobre un documento
    // que NO existe, la regla de lectura (`firestore.rules:947`,
    // `uid() == resource.data.from`) desreferencia un `resource` nulo: eso no
    // es «no encontrado», es un error de evaluación, o sea un 403. Y el
    // documento no existe justo cuando vas a seguir a alguien nuevo — el único
    // caso que importa. Medido: 40 pulsaciones, 10 errores y el botón sin
    // avanzar ni una vez.
    //
    // Así que un `get` que falla NO es «ya existe»: es «no lo sé», y ante la
    // duda se escribe. Lo peor que puede pasar entonces es el 403 de reescribir
    // uno existente, que es exactamente lo que había antes de este guardián.
    var yaEsta = false;
    try {
      yaEsta = (await doc.get()).exists;
    } catch (e) {
      debugPrint('seguir: no se ha podido mirar si ya existe ($e); se escribe');
    }
    if (yaEsta) return;

    await doc.set({
      'from': u,
      'to': toUid,
      'state': privado ? 'pendiente' : 'activo',
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  /// Dejar de seguir, y también CANCELAR una solicitud que aún no han
  /// contestado: son el mismo documento, así que son la misma operación.
  Future<void> dejarDeSeguir(String toUid) async {
    final u = uid;
    if (u == null) return;
    await db.doc('follows/${u}_$toUid').delete();
  }

  /// Aceptar a quien ha pedido seguirte. Sólo cambia el estado: las reglas no
  /// dejan tocar ningún otro campo, para que aceptar no pueda reescribir de
  /// quién era la solicitud.
  Future<void> aceptarSeguidor(String fromUid) async {
    final u = uid;
    if (u == null) return;
    await db.doc('follows/${fromUid}_$u').update({
      'state': 'activo',
      'acceptedAt': FieldValue.serverTimestamp(),
    });
  }

  /// Rechazar la solicitud, o quitarse de encima a un seguidor que ya lo era.
  /// Las dos cosas son borrar el documento; la diferencia es sólo el momento.
  Future<void> rechazarSeguidor(String fromUid) async {
    final u = uid;
    if (u == null) return;
    await db.doc('follows/${fromUid}_$u').delete();
  }

  /// A quién sigo y en qué punto. Es lo que pinta el botón de la ficha, así
  /// que tiene que distinguir "siguiendo" de "solicitado": los dos son un
  /// documento, y sin el estado el botón diría "Dejar de seguir" a quien
  /// todavía no le han dicho que sí.
  Stream<Map<String, EstadoSeguimiento>> watchSiguiendo() {
    final u = uid;
    if (u == null) return Stream.value(const {});
    return db
        .collection('follows')
        .where('from', isEqualTo: u)
        .snapshots()
        .map((s) => {
              for (final d in s.docs)
                (d.data()['to'] as String? ?? ''): Seguimiento.fromMap(d.id, d.data()).estado,
            }..remove(''));
  }

  /// Quién ha pedido seguirme y aún no le he contestado. Sólo tiene sentido
  /// con el perfil privado: con uno público nadie llega a pedir nada.
  Stream<List<Seguimiento>> watchSolicitudesDeSeguimiento() {
    final u = uid;
    if (u == null) return Stream.value(const []);
    return db
        .collection('follows')
        .where('to', isEqualTo: u)
        .where('state', isEqualTo: 'pendiente')
        .snapshots()
        .map((s) => s.docs.map((d) => Seguimiento.fromMap(d.id, d.data())).toList());
  }

  /// Quién me sigue YA (aceptados). Hace falta para saber si alguien puede ver
  /// tu contenido cuando tienes el perfil privado.
  Stream<Set<String>> watchSeguidores() {
    final u = uid;
    if (u == null) return Stream.value(const {});
    return db
        .collection('follows')
        .where('to', isEqualTo: u)
        .where('state', isEqualTo: 'activo')
        .snapshots()
        .map((s) => s.docs.map((d) => d.data()['from'] as String).toSet());
  }

  // ── Listas de seguidores y seguidos (S·Seguidores) ────────────────────
  //
  // POR QUÉ PAGINADO Y POR QUÉ ASÍ. Firestore tiene dos topes que ya han
  // mordido en este proyecto: **10 accesos a documentos por consulta** (el que
  // dejó la tira de historias vacía con 43 personas cerca) y **30 elementos en
  // un `whereIn`** (el que recorta `uidsCercaProvider`). Estas dos listas los
  // esquivan sin acercarse a ninguno, y cada decisión es por eso:
  //
  //  · la consulta de `follows` lleva UNA sola igualdad (`to` o `from`) y
  //    ordena por `__name__`. Eso lo sirve el índice automático de un solo
  //    campo; en cuanto se le añade el `state == 'activo'` a la consulta hace
  //    falta un índice compuesto, y el emulador NO avisa de que falta (los
  //    crea al vuelo), así que se descubriría en producción con la lista
  //    vacía. El estado se filtra aquí abajo, en el cliente;
  //  · la regla de lectura de `follows` sólo mira `resource.data` —ni un
  //    `get()`—, así que el tope de 10 no entra en juego por muchos que
  //    vengan;
  //  · las fichas de la página se piden con `get` de una en una (`fichasDe`) y
  //    NO con un `whereIn`. No es un descuido: `allow get` de `users` es
  //    `signedIn()` a secas, mientras que `allow list` exige `tieneMood(uid())`.
  //    Con un `whereIn` la lista entera se caería —vacía y sin explicación— el
  //    día que a alguien se le caducara el mood mirando a sus seguidores, que
  //    es exactamente la clase de fallo que ya se pagó una vez. Son 24 lecturas
  //    por página, y sólo de la página que se está mirando.
  //
  // Y no hace falta ningún sello desnormalizado tipo `autorPrivado`: aquél
  // existía para que la REGLA no tuviera que hacer `get()` dentro de un `list`,
  // y aquí la regla no hace ninguno.

  /// Cuántas relaciones se piden de golpe. También es el tope de fichas que
  /// resuelve `fichasDe` en una tanda.
  static const kPaginaSeguir = 24;

  /// Una página de SEGUIDORES (`seguidores: true`) o de SEGUIDOS.
  ///
  /// Devuelve las relaciones crudas —las fichas van aparte, con [fichasDe]— y
  /// el último documento leído, que es por donde arranca la página siguiente.
  /// `hayMas` es "el servidor ha llenado la página": puede quedarse corto y
  /// decir que sí, y lo peor que pasa es una vuelta de más que vuelve vacía.
  Future<({List<Seguimiento> filas, QueryDocumentSnapshot<Map<String, dynamic>>? ultimo, bool hayMas})>
      paginaDeSeguir({required bool seguidores, QueryDocumentSnapshot<Map<String, dynamic>>? desde}) async {
    final u = uid;
    if (u == null) return (filas: const <Seguimiento>[], ultimo: null, hayMas: false);
    var q = db
        .collection('follows')
        .where(seguidores ? 'to' : 'from', isEqualTo: u)
        .orderBy(FieldPath.documentId)
        .limit(kPaginaSeguir);
    if (desde != null) q = q.startAfterDocument(desde);
    final s = await q.get();
    final filas = <Seguimiento>[];
    for (final d in s.docs) {
      final seg = Seguimiento.fromMap(d.id, d.data());
      if (seg.from.isEmpty || seg.to.isEmpty) continue;
      // En SEGUIDORES sólo los aceptados: quien ha pedido seguirte y aún no le
      // has contestado no es un seguidor, y contestarle es otra pantalla
      // (`SolicitudesSeguimientoScreen`). En SEGUIDOS sí entran las pendientes,
      // porque ahí las solicitudes son TUYAS: verlas es lo único que permite
      // retirarlas, y el botón ya las pinta como "Solicitado".
      if (seguidores && seg.estado != EstadoSeguimiento.siguiendo) continue;
      filas.add(seg);
    }
    return (
      filas: filas,
      ultimo: s.docs.isEmpty ? null : s.docs.last,
      hayMas: s.docs.length == kPaginaSeguir,
    );
  }

  /// Las fichas de esa gente, de una en una y en paralelo. Ver el comentario de
  /// arriba para por qué NO es un `whereIn`.
  ///
  /// Lo que no se pueda leer se cae de la lista en silencio (una cuenta borrada
  /// deja su `follows` colgando un rato): la pantalla enseña lo que hay en vez
  /// de romperse entera por una fila.
  Future<Map<String, AppUser>> fichasDe(Iterable<String> uids) async {
    final ids = uids.where((u) => u.isNotEmpty).toSet().take(kPaginaSeguir).toList();
    if (ids.isEmpty) return const {};
    Future<AppUser?> una(String u) async {
      try {
        final s = await db.doc('users/$u').get();
        final d = s.data();
        return d == null ? null : AppUser.fromMap(s.id, d);
      } catch (e) {
        debugPrint('no se pudo leer la ficha de $u: $e');
        return null;
      }
    }

    final lista = await Future.wait(ids.map(una));
    return {for (final a in lista) if (a != null) a.uid: a};
  }

  // AQUÍ VIVÍA `contadoresSeguirDeRespaldo`, y no se ha ido por sobrar.
  //
  // Contaba `follows` por agregación cuando en la ficha no constaba el número.
  // No podía funcionar: la regla de `follows` decide mirando el documento, y
  // AL CONTAR NO HAY DOCUMENTO. Devolvía 403 siempre — disfrazado por el SDK
  // de `[code=unavailable]`, que el navegador pinta como si fuera CORS.
  //
  // Los contadores salen de `users/{uid}.seguidoresCount` y `seguidosCount`,
  // que mantiene el servidor y que las reglas hacen públicos a propósito. Ver
  // `contadoresDeSeguirProvider` en `screens/seguidores.dart`.

  /// Si el perfil de otra persona es privado. Se escucha en vivo porque el
  /// botón de seguir depende de ello: si alguien pasa su perfil a privado
  /// mientras lo tienes delante, "Seguir" tiene que empezar a pedir permiso.
  ///
  /// No estar el campo es ser PÚBLICO: las cuentas de antes de que esto
  /// existiera no lo llevan, y lo que eran es públicas.
  Stream<bool> watchPerfilPrivado(String otroUid) => db
      .doc('users/$otroUid')
      .snapshots()
      .map((d) => (d.data()?['profilePrivate'] ?? false) as bool);

  // ── La franja de edad a la que sales ──────────────────────────────────
  //
  // POR QUÉ EL TOKEN Y NO LA FICHA. La regla que aplica el filtro es un `list`
  // sobre `users`, y ahí hay un límite del motor que ya costó una vez: **un
  // valor traído con `get()` no se puede comparar contra `resource.data` en
  // una consulta de lista** (comprobado contra el emulador el 11-ago-2026, ver
  // el comentario largo de `match /users` en firestore.rules; el síntoma es
  // Cerca VACÍA, no un error legible). O sea que la regla no puede mirar la
  // edad de quien consulta en su propia ficha.
  //
  // Lo que sí puede mirar es el TOKEN, que ya viene resuelto con la petición.
  // Por eso el servidor le sella a cada cuenta su edad como reclamación
  // (`edad`), y la regla compara esa cifra contra el `verMeEdadMin`/`Max` de
  // cada documento devuelto. Quien sella es el servidor y sólo el servidor
  // (`sellarEdad` y `onUsuarioCreado`, en firebase/functions/index.js): nadie
  // puede escribirse una edad a medida.
  //
  // SIN SELLO NO SE VE A NADIE. Hasta noviembre de 2026 era al revés («sin
  // sello no se filtra»), pero desde que moodi tiene dos mundos (menores de
  // 14 a 17 y adultos de 18 en adelante, que no se cruzan en nada) el sello
  // lleva también el MUNDO (`mundo`), y sin él las reglas no saben de qué lado
  // estás: fallan CERRADO y no te dejan leer la ficha de nadie. El servidor
  // sella al crearse la ficha y otra vez al cumplir 18 (`functions/mundos.js`);
  // a la app sólo le toca refrescar el token cuando el que tiene no cuadra con
  // su ficha. Eso es [asegurarSelloMundo].

  /// Para qué `mundo|edad` de la ficha se pidió ya el sello en esta sesión:
  /// así un servidor que no contesta no se llama en bucle en cada emisión de
  /// `watchMe`, pero un cambio de verdad (cumplir años) sí se vuelve a pedir.
  String? _selloPedidoPara;
  Future<void>? _selloEnCurso;

  /// Comprueba que el token lleva el `mundo` y la `edad` de tu ficha y, si no,
  /// pide al servidor que los selle (`sellarEdad`) y fuerza un token nuevo.
  ///
  /// Se llama al terminar el alta (la ficha acaba de nacer y el token que hay
  /// es de antes) y cada vez que `watchMe` trae la ficha, que es donde se ve
  /// que el servidor te ha cambiado de mundo al cumplir 18. Refrescar el token
  /// basta: Firestore se reconecta solo con el nuevo.
  Future<void> asegurarSelloMundo({bool forzar = false}) {
    return _selloEnCurso ??= _asegurarSelloMundo(forzar).whenComplete(() => _selloEnCurso = null);
  }

  Future<void> _asegurarSelloMundo(bool forzar) async {
    final u = auth.currentUser;
    if (u == null) return;
    try {
      final ficha = _miFichaCache;
      final r = await u.getIdTokenResult();
      final tokMundo = r.claims?['mundo'] as String?;
      final tokEdad = (r.claims?['edad'] as num?)?.toInt();
      final clave = '${ficha?.mundo}|${ficha?.age}';
      final cuadra = tokMundo != null &&
          tokEdad != null &&
          ficha != null &&
          ficha.mundo == tokMundo &&
          ficha.age == tokEdad;
      if (cuadra && !forzar) return;
      if (!forzar && _selloPedidoPara == clave) return;
      _selloPedidoPara = clave;
      await Backend.callable(fns, 'sellarEdad').call(<String, dynamic>{});
      await u.getIdTokenResult(true);
    } catch (e) {
      debugPrint('no se pudo sellar el mundo: $e');
    }
  }

  /// La guarda `watchMe` al pasar, y de paso mira si el token sigue cuadrando
  /// con ella (ver [asegurarSelloMundo]).
  void recordarMiFicha(AppUser? u) {
    _miFichaCache = u;
    if (u != null && u.isComplete) unawaited(asegurarSelloMundo());
  }
  AppUser? _miFichaCache;

  /// **Mi propia ficha**, de la copia que deja `watchMe` al pasar si ya la hay,
  /// y de red sólo si todavía no la hay.
  ///
  /// La usa la lista de chats para saber si quien mira es una persona o un
  /// barrido de QA, y ahí importa no encadenar una lectura más por emisión:
  /// `watchChats` ya pide el perfil del otro de CADA conversación, una detrás
  /// de otra.
  Future<AppUser?> _fichaPropia(String u) async {
    if (_miFichaCache != null) return _miFichaCache;
    try {
      final s = await db.doc('users/$u').get();
      final d = s.data();
      return d == null ? null : AppUser.fromMap(s.id, d);
    } catch (e) {
      debugPrint('no se pudo leer mi ficha: $e');
      return null;
    }
  }

  /// Cambiar el color personal (Ajustes). Se guarda la CLAVE, no el color: ver
  /// `ColorPerfil`.
  Future<void> setColorPerfil(ColorPerfil c) async {
    final u = uid;
    if (u == null) return;
    await db.doc('users/$u').update({'colorPerfil': c.clave});
  }

  /// Guarda la FOTO DE FONDO de la cabecera y su encuadre.
  ///
  /// Los campos van planos (`fondoUrl`, `fondoRuta`, `fondoX`…) por lo mismo
  /// que `photoUrl` y `colorPerfil`: es lo que ya saben leer las siembras y las
  /// herramientas de `firebase/`. Ver `FondoPerfil`.
  Future<void> setFondoPerfil(FondoPerfil f) async {
    final u = uid;
    if (u == null) return;
    await db.doc('users/$u').update({
      'fondoUrl': f.url,
      'fondoRuta': f.ruta,
      'fondoX': f.x,
      'fondoY': f.y,
      'fondoZoom': f.zoom,
    });
  }

  /// Quita la foto de fondo: la ficha vuelve a enseñar SU COLOR, el que esa
  /// persona eligió — que siempre existe, porque sin elegir sale de su uid.
  /// Nunca un violeta de fábrica.
  ///
  /// Se borra también el fichero del bucket. Aquí no hay un disparador que
  /// limpie solo como con las fotos de la galería (`onFotoDeleted` cuelga del
  /// apunte de Firestore, y el fondo no tiene apunte), así que si no se borra
  /// desde aquí se queda ahí para siempre. Si el borrado falla no se para: es
  /// peor dejar la foto puesta en el perfil que dejar un fichero suelto.
  Future<void> quitarFondoPerfil(FondoPerfil? actual) async {
    final u = uid;
    if (u == null) return;
    await db.doc('users/$u').update({
      'fondoUrl': FieldValue.delete(),
      'fondoRuta': FieldValue.delete(),
      'fondoX': FieldValue.delete(),
      'fondoY': FieldValue.delete(),
      'fondoZoom': FieldValue.delete(),
    });
    final ruta = actual?.ruta;
    if (ruta != null && ruta.isNotEmpty) {
      try {
        await fotos.borrar(ruta);
      } catch (e) {
        debugPrint('el fondo se quitó pero el fichero sigue ahí: $e');
      }
    }
  }

  /// Guardar la franja. Se recortan aquí los dos extremos además de en la
  /// pantalla y en las reglas: los tres sitios, porque cada uno es el último
  /// para alguien (la pantalla para quien la usa, esto para quien llame al
  /// método, y la regla para un cliente hecho a mano).
  Future<void> setFranjaEdad(int min, int max) async {
    final u = uid;
    if (u == null) return;
    // Los topes dependen del MUNDO: un menor tiene la franja fija en 14-17 (no
    // la puede tocar; las reglas tampoco le dejan) y un adulto se mueve entre
    // 18 y 120. Las dos franjas no se tocan nunca, y eso es lo que separa los
    // dos mundos en la consulta de Cerca.
    final mundo = (await db.doc('users/$u').get()).data()?['mundo'] as String?;
    final f = franjaDelMundo(mundo);
    if (mundo == kMundoMenor) {
      await db.doc('users/$u').update({'verMeEdadMin': f.min, 'verMeEdadMax': f.max});
      return;
    }
    final lo = min.clamp(f.min, f.max);
    final hi = max.clamp(lo, f.max);
    await db.doc('users/$u').update({'verMeEdadMin': lo, 'verMeEdadMax': hi});
  }

  /// El SELLO DE AUTOR que lleva copiado cada apunte de foto o de destacado.
  ///
  /// Se lee la ficha en el momento de publicar en vez de fiarse de nada
  /// guardado: las reglas comprueban que el sello cuadre con la ficha, así que
  /// mentir aquí sólo consigue que la escritura se deniegue. Ver
  /// `selloDeAutorCuadra` y `puedeListarApunte` en `firebase/firestore.rules`
  /// (y `selloAutor` en `functions/mundos.js`, que es lo mismo en el servidor).
  ///
  /// Con los dos mundos el sello es distinto según quién publica:
  ///  · un ADULTO: `autorPrivado` es su privacidad de verdad, como siempre;
  ///  · un MENOR: `autorPrivado` va SIEMPRE a `true` y su privacidad real va en
  ///    `abiertoMenores`. Así la tira de las versiones publicadas, que pide
  ///    `autorPrivado == false`, nunca puede traer nada de un menor.
  /// Sin mundo en la ficha (el servidor aún no la ha sellado) se manda el de
  /// adulto, que para un menor la regla rechaza: falla cerrado.
  Future<Map<String, dynamic>> _selloAutor() async {
    final u = uid;
    if (u == null) return {'autorPrivado': true};
    final d = (await db.doc('users/$u').get()).data() ?? const {};
    final privado = (d['profilePrivate'] ?? false) as bool;
    if (d['mundo'] == kMundoMenor) {
      return {'autorPrivado': true, 'autorMundo': kMundoMenor, 'abiertoMenores': !privado};
    }
    return {'autorPrivado': privado, 'autorMundo': kMundoAdulto};
  }

  /// Mi mood propio de AHORA, pero sólo si es la cara de [mood].
  ///
  /// Es lo que se copia en la historia al publicarla (ver `publicarHistoria`).
  /// La comprobación de la familia es lo que impide pegarle a una historia una
  /// cara que no es la suya: se publica con "Fiesta" de la app llevando puesto
  /// un "🎧 Modo cascos" que cuelga de Relax, y sin ese `if` la historia se
  /// quedaría con los cascos encima de la fiesta.
  ///
  /// Se lee por `AppUser` y no del mapa a pelo para heredar `activeMoodPropio`,
  /// que ya sabe que un mood caducado no vale: publicar con el mood de ayer no
  /// puede copiar la cara de ayer.
  Future<MoodPropio?> _miMoodPropioDe(Mood? mood) async {
    final u = uid;
    if (u == null || mood == null) return null;
    try {
      final d = await db.doc('users/$u').get();
      final data = d.data();
      if (data == null) return null;
      final propio = AppUser.fromMap(u, data).activeMoodPropio;
      return propio != null && propio.base == mood ? propio : null;
    } catch (e) {
      // Sin cara se publica igual: la historia se queda con el mood de la app,
      // que es exactamente lo que se veía antes de que esto existiera.
      debugPrint('no se pudo leer el mood propio al publicar: $e');
      return null;
    }
  }

  /// Poner o quitar el perfil privado. Público es lo de serie: esto sólo se
  /// escribe cuando alguien lo cambia a mano en Ajustes.
  ///
  /// El contenido ya publicado lo resella el servidor
  /// (`onPrivacidadCambiada`), que reescribe el `autorPrivado` de todas tus
  /// fotos y destacados. Desde aquí no hay que tocar nada más.
  Future<void> setPerfilPrivado(bool privado) async {
    final u = uid;
    if (u == null) return;
    await db.doc('users/$u').update({'profilePrivate': privado});
  }

  // ── Quién me puede escribir ───────────────────────────────────────────
  //
  // Segundo interruptor de Privacidad, INDEPENDIENTE del perfil privado: aquél
  // decide quién VE tu contenido, éste quién puede HABLARTE. Lo que se cierra
  // es la SOLICITUD DE MOOD (`sendMood`), que es lo único que abre un chat.
  //
  // Quien lo impide es el servidor: `puedeEscribirA` en `firestore.rules`
  // rechaza el `create` de `likes`. Estos métodos son sólo para que la pantalla
  // lo diga antes en vez de dejar que la escritura falle.

  /// Si esa persona sólo recibe solicitudes de quien la sigue. Se escucha en
  /// vivo por lo mismo que `watchPerfilPrivado`: puede cambiarlo con su ficha
  /// abierta delante.
  ///
  /// No estar el campo es tener el chat ABIERTO: las cuentas de antes de que
  /// esto existiera no lo llevan.
  Stream<bool> watchChatSoloSeguidores(String otroUid) => db
      .doc('users/$otroUid')
      .snapshots()
      .map((d) => (d.data()?['chatSoloSeguidores'] ?? false) as bool);

  /// Si YO sigo a esa persona con el seguimiento ya aceptado — o sea, si puedo
  /// abrirle conversación directamente sin solicitud.
  ///
  /// Se resuelve con el documento de seguimiento, no con la lista entera, para
  /// que valga también desde una ficha suelta. Pendiente NO cuenta: es el mismo
  /// criterio que `entraDirecto` en las reglas.
  Stream<bool> watchSigoA(String otroUid) {
    final u = uid;
    if (u == null) return Stream.value(false);
    return db
        .doc('follows/${u}_$otroUid')
        .snapshots()
        .map((d) => (d.data()?['state'] ?? '') == 'activo');
  }

  /// Poner o quitar "sólo me escribe quien me sigue". Abierto es lo de serie.
  ///
  /// A diferencia del perfil privado, esto NO tiene nada que resellar: no hay
  /// ningún campo copiado en otras colecciones (las solicitudes ya enviadas y
  /// los chats abiertos siguen su curso), así que no hace falta ninguna
  /// Function ni ninguna migración.
  Future<void> setChatSoloSeguidores(bool soloSeguidores) async {
    final u = uid;
    if (u == null) return;
    await db.doc('users/$u').update({'chatSoloSeguidores': soloSeguidores});
  }

  // ── Chats ─────────────────────────────────────────────────────────────
  Stream<List<Chat>> watchChats() {
    final u = uid;
    if (u == null) return Stream.value(const []);
    return db.collection('chats').where('users', arrayContains: u).snapshots().asyncMap((s) async {
      final list = <Chat>[];
      // ¿Miro yo como PERSONA o como barrido de QA? Se resuelve una sola vez
      // por emisión, y sólo si aparece alguna cuenta de pruebas.
      bool? yoQA;
      for (final doc in s.docs) {
        final d = doc.data();
        final users = List<String>.from(d['users'] as List);
        final other = users.firstWhere((x) => x != u, orElse: () => u);
        final names = (d['names'] as Map?)?.cast<String, dynamic>() ?? {};
        var name = (names[other] ?? '') as String;
        Mood? mood;
        final os = await db.doc('users/$other').get();
        if (os.exists) {
          final ou = AppUser.fromMap(os.id, os.data()!);

          // LAS CUENTAS DE LOS BARRIDOS DE QA TAMPOCO SE ENSEÑAN AQUÍ.
          //
          // «Bruno QA» se le colaba al dueño en la lista de conversaciones y
          // filtrarlo de Cerca no lo quitaba: no llega por estar cerca, llega
          // porque TIENE una conversación con él, y una conversación no
          // caduca ni se aleja. Es el mismo criterio que en `watchNearby` y
          // depende de QUIÉN mira (ver `AppUser.actorQA`): una sesión de
          // pruebas las sigue viendo —si no, los barridos se quedarían ciegos
          // y nos darían falsos negativos, que es peor que la basura—; una
          // persona, no.
          //
          // No se borra nada: el documento del chat sigue donde estaba, sólo
          // se cae de la lista de quien no es actor de QA.
          if (ou.esQA) {
            yoQA ??= (await _fichaPropia(u))?.actorQA ?? false;
            if (yoQA != true) continue;
          }

          if (name.isEmpty) name = ou.name;
          mood = ou.activeMood;
        }
        list.add(
          Chat(
            id: doc.id,
            users: users,
            otherUid: other,
            otherName: name,
            otherMood: mood,
            lastMessage: (d['lastMessage'] ?? '') as String,
            // QUÉ era el último mensaje, en código. Sin el campo (chats de
            // antes de que el servidor lo sellara) sale `texto`, y entonces la
            // vista previa pinta `lastMessage` tal cual — que es el castellano
            // que ya estaba guardado. Ver `ChatUltimo`.
            lastKind: chatUltimoFrom(d['lastKind']),
            lastSender: d['lastSender'] as String?,
            lastUpdate: (d['lastUpdate'] as Timestamp?)?.toDate(),
            unread: ((d['unread'] as Map?)?[u] ?? 0) as int,
            opened: (d['opened'] ?? false) as bool,
            mode: chatModeFrom(d['mode']),
            // Sin el campo (chats de antes del camino directo) sale
            // `solicitud`, que es como nacieron todos hasta ahora.
            origen: chatOrigenFrom(d['origen']),
            abiertoPor: d['abiertoPor'] as String?,
            // Sin el campo (chats de antes) sale `null`, o sea "no consta
            // quién aceptó": los dos lados leen la nota de siempre, que es lo
            // que veían hasta ahora.
            aceptadoPor: d['aceptadoPor'] as String?,
          ),
        );
      }
      list.sort((a, b) => (b.lastUpdate ?? DateTime(0)).compareTo(a.lastUpdate ?? DateTime(0)));
      return list;
    });
  }

  /// El MODO de una conversación, leído de su propio documento y de nada más.
  ///
  /// Está aparte de `watchChats()` a propósito, y no es una duplicación: de
  /// este valor cuelga el aspecto entero de la pantalla de conversación (en
  /// temporal el hilo se pone oscuro), y `watchChats()` no puede sostenerlo.
  /// Esa lista, por cada evento del listener, va a buscar el perfil del otro de
  /// CADA conversación (`db.doc('users/$other').get()`) y los encadena con
  /// `asyncMap`, que es secuencial: entre que el servidor escribe `mode` y la
  /// lista vuelve a emitir pasan segundos.
  ///
  /// Eso era el fallo de "al volver al modo fijo el color no vuelve al normal":
  /// el aviso de "Modo fijo" ya había salido —la callable había terminado— y la
  /// pantalla seguía oscura esperando a que la lista de chats se recalculara
  /// entera. Acababa volviendo, pero tan tarde que se lee como que no vuelve.
  ///
  /// Aquí no hay `get` de nadie: es el documento, un viaje, y el aspecto cambia
  /// a la vez que el aviso. Y sigue siendo puramente derivado del estado — no
  /// se guarda ningún color ni ninguna bandera que pueda quedarse pegada.
  Stream<ChatMode> watchChatMode(String chatId) =>
      db.doc('chats/$chatId').snapshots().map((d) => chatModeFrom(d.data()?['mode']));

  Stream<List<Message>> watchMessages(String chatId) => db
      .collection('chats/$chatId/messages')
      .orderBy('createdAt')
      .snapshots()
      // Mismo reapuntado que en `watchFotos`: la URL se guarda entera y lleva
      // el host por el que se subió, que no tiene por qué ser por el que se
      // está mirando ahora (LAN, APK o HTTPS). Ver `urlFoto`.
      .map(
        (s) => s.docs
            .map(
              (d) => Message.fromMap(d.id, {
                ...d.data(),
                'fotoUrl': urlFoto(d.data()['fotoUrl'] as String?),
                'videoUrl': urlFoto(d.data()['videoUrl'] as String?),
                // La nota de voz se reapunta igual: es otro fichero del mismo
                // bucket con el mismo problema de los dos nombres del emulador.
                // `urlFoto` no mira el contenido, sólo el origen de la URL.
                'audioUrl': urlFoto(d.data()['audioUrl'] as String?),
              }),
            )
            .toList(),
      );

  Future<void> sendMessage(String chatId, String text, {ChatMode mode = ChatMode.fijo}) async {
    final u = uid;
    if (u == null) return;
    await db.collection('chats/$chatId/messages').add({
      'sender': u,
      'text': text.trim(),
      'createdAt': FieldValue.serverTimestamp(),
      'read': false,
      // Se sella con el modo de la conversación. Las reglas comprueban que
      // coincide con `chats/{id}.mode`, así que nadie puede colar un mensaje
      // "fijo" en un hilo temporal (ni al revés) tocando la petición.
      'mode': mode.name,
    });
  }

  /// Cambia el modo de la conversación. Lo hace SIEMPRE el servidor: de este
  /// campo depende que un mensaje se borre o no, así que las reglas se lo
  /// prohíben al cliente. La callable además deja el aviso en el hilo para
  /// que las dos personas se enteren, como en Instagram.
  Future<void> setChatMode(String chatId, ChatMode mode) =>
      Backend.callable(fns, 'setChatMode').call({'chatId': chatId, 'mode': mode.name});

  // ── Fotos dentro del chat ─────────────────────────────────────────────
  /// Foto NORMAL: se queda en la conversación como una burbuja más.
  ///
  /// Reutiliza la misma subida por REST que las fotos de perfil y las historias
  /// (`data/fotos.dart`); lo único que cambia es la carpeta. Aquí el apunte es
  /// el propio mensaje y no hay documento en `fotos`: una foto de una
  /// conversación no es del perfil de nadie y no debe salir en su galería.
  /// `video` es opcional: cuando viene, `f` deja de ser "la foto" y pasa a ser
  /// **la portada** del vídeo (un fotograma). El mensaje guarda las dos cosas —
  /// `fotoUrl` con la portada y `videoUrl` con el vídeo— para que la burbuja de
  /// siempre siga pintando algo aunque todavía no sepa reproducir.
  Future<void> enviarFotoNormal(
    String chatId,
    FotoElegida f, {
    ChatMode mode = ChatMode.fijo,
    FotoElegida? video,
    int videoDuracion = 0,
  }) async {
    final u = uid;
    if (u == null) return;
    final subida = await fotos.subir(bytes: f.bytes, contentType: f.contentType, carpeta: 'chat');
    FotoSubida? subidaVideo;
    try {
      if (video != null) {
        subidaVideo = await fotos.subir(bytes: video.bytes, contentType: video.contentType, carpeta: 'chat');
      }
      await db.collection('chats/$chatId/messages').add({
        'sender': u,
        'text': '',
        'createdAt': FieldValue.serverTimestamp(),
        'read': false,
        'mode': mode.name,
        'fotoUrl': subida.url,
        // La ruta viaja en el mensaje para que el servidor sepa qué fichero
        // borrar cuando el mensaje desaparezca —chat temporal, bloqueo, borrado
        // de cuenta—. Es el mismo reparto que con `fotos/{id}`: el apunte lo
        // escribe el cliente, el fichero lo borra siempre el servidor.
        'fotoPath': subida.ruta,
        if (subidaVideo != null) ...{
          'videoUrl': subidaVideo.url,
          // Y por lo mismo va la segunda ruta: sin ella el vídeo se quedaría
          // huérfano en el bucket al borrarse el mensaje.
          'videoPath': subidaVideo.ruta,
          if (videoDuracion > 0) 'videoDuracion': videoDuracion,
        },
      });
    } catch (_) {
      await fotos.borrar(subida.ruta);
      if (subidaVideo != null) await fotos.borrar(subidaVideo.ruta);
      rethrow;
    }
  }

  /// NOTA DE VOZ.
  ///
  /// Mismo camino exacto que una foto normal —subida por REST a Storage y
  /// después el mensaje en Firestore, borrando el fichero si el mensaje no
  /// llega a escribirse—, sólo que a la carpeta `audio/`. Se sella con el modo
  /// del chat como cualquier otro mensaje: en un hilo temporal la nota
  /// desaparece cuando la otra persona la recibe, igual que el texto.
  Future<void> enviarNotaDeVoz(
    String chatId,
    Uint8List bytes, {
    required String contentType,
    required int ms,
    ChatMode mode = ChatMode.fijo,
  }) async {
    final u = uid;
    if (u == null) return;
    final subida = await fotos.subir(bytes: bytes, contentType: contentType, carpeta: 'audio');
    try {
      await db.collection('chats/$chatId/messages').add({
        'sender': u,
        'text': '',
        'createdAt': FieldValue.serverTimestamp(),
        'read': false,
        'mode': mode.name,
        'audioUrl': subida.url,
        'audioPath': subida.ruta,
        'audioMs': ms,
      });
    } catch (_) {
      await fotos.borrar(subida.ruta);
      rethrow;
    }
  }

  /// Foto de **VER UNA VEZ**.
  ///
  /// Los bytes NO se suben a Storage desde aquí: van dentro de la callable y es
  /// el servidor quien escribe el fichero y el mensaje. Cuesta un viaje más,
  /// pero es lo que cierra los tres agujeros de golpe:
  ///
  ///  · el cliente nunca recibe el `downloadToken` del fichero, y ese token es
  ///    lo único que se salta las reglas de Storage (así funciona Firebase, en
  ///    el emulador y en producción). Sin token, la carpeta `unavez/` se puede
  ///    dejar cerrada a cal y canto para TODOS los clientes;
  ///  · el mensaje lo crea el servidor, así que `unaVez` no lo puede poner el
  ///    cliente — ni quitárselo a una foto que mandó como de ver una vez;
  ///  · no queda URL en Firestore, y sin URL no hay miniatura posible.
  Future<void> enviarFotoUnaVez(String chatId, FotoElegida f) async {
    if (f.bytes.lengthInBytes > kUnaVezMaxBytes) {
      throw const FotoError(
        'La foto pesa demasiado para enviarla de ver una vez.',
        tipo: FotoErrorTipo.unaVezGrande,
      );
    }
    await Backend.callable(fns, 'enviarFotoUnaVez').call({
      'chatId': chatId,
      'contentType': f.contentType,
      'bytes': base64Encode(f.bytes),
    });
  }

  /// Abre una foto de ver una vez y devuelve sus bytes.
  ///
  /// Es una sola llamada a propósito: el servidor comprueba en una transacción
  /// que nadie la ha abierto todavía, la marca como abierta, BORRA el fichero y
  /// devuelve los bytes en la misma respuesta. No hay un segundo paso de
  /// "cerrar" que el cliente pueda no llegar a hacer — si lo hubiera, bastaría
  /// con matar la app para que la foto siguiera viva en el servidor.
  ///
  /// El precio, que es el mismo que en cualquier app con esta función: si la
  /// conexión se corta entre el borrado y la respuesta, la foto se pierde. Se
  /// prefiere perderla a que sobreviva.
  Future<Uint8List> abrirFotoUnaVez(String chatId, String messageId) async {
    final r = await Backend.callable(fns, 'abrirFotoUnaVez').call({'chatId': chatId, 'messageId': messageId});
    final d = (r.data as Map).cast<String, dynamic>();
    return base64Decode(d['bytes'] as String);
  }

  Future<void> markChatOpened(String chatId) async {
    final u = uid;
    if (u == null) return;
    try {
      await db.doc('chats/$chatId').update({'opened': true, 'unread.$u': 0});
    } catch (_) {}
  }

  // ── Avisos ────────────────────────────────────────────────────────────
  Stream<List<Notif>> watchNotifications() {
    final u = uid;
    if (u == null) return Stream.value(const []);
    return db.collection('notifications').where('toUser', isEqualTo: u).snapshots().map((s) {
      final l = s.docs.map((d) => Notif.fromMap(d.id, d.data())).toList();
      l.sort((a, b) => b.at.compareTo(a.at));
      return l;
    });
  }

  Future<void> markNotificationsRead() async {
    final u = uid;
    if (u == null) return;
    final q = await db.collection('notifications').where('toUser', isEqualTo: u).where('read', isEqualTo: false).get();
    for (final d in q.docs) {
      await d.reference.update({'read': true});
    }
  }

  // ── Preferencias de aviso ─────────────────────────────────────────────
  Stream<NotifPrefs> watchPrefs() {
    final u = uid;
    if (u == null) return Stream.value(const NotifPrefs());
    return db.doc('users/$u/private/notifPrefs').snapshots().map((s) => NotifPrefs.fromMap(s.data()));
  }

  Future<void> savePrefs(NotifPrefs p) async =>
      db.doc('users/$uid/private/notifPrefs').set(p.toMap(), SetOptions(merge: true));

  // ── Seguridad ─────────────────────────────────────────────────────────
  Future<void> block(String other) => Backend.callable(fns, 'blockUser').call({'uid': other});
  Future<void> unblock(String other) => Backend.callable(fns, 'unblockUser').call({'uid': other});

  /// Comentarios generales sobre la app (Ajustes > Ayuda y contacto). Se guardan
  /// en `feedback` y solo los lee el equipo, sin que el usuario salga de la app.
  Future<void> sendFeedback(String message) async => db.collection('feedback').add({
    'fromUser': uid,
    'message': message,
    'platform': defaultTargetPlatform.name,
    'createdAt': FieldValue.serverTimestamp(),
  });

  Future<void> report(String other, String reason) async => db.collection('reports').add({
    'fromUser': uid,
    'targetUser': other,
    'reason': reason,
    'context': 'profile',
    'createdAt': FieldValue.serverTimestamp(),
  });

  /// Las fichas de la gente que has bloqueado, para la lista de Ajustes.
  ///
  /// Se leen de UNA EN UNA y no con una consulta `documentId in [...]`: desde
  /// los dos mundos, quien cumple 18 conserva sus bloqueos (quitárselos sería
  /// desbloquear), pero las fichas que se quedan en el otro mundo ya no las
  /// puede leer. En una consulta, una sola de ésas deniega la lista entera; de
  /// una en una, esa se salta y las demás salen. Además así no hay tope de 10
  /// documentos por consulta (la regla mira el mundo de cada bloqueado).
  Stream<List<AppUser>> watchBlocked(AppUser me) {
    if (me.blocked.isEmpty) return Stream.value(const []);
    Future<AppUser?> una(String id) async {
      try {
        final d = await db.doc('users/$id').get();
        final datos = d.data();
        return datos == null ? null : AppUser.fromMap(d.id, datos);
      } catch (_) {
        return null;
      }
    }

    return Stream.fromFuture(
      Future.wait(me.blocked.take(60).map(una)).then((l) => l.whereType<AppUser>().toList()),
    );
  }

  Future<void> deleteAccount() async {
    // OJO: `.call()` sin argumentos manda null y el plugin de Android lanza
    // IllegalArgumentException al serializarlo — falla ANTES de salir a la red,
    // así que en el servidor no se ve nada. Hay que pasar un mapa vacío.
    await Backend.callable(fns, 'deleteAccount').call(<String, dynamic>{});
    // Si esto llega, la cuenta ya NO existe. Cerrar sesión es limpieza: que
    // falle (el usuario ya no está en Auth) no significa que el borrado fallara,
    // y tratarlo como error mostraba "No se pudo eliminar" con todo ya borrado.
    try {
      await auth.signOut();
    } catch (_) {}
  }

  /// Coloca a la gente de prueba a tu alrededor. **Devuelve lo que contesta el
  /// servidor**, que hace falta: `guion` dice si además ha sembrado el guion de
  /// la demo (solicitud entrante, corazones y conversación), cosa que sólo hace
  /// si ya tienes mood. Devolver `void` obligaba a llamarla a ciegas.
  Future<Map<String, dynamic>> syncDemoNeighbours(double lat, double lng) async {
    final r = await Backend.callable(fns, 'syncDemoNeighbours').call({'lat': lat, 'lng': lng});
    final d = r.data;
    return d is Map ? Map<String, dynamic>.from(d) : const <String, dynamic>{};
  }

  /// El ambiente de fuera de tu radio para la ventana del mapa que se está
  /// mirando, ya redondeado **en el servidor**.
  ///
  /// Es una callable y no una consulta a propósito: agrupar en el móvil
  /// obligaría a bajarse antes las posiciones exactas de toda esa gente, que
  /// es justo el dato que la pantalla promete no dar. Aquí llegan celdas de
  /// 250 m con un mood y cuánta gente hay, sin uid, sin nombre y sin foto.
  ///
  /// `lat`/`lng` son las tuyas (deciden qué queda dentro de tus 500 m y por
  /// tanto NO sale por aquí) y `vLat`/`vLng`/`vRadio` son la ventana que se
  /// mira: es lo que permite pasear el mapa hasta otro barrio y ver el mood
  /// que hay allí.
  Future<List<MoodPunto>> moodsMapa(
    double lat,
    double lng, {
    required double vLat,
    required double vLng,
    required double vRadio,
  }) async {
    final r = await Backend.callable(fns, 'radarLejano').call({
      'lat': lat,
      'lng': lng,
      'vLat': vLat,
      'vLng': vLng,
      'vRadio': vRadio,
    });
    final d = r.data;
    if (d is! Map) return const [];
    final ps = d['puntos'];
    if (ps is! List) return const [];
    return ps.whereType<Map>().map(MoodPunto.fromMap).whereType<MoodPunto>().toList();
  }

  // ── Fotos e historias ─────────────────────────────────────────────────
  /// El fichero vive en Storage y el apunte en `fotos/{id}`. Van separados
  /// porque son dos cosas distintas: el binario lo sirve una URL con token, y
  /// lo que ordena, caduca y se enseña es el documento.
  ///
  /// La consulta es sólo por `userId` (índice de un campo, sin índice compuesto
  /// que mantener) y el orden se hace en memoria: son unas pocas fotos por
  /// persona, no un feed.
  Stream<List<Foto>> watchFotos(String userId) =>
      db.collection('fotos').where('userId', isEqualTo: userId).snapshots().map((s) {
        // `urlFoto` reapunta la URL al almacenamiento por el que se ha
        // abierto la app: la misma foto se pide por HTTP en la LAN y por HTTPS
        // en la web, y guardada sólo hay una.
        final l = s.docs
            .map(
              (d) => Foto.fromMap(d.id, {
                ...d.data(),
                'url': urlFoto(d.data()['url'] as String?),
                'videoUrl': urlFoto(d.data()['videoUrl'] as String?),
              }),
            )
            .toList();
        l.sort((a, b) => (b.createdAt ?? DateTime(0)).compareTo(a.createdAt ?? DateTime(0)));
        return l;
      });

  /// Historias de varias personas a la vez, para la tira de Home.
  ///
  /// Se consulta por `userId` (`whereIn`, tope de 30) y el `kind` se filtra en
  /// memoria: son unas pocas fotos por persona.
  ///
  /// CUÁNTOS UIDS CABEN, que es lo que hace falta saber aquí:
  ///
  ///  · con `soloPublicas: true` se añade `autorPrivado == false` a la
  ///    consulta, y entonces las reglas pueden demostrar el permiso con lo que
  ///    la propia consulta acota, SIN abrir un solo documento. Caben los 30 de
  ///    golpe y no hace falta trocear nada.
  ///  · sin ese filtro, las reglas tienen que mirar autor por autor y Firestore
  ///    corta a 10 los documentos que una regla abre por consulta: **como mucho
  ///    10 uids por tanda**. Es lo que hay que usar para las historias de los
  ///    privados a los que sigues, que por definición no salen en la otra.
  ///
  /// Con las dos se tiene la tira entera: la consulta grande para todo el
  /// mundo y una pequeña con los privados que ya te aceptaron.
  ///
  /// «Públicas» depende del MUNDO de quien mira ([mundo], el de su ficha): lo
  /// abierto de un adulto se pide con `autorPrivado == false`, y lo abierto de
  /// un menor con `abiertoMenores == true`. Cada filtro sólo puede traer
  /// contenido de su mundo (ver `_selloAutor`), y las reglas niegan el del
  /// otro: un menor que pidiera el de los adultos se quedaría sin tira.
  Stream<List<Foto>> watchHistoriasDe(List<String> uids, {bool soloPublicas = false, String? mundo}) {
    final ids = uids.where((u) => u.isNotEmpty).take(30).toList();
    if (ids.isEmpty) return Stream.value(const []);
    Query<Map<String, dynamic>> q = db.collection('fotos').where('userId', whereIn: ids);
    if (soloPublicas) {
      q = mundo == kMundoMenor
          ? q.where('abiertoMenores', isEqualTo: true)
          : q.where('autorPrivado', isEqualTo: false);
    }
    return q.snapshots().map((s) {
      final l = s.docs
          .map(
            (d) => Foto.fromMap(d.id, {
              ...d.data(),
              'url': urlFoto(d.data()['url'] as String?),
              'videoUrl': urlFoto(d.data()['videoUrl'] as String?),
            }),
          )
          .where((f) => f.esHistoria)
          .toList();
      l.sort((a, b) => (b.createdAt ?? DateTime(0)).compareTo(a.createdAt ?? DateTime(0)));
      return l;
    });
  }

  /// Qué historias de ver una vez he abierto ya.
  ///
  /// El apunte lo escribe el servidor en `fotos/{id}/vistas/{uid}` y las reglas
  /// sólo dejan leer el tuyo: una lista de espectadores legible por cualquiera
  /// diría quién ha visto qué, que no es asunto de nadie más.
  /// Lo que dice el SERVIDOR más lo que acabo de ver yo (`_vistasRecientes`).
  ///
  /// La unión, y no una cosa o la otra, por los dos lados:
  ///  · lo local va delante en el tiempo —es lo que quita la espera—;
  ///  · lo del servidor es lo que sobrevive a cerrar la app, y además trae las
  ///    vistas de otros aparatos.
  /// Sumándolos, el aro nunca VUELVE a color cuando el servidor contesta: lo
  /// que ya estaba gris se queda gris.
  ///
  /// **No se emite nada hasta que el servidor haya hablado una primera vez**, y
  /// eso importa más de lo que parece: quien decide el orden de la rejilla
  /// («las vistas al final») congela una foto de este conjunto, y si aquí se
  /// emitiera un conjunto vacío de arranque, esa foto se tomaría vacía y la
  /// rejilla no pondría NINGUNA al final en toda la sesión.
  Stream<Set<String>> watchHistoriasVistas() {
    final u = uid;
    if (u == null) return Stream.value(const {});
    final salida = StreamController<Set<String>>();
    Set<String>? delServidor;
    void emite() {
      final s = delServidor;
      if (s == null || salida.isClosed) return;
      salida.add({...s, ..._vistasRecientes});
    }

    final delaServidor = db
        .collectionGroup('vistas')
        .where('uid', isEqualTo: u)
        .snapshots()
        .listen(
          (s) {
            delServidor = {for (final d in s.docs) d.reference.parent.parent!.id};
            emite();
          },
          onError: salida.addError,
        );
    final deLoMio = _vistasRecientesCambio.stream.listen((_) => emite());
    salida.onCancel = () async {
      await delaServidor.cancel();
      await deLoMio.cancel();
    };
    return salida.stream;
  }

  /// Publica una historia **de ver una vez**.
  ///
  /// Los bytes NO suben a Storage desde aquí: van dentro de la callable, igual
  /// que la foto de ver una vez del chat y por el mismo motivo. El
  /// `downloadToken` que devuelve una subida se salta las reglas de Storage
  /// (así funciona Firebase, comprobado también en el emulador), así que si
  /// subiera el móvil, quien la publica tendría una URL para volver a mirarla
  /// —y para pasarla— cuando quisiera. Con el fichero escrito por el servidor,
  /// `unavez/` se queda cerrada para todos los clientes y los bytes sólo salen
  /// por `abrirHistoriaUnaVez`.
  Future<void> publicarHistoriaUnaVez(
    FotoElegida f, {
    Mood? mood,
    String frase = '',
    bool soloCerca = false,
  }) async {
    await exigeMoodApto(base: mood, textos: [frase]);
    if (f.bytes.lengthInBytes > kUnaVezMaxBytes) {
      throw const FotoError(
        'La foto pesa demasiado para publicarla de ver una vez.',
        tipo: FotoErrorTipo.unaVezGrande,
      );
    }
    await Backend.callable(fns, 'publicarHistoriaUnaVez').call({
      'contentType': f.contentType,
      'bytes': base64Encode(f.bytes),
      if (mood != null) 'mood': mood.key,
      if (frase.isNotEmpty) 'frase': frase,
      if (soloCerca) 'soloCerca': true,
    });
  }

  /// Abre una historia de ver una vez y devuelve sus bytes.
  ///
  /// Una vez **por persona**, no una vez en total: una historia se publica para
  /// que la vea la gente de alrededor, y borrarla al abrirla la primera sólo
  /// serviría para que el resto no la viera nunca. El servidor apunta quién la
  /// ha abierto y no la vuelve a servir a esa persona; el fichero se va con la
  /// caducidad de siempre, a las 24 h.
  Future<Uint8List> abrirHistoriaUnaVez(String fotoId) async {
    final r = await Backend.callable(fns, 'abrirHistoriaUnaVez').call({'fotoId': fotoId});
    final d = (r.data as Map).cast<String, dynamic>();
    return base64Decode(d['bytes'] as String);
  }

  /// Sube una foto de perfil. Si es la primera se queda de principal sola: un
  /// perfil con fotos y sin avatar no tendría ningún sentido.
  Future<void> subirFotoPerfil(FotoElegida f, {bool principal = false}) async {
    final u = uid;
    if (u == null) return;
    final subida = await fotos.subir(bytes: f.bytes, contentType: f.contentType, carpeta: 'perfil');
    final sello = await _selloAutor();
    try {
      final ya = await db
          .collection('fotos')
          .where('userId', isEqualTo: u)
          .where('kind', isEqualTo: 'perfil')
          .limit(1)
          .get();
      final esPrincipal = principal || ya.docs.isEmpty;
      final ref = await db.collection('fotos').add({
        'userId': u,
        'url': subida.url,
        'path': subida.ruta,
        'kind': 'perfil',
        ...sello,
        'createdAt': FieldValue.serverTimestamp(),
        'principal': esPrincipal,
      });
      if (esPrincipal) await _ponerPrincipal(u, ref.id, subida.url);
    } catch (_) {
      // Si el apunte no llega a escribirse, el fichero ya subido se queda
      // huérfano en el bucket y no lo borraría nadie: se limpia aquí mismo.
      await fotos.borrar(subida.ruta);
      rethrow;
    }
  }

  /// Publica una historia. Caduca a las 24 h y la borra el servidor.
  ///
  /// **Publicar NO destaca.** `destacada` se escribe siempre a `false` y no hay
  /// parámetro para ponerlo: destacar es un acto aparte y posterior (el
  /// diamante del visor, el menú de la foto, o meterla en una carpeta de
  /// destacados). Antes venía a `true` y por eso cada historia publicada
  /// aparecía sola en la fila de destacadas del perfil, que es justo el fallo
  /// que se arregló. Se escribe el campo, en vez de omitirlo, para que el
  /// apunte diga explícitamente que no lo está.
  ///
  /// Lo OTRO que ese campo hacía a la vez —sobrevivir a las 24 h— va ahora en
  /// `archivar`, y no se pregunta: SIEMPRE se escribe. Al caducar, la historia
  /// se guarda en el archivo privado del usuario (S·Archivo) en vez de
  /// borrarse. No la enseña en ningún sitio ni es un estado intermedio: son las
  /// mismas dos cosas de siempre —una historia dura 24 h, y las destacadas son
  /// las que él mete a mano en una carpeta— más la garantía de que lo suyo no
  /// se tira. Por eso tampoco hay parámetro: no es una decisión del que
  /// publica.
  ///
  /// `mood`, `frase` y `soloCerca` son lo que recoge S71 · Publicar. El mood
  /// se guarda EN LA FOTO y no se deduce del autor: el suyo caduca a las 8 h y
  /// la historia dura 24, así que a mitad de camino heredaría uno que ya no es.
  ///
  /// Y con el mood va **su cara**, `moodPropio`, por el mismo motivo llevado
  /// hasta el final. Guardar sólo `mood.key` dejaba a medias las historias
  /// publicadas con un mood inventado: la clave que se guardaba era la de su
  /// FAMILIA (`MoodPropio.base`), así que una historia publicada con "🎧 Modo
  /// cascos" se leía después como "🌙 Relax" —el mood de la app del que cuelga—
  /// y el emoji y la frase se los ponía quien pintara, del mood que su autor
  /// llevara EN ESE MOMENTO. Ahora se copia la composición entera (ver
  /// `Foto.moodPropio`): ni cambiar de mood ni borrarlo de "Mis moods" toca lo
  /// ya publicado.
  ///
  /// Si no se pasa, se toma el que el autor lleve ahora **siempre que sea del
  /// mismo mood que se publica**. Es lo que hace que las pantallas que publican
  /// no tengan que enterarse: el mood se elige con la hoja de siempre, que deja
  /// puesto el del día, y aquí se recoge tal cual quedó. Si no cuadran las
  /// familias, no es la cara de este mood y no se copia.
  ///
  /// `video` es opcional y es lo que convierte la historia en un VÍDEO: cuando
  /// viene, `f` deja de ser la foto y pasa a ser **la portada** (un fotograma
  /// del vídeo). El apunte guarda las dos cosas, `url` con la portada y
  /// `videoUrl` con el vídeo, y ese reparto es deliberado: cualquier visor que
  /// hoy pinta `url` como imagen sigue enseñando algo razonable aunque todavía
  /// no sepa reproducir. Ver `Foto.esVideo`.
  /// Devuelve el **id de la historia** publicada, o `null` si no había sesión.
  /// Lo necesita quien etiqueta: las etiquetas se escriben DESPUÉS y aparte
  /// (ver [etiquetar]), así que hace falta saber a qué historia van.
  Future<String?> publicarHistoria(
    FotoElegida f, {
    Mood? mood,
    MoodPropio? moodPropio,
    String frase = '',
    bool soloCerca = false,
    // Música de fondo (Pixabay Music), opcional. Ver `Foto.musicaUrl`.
    String? musicaTitulo,
    String? musicaUrl,
    int musicaInicio = 0,
    int musicaDuracion = 0,
    // Vídeo, opcional. `f` es entonces la portada. Ver `Foto.videoUrl`.
    FotoElegida? video,
    int videoDuracion = 0,
    // El vídeo se publica callado a propósito. Ver `Foto.sinSonido`.
    bool sinSonido = false,
  }) async {
    final u = uid;
    if (u == null) return null;
    final propio = moodPropio ?? await _miMoodPropioDe(mood);
    // Antes de subir nada: un menor no publica con fiesta/after ni con alcohol
    // en la frase o en el mood propio.
    await exigeMoodApto(base: mood, textos: [frase, propio?.texto]);
    await exigeMoodApto(base: propio?.base);
    final subida = await fotos.subir(bytes: f.bytes, contentType: f.contentType, carpeta: 'historias');
    final sello = await _selloAutor();
    FotoSubida? subidaVideo;
    try {
      if (video != null) {
        subidaVideo = await fotos.subir(bytes: video.bytes, contentType: video.contentType, carpeta: 'historias');
      }
      final ref = await db.collection('fotos').add({
        'userId': u,
        'url': subida.url,
        'path': subida.ruta,
        'kind': 'historia',
        ...sello,
        'createdAt': FieldValue.serverTimestamp(),
        // La caducidad se sella aquí y las reglas comprueban que no pase de
        // 25 h: nadie se fabrica una historia eterna tocando la petición.
        'expiresAt': Timestamp.fromDate(DateTime.now().add(kHistoriaDura)),
        // Una historia recién publicada es una historia y nada más: no se
        // destaca sola. Ver la cabecera de este método.
        'destacada': false,
        'archivar': true,
        if (mood != null) 'mood': mood.key,
        // La cara del mood, copiada entera. Ver la cabecera y `Foto.moodPropio`.
        if (propio != null) 'moodPropio': propio.toMap(),
        if (frase.isNotEmpty) 'frase': frase,
        if (soloCerca) 'soloCerca': true,
        if ((musicaUrl ?? '').isNotEmpty) ...{
          'musicaUrl': musicaUrl,
          if ((musicaTitulo ?? '').isNotEmpty) 'musicaTitulo': musicaTitulo,
          'musicaInicio': musicaInicio,
          'musicaDuracion': musicaDuracion,
        },
        if (subidaVideo != null) ...{
          'videoUrl': subidaVideo.url,
          'videoPath': subidaVideo.ruta,
          if (videoDuracion > 0) 'videoDuracion': videoDuracion,
          // Sólo cuando es cierto: el campo que no está se lee como `false`
          // (ver `Foto.fromMap`) y así las historias de antes no cambian.
          if (sinSonido) 'sinSonido': true,
        },
      });
      return ref.id;
    } catch (_) {
      await fotos.borrar(subida.ruta);
      if (subidaVideo != null) await fotos.borrar(subidaVideo.ruta);
      rethrow;
    }
  }

  // ── ETIQUETAR PERSONAS EN UNA HISTORIA ────────────────────────────────────
  //
  // Reparto: el cliente escribe la RELACIÓN (`etiquetas/{fotoId}_{uid}`) y el
  // servidor mantiene el ESPEJO (`fotos/{id}.etiquetas`), que es lo que ve
  // quien mira. El cliente no toca el espejo ni puede: las reglas se lo
  // prohíben al crear la foto y el `update` sólo deja `principal`/`destacada`.
  //
  // Y el límite de "sólo entre seguimiento mutuo" NO vive aquí: vive en las
  // reglas (`qa/etiquetas-reglas.mjs` lo demuestra). Lo de abajo sólo evita
  // pedir cosas que se van a denegar; si esta función desapareciera mañana, el
  // límite seguiría en pie.

  /// Cuántas personas caben en una historia. El mismo número que aplica el
  /// servidor en `onEtiquetaCreada`; aquí sólo sirve para que la pantalla no
  /// ofrezca más de las que van a entrar.
  static const kTopeEtiquetas = 5;

  /// Escribe las etiquetas de una historia recién publicada.
  ///
  /// Va **después** de publicar y no dentro: si esto falla, la historia ya está
  /// y no se pierde. Cada una por separado y sin lote a propósito — una
  /// denegada (alguien que dejó de seguirte entre que abriste la hoja y diste a
  /// compartir) no puede llevarse por delante a las demás.
  ///
  /// Devuelve cuántas se pudieron poner de verdad.
  Future<int> etiquetar(String fotoId, Iterable<String> uids) async {
    final u = uid;
    if (u == null || fotoId.isEmpty) return 0;
    var puestas = 0;
    for (final otro in uids.where((x) => x.isNotEmpty && x != u).take(kTopeEtiquetas)) {
      try {
        await db.doc('etiquetas/${fotoId}_$otro').set({
          'fotoId': fotoId,
          'autor': u,
          'etiquetado': otro,
          'createdAt': FieldValue.serverTimestamp(),
        });
        puestas++;
      } catch (e) {
        // Lo más probable: ya no hay mutuo. No se avisa con un error rojo —
        // la historia está publicada y lo único que no ha pasado es que salga
        // esa persona.
        debugPrint('no se pudo etiquetar a $otro en $fotoId: $e');
      }
    }
    return puestas;
  }

  /// **QUITARME de una historia.** Es la salida de emergencia de toda la
  /// función y por eso no tiene ni una condición de más: un borrado, sin
  /// confirmación, sin avisar al autor (lo garantiza `onEtiquetaBorrada`, que
  /// no manda nada a nadie) y sin poder fallar por permisos — las reglas dejan
  /// borrar al etiquetado siempre.
  ///
  /// El nombre desaparece del espejo de la foto en cuanto el disparador corre,
  /// así que se cae para TODOS, no sólo para quien se quita.
  Future<void> quitarmeDeEtiqueta(String fotoId) async {
    final u = uid;
    if (u == null || fotoId.isEmpty) return;
    await db.doc('etiquetas/${fotoId}_$u').delete();
  }

  /// Que el AUTOR retire a alguien de su historia. Mismo documento, mismo
  /// borrado: las reglas dejan borrar a cualquiera de las dos partes.
  Future<void> quitarEtiqueta(String fotoId, String etiquetado) async {
    if (fotoId.isEmpty || etiquetado.isEmpty) return;
    await db.doc('etiquetas/${fotoId}_$etiquetado').delete();
  }

  /// **Tus MUTUOS**: la gente a la que sigues y que te sigue, con su ficha.
  ///
  /// Es la única lista a la que se puede etiquetar, así que se calcula igual
  /// que lo comprueban las reglas: el cruce de las dos direcciones de
  /// `follows`, y sólo las `activo`.
  ///
  /// Se calcula ENTERO en el cliente y sin estrenar ninguna consulta nueva:
  /// `paginaDeSeguir` en los dos sentidos (una sola igualdad cada una, servida
  /// por el índice automático, y con una regla que no hace ni un `get`) y
  /// `fichasDe` para resolver. Ver el comentarón de `paginaDeSeguir` para por
  /// qué NO es un `whereIn`.
  ///
  /// El coste, dicho claro: se recorren TODAS las páginas de las dos listas y
  /// son 24 lecturas por página de fichas. Con los tamaños de la beta es lo
  /// correcto y es lo que permite buscar en memoria con `buscaUsuarios`, que
  /// perdona erratas. El día que alguien tenga cientos de mutuos esto se queda
  /// corto y hará falta trabajo de servidor; está anotado en `docs/etiquetar.md`
  /// y no hace falta para que la función exista.
  ///
  /// `tope` corta por lo sano para que una cuenta con muchísimos seguidos no
  /// bloquee la hoja: mejor una lista incompleta y en pantalla que una completa
  /// que no llega.
  Future<List<AppUser>> mutuos({int tope = 300}) async {
    final u = uid;
    if (u == null) return const [];

    Future<Set<String>> lado({required bool seguidores}) async {
      final out = <String>{};
      QueryDocumentSnapshot<Map<String, dynamic>>? desde;
      while (out.length < tope) {
        final p = await paginaDeSeguir(seguidores: seguidores, desde: desde);
        for (final f in p.filas) {
          // En SEGUIDOS `paginaDeSeguir` deja pasar las pendientes (para poder
          // retirarlas); aquí no valen: mutuo es aceptado por los dos.
          if (f.estado != EstadoSeguimiento.siguiendo) continue;
          out.add(seguidores ? f.from : f.to);
        }
        if (!p.hayMas || p.ultimo == null) break;
        desde = p.ultimo;
      }
      return out;
    }

    final dos = await Future.wait([lado(seguidores: true), lado(seguidores: false)]);
    final cruce = dos[0].intersection(dos[1]).toList();
    if (cruce.isEmpty) return const [];

    // `fichasDe` resuelve `kPaginaSeguir` (24) por tanda, así que se va por
    // tandas en vez de pedirle más de las que sabe hacer.
    final fichas = <AppUser>[];
    for (var i = 0; i < cruce.length; i += kPaginaSeguir) {
      final trozo = cruce.sublist(i, (i + kPaginaSeguir).clamp(0, cruce.length));
      fichas.addAll((await fichasDe(trozo)).values);
    }
    fichas.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    return fichas;
  }

  /// Borra el apunte. El fichero de Storage lo limpia el trigger
  /// `onFotoDeleted`: así no queda basura aunque el borrado salga de otro sitio
  /// (caducidad de historias, borrado de cuenta).
  Future<void> borrarFoto(Foto f) async {
    final u = uid;
    if (u == null || f.userId != u) return;
    await db.doc('fotos/${f.id}').delete();
    // Si era la principal, el avatar no puede seguir apuntando a una foto que
    // ya no existe: pasa a serlo la más reciente que quede, o ninguna.
    if (f.principal) {
      final resto = await db
          .collection('fotos')
          .where('userId', isEqualTo: u)
          .where('kind', isEqualTo: 'perfil')
          .get();
      final quedan = resto.docs.where((d) => d.id != f.id).toList()
        ..sort((a, b) {
          final ta = (a.data()['createdAt'] as Timestamp?)?.toDate() ?? DateTime(0);
          final tb = (b.data()['createdAt'] as Timestamp?)?.toDate() ?? DateTime(0);
          return tb.compareTo(ta);
        });
      if (quedan.isEmpty) {
        await db.doc('users/$u').update({'photoUrl': null});
      } else {
        await _ponerPrincipal(u, quedan.first.id, quedan.first.data()['url'] as String?);
      }
    }
  }

  /// Cambia la foto del avatar.
  Future<void> hacerPrincipal(Foto f) async {
    final u = uid;
    if (u == null || f.userId != u) return;
    await _ponerPrincipal(u, f.id, f.url);
  }

  /// Marca o desmarca una historia como destacada: es lo que decide si se
  /// ENSEÑA en el perfil, en la fila de destacadas. Es el acto deliberado que
  /// publicar ya no hace por su cuenta.
  ///
  /// Destacar una historia viva también la libra de la purga de las 24 h (ver
  /// `caducarHistorias`): lo que se enseña en el perfil no se puede borrar por
  /// debajo. Guardar en el archivo es otra cosa y va en `archivar`.
  Future<void> setDestacada(Foto f, bool v) async {
    final u = uid;
    if (u == null || f.userId != u) return;
    await db.doc('fotos/${f.id}').update({'destacada': v});
  }

  /// Deja `principal: true` en una sola y copia su URL a `users.photoUrl`, que
  /// es de donde la leen el avatar y la ficha que ven los demás — así nadie
  /// tiene que consultar la colección de fotos para pintar una lista.
  Future<void> _ponerPrincipal(String u, String fotoId, String? url) async {
    final q = await db
        .collection('fotos')
        .where('userId', isEqualTo: u)
        .where('kind', isEqualTo: 'perfil')
        .get();
    final batch = db.batch();
    for (final d in q.docs) {
      final debe = d.id == fotoId;
      if ((d.data()['principal'] ?? false) != debe) batch.update(d.reference, {'principal': debe});
    }
    await batch.commit();
    await db.doc('users/$u').update({'photoUrl': url});
  }

  // ── Quién ha visto tu historia (S·Vistas) ────────────────────────────────
  /// Marca que HE VISTO la historia normal de otra persona. Es de fuego y
  /// olvido: si falla (sin red, historia ya caducada) no hace falta avisar,
  /// no es una acción que el usuario haya pedido a propósito.
  Future<void> marcarVistaHistoria(String fotoId) async {
    // Primero se da por vista, y después se cuenta. Ver `_vistasRecientes`.
    if (_vistasRecientes.add(fotoId) && !_vistasRecientesCambio.isClosed) {
      _vistasRecientesCambio.add(null);
    }
    try {
      await Backend.callable(fns, 'verHistoria').call({'fotoId': fotoId});
    } catch (e) {
      // No llegó: se deshace, que si no el gris sería mentira hasta recargar.
      if (_vistasRecientes.remove(fotoId) && !_vistasRecientesCambio.isClosed) {
        _vistasRecientesCambio.add(null);
      }
      debugPrint('no se pudo apuntar la vista de la historia: $e');
    }
  }

  /// Quién ha visto ESTA historia, más reciente primero. Sólo el dueño puede
  /// leerlo de verdad (lo comprueban las reglas); si no lo eres, la consulta
  /// llega vacía o falla, y quien la usa (el visor, sólo en `propia`) ya lo
  /// sabe de antemano.
  /// **Sin `orderBy` en la consulta, y ordenado aquí.** Antes iba con
  /// `.orderBy('at', descending: true)` y eso traía dos problemas que se ven
  /// igual desde fuera —la lista no aparece nunca—:
  ///
  ///  · un apunte **sin campo `at`** queda FUERA del resultado, porque un
  ///    `orderBy` filtra por "tiene ese campo". Un apunte viejo o escrito por
  ///    un guion de siembra desaparecía de la lista sin decir nada;
  ///  · si falta el índice, el escucha no resuelve y se queda girando.
  ///
  /// Son unas pocas decenas de apuntes por historia: ordenarlos en el aparato
  /// no cuesta nada y quita las dos trampas de golpe.
  Stream<List<VistaHistoria>> watchVistasDe(String fotoId) => db
      .collection('fotos/$fotoId/vistas')
      .snapshots()
      .map((s) {
        final l = s.docs.map((d) => VistaHistoria.fromMap(d.id, d.data())).toList();
        // Los que no traen fecha, al final: no se sabe cuándo fue, pero sí que
        // estuvieron, y eso es lo que hay que enseñar.
        l.sort((a, b) {
          if (a.at == null && b.at == null) return 0;
          if (a.at == null) return 1;
          if (b.at == null) return -1;
          return b.at!.compareTo(a.at!);
        });
        return l;
      });

  // ── Me gusta de una historia (S·MeGusta) ─────────────────────────────────
  /// Da o quita el "me gusta" de UNA historia.
  ///
  /// Nada que ver con `giveHeart`: aquel corazón es de la PERSONA, es anónimo y
  /// sólo suma. Éste es de la FOTO y lleva remite — el dueño ve quién se lo dio,
  /// igual que ve quién la vio.
  ///
  /// Lo escribe el cliente, y no una callable como las vistas, porque aquí no
  /// hay nada que falsificar: el id del documento **es** el uid de quien lo da y
  /// las reglas lo atan, así que nadie puede fabricar el me gusta de otro. Las
  /// vistas sí necesitan servidor: allí el cliente diría "me la ha visto fulano"
  /// sin que fulano hubiera hecho nada.
  ///
  /// `nombre` y `photoUrl` se copian en el apunte para que la lista del dueño se
  /// pinte sin ir a leer la ficha de cada uno — el mismo trato que en `vistas`.
  Future<void> setMeGustaHistoria(String fotoId, bool dar, {String nombre = '', String? photoUrl}) async {
    final u = uid;
    if (u == null) return;
    final doc = db.doc('fotos/$fotoId/megusta/$u');
    if (!dar) {
      await doc.delete();
      return;
    }
    await doc.set({
      'uid': u,
      'nombre': nombre,
      if (photoUrl != null && photoUrl.isNotEmpty) 'photoUrl': photoUrl,
      'at': FieldValue.serverTimestamp(),
    });
  }

  /// ¿Le he dado me gusta a ESTA historia? Es un documento suelto, el mío: lo
  /// único que las reglas dejan leer a quien no es el dueño de la foto.
  Stream<bool> watchMeGustaMio(String fotoId) {
    final u = uid;
    if (u == null) return Stream.value(false);
    return db.doc('fotos/$fotoId/megusta/$u').snapshots().map((d) => d.exists);
  }

  /// Quién le ha dado me gusta a ESTA historia, más reciente primero. Igual que
  /// `watchVistasDe`: sólo el dueño lo lee de verdad (lo comprueban las reglas)
  /// y quien lo usa (el panel de estadísticas, sólo en `propia`) ya lo sabe.
  /// Sin `orderBy` y ordenado aquí, por lo mismo que [watchVistasDe].
  Stream<List<MeGustaHistoria>> watchMeGustaDe(String fotoId) => db
      .collection('fotos/$fotoId/megusta')
      .snapshots()
      .map((s) {
        final l = s.docs.map((d) => MeGustaHistoria.fromMap(d.id, d.data())).toList();
        l.sort((a, b) {
          if (a.at == null && b.at == null) return 0;
          if (a.at == null) return 1;
          if (b.at == null) return -1;
          return b.at!.compareTo(a.at!);
        });
        return l;
      });

  /// El apunte de una foto por su id. El visor lleva diapositivas (imágenes),
  /// no apuntes, y el panel de estadísticas necesita el `Foto` entero para
  /// destacarla o borrarla con los métodos de siempre — así no se duplica ni la
  /// comprobación de dueño ni el arreglo del avatar al borrar la principal.
  Future<Foto?> fotoPorId(String fotoId) async {
    final d = await db.doc('fotos/$fotoId').get();
    final data = d.data();
    return data == null ? null : Foto.fromMap(d.id, data);
  }

  // ── Historias destacadas AGRUPADAS (S·Highlights) ────────────────────────
  /// Los destacados con nombre del dueño de un perfil (propio o ajeno: se ven
  /// igual que las destacadas sueltas, S30).
  Stream<List<Destacado>> watchDestacados(String userId) => db
      .collection('destacados')
      .where('userId', isEqualTo: userId)
      .snapshots()
      .map((s) {
        // `portadaUrl` pasa por `urlFoto` como cualquier otra imagen guardada:
        // apunta al mismo emulador de Storage, que tiene un nombre distinto
        // según por dónde se abra la app (LAN o HTTPS). Ver `data/fotos.dart`.
        final l = s.docs
            .map((d) => Destacado.fromMap(d.id, {
                  ...d.data(),
                  'portadaUrl': urlFoto(d.data()['portadaUrl'] as String?),
                  'portadaFotoUrl': urlFoto(d.data()['portadaFotoUrl'] as String?),
                }))
            .toList();
        l.sort((a, b) => (a.createdAt ?? DateTime(0)).compareTo(b.createdAt ?? DateTime(0)));
        return l;
      });

  /// Crea un destacado nuevo con el nombre y las historias que ya se hayan
  /// elegido. Devuelve el id, por si quien lo crea quiere seguir editándolo.
  Future<String> crearDestacado(
    String nombre,
    List<String> fotoIds, {
    String? portadaFotoId,
    String? portadaUrl,
    String? portadaFotoUrl,
  }) async {
    final u = uid;
    if (u == null) throw StateError('sin sesión');
    // Todo destacado nace CON portada: si no se eligió una, la primera
    // historia del grupo hace de portada. Ver `_resolverPortada`.
    final portada = await _resolverPortada(fotoIds, portadaFotoId, portadaFotoUrl);
    final ref = await db.collection('destacados').add({
      'userId': u,
      ...await _selloAutor(),
      'nombre': nombre.trim().substring(0, nombre.trim().length.clamp(0, kDestacadoNombreMaxLen)),
      'fotoIds': fotoIds,
      if (portada.id != null) 'portadaFotoId': portada.id,
      if ((portada.url ?? '').isNotEmpty) 'portadaFotoUrl': portada.url,
      if ((portadaUrl ?? '').isNotEmpty) 'portadaUrl': portadaUrl,
      'createdAt': FieldValue.serverTimestamp(),
    });
    return ref.id;
  }

  /// Qué historia hace de portada y con qué URL, **siempre que haya alguna**.
  ///
  /// Un destacado sin portada era el agujero por el que salía la estrella gris
  /// del perfil: `portadaFotoId` era opcional y quien pintaba tenía que
  /// adivinar la portada buscando la primera foto del grupo entre las que
  /// tuviera cargadas. Aquí se decide UNA vez y se guarda en el documento:
  ///
  ///  · la elegida a mano, si sigue estando en el grupo;
  ///  · si no, la primera del grupo;
  ///  · y con ella, su URL (`portadaFotoUrl`), para que pintar no dependa de
  ///    tener esa foto a mano.
  ///
  /// La URL se lee del documento de la foto (`fotoPorId`) tal cual está
  /// guardada, sin pasar por `urlFoto`: el reapuntado al host por el que se
  /// abre la app se hace al LEER (ver `watchDestacados`), como con el resto.
  Future<({String? id, String? url})> _resolverPortada(
    List<String> fotoIds,
    String? portadaFotoId,
    String? portadaFotoUrl,
  ) async {
    final elegida = (portadaFotoId ?? '').isNotEmpty && fotoIds.contains(portadaFotoId);
    final id = elegida ? portadaFotoId : (fotoIds.isNotEmpty ? fotoIds.first : null);
    if (id == null) return (id: null, url: null);
    if (elegida && (portadaFotoUrl ?? '').isNotEmpty) return (id: id, url: portadaFotoUrl);
    try {
      final f = await fotoPorId(id);
      return (id: id, url: f?.url);
    } catch (e) {
      // Sin la URL el destacado sigue guardándose: la portada cae en el
      // camino de siempre (buscar la foto por id) en vez de perderse el
      // guardado entero.
      debugPrint('no se pudo resolver la portada del destacado: $e');
      return (id: id, url: null);
    }
  }

  Future<void> renombrarDestacado(String id, String nombre) async {
    final n = nombre.trim();
    if (n.isEmpty) return;
    await db.doc('destacados/$id').update({'nombre': n.substring(0, n.length.clamp(0, kDestacadoNombreMaxLen))});
  }

  /// Sustituye las historias del destacado (añadir y quitar son la misma
  /// operación: se manda la lista final). `portadaFotoId` es opcional: si no
  /// se manda se conserva la que ya tuviera, y en cuanto la portada deja de
  /// estar entre las fotos del grupo pasa a serlo la primera — un destacado
  /// nunca se queda sin portada (ver `_resolverPortada`).
  ///
  /// `portadaUrl` va por el mismo camino y con la misma convención: es la
  /// portada COMPUESTA en el editor de portada (ver `Destacado.portadaUrl`), y
  /// mandarla vacía la quita para volver a la portada de siempre.
  Future<void> actualizarFotosDestacado(
    String id,
    List<String> fotoIds, {
    String? portadaFotoId,
    String? portadaUrl,
    String? portadaFotoUrl,
  }) async {
    final ref = db.doc('destacados/$id');
    // Qué portada tiene AHORA, si no la manda quien llama: hace falta para
    // saber si sigue valiendo con las fotos nuevas.
    var elegida = portadaFotoId;
    if (elegida == null) {
      try {
        elegida = (await ref.get()).data()?['portadaFotoId'] as String?;
      } catch (e) {
        debugPrint('no se pudo leer la portada actual del destacado: $e');
      }
    }
    // Y aquí se vuelve a decidir: si la portada elegida ya no está entre las
    // fotos del grupo (la acaban de quitar), pasa a serlo la primera. Así un
    // destacado no se queda nunca sin portada por editarlo.
    final portada = await _resolverPortada(fotoIds, elegida, portadaFotoUrl);
    await ref.update({
      'fotoIds': fotoIds,
      // Un grupo vacío es el único caso sin portada posible: entonces se
      // quitan los dos campos en vez de dejar apuntando a una foto que ya no
      // está en el grupo.
      'portadaFotoId': portada.id ?? FieldValue.delete(),
      'portadaFotoUrl': (portada.url ?? '').isNotEmpty ? portada.url : FieldValue.delete(),
      if (portadaUrl != null) 'portadaUrl': portadaUrl.isEmpty ? FieldValue.delete() : portadaUrl,
    });
  }

  Future<void> borrarDestacado(String id) async {
    await db.doc('destacados/$id').delete();
  }

  /// Archiva (o desarchiva) un destacado sin borrarlo: se queda con su nombre
  /// y sus historias, sólo deja de pintarse en la fila del perfil.
  Future<void> archivarDestacado(String id, bool archivada) async {
    await db.doc('destacados/$id').update({'archivada': archivada});
  }

  // -- Archivo de historias (S.Archivo) --------------------------------------
  /// Cuantos "me gusta" lleva cada una de esas historias, para poder ordenar
  /// el archivo por eso. Solo salen las que tienen alguno.
  ///
  /// Devuelve `null` cuando NO se ha podido leer el dato en ninguna (no existe
  /// todavia, o las reglas no dejan). Ese caso es distinto de "cero me gusta" y
  /// el archivo los cuenta distinto: uno dice "aun no los guardamos" y el otro
  /// "ninguna tiene todavia". Un mapa de ceros diria que nadie te dio ninguno,
  /// que es una afirmacion que no nos consta.
  ///
  /// Se cuenta con agregacion (`count()`), no bajando los documentos: lo unico
  /// que hace falta aqui es el numero, y quien dio cada "me gusta" es asunto de
  /// la pantalla de la historia.
  Future<Map<String, int>?> contarMeGustaDe(List<String> fotoIds) async {
    if (fotoIds.isEmpty) return const {};
    final out = <String, int>{};
    var alguna = false;
    // Tope de golpes por vuelta: el archivo puede tener cientos de historias y
    // no hace falta contarlas todas para ordenar la pantalla.
    await Future.wait([
      for (final id in fotoIds.take(90))
        _meGustaDe(id).then((n) {
          if (n == null) return;
          alguna = true;
          if (n > 0) out[id] = n;
        }),
    ]);
    return alguna ? out : null;
  }

  /// Los "me gusta" de UNA historia. `null` = no se pudo saber.
  ///
  /// Primero la subcoleccion `megusta` (el sitio donde viven, igual que las
  /// vistas) y, si de ahi no sale nada, un contador en el propio documento de
  /// la foto por si algun dia se denormaliza. Ninguna de las dos se da por
  /// segura: esto tiene que seguir funcionando tal cual esten las cosas.
  Future<int?> _meGustaDe(String fotoId) async {
    try {
      final r = await db.collection('fotos/$fotoId/megusta').count().get();
      final n = r.count ?? 0;
      if (n > 0) return n;
    } catch (e) {
      debugPrint('no se pudieron contar los me gusta de $fotoId: $e');
    }
    try {
      final d = await db.doc('fotos/$fotoId').get();
      return _contarMeGusta(d.data() ?? const {});
    } catch (_) {
      return null;
    }
  }

  /// Contador de "me gusta" escrito en el propio documento de la foto, si lo
  /// hay. Un numero, una lista de uids o un mapa uid -> fecha valen igual: lo
  /// que interesa es cuantos son.
  static int _contarMeGusta(Map<String, dynamic> d) {
    for (final k in const ['meGustaCount', 'megustaCount', 'likesCount', 'meGusta', 'megusta', 'likes']) {
      final v = d[k];
      if (v is num) return v.toInt();
      if (v is List) return v.length;
      if (v is Map) return v.length;
    }
    return 0;
  }
}

/// Igualdad por valor de lo que devuelve Firestore (mapas, listas y valores
/// sueltos). Ver `Repo.watchMe`: sirve para no reemitir la ficha cuando lo
/// único que ha cambiado son los metadatos del snapshot.
bool _mismoValor(Object? a, Object? b) {
  if (identical(a, b)) return true;
  if (a is Map && b is Map) {
    if (a.length != b.length) return false;
    for (final k in a.keys) {
      if (!b.containsKey(k) || !_mismoValor(a[k], b[k])) return false;
    }
    return true;
  }
  if (a is List && b is List) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (!_mismoValor(a[i], b[i])) return false;
    }
    return true;
  }
  return a == b;
}
