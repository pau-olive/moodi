import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';

export '../l10n/app_localizations.dart';

/// Atajo para llegar a las cadenas desde cualquier widget: `context.t.homeQuestion`.
///
/// Existe porque en la fase 2 hay que tocar cientos de líneas y escribir
/// `AppLocalizations.of(context)!` en cada una es ruido puro. Con `nullable-getter:
/// false` en l10n.yaml el getter ya no es nulo dentro del MaterialApp.
extension L10nContext on BuildContext {
  AppLocalizations get t => AppLocalizations.of(this);
}

/// Trocea una cadena con marcadores `[[clave]]` en spans, sustituyendo cada
/// marcador por un enlace pulsable.
///
/// Los avisos legales ("Al continuar aceptas los Términos y la Política de
/// privacidad.") no se pueden partir en tres claves sueltas: cada idioma coloca
/// los enlaces en un sitio distinto de la frase y concatenar trozos produce
/// traducciones imposibles. Con marcadores, el traductor mueve `[[terms]]` y
/// `[[privacy]]` donde le convenga y la frase sigue entera en el ARB.
///
/// **Por qué no se usa `TapGestureRecognizer`.** Era lo obvio y estaba mal: un
/// `TextSpan` con `recognizer` que se parte en dos líneas se comporta como un
/// solo bloque a efectos de toque y de accesibilidad, y el rectángulo que
/// expone envuelve **las dos líneas enteras**. En el alta eso hacía que tocar
/// "Acepto los" abriera la Política de privacidad (área medida por QA:
/// 254×45 px sobre una frase de 22 px de alto) en vez de marcar la casilla.
///
/// La solución es que cada enlace sea un widget de verdad, y **uno por
/// palabra** para que la frase pueda seguir partiéndose donde le toque: así el
/// área pulsable es exactamente la palabra, ni un píxel más, y todo lo que no
/// es enlace no se lleva el toque — lo recoge el `GestureDetector` de alrededor
/// (la casilla). De paso desaparece la fuga de los recognizers, que nadie
/// liberaba.
///
/// `estiloBase` es obligatorio porque un `WidgetSpan` **no hereda** el estilo
/// del `TextSpan` que lo contiene: sin él los enlaces saldrían con el tamaño
/// por defecto de la app y no con el de la frase.
List<InlineSpan> spansConEnlaces(
  String plantilla, {
  required Map<String, (String etiqueta, VoidCallback alPulsar)> enlaces,
  required TextStyle estiloBase,
  TextStyle? estiloEnlace,
}) {
  final estilo = estiloEnlace == null ? estiloBase : estiloBase.merge(estiloEnlace);
  final marcador = RegExp(r'\[\[(\w+)\]\]');
  final spans = <InlineSpan>[];
  var cursor = 0;

  for (final m in marcador.allMatches(plantilla)) {
    if (m.start > cursor) {
      spans.add(TextSpan(text: plantilla.substring(cursor, m.start)));
    }
    final enlace = enlaces[m.group(1)];
    if (enlace == null) {
      // Marcador sin enlace: se deja el texto crudo en vez de tragárselo, así
      // el fallo se ve en pantalla y no se cuela en una release.
      spans.add(TextSpan(text: m.group(0)));
    } else {
      spans.addAll(_palabrasPulsables(enlace.$1, estilo, enlace.$2));
    }
    cursor = m.end;
  }
  if (cursor < plantilla.length) {
    spans.add(TextSpan(text: plantilla.substring(cursor)));
  }
  return spans;
}

/// Una etiqueta de enlace troceada en palabras pulsables.
///
/// Los espacios van como texto normal entre medias: son ellos los que dejan que
/// "Política de privacidad" se parta entre dos líneas. Si el enlace entero
/// fuera un único `WidgetSpan` no habría por dónde partirlo y se saldría del
/// ancho.
///
/// Accesibilidad: la etiqueta completa se anuncia **una vez**, en la primera
/// palabra, con rol de enlace; el resto de palabras se excluyen del árbol de
/// semántica (siguen pulsándose igual). Si no, un lector de pantalla leería
/// "Política", "de", "privacidad" como tres enlaces distintos.
Iterable<InlineSpan> _palabrasPulsables(
  String etiqueta,
  TextStyle estilo,
  VoidCallback alPulsar,
) sync* {
  final palabras = etiqueta.split(' ').where((p) => p.isNotEmpty).toList();
  for (var i = 0; i < palabras.length; i++) {
    if (i > 0) yield const TextSpan(text: ' ');
    final palabra = GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: alPulsar,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: Text(palabras[i], style: estilo),
      ),
    );
    yield WidgetSpan(
      alignment: PlaceholderAlignment.baseline,
      baseline: TextBaseline.alphabetic,
      child: i == 0
          // `container: true` no es opcional: sin él, `Semantics` solo anota y
          // se funde con el nodo del párrafo, que es donde acaban las etiquetas
          // de los enlaces perdiéndose (comprobado: el aviso salía como "By
          // continuing you accept the ␤ and the ␤ ␤.").
          ? Semantics(
              container: true,
              link: true,
              label: etiqueta,
              onTap: alPulsar,
              excludeSemantics: true,
              child: palabra,
            )
          : ExcludeSemantics(child: palabra),
    );
  }
}
