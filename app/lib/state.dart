import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart' show AppLifecycleListener;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';

import 'core/ble.dart';
import 'core/models.dart';
import 'core/mood.dart';
import 'data/repo.dart';

/// Punto de referencia de la beta (Barcelona). Se usa cuando el navegador no
/// puede dar posición — sin él, Cerca quedaría vacía y no habría nada que ver.
const demoLat = 41.3919, demoLng = 2.1650;

final repoProvider = Provider((ref) => Repo(FirebaseFirestore.instance, FirebaseAuth.instance, FirebaseFunctions.instance));

final authStateProvider = StreamProvider<User?>((ref) => FirebaseAuth.instance.authStateChanges());

final meProvider = StreamProvider<AppUser?>((ref) {
  ref.watch(authStateProvider);
  return ref.watch(repoProvider).watchMe();
});

/// Corazones RECIBIDOS ya revelados: sólo fechas, sin remite. Alimentan la
/// pastilla rosa de la cabecera y la bandeja S12.
///
/// Ya no sale de `users.heartsCount`. Aquel contador vivía en el perfil, que lo
/// lee cualquiera con sesión: se podía vigilar el número de otra persona y ver
/// el segundo exacto en que le llegaba un corazón. Ahora cada uno cuenta los
/// suyos, y sólo los suyos.
/// Qué pestaña se está mirando (0 Home · 1 Cerca · 3 Chat · 4 Perfil).
///
/// Existe porque las cinco pestañas viven dentro de un `IndexedStack`
/// (`shell.dart`), y eso quiere decir que **se construyen una vez y no se
/// destruyen en toda la sesión**: cambiar de pestaña y volver no vuelve a
/// montar nada, así que una pantalla no tiene forma de enterarse de que la
/// acabas de abrir otra vez. No hay `initState` que salte, ni `dispose`, ni
/// `didChangeDependencies`.
///
/// Eso mordió en la rejilla de Home: congela el orden al entrar para que una
/// tarjeta no salte de sitio mientras la miras, pero al no enterarse nunca de
/// que vuelves, el orden se quedaba congelado desde el arranque de la app —o
/// sea, «las vistas al final» no llegaba a pasar nunca. Ver
/// `home_historias.dart`.
///
/// Se pone en `Shell.go`, que es el único sitio que cambia de pestaña.
class PestanaActiva extends Notifier<int> {
  @override
  int build() => 0;

  void pon(int i) => state = i;
}

final pestanaActivaProvider = NotifierProvider<PestanaActiva, int>(PestanaActiva.new);

final heartHitsProvider = StreamProvider<List<CorazonRecibido>>((ref) {
  ref.watch(authStateProvider);
  return ref.watch(repoProvider).watchHeartHits();
});

final receivedCountProvider = Provider<int>((ref) => ref.watch(heartHitsProvider).value?.length ?? 0);

/// A quién le he dado corazón. Sirve para pintarlo lleno y para poder quitarlo.
final heartsGivenProvider = StreamProvider<Set<String>>((ref) {
  ref.watch(authStateProvider);
  return ref.watch(repoProvider).watchHeartsGiven();
});

// ── Seguir ──────────────────────────────────────────────────────────────
//
// Ojo con confundirlo con `sentMoodsProvider`, que está justo debajo: aquél es
// la SOLICITUD DE MOOD, la que abre conversación. Seguir sólo sirve para ver
// el contenido de alguien. Son dos ejes distintos y ninguno habilita al otro.

/// A quién sigo y en qué punto (siguiendo / solicitado). Lo lee el botón de la
/// ficha de otra persona.
final siguiendoProvider = StreamProvider<Map<String, EstadoSeguimiento>>((ref) {
  ref.watch(authStateProvider);
  return ref.watch(repoProvider).watchSiguiendo();
});

/// Quién me ha pedido seguirme y aún no he contestado. Sólo se llena con el
/// perfil privado puesto.
final solicitudesSeguimientoProvider = StreamProvider<List<Seguimiento>>((ref) {
  ref.watch(authStateProvider);
  return ref.watch(repoProvider).watchSolicitudesDeSeguimiento();
});

/// Quién me sigue ya. Es lo que decide si alguien ve mi contenido cuando tengo
/// el perfil privado.
final seguidoresProvider = StreamProvider<Set<String>>((ref) {
  ref.watch(authStateProvider);
  return ref.watch(repoProvider).watchSeguidores();
});

/// Si el perfil de alguien es privado. Lo mira el botón de seguir para saber
/// si sigue directamente o manda una solicitud.
final perfilPrivadoProvider = StreamProvider.family<bool, String>((ref, uid) {
  ref.watch(authStateProvider);
  return ref.watch(repoProvider).watchPerfilPrivado(uid);
});

final sentMoodsProvider = StreamProvider<Set<String>>((ref) {
  ref.watch(authStateProvider);
  return ref.watch(repoProvider).watchSent();
});

/// Solicitudes de mood entrantes, tal y como están en el servidor.
final incomingRawProvider = StreamProvider<List<Like>>((ref) {
  ref.watch(authStateProvider);
  return ref.watch(repoProvider).watchIncoming();
});

/// Cuántas solicitudes hay esperando. Se cuenta sobre las de verdad, no sobre
/// las que se enseñan: es lo que permite decir "tienes 2 esperando" sin abrir
/// ninguna ni revelar de quién son.
final incomingWaitingProvider = Provider<int>((ref) => ref.watch(incomingRawProvider).value?.length ?? 0);

/// Las solicitudes que la app ENSEÑA.
///
/// Sin mood no ves a nadie y no apareces (S13). Sacar ahí la hoja de "Fulano te
/// ha enviado una solicitud" era contradecirse en dos pantallas seguidas: Cerca
/// decía "Nadie a menos de 500 m" y encima aparecía alguien a quien no puedes
/// ver. **No se descartan**: se quedan en cola en el servidor y salen enteras
/// en cuanto eliges mood (este provider vuelve a emitir con `meProvider`).
/// Encolar y no perder es lo único honesto: la otra persona ya la envió.
final incomingProvider = Provider<AsyncValue<List<Like>>>((ref) {
  final raw = ref.watch(incomingRawProvider);
  if (ref.watch(meProvider).value?.activeMood == null) return const AsyncData<List<Like>>([]);
  return raw;
});

final chatsProvider = StreamProvider<List<Chat>>((ref) {
  ref.watch(authStateProvider);
  return ref.watch(repoProvider).watchChats();
});

final messagesProvider = StreamProvider.family<List<Message>, String>(
  (ref, chatId) => ref.watch(repoProvider).watchMessages(chatId),
);

/// El modo (fijo | temporal) de UNA conversación, leído de su propio documento.
///
/// Existe aparte de `chatsProvider` porque de él cuelga el ASPECTO de la
/// pantalla de conversación, y `chatsProvider` no sirve para eso: ver
/// `Repo.watchChatMode`.
final chatModeProvider = StreamProvider.family<ChatMode, String>(
  (ref, chatId) => ref.watch(repoProvider).watchChatMode(chatId),
);

/// Los destacados con nombre (S·Highlights) de un perfil, propio o ajeno.
final destacadosDeProvider = StreamProvider.family<List<Destacado>, String>(
  (ref, uid) => ref.watch(repoProvider).watchDestacados(uid),
);

final notificationsProvider = StreamProvider<List<Notif>>((ref) {
  ref.watch(authStateProvider);
  return ref.watch(repoProvider).watchNotifications();
});

final unreadNotifProvider = Provider<int>(
  (ref) => ref.watch(notificationsProvider).value?.where((n) => !n.read).length ?? 0,
);

final prefsProvider = StreamProvider<NotifPrefs>((ref) {
  ref.watch(authStateProvider);
  return ref.watch(repoProvider).watchPrefs();
});

/// Filtro de Cerca. **Sin `autoDispose` a propósito**: es de raíz y vive
/// mientras viva la sesión, así los filtros aguantan al cambiar de pestaña y al
/// volver de una ficha. Si algún día se le pone autoDispose, se pierden al salir.
final filterProvider = NotifierProvider<FilterNotifier, NearbyFilter>(FilterNotifier.new);

class FilterNotifier extends Notifier<NearbyFilter> {
  @override
  NearbyFilter build() => const NearbyFilter();
  void set(NearbyFilter f) => state = f;
  void reset() => state = const NearbyFilter();
}

/// Estado del permiso/posición. `demo` = el navegador no pudo darla y se usa
/// el punto de referencia de la beta.
enum LocState { unknown, asking, granted, denied, demo }

class LocationNotifier extends Notifier<LocState> {
  StreamSubscription<Position>? _sub;
  DateTime? _lastWrite;
  double? _lastLat, _lastLng;

  /// Dónde se sembró (o se intentó sembrar) la gente de prueba, para poder
  /// reintentarlo sin esperar a que el GPS vuelva a moverse.
  double? _seedLat, _seedLng;
  bool _seeded = false;

  /// Precisión conseguida en el último arreglo, en metros. A 500 m de radio
  /// importa: si el GPS da ±40 m, la lista es ruido.
  double? accuracy;

  @override
  LocState build() {
    ref.onDispose(() => _sub?.cancel());
    return LocState.unknown;
  }

  Future<void> request() async {
    state = LocState.asking;
    final repo = ref.read(repoProvider);
    try {
      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) perm = await Geolocator.requestPermission();
      if (perm == LocationPermission.denied || perm == LocationPermission.deniedForever) {
        await _fallback(repo);
        return;
      }
      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(accuracy: LocationAccuracy.best, timeLimit: Duration(seconds: 20)),
      );
      await _write(repo, pos, force: true);
      state = LocState.granted;
      _listen(repo);
    } catch (e) {
      // Sin contexto seguro (http) o sin GPS: la beta cae al punto de Barcelona.
      debugPrint('geolocalización no disponible: $e');
      await _fallback(repo);
    }
  }

  Future<void> _fallback(Repo repo) async {
    await repo.updateLocation(demoLat, demoLng);
    await _sembrar(repo, demoLat, demoLng);
    accuracy = null;
    state = LocState.demo;
  }

  /// La gente de prueba se coloca a tu alrededor una sola vez por sesión.
  /// Si falla, da igual: no debe arrastrar consigo la ubicación buena.
  ///
  /// El guion de la demo (la solicitud de Alex, el chat de Laura, los
  /// corazones) lo siembra el servidor **sólo si ya tienes mood**: sin mood no
  /// debes recibir nada de nadie. Por eso `_seeded` no se da por bueno hasta
  /// que el servidor confirma que lo ha sembrado; mientras tanto se reintenta.
  Future<void> _sembrar(Repo repo, double lat, double lng) async {
    _seedLat = lat;
    _seedLng = lng;
    if (_seeded) return;
    try {
      _seeded = (await repo.syncDemoNeighbours(lat, lng))['guion'] == true;
    } catch (e) {
      debugPrint('no se pudo colocar a la gente de prueba: $e');
    }
  }

  /// Reintenta el guion de la demo con la última posición conocida. Lo llama
  /// Cerca al entrar con mood puesto: si la primera vez no había mood, el
  /// servidor no sembró nada y sin esto la demo se quedaba coja toda la sesión.
  Future<void> ensureDemoSeeded() async {
    if (_seeded || _seedLat == null) return;
    await _sembrar(ref.read(repoProvider), _seedLat!, _seedLng!);
  }

  /// A 500 m de radio hace falta seguir la posición mientras miras Cerca: si
  /// te mueves media calle, la lista cambia entera.
  void _listen(Repo repo) {
    _sub?.cancel();
    _sub = Geolocator.getPositionStream(
      locationSettings: const LocationSettings(accuracy: LocationAccuracy.best, distanceFilter: 5),
    ).listen((pos) => _write(repo, pos), onError: (Object e) => debugPrint('stream de posición: $e'));
  }

  /// Escritura throttled: ni cada metro ni cada segundo (coste y batería).
  Future<void> _write(Repo repo, Position pos, {bool force = false}) async {
    accuracy = pos.accuracy;
    final now = DateTime.now();
    if (!force && _lastLat != null) {
      final moved = Geolocator.distanceBetween(_lastLat!, _lastLng!, pos.latitude, pos.longitude);
      final elapsed = now.difference(_lastWrite ?? now).inSeconds;
      if (moved < 8 && elapsed < 20) return;
    }
    _lastLat = pos.latitude;
    _lastLng = pos.longitude;
    _lastWrite = now;
    await repo.updateLocation(pos.latitude, pos.longitude, accuracy: pos.accuracy);
    await _sembrar(repo, pos.latitude, pos.longitude);
  }

  void stop() {
    _sub?.cancel();
    _sub = null;
  }
}

final locationProvider = NotifierProvider<LocationNotifier, LocState>(LocationNotifier.new);

/// Detección por Bluetooth: uid → metros aproximados.
///
/// El GPS no entra en los locales; el BLE sí. Si el Bluetooth te ve a alguien,
/// está contigo, aunque el GPS lo sitúe a 200 m o no dé señal ninguna.
class BleNotifier extends AsyncNotifier<Map<String, double>> {
  StreamSubscription<Map<String, int>>? _sub;

  @override
  Future<Map<String, double>> build() async {
    ref.onDispose(() {
      _sub?.cancel();
      BleNearby.instance.stop();
    });
    return const {};
  }

  Future<void> start() async {
    final me = ref.read(meProvider).value;
    if (me == null || !me.bluetooth) return;
    // Reciprocidad: sin mood no ves a nadie ni apareces, así que tampoco se
    // escucha ni se anuncia por BLE. Y `resolveBleTokens` es una consulta a
    // `users`, que sin mood las reglas rechazan: se evita el error.
    if (me.activeMood == null) return;
    if (!await BleNearby.instance.supported()) return;

    final repo = ref.read(repoProvider);
    final token = BleNearby.instance.newToken();
    await repo.setBleToken(token);
    await BleNearby.instance.start();

    _sub?.cancel();
    _sub = BleNearby.instance.sightings.listen((byToken) async {
      if (byToken.isEmpty) {
        state = const AsyncData({});
        return;
      }
      final uids = await repo.resolveBleTokens(byToken.keys.toSet());
      state = AsyncData({
        for (final e in byToken.entries)
          if (uids[e.key] != null) uids[e.key]!: metersFromRssi(e.value),
      });
    });
  }

  Future<void> stop() async {
    await _sub?.cancel();
    _sub = null;
    await BleNearby.instance.stop();
    state = const AsyncData({});
  }
}

final bleProvider = AsyncNotifierProvider<BleNotifier, Map<String, double>>(BleNotifier.new);

/// Gente cerca **sin filtrar**: todo el radio de 500 m. Depende de mi posición,
/// de a quién ya he enviado mood y de con quién ya tengo conversación.
///
/// Ojo: aquí se le pasa a la consulta el filtro por defecto, no el del usuario.
/// Es deliberado. El filtro se aplica después, en `nearbyFilteredProvider`, por
/// dos razones: la hoja de filtrar necesita contar en vivo cuánta gente
/// quedaría con un borrador que aún no se ha aplicado (imposible si la propia
/// consulta ya viene recortada), y los contadores de Home deben seguir contando
/// a todo el mundo, no lo que quede tras los filtros de Cerca.
final nearbyProvider = StreamProvider<List<NearbyUser>>((ref) {
  final me = ref.watch(meProvider).value;
  // "TODAVÍA NO SÉ QUIÉN ERES" NO ES "NO HAY NADIE CERCA".
  //
  // Aquí había un `Stream.value(const [])`, y esa lista vacía no era un hueco
  // silencioso: se convertía en el `value` del provider, y con un valor puesto
  // la pantalla deja de pintar esqueletos y pinta el estado VACÍO definitivo
  // —"Aún no hay nadie cerca", "Nadie a menos de 500 m", "Nadie encaja" en la
  // hoja de filtrar—. Y no era un parpadeo de un frame: la consulta de verdad
  // (`watchNearby`) no emite hasta que `edadDelToken()` resuelve, y eso llama a
  // `sellarEdad` en el servidor. Medido el 21-ago-2026 contra la app publicada:
  // 23 personas dentro del radio, y la Lista decía "Aún no hay nadie cerca"
  // durante 5-8 SEGUNDOS antes de llenarse. Riverpod conserva el último valor
  // al cambiar de stream, así que aquel `[]` se quedaba en pantalla todo ese
  // rato. Es exactamente lo que el dueño dio por roto.
  //
  // Un stream que no emite nunca deja el provider en `loading` con `value` a
  // nulo, que es lo que `nearbyFilteredProvider` traduce a esqueletos.
  if (me == null) return Stream<List<NearbyUser>>.fromFuture(Completer<List<NearbyUser>>().future);
  final sent = ref.watch(sentMoodsProvider).value ?? const <String>{};
  final chats = ref.watch(chatsProvider).value ?? const <Chat>[];
  final byUid = {for (final c in chats) c.otherUid: c.id};
  final ble = ref.watch(bleProvider).value ?? const <String, double>{};
  final hearts = ref.watch(heartsGivenProvider).value ?? const <String>{};
  final repo = ref.watch(repoProvider);
  // Cerca ya no es un `snapshots()` en vivo: la da la callable `cercaDe` cada
  // medio minuto (ver `Repo.watchNearby`). Para que no se note, se vuelve a
  // pedir en el momento en que se mira: al entrar en Home o en Cerca (las dos
  // tiran de esta lista) y al volver a la app desde otra.
  ref.listen<int>(pestanaActivaProvider, (antes, ahora) {
    if (ahora != antes && (ahora == 0 || ahora == 1)) repo.refrescarCerca();
  });
  try {
    final vida = AppLifecycleListener(onResume: repo.refrescarCerca);
    ref.onDispose(vida.dispose);
  } catch (_) {
    // Sin `WidgetsBinding` (pruebas de providers sueltos) no hay app a la que volver.
  }
  return repo.watchNearby(me, const NearbyFilter(), sent, byUid, bleMeters: ble, heartsGiven: hearts);
});

/// La lista que ve Cerca: la de arriba pasada por el filtro.
///
/// El filtrado se hace en el cliente y no en la consulta porque los criterios
/// nuevos (edad, actividad, Bluetooth, mood enviado) o no son indexables en
/// Firestore o cruzan datos que ya están en memoria, y porque `repo.dart` es
/// terreno compartido: mejor no tocarlo para esto. Con 500 m de radio la lista
/// son decenas de personas, no miles: filtrar en memoria no cuesta nada.
///
/// `null` = todavía cargando (la pantalla enseña esqueletos).
final nearbyFilteredProvider = Provider<List<NearbyUser>?>((ref) {
  final todos = ref.watch(nearbyProvider).value;
  if (todos == null) return null;
  final filter = ref.watch(filterProvider);
  final myMood = ref.watch(meProvider).value?.activeMood;
  if (filter.isEmpty) return todos;
  return todos.where((p) => filter.matches(p, myMood: myMood)).toList();
});

/// Cuánta gente cerca lleva puesto cada mood. Sale de la misma lista que
/// Cerca, así que cuadra con lo que se ve allí; sin ubicación o sin mood
/// propio la lista está vacía y el mapa sale a cero, que es la verdad.
final gentePorMoodProvider = Provider<Map<Mood, int>>((ref) {
  final list = ref.watch(nearbyProvider).value ?? const <NearbyUser>[];
  final por = <Mood, int>{};
  for (final p in list) {
    final m = p.mood;
    if (m != null) por[m] = (por[m] ?? 0) + 1;
  }
  return por;
});

/// Contadores de Home ("Cerca de ti").
final homeStatsProvider = Provider<({int people, int birthdays, int afters})>((ref) {
  final list = ref.watch(nearbyProvider).value ?? const <NearbyUser>[];
  return (
    people: list.length,
    birthdays: list.where((p) => p.birthday).length,
    afters: list.where((p) => p.mood == Mood.after).length,
  );
});

final totalUnreadProvider = Provider<int>(
  (ref) => (ref.watch(chatsProvider).value ?? const <Chat>[]).where((c) => c.unread > 0).length,
);
