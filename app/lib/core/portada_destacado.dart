import 'models.dart';

/// Lo que hay que pintar dentro del círculo de un destacado, en orden:
///
///  1. la **portada compuesta** (`Destacado.portadaUrl`), si el usuario la ha
///     compuesto en el editor de portada (encuadre, giro y capas encima);
///  2. la URL ya resuelta que guarda el propio destacado
///     (`Destacado.portadaFotoUrl`);
///  3. la historia elegida como portada (`portadaFotoId`);
///  4. la primera del grupo que siga existiendo.
///
/// El paso 2 es el que quita el hueco gris. Los tres de abajo dependen de que
/// la foto esté en `porId`, o sea de que su stream haya llegado; el 2 no
/// depende de nada porque la URL viene dentro del destacado. Es la regla de
/// siempre: **no dependas de un dato que quizá no ha llegado para decidir qué
/// pintar**. Los destacados anteriores a ese campo no lo llevan y siguen
/// cayendo al 3 y al 4; se rellena solo la primera vez que se guarden.
///
/// ── Por qué vive en `core/` y no en una pantalla ──────────────────────────
/// Porque la pintan CUATRO sitios: la fila del perfil, la pantalla de edición,
/// el "Compartir en…" y la cabecera del visor de historias. Estuvo en
/// `screens/profile.dart` con una copia recortada en `screens/historia.dart`
/// —tres líneas, "para no cerrar el círculo de imports"— y las dos se
/// separaron: la copia del visor **nunca miró el paso 2**, así que un destacado
/// cuya foto de portada aún no había llegado por el stream salía con su portada
/// en el perfil y con la primera foto del grupo en el visor. El mismo destacado,
/// dos caras distintas según por dónde entraras. Aquí ya no puede pasar.
String? portadaDe(Destacado d, Map<String, Foto> porId) {
  if ((d.portadaUrl ?? '').isNotEmpty) return d.portadaUrl;
  if ((d.portadaFotoUrl ?? '').isNotEmpty) return d.portadaFotoUrl;
  final f = (d.portadaFotoId != null ? porId[d.portadaFotoId] : null) ??
      (d.fotoIds.isNotEmpty ? porId[d.fotoIds.first] : null);
  return f?.url;
}
