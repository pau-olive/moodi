import 'package:flutter/material.dart';

/// Design tokens — fuente de verdad visual del handoff `design_handoff_moodi`.
/// Ningún widget escribe un hex o un número suelto: todo sale de aquí.
class T {
  T._();

  // ── Color · primitivos ────────────────────────────────────────────────
  static const pink = Color(0xFFFF3E7F); // acción principal
  static const pinkSoft = Color(0xFFFFE1EC);
  static const pinkOn = Color(0xFFB01050);
  static const ink = Color(0xFF15121C); // tinta moodi: negro con punto violeta
  static const white = Color(0xFFFFFFFF);
  static const gray50 = Color(0xFFF9F7FC);
  static const gray100 = Color(0xFFF3F1F8);
  static const gray200 = Color(0xFFE7E3F0);
  static const gray400 = Color(0xFF9C97AB); // nunca texto (3.0:1)
  static const gray500 = Color(0xFF6B6580); // texto secundario (5.6:1 sobre blanco)
  static const gray700 = Color(0xFF3C3648);
  static const danger = Color(0xFFE23A4E); // rojo de verdad: antes era un rosa casi igual al primario

  /// El VERDE de «esto ya está bien»: el tic de la dirección confirmada y el
  /// del identificador libre. Estaba suelto como hex en `screens/onboarding.dart`
  /// y el campo del identificador pintaba su «Libre» en gris, o sea igual que
  /// un texto de ayuda cualquiera. Un veredicto bueno tiene que leerse como
  /// bueno de un vistazo, igual que `danger` hace con el malo.
  static const ok = Color(0xFF127553);

  /// Rosa tenue de FONDO (no es `pinkSoft`): píldora de "aún sin mood" de S13
  /// y fila de aviso sin leer de S11. Estaba suelto como hex en las pantallas.
  static const pinkWash = Color(0xFFFFF5F8);
  static const canvas = Color(0xFFEBE8F2);

  /// Acentos cálidos de la identidad moodi, sacados del mismo degradado de
  /// marca (`brandGradient`) y del mood "after" — no son colores nuevos
  /// inventados, son los que la app ya usa, puestos a disposición como
  /// tokens para piezas nuevas (llamadas, cabecera del chat) sin tocar el
  /// rosa principal que ya usan el resto de pantallas.
  static const lilac = Color(0xFFB36BFF);
  static const lilacSoft = Color(0xFFF1E9FF);
  static const lilacOn = Color(0xFF6B2FC7);
  static const amber = Color(0xFFFF8A3D);
  static const amberSoft = Color(0xFFFFE9D6);
  static const amberOn = Color(0xFFB85300);

  /// Degradado de marca. Solo splash, mood aceptado y tarjeta de Compartir.
  ///
  /// Tres paradas, no cuatro, y en el orden lila → rosa → ámbar: son los tres
  /// colores que la app ya usa (fiesta, conocer gente, after) recorridos de
  /// frío a cálido. El anterior iba rosa → rosa claro → lila → ámbar, que
  /// volvía al calor después del violeta y dejaba una franja apagada en medio
  /// — y era, casualmente, el mismo recorrido de otra marca. Este es de moodi.
  static const brandGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF9B5CFF), Color(0xFFFF3E7F), Color(0xFFFF8A3D)],
    stops: [0.0, 0.55, 1.0],
  );

  // ── Color · primitivos del modo OSCURO ────────────────────────────────
  //
  // Segundo juego de primitivos, no una inversión de los de arriba. Los de
  // arriba **no se tocan y siguen siendo `const`**: hay ~1.080 sitios de la
  // app que los nombran, y 250 de ellos (en 43 ficheros) los meten dentro de
  // un `const` — convertirlos en variables para poder cambiarlos en caliente
  // rompía media app de golpe. La piel oscura se reparte por `BuildContext`
  // desde `core/paleta.dart`, que es quien dice qué papel juega cada uno.
  //
  // Los neutros llevan el mismo punto violeta que `ink`. Un gris neutro de
  // cualquier app quitaba lo único que hacía que una pantalla en blanco y
  // negro siguiera pareciendo de moodi, y en oscuro eso se nota más, no menos.
  //
  // La escala tiene CINCO escalones y no dos, porque en oscuro la profundidad
  // ya no la da la sombra —una sombra negra sobre negro no existe— sino el
  // escalón de superficie: fondo → tarjeta → hoja → relleno de control.

  // **Gris muy oscuro, NO negro** (revisado 21-ago-2026 con el dueño delante).
  // La primera tanda arrancaba en #100D16, que es casi negro: la app parecía
  // un agujero y cada tarjeta encima flotaba sin apoyarse en nada. El suelo
  // sube ~10 puntos de luminancia y con él toda la escala, que es lo que hace
  // cualquier app de verdad y lo que permite que un borde sea sutil en vez de
  // una raya blanca.
  static const oCanvas = Color(0xFF100D16); // marco de escritorio, lo más hondo
  static const oFondo = Color(0xFF1A1622); // Scaffold
  static const oSuperficie = Color(0xFF232030); // tarjeta, hoja, barra
  static const oSuperficieAlta = Color(0xFF2B2739); // lo que se apoya en la hoja
  static const oRelleno = Color(0xFF332F42); // chip apagado, campo, esqueleto
  static const oRellenoAlto = Color(0xFF3D384D); // pista de slider, aro de avatar

  // **Bordes sutiles.** El primero (#3A3348) daba 1,49:1 contra la tarjeta y
  // se leía como una raya dibujada, no como un canto. En oscuro la separación
  // la hace el escalón de superficie; el borde sólo lo remata.
  static const oBorde = Color(0xFF2E2A3A); // 1,14:1 contra la tarjeta
  static const oDivisor = Color(0xFF262232); // 1,03:1 — se intuye y poco más

  static const oTinta = Color(0xFFF2EFF7); // texto (15,6:1 sobre oFondo)
  static const oTintaSuave = Color(0xFFB5AEC4); // secundario (8,3:1)
  static const oTintaTenue = Color(0xFF7C748F); // NUNCA texto (4,02:1)

  /// Rosa **de texto**, no de relleno: 6,60:1 sobre `oFondo`. El relleno se
  /// queda en `pink` (ver la nota de `Paleta.oscura`).
  static const oPink = Color(0xFFFF5C93);
  static const oPinkSoft = Color(0xFF4A2033);
  static const oPinkOn = Color(0xFFFFB3CC); // 8,13:1 sobre oPinkSoft

  static const oLilac = Color(0xFFC49BFF); // 8,69:1
  static const oLilacSoft = Color(0xFF362654);
  static const oLilacOn = Color(0xFFDCC4FF); // 8,57:1

  static const oAmber = Color(0xFFFFA45C); // 9,82:1
  static const oAmberSoft = Color(0xFF472E1C);
  static const oAmberOn = Color(0xFFFFCFA8); // 8,80:1

  static const oDanger = Color(0xFFFF7080); // 7,22:1

  /// Sombras del oscuro. Existen para que el `boxShadow:` que ya está escrito
  /// no chille, pero **no son lo que separa**: sobre negro una sombra negra no
  /// se ve. Lo que separa es el escalón de superficie y la luz del borde.
  static const oE1 = [BoxShadow(color: Color(0x33000000), blurRadius: 8, offset: Offset(0, 2))];
  static const oE2 = [BoxShadow(color: Color(0x4D000000), blurRadius: 20, offset: Offset(0, 6))];
  static const oE3 = [BoxShadow(color: Color(0x66000000), blurRadius: 32, offset: Offset(0, 12))];

  // ── Tipografía · Poppins ──────────────────────────────────────────────
  static const _f = 'Poppins';
  static const display = TextStyle(fontFamily: _f, fontSize: 34, fontWeight: FontWeight.w700, height: 40 / 34, color: ink);
  static const titleXl = TextStyle(fontFamily: _f, fontSize: 28, fontWeight: FontWeight.w700, height: 34 / 28, letterSpacing: -0.9, color: ink);
  static const title = TextStyle(fontFamily: _f, fontSize: 22, fontWeight: FontWeight.w600, height: 28 / 22, color: ink);
  static const heading = TextStyle(fontFamily: _f, fontSize: 17, fontWeight: FontWeight.w600, height: 22 / 17, color: ink);
  static const body = TextStyle(fontFamily: _f, fontSize: 16, fontWeight: FontWeight.w400, height: 22 / 16, color: ink);
  static const label = TextStyle(fontFamily: _f, fontSize: 15, fontWeight: FontWeight.w600, height: 20 / 15, color: ink);
  static const caption = TextStyle(fontFamily: _f, fontSize: 13, fontWeight: FontWeight.w500, height: 18 / 13, color: gray500);
  static const overline = TextStyle(fontFamily: _f, fontSize: 11, fontWeight: FontWeight.w600, height: 14 / 11, letterSpacing: 0.5, color: gray500);

  static TextStyle tabular(TextStyle s) => s.copyWith(fontFeatures: const [FontFeature.tabularFigures()]);

  // ── Espaciado y forma ─────────────────────────────────────────────────
  static const s1 = 4.0, s2 = 8.0, s3 = 12.0, s4 = 16.0, s5 = 20.0, s6 = 24.0, s8 = 32.0;
  static const screenPad = EdgeInsets.symmetric(horizontal: 20);

  static const rSm = 12.0, rMd = 16.0, rLg = 20.0, rXl = 28.0, rFull = 999.0;
  static BorderRadius brSm = BorderRadius.circular(rSm);
  static BorderRadius brMd = BorderRadius.circular(rMd);
  static BorderRadius brLg = BorderRadius.circular(rLg);
  static BorderRadius brXl = BorderRadius.circular(rXl);
  static BorderRadius brFull = BorderRadius.circular(rFull);

  // ── Alturas ───────────────────────────────────────────────────────────
  static const hPrimary = 56.0, hGhost = 52.0, hInput = 52.0;
  static const hMoodChip = 56.0, hChipSmall = 32.0, hRow = 72.0;
  static const hTabBar = 56.0, hHeader = 56.0, touchMin = 44.0;

  // ── Elevación ─────────────────────────────────────────────────────────
  static const e1 = [BoxShadow(color: Color(0x0F15121C), blurRadius: 8, offset: Offset(0, 2))];
  static const e2 = [BoxShadow(color: Color(0x1A15121C), blurRadius: 20, offset: Offset(0, 6))];
  static const e3 = [BoxShadow(color: Color(0x2415121C), blurRadius: 32, offset: Offset(0, 12))];
  static const eFab = [BoxShadow(color: Color(0x66FF3E7F), blurRadius: 20, offset: Offset(0, 6))];

  // ── Movimiento ────────────────────────────────────────────────────────
  static const mFast = Duration(milliseconds: 150);
  static const mBase = Duration(milliseconds: 200);
  static const mSlow = Duration(milliseconds: 300);
  static const mPulse = Duration(milliseconds: 2400);
}
