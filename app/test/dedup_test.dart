// Las piezas que se sacaron a `core/` el 21-ago-2026 al juntar duplicados.
//
// Estas pruebas no están aquí para comprobar que las funciones "van": son tres
// líneas cada una y se ven de un vistazo. Están para que la próxima copia no
// pueda volver a divergir en silencio, que es lo que había pasado: la misma
// regla escrita en dos pantallas, arreglada en una y no en la otra, y la app
// comportándose distinto según por dónde entraras.

import 'package:flutter_test/flutter_test.dart';
import 'package:moodi/core/busqueda.dart' show sinTildes;
import 'package:moodi/core/fechas.dart';
import 'package:moodi/core/models.dart';
import 'package:moodi/core/portada_destacado.dart';
import 'package:moodi/l10n/app_localizations_es.dart';

void main() {
  final t = AppLocalizationsEs();

  group('haceTexto · UNA escala para toda la app', () {
    DateTime atras(Duration d) => DateTime.now().subtract(d);

    test('minutos, horas, días y semanas', () {
      expect(haceTexto(t, atras(const Duration(seconds: 20))), t.agoNow);
      expect(haceTexto(t, atras(const Duration(minutes: 5))), t.agoMinutes(5));
      expect(haceTexto(t, atras(const Duration(hours: 3))), t.agoHours(3));
      expect(haceTexto(t, atras(const Duration(days: 2))), t.agoDays(2));
    });

    test('a las tres semanas NO dice "hace 504 h"', () {
      // Era el fallo de la copia de `historia.dart`, que se paraba en horas.
      final s = haceTexto(t, atras(const Duration(days: 21)));
      expect(s, t.agoDays(21));
      expect(s.contains('504'), isFalse);
    });

    test('el salto a semanas entra AL MES, no a la semana', () {
      // La copia de `home.dart` saltaba al séptimo día: lo de hace diez días
      // salía como "hace 1 sem" en Avisos y como "hace 10 d" en Descubre.
      expect(haceTexto(t, atras(const Duration(days: 10))), t.agoDays(10));
      expect(haceTexto(t, atras(const Duration(days: 40))), t.agoWeeks(5));
    });
  });

  group('hhmm · los dos dígitos siempre', () {
    test('rellena con cero a la izquierda', () {
      expect(hhmm(DateTime(2026, 8, 21, 9, 5)), '09:05');
      expect(hhmm(DateTime(2026, 8, 21, 14, 16)), '14:16');
      expect(hhmm(DateTime(2026, 8, 21, 0, 0)), '00:00');
    });
  });

  group('días y meses · del ARB y sin salirse del índice', () {
    test('lunes es el 1 y domingo el 7', () {
      expect(diaSemana(t, DateTime.monday), t.weekdayMonday);
      expect(diaSemana(t, DateTime.sunday), t.weekdaySunday);
    });

    test('enero es el 1 y diciembre el 12', () {
      expect(mesDelAno(t, 1), t.monthJanuary);
      expect(mesDelAno(t, 12), t.monthDecember);
    });

    test('un índice imposible no revienta, se queda en el borde', () {
      expect(diaSemana(t, 99), t.weekdaySunday);
      expect(mesDelAno(t, 0), t.monthJanuary);
    });
  });

  group('sinTildes · el mismo normalizador para el mapa y las pegatinas', () {
    test('quita tildes y baja a minúsculas', () {
      expect(sinTildes('Mónica'), 'monica');
      expect(sinTildes('ÁNGEL'), 'angel');
      expect(sinTildes('corazón'), 'corazon');
    });

    test('CONSERVA los signos (por eso no vale `normaliza`)', () {
      // `normaliza` los convierte en espacio, que está bien para buscar por
      // palabras y mal para un `contains` sobre un nombre.
      expect(sinTildes("O'Brien-García"), "o'brien-garcia");
    });

    test('la tabla larga también, que era lo que le faltaba al mapa', () {
      expect(sinTildes('Ýolanda'), 'yolanda');
      expect(sinTildes('Åsa'), 'asa');
    });
  });

  group('portadaDe · la regla que el visor tenía a medias', () {
    Destacado d({String? portadaUrl, String? portadaFotoUrl, String? portadaFotoId, List<String> fotoIds = const []}) =>
        Destacado(
          id: 'x',
          userId: 'u1',
          nombre: 'Verano',
          fotoIds: fotoIds,
          portadaUrl: portadaUrl,
          portadaFotoUrl: portadaFotoUrl,
          portadaFotoId: portadaFotoId,
        );

    test('manda la portada compuesta', () {
      expect(portadaDe(d(portadaUrl: 'compuesta', portadaFotoUrl: 'otra'), const {}), 'compuesta');
    });

    test('sin compuesta, la URL que lleva dentro el destacado', () {
      // ESTE es el paso que la copia del visor no tenía: con la foto todavía
      // sin llegar por el stream, el perfil pintaba la portada y el visor
      // pintaba la primera del grupo.
      expect(portadaDe(d(portadaFotoUrl: 'guardada', portadaFotoId: 'f1', fotoIds: const ['f9']), const {}), 'guardada');
    });

    test('y si no, la foto elegida y luego la primera que siga existiendo', () {
      final porId = {'f1': Foto(id: 'f1', userId: 'u1', url: 'uno', path: 'p1', kind: FotoKind.historia), 'f9': Foto(id: 'f9', userId: 'u1', url: 'nueve', path: 'p9', kind: FotoKind.historia)};
      expect(portadaDe(d(portadaFotoId: 'f1', fotoIds: const ['f9']), porId), 'uno');
      expect(portadaDe(d(fotoIds: const ['f9']), porId), 'nueve');
      expect(portadaDe(d(fotoIds: const ['borrada']), porId), isNull);
    });
  });
}
