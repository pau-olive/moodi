// Nadie con cara puede quedar pintado fuera del círculo rosa.
//
// `posAproximada` desplaza a cada persona hasta media celda y la lleva al
// centro de la suya, así que alguien a 480 m reales podía salir a 540: fuera
// del círculo, y con la cara y el mood de quien está dentro. `dentroDelRadio`
// lo impide.
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:moodi/core/lejos.dart';

const _mLat = 111320.0;

double _metros(double laC, double lnC, double la, double ln) {
  final cos = math.cos(laC * math.pi / 180);
  final dy = (la - laC) * _mLat;
  final dx = (ln - lnC) * 111320.0 * cos;
  return math.sqrt(dx * dx + dy * dy);
}

void main() {
  const laC = 41.3919, lnC = 2.1650;

  test('el redondeo SÍ sacaba gente fuera del círculo', () {
    // La prueba de que el fallo existía: sin el arreglo, con 400 personas
    // repartidas por el borde, alguna acaba pintada más allá de los 500 m.
    var fuera = 0;
    for (var i = 0; i < 400; i++) {
      final ang = i * 2 * math.pi / 400;
      final d = 470.0 + (i % 30);
      final cos = math.cos(laC * math.pi / 180);
      final la = laC + (d * math.cos(ang)) / _mLat;
      final ln = lnC + (d * math.sin(ang)) / (111320.0 * cos);
      final g = posAproximada('uid_$i', la, ln, kCeldaFinaM);
      if (_metros(laC, lnC, g.lat, g.lng) > kRadioCercaM) fuera++;
    }
    expect(fuera, greaterThan(0), reason: 'sin el arreglo tiene que haber gente fuera');
  });

  test('con dentroDelRadio no queda NADIE fuera, y cabe la chincheta', () {
    for (var i = 0; i < 400; i++) {
      final ang = i * 2 * math.pi / 400;
      final d = 470.0 + (i % 30);
      final cos = math.cos(laC * math.pi / 180);
      final la = laC + (d * math.cos(ang)) / _mLat;
      final ln = lnC + (d * math.sin(ang)) / (111320.0 * cos);
      final g = posAproximada('uid_$i', la, ln, kCeldaFinaM);
      final p = dentroDelRadio(laC, lnC, g.lat, g.lng);
      expect(_metros(laC, lnC, p.lat, p.lng), lessThanOrEqualTo(kRadioCercaM),
          reason: 'uid_$i se sale del círculo');
      // Y con margen: pegado al filete, el avatar sale montado sobre la línea.
      expect(_metros(laC, lnC, p.lat, p.lng), lessThan(kRadioCercaM - 20));
    }
  });

  test('a quien ya está dentro no se le mueve ni un metro', () {
    final g = posAproximada('quieto', laC + 100 / _mLat, lnC, kCeldaFinaM);
    final p = dentroDelRadio(laC, lnC, g.lat, g.lng);
    expect(p.lat, g.lat);
    expect(p.lng, g.lng);
  });

  test('sigue siendo estable: mirar mil veces da el mismo sitio', () {
    final a = dentroDelRadio(laC, lnC, laC + 600 / _mLat, lnC);
    for (var i = 0; i < 1000; i++) {
      final b = dentroDelRadio(laC, lnC, laC + 600 / _mLat, lnC);
      expect(b.lat, a.lat);
      expect(b.lng, a.lng);
    }
  });

  test('sólo se acerca al centro: nunca revela una posición más precisa', () {
    final antes = _metros(laC, lnC, laC + 900 / _mLat, lnC);
    final p = dentroDelRadio(laC, lnC, laC + 900 / _mLat, lnC);
    expect(_metros(laC, lnC, p.lat, p.lng), lessThan(antes));
  });
}
