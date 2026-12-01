import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'paleta.dart';
import 'tokens.dart';

/// Tema central de moodi.
///
/// La paleta de verdad vive en `tokens.dart`; aquí se declara qué papel juega
/// cada color dentro de Material y se visten los pocos componentes que la app
/// no pinta a mano.
///
/// ── Identidad ────────────────────────────────────────────────────────────
/// moodi tiene tres colores propios, y no son un invento nuevo: son los que
/// la app ya usaba en los moods y en los corazones — el rosa de "conocer
/// gente", el lila de "fiesta" y el ámbar de "after". El retema los sube de
/// decoración a papel: rosa = acción, lila = secundario (videollamada,
/// piezas sociales), ámbar = terciario (llamada de voz, avisos cálidos).
///
/// Los neutros dejaron de ser el gris frío de cualquier app y llevan un punto
/// violeta (`ink` #15121C y toda la escala de grises), que es lo que hace que
/// una pantalla en blanco y negro siga pareciendo de moodi.
///
/// **Lo que NO se ha movido, y por qué**: el rosa primario (`T.pink`
/// #FF3E7F). El mood "conocer gente" de `core/mood.dart` tiene ese mismo hex
/// escrito a mano, y ese fichero es de otro terreno; desplazar el primario
/// aquí habría dejado el anillo del avatar de un rosa y los botones de otro
/// ligeramente distinto — que se lee como un fallo, no como un tema. El
/// primario se mueve el día que se mueva también la tabla de moods.
/// El tema CLARO: el de siempre.
ThemeData moodiTheme() => _tema(Paleta.clara);

/// El tema OSCURO.
///
/// No es el claro invertido: la paleta oscura y la recalibración de los moods
/// y del color personal viven en `core/paleta.dart`, con los contrastes
/// medidos. Aquí sólo se reparte por los componentes de Material.
///
/// **Lo que este tema alcanza y lo que no.** Alcanza todo lo que Material
/// pinta por su cuenta —fondo de pantalla, hojas, diálogos, toasts, sliders,
/// interruptores, cursor, el texto que no fija color— y todo lo que use
/// `context.p`. **No** alcanza a la pantalla que escribe `T.white` a mano, que
/// hoy son la mayoría: ésas se pasan una a una (la lista está en el resumen
/// del encargo). Es la contrapartida de no romper 250 usos `const` en 43
/// ficheros para hacerlo de golpe.
ThemeData moodiThemeDark() => _tema(Paleta.oscura);

ThemeData _tema(Paleta p) {
  final scheme = p.oscuro
      ? ColorScheme.dark(
          primary: p.accionTexto,
          onPrimary: T.oFondo,
          primaryContainer: p.accionSuave,
          onPrimaryContainer: p.sobreAccionSuave,
          secondary: p.lila,
          onSecondary: T.oFondo,
          secondaryContainer: p.lilaSuave,
          onSecondaryContainer: p.sobreLilaSuave,
          tertiary: p.ambar,
          onTertiary: T.oFondo,
          tertiaryContainer: p.ambarSuave,
          onTertiaryContainer: p.sobreAmbarSuave,
          surface: p.superficie,
          onSurface: p.tinta,
          surfaceContainerLowest: p.fondo,
          surfaceContainerLow: p.superficie,
          surfaceContainer: p.superficieAlta,
          surfaceContainerHigh: p.relleno,
          surfaceContainerHighest: p.rellenoAlto,
          onSurfaceVariant: p.tintaSuave,
          inverseSurface: p.tinta,
          onInverseSurface: p.fondo,
          error: p.peligro,
          onError: T.oFondo,
          outline: p.borde,
          outlineVariant: p.divisor,
          shadow: const Color(0xFF000000),
        )
      : const ColorScheme.light(
          primary: T.pink,
          onPrimary: T.white,
          primaryContainer: T.pinkSoft,
          onPrimaryContainer: T.pinkOn,
          // Lila y ámbar entran como papeles del tema, no como colores sueltos
          // que cada pantalla se invente.
          secondary: T.lilac,
          onSecondary: T.white,
          secondaryContainer: T.lilacSoft,
          onSecondaryContainer: T.lilacOn,
          tertiary: T.amber,
          onTertiary: T.white,
          tertiaryContainer: T.amberSoft,
          onTertiaryContainer: T.amberOn,
          surface: T.white,
          onSurface: T.ink,
          surfaceContainerLowest: T.white,
          surfaceContainerLow: T.gray50,
          surfaceContainer: T.gray100,
          surfaceContainerHigh: T.gray100,
          surfaceContainerHighest: T.gray200,
          onSurfaceVariant: T.gray500,
          inverseSurface: T.ink,
          onInverseSurface: T.white,
          error: T.danger,
          onError: T.white,
          outline: T.gray200,
          outlineVariant: T.gray100,
          shadow: T.ink,
        );

  // Los estilos de `tokens.dart` traen el color del CLARO cocido dentro
  // (`color: ink`). En oscuro hay que repintarlos, y se hace aquí una vez en
  // lugar de que cada pantalla se acuerde.
  TextStyle t(TextStyle s, Color c) => p.oscuro ? s.copyWith(color: c) : s;

  return ThemeData(
    useMaterial3: true,
    brightness: p.oscuro ? Brightness.dark : Brightness.light,
    colorScheme: scheme,
    // La paleta viaja DENTRO del tema: así `context.p` funciona en cualquier
    // punto del árbol sin un provider más, y una hoja o un diálogo —que se
    // pintan en otra rama— la heredan igual.
    extensions: [p],
    scaffoldBackgroundColor: p.fondo,
    canvasColor: p.fondo,
    fontFamily: 'Poppins',
    // Reserva para los emojis: lo que Poppins no tenga se busca aquí. Hace
    // falta de verdad en web, donde CanvasKit no tira de las fuentes del
    // sistema y un emoji sin fuente sale como el cuadradito del carácter que no
    // existe (ver screens/chat_emoji.dart).
    //
    // Ojo: esto sólo alcanza al texto que NO fija familia. Los estilos de
    // `tokens.dart` ponen `fontFamily: 'Poppins'` a mano y una familia
    // explícita gana, así que el texto que se pinta con `T.body`, `T.title`… y
    // puede llevar emoji tiene que pedirlo con `estiloEmoji(...)`.
    fontFamilyFallback: const ['NotoColorEmoji'],
    splashFactory: InkRipple.splashFactory,
    textTheme: TextTheme(
      displayLarge: t(T.display, p.tinta),
      headlineLarge: t(T.titleXl, p.tinta),
      titleLarge: t(T.title, p.tinta),
      titleMedium: t(T.heading, p.tinta),
      bodyLarge: t(T.body, p.tinta),
      labelLarge: t(T.label, p.tinta),
      bodySmall: t(T.caption, p.tintaSuave),
      labelSmall: t(T.overline, p.tintaSuave),
    ),
    iconTheme: IconThemeData(color: p.tinta),
    dividerTheme: DividerThemeData(color: p.divisor, thickness: 1, space: 1),
    // El teclado y el cursor de CUALQUIER campo, sin que cada pantalla lo repita.
    textSelectionTheme: TextSelectionThemeData(
      cursorColor: p.accionTexto,
      selectionColor: p.accionTexto.withValues(alpha: 0.22),
      selectionHandleColor: p.accionTexto,
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(color: p.accionTexto, circularTrackColor: p.rellenoAlto),
    // Las hojas y diálogos que abre Material (no las de `widgets.dart`) heredan
    // el radio grande de moodi en lugar del rectángulo por defecto.
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: p.superficie,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(T.rXl))),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: p.superficie,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: T.brLg),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: p.toastFondo,
      contentTextStyle: T.label.copyWith(color: p.toastTinta),
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: T.brFull),
    ),
    sliderTheme: SliderThemeData(
      activeTrackColor: p.accion,
      inactiveTrackColor: p.rellenoAlto,
      thumbColor: p.superficie,
      overlayColor: p.accion.withValues(alpha: 0.12),
      trackHeight: 4,
      thumbShape: _RingThumb(relleno: p.oscuro ? p.tinta : T.white, aro: p.accion),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith((s) => p.oscuro ? p.tinta : T.white),
      trackColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? p.accion : p.rellenoAlto),
      trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
    ),
  );
}

/// Pomo del slider de distancia: círculo de 24 con borde rosa 2.5.
///
/// El relleno se pasa: en claro es blanco y en oscuro el blanco puro es el
/// único punto de la pantalla que deslumbra, así que va la tinta clara.
class _RingThumb extends SliderComponentShape {
  const _RingThumb({required this.relleno, required this.aro});

  final Color relleno;
  final Color aro;

  @override
  Size getPreferredSize(bool enabled, bool active) => const Size.fromRadius(12);

  @override
  void paint(PaintingContext context, Offset center,
      {required Animation<double> activationAnimation,
      required Animation<double> enableAnimation,
      required bool isDiscrete,
      required TextPainter labelPainter,
      required RenderBox parentBox,
      required SliderThemeData sliderTheme,
      required TextDirection textDirection,
      required double value,
      required double textScaleFactor,
      required Size sizeWithOverflow}) {
    final c = context.canvas;
    c.drawShadow(Path()..addOval(Rect.fromCircle(center: center, radius: 12)), const Color(0xFF000000).withValues(alpha: 0.2), 2, false);
    c.drawCircle(center, 12, Paint()..color = relleno);
    c.drawCircle(center, 10.75, Paint()..color = aro..style = PaintingStyle.stroke..strokeWidth = 2.5);
  }
}

/// Comportamiento de scroll de TODA la app: el ratón también arrastra.
///
/// Flutter, en web y en escritorio, deja el ratón FUERA de la lista de
/// aparatos que pueden arrastrar un scrollable (`dragDevices`): con el dedo
/// una lista se arrastra y con el ratón solo se mueve con la rueda. El motivo
/// de arriba es razonable —en una app de escritorio de verdad arrastrar con
/// el ratón sobre un texto es SELECCIONAR, no desplazar—, pero moodi es una
/// app de móvil que además se prueba en el navegador de escritorio, y ahí el
/// gesto que se espera es el del dedo.
///
/// Esto ya se había dado por roto SEIS veces distintas (el cubo del visor de
/// historias, la fila de filtros de la cámara, el panel de estadísticas, el
/// modo temporal del chat, el scroll de Home y la fila de pestañas del
/// creador de mood), y cada vez se remendaba a mano con un `ScrollConfiguration`
/// local alrededor del widget culpable. Eso no escala: siempre aparece un
/// séptimo sitio, y quien lo escribe no tiene por qué acordarse.
///
/// Se declara una sola vez en el `MaterialApp` (`scrollBehavior:`) y desde ahí
/// baja por el árbol a **cualquier** zona desplazable de la app. Los
/// `ScrollConfiguration` locales que quedan son ya redundantes.
///
/// Lo que NO cambia:
///   · La **rueda** del ratón. El desplazamiento por rueda no pasa por
///     `dragDevices` —lo atiende el `Scrollable` como evento de scroll, no
///     como arrastre—, así que sigue exactamente igual.
///   · Los gestos que ya usan el arrastre para otra cosa (el cubo del visor,
///     el recorte de la onda de música, el carrusel de filtros). El reparto
///     entre un gesto y el scroll lo decide la arena de gestos por eje y por
///     quién gana, no la lista de aparatos: aquí solo se dice que el ratón
///     cuenta como un dedo más, y a partir de ahí el ratón se comporta igual
///     que el dedo, que es justo lo que se quería.
class MoodiScrollBehavior extends MaterialScrollBehavior {
  const MoodiScrollBehavior();

  @override
  Set<PointerDeviceKind> get dragDevices => const {
        PointerDeviceKind.touch,
        PointerDeviceKind.mouse,
        PointerDeviceKind.stylus,
        PointerDeviceKind.invertedStylus,
        PointerDeviceKind.trackpad,
        PointerDeviceKind.unknown,
      };
}
