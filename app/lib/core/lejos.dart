/// El ambiente MÁS ALLÁ de tu radio, sobre el mapa y en anónimo.
///
/// ## Qué se enseña y qué no
///
/// Cerca (≤ [kRadioMax]) es la franja con identidad: nombre, foto, corazón,
/// solicitud y ficha. De ahí para fuera **no hay identidad de ninguna clase**:
/// ni nombre, ni foto, ni edad, ni uid, ni ficha, ni corazón, ni solicitud.
/// Sólo "por ahí hay gente, y con este mood".
///
/// ## Hay mapa de verdad, pero la posición de fuera sigue siendo GRUESA
///
/// El mapa es cartografía real (OpenStreetMap) y se puede pasear por toda la
/// ciudad: era el encargo. Lo que **no** cambia es la resolución de lo que se
/// pinta fuera de tu radio. Un punto exacto sobre calles con nombre no es "hay
/// gente por ahí", es un portal; y de alguien a quien ni siquiera puedes tocar
/// la pantalla para abrirle la ficha, eso no debe saberse.
///
/// Por eso el servidor no manda personas con su coordenada: manda **celdas**
/// de [kCeldaGruesaM] metros ([MoodPunto]). Cada persona se desplaza antes con
/// un ruido que es siempre el mismo para ella y se redondea al centro de su
/// celda en una rejilla anclada al mundo (`posGruesa`, en
/// `firebase/functions/index.js`). Las dos mitades importan:
///
///  - El ruido es **estable**: uno nuevo en cada refresco parece más seguro y
///    es lo contrario, porque la media de muchas lecturas ruidosas converge al
///    punto real. Con un desplazamiento fijo, mirar mil veces da lo mismo.
///  - La rejilla es **global**, no relativa a quien mira: si se calculara
///    desde tu punto, moverte y volver a mirar daría medidas independientes de
///    la misma persona, que es la trilateración de
///    `docs/estrategia-arranque.md`. Anclada al mundo, alguien cae siempre en
///    la misma celda mires desde donde mires.
///
/// Y el cálculo se hace **en el servidor**: agrupar en el móvil obligaría a
/// bajarle antes las posiciones exactas, y entonces da igual lo que pinte la
/// pantalla — el dato ya está en el aparato.
///
/// ## Lo que esto NO garantiza
///
/// Ya no hay k-anonimato: se pinta la celda aunque dentro haya una sola
/// persona, porque el encargo es justamente ver a la gente de fuera del radio.
/// En una celda de 250 m de un descampado con una sola persona, la celda **es**
/// esa persona con 250 m de error. Sigue sin decirse quién es, ni su edad, ni
/// su foto, ni se puede escribirle; y el error nunca baja de la celda por más
/// veces que se mire. Está anotado en el informe de relevo como decisión de
/// producto, no como despiste.
library;

import 'dart:math' as math;

import 'mood.dart';

/// Hasta dónde se pide ambiente cuando se abre el mapa, en metros. Después el
/// mapa pide lo que quepa en la ventana que se esté mirando, así que esto es
/// sólo el arranque.
const kRadioLejos = 2000.0;

/// Lado de la celda con la que se redondea a quien está fuera de tu radio.
/// Tiene que ser el mismo `CELDA_M` de `firebase/functions/index.js`: aquí
/// está para poder dibujarla y explicarla, no para calcularla.
const kCeldaGruesaM = 250.0;

/// Lado de la celda con la que se redondea a quien está DENTRO de tu radio.
///
/// De esta gente el móvil sí tiene la coordenada exacta (la consulta de Cerca
/// la baja para poder medir la distancia), así que el redondeo es cosa nuestra
/// y no del servidor. 50 m es el tramo más corto que la app enseña ya
/// (`kTramosDistancia.first`): sobre el mapa se ve dónde está esa persona
/// con la misma precisión con la que la lista dice "a menos de 50 m", y ni un
/// metro más. La ficha se abre igual; lo que no se publica es el portal.
const kCeldaFinaM = 50.0;

/// **El radio de tu zona**: los 500 m que dibuja el circulo rosa del mapa.
///
/// Vive aqui, al lado del redondeo, y no como un numero suelto dentro del mapa,
/// porque los dos tienen que decir lo mismo: la posicion que se pinta se mete
/// dentro de ESTE circulo, y el circulo se dibuja con ESTE radio. Cuando eran
/// dos numeros distintos, mover uno dejaba al otro mintiendo.
const kRadioCercaM = 500.0;

/// Hash estable de un texto a [0,1). Gemelo de `hash01` en
/// `firebase/functions/index.js`: mismo algoritmo (FNV-1a de 32 bits) para que
/// una persona caiga en el mismo sitio la calcule quien la calcule.
double hash01(String s, String sal) {
  var h = 2166136261;
  final t = '$sal|$s';
  for (var i = 0; i < t.length; i++) {
    h ^= t.codeUnitAt(i);
    // Producto de 32 bits con acarreo descartado, como `Math.imul`.
    h = (h * 16777619) & 0xFFFFFFFF;
  }
  return (h % 100000) / 100000;
}

/// **Mete un punto decorativo dentro del circulo**, si el redondeo lo habia
/// sacado fuera.
///
/// [posAproximada] desplaza a cada persona hasta media celda y luego la lleva
/// al centro de la suya, asi que alguien que esta a 480 m reales puede acabar
/// pintado a 540 m: **fuera del circulo rosa, y con la cara y el mood de quien
/// esta dentro**. Y eso rompe justo la regla que el circulo existe para contar
/// sin escribirla —dentro hay personas que se pueden tocar, fuera hay ambiente
/// anonimo—: al verlo, lo que se entiende es que el circulo no significa nada.
///
/// El arreglo es traerlo por la misma recta hasta el borde, no ensanchar el
/// circulo ni esconder a esa persona: sigue estando dentro de tu radio de
/// verdad, y es su marca decorativa la que se habia ido de sitio.
///
/// **No revela nada**: mover un punto HACIA el centro solo puede quitarle
/// precision. Y es igual de estable que el resto —misma entrada, misma
/// salida—, asi que quien mire mil veces sigue viendo el mismo sitio.
///
/// El [margen] es para que la chincheta quepa entera: con el punto clavado
/// justo en el filete, el avatar sale montado sobre la linea y se vuelve a leer
/// como que esa persona esta medio fuera.
({double lat, double lng}) dentroDelRadio(
  double latCentro,
  double lngCentro,
  double lat,
  double lng, {
  double radio = kRadioCercaM,
  double margen = kCeldaFinaM * 0.75,
}) {
  const mLat = 111320.0;
  final cos = math.cos(latCentro * math.pi / 180);
  final mLng = cos == 0 ? 1.0 : 111320.0 * cos;
  final dy = (lat - latCentro) * mLat;
  final dx = (lng - lngCentro) * mLng;
  final d = math.sqrt(dx * dx + dy * dy);
  final tope = radio - margen;
  if (d <= tope || d == 0) return (lat: lat, lng: lng);
  final k = tope / d;
  return (lat: latCentro + (dy * k) / mLat, lng: lngCentro + (dx * k) / mLng);
}

/// La posición aproximada de alguien: su punto real desplazado con un ruido
/// estable por persona y redondeado al centro de una celda de [celda] metros
/// de una rejilla anclada al mundo. Ver la nota de arriba.
({double lat, double lng}) posAproximada(String uid, double lat, double lng, double celda) {
  const mLat = 111320.0;
  final la = lat + ((hash01(uid, 'lat') - 0.5) * celda) / mLat;
  final latCentro = (((la * mLat) / celda).floorToDouble() + 0.5) * celda / mLat;
  // Los metros por grado de longitud se miden en la latitud del CENTRO de la
  // celda, no en la de cada persona: si no, dos que caen en la misma celda
  // salen con centros distintos y la rejilla deja de estar anclada al mundo.
  final cos = math.cos(latCentro * math.pi / 180);
  final mLng = cos == 0 ? 1.0 : 111320.0 * cos;
  final ln = lng + ((hash01(uid, 'lng') - 0.5) * celda) / mLng;
  final celdaLng = (((ln * mLng) / celda).floorToDouble() + 0.5) * celda;
  return (lat: latCentro, lng: celdaLng / mLng);
}

/// Un punto del ambiente: una celda con gente dentro, ya anonimizada por el
/// servidor.
///
/// No lleva uid, ni nombre, ni foto, ni la coordenada de nadie: lleva el
/// centro de una celda de [kCeldaGruesaM] metros. Es lo único que baja al
/// móvil, así que es también el techo de lo que se puede deducir mirando.
class MoodPunto {
  const MoodPunto({required this.lat, required this.lng, required this.mood, required this.n});

  /// Centro de la celda, NO la posición de una persona.
  final double lat, lng;

  /// Mood que manda en la celda. `null` = mezcla sin uno claro.
  final Mood? mood;

  /// Cuánta gente hay en la celda. Nunca se enseña quién.
  final int n;

  static MoodPunto? fromMap(Map<dynamic, dynamic> d) {
    final la = (d['lat'] as num?)?.toDouble();
    final ln = (d['lng'] as num?)?.toDouble();
    final n = (d['n'] as num?)?.toInt() ?? 0;
    if (la == null || ln == null || n <= 0) return null;
    return MoodPunto(lat: la, lng: ln, mood: Mood.fromKey(d['mood'] as String?), n: n);
  }
}
