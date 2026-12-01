import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import 'tokens.dart';

/// EL COLOR PERSONAL: el que cada uno elige para su perfil.
///
/// Manda en **la cabecera del perfil y en el aro del avatar**, y en nada más.
/// Es IDENTIDAD: te lo pones una vez y te representa. No confundir con el color
/// del MOOD, que es ESTADO —cambia cada día— y manda en la tarjeta de Home y en
/// la pantalla de elegir mood. Los dos existen a la vez y no se pisan porque no
/// comparten sitio.
///
/// ── POR QUÉ UNA PALETA CERRADA Y NO UNA RUEDA DE COLOR ─────────────────────
/// Encima de este color va texto BLANCO (el nombre, la edad y la ciudad, "Mi
/// perfil"). Con una rueda libre, cualquiera se pone un amarillo flúor y su
/// propio nombre deja de leerse — y no lo va a notar quien lo elige, lo van a
/// sufrir los demás. Con una lista cerrada, todos valen: cada color de aquí
/// pasa 4,5:1 contra el blanco, y hay una prueba que lo comprueba UNO A UNO
/// (`test/color_perfil_test.dart`), no de muestra.
///
/// Añadir un color es añadirlo aquí; si no llega al contraste, la prueba se
/// pone roja antes de que llegue a nadie.
enum ColorPerfil {
  violeta('violeta', Color(0xFF6A3BE0)),
  azul('azul', Color(0xFF1B62D6)),
  turquesa('turquesa', Color(0xFF0E6E86)),
  verde('verde', Color(0xFF127553)),
  oliva('oliva', Color(0xFF5A6B12)),
  naranja('naranja', Color(0xFFA8480A)),
  rojo('rojo', Color(0xFFB32232)),
  rosa('rosa', Color(0xFFB81A5E)),
  ciruela('ciruela', Color(0xFF7A2A6B)),
  grafito('grafito', Color(0xFF3C3648)),
  // ── SEIS MÁS (21-ago-2026, el dueño: "pon más colores") ────────────────
  //
  // Se eligen por HUECO, no por bonitos. Con los diez de arriba el círculo de
  // color tenía zonas vacías —no había ningún azul marino, ningún marrón,
  // ningún dorado— y en cambio los morados y los rosas ya estaban servidos.
  // Meter un violeta más habría sido "una opción y una duda": veinte tonos
  // vecinos no son veinte opciones.
  //
  // Y hay una condición que ninguno puede saltarse: **este color va detrás de
  // tu inicial en el avatar y en la aureola, con la letra en blanco**. Así que
  // todos son OSCUROS a propósito. Un amarillo canario o un blanco roto se
  // verían muy bien en la rejilla y dejarían la inicial invisible, que es por
  // lo que no hay ninguno claro en esta lista.
  marino('marino', Color(0xFF1E3A8A)),
  pizarra('pizarra', Color(0xFF37505E)),
  bosque('bosque', Color(0xFF14532D)),
  mostaza('mostaza', Color(0xFF8A6A00)),
  marron('marron', Color(0xFF5C3D2E)),
  vino('vino', Color(0xFF7A1030));

  const ColorPerfil(this.clave, this.color);

  /// Lo que se guarda en Firestore. Se guarda la CLAVE y no el color: así se
  /// puede retocar un tono sin salir a reescribir la ficha de nadie, y las
  /// reglas pueden comprobar que es uno de los de la lista.
  final String clave;
  final Color color;

  /// EL COLOR DE QUIEN NO HA ELEGIDO NINGUNO: sale de su `uid`.
  ///
  /// ── Por qué no es una constante ──────────────────────────────────────────
  /// Lo fue —`violeta`— y se veía a simple vista: `colorPerfil` es un campo que
  /// **sólo escribe el alta**, las siembras se lo saltan, y el lado de lectura
  /// caía siempre al mismo violeta. Nada estaba roto (el color siempre era
  /// válido y legible), pero TODAS las fichas salían del mismo morado y eso se
  /// lee como un fallo.
  ///
  /// Derivándolo del uid, dos fichas cualesquiera casi nunca coinciden **la
  /// cree quien la cree y pase por donde pase** —alta, sembrador, barrido,
  /// import del emulador—, y deja de importar que quien escribe la ficha se
  /// acuerde del campo. Es la misma lección que ya costó una tarde con
  /// `verMeEdadMin/Max`: un campo que sólo pone un camino acaba faltando en
  /// todos los demás.
  ///
  /// Es ESTABLE: el mismo uid da el mismo color hoy y dentro de un año, en el
  /// navegador y en las pruebas. No se sortea ni se guarda en ningún sitio; se
  /// calcula cada vez.
  ///
  /// Y NO PISA A QUIEN SÍ ELIGIÓ: esto sólo entra cuando no hay clave guardada
  /// que valga. Ver [desde].
  static ColorPerfil porUid(String uid) {
    if (uid.isEmpty) return porDefecto;
    // Hash propio, escrito entero aquí, por dos motivos:
    //
    //  · `uid.hashCode` NO está garantizado entre versiones de Dart ni entre
    //    plataformas — el color de alguien cambiaría al actualizar la app.
    //  · Las cuentas del tipo FNV-1a multiplican por 16.777.619 y en la web
    //    (donde los enteros son dobles) eso se pasa de 2^53 y PIERDE
    //    PRECISIÓN: el mismo uid daría un color en el navegador y otro en la
    //    prueba de escritorio. Con el módulo en cada vuelta, ningún producto
    //    intermedio pasa de 3,1e7 y sale lo mismo en los dos sitios.
    var h = 0;
    for (final c in uid.codeUnits) {
      h = (h * 31 + c) % 1000003;
    }
    return values[h % values.length];
  }

  /// Sólo para cuando NI SIQUIERA hay uid (una ficha a medio construir). Nadie
  /// se queda con la cabecera sin pintar, así que esto nunca es null.
  static const porDefecto = ColorPerfil.violeta;

  /// De la clave guardada al color.
  ///
  /// Lo que no esté en la lista —una clave de una versión futura, basura, o
  /// **nada, que es el caso normal en las fichas sembradas**— cae al color
  /// derivado del uid ([porUid]) en vez de dejar la cabecera sin pintar o
  /// dejarlos a todos del mismo tono.
  ///
  /// El `uid` es opcional a propósito: quien no lo tenga a mano sigue
  /// llamándola igual y se queda con [porDefecto]. Pero pásalo siempre que
  /// puedas, que es lo que hace que las fichas se distingan.
  static ColorPerfil desde(Object? v, {String? uid}) {
    for (final c in ColorPerfil.values) {
      if (c.clave == v) return c;
    }
    return porUid(uid ?? '');
  }
}

/// Los dos tonos del degradado de la cabecera, a partir del color elegido.
///
/// Se calculan y no se guardan veinte parejas a mano: un color nuevo entra en
/// la paleta sin tocar esto.
Gradient degradadoPerfil(Color base) => LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [_extremoClaro(base), Color.lerp(base, T.ink, 0.22)!],
    );

/// **Cuánto se puede aclarar el extremo claro sin que el nombre deje de leerse.**
///
/// Era un 0,10 fijo, y un número fijo no puede ser la respuesta: lo que aclarar
/// un 10 % le hace al contraste depende del color, así que la misma receta que
/// deja bien al violeta deja mal a un amarillo. Se vio al entrar seis colores
/// nuevos en la paleta: **mostaza** pasa de sobra como color plano (5,07:1) y
/// su extremo aclarado se quedaba en **4,16:1** — el nombre de quien lo
/// eligiera se leía peor que el de los demás, y sólo el suyo.
///
/// Y no lo cazaba la prueba de la paleta, porque esa mide **el color**, no el
/// extremo que de verdad se pinta detrás del texto.
///
/// Ahora el 0,10 es un TECHO, no una orden: se baja de centésima en centésima
/// hasta que el extremo aguante el 4,5:1 que pide el texto normal. Un color que
/// no admita aclarado se queda plano, que es feo pero se lee; el que sí, luce.
/// Así añadir un color a la paleta no puede volver a romper esto en silencio.
Color _extremoClaro(Color base) {
  for (var paso = 10; paso > 0; paso--) {
    final c = Color.lerp(base, T.white, paso / 100)!;
    if (contraste(c, T.white) >= 4.5) return c;
  }
  return base;
}

/// Contraste WCAG entre dos colores (1 = ninguno, 21 = negro sobre blanco).
///
/// Vive aquí y no en la prueba porque lo usa la prueba Y sirve para comprobar
/// cualquier color que alguien quiera añadir a la paleta.
double contraste(Color a, Color b) {
  final la = _luminancia(a), lb = _luminancia(b);
  final claro = la > lb ? la : lb;
  final oscuro = la > lb ? lb : la;
  return (claro + 0.05) / (oscuro + 0.05);
}

double _luminancia(Color c) {
  double canal(double v) => v <= 0.03928 ? v / 12.92 : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
  return 0.2126 * canal(c.r) + 0.7152 * canal(c.g) + 0.0722 * canal(c.b);
}
