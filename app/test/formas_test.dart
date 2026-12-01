// Las veinticuatro formas, pintadas y guardadas en un PNG para poder MIRARLAS.
//
// Una forma nueva no se puede dar por buena leyendo su `Path`: lo que hay que
// ver es si se distingue de las otras veintitrés a tamaño de chip, que es donde una
// silueta se juega la vida. Esto las pinta a los dos tamaños que importan —el
// grande del creador y el pequeño de la lista— y deja el fichero en
// `docs/qa-capturas/formas/`.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moodi/core/emoji_builder.dart';

void main() {
  testWidgets('las veinticuatro formas, a la vista', (tester) async {
    final llave = GlobalKey();
    await tester.pumpWidget(MaterialApp(
      home: RepaintBoundary(
        key: llave,
        child: ColoredBox(
          color: const Color(0xFFEFE9F9),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final tono in [0, 5, 8])
                  for (var fila = 0; fila < 2; fila++)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (var f = fila * 12; f < fila * 12 + 12; f++)
                        Padding(
                          padding: const EdgeInsets.all(4),
                          child: EmojiMood(
                              EmojiComp(forma: f, tono: tono), size: 56),
                        ),
                    ],
                  ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (var f = 0; f < kEmojiFormas; f++)
                      Padding(
                        padding: const EdgeInsets.all(4),
                        child: EmojiMood(EmojiComp(forma: f, tono: 5), size: 22),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();

    await tester.runAsync(() async {
      final lienzo =
          llave.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final img = await lienzo.toImage(pixelRatio: 2);
      final datos = await img.toByteData(format: ui.ImageByteFormat.png);
      final d = Directory('build/qa-capturas/formas');
      d.createSync(recursive: true);
      File('${d.path}/formas.png')
          .writeAsBytesSync(datos!.buffer.asUint8List());
    });
    expect(kEmojiFormas, 24);
  });
}
