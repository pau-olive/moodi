import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/arroba.dart';
import '../core/backend.dart';

/// Acceso a las arrobas: comprobar si una está libre y reservarla.
///
/// ── El reparto, que es lo importante ─────────────────────────────────────────
/// Son dos operaciones muy distintas y viajan por caminos distintos a propósito:
///
///  · **COMPROBAR** es una lectura suelta de `arrobas/{clave}`. Va directa a
///    Firestore, cuesta UNA lectura, y se puede hacer en cada pulsación (con
///    anti-rebote). No pasa por ninguna función.
///  · **RESERVAR** es una `callable` (`reservarArroba`) y sólo eso. Ni la app ni
///    ningún cliente pueden escribir en `arrobas/` — las reglas lo prohíben en
///    seco. Es lo que hace que la unicidad la garantice el servidor.
///
/// Y la comprobación NO es la reserva, ni sirve de promesa: entre que te dice
/// "libre" y le das al botón, otro puede haberla cogido. Por eso el botón
/// vuelve a fallar si hace falta y por eso la unicidad no puede vivir en la
/// pantalla. La comprobación es comodidad; la verdad la dice la transacción.
///
/// ── Por qué comprobar NO pasa por una función ────────────────────────────────
/// Se pensó y se descartó. Una callable aquí sólo añadiría un salto y una
/// espera: no hay nada que esconder —si está cogida, está cogida— y no hay nada
/// que un freno de peticiones proteja que no proteja ya la regla de `arrobas`,
/// que sólo deja mirar UN documento por su id exacto (`get` sí, `list` no). Es
/// justo lo que el resto del sistema no puede ofrecer: `users` no se puede
/// recorrer sin mood vigente, así que preguntar "¿está libre esta arroba?"
/// mirando la lista de gente no era posible. De ahí la colección aparte.
class Arrobas {
  Arrobas(this.db, this.fns);

  final FirebaseFirestore db;
  final FirebaseFunctions fns;

  /// Estado de una arroba **para quien pregunta**.
  ///
  /// Desde fuera, una arroba en cuarentena (la que alguien soltó al cambiarse)
  /// y una en uso son lo mismo: [EstadoArroba.cogida]. La cuarentena sólo se
  /// nota desde dentro, y es su dueño de antes quien puede recuperarla.
  Future<EstadoArroba> comprueba(String arroba, {String? miUid}) async {
    final a = normalizaArroba(arroba);
    if (validaArroba(a) != null) return EstadoArroba.noVale;
    final d = await db.doc('arrobas/${claveArroba(a)}').get();
    if (!d.exists) return EstadoArroba.libre;
    final duena = d.data()?['uid'];
    if (miUid != null && duena == miUid) return EstadoArroba.mia;
    return EstadoArroba.cogida;
  }

  /// De una arroba al uid de quien la tiene. Es el cimiento que necesitarán las
  /// menciones: `@pauolivee` → uid, en UNA lectura y sin recorrer nada.
  ///
  /// Devuelve `null` si no la tiene nadie, y también si está en cuarentena: una
  /// arroba soltada no apunta a una persona hasta que alguien la recoge.
  Future<String?> uidDe(String arroba) async {
    final a = normalizaArroba(arroba);
    if (a.isEmpty) return null;
    final d = await db.doc('arrobas/${claveArroba(a)}').get();
    final v = d.data();
    if (v == null || v['estado'] == 'cuarentena') return null;
    final uid = v['uid'];
    return uid is String && uid.isNotEmpty ? uid : null;
  }

  /// Reserva insistiendo, para el alta.
  ///
  /// ── El fallo que arregla ─────────────────────────────────────────────────
  /// En el alta pasaban dos cosas a la vez y las dos se comían la reserva:
  ///
  ///  · `createProfile` lleva un tope de 20 s (hace falta: si Firestore no
  ///    llega al servidor, `set()` no falla, se encola y el `await` no vuelve
  ///    nunca). Pero **al saltar ese tope se saltaba también la línea de la
  ///    reserva**, que venía detrás dentro del mismo `try`. Y mientras tanto la
  ///    escritura encolada SÍ acababa llegando: quedaba la ficha creada, sin
  ///    arroba, y ni una sola llamada a `reservarArroba` en el registro del
  ///    servidor. Es exactamente lo que se veía.
  ///  · y aunque no salte el tope, la reserva puede llegar al servidor ANTES
  ///    que la ficha, y entonces contesta `not-found`.
  ///
  /// Las dos se arreglan igual: insistir. Se reintenta mientras el motivo sea
  /// temporal —no hay ficha todavía, o no se pudo hablar con el servidor— y se
  /// para en seco si el motivo es definitivo: está cogida, no vale, o hay que
  /// esperar días. Insistir con una arroba que es de otro no la va a liberar.
  ///
  /// La espera crece (1 s, 2 s, 4 s, 8 s): si la máquina está atragantada,
  /// repreguntar al instante cae en el mismo atasco.
  Future<ResultadoReserva> reservaConEspera(String arroba, {int intentos = 4}) async {
    ResultadoReserva r = const ResultadoReserva.red();
    for (var i = 0; i < intentos; i++) {
      r = await reserva(arroba);
      if (r.ok) return r;
      final temporal = r.fallo == FalloReserva.sinFicha || r.fallo == FalloReserva.red;
      if (!temporal) return r;
      if (i + 1 < intentos) {
        await Future<void>.delayed(Duration(seconds: 1 << i));
      }
    }
    return r;
  }

  /// Reserva la arroba para quien llama. **Único camino** para tener una.
  ///
  /// Sirve tanto para estrenarla (alta) como para cambiarla: el servidor
  /// distingue los dos casos y aplica la espera entre cambios sólo al segundo.
  Future<ResultadoReserva> reserva(String arroba) async {
    final a = normalizaArroba(arroba);
    final fallo = validaArroba(a);
    if (fallo != null) return ResultadoReserva.formato(fallo);
    try {
      final r = await Backend.callable(fns, 'reservarArroba')
          .call<Map<Object?, Object?>>({'arroba': a})
          .timeout(const Duration(seconds: 20));
      final d = r.data;
      final puesta = d['arroba'];
      if (puesta is String && puesta.isNotEmpty) {
        return ResultadoReserva.hecha(puesta);
      }
      return const ResultadoReserva.red();
    } on FirebaseFunctionsException catch (e) {
      // El servidor manda un CÓDIGO y datos sueltos; la frase la monta la app en
      // los cinco idiomas. Es el mismo criterio que el resto de
      // `firebase/functions/index.js`: nada de castellano a fuego en el
      // servidor.
      final detalles = e.details;
      final dias = detalles is Map ? detalles['dias'] : null;
      return switch (e.code) {
        'already-exists' => const ResultadoReserva.cogida(),
        // La ficha todavía no está en el servidor. NO es un fallo definitivo:
        // en el alta, la escritura de `users/{uid}` puede ir por detrás, y lo
        // que toca es esperar un poco y volver a pedirlo. Ver `reservaConEspera`.
        'not-found' => const ResultadoReserva.sinFicha(),
        'failed-precondition' => ResultadoReserva.pronto(dias is int ? dias : 0),
        'invalid-argument' => ResultadoReserva.formato(
            _falloDe(detalles is Map ? detalles['motivo'] : null)),
        'unauthenticated' => const ResultadoReserva.sesion(),
        _ => const ResultadoReserva.red(),
      };
    } catch (e) {
      debugPrint('reservarArroba: $e');
      return const ResultadoReserva.red();
    }
  }

  /// El motivo que sella el servidor, traducido al enumerado de la app. Si
  /// llegara uno que aquí no existe (servidor más nuevo que la app), se cae en
  /// `caracter`, que es el mensaje más genérico de los que hay.
  static FalloArroba _falloDe(Object? motivo) => switch (motivo) {
        'corta' => FalloArroba.corta,
        'larga' => FalloArroba.larga,
        'empiezaMal' => FalloArroba.empiezaMal,
        'terminaMal' => FalloArroba.terminaMal,
        'dobleSeparador' => FalloArroba.dobleSeparador,
        'reservada' => FalloArroba.reservada,
        'vacia' => FalloArroba.vacia,
        _ => FalloArroba.caracter,
      };
}

/// Qué se sabe de una arroba sin haberla pedido todavía.
enum EstadoArroba {
  /// Ni siquiera cumple las reglas: no hace falta preguntar al servidor.
  noVale,
  libre,
  cogida,

  /// Ya es tuya (o es la que soltaste y sigue en cuarentena a tu nombre).
  mia,
}

/// Lo que contesta [Arrobas.reserva].
class ResultadoReserva {
  const ResultadoReserva.hecha(this.arroba)
      : fallo = null,
        formatoFallo = null,
        dias = 0;
  const ResultadoReserva.cogida()
      : arroba = null,
        fallo = FalloReserva.cogida,
        formatoFallo = null,
        dias = 0;
  const ResultadoReserva.formato(FalloArroba f)
      : arroba = null,
        fallo = FalloReserva.formato,
        formatoFallo = f,
        dias = 0;
  const ResultadoReserva.pronto(this.dias)
      : arroba = null,
        fallo = FalloReserva.pronto,
        formatoFallo = null;
  const ResultadoReserva.sinFicha()
      : arroba = null,
        fallo = FalloReserva.sinFicha,
        formatoFallo = null,
        dias = 0;
  const ResultadoReserva.red()
      : arroba = null,
        fallo = FalloReserva.red,
        formatoFallo = null,
        dias = 0;
  const ResultadoReserva.sesion()
      : arroba = null,
        fallo = FalloReserva.sesion,
        formatoFallo = null,
        dias = 0;

  /// La arroba que ha quedado puesta. `null` si no se pudo.
  final String? arroba;
  final FalloReserva? fallo;

  /// Sólo con [FalloReserva.formato]: qué regla se ha saltado.
  final FalloArroba? formatoFallo;

  /// Sólo con [FalloReserva.pronto]: cuántos días faltan para poder cambiarla.
  final int dias;

  bool get ok => arroba != null;
}

enum FalloReserva {
  /// La tiene otra persona (o una que se le parece demasiado).
  cogida,

  /// No cumple las reglas. El detalle, en [ResultadoReserva.formatoFallo].
  formato,

  /// Se ha cambiado hace poco. Faltan [ResultadoReserva.dias] días.
  pronto,

  /// La ficha todavía no existe en el servidor. Es TEMPORAL: en el alta la
  /// escritura de la ficha puede llegar más tarde que esta llamada.
  sinFicha,

  /// No se pudo hablar con el servidor.
  red,
  sesion,
}

/// La pieza, lista para inyectar. Vive aquí y no en `state.dart` para no tocar
/// un fichero compartido por una línea.
final arrobasProvider = Provider((ref) => Arrobas(
      FirebaseFirestore.instance,
      FirebaseFunctions.instance,
    ));
