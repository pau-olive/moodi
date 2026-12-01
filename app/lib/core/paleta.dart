import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'color_perfil.dart';
import 'mood.dart';
import 'tokens.dart';

/// **La misma app, con dos pieles.**
///
/// `tokens.dart` es la paleta de moodi en CLARO y no se toca: sus colores son
/// `const` y hay ~1.080 sitios de la app que los nombran directamente
/// (`T.white`, `T.ink`, `T.gray100`…). Un `static const` no se puede cambiar en
/// caliente, y convertirlos en variables rompe **250 usos en 43 ficheros** que
/// los meten dentro de un `const` (medido, no estimado) — o sea, media app y
/// seis pantallas que tienen otro dueño.
///
/// Así que el modo oscuro NO se hace invirtiendo `T`: se hace con una segunda
/// paleta que se resuelve **por `BuildContext`**, viaja dentro del `ThemeData`
/// como `ThemeExtension` y se pide con `context.p`. Cada pantalla se pasa
/// cuando le toca, cambiando `T.white` por `context.p.superficie`, sin que nada
/// deje de compilar por el camino y sin que dos agentes se pisen.
///
/// ── Los papeles, no los colores ──────────────────────────────────────────
/// Aquí no hay "gris 100": hay **para qué sirve**. `T.gray100` es a la vez el
/// fondo de un chip, un divisor y un esqueleto de carga, y en oscuro esos tres
/// no van al mismo sitio. Nombrar el papel es lo que permite que la versión
/// oscura no sea la clara del revés.
///
/// ── Lo que NO es una inversión ───────────────────────────────────────────
///  · **Los moods** (`solidEn`/`softEn`/`onEn`). El ámbar de "Buen rollo"
///    (#F4B740, luminancia 0,535) sobre negro deslumbra: en oscuro baja a
///    #D9A93F. El morado de Fiesta (#7C5CFC) hace lo contrario — sobre blanco
///    va bien y sobre negro se apaga— y sube a #9C82FF. Ver [MoodOscuro].
///  · **El color personal** (`degradadoPerfil`). Sus diez tonos son oscuros a
///    propósito (llevan texto blanco encima) y en oscuro se funden con la
///    página: `grafito` daba 1,47:1 contra el fondo. Ver [colorPerfilOscuro].
///  · **El rosa de acción.** En relleno se queda en `T.pink` (#FF3E7F): el
///    blanco encima da 3,36:1, exactamente lo mismo que en claro. El que sube
///    es el rosa **de texto** (#FF5C93, 6,60:1 sobre el fondo oscuro), porque
///    ahí sí hay que leer.
@immutable
class Paleta extends ThemeExtension<Paleta> {
  const Paleta({
    required this.oscuro,
    required this.marco,
    required this.fondo,
    required this.superficie,
    required this.superficieAlta,
    required this.relleno,
    required this.rellenoAlto,
    required this.borde,
    required this.divisor,
    required this.tinta,
    required this.tintaSuave,
    required this.tintaTenue,
    required this.tintaSobreRelleno,
    required this.accion,
    required this.sobreAccion,
    required this.accionTexto,
    required this.accionSuave,
    required this.sobreAccionSuave,
    required this.lila,
    required this.lilaSuave,
    required this.sobreLilaSuave,
    required this.ambar,
    required this.ambarSuave,
    required this.sobreAmbarSuave,
    required this.peligro,
    required this.avisoFondo,
    required this.toastFondo,
    required this.toastTinta,
    required this.sombra1,
    required this.sombra2,
    required this.sombra3,
  });

  /// ¿Estamos en oscuro? Para el puñado de sitios donde no basta con cambiar un
  /// color (un velo que hay que apretar, un `Brightness` que pedir prestado).
  final bool oscuro;

  /// El marco de escritorio, detrás del móvil de 430 px (main.dart).
  final Color marco;

  /// Fondo de pantalla (`Scaffold`).
  final Color fondo;

  /// Tarjeta / hoja / barra: lo que se apoya sobre [fondo].
  final Color superficie;

  /// Lo que se apoya sobre [superficie] (hoja dentro de hoja, menú).
  final Color superficieAlta;

  /// Relleno de un control: chip apagado, campo de texto, píldora de buscar,
  /// barra de un esqueleto de carga. Era `T.gray100`.
  final Color relleno;

  /// El escalón siguiente de [relleno] (pista de slider, borde de avatar).
  /// Era `T.gray200`.
  final Color rellenoAlto;

  /// Borde de verdad, el que se ve. Era `T.gray200`.
  final Color borde;

  /// Línea entre filas. Se ve poco a propósito. Era `T.gray100`.
  final Color divisor;

  /// Texto principal. Era `T.ink`.
  final Color tinta;

  /// Texto secundario. Era `T.gray500`.
  final Color tintaSuave;

  /// **Nunca texto**: iconos apagados, la flecha de una fila, un aro visto.
  /// Era `T.gray400`.
  final Color tintaTenue;

  /// Texto e icono sobre [relleno] (la etiqueta de un chip apagado).
  /// Era `T.gray700`.
  final Color tintaSobreRelleno;

  /// Rosa de RELLENO: el botón primario, el FAB, el aro activo.
  final Color accion;

  /// Lo que va encima de [accion].
  final Color sobreAccion;

  /// Rosa de TEXTO / icono / borde sobre fondo. **No es [accion]**: sobre
  /// oscuro el rosa de relleno da 4,2:1 y éste 6,6:1.
  final Color accionTexto;

  /// Contenedor rosa tenue (fila sin leer, píldora de "aún sin mood").
  final Color accionSuave;
  final Color sobreAccionSuave;

  final Color lila, lilaSuave, sobreLilaSuave;
  final Color ambar, ambarSuave, sobreAmbarSuave;

  /// Rojo de error, ya legible sobre el fondo que toque.
  final Color peligro;

  /// Fondo de un aviso en línea (la banda amarilla de "esto no se puede").
  final Color avisoFondo;

  /// El toast. En claro es tinta sobre blanco; en oscuro **no** puede ser
  /// blanco sobre negro otra vez o desaparece contra la app: sube un escalón.
  final Color toastFondo, toastTinta;

  final List<BoxShadow> sombra1, sombra2, sombra3;

  // ── CLARA: exactamente lo que la app pinta hoy ────────────────────────
  static const clara = Paleta(
    oscuro: false,
    marco: T.canvas,
    fondo: T.white,
    superficie: T.white,
    superficieAlta: T.white,
    relleno: T.gray100,
    rellenoAlto: T.gray200,
    borde: T.gray200,
    divisor: T.gray100,
    tinta: T.ink,
    tintaSuave: T.gray500,
    tintaTenue: T.gray400,
    tintaSobreRelleno: T.gray700,
    accion: T.pink,
    sobreAccion: T.white,
    accionTexto: T.pink,
    accionSuave: T.pinkWash,
    sobreAccionSuave: T.pinkOn,
    lila: T.lilac,
    lilaSuave: T.lilacSoft,
    sobreLilaSuave: T.lilacOn,
    ambar: T.amber,
    ambarSuave: T.amberSoft,
    sobreAmbarSuave: T.amberOn,
    peligro: T.danger,
    avisoFondo: T.amberSoft,
    toastFondo: T.ink,
    toastTinta: T.white,
    sombra1: T.e1,
    sombra2: T.e2,
    sombra3: T.e3,
  );

  // ── OSCURA ────────────────────────────────────────────────────────────
  //
  // Los neutros llevan el mismo punto violeta que `T.ink`: un gris neutro de
  // cualquier app quitaba lo único que hace que una pantalla en blanco y negro
  // siga pareciendo de moodi.
  //
  // Contrastes medidos (WCAG 2.x; los comprueba `test/paleta_oscura_test.dart`):
  //   tinta sobre fondo ......... 16,92:1
  //   tinta sobre superficie .... 15,77:1
  //   tintaSuave sobre fondo ..... 8,21:1
  //   tintaSuave sobre relleno ... 6,38:1
  //   accionTexto sobre fondo .... 6,60:1
  //   peligro sobre fondo ........ 7,22:1
  //   tintaTenue sobre fondo ..... 4,35:1  ← por eso NUNCA es texto
  static const oscura = Paleta(
    oscuro: true,
    marco: T.oCanvas,
    fondo: T.oFondo,
    superficie: T.oSuperficie,
    superficieAlta: T.oSuperficieAlta,
    relleno: T.oRelleno,
    rellenoAlto: T.oRellenoAlto,
    borde: T.oBorde,
    divisor: T.oDivisor,
    tinta: T.oTinta,
    tintaSuave: T.oTintaSuave,
    tintaTenue: T.oTintaTenue,
    tintaSobreRelleno: T.oTintaSuave,
    // El relleno rosa NO se aclara: el blanco encima da 3,36:1 igual que en
    // claro. Si se subiera a #FF5C93 bajaría a 2,91:1 — el botón se vería más
    // vivo y se leería peor.
    accion: T.pink,
    sobreAccion: T.white,
    accionTexto: T.oPink,
    accionSuave: T.oPinkSoft,
    sobreAccionSuave: T.oPinkOn,
    lila: T.oLilac,
    lilaSuave: T.oLilacSoft,
    sobreLilaSuave: T.oLilacOn,
    ambar: T.oAmber,
    ambarSuave: T.oAmberSoft,
    sobreAmbarSuave: T.oAmberOn,
    peligro: T.oDanger,
    avisoFondo: T.oAmberSoft,
    // El toast en oscuro es CLARO, no negro: negro sobre negro no es un aviso,
    // es un agujero. Tinta oscura encima, 15,8:1.
    toastFondo: T.oTinta,
    toastTinta: T.oFondo,
    // Sobre oscuro una sombra negra no existe. Lo que separa es la luz del
    // borde y el escalón de superficie; las sombras se quedan pero apenas
    // pesan, para que el `boxShadow:` de quien ya lo tiene escrito no chille.
    sombra1: T.oE1,
    sombra2: T.oE2,
    sombra3: T.oE3,
  );

  @override
  Paleta copyWith() => this;

  /// No se interpolan dos pieles: el cambio de modo es un corte, no un
  /// fundido de 47 colores a la vez (que sale marrón por el camino).
  @override
  Paleta lerp(ThemeExtension<Paleta>? other, double t) =>
      t < 0.5 ? this : (other as Paleta? ?? this);
}

/// `context.p` — la paleta de la pantalla en la que estás.
///
/// Si por lo que sea no hay tema (una prueba que pinta un widget suelto), cae a
/// la clara en vez de reventar: nadie se queda con la pantalla en blanco por un
/// color.
extension PaletaContexto on BuildContext {
  Paleta get p => Theme.of(this).extension<Paleta>() ?? Paleta.clara;
}

/// **La tinta de un estilo de texto, en la piel que toque.**
///
/// Los estilos de `tokens.dart` traen el color cocido dentro (`T.body` es
/// `color: ink`, `T.caption` es `color: gray500`). Eso está bien —es lo que
/// hace que un `Text(algo, style: T.body)` salga correcto sin pensar— pero en
/// oscuro sale tinta casi negra sobre fondo casi negro, y el texto desaparece.
///
/// `Theme.of(context).textTheme` ya lleva los estilos repintados, pero sólo lo
/// aprovecha quien pide el estilo AL TEMA; la app los nombra directamente
/// (`style: T.title`), que son cientos de sitios.
///
/// Ésta es la regla mecánica para pasarlos, y es de una sola palabra:
///
/// ```dart
///   Text(x, style: T.body)                  // se pierde en oscuro
///   Text(x, style: T.body.tinta(context))   // sigue a la piel
/// ```
///
/// Sin argumento de color y sin `if` en la pantalla: se pide el papel (tinta
/// principal, secundaria, tenue) y la paleta pone el tono.
extension TintaDeEstilo on TextStyle {
  /// Texto principal.
  TextStyle tinta(BuildContext c) => copyWith(color: c.p.tinta);

  /// Texto secundario (el que ya iba en `T.caption`).
  TextStyle tintaSuave(BuildContext c) => copyWith(color: c.p.tintaSuave);

  /// Apagado del todo. **No es texto que haya que leer**: una etiqueta
  /// desactivada, un contador de relleno.
  TextStyle tintaTenue(BuildContext c) => copyWith(color: c.p.tintaTenue);
}

/// **Los moods, recalibrados para el oscuro.**
///
/// No se invierten. Un mood es identidad y tiene que seguir siendo el mismo
/// color; lo que cambia es **cuánta luz** trae. Medido sobre el fondo oscuro
/// (#100D16), con la luminancia relativa entre paréntesis:
///
/// | mood          | claro (lum)      | oscuro (lum)     | por qué |
/// |---------------|------------------|------------------|---------|
/// | conocer gente | #FF3E7F (0,262)  | #FF5C93 (0,310)  | 3,36 → 6,60:1 |
/// | fiesta        | #7C5CFC (0,190)  | #9C82FF (0,303)  | el más apagado sobre negro |
/// | buen rollo    | #F4B740 (0,535)  | #D9A93F (0,435)  | **el que deslumbra**: baja |
/// | after         | #FF8A3D (0,398)  | #FF9457 (0,431)  | casi igual, sólo un punto |
/// | relax         | #4DA3FF (0,350)  | #6FB4FF (0,432)  | sube |
/// | no molestar   | #9AA0A6 (0,348)  | #9AA0A6 (0,348)  | el gris ya estaba en su sitio |
///
/// El `soft` (el fondo del chip pequeño) es el que más cambia de receta: en
/// claro es "el color aguado con blanco", y en oscuro **no** puede ser "el
/// color aguado con negro" —queda a 1,13:1 de la tarjeta, o sea invisible—.
/// Se construye tiñendo la superficie de relleno (`T.oRelleno`) con un 20 % del
/// color: se separa 1,5-1,9:1 de la tarjeta y el texto encima va de 6,2 a
/// 7,6:1.
extension MoodOscuro on Mood {
  /// Aro del avatar, chip encendido, bolita del mapa.
  Color solidEn(BuildContext c) => c.p.oscuro ? _solidOscuro : solid;

  /// Fondo del chip pequeño.
  Color softEn(BuildContext c) =>
      c.p.oscuro ? Color.lerp(T.oRelleno, solid, 0.22)! : soft;

  /// Texto e icono sobre [softEn].
  Color onEn(BuildContext c) => c.p.oscuro ? _onOscuro : on;

  /// Lo que se pone ENCIMA de [solidEn] cuando el mood es relleno.
  ///
  /// En oscuro es tinta oscura y no blanco: sobre los seis tonos recalibrados
  /// el blanco da entre 2,4 y 3,1:1 y la tinta entre 6,1 y 8,5:1.
  Color sobreSolidEn(BuildContext c) => c.p.oscuro ? T.oFondo : T.white;

  Color get _solidOscuro => switch (this) {
        Mood.conocerGente => const Color(0xFFFF5C93),
        Mood.fiesta => const Color(0xFF9C82FF),
        Mood.buenRollo => const Color(0xFFD9A93F),
        Mood.after => const Color(0xFFFF9457),
        Mood.relax => const Color(0xFF6FB4FF),
        Mood.noMolestar => const Color(0xFF9AA0A6),
      };

  Color get _onOscuro => switch (this) {
        Mood.conocerGente => const Color(0xFFFFB3CC),
        Mood.fiesta => const Color(0xFFC9B9FF),
        Mood.buenRollo => const Color(0xFFF2CF83),
        Mood.after => const Color(0xFFFFC49B),
        Mood.relax => const Color(0xFFA9D2FF),
        Mood.noMolestar => const Color(0xFFC2C7CD),
      };
}

/// **El degradado de un mood, y por qué en oscuro no puede ser el de claro.**
///
/// En claro un mood pinta de su color vivo a su tono aguado (`solid` → `soft`):
/// naranja fuerte arriba, crema abajo. Traducido a oscuro sin pensar, el
/// extremo bajo se vuelve "el color mezclado con gris oscuro" y el resultado
/// medido es **barro**: el after pasaba de saturación 100 % a **41 %**, la
/// fiesta a 35 %, el relax a 37 %. Un color desaturado y oscuro no es "el mood
/// de noche", es marrón.
///
/// La regla en oscuro es otra: **no se va hacia el gris, se va hacia abajo por
/// el mismo tono, con la saturación intacta o subida**. Se trabaja en HSL —que
/// es donde "más oscuro" y "más apagado" son dos mandos distintos, cosa que en
/// RGB no pasa— y sólo se mueve la luminosidad.
///
/// El extremo alto no se fija a ojo: **se busca**. Se arranca en L=0,44 y se
/// baja de dos en dos centésimas hasta que el blanco de encima pasa 4,5:1,
/// porque estas tarjetas llevan texto blanco y el amarillo de Buen rollo no
/// aguanta la misma luminosidad que el rosa. El extremo bajo es el 60 % de esa
/// luminosidad. Así, un mood nuevo o un retoque de la paleta salen bien sin que
/// nadie recuerde esta nota.
///
/// Y la saturación **sólo se sube a lo que ya tiene color** (S > 0,25): "No
/// molestar" es gris de propósito y forzarle saturación le inventaba un azul
/// que no es suyo.
extension DegradadoMood on Mood {
  /// De vivo a hondo, en la piel que toque. Para tarjetas grandes con texto
  /// blanco encima (la de Home, la del Resumen del mes).
  Gradient degradadoEn(BuildContext c) {
    if (!c.p.oscuro) {
      return LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [solid, soft],
      );
    }
    final base = HSLColor.fromColor(solidEn(c));
    final sat = base.saturation > 0.25 ? math.max(base.saturation, 0.60) : base.saturation;
    var alto = base.withSaturation(sat).withLightness(0.44);
    for (var l = 0.44; l >= 0.24; l -= 0.02) {
      alto = base.withSaturation(sat).withLightness(l);
      if (contraste(T.white, alto.toColor()) >= 4.5) break;
    }
    final hondo = base.withSaturation(sat).withLightness(alto.lightness * 0.60);
    return LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [alto.toColor(), hondo.toColor()],
    );
  }

  /// Lo que va ENCIMA de [degradadoEn]. Blanco en las dos pieles: en claro
  /// porque el extremo aguado es casi blanco y el texto va oscuro… no, ojo —
  /// en claro estas tarjetas ya llevan su propio color de texto y esto no las
  /// toca. En oscuro el degradado se ha buscado precisamente para que el
  /// blanco pase 4,5:1 en los dos extremos.
  Color get sobreDegradadoOscuro => T.white;
}

/// **El color personal, levantado lo justo para que la cabecera no se funda.**
///
/// Los diez colores de [ColorPerfil] son oscuros **a propósito**: encima va el
/// nombre de la persona en blanco y cada uno pasa 4,5:1 contra él
/// (`test/color_perfil_test.dart` lo comprueba uno a uno). Eso **no cambia en
/// oscuro**: el texto se lee contra la cabecera, no contra la página.
///
/// Lo que sí cambia es lo de al lado: la cabecera se apoya ahora sobre
/// #100D16, y dos de los diez desaparecen contra ella —`grafito` #3C3648 daba
/// **1,47:1** y `ciruela` **1,79:1**—. La cabecera dejaba de ser una cabecera y
/// pasaba a ser un trozo de fondo con letras.
///
/// Se corrige con lo mínimo: subir el tono hacia el blanco **de dos en dos por
/// ciento** hasta que se separe 2,6:1 del fondo, y parar antes si el blanco de
/// encima fuera a bajar de 4,6:1. Ocho de los diez no se mueven ni un punto
/// (t=0); `ciruela` sube un 8 % y `grafito` un 16 %:
///
/// ```
///   violeta … rosa   sin cambio      texto 5,20-5,57  ·  separación 2,92-3,45
///   ciruela  #7A2A6B → #853B77       texto 5,74/7,27  ·  separación 3,36/2,65
///   grafito  #3C3648 → #5B5665       texto 5,50/7,09  ·  separación 3,50/2,72
/// ```
///
/// Es un cálculo y no una segunda tabla de diez colores a mano, para que el día
/// que entre un color nuevo en la paleta salga bien sin que nadie se acuerde de
/// esto — la misma razón por la que `degradadoPerfil` se calcula.
Color colorPerfilOscuro(Color base) {
  var salida = base;
  for (var t = 0.02; t <= 0.60; t += 0.02) {
    if (contraste(salida, T.oFondo) >= 2.6) break;
    final n = Color.lerp(base, T.white, t)!;
    if (contraste(T.white, n) < 4.6) break;
    salida = n;
  }
  return salida;
}

/// El degradado de la cabecera del perfil, en la piel que toque.
///
/// En claro es el de siempre (`degradadoPerfil`, en color_perfil.dart): del
/// color aclarado un 10 % al color entintado un 22 %. En oscuro **no se
/// entinta el extremo bajo**: entintar hacia `ink` era justo lo que empujaba a
/// `grafito` y `ciruela` contra el fondo. Va del color levantado un 10 % al
/// color (ya levantado por [colorPerfilOscuro]) tal cual.
Gradient degradadoPerfilEn(BuildContext c, Color base) {
  if (!c.p.oscuro) return degradadoPerfil(base);
  final b = colorPerfilOscuro(base);
  // El extremo claro se BUSCA, no se fija en 0,10.
  //
  // Lo fijaba, y el 21-ago-2026 entraron seis colores nuevos en la paleta:
  // `mostaza` (#8A6A00) pasa 5,07:1 con el blanco encima, pero aclarado un
  // 10 % se queda en **4,16:1** y el nombre de quien lo elija se lee peor que
  // el de los demás. La prueba de la paleta no lo veía porque comprueba EL
  // COLOR, no los extremos del degradado que se calcula a partir de él.
  //
  // (Y ojo: en claro sigue pasando, porque `degradadoPerfil` usa la misma
  // receta fija. Eso está apuntado para quien lleve color_perfil.dart.)
  var claro = b;
  for (var t = 0.10; t >= 0.0; t -= 0.02) {
    claro = Color.lerp(b, T.white, t)!;
    if (contraste(claro, T.white) >= 4.5) break;
  }
  return LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [claro, b],
  );
}
