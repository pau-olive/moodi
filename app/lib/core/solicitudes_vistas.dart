import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../state.dart';

/// **Qué solicitudes de seguimiento ya has visto**, para el punto azul.
///
/// ── Por qué hace falta ───────────────────────────────────────────────────
/// Una solicitud de seguimiento no es un aviso: no vive en `notifications`,
/// vive en la colección de seguimientos con estado `pendiente`, y por eso no
/// tiene el campo `read` que sí tienen los avisos. Sin nada más, la fila de
/// arriba de Avisos tendría que elegir entre llevar el punto SIEMPRE que haya
/// alguna pendiente —y entonces no dice nada: quien deja diez sin contestar lo
/// ve encendido para siempre— o no llevarlo nunca.
///
/// Lo que se guarda es **la fecha de la solicitud más nueva que ya habías
/// visto**. Hay punto cuando la más nueva de ahora es posterior a esa marca:
/// exactamente "ha llegado algo desde la última vez que miraste".
///
/// ── Por qué en el aparato y no en el servidor ────────────────────────────
/// Porque "visto" es de la mirada, no de la cuenta: escribirlo en Firestore
/// sería una escritura por cada vez que abres Avisos, en el documento que baja
/// entera la consulta de Cerca, y para un dato que a nadie más le importa. El
/// precio de tenerlo local es que el punto vuelve a salir en un móvil nuevo,
/// que es un fallo hacia el lado bueno: enseña de más, nunca esconde.
///
/// La clave lleva el uid dentro: dos cuentas en el mismo aparato —el caso de
/// QA todo el rato— no pueden compartir la marca.
class SolicitudesVistas extends Notifier<DateTime?> {
  /// El uid actual. Se lee en `build`, no en el constructor: `Notifier` se
  /// reconstruye solo cuando cambia la sesión, y así la marca de una cuenta no
  /// se queda colgada en la siguiente.
  String? _uid;

  @override
  DateTime? build() {
    _uid = ref.watch(authStateProvider).value?.uid;
    // La lectura del disco es asíncrona y el árbol no puede esperarla: se
    // arranca sin marca —o sea, con el punto encendido— y si había algo
    // guardado el estado cambia y la fila se repinta. Enseñar de más durante
    // un fotograma es el lado bueno del fallo.
    unawaited(_carga());
    return null;
  }

  /// Mismo prefijo `moodi_` que el idioma y la sesión, para que se vea de un
  /// vistazo qué guarda esta app en el aparato.
  String? get _clave => _uid == null ? null : 'moodi_solicitudes_vistas_$_uid';

  Future<void> _carga() async {
    final k = _clave;
    if (k == null) return;
    try {
      final p = await SharedPreferences.getInstance();
      final ms = p.getInt(k);
      if (ms != null) state = DateTime.fromMillisecondsSinceEpoch(ms);
    } catch (_) {
      // Sin preferencias se pierde la marca, no la pantalla: el punto saldrá
      // encendido y como mucho sobra un punto.
    }
  }

  /// "Ya las he visto todas hasta [cuando]". Se llama al ABRIR la lista, no al
  /// contestarla: mirar quién ha pedido seguirte ya es haberlas visto, y dejar
  /// una sin contestar es una decisión, no un despiste.
  Future<void> marca(DateTime? cuando) async {
    if (cuando == null) return;
    // Nunca hacia atrás: si llega una vieja después, no se reabre el punto de
    // algo que ya habías mirado.
    if (state != null && !cuando.isAfter(state!)) return;
    state = cuando;
    final k = _clave;
    if (k == null) return;
    try {
      final p = await SharedPreferences.getInstance();
      await p.setInt(k, cuando.millisecondsSinceEpoch);
    } catch (_) {}
  }
}

/// La marca de este usuario. Se rehace al cambiar de sesión porque la clave
/// depende del uid.
final solicitudesVistasProvider =
    NotifierProvider<SolicitudesVistas, DateTime?>(SolicitudesVistas.new);
