/// **El globo: el mundo como esfera, al final de alejar.**
///
/// El encargo del dueño, después de ver el mundo plano: *«al mundo me refiero a
/// la esfera y todo»*.
///
/// ── POR QUÉ NO ES EL MISMO MAPA MÁS PEQUEÑO ─────────────────────────────────
///
/// El mapa de la app se dibuja con **teselas**: cuadraditos de imagen colocados
/// en una rejilla. Una rejilla plana no se puede curvar —cada cuadrado tendría
/// que deformarse por separado y por dentro—, así que un globo hecho de teselas
/// exige otro motor de dibujo. Lo que sí se puede curvar es una **silueta**: un
/// polígono es una lista de puntos, y un punto sí sabe dónde cae en una esfera.
///
/// Así que el globo no pinta el mapa: pinta los continentes, que a esa escala
/// es exactamente lo que se ve de un planeta. Los datos son **Natural Earth**
/// (dominio público) simplificados a `assets/mapa/tierra.json`: **22 KB para el
/// mundo entero**, 51 trozos de tierra y 1.779 puntos.
///
/// ── LA PROYECCIÓN ───────────────────────────────────────────────────────────
///
/// Ortográfica, que es la de mirar una bola desde lejos: cada punto de la
/// esfera se lleva a 3D, se gira, y se aplasta contra la pantalla quedándose con
/// dos de las tres coordenadas. La tercera —la profundidad— no se tira: es la
/// que dice si un punto está en la cara de acá o en la de allá, y con eso se
/// **esconde el hemisferio de atrás**, que es lo que hace que parezca una bola y
/// no un dibujo.
///
/// ── SE GIRA CON EL DEDO ─────────────────────────────────────────────────────
///
/// Arrastrar gira. La latitud se topa en ±85° a propósito: pasado el polo la
/// esfera se da la vuelta y se pierde el norte, literalmente.
library;

import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart' show PointerScrollEvent;
import 'package:flutter/services.dart' show rootBundle;

/// La tierra, cargada UNA vez para toda la vida de la app.
///
/// Es un `Future` guardado y no una carga por cada vez que se abre el globo:
/// son 22 KB, pero volver a leerlos y volver a parsearlos cada vez que alguien
/// aleja el mapa se nota en un móvil viejo, y el resultado es idéntico.
Future<List<List<double>>>? _tierraCargando;

Future<List<List<double>>> cargaTierra() {
  _tierraCargando ??= rootBundle.loadString('assets/mapa/tierra.json').then((s) {
    final crudo = json.decode(s) as List<dynamic>;
    return [
      for (final trozo in crudo)
        _densifica([for (final v in trozo as List<dynamic>) (v as num).toDouble()]),
    ];
  });
  return _tierraCargando!;
}

/// **Trocea los lados largos.** Un continente simplificado tiene lados de
/// decenas de grados —Antartida es casi un anillo de cuatro puntos—, y en una
/// esfera un lado largo es el que se sale por el horizonte con sus dos extremos
/// muy separados: por ahi es por donde el dibujo se rompia.
///
/// Con lados cortos, dos puntos escondidos seguidos caen siempre cerca en el
/// canto, el arco entre ellos es corto de verdad y el relleno no puede darse la
/// vuelta. Es la solucion barata al problema caro: en vez de recortar bien la
/// esfera —que tiene una docena de casos raros—, se le quitan los casos raros
/// al dato.
///
/// 1,5 grados: los 1.779 puntos del fichero se quedan en unos pocos miles, se
/// calcula UNA vez al arrancar y no se vuelve a tocar.
List<double> _densifica(List<double> trozo, {double paso = 1.5}) {
  final out = <double>[];
  for (var i = 0; i + 3 < trozo.length; i += 2) {
    final x0 = trozo[i], y0 = trozo[i + 1];
    final x1 = trozo[i + 2], y1 = trozo[i + 3];
    out..add(x0)..add(y0);
    final d = math.max((x1 - x0).abs(), (y1 - y0).abs());
    final n = (d / paso).ceil();
    for (var k = 1; k < n; k++) {
      out..add(x0 + (x1 - x0) * k / n)..add(y0 + (y1 - y0) * k / n);
    }
  }
  if (trozo.length >= 2) {
    out..add(trozo[trozo.length - 2])..add(trozo[trozo.length - 1]);
  }
  return out;
}

/// El globo, con tu punto encima.
class Globo extends StatefulWidget {
  const Globo({
    super.key,
    required this.centro,
    required this.mar,
    required this.tierra,
    required this.punto,
    this.onZoom,
    this.onAcercar,
  });

  /// Dónde estás, para que el globo arranque mirándote a ti y no al Atlántico.
  final ({double lat, double lng}) centro;

  final Color mar, tierra, punto;

  /// **Volver a TU sitio.** Lo llama un toque sobre el globo: quien da un
  /// toquecito al planeta sin más está pidiendo volver a casa.
  final VoidCallback? onZoom;

  /// **Acercarse a lo que se está mirando** (lat, lng del centro de la bola).
  ///
  /// Es otra cosa que [onZoom] y por eso es otra devolución de llamada. El
  /// dueño: *«cuando me acerco desde la esfera no me deja, sólo la muevo»*.
  /// Giraba el planeta hasta ponerse encima de un sitio, abría los dedos, y o
  /// no pasaba nada o acababa en Barcelona otra vez — que es lo mismo que no
  /// dejarle acercarse.
  ///
  /// Un pellizco (o un toque doble) sobre el planeta es *acércame AQUÍ*, y
  /// «aquí» es el punto que se tiene delante, no el de casa. Si no se le pasa
  /// nadie, se cae en [onZoom] y se comporta como antes.
  final void Function(double lat, double lng)? onAcercar;

  @override
  State<Globo> createState() => _GloboState();
}

class _GloboState extends State<Globo> {
  late double _lon = widget.centro.lng;
  late double _lat = widget.centro.lat;

  /// Para no salir del globo dos veces con el mismo pellizco: en cuanto se
  /// dispara, el resto del gesto se ignora.
  bool _saliendo = false;
  List<List<double>>? _tierra;

  @override
  void initState() {
    super.initState();
    cargaTierra().then((t) {
      if (mounted) setState(() => _tierra = t);
    });
  }

  /// Recibe el desplazamiento pelado y no un `DragUpdateDetails`, porque quien
  /// llama ya no es un reconocedor de arrastre sino el de escala: ver el
  /// `onScaleUpdate` de [build].
  void _gira(Offset delta, Size tam) {
    // Un arrastre de un radio equivale a 90°: girar media pantalla da media
    // vuelta larga, que es lo que hace que se sienta una bola y no un mando.
    final r = math.min(tam.width, tam.height) / 2;
    setState(() {
      _lon -= delta.dx / r * 90;
      _lat = (_lat + delta.dy / r * 90).clamp(-85.0, 85.0);
      if (_lon > 180) _lon -= 360;
      if (_lon < -180) _lon += 360;
    });
  }

  /// Salir del globo hacia el punto que se tiene delante. Ver [Globo.onAcercar].
  void _acerca() {
    final ir = widget.onAcercar;
    if (ir == null) {
      widget.onZoom?.call();
      return;
    }
    ir(_lat, _lon);
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        final tam = Size(c.maxWidth, c.maxHeight);
        // **La rueda tiene que poder salir de aquí.**
        //
        // El globo tapa el mapa entero con un gesto opaco, y eso se come
        // también la rueda del ratón: una vez aparecía, acercar dejaba de
        // funcionar y te quedabas mirando el planeta sin forma de volver. El
        // dueño lo describió como *«cuando maximizas se queda gris»* — no era
        // gris, era el globo, y no se iba porque el zoom ya no le llegaba al
        // mapa.
        //
        // Un `Listener` ve la rueda sin robarle nada a nadie: girar hacia
        // arriba es acercar, y acercar desde el planeta es volver.
        return Listener(
          onPointerSignal: (s) {
            if (s is PointerScrollEvent && s.scrollDelta.dy < 0) {
              // Girar la rueda hacia arriba sobre el planeta es acercarse a lo
              // que se esta mirando, igual que el pellizco. Antes devolvia a
              // casa, que con la bola girada a la otra punta del mundo se lee
              // como que el mapa se ha ido solo.
              _acerca();
            }
          },
          child: GestureDetector(
          // **`translucent` y no `opaque`** (25-ago-2026). El dueno:
          // *«cuando estoy en modo mundo no puedo ampliar desde el tactil»*.
          //
          // Con `opaque` este detector ocupa la pantalla entera y se queda con
          // TODOS los punteros, tambien los dos dedos de un pellizco, asi que
          // el mapa de debajo no los veia nunca. Con la rueda si se podia,
          // porque eso va por el `Listener` de aqui arriba, que no compite por
          // los gestos — de ahi que pareciera cosa solo del tactil.
          //
          // `translucent` recibe igual y ademas deja pasar. Y la arena de
          // gestos reparte sola lo que toca: con UN dedo quieto gana el `onTap`
          // de aqui (volver a tu sitio), y con DOS gana el zoom del mapa,
          // porque un pellizco nunca llega a ser un tap.
          // **Un solo reconocedor para las dos manos** (25-ago-2026). El
          // dueno: *«cuando estoy en modo mundo no puedo ampliar desde el
          // tactil»*, y despues *«al mundo haz que se pueda volver a
          // ampliar»*.
          //
          // El culpable no era el hit test —eso se probo y no basto—: era
          // `onPanUpdate`. Un reconocedor de ARRASTRE gana la arena de gestos
          // en cuanto entra el primer dedo, asi que el segundo llegaba a un
          // gesto ya adjudicado y el pellizco no llegaba a serlo nunca. Con la
          // rueda si se salia, porque eso va por el `Listener` de aqui arriba,
          // que no compite — de ahi que pareciera cosa solo del tactil.
          //
          // `onScaleUpdate` cubre las dos cosas con UN reconocedor, que es lo
          // que quita la pelea: con un dedo `pointerCount` es 1 y el gesto se
          // trata como antes —girar la bola—, y con dos se mira si los dedos se
          // abren. Abrirlos es acercar, y acercar desde el planeta es volver a
          // tu sitio: el mismo destino que el toque y que la rueda.
          //
          // El umbral es un umbral, no una sensibilidad: dos dedos apoyados sin
          // querer mueven la escala unas centesimas, y salir del globo por eso
          // seria peor que no poder salir.
          //
          // **Pero 1,15 era demasiado** (25-ago-2026). El dueno, otra vez:
          // *<<cuando me acerco desde la esfera no me deja, solo la muevo>>*.
          // Un pellizco corto sobre una bola -que es lo que se hace cuando lo
          // que quieres es <<entrar ahi>>, no <<agrandar esto>>- se queda muy
          // por debajo de un 15 % de apertura. 1,06 es el ruido de dos dedos
          // apoyados con holgura y sigue sin dispararse solo, medido con el
          // pellizco emulado de `qa/mapa-pinch.mjs`.
          //
          // Y con dos dedos el planeta AHORA TAMBIEN GIRA. Antes se salia por
          // el `return` sin hacer nada, asi que si el pellizco no llegaba al
          // umbral la pantalla se quedaba muerta bajo los dedos: ni gira ni
          // acerca. Un planeta que no responde se lee como una app colgada.
          behavior: HitTestBehavior.opaque,
          onScaleStart: (_) => _saliendo = false,
          onScaleUpdate: (d) {
            if (d.pointerCount >= 2 && d.scale > 1.06 && !_saliendo) {
              _saliendo = true;
              _acerca();
              return;
            }
            if (_saliendo) return;
            _gira(d.focalPointDelta, tam);
          },
          // Un toque **doble** es el gesto universal de acercar, y en un
          // planeta es ademas el unico que se puede hacer con una mano. Va al
          // mismo sitio que el pellizco: al punto que se esta mirando.
          onDoubleTap: _acerca,
          onTap: widget.onZoom,
          child: CustomPaint(
            size: tam,
            painter: _PintaGlobo(
              lon0: _lon,
              lat0: _lat,
              tierra: _tierra,
              mar: widget.mar,
              color: widget.tierra,
              punto: widget.punto,
              donde: widget.centro,
            ),
          ),
        ),
        );
      },
    );
  }
}

/// **El pintor, para poder mirarlo desde fuera.**
///
/// Lo usa la prueba del globo para pintar el planeta girado a varios sitios
/// y guardar un PNG. No es una puerta de atrás: es la única forma de comprobar
/// un dibujo. Este ya salió mal dos veces —vetas primero, cuñas y el relleno
/// del revés después— y las dos se vieron sólo mirándolo; el código compilaba
/// y no había ningún valor que comprobar.
CustomPainter pintorDePrueba({
  required double lon,
  required double lat,
  required List<List<double>> tierra,
  required Color mar,
  required Color color,
  required Color punto,
  required ({double lat, double lng}) donde,
}) =>
    _PintaGlobo(
      lon0: lon,
      lat0: lat,
      tierra: tierra,
      mar: mar,
      color: color,
      punto: punto,
      donde: donde,
    );

class _PintaGlobo extends CustomPainter {
  _PintaGlobo({
    required this.lon0,
    required this.lat0,
    required this.tierra,
    required this.mar,
    required this.color,
    required this.punto,
    required this.donde,
  });

  final double lon0, lat0;
  final List<List<double>>? tierra;
  final Color mar, color, punto;
  final ({double lat, double lng}) donde;

  /// Un punto de la esfera a la pantalla.
  ///
  /// El signo de `cosC` es la profundidad: positivo es la cara que mira a quien
  /// lo está viendo. Sin mirarlo, América se dibujaría encima de Asia y el globo
  /// dejaría de ser un globo.
  ///
  /// **Lo de detrás no se tira: se pega al borde**, y además se dice EN QUÉ
  /// punto del borde (`ang`), que es la mitad que faltaba.
  ///
  /// Descartar los puntos ocultos parece lo obvio y sale mal: un continente que
  /// entra y sale por el horizonte se parte en trozos, y al rellenar cada trozo
  /// Flutter lo cierra por la cuerda más corta, que atraviesa el planeta.
  ///
  /// Pegarlos al borde y unirlos en línea recta arregla la mitad y rompe la
  /// otra: dos puntos del canto separados por medio planeta se unían por una
  /// cuerda que entra POR DENTRO de la bola. De ahí las cuñas, y de ahí que al
  /// girar el relleno se diera la vuelta y el mar saliera de color tierra —una
  /// silueta que se cierra por dentro deja de encerrar lo que encerraba—.
  ///
  /// Con el ángulo, el camino puede **recorrer el canto** de un punto al otro
  /// en vez de cortar por el centro, que es lo que de verdad hace un continente
  /// al asomarse por el otro lado.
  ({Offset p, bool oculto, double ang}) _proyecta(
      double lon, double lat, Offset centro, double r) {
    final la = lat * math.pi / 180, lo = (lon - lon0) * math.pi / 180;
    final la0 = lat0 * math.pi / 180;
    final cosC =
        math.sin(la0) * math.sin(la) + math.cos(la0) * math.cos(la) * math.cos(lo);
    var x = math.cos(la) * math.sin(lo);
    var y = math.cos(la0) * math.sin(la) - math.sin(la0) * math.cos(la) * math.cos(lo);
    final oculto = cosC <= 0;
    if (oculto) {
      final d = math.sqrt(x * x + y * y);
      if (d < 1e-9) {
        x = 1;
        y = 0;
      } else {
        x /= d;
        y /= d;
      }
    }
    // El angulo va en coordenadas de PANTALLA (la y crece hacia abajo), que es
    // donde se va a recorrer el borde. Mezclar los dos sentidos aqui es la
    // forma mas facil de que un continente se recorra al reves.
    return (
      p: Offset(centro.dx + r * x, centro.dy - r * y),
      oculto: oculto,
      ang: math.atan2(-y, x),
    );
  }

  /// Si un punto está en la cara de acá. Para lo que SÍ hay que esconder: tu
  /// chincheta. Pegada al borde diría que estás en un sitio donde no estás; no
  /// pintarla no dice nada, que es lo correcto.
  bool _seVe(double lon, double lat) {
    final la = lat * math.pi / 180, lo = (lon - lon0) * math.pi / 180;
    final la0 = lat0 * math.pi / 180;
    return math.sin(la0) * math.sin(la) +
            math.cos(la0) * math.cos(la) * math.cos(lo) >
        0;
  }

  @override
  void paint(Canvas lienzo, Size tam) {
    final centro = Offset(tam.width / 2, tam.height / 2);
    // El 42 % del lado corto: deja aire alrededor para que la bola no toque los
    // botones del mapa, que viven en las esquinas.
    final r = math.min(tam.width, tam.height) * 0.42;

    // El halo: la atmósfera. Ademas de quedar bien, es lo que separa la bola
    // del fondo sin dibujar un borde -un borde duro la convertiria en una
    // pegatina-.
    lienzo.drawCircle(
      centro,
      r * 1.06,
      Paint()
        ..color = mar.withValues(alpha: 0.22)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, r * 0.06),
    );
    lienzo.drawCircle(centro, r, Paint()..color = mar);

    final t = tierra;
    if (t != null) {
      final tinta = Paint()..color = color;
      // Recortado a la bola: aunque la silueta ya bordea el horizonte, un trozo
      // puede montarse un pelo por fuera al pegarse al canto, y un pelo de
      // tierra fuera del planeta se ve enseguida.
      lienzo.save();
      lienzo.clipPath(
          Path()..addOval(Rect.fromCircle(center: centro, radius: r)));
      for (final trozo in t) {
        // **Lo que esta ENTERO detras no se pinta.** Y no es una optimizacion:
        // es lo unico que impide que llene la pantalla.
        //
        // Con todos sus puntos escondidos, todos se pegan al canto, y el camino
        // acaba dando la vuelta completa al circulo: una silueta cerrada que
        // encierra la bola entera y la rellena de color tierra. Asi es como el
        // Pacifico salia de tierra firme -Eurasia, que estaba en la otra cara,
        // se pintaba encima de todo-.
        var algunoSeVe = false;
        for (var i = 0; i + 1 < trozo.length; i += 2) {
          if (_seVe(trozo[i], trozo[i + 1])) {
            algunoSeVe = true;
            break;
          }
        }
        if (!algunoSeVe) continue;
        final camino = Path();
        // El ángulo del punto anterior SI estaba oculto. Mientras dos seguidos
        // lo estén, el camino no va en línea recta: va por el canto.
        double? angPrevio;
        for (var i = 0; i + 1 < trozo.length; i += 2) {
          final v = _proyecta(trozo[i], trozo[i + 1], centro, r);
          if (i == 0) {
            camino.moveTo(v.p.dx, v.p.dy);
          } else if (v.oculto && angPrevio != null) {
            // Por el arco CORTO. El largo daría la vuelta al planeta por fuera
            // del trozo y volvería a encerrar lo que no toca.
            var d = v.ang - angPrevio;
            while (d > math.pi) {
              d -= 2 * math.pi;
            }
            while (d < -math.pi) {
              d += 2 * math.pi;
            }
            const pasos = 10;
            for (var k = 1; k <= pasos; k++) {
              final a = angPrevio + d * k / pasos;
              camino.lineTo(
                  centro.dx + r * math.cos(a), centro.dy + r * math.sin(a));
            }
          } else {
            camino.lineTo(v.p.dx, v.p.dy);
          }
          angPrevio = v.oculto ? v.ang : null;
        }
        camino.close();
        lienzo.drawPath(camino, tinta);
      }
      lienzo.restore();
    }

    // Tu punto, sólo si cae en la cara de acá. Si te has girado al otro lado no
    // se pinta: un punto que se ve a través del planeta no dice dónde estás,
    // dice que el dibujo está mal.
    if (_seVe(donde.lng, donde.lat)) {
      final yo = _proyecta(donde.lng, donde.lat, centro, r).p;
      lienzo.drawCircle(yo, 7, Paint()..color = Colors.white);
      lienzo.drawCircle(yo, 5, Paint()..color = punto);
    }
  }

  @override
  bool shouldRepaint(_PintaGlobo v) =>
      v.lon0 != lon0 || v.lat0 != lat0 || v.tierra != tierra || v.mar != mar;
}
