import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/arroba.dart';
import '../core/paleta.dart';
import '../core/tokens.dart';

/// El identificador único, pintado.
///
/// ── La regla de diseño, que es toda la pieza ─────────────────────────────────
/// **La arroba no compite con el nombre.** El nombre visible es lo que se lee;
/// la arroba es lo que se copia y lo que desempata. Si las dos van del mismo
/// tamaño, la ficha pasa a tener dos títulos y ninguno manda.
///
/// De ahí las tres decisiones:
///
///  · va SIEMPRE debajo del nombre, nunca al lado ni encima;
///  · con [T.caption] y en [T.gray500] —el gris de texto secundario, 5,6:1
///    sobre blanco: secundario no es ilegible—, contra el nombre, que va en
///    negrita y con la tinta de la app;
///  · en una sola línea, con puntos suspensivos si no cabe. Nunca parte la
///    cabecera en dos alturas.
///
/// Va en tres sitios y en los tres igual: el perfil propio, la ficha de otra
/// persona y la fila de resultados del buscador. Las líneas exactas para
/// enchufarla están en el resumen del encargo.
class ArrobaEtiqueta extends StatelessWidget {
  const ArrobaEtiqueta(
    this.arroba, {
    super.key,
    this.copiable = false,
    this.alineacion = TextAlign.start,
  });

  /// La arroba SIN la `@` (es como se guarda). `null` o vacía = no se pinta
  /// nada: las cuentas de antes de esto no tienen, y un hueco vacío es mejor
  /// que un `@` suelto.
  final String? arroba;

  /// Un toque largo la copia al portapapeles. Se enciende en la ficha y en el
  /// perfil, no en las filas de una lista —ahí el toque largo ya suele ser de
  /// otra cosa y no se le roba.
  final bool copiable;

  final TextAlign alineacion;

  @override
  Widget build(BuildContext context) {
    final a = arroba;
    if (a == null || a.trim().isEmpty) return const SizedBox.shrink();
    final texto = Text(
      arrobaVisible(a),
      style: T.caption.copyWith(color: context.p.tintaSuave),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      textAlign: alineacion,
    );
    if (!copiable) return texto;
    return GestureDetector(
      onLongPress: () => Clipboard.setData(ClipboardData(text: arrobaVisible(a))),
      // `Semantics` con el texto ya montado: un lector de pantalla dice
      // "arroba pauolivee" y no "arroba, pauolivee" en dos nodos sueltos.
      child: Semantics(label: arrobaVisible(a), child: texto),
    );
  }
}
