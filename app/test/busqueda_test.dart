import 'package:flutter_test/flutter_test.dart';
import 'package:moodi/core/busqueda.dart';
import 'package:moodi/core/busqueda_moodi.dart';
import 'package:moodi/core/estados.dart';
import 'package:moodi/core/mood.dart';

/// El buscador que perdona.
///
/// Estas pruebas son mitad y mitad a propósito: la mitad comprueba que
/// ENCUENTRA lo que la gente escribe mal, y la otra mitad que NO encuentra lo
/// que no tiene nada que ver. La segunda mitad es la importante: un buscador
/// que lo devuelve todo no ha encontrado nada.

/// Un catálogo de juguete, pequeño y a mano, para poder afirmar el orden.
const _moods = <String>[
  'Triste',
  'Tristeza infinita',
  'Con una cerveza',
  'De cañas',
  'Café con leche',
  'Cafetería con vistas',
  'Conocer gente',
  'Conciertos',
  'Fiesta hasta tarde',
  'De cine',
  'Deporte y gimnasio',
  'Relax total',
  'Escuchando música',
  'Trabajando duro',
  'Paseo por la playa',
];

List<String> _busca(String q, {int limite = 0}) => soloItems(
      buscaEn<String>(q, _moods, (m) => [Campo(m)], limite: limite),
    );

void main() {
  group('normalización', () {
    test('quita tildes, mayúsculas y signos', () {
      expect(normaliza('¡Café CON leche!'), 'cafe con leche');
      expect(normaliza('MÚSICA'), 'musica');
      expect(normaliza('  De   Cañas  '), 'de canas');
      expect(normaliza('rock\'n\'roll'), 'rock n roll');
      expect(normaliza('😀'), '');
    });
  });

  group('umbral de erratas por longitud', () {
    test('las palabras cortas no perdonan nada', () {
      expect(umbralErratas(3), 0);
      expect(umbralErratas(5), 1);
      expect(umbralErratas(8), 2);
      expect(umbralErratas(12), 3);
    });

    test('distancia acotada corta antes de tiempo', () {
      expect(distancia('tiste', 'triste', 2), 1);
      expect(distancia('cerveza', 'ceniceros', 1), 2); // = tope+1, no el real
      expect(distancia('gato', 'gato', 0), 0);
    });

    test('distancia al mejor prefijo', () {
      expect(distanciaPrefijo('conc', 'conocer', 1), 1); // "cono"
      expect(distanciaPrefijo('conc', 'conciertos', 1), 0);
      expect(distanciaPrefijo('zzz', 'conocer', 2), 3);
    });
  });

  group('lo que TIENE que encontrar', () {
    test('errata: tiste → Triste, y el más corto manda', () {
      final r = _busca('tiste');
      expect(r, isNotEmpty);
      expect(r.first, 'Triste');
      expect(r, contains('Tristeza infinita'));
    });

    test('sin tildes: cafe → Café con leche', () {
      final r = _busca('cafe');
      expect(r.first, 'Café con leche');
    });

    test('mayúsculas: MUSICA → Escuchando música', () {
      expect(_busca('MUSICA'), contains('Escuchando música'));
    });

    test('trozo: conc → Conciertos y Conocer gente', () {
      final r = _busca('conc');
      expect(r, contains('Conciertos'));
      expect(r, contains('Conocer gente'));
      // "Conciertos" empieza por lo escrito; "Conocer gente" es una errata de
      // prefijo. El literal va delante.
      expect(r.indexOf('Conciertos'), lessThan(r.indexOf('Conocer gente')));
    });

    test('errata larga: cervesa → Con una cerveza', () {
      expect(_busca('cervesa'), contains('Con una cerveza'));
    });

    test('errata: fista → Fiesta hasta tarde', () {
      expect(_busca('fista'), contains('Fiesta hasta tarde'));
    });

    test('sinónimo: birra → cerveza y cañas', () {
      final r = _busca('birra');
      expect(r, contains('Con una cerveza'));
      expect(r, contains('De cañas'));
    });

    test('el sinónimo gana a la errata: birra es cerveza, no "barra"', () {
      const catalogo = ['En la barra', 'Cerveza y charla'];
      final r = soloItems(buscaEn<String>('birra', catalogo, (m) => [Campo(m)]));
      // "barra" está a una letra de "birra" y no tiene nada que ver; que birra
      // es cerveza lo sabe el diccionario. Manda el diccionario.
      expect(r.first, 'Cerveza y charla');
    });

    test('sinónimo: peli → De cine', () {
      expect(_busca('peli'), contains('De cine'));
    });

    test('sinónimo: gym → Deporte y gimnasio', () {
      expect(_busca('gym'), contains('Deporte y gimnasio'));
    });

    test('sinónimo: tranqui → Relax total', () {
      expect(_busca('tranqui'), contains('Relax total'));
    });

    test('sinónimo: curro → Trabajando duro', () {
      expect(_busca('curro'), contains('Trabajando duro'));
    });

    test('sinónimo en otro idioma: beach → playa, work → trabajando', () {
      expect(_busca('beach'), contains('Paseo por la playa'));
      expect(_busca('work'), contains('Trabajando duro'));
    });

    test('varias palabras: cafe leche', () {
      expect(_busca('cafe leche'), contains('Café con leche'));
    });
  });

  group('lo que NO debe encontrar', () {
    test('una palabra que no existe no devuelve nada', () {
      expect(_busca('xilofono'), isEmpty);
      expect(_busca('zzzzzz'), isEmpty);
    });

    test('tres letras no admiten erratas: sol no es sal ni gol', () {
      // Ninguno de los moods contiene "sol"; con umbral 0 nada se le parece.
      expect(_busca('sol'), isEmpty);
    });

    test('las dos palabras tienen que encontrar algo (Y, no O)', () {
      // "cafe" sí está; "helicoptero" no. Juntas, nada.
      expect(_busca('cafe helicoptero'), isEmpty);
    });

    test('birra no arrastra el resto del catálogo', () {
      final r = _busca('birra');
      expect(r, isNot(contains('De cine')));
      expect(r, isNot(contains('Relax total')));
      expect(r.length, lessThan(4));
    });

    test('la errata de prefijo NO vale por el medio de la palabra', () {
      // "tiste" contiene "iste", que está dentro de "denTISTA" y de
      // "turISTEando". Encontrar por el medio Y perdonando erratas devuelve
      // cualquier cosa, así que sólo se perdona por el principio.
      const catalogo = ['En el dentista', 'Turisteando de día', 'Triste'];
      final r = soloItems(buscaEn<String>('tiste', catalogo, (m) => [Campo(m)]));
      expect(r, ['Triste']);
    });

    test('una errata de más ya es otra palabra', () {
      // "tisd" contra "triste": a dos de cualquier prefijo suyo, y la consulta
      // tiene 4 letras (tope 1). "trst" SÍ valdría —está a una del prefijo
      // "trist"—, que es justo la diferencia entre perdonar y adivinar.
      expect(_busca('tisd'), isEmpty);
      expect(_busca('trst'), contains('Triste'));
    });
  });

  group('orden por relevancia', () {
    test('exacto > empieza > contiene > errata > sinónimo', () {
      const catalogo = ['Con leche', 'Cafetería', 'Café', 'Un cafelito frío', 'De cañas'];
      final r = soloItems(buscaEn<String>('cafe', catalogo, (m) => [Campo(m)]));
      expect(r.first, 'Café'); // exacto
      expect(r[1], 'Cafetería'); // empieza por
      expect(r, contains('Un cafelito frío'));
      expect(r, isNot(contains('Con leche')));
    });

    test('el peso del campo decide: nombre pesa más que biografía', () {
      final r = buscaEn<String>(
        'marta',
        const ['A', 'B'],
        (x) => x == 'A'
            ? [const Campo('Marta', peso: 1.0), const Campo('me gusta el cine')]
            : [const Campo('Luis', peso: 1.0), const Campo('mi amiga Marta', peso: 0.6)],
      );
      expect(r.first.item, 'A');
      expect(r.first.puntos, greaterThan(r[1].puntos));
    });

    test('el límite recorta por arriba, no por el principio de la lista', () {
      final r = _busca('cafe', limite: 1);
      expect(r, ['Café con leche']);
    });
  });

  group('diccionario de sinónimos', () {
    test('es bidireccional', () {
      expect(sinonimosDe('birra'), contains('cerveza'));
      expect(sinonimosDe('cerveza'), contains('birra'));
      expect(sinonimosDe('CERVEZA'), contains('birra')); // se normaliza solo
    });

    test('una palabra puede estar en dos grupos', () {
      expect(sinonimosDe('vermut'), contains('vino'));
      expect(sinonimosDe('vermut'), contains('tapas'));
    });

    test('tiene cuerpo suficiente para empezar', () {
      expect(kSinonimos.length, greaterThanOrEqualTo(40));
      expect(terminosSinonimos, greaterThanOrEqualTo(400));
    });

    test('lo que no está en el diccionario no inventa', () {
      expect(sinonimosDe('helicoptero'), isEmpty);
    });
  });

  group('sobre el catálogo real de moods', () {
    late IndiceBusqueda<Estado> indice;
    setUpAll(() {
      indice = IndiceBusqueda<Estado>(estados, (e) => [Campo(e.texto)]);
    });

    test('el índice cubre el catálogo entero', () {
      expect(indice.longitud, estados.length);
      expect(indice.longitud, greaterThan(1000));
    });

    test('consulta vacía = catálogo entero, como antes', () {
      expect(indice.busca('').length, estados.length);
    });

    test('consierto encuentra los conciertos', () {
      final r = indice.busca('consierto', limite: 10);
      expect(r, isNotEmpty);
      expect(
        r.any((x) => normaliza(x.item.texto).contains('concierto')),
        isTrue,
      );
    });

    test('musika encuentra la música', () {
      final r = indice.busca('musika', limite: 10);
      expect(r.any((x) => normaliza(x.item.texto).contains('musica')), isTrue);
    });

    test('peli encuentra planes de cine aunque no pongan "peli"', () {
      final r = indice.busca('peli', limite: 20);
      expect(r, isNotEmpty);
      expect(
        r.any((x) {
          final t = normaliza(x.item.texto);
          return t.contains('cine') || t.contains('peli') || t.contains('serie');
        }),
        isTrue,
      );
    });

    test('birra encuentra moods de cerveza sin que se le cuele el resto', () {
      final r = indice.busca('birra', limite: 20);
      expect(r, isNotEmpty);
      final n = r.map((x) => normaliza(x.item.texto));
      expect(n.any((t) => t.contains('cerveza') || t.contains('canas')), isTrue);
    });

    test('una consulta absurda no devuelve nada del catálogo real', () {
      expect(indice.busca('qwrtzplf'), isEmpty);
    });

    test('buscar sobre miles no tarda: 20 consultas por debajo de 2 s', () {
      final reloj = Stopwatch()..start();
      for (final q in ['tiste', 'cafe', 'birra', 'conc', 'musica', 'peli',
                       'gym', 'tranqui', 'fista', 'playa']) {
        indice.busca(q);
        indice.busca(q.substring(0, q.length - 1));
      }
      reloj.stop();
      // Referencia medida en el servidor de pruebas: ~5,5 ms por consulta sobre los 1.439
      // moods, sinónimos incluidos. El listón está muy por encima para que la
      // prueba avise de un desastre y no del humor de la máquina.
      expect(reloj.elapsedMilliseconds, lessThan(1000),
          reason: 'tardó ${reloj.elapsedMilliseconds} ms');
    });

    test('la versión asíncrona da el mismo resultado', () async {
      final sinc = indice.busca('cafe', limite: 5);
      final asinc = await indice.buscaAsync('cafe', limite: 5);
      expect(asinc.map((x) => x.item.texto), sinc.map((x) => x.item.texto));
    });

    test('una búsqueda cancelada a media faena no devuelve nada', () async {
      final r = await indice.buscaAsync('cafe', cancelado: () => true, lote: 10);
      expect(r, isEmpty);
    });
  });

  group('enchufes de moodi (busqueda_moodi.dart)', () {
    test('buscaMoods respeta el contrato de buscarEstados', () {
      // Consulta vacía: el catálogo entero, en su orden.
      expect(buscaMoods('').length, estados.length);
      expect(buscaMoods('').first.texto, estados.first.texto);
    });

    test('buscaMoods filtra por mood sin perder la relevancia', () {
      final soloFiesta = buscaMoods('concierto', mood: Mood.fiesta);
      expect(soloFiesta, isNotEmpty);
      expect(soloFiesta.every((e) => e.mood == Mood.fiesta), isTrue);
      // Y encuentra más si no se acota.
      expect(buscaMoods('concierto').length,
          greaterThanOrEqualTo(soloFiesta.length));
    });

    test('las DOS rutas perdonan la errata, y encuentran lo mismo', () {
      // Este test decía `expect(buscarEstados('consierto'), isEmpty)`, o sea
      // "el de antes no llegaba". Ya no es verdad, y no debe serlo: al enchufar
      // el motor compartido en `estados.dart`, `buscarEstados` dejó de ser un
      // `contains` sobre claves normalizadas y pasó por el mismo índice. Que
      // una ruta encontrara los conciertos y la otra no era justo el fallo que
      // había que quitar, así que lo que vigila el test ahora es lo contrario:
      // que las dos lleguen, y al MISMO sitio.
      final porElEnchufe = buscaMoods('consierto');
      final directo = buscarEstados('consierto');
      expect(porElEnchufe, isNotEmpty);
      expect(directo, isNotEmpty);
      expect(directo.map((e) => e.texto).toList(),
          porElEnchufe.map((e) => e.texto).toList());
    });

    test('los campos de una persona van pesados: el nombre manda', () {
      final c = camposDePersona(
        nombre: 'Marta',
        estadoTexto: 'De cañas',
        ciudad: 'Girona',
        bio: 'me encanta el cine',
      );
      expect(c.first.texto, 'Marta');
      expect(c.first.peso, 1.0);
      expect(c.last.peso, lessThan(c.first.peso));
      // Los campos vacíos ni aparecen: buscar contra "" es puro gasto.
      expect(camposDePersona(nombre: 'Luis').length, 1);
    });

    test('una persona se encuentra por su mood de hoy, no sólo por el nombre',
        () {
      // Sin tocar NearbyUser: se prueba el criterio, que es lo que decide.
      final r = buscaEn<String>(
        'birra',
        const ['Marta', 'Luis'],
        (n) => camposDePersona(
          nombre: n,
          estadoTexto: n == 'Marta' ? 'Con una cerveza' : 'Estudiando',
        ),
      );
      expect(r, isNotEmpty);
      expect(r.first.item, 'Marta');
      expect(r.length, 1);
    });
  });
}
