/// El sustituto de `filtros_web.dart` **fuera del navegador**.
///
/// ── Por qué hace falta ────────────────────────────────────────────────────
/// `filtros_web.dart` importa `dart:js_interop`, que sólo existe en web. Su
/// cabecera decía que en móvil «este archivo se importa pero sus `external` no
/// llegan a invocarse nunca», y eso es verdad en tiempo de EJECUCIÓN pero no
/// en el de compilación: fuera de web la biblioteca ni siquiera compila.
///
/// No era teórico. `test/corazones_test.dart` dejó de compilar entero por esta
/// cadena —corazones → nearby → chat → filtros → filtros_web— en cuanto la
/// bandeja de corazones empezó a abrir la ficha de quien te lo dio. El error
/// no señalaba a corazones ni a la ficha, sino a una biblioteca de MediaPipe
/// que ese test no toca ni de lejos, así que costaba de leer.
///
/// Con la importación condicional de `core/filtros.dart` el problema no puede
/// volver: en web entra el puente de verdad y en cualquier otro sitio entra
/// esto. Es el mismo apaño que ya usaban `data/meta_share.dart` y
/// `widgets/blob_url.dart`.
///
/// ── QUÉ TIENE QUE HABER AQUÍ ──────────────────────────────────────────────
/// **Exactamente los mismos nombres públicos que `filtros_web.dart`**, con la
/// misma firma. Si allí se añade una función y aquí no, lo que se rompe es la
/// compilación fuera de web —o sea, los tests—, no la app. Cada respuesta es
/// la de «aquí no hay navegador»: ni cámara, ni caras, ni grabación. Nadie las
/// llama de todas formas, porque quien las usa lo hace tras un `kIsWeb`.
library;

import 'dart:typed_data';

class PuntoWeb {
  const PuntoWeb(this.x, this.y);
  final double x;
  final double y;
}

class CaraWeb {
  const CaraWeb(this.puntos, this.giro, this.cabeceo, this.gestos);
  final List<PuntoWeb> puntos;
  final double giro;
  final double cabeceo;
  final List<double> gestos;
}

class ResultadoDeteccionWeb {
  const ResultadoDeteccionWeb(this.width, this.height, this.caras);
  final double width;
  final double height;
  final List<CaraWeb> caras;
}

/// Sin navegador no hay MediaPipe. `null` es lo mismo que devuelve el puente
/// de verdad cuando no encuentra cara, así que quien llama ya sabe tratarlo.
Future<ResultadoDeteccionWeb?> detectarCaraWeb(Uint8List bytes) async => null;

bool hayCamaraDeNavegador() => false;

int camarasDelNavegador() => 0;

void precargarDeteccionWeb() {}

void ponerFiltroVisorWeb(String css) {}

void seguirCaraWeb(bool activar) {}

Float64List? caraVivaWeb() => null;

double fpsCaraWeb() => 0;

({Uint8List bytes, double x0, double y0, double corte})? fotogramaCaraWeb(int lado) => null;

Future<bool> empezarVideoLienzoWeb(String css, String? filtroAr) async => false;

Future<({Uint8List bytes, String tipo, bool audio})?> pararVideoLienzoWeb() async => null;

void ponerRecetaFiltrosWeb(String json) {}

double fpsAdornoWeb() => 0;
