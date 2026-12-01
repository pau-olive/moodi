// ── ¿DA GANAS DE ACEPTAR LO QUE PROPONE? ────────────────────────────────────
//
// La propuesta del alta no es un detalle: es lo primero que ve alguien en el
// campo del identificador. Si es mala, se borra y se escribe otra cosa — y
// pelearse con un campo en el alta es donde menos se puede fallar.
//
// Este banco existe porque la primera versión cortaba por el carácter 20 y a
// cualquiera con dos apellidos le ofrecía su nombre partido por la mitad
// (`@jose.luis.garcia.per`). Salió al mirar la tabla con nombres de verdad, no
// con "Prueba Google".
//
// Correr con: flutter test test/arroba_propuesta_test.dart -r expanded
import 'package:flutter_test/flutter_test.dart';
import 'package:moodi/core/arroba.dart';

void main() {
  group('la propuesta, con nombres de verdad', () {
    const casos = <String, String>{
      // simples
      'Marta': 'marta',
      'Pau': 'pau',
      // nombre y apellido
      'Marta Ruiz': 'marta.ruiz',
      'Adrià Solé': 'adria.sole',
      'Núria Peña': 'nuria.pena',
      'Iñaki Muñoz': 'inaki.munoz',
      // los que se partían por la mitad
      'María Ángeles Ruiz': 'maria.angeles.ruiz',
      'José Luis García Pérez': 'jose.luis.garcia',
      'Juan Carlos Rodríguez Fernández': 'juan.carlos',
      'Jordi Puigdemont i Casamajó': 'jordi.puigdemont',
      'Guillermo Alejandro Fernández de la Vega': 'guillermo.alejandro',
      // partículas e iniciales
      'Ana de la Torre': 'ana.de.la.torre',
      'Mª Carmen López': 'carmen.lopez',
      // signos
      'Jean-Pierre Dupont': 'jean.pierre.dupont',
      "O'Connor Sean": 'connor.sean',
      // basura
      '🙂 Marta': 'marta',
      'Li': '',
      '': '',
    };

    casos.forEach((nombre, espera) {
      test('"$nombre" → ${espera.isEmpty ? '(vacía)' : '@$espera'}', () {
        expect(proponArroba(nombre), espera);
      });
    });

    test('NINGUNA propuesta parte una palabra por la mitad', () {
      // La regla de la que salió todo esto. Se comprueba sobre todos los casos
      // de arriba: cada trozo de la propuesta tiene que ser una palabra ENTERA
      // del nombre, no un pedazo.
      casos.forEach((nombre, _) {
        final p = proponArroba(nombre);
        if (p.isEmpty) return;
        final delNombre = nombre
            .toLowerCase()
            .replaceAll(RegExp(r'[^a-z0-9áàäâãåéèëêíìïîóòöôõøúùüûñç]+'), ' ')
            .split(' ')
            .where((w) => w.isNotEmpty)
            .toList();
        for (final trozo in p.split('.')) {
          final entera = delNombre.any((w) => proponArroba('$w $w').split('.').first == trozo);
          expect(entera, isTrue,
              reason: '"$nombre" → "@$p": el trozo "$trozo" no es una palabra entera');
        }
      });
    });

    test('y SIEMPRE es válida, o vacía', () {
      casos.forEach((nombre, _) {
        final p = proponArroba(nombre);
        if (p.isEmpty) return;
        expect(validaArroba(p), isNull, reason: '"$nombre" → "@$p"');
      });
    });

    test('una propuesta reservada no se ofrece', () {
      // Si alguien se llama «Soporte», el campo NO se rellena con algo que va a
      // dar error al pulsar.
      expect(proponArroba('Soporte'), '');
      expect(proponArroba('Admin'), '');
    });
  });

  group('las alternativas cuando la primera está cogida', () {
    test('son del propio nombre, no números de orden', () {
      final alt = proponArrobas('Marta Ruiz López');
      expect(alt.first, 'marta.ruiz.lopez');
      expect(alt.length, greaterThan(2));
      // Lo que NO puede haber: `marta2`, `marta.ruiz3`…
      for (final a in alt) {
        expect(RegExp(r'\d$').hasMatch(a), isFalse, reason: '"$a" acaba en número');
        expect(validaArroba(a), isNull, reason: '"$a" no es válida');
      }
    });

    test('no se ofrecen dos que sean la MISMA arroba', () {
      // `marta.ruiz` y `marta_ruiz` colapsan en la misma clave de confusión: si
      // una está cogida la otra también, así que ofrecer las dos es ofrecer una.
      final alt = proponArrobas('Marta Ruiz');
      final claves = alt.map(claveArroba).toSet();
      expect(claves.length, alt.length, reason: 'hay alternativas que son la misma: $alt');
    });

    test('con un nombre de una sola palabra no se inventa nada', () {
      // Aquí no hay material para alternativas honestas. Antes que ofrecer
      // `@pau2`, no se ofrece nada: un número pegado detrás no es el
      // identificador de nadie, es un número de orden.
      expect(proponArrobas('Pau'), ['pau']);
    });
  });
}
