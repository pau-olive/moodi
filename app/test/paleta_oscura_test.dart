import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moodi/core/color_perfil.dart';
import 'package:moodi/core/mood.dart';
import 'package:moodi/core/paleta.dart';
import 'package:moodi/core/tokens.dart';

/// **La piel oscura, medida — no mirada.**
///
/// El modo oscuro es el sitio donde "se ve bien" engaña más: en una pantalla
/// buena y a oscuras casi todo parece legible, y luego con sol en la calle no
/// se lee la mitad. Así que las cifras se comprueban aquí, una a una, igual
/// que `color_perfil_test.dart` comprueba los diez colores personales.
///
/// Los umbrales son los de la WCAG 2.x: **4,5:1** para texto normal, **3:1**
/// para texto grande y para lo que sólo hay que distinguir (un borde, un
/// icono). Lo que no llega a 3 no puede llevar información.
void main() {
  const p = Paleta.oscura;

  /// Todas las superficies sobre las que se pinta texto en oscuro.
  const superficies = <String, Color>{
    'fondo': T.oFondo,
    'superficie': T.oSuperficie,
    'superficieAlta': T.oSuperficieAlta,
    'relleno': T.oRelleno,
    'rellenoAlto': T.oRellenoAlto,
  };

  group('texto sobre superficie', () {
    test('la tinta principal pasa 4,5:1 en las cinco superficies', () {
      superficies.forEach((nombre, s) {
        final r = contraste(p.tinta, s);
        expect(r, greaterThanOrEqualTo(4.5),
            reason: 'tinta sobre $nombre da ${r.toStringAsFixed(2)}:1');
      });
    });

    test('la tinta secundaria pasa 4,5:1 en las cinco superficies', () {
      superficies.forEach((nombre, s) {
        final r = contraste(p.tintaSuave, s);
        expect(r, greaterThanOrEqualTo(4.5),
            reason: 'tintaSuave sobre $nombre da ${r.toStringAsFixed(2)}:1');
      });
    });

    /// `tintaTenue` **no es texto** y esta prueba está para que no lo sea por
    /// descuido: si alguien la sube hasta que "ya pasa", habrá dos tintas
    /// legibles y ninguna que sirva para apagar algo.
    test('la tinta tenue se ve (3:1) pero NO llega a texto (4,5:1)', () {
      final r = contraste(p.tintaTenue, p.fondo);
      expect(r, greaterThanOrEqualTo(3.0));
      expect(r, lessThan(4.5));
    });
  });

  group('marca', () {
    test('el rosa de TEXTO se lee sobre fondo y sobre tarjeta', () {
      expect(contraste(p.accionTexto, p.fondo), greaterThanOrEqualTo(4.5));
      expect(contraste(p.accionTexto, p.superficie), greaterThanOrEqualTo(4.5));
    });

    /// El relleno rosa se queda en el de siempre a propósito: el blanco encima
    /// da lo mismo en las dos pieles. Si alguien lo aclara "para que luzca",
    /// esto se pone rojo.
    test('el relleno de acción no se aclara: mismo contraste que en claro', () {
      expect(p.accion, T.pink);
      expect(contraste(p.sobreAccion, p.accion),
          closeTo(contraste(Paleta.clara.sobreAccion, Paleta.clara.accion), 0.001));
    });

    test('cada contenedor tenue se lee con su color de encima', () {
      expect(contraste(p.sobreAccionSuave, p.accionSuave), greaterThanOrEqualTo(4.5));
      expect(contraste(p.sobreLilaSuave, p.lilaSuave), greaterThanOrEqualTo(4.5));
      expect(contraste(p.sobreAmbarSuave, p.ambarSuave), greaterThanOrEqualTo(4.5));
    });

    test('el rojo de error se lee sobre fondo y sobre tarjeta', () {
      expect(contraste(p.peligro, p.fondo), greaterThanOrEqualTo(4.5));
      expect(contraste(p.peligro, p.superficie), greaterThanOrEqualTo(4.5));
    });

    /// En oscuro el toast NO puede ser el mismo negro que en claro o
    /// desaparece contra la app.
    test('el toast se despega de la app y su texto se lee', () {
      expect(contraste(p.toastTinta, p.toastFondo), greaterThanOrEqualTo(4.5));
      expect(contraste(p.toastFondo, p.fondo), greaterThanOrEqualTo(3.0));
    });
  });

  group('moods recalibrados', () {
    // La extensión resuelve por `BuildContext`; aquí se comprueban los tonos
    // detrás de ella, que es lo que importa y no depende de pintar nada.
    const solidOscuro = <Mood, Color>{
      Mood.conocerGente: Color(0xFFFF5C93),
      Mood.fiesta: Color(0xFF9C82FF),
      Mood.buenRollo: Color(0xFFD9A93F),
      Mood.after: Color(0xFFFF9457),
      Mood.relax: Color(0xFF6FB4FF),
      Mood.noMolestar: Color(0xFF9AA0A6),
    };
    const onOscuro = <Mood, Color>{
      Mood.conocerGente: Color(0xFFFFB3CC),
      Mood.fiesta: Color(0xFFC9B9FF),
      Mood.buenRollo: Color(0xFFF2CF83),
      Mood.after: Color(0xFFFFC49B),
      Mood.relax: Color(0xFFA9D2FF),
      Mood.noMolestar: Color(0xFFC2C7CD),
    };

    test('los seis están en la tabla oscura', () {
      for (final m in Mood.values) {
        expect(solidOscuro.containsKey(m), isTrue, reason: '${m.key} sin tono oscuro');
        expect(onOscuro.containsKey(m), isTrue, reason: '${m.key} sin tinta oscura');
      }
    });

    test('el aro y el borde de cada mood se ven sobre la app oscura', () {
      solidOscuro.forEach((m, c) {
        expect(contraste(c, T.oFondo), greaterThanOrEqualTo(3.0),
            reason: '${m.key} da ${contraste(c, T.oFondo).toStringAsFixed(2)}:1 sobre el fondo');
        expect(contraste(c, T.oSuperficie), greaterThanOrEqualTo(3.0),
            reason: '${m.key} da ${contraste(c, T.oSuperficie).toStringAsFixed(2)}:1 sobre la tarjeta');
      });
    });

    /// **La razón de que esto no sea una inversión.** Un amarillo que va bien
    /// sobre blanco se come la pantalla sobre negro: el ámbar de Buen rollo
    /// tiene luminancia 0,535 en claro. Aquí se pone el techo.
    test('ningún mood deslumbra: luminancia por debajo de 0,50', () {
      solidOscuro.forEach((m, c) {
        final l = 0.2126 * _canal(c.r) + 0.7152 * _canal(c.g) + 0.0722 * _canal(c.b);
        expect(l, lessThan(0.50),
            reason: '${m.key} tiene luminancia ${l.toStringAsFixed(3)} y quema');
      });
    });

    test('sobre el mood relleno va tinta oscura, y se lee', () {
      solidOscuro.forEach((m, c) {
        expect(contraste(T.oFondo, c), greaterThanOrEqualTo(4.5),
            reason: '${m.key}: la tinta sobre el chip encendido da '
                '${contraste(T.oFondo, c).toStringAsFixed(2)}:1');
      });
    });

    test('el chip pequeño se distingue de la tarjeta y su texto se lee', () {
      for (final m in Mood.values) {
        final soft = Color.lerp(T.oRelleno, m.solid, 0.22)!;
        expect(contraste(soft, T.oSuperficie), greaterThanOrEqualTo(1.35),
            reason: '${m.key}: el chip se funde con la tarjeta');
        expect(contraste(onOscuro[m]!, soft), greaterThanOrEqualTo(4.5),
            reason: '${m.key}: el texto del chip no se lee');
      }
    });
  });

  group('color personal en oscuro', () {
    /// Lo que NO cambia: el texto blanco encima de la cabecera. Se lee contra
    /// la cabecera, no contra la página, así que los diez siguen pasando.
    test('los diez siguen pasando 4,5:1 con el blanco encima', () {
      for (final c in ColorPerfil.values) {
        final b = colorPerfilOscuro(c.color);
        expect(contraste(b, T.white), greaterThanOrEqualTo(4.5),
            reason: '${c.clave} en oscuro da ${contraste(b, T.white).toStringAsFixed(2)}:1');
        // El extremo claro se comprueba en su propia prueba, más abajo:
        // se calcula, no se da por hecho que aguanta un +10 %.
      }
    });

    /// Lo que SÍ cambia, y es el motivo de `colorPerfilOscuro`: `grafito` daba
    /// 1,47:1 contra la página y la cabecera dejaba de existir.
    test('la cabecera se despega de la página oscura', () {
      for (final c in ColorPerfil.values) {
        final b = colorPerfilOscuro(c.color);
        final r = contraste(b, T.oFondo);
        expect(r, greaterThanOrEqualTo(2.5),
            reason: '${c.clave} da ${r.toStringAsFixed(2)}:1 contra el fondo y se funde');
      }
    });

    /// **Sólo se toca lo que se fundía.** Antes esto listaba los dos nombres a
    /// mano (`ciruela`, `grafito`) y el 21-ago-2026 entraron seis colores
    /// nuevos en la paleta: la prueba se puso roja sin que nada estuviera mal.
    /// Una prueba que caduca cada vez que crece una lista no protege nada,
    /// así que ahora comprueba la REGLA: se levanta el que no se separaba del
    /// fondo, y sólo ése.
    test('sólo se levanta el color que se fundía con el fondo', () {
      for (final c in ColorPerfil.values) {
        final movido = colorPerfilOscuro(c.color) != c.color;
        final seFundia = contraste(c.color, T.oFondo) < 2.6;
        expect(movido, seFundia,
            reason: movido
                ? '${c.clave} se ha levantado y no hacía falta '
                    '(${contraste(c.color, T.oFondo).toStringAsFixed(2)}:1 contra el fondo)'
                : '${c.clave} se funde con el fondo '
                    '(${contraste(c.color, T.oFondo).toStringAsFixed(2)}:1) y no se ha levantado');
      }
    });

    /// El extremo claro del degradado es el que menos margen tiene, y es
    /// **calculado**: si un color nuevo no aguanta el +10 %, se aclara menos.
    test('el degradado se aclara sólo lo que el blanco aguante', () {
      for (final c in ColorPerfil.values) {
        final b = colorPerfilOscuro(c.color);
        var claro = b;
        for (var t = 0.10; t >= 0.0; t -= 0.02) {
          claro = Color.lerp(b, T.white, t)!;
          if (contraste(claro, T.white) >= 4.5) break;
        }
        expect(contraste(claro, T.white), greaterThanOrEqualTo(4.5),
            reason: '${c.clave}: ni sin aclarar llega a 4,5:1');
      }
    });
  });

  group('la piel clara no se ha movido', () {
    /// El encargo era añadir una piel, no retocar la que hay. Si alguien
    /// cambia un token del claro creyendo que arregla el oscuro, esto avisa.
    test('la paleta clara sigue siendo la de tokens.dart', () {
      const c = Paleta.clara;
      expect(c.fondo, T.white);
      expect(c.tinta, T.ink);
      expect(c.tintaSuave, T.gray500);
      expect(c.tintaTenue, T.gray400);
      expect(c.accion, T.pink);
      expect(c.toastFondo, T.ink);
      expect(c.oscuro, isFalse);
    });
  });
}

double _canal(double v) =>
    v <= 0.03928 ? v / 12.92 : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
