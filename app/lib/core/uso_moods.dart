import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../state.dart';

/// **Cuántas veces te has puesto cada mood.** De aquí sale el orden de la hoja
/// de moods de Home.
///
/// ── Qué pidió el dueño ───────────────────────────────────────────────────
/// «Aquí abajo han de salir por orden de más usado a menos, sabes, en elegir el
/// mood del Home» (21-ago-2026). Más usado **por ti**: no es lo que se lleva en
/// tu barrio —eso ya lo cuenta la hoja aparte, con su «N personas cerca»— sino
/// lo que tú te pones, que es lo que hace que el que buscas esté siempre en el
/// mismo sitio y arriba.
///
/// ── De dónde sale el número ──────────────────────────────────────────────
/// De `users/{uid}/resumen/total`, que escribe el servidor al publicar un mood
/// (`onMoodCreado`, `firebase/functions/resumen.js`). **No se cuenta aquí**: si
/// la hoja tuviera que recorrer la colección `moods` para ordenarse, cada
/// apertura sería una consulta que crece con los años de la cuenta. Es un `get`
/// de UN documento con el recuento ya hecho, y encima cacheado mientras dure la
/// sesión.
///
/// El histórico de antes del disparador lo repone
/// `firebase/recontar-uso-moods.js` de una pasada.
///
/// ── Lo que NO cuenta, y por qué ──────────────────────────────────────────
/// Cambiar sólo la FRASE sin cambiar de familia (de «Fiesta · Cumpleaños» a
/// «Fiesta · De fiesta») no crea documento en `moods` —lo dice `Repo.setEstado`,
/// que existe justo para no renovar la caducidad ni inflar el contador—, así
/// que tampoco suma aquí. [suma] repite esa misma condición a propósito: si el
/// apunte de memoria contara casos que el servidor no cuenta, el orden cambiaría
/// al recargar la app y la memoria muscular dejaría de servir, que es justo lo
/// que este orden viene a dar.
class UsoMoods extends AsyncNotifier<Map<String, int>> {
  @override
  Future<Map<String, int>> build() async {
    // Al cambiar de sesión se rehace: los recuentos son de una persona.
    ref.watch(authStateProvider);
    final repo = ref.watch(repoProvider);
    final u = repo.uid;
    if (u == null) return const {};
    try {
      final doc = await repo.db.doc('users/$u/resumen/total').get();
      final frases = doc.data()?['frases'];
      if (frases is! Map) return const {};
      return {
        for (final e in frases.entries)
          if (e.key is String && e.value is num) e.key as String: (e.value as num).toInt(),
      };
    } catch (_) {
      // Sin recuento la hoja sale en el orden de siempre. Un fallo de red se
      // paga con el orden, nunca con la lista.
      return const {};
    }
  }

  /// Apunta que acabas de ponerte [frase], sin esperar al servidor.
  ///
  /// El disparador tarda lo suyo en correr y en llegar de vuelta; sin esto,
  /// ponerte un mood y volver a abrir la hoja lo dejaría donde estaba y
  /// parecería que el orden no hace caso. Con esto, la hoja siguiente ya lo
  /// tiene arriba y la próxima lectura del servidor dirá lo mismo.
  ///
  /// [cuenta] es `false` cuando la app no ha creado documento en `moods` (ver
  /// la nota de la clase): entonces no se apunta nada, para no separarse de lo
  /// que sabe el servidor.
  void suma(String frase, {bool cuenta = true}) {
    if (!cuenta || frase.trim().isEmpty) return;
    final actual = state.value;
    if (actual == null) return;
    final k = claveUsoMood(frase);
    state = AsyncData({...actual, k: (actual[k] ?? 0) + 1});
  }
}

final usoMoodsProvider =
    AsyncNotifierProvider<UsoMoods, Map<String, int>>(UsoMoods.new);

/// La MISMA clave que escribe el servidor (`claveSegura`, `functions/resumen.js`).
///
/// Se repite aquí, en doce caracteres, en vez de guardar la frase entera y
/// comparar por texto: los puntos y los corchetes no pueden estar en una clave
/// de Firestore, así que la que hay guardada es la limpia. Comparar la frase
/// cruda contra ella fallaría justo en las frases con signos —las pocas que hay
/// pero también las que se añadan— y esas nunca subirían por mucho que las
/// usaras.
String claveUsoMood(String s) {
  final limpio = s.trim().replaceAll(RegExp(r'[.$/\[\]#]'), ' ');
  final cortado = (limpio.length > 60 ? limpio.substring(0, 60) : limpio).trim();
  return cortado.isEmpty ? '-' : cortado;
}
