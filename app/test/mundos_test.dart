// Los DOS MUNDOS en la app (menores 14-17 / adultos 18+): las cuentas que
// decide la app antes de hablar con el servidor.
//
// Lo que separa los mundos de verdad lo aplican las reglas y las Functions (ver
// `qa/mundos-reglas.mjs`). Aquí se prueba lo que la app tiene que acertar para
// que esas reglas la dejen pasar: la edad, el mundo que sale de ella y la
// franja que se escribe en el alta. Si una de estas cuentas se tuerce, el alta
// de un menor se deniega (o, peor, se le pinta la franja de un adulto).
import 'package:flutter_test/flutter_test.dart';
import 'package:moodi/core/models.dart';
import 'package:moodi/core/mood.dart';

void main() {
  group('edad y mundo', () {
    final hoy = DateTime(2026, 11, 11);

    test('la edad cuenta el cumpleaños, no sólo el año', () {
      expect(edadEn(DateTime(2012, 11, 11), hoy), 14);
      expect(edadEn(DateTime(2012, 11, 12), hoy), 13);
      expect(edadEn(DateTime(2008, 11, 11), hoy), 18);
      expect(edadEn(DateTime(2008, 11, 12), hoy), 17);
    });

    test('por debajo de 14 no hay mundo (no hay cuenta)', () {
      expect(mundoDeEdad(13), isNull);
      expect(mundoDeEdad(0), isNull);
    });

    test('de 14 a 17, menor; desde 18, adulto', () {
      expect(mundoDeEdad(kEdadMinima), kMundoMenor);
      expect(mundoDeEdad(17), kMundoMenor);
      expect(mundoDeEdad(kMayoriaEdad), kMundoAdulto);
      expect(mundoDeEdad(90), kMundoAdulto);
    });

    test('las franjas de los dos mundos no se tocan', () {
      final m = franjaDelMundo(kMundoMenor);
      final a = franjaDelMundo(kMundoAdulto);
      expect((m.min, m.max), (14, 17));
      expect((a.min, a.max), (18, 120));
      expect(m.max < a.min, isTrue);
      // Sin mundo se toma la de adulto: las reglas se la rechazan a un menor,
      // así que equivocarse aquí falla cerrado.
      expect(franjaDelMundo(null), a);
    });
  });

  group('la ficha', () {
    test('esMenor sale del campo `mundo` que escribe el servidor', () {
      expect(AppUser.fromMap('m', {'mundo': 'menor'}).esMenor, isTrue);
      expect(AppUser.fromMap('a', {'mundo': 'adulto'}).esMenor, isFalse);
      // Una ficha sin sellar todavía no es de menor para la app: lo que la
      // protege mientras tanto son las reglas, que sin mundo no dejan ver nada.
      expect(AppUser.fromMap('n', const {}).esMenor, isFalse);
    });
  });

  group('el filtro de edad de Cerca', () {
    NearbyUser persona(int edad) => NearbyUser(
          uid: 'u$edad',
          name: 'X',
          age: edad,
          city: '',
          bio: '',
          mood: Mood.buenRollo,
          meters: 50,
          lastOnline: DateTime.now(),
        );

    test('el filtro de serie NO esconde a nadie de 14 a 17', () {
      // Es un filtro del mundo de los adultos (suelo 18). Antes cortaba
      // siempre por debajo de 18, y a un menor le habría dejado Cerca vacía.
      const f = NearbyFilter();
      expect(f.matches(persona(15)), isTrue);
      expect(f.matches(persona(17)), isTrue);
      expect(f.matches(persona(30)), isTrue);
    });

    test('subir el mínimo sí recorta', () {
      const f = NearbyFilter(minAge: 25);
      expect(f.matches(persona(20)), isFalse);
      expect(f.matches(persona(30)), isTrue);
    });
  });
}
