import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../state.dart';
import 'menores.dart';
import 'mood_propio.dart';

/// **Mis moods**: los moods que se ha inventado el usuario y ha guardado para
/// volver a usarlos otro día.
///
/// ── Por qué se guardan ───────────────────────────────────────────────────
/// Componerse un emoji pieza a pieza cuesta más que tocar un chip del
/// catálogo. Si eso se perdiera al amanecer —que es cuando caduca el mood—,
/// nadie lo haría dos veces. Guardarlos convierte el constructor en algo que
/// se usa una vez y se disfruta muchas.
///
/// ── Dónde viven ──────────────────────────────────────────────────────────
/// En `users/{uid}/misMoods`, una subcolección **privada**: las reglas sólo
/// dejan entrar a su dueño. No es lo mismo que `users.moodPropio`, que es el
/// que llevas puesto AHORA y sí ven los demás; esto es tu cajón.
class MoodGuardado {
  const MoodGuardado({required this.id, required this.mood, this.at});

  final String id;
  final MoodPropio mood;
  final DateTime? at;
}

/// Tope de moods guardados. Es un cajón, no un archivo: con más de veinte,
/// encontrar el de hoy cuesta más que volver a componerlo. Lo repiten el
/// cliente (avisa antes de guardar) y las reglas no pueden contarlos, así que
/// el guardia de verdad es la pantalla; el tope es de comodidad, no de
/// seguridad.
const kMisMoodsMax = 20;

/// Los moods guardados del usuario, en vivo. Se queda vacío sin sesión.
final misMoodsProvider = StreamProvider<List<MoodGuardado>>((ref) {
  ref.watch(authStateProvider);
  // Un menor no ve —ni puede volver a ponerse— moods guardados de fiesta/after
  // o con alcohol (`core/menores.dart`). Se filtra AQUÍ para que ninguna de
  // las pantallas que pintan «Mis moods» tenga que acordarse.
  final adulto = esAdultoConfirmado(ref.watch(meProvider).value);
  return ref.watch(repoProvider).watchMisMoods().map((l) => adulto
      ? l
      : [
          for (final g in l)
            if (moodApto(g.mood.base, adulto: false) && textoApto(g.mood.texto, adulto: false)) g,
        ]);
});
