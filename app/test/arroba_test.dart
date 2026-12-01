// Las reglas del identificador único, comprobadas una a una.
//
// La otra mitad —que el SERVIDOR es quien garantiza la unicidad, y que dos
// peticiones a la vez no acaban las dos con la misma arroba— no se puede
// comprobar aquí: hace falta Firestore de verdad. Eso está en
// `qa/arroba-carrera.mjs`, que lanza N peticiones simultáneas contra el
// emulador y exige que gane exactamente una.

import 'package:flutter_test/flutter_test.dart';
import 'package:moodi/core/arroba.dart';

void main() {
  group('normalizaArroba', () {
    test('quita la arroba de delante, los espacios y las mayúsculas', () {
      expect(normalizaArroba('  @PauOlivee '), 'pauolivee');
      expect(normalizaArroba('@@pau'), 'pau');
      expect(normalizaArroba('PAU'), 'pau');
    });

    test('NO arregla las tildes: eso lo rechaza el validador', () {
      // Si esto las quitara, alguien pediría `@josé` y se le daría `@jose`,
      // que no es lo que pidió y que no reconocería después.
      expect(normalizaArroba('José'), 'josé');
    });
  });

  group('validaArroba', () {
    test('lo que vale', () {
      expect(validaArroba('pau'), isNull);
      expect(validaArroba('pauolivee'), isNull);
      expect(validaArroba('pau.olive'), isNull);
      expect(validaArroba('pau_olive_23'), isNull);
      expect(validaArroba('a1b2c3'), isNull);
      expect(validaArroba('a' * kArrobaMax), isNull);
    });

    test('longitudes', () {
      expect(validaArroba(''), FalloArroba.vacia);
      expect(validaArroba('pa'), FalloArroba.corta);
      expect(validaArroba('a' * (kArrobaMax + 1)), FalloArroba.larga);
    });

    test('tiene que empezar por letra', () {
      expect(validaArroba('1pau'), FalloArroba.empiezaMal);
      expect(validaArroba('_pau'), FalloArroba.empiezaMal);
      expect(validaArroba('.pau'), FalloArroba.empiezaMal);
    });

    test('no termina en separador', () {
      expect(validaArroba('pau.'), FalloArroba.terminaMal);
      expect(validaArroba('pau_'), FalloArroba.terminaMal);
    });

    test('sin dos separadores seguidos', () {
      expect(validaArroba('pau..olive'), FalloArroba.dobleSeparador);
      expect(validaArroba('pau._olive'), FalloArroba.dobleSeparador);
      expect(validaArroba('pau__olive'), FalloArroba.dobleSeparador);
    });

    test('nada de tildes, ñ, otros alfabetos ni emoji', () {
      expect(validaArroba('josé'), FalloArroba.caracter);
      expect(validaArroba('nuñez'), FalloArroba.caracter);
      expect(validaArroba('pau olive'), FalloArroba.caracter);
      expect(validaArroba('pau-olive'), FalloArroba.caracter);
      expect(validaArroba('pau@olive'), FalloArroba.caracter);
      expect(validaArroba('pau🙂'), FalloArroba.caracter);
      // La `а` de aquí es CIRÍLICA: se dibuja igual que la latina y es el
      // ataque que la lista de caracteres corta de raíz.
      expect(validaArroba('pаu'), FalloArroba.caracter);
    });

    test('las reservadas, y también sus disfraces', () {
      expect(validaArroba('moodi'), FalloArroba.reservada);
      expect(validaArroba('soporte'), FalloArroba.reservada);
      expect(validaArroba('admin'), FalloArroba.reservada);
      expect(validaArroba('ayuda'), FalloArroba.reservada);
      expect(validaArroba('info'), FalloArroba.reservada);
      // Las variantes NO están escritas en la lista: caen porque se comparan
      // por clave de confusión. Es lo que hace que la lista sea corta.
      expect(validaArroba('m00di'), FalloArroba.reservada);
      expect(validaArroba('mo0d1'), FalloArroba.reservada);
      expect(validaArroba('m.o.o.d.i'), FalloArroba.reservada);
      expect(validaArroba('s0porte'), FalloArroba.reservada);
      expect(validaArroba('adm1n'), FalloArroba.reservada);
    });
  });

  group('claveArroba — el esqueleto', () {
    test('las cuatro formas de escribir lo mismo dan la MISMA clave', () {
      const esperada = 'pau011ve';
      expect(claveArroba('pauolive'), esperada);
      expect(claveArroba('pau0live'), esperada);
      expect(claveArroba('pauo1ive'), esperada);
      expect(claveArroba('pau.olive'), esperada);
      expect(claveArroba('pau_o_live'), esperada);
      expect(claveArroba('PauOlive'), esperada);
    });

    test('gente distinta sigue siendo distinta', () {
      expect(claveArroba('marta'), isNot(claveArroba('marc')));
      expect(claveArroba('ruiz23'), isNot(claveArroba('ruiz24')));
    });

    test('lo que NO se colapsa, a propósito', () {
      // `rn` / `m` se confunden en algunas tipografías, pero colapsarlo se
      // llevaría por delante demasiados nombres legítimos.
      expect(claveArroba('rnarta'), isNot(claveArroba('marta')));
      expect(claveArroba('sara'), isNot(claveArroba('5ara')));
    });
  });

  group('proponArroba', () {
    test('saca una propuesta del nombre visible', () {
      expect(proponArroba('Pau Olive'), 'pau.olive');
      expect(proponArroba('María Ángeles Ruiz'), 'maria.angeles.ruiz');
      expect(proponArroba('  Marta  '), 'marta');
    });

    test('la propuesta SIEMPRE es válida (o vacía)', () {
      for (final n in [
        'Pau Olive',
        'María Ángeles Ruiz',
        '  Marta  ',
        '23 Marta',
        'Ana',
        'Nombre Larguísimo De Verdad Que No Cabe',
        'José-Ñuño',
      ]) {
        final p = proponArroba(n);
        if (p.isEmpty) continue;
        expect(validaArroba(p), isNull, reason: 'la propuesta de "$n" fue "$p"');
      }
    });

    test('de un nombre del que no sale nada, no sale nada', () {
      expect(proponArroba('🙂🙂'), '');
      expect(proponArroba('ab'), '');
      expect(proponArroba(''), '');
    });
  });
}
