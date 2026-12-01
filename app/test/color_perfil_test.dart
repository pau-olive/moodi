import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moodi/core/color_perfil.dart';
import 'package:moodi/core/tokens.dart';

/// La paleta del color personal, comprobada UNO A UNO.
///
/// El encargo era explícito: "todos los colores de la paleta tienen que dar
/// contraste suficiente con el texto blanco de encima. Compruébalo con todos,
/// no con dos". Esto es ese "con todos": si alguien añade un color que no
/// llega, esta prueba se pone roja antes de que llegue a nadie.
void main() {
  test('todos los colores de la paleta se leen con texto blanco encima', () {
    for (final c in ColorPerfil.values) {
      final r = contraste(c.color, T.white);
      expect(r, greaterThanOrEqualTo(4.5),
          reason: '${c.clave} da ${r.toStringAsFixed(2)}:1 contra el blanco, '
              'y hace falta 4,5:1 para texto normal');
    }
  });

  test('el degradado no aclara tanto como para perder el contraste', () {
    // La cabecera no pinta el color plano: pinta un degradado con un extremo
    // MÁS CLARO. Ese extremo es el peor caso para el texto blanco, así que es
    // el que hay que medir — no el color de la paleta.
    for (final c in ColorPerfil.values) {
      final g = degradadoPerfil(c.color) as LinearGradient;
      final claro = g.colors.first;
      final r = contraste(claro, T.white);
      expect(r, greaterThanOrEqualTo(4.5),
          reason: 'el extremo claro de ${c.clave} da ${r.toStringAsFixed(2)}:1');
    }
  });

  test('una clave desconocida cae a un color, nunca a nada', () {
    // Sin uid que mirar no hay nada de donde derivar: el de último recurso.
    expect(ColorPerfil.desde(null), ColorPerfil.porDefecto);
    expect(ColorPerfil.desde('inventado'), ColorPerfil.porDefecto);
    expect(ColorPerfil.desde('azul'), ColorPerfil.azul);
  });

  // ── EL COLOR DERIVADO DEL UID ────────────────────────────────────────────
  //
  // El fallo que arregla: `colorPerfil` sólo lo escribe el alta, las siembras
  // se lo saltan, y con un por-defecto constante las ~140 fichas del emulador
  // salían TODAS del mismo violeta. Parecía roto y no lo estaba.

  test('quien SÍ eligió color manda: el uid no le pisa la elección', () {
    for (final c in ColorPerfil.values) {
      expect(ColorPerfil.desde(c.clave, uid: 'cualquier-uid-de-otro-color'), c,
          reason: 'la clave guardada (${c.clave}) tiene que ganar siempre');
    }
  });

  test('sin clave guardada, el color sale del uid', () {
    expect(ColorPerfil.desde(null, uid: 'demo_pau'),
        ColorPerfil.porUid('demo_pau'));
    expect(ColorPerfil.desde('basura', uid: 'demo_nour'),
        ColorPerfil.porUid('demo_nour'));
  });

  test('el mismo uid da SIEMPRE el mismo color', () {
    // Es identidad: no puede cambiar entre dos aperturas de la app, ni entre
    // el navegador y esta prueba. Por eso el hash se escribe a mano y no se
    // usa `hashCode`, que Dart no garantiza entre versiones ni plataformas.
    for (final uid in ['demo_nour', 'demo_leo', 'abc', 'x', '0123456789']) {
      final a = ColorPerfil.porUid(uid);
      for (var i = 0; i < 5; i++) {
        expect(ColorPerfil.porUid(uid), a, reason: uid);
      }
    }
  });

  test('uids distintos no caen todos en el mismo color', () {
    // Lo que se está comprobando de verdad: que la pantalla deje de ser toda
    // morada. Con 100 uids con pinta de los de verdad tienen que salir los
    // diez colores, no uno.
    final vistos = <ColorPerfil>{};
    for (var i = 0; i < 100; i++) {
      vistos.add(ColorPerfil.porUid('demo_persona_$i'));
    }
    expect(vistos.length, ColorPerfil.values.length,
        reason: 'con 100 fichas tendrían que salir los ${ColorPerfil.values.length} colores');
  });

  test('sin uid no revienta: cae al de último recurso', () {
    expect(ColorPerfil.porUid(''), ColorPerfil.porDefecto);
  });
}
