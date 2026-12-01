// Lo que un MENOR no puede ponerse: fiesta, after y alcohol (`core/menores.dart`).
//
// Lo prueba en dos frentes:
//  · el catálogo que se le ofrece a un menor no trae ni las familias de
//    adultos ni frases con alcohol, y al adulto no se le quita nada;
//  · el PATRÓN es el mismo en la app, en las reglas y en el servidor. Si
//    alguien amplía la lista en un sitio y no en los otros, la app ofrecería
//    algo que las reglas rechazan (o al revés, dejaría pasar lo que no debe):
//    esta prueba se pone roja en cuanto se desincronizan.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:moodi/core/estados.dart';
import 'package:moodi/core/menores.dart';
import 'package:moodi/core/models.dart';
import 'package:moodi/core/mood.dart';

void main() {
  group('el catálogo de un menor', () {
    final menor = estadosPara(adulto: false);
    final adulto = estadosPara(adulto: true);

    test('el adulto lo tiene entero', () {
      expect(adulto.length, estados.length);
    });

    test('sin fiesta ni after', () {
      expect(menor.where((e) => e.mood == Mood.fiesta || e.mood == Mood.after), isEmpty);
      expect(moodsPara(adulto: false), isNot(contains(Mood.fiesta)));
      expect(moodsPara(adulto: false), isNot(contains(Mood.after)));
      expect(moodsPara(adulto: true), containsAll([Mood.fiesta, Mood.after]));
    });

    test('sin alcohol en las demás familias', () {
      final textos = menor.map((e) => e.texto).toSet();
      for (final t in ['Cerveza y charla', 'Un vino y hablamos', 'Vermut al sol', '¿Una caña?', 'Curando la resaca']) {
        expect(textos, isNot(contains(t)), reason: t);
      }
      expect(menor.where((e) => textoConAlcohol(e.texto)), isEmpty);
    });

    test('y conserva lo de diario', () {
      final textos = menor.map((e) => e.texto).toSet();
      for (final t in ['Con mis amigos', 'Barbacoa', 'Café en la terraza', 'Tapas al mediodía']) {
        expect(textos, contains(t), reason: t);
      }
    });
  });

  group('los textos libres', () {
    test('con alcohol, garito o fiesta de noche: sí', () {
      for (final t in ['Cerveza fría', 'botellón en el parque', 'VERMÚ', 'unas cañas', 'de copas', 'al garito',
          'resacón', 'gin tonic', 'mojitos y sol', 'Discoteca', 'after']) {
        expect(textoConAlcohol(t), isTrue, reason: t);
      }
    });
    test('lo que sólo se le parece: no', () {
      for (final t in ['Con mis amigos', 'Barbacoa', 'canas al aire', 'Copiando apuntes', 'Divino', 'Tarde de terraza']) {
        expect(textoConAlcohol(t), isFalse, reason: t);
      }
    });
    test('textoApto: el adulto puede todo, el menor no', () {
      expect(textoApto('Cerveza y charla', adulto: true), isTrue);
      expect(textoApto('Cerveza y charla', adulto: false), isFalse);
      expect(moodApto(Mood.fiesta, adulto: false), isFalse);
      expect(moodApto(Mood.fiesta, adulto: true), isTrue);
    });
  });

  group('quién es adulto (falla cerrado)', () {
    test('sólo con mundo adulto, o una fecha de 18+', () {
      expect(esAdultoConfirmado(null), isFalse);
      expect(esAdultoConfirmado(AppUser.fromMap('a', {'mundo': 'adulto'})), isTrue);
      expect(esAdultoConfirmado(AppUser.fromMap('m', {'mundo': 'menor'})), isFalse);
      expect(esAdultoConfirmado(AppUser.fromMap('n', const {})), isFalse);
    });
  });

  group('el mismo patrón en las tres capas', () {
    test('reglas y servidor dicen exactamente lo mismo que la app', () {
      final reglas = File('../firebase/firestore.rules').readAsStringSync();
      final servidor = File('../firebase/functions/mundos.js').readAsStringSync();
      expect(reglas.contains("matches('(?s).*$kPatronAlcohol.*')"), isTrue,
          reason: 'firestore.rules `conAlcohol` no usa el mismo patrón');
      expect(servidor.contains("const PATRON_ALCOHOL = '$kPatronAlcohol';"), isTrue,
          reason: 'functions/mundos.js `PATRON_ALCOHOL` no usa el mismo patrón');
      for (final m in kMoodsSoloAdultos) {
        expect(reglas.contains("'${m.key}'"), isTrue);
        expect(servidor.contains("'${m.key}'"), isTrue);
      }
    });
  });
}
