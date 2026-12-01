import 'package:flutter/material.dart';

import '../core/paleta.dart';
import '../core/tokens.dart';

/// Un elemento pintable en [StoryGrid]: sólo lo mínimo para dibujar una
/// miniatura (id + imagen). A propósito NO lleva nada de `Foto` ni de
/// `Destacado`: quien tenga ese modelo construye la lista de [StoryGridItem]
/// mapeando lo que necesite, y así el widget sirve igual para historias
/// destacadas, para el archivo completo de historias o para un panel de
/// estadísticas por historia — cualquier pantalla que enseñe fotos en rejilla
/// de 3.
class StoryGridItem {
  const StoryGridItem({required this.id, required this.imageUrl});

  /// Identificador propio del elemento (el `fotoId`, normalmente). Es lo que
  /// viaja en [StoryGrid.selectedIds] y en los callbacks: el widget nunca
  /// necesita saber qué representa, sólo distinguir unos de otros.
  final String id;

  final String imageUrl;
}

/// Rejilla reutilizable de 3 columnas para miniaturas de historias/fotos.
///
/// Dos modos, según [selectable]:
///  · `false` (por defecto) — sólo lectura: cada miniatura llama a [onTap] al
///    tocarla (p.ej. abrir el visor) y admite un [overlayBuilder] opcional
///    para pintar algo encima (un contador de "me gusta", una etiqueta…).
///  · `true` — selección múltiple: las miniaturas en [selectedIds] llevan un
///    check blanco sobre un círculo rosa en la esquina, y tocar cualquiera
///    llama a [onToggle] con su id (el widget no lleva estado propio: quien
///    lo usa decide si eso añade o quita del conjunto).
///
/// Deliberadamente genérico: no importa nada de `core/models.dart` ni sabe lo
/// que es un `Destacado`. `screens/editar_destacado_screen.dart` lo usa para
/// elegir qué historias entran en un destacado; está pensado para que el
/// archivo de historias completo y el panel de estadísticas por historia lo
/// reutilicen igual, sólo cambiando qué [StoryGridItem] le pasan y qué hacen
/// en los callbacks.
class StoryGrid extends StatelessWidget {
  const StoryGrid({
    super.key,
    required this.items,
    this.selectable = false,
    this.selectedIds = const <String>{},
    this.onToggle,
    this.onTap,
    this.onLongPress,
    this.overlayBuilder,
    this.emptyLabel,
    this.crossAxisCount = 3,
    this.checkColor = T.pink,
  });

  /// Lo que hay que pintar, en orden.
  final List<StoryGridItem> items;

  /// Modo selección múltiple. En `false`, [selectedIds] y [onToggle] no se
  /// usan (tocar una miniatura llama a [onTap], no a [onToggle]).
  final bool selectable;

  /// Ids marcados. Sólo importa en modo [selectable]: cada miniatura cuyo id
  /// esté aquí enseña el check en la esquina.
  final Set<String> selectedIds;

  /// Modo [selectable]: se llama con el id tocado. Quien lo escucha decide si
  /// eso lo añade o lo quita de [selectedIds] (el widget es puro, no guarda
  /// estado de selección).
  final ValueChanged<String>? onToggle;

  /// Modo lectura (`selectable: false`): tocar una miniatura llama aquí con
  /// su id.
  final ValueChanged<String>? onTap;

  final ValueChanged<String>? onLongPress;

  /// Contenido extra a pintar encima de una miniatura, aparte del check de
  /// selección (p.ej. un badge con el número de "me gusta"). Se pinta en
  /// ambos modos, así que sirve tanto para una rejilla de sólo lectura como
  /// para una seleccionable con un dato adicional por foto.
  final Widget Function(BuildContext context, StoryGridItem item)? overlayBuilder;

  /// Qué enseñar si [items] está vacío. `null` = no enseñar nada (el que
  /// llama decide fuera si hace falta un mensaje).
  final String? emptyLabel;

  final int crossAxisCount;

  final Color checkColor;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) {
      if (emptyLabel == null) return const SizedBox.shrink();
      return Center(child: Text(emptyLabel!, style: T.caption.tintaSuave(context)));
    }
    return GridView.builder(
      padding: EdgeInsets.zero,
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: crossAxisCount,
        mainAxisSpacing: 6,
        crossAxisSpacing: 6,
        childAspectRatio: 3 / 4,
      ),
      itemCount: items.length,
      itemBuilder: (c, i) {
        final item = items[i];
        final marcado = selectable && selectedIds.contains(item.id);
        return GestureDetector(
          onTap: selectable ? () => onToggle?.call(item.id) : () => onTap?.call(item.id),
          onLongPress: onLongPress == null ? null : () => onLongPress!(item.id),
          child: Stack(
            fit: StackFit.expand,
            children: [
              ClipRRect(
                borderRadius: T.brSm,
                child: Image.network(item.imageUrl, fit: BoxFit.cover, errorBuilder: (_, _, _) => Container(color: context.p.relleno)),
              ),
              // En modo selección, la casilla se ve SIEMPRE (vacía si no
              // está marcada): así se lee que la miniatura se puede elegir
              // antes de tocarla, no después.
              if (selectable && !marcado)
                Align(
                  alignment: Alignment.topRight,
                  child: Padding(
                    padding: const EdgeInsets.all(6),
                    child: Container(
                      width: 20,
                      height: 20,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: T.ink.withValues(alpha: 0.18),
                        border: Border.all(color: T.white, width: 1.5),
                      ),
                    ),
                  ),
                ),
              if (marcado)
                DecoratedBox(
                  decoration: BoxDecoration(color: T.ink.withValues(alpha: 0.28), borderRadius: T.brSm),
                  child: Align(
                    alignment: Alignment.topRight,
                    child: Padding(
                      padding: const EdgeInsets.all(6),
                      child: Container(
                        width: 20,
                        height: 20,
                        decoration: BoxDecoration(shape: BoxShape.circle, color: checkColor, border: Border.all(color: T.white, width: 1.5)),
                        child: const Icon(Icons.check, color: T.white, size: 13),
                      ),
                    ),
                  ),
                ),
              if (overlayBuilder != null) overlayBuilder!(c, item),
            ],
          ),
        );
      },
    );
  }
}
