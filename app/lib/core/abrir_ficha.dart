import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../screens/nearby.dart' show PersonDetailScreen;
import '../state.dart';
import 'i18n.dart';
import 'widgets.dart' show showToast;

/// **Abrir la ficha de alguien, desde donde sea.**
///
/// La ficha (`PersonDetailScreen`) pide un `NearbyUser` entero —con distancia y
/// todo— y quien la abre casi nunca lo tiene: la lista de seguidores, el
/// buscador y Descubre sólo tienen el documento de `users`, y la cabecera de un
/// chat sólo tiene el nombre y el mood que trajo la fila. Así que hay que pedir
/// el perfil completo con `personById`, que es una llamada a la red, y de ahí
/// salen las tres cosas que hay que hacer bien y que **estaban escritas cinco
/// veces**: no repetir la llamada si ya está en marcha, avisar con un toast si
/// no se puede abrir, y no tocar el `BuildContext` después del `await`.
///
/// Estaban en `buscar_personas.dart`, `descubre_personas.dart`,
/// `seguidores.dart`, `chat.dart` y `home.dart` (la de avisos, que además era
/// la única sin el candado del doble toque). Cinco copias del mismo párrafo,
/// cada una con su nombre de campo.
///
/// [ocupado] devuelve `true` mientras hay una petición en vuelo y [marcarOcupado]
/// la apunta; quien llama las implementa con su propio `setState`, porque el
/// candado tiene que apagar TAMBIÉN su fila (el avatar en gris, el botón sin
/// respuesta) y eso sólo lo sabe la pantalla. Sin pasarlas, el candado no
/// existe: es lo que hace la de Avisos, donde no hay fila que apagar.
Future<void> abrirFichaPersona(
  BuildContext context,
  WidgetRef ref,
  String uid, {
  bool Function()? ocupado,
  void Function(bool)? marcarOcupado,
}) async {
  if (ocupado?.call() ?? false) return;
  final yo = ref.read(meProvider).value;
  if (yo == null) return;
  marcarOcupado?.call(true);
  try {
    final persona = await ref.read(repoProvider).personById(uid, yo);
    if (!context.mounted) return;
    if (persona == null) {
      showToast(context, context.t.toastProfileOpenError);
      return;
    }
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => PersonDetailScreen(person: persona)),
    );
  } catch (_) {
    if (context.mounted) showToast(context, context.t.toastProfileOpenError);
  } finally {
    if (context.mounted) marcarOcupado?.call(false);
  }
}
