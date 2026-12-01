// «Más tarde» en la puerta del identificador.
//
// ── Por qué existe ───────────────────────────────────────────────────────────
// La pantalla que pide la arroba (`ElegirArrobaScreen`) se puso SIN salida, con
// buena intención: sin identificador no se puede apuntar a nadie sin
// ambigüedad, así que "que no se pueda saltar".
//
// El problema no es la intención, es lo que pasa cuando algo falla. El botón
// Guardar sólo se enciende con el campo en «Libre», y para saber si está libre
// hay que preguntarle al servidor. Si esa pregunta no se puede hacer —la red,
// el emulador caído, un fallo nuestro— el campo nunca llega a «Libre», el botón
// nunca se enciende, y **la persona se queda fuera de su propia app sin ninguna
// forma de salir**. Ni siquiera de cerrar sesión.
//
// Ya ha pasado hoy, y dos veces: una sesión se quedó ahí con el campo en verde,
// y el mismo día el alta se cerró entera porque `isComplete` pedía un campo que
// ya no existía. Una pantalla obligatoria que se atasca no es una pantalla, es
// una app cerrada.
//
// Así que hay salida SIEMPRE. No es renunciar a pedirla: es pedirla otra vez
// dentro de [kEsperaPosponer] en vez de exigirla en este instante o nunca.
//
// ── Por qué caduca, y por qué se guarda en el aparato ────────────────────────
// Si no caducara, «Más tarde» sería «nunca» y las cuentas de antes se quedarían
// sin arroba para siempre. Un día es el punto medio: no molesta a quien ya ha
// dicho que ahora no, y no deja que se olvide.
//
// Y se guarda en el aparato (`SharedPreferences`) y no en la ficha a propósito:
// posponer es una decisión de ESTE rato y de este aparato, no un dato de la
// persona. Escribirlo en `users` sería además una escritura más en el camino de
// entrada, que es justo el que no puede fallar.
library;

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Cuánto se respeta un «Más tarde» antes de volver a pedirla.
const Duration kEsperaPosponer = Duration(hours: 24);

/// ¿Está pospuesta la petición del identificador?
///
/// `null` = todavía no se sabe (se está leyendo del disco). Quien lo use tiene
/// que enseñar la pantalla de carga mientras tanto y NO dar por hecho que es
/// `false`: darlo por hecho hace que la pantalla asome un instante en cada
/// arranque a quien ya dijo que ahora no.
final arrobaPospuestaProvider =
    NotifierProvider<ArrobaPospuestaNotifier, bool?>(ArrobaPospuestaNotifier.new);

class ArrobaPospuestaNotifier extends Notifier<bool?> {
  /// Mismo prefijo `moodi_` que el resto de lo nuestro en el almacenamiento del
  /// aparato (ver `core/locale.dart`), para que se vea todo de un vistazo.
  static const _clave = 'moodi_arroba_pospuesta';

  /// ¿Ya lo ha decidido alguien EN ESTE RATO (`posponer` u `olvidar`)?
  ///
  /// Existe para que la lectura del disco no pise una decisión más nueva que
  /// ella, que es un fallo que costó encontrar y que rompía las dos cosas que
  /// este fichero promete.
  ///
  /// La secuencia era ésta: el primero que toca el provider lo CREA, y crearlo
  /// arranca `_cargar()`; si un instante después se llama a `posponer()`, éste
  /// pone `true` y escribe en disco — pero `_cargar()` ya había leído el disco
  /// de ANTES, y al terminar escribía su `false` encima. La marca se ponía y se
  /// borraba sola en el mismo suspiro.
  ///
  /// Con eso, la puerta del identificador volvía a preguntar justo después del
  /// alta (donde la arroba ya se había escrito), y el «Más tarde» de siempre
  /// tampoco valía nada si se pulsaba en el primer arranque. Es el mismo error
  /// de todo el día: **una respuesta vieja pintándose encima de una nueva.**
  bool _decidido = false;

  @override
  bool? build() {
    unawaited(_cargar());
    return null;
  }

  Future<void> _cargar() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final ms = prefs.getInt(_clave) ?? 0;
      final leido = DateTime.now().millisecondsSinceEpoch - ms < kEsperaPosponer.inMilliseconds;
      // Si mientras se leía el disco alguien ya decidió, manda lo decidido: es
      // más nuevo que esto por definición.
      if (_decidido) return;
      state = leido;
    } catch (_) {
      // Si no se puede leer el disco, NO se pospone: se pide la arroba. Es el
      // lado seguro de los dos — como mucho se pregunta de más, que es molesto;
      // el otro lado es no pedirla nunca.
      if (_decidido) return;
      state = false;
    }
  }

  /// «Más tarde». Deja pasar ya, y se vuelve a preguntar dentro de un día.
  ///
  /// El estado se pone ANTES de escribir en disco y la escritura va en su
  /// propio `try`: si `SharedPreferences` fallara, lo que no puede pasar es que
  /// el botón no haga nada y la persona siga encerrada. Que se le vuelva a
  /// preguntar en el próximo arranque es un mal menor comparado con eso.
  Future<void> posponer() async {
    _decidido = true;
    state = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(_clave, DateTime.now().millisecondsSinceEpoch);
    } catch (_) {
      // A propósito en silencio: ver arriba.
    }
  }

  /// Se olvida el aplazamiento (al reservarla, para no dejar rastro que confunda
  /// si algún día se la quita).
  Future<void> olvidar() async {
    _decidido = true;
    state = false;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_clave);
    } catch (_) {}
  }
}
