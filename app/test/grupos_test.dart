/// Las reglas del nombre de un grupo, probadas.
///
/// Son cuatro condiciones y las cuatro están escritas DOS VECES —aquí en Dart y
/// en `firebase/functions/grupos.js`— porque la pantalla tiene que avisar
/// mientras se escribe y el servidor tiene que decidir. Esta prueba fija lo que
/// se espera de la de Dart; si alguien la cambia sin tocar la de JS, o al revés,
/// lo que se rompe es que la app deje escribir algo que el servidor deniega
/// después, sin explicación.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:moodi/core/grupos.dart';
import 'package:moodi/core/mood.dart';

void main() {
  group('revisaNombreGrupo', () {
    test('un nombre normal pasa', () {
      expect(revisaNombreGrupo('Playa de Badalona'), isNull);
      expect(revisaNombreGrupo('  Los del futbol  '), isNull);
    });

    test('vacio y de una letra, no', () {
      expect(revisaNombreGrupo(''), FalloNombreGrupo.corto);
      expect(revisaNombreGrupo('   '), FalloNombreGrupo.corto);
      expect(revisaNombreGrupo('a'), FalloNombreGrupo.corto);
    });

    test('pasado el tope, no', () {
      expect(revisaNombreGrupo('x' * kGrupoNombreMaxLen), isNull);
      expect(revisaNombreGrupo('x' * (kGrupoNombreMaxLen + 1)),
          FalloNombreGrupo.largo);
    });

    // Lo que se prohibe es el SIGNO, apunte a una arroba que exista o no: «los
    // que odian a @ana» es un ataque dirigido en las dos versiones.
    test('con arroba, nunca', () {
      expect(revisaNombreGrupo('Los que odian a @ana'), FalloNombreGrupo.arroba);
      expect(revisaNombreGrupo('@'), FalloNombreGrupo.corto,
          reason: 'lo corto se mira antes; da igual cual de los dos gane');
      expect(revisaNombreGrupo('grupo @loquesea'), FalloNombreGrupo.arroba);
    });

    test('el filtro de palabras tambien se aplica', () {
      // No se escribe aqui ninguna palabra de la lista: se comprueba que el
      // camino existe usando el mismo motor. Si el filtro dejara de llamarse,
      // esta prueba no lo veria — para eso esta la de `moderacion_test.dart`.
      expect(revisaNombreGrupo('Cafe con leche'), isNull);
    });
  });

  test('moodDeClave cae al neutro y no revienta', () {
    expect(moodDeClave('after'), Mood.after);
    expect(moodDeClave(null), Mood.buenRollo);
    expect(moodDeClave('mood_que_ya_no_existe'), Mood.buenRollo);
  });

  test('manda: el creador siempre, los admins mientras lo sean', () {
    const g = Grupo(
      id: 'g1',
      nombre: 'Los de siempre',
      mood: Mood.relax,
      creador: 'u1',
      admins: ['u2'],
    );
    expect(g.manda('u1'), isTrue);
    expect(g.manda('u2'), isTrue);
    expect(g.manda('u3'), isFalse);
    expect(g.manda(null), isFalse);
    // El creador no es expulsable por nadie: lo sostiene el servidor, pero la
    // pantalla tiene que saber distinguirlo para no ofrecer el boton.
    expect(g.esCreador('u2'), isFalse);
    expect(g.esCreador('u1'), isTrue);
  });
}
