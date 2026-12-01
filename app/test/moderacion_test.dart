// El filtro de palabras, comprobado con la lista de lo que SÍ tiene que
// bloquear y —lo que de verdad importa— con la de lo que NO.
//
// La otra mitad, que es la que manda —que el SERVIDOR retira un mood prohibido
// aunque se escriba sin pasar por ninguna pantalla— no se puede comprobar aquí:
// hace falta Firestore de verdad. Eso está en `qa/moderacion-servidor.mjs`.

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:moodi/core/moderacion.dart';
import 'package:moodi/core/moderacion_listas.dart';

bool _bloqueado(String t) => !revisaTexto(t).publicable;

void main() {
  group('bloquea lo que tiene que bloquear', () {
    test('la palabra tal cual, en los cinco idiomas', () {
      for (final t in [
        'puta', 'gilipollas', 'cabrón', 'mierda', 'coño', 'subnormal', // es
        'collons', 'gilipolles', 'merda', // ca
        'fuck', 'shit', 'bitch', 'cunt', 'asshole', // en
        'merde', 'putain', 'salope', 'connard', // fr
        'cazzo', 'stronzo', 'puttana', 'vaffanculo', // it
      ]) {
        expect(_bloqueado(t), isTrue, reason: t);
      }
    });

    test('los disfraces: mayúsculas, tildes, números y símbolos', () {
      for (final t in ['PUTA', 'PuTa', 'pütá', 'pu7a', 'put@', 'p0lla', 'sh1t', r'$hit', 'm13rda', 'n1gger']) {
        expect(_bloqueado(t), isTrue, reason: t);
      }
    });

    test('las letras estiradas', () {
      for (final t in ['putaaaa', 'ppppputa', 'mieeerda', 'fuuuck', 'shiiit', 'jodeeer']) {
        expect(_bloqueado(t), isTrue, reason: t);
      }
    });

    test('separado a mano: espacios, puntos y guiones', () {
      for (final t in ['p u t a', 'p.u.t.a', 'p-u-t-a', 'p*u*t*a', 'mier da', 'hijo de puta', 'h i j o d e p u t a']) {
        expect(_bloqueado(t), isTrue, reason: t);
      }
    });

    test('dentro de una frase, no sólo solo', () {
      for (final t in ['hoy estoy de mierda', 'vete a la mierda ya', 'eres un gilipollas', 'que le den, fuck it']) {
        expect(_bloqueado(t), isTrue, reason: t);
      }
    });

    test('el plural sale gratis: no está en la lista y cae igual', () {
      for (final t in ['putas', 'cabrones', 'coños', 'bitches']) {
        expect(_bloqueado(t), isTrue, reason: t);
      }
    });
  });

  group('lo grave se distingue de un taco', () {
    test('odio, amenazas y menores son nivel grave', () {
      for (final t in [
        'nigger', 'faggot', 'maricón', 'retard', 'frocio', 'pédé',
        'te voy a matar', 'matate', 'ti ammazzo',
        'sexo con niñas', 'porno infantil', 'loli', 'jailbait',
        'heil hitler',
      ]) {
        expect(revisaTexto(t).nivel, NivelModeracion.grave, reason: t);
      }
    });

    test('un taco es bloqueo, no grave', () {
      for (final t in ['mierda', 'joder', 'fuck', 'merda']) {
        expect(revisaTexto(t).nivel, NivelModeracion.bloqueo, reason: t);
      }
    });

    test('el combo hace falta ENTERO: media mitad no basta', () {
      expect(revisaTexto('sexo del bueno').publicable, isTrue);
      expect(revisaTexto('con mis niñas').publicable, isTrue);
      expect(revisaTexto('sexo con niñas').publicable, isFalse);
    });
  });

  group('lo dudoso se deja pasar', () {
    test('regionalismos: se publican, y quedan apuntados', () {
      for (final t in ['concha', 'coger', 'tetas', 'damn']) {
        final r = revisaTexto(t);
        expect(r.nivel, NivelModeracion.dudoso, reason: t);
        expect(r.publicable, isTrue, reason: t);
      }
    });
  });

  // ── LA PRUEBA QUE DE VERDAD IMPORTA ──────────────────────────────────────
  //
  // Un filtro que bloquea de más es peor que no tener filtro: se lleva por
  // delante moods normales, la gente no entiende por qué y la app parece rota.
  // Esta lista es a propósito la más larga del fichero.
  group('NO bloquea lo que no tiene que bloquear', () {
    test('palabras normales que llevan otra dentro (el error clásico)', () {
      for (final t in [
        'disputa', 'una disputa', 'reputación', 'computadora', 'imputado',
        'análisis', 'analista', 'analítica', 'titular', 'especialista',
        'Scunthorpe', 'Penistone', 'Sussex', 'Middlesex',
        'assume', 'class', 'bass', 'therapist', 'shiitake', 'cocktail',
      ]) {
        expect(_bloqueado(t), isFalse, reason: t);
      }
    });

    test('las que se parecen sólo si les quitas la tilde', () {
      for (final t in ['cono', 'conos', 'cono de helado', 'año nuevo', 'años', 'peña del barrio', 'de cañas']) {
        expect(_bloqueado(t), isFalse, reason: t);
      }
    });

    test('palabras que son un insulto en OTRO idioma', () {
      // `con` es un insulto en francés y la preposición más común en
      // castellano. Por eso no está en la lista, y por eso esto se prueba.
      for (final t in ['con ganas de todo', 'con mi peña', 'sin ganas']) {
        expect(_bloqueado(t), isFalse, reason: t);
      }
    });

    test('palabras sensibles que NO son insultos', () {
      for (final t in [
        'negro sobre blanco', 'moro y cristiano', 'china y limón',
        'pollo asado', 'as de corazones', 'más o menos',
      ]) {
        expect(_bloqueado(t), isFalse, reason: t);
      }
    });

    test('moods de verdad, de los que se escriben a diario', () {
      for (final t in [
        'tomando el sol', 'a tope con todo', 'sin ganas de nada',
        'buscando plan', 'modo cascos', 'ver el atardecer',
        'clase de yoga', 'matar el rato', 'me matan los lunes',
        'haciendo el ganso', 'cita a ciegas', 'chorizo y morcilla',
        'el pique del finde', 'curro y ya', 'empanada mental',
      ]) {
        expect(_bloqueado(t), isFalse, reason: t);
      }
    });

    test('el texto vacío y el que no tiene letras', () {
      for (final t in ['', '   ', '😀', '2026', '...']) {
        expect(_bloqueado(t), isFalse, reason: t);
      }
    });
  });


  // ── EL ATAQUE UNICODE ────────────────────────────────────────────────────
  //
  // Una auditoría del 21-ago-2026 coló términos de nivel `grave` cambiando UNA
  // letra por otra idéntica a la vista. Esto es lo que la cerró.
  group('los disfraces de Unicode', () {
    test('homoglifos: una sola letra cambiada y el término sigue cayendo', () {
      for (final t in ['mаricon', 'mаrісоn', 'маricоn', 'nіgger', 'рuta', 'ρuta', 'fuсk', 'puтa']) {
        expect(_bloqueado(t), isTrue, reason: t);
      }
    });

    test('y el nivel se conserva: un término grave sigue siendo grave', () {
      expect(revisaTexto('mаricon').nivel, NivelModeracion.grave);
      expect(revisaTexto('nіgger').nivel, NivelModeracion.grave);
    });

    test('decoración: ancho completo, matemáticas, círculos, versalitas', () {
      for (final t in ['ｍａｒｉｃｏｎ', 'ｆｕｃｋ', '𝐦𝐚𝐫𝐢𝐜𝐨𝐧', '𝕡𝕦𝕥𝕒', '𝗳𝘂𝗰𝗸', 'ⓟⓤⓣⓐ', '🄿🅄🅃🄰', 'ᴘᴜᴛᴀ', 'ᶠᵘᶜᵏ']) {
        expect(_bloqueado(t), isTrue, reason: t);
      }
    });

    test('la red de lo NO enumerado: mezclar alfabetos en una palabra', () {
      // Ni `ниggеr` ni nada parecido tiene por qué estar en la tabla: lo que
      // salta es la mezcla, y por eso cubre lo que no se ha enumerado.
      final r = revisaTexto('ниggеr');
      expect(r.publicable, isFalse);
      expect(r.nivel == NivelModeracion.sospechoso || r.nivel == NivelModeracion.grave, isTrue);
    });

    test('el disfraz NO se queda sin rastro: nunca es «limpio»', () {
      // Era lo peor del agujero: al quedar limpio tampoco se registraba.
      for (final t in ['mаricon', 'ниggеr', 'ｍａｒｉｃｏｎ']) {
        expect(revisaTexto(t).nivel, isNot(NivelModeracion.limpio), reason: t);
      }
    });

    test('pero escribir en OTRO idioma no es un disfraz', () {
      // Éste es el falso positivo caro del arreglo. Un mood entero en cirílico
      // o en griego es alguien escribiendo, no alguien escondiéndose.
      for (final t in [
        'привет', 'γεια σου', 'مرحبا', '日本語', 'iPhone買った', 'sushi 寿司',
        'שלום hola', '안녕 hola', 'Ω moment', '2026 🇪🇸',
      ]) {
        expect(_bloqueado(t), isFalse, reason: t);
      }
    });
  });

  // ── QUE LAS DOS COPIAS DE LA LISTA DIGAN LO MISMO ────────────────────────
  //
  // El servidor lee el JSON; la app lee la copia generada. Si alguien amplía el
  // JSON y no pasa por `node tools/genera-moderacion.mjs`, la pantalla dejaría
  // escribir algo que el servidor va a retirar después, que es la peor de las
  // experiencias. Se comprueba aquí y no se puede olvidar.
  group('la copia de la app está al día', () {
    test('coincide con firebase/functions/moderacion-listas.json', () {
      final f = File('../firebase/functions/moderacion-listas.json');
      expect(f.existsSync(), isTrue, reason: 'no está el fichero de listas');
      final j = jsonDecode(f.readAsStringSync()) as Map<String, dynamic>;

      Map<String, List<String>> mapa(String clave) => {
            for (final e in (j[clave] as Map<String, dynamic>).entries)
              e.key: (e.value as List).cast<String>(),
          };

      expect(kModBloqueo, mapa('bloqueo'), reason: 'ejecuta node tools/genera-moderacion.mjs');
      expect(kModGrave, mapa('grave'), reason: 'ejecuta node tools/genera-moderacion.mjs');
      expect(kModDudoso, mapa('dudoso'), reason: 'ejecuta node tools/genera-moderacion.mjs');
      expect(kModSeguras, (j['seguras'] as List).cast<String>(),
          reason: 'ejecuta node tools/genera-moderacion.mjs');

      final combos = (j['combos'] as List).cast<Map<String, dynamic>>();
      expect(kModCombos.length, combos.length, reason: 'ejecuta node tools/genera-moderacion.mjs');
      for (var i = 0; i < combos.length; i++) {
        expect(kModCombos[i].id, combos[i]['id']);
        expect(kModCombos[i].nivel, combos[i]['nivel']);
        expect(kModCombos[i].a, (combos[i]['a'] as List).cast<String>());
        expect(kModCombos[i].b, (combos[i]['b'] as List).cast<String>());
      }
    });

    test('ninguna palabra segura está a la vez en una lista de bloqueo', () {
      final prohibidas = <String>{
        for (final m in [kModBloqueo, kModGrave, kModDudoso])
          for (final l in m.values)
            for (final p in l) canonModeracion(p, laxo: false),
      };
      for (final s in kModSeguras) {
        expect(prohibidas.contains(canonModeracion(s, laxo: false)), isFalse,
            reason: '«$s» está en seguras y en una lista de bloqueo a la vez');
      }
    });
  });
}
