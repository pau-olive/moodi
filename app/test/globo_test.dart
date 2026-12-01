// El globo, girado a seis sitios, en un PNG para poder MIRARLO.
//
// Existe porque este dibujo ya salió mal DOS veces y las dos se vieron sólo
// mirándolo: primero con vetas claras cruzando la bola, y luego —al girarlo—
// con cuñas y el relleno del revés, el mar de color tierra. Las dos veces el
// código compilaba y no había nada que un test de valores pudiera cazar.
//
// Girado a seis sitios a propósito: el fallo de las cuñas NO se ve en la vista
// de partida. Un dibujo sólo se comprueba desde donde falla.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moodi/core/globo.dart';

void main() {
  testWidgets('el globo, girado a seis sitios', (tester) async {
    final tierra = await tester.runAsync(cargaTierra);
    expect(tierra, isNotNull);
    expect(tierra!.length, greaterThan(20));

    final llave = GlobalKey();
    await tester.pumpWidget(MaterialApp(
      home: RepaintBoundary(
        key: llave,
        child: ColoredBox(
          color: const Color(0xFFEFE9F9),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final fila in [
                [(2.0, 41.0), (60.0, 20.0), (140.0, 0.0)],
                [(-100.0, -30.0), (0.0, 80.0), (180.0, -70.0)],
              ])
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (final (lon, lat) in fila)
                      SizedBox(
                        width: 200,
                        height: 200,
                        child: CustomPaint(
                          painter: pintorDePrueba(
                            lon: lon,
                            lat: lat,
                            tierra: tierra,
                            mar: const Color(0xFFC5D2EF),
                            color: const Color(0xFFEFE9F9),
                            punto: const Color(0xFFFF2E74),
                            donde: (lat: 41.39, lng: 2.17),
                          ),
                        ),
                      ),
                  ],
                ),
            ],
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
      final d = Directory('build/qa-capturas/globo');
      d.createSync(recursive: true);
      File('${d.path}/seis-giros.png')
          .writeAsBytesSync(datos!.buffer.asUint8List());
    });
  });
}
