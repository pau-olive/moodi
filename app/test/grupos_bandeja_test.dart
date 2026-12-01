library;

import 'package:flutter_test/flutter_test.dart';
import 'package:moodi/core/grupos.dart';
import 'package:moodi/core/models.dart';
import 'package:moodi/core/mood.dart';
import 'package:moodi/widgets/grupo_fila.dart';

/// El orden de la lista de Chat con grupos y conversaciones MEZCLADOS.
///
/// Es la prueba de lo que pidió el dueño: **«los grupos porque están fijos son
/// un chat más»**. Lo que se fija aquí es que ningún grupo puede colarse por
/// encima de una conversación más reciente, ni siquiera uno recién creado sin
/// mensajes — que era exactamente el caso que le chirriaba (`drtyfugijkopñl`,
/// sin un solo mensaje, por encima de Laura, que había escrito a las 16:44).
Chat _chat(String nombre, DateTime? cuando) => Chat(
      id: 'c_$nombre',
      users: const ['yo', 'otro'],
      otherUid: 'otro_$nombre',
      otherName: nombre,
      lastUpdate: cuando,
    );

Grupo _grupo(String nombre, {DateTime? ultimo, DateTime? creado}) => Grupo(
      id: 'g_$nombre',
      nombre: nombre,
      mood: Mood.after,
      creador: 'yo',
      lastUpdate: ultimo,
      createdAt: creado,
    );

String _nombre(ItemBandeja i) =>
    i is ItemGrupo ? i.grupo.nombre : (i as ItemChat).chat.otherName;

void main() {
  final t = DateTime(2026, 8, 21, 12);
  DateTime h(int hora, [int min = 0]) => DateTime(2026, 8, 21, hora, min);

  group('mezclaBandeja', () {
    test('ordena por hora, sin bloque fijo arriba', () {
      final filas = mezclaBandeja(
        [_chat('Laura', h(16, 44)), _chat('Zoe', h(15, 57)), _chat('Aitana', h(15, 19))],
        [_grupo('Terracitas', ultimo: h(16, 10)), _grupo('Ruta', ultimo: h(9))],
      );
      expect([for (final f in filas) _nombre(f)],
          ['Laura', 'Terracitas', 'Zoe', 'Aitana', 'Ruta']);
    });

    test('un grupo queda INTERCALADO entre personas, no arriba', () {
      final filas = mezclaBandeja(
        [_chat('Laura', h(16, 44)), _chat('Aitana', h(15, 19))],
        [_grupo('Terracitas', ultimo: h(16, 10))],
      );
      // Ni el primero ni el ultimo: en medio, que es donde le toca por hora.
      expect(_nombre(filas[1]), 'Terracitas');
    });

    // EL CASO DEL DUEÑO. Un grupo recien creado y sin un solo mensaje NO puede
    // salir por encima de alguien que acaba de escribir.
    test('un grupo sin mensajes se ordena por cuando se creo', () {
      final filas = mezclaBandeja(
        [_chat('Laura', h(16, 44))],
        [_grupo('drtyfugijkopñl', creado: h(9, 30))],
      );
      expect([for (final f in filas) _nombre(f)], ['Laura', 'drtyfugijkopñl']);
    });

    test('y si se acaba de crear, arriba: es lo ultimo que ha pasado', () {
      final filas = mezclaBandeja(
        [_chat('Laura', h(16, 44))],
        [_grupo('Recien hecho', creado: h(17))],
      );
      expect(_nombre(filas.first), 'Recien hecho');
    });

    test('el ultimo mensaje MANDA sobre la fecha de creacion', () {
      final g = _grupo('Viejo con vida', creado: h(8), ultimo: h(17, 30));
      expect(g.cuando, h(17, 30));
      final filas = mezclaBandeja([_chat('Laura', h(16, 44))], [g]);
      expect(_nombre(filas.first), 'Viejo con vida');
    });

    test('sin ninguna fecha se va al fondo, no arriba', () {
      final filas = mezclaBandeja(
        [_chat('Laura', h(16, 44))],
        [_grupo('Sin fecha')],
      );
      expect(_nombre(filas.last), 'Sin fecha');
    });

    test('la consulta del buscador filtra tambien los grupos', () {
      final filas = mezclaBandeja(
        [_chat('Laura', h(16, 44))],
        [_grupo('Terracitas', ultimo: h(16)), _grupo('Ruta', ultimo: h(15))],
        consulta: 'terracitas',
      );
      final nombres = [for (final f in filas) _nombre(f)];
      expect(nombres.contains('Terracitas'), isTrue);
      expect(nombres.contains('Ruta'), isFalse);
      // Los chats llegan YA filtrados por quien llama: no se tocan aqui.
      expect(nombres.contains('Laura'), isTrue);
    });

    test('lista vacia no revienta', () {
      expect(mezclaBandeja(const [], const []), isEmpty);
    });
  });

  test('Grupo.cuando: el ultimo mensaje, o cuando nacio', () {
    expect(_grupo('a', ultimo: t, creado: h(8)).cuando, t);
    expect(_grupo('b', creado: h(8)).cuando, h(8));
    expect(_grupo('c').cuando, isNull);
  });
}
