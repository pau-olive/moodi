import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'mood.dart';
import 'mood_propio.dart';
import 'tokens.dart';

/// **El color de acento de una pantalla sale del mood.**
///
/// Lo pidió el dueño para tres sitios a la vez —la cabecera de Home, la
/// pantalla de elegir mood y el perfil—, así que se resuelve UNA vez y aquí.
/// Tres copias de esta regla son tres sitios donde se puede desviar, y en
/// cuanto se desvían la app deja de tener un color por mood y pasa a tener
/// tres tonos parecidos según la pantalla.
///
/// ── Por qué no vale con `mood.solid` ──────────────────────────────────────
/// Porque `solid` es un color de MARCA, no un color de fondo de botón. Los seis
/// no pesan lo mismo: sobre el morado de Fiesta el texto blanco se lee, pero
/// sobre el ámbar de Buen rollo (#F4B740) el blanco da 1,9:1 — o sea, no se lee.
/// La maqueta enseña Fiesta y Chill, que son los dos cómodos; el ámbar, el
/// naranja y el gris son los que rompen, y son la mitad del catálogo.
///
/// Así que hay dos acentos y cada uno para lo suyo:
///
///  · [acentoTinte] y [acentoBorde] pintan **sobre blanco** (fondos suaves,
///    bordes, el cuadradito del emoji). Ahí `soft` y `solid` valen tal cual.
///  · [acentoRelleno] pinta **debajo de texto blanco** (el botón de guardar,
///    el círculo del check). Ahí se comprueba el contraste de verdad y, si el
///    color de marca no llega, se usa el tono oscuro del mood (`on`), que es el
///    mismo color en oscuro y sí llega en los seis.
///
/// El resultado es que la pantalla responde al mood —que es lo que se pedía—
/// sin que ningún mood se quede con el texto ilegible.
extension AcentoMood on Mood {
  /// Fondo suave sobre blanco: la tarjeta seleccionada, el cuadrado del emoji.
  Color get acentoTinte => soft;

  /// El borde y el texto de acento sobre blanco.
  Color get acentoBorde => solid;

  /// Relleno para poner TEXTO BLANCO encima. Ver la nota de arriba.
  ///
  /// **Hoy los seis caen al tono oscuro**, medido: el blanco sobre `solid` da
  /// 4,38:1 en el mejor caso (Fiesta) y 1,80:1 en el peor (Buen rollo), y
  /// ninguno llega a 4,5. Sobre `on` van de 4,83:1 (No molestar) a 8,87:1
  /// (Fiesta). O sea que el resultado práctico es "el tono oscuro del mood",
  /// que además sale consistente en los seis en vez de vivo en dos y apagado
  /// en cuatro.
  ///
  /// La comprobación se queda igualmente, y no es adorno: en cuanto alguien
  /// añada un mood con un `solid` oscuro —o retoque la paleta—, ese mood
  /// conserva su color de marca sin que haya que acordarse de nada.
  Color get acentoRelleno => _legibleEnBlanco(solid) ? solid : on;
}

/// Lo mismo para un mood que se ha inventado el usuario.
///
/// Un mood propio no tiene color propio en el modelo: hereda el de su familia
/// (`base`), que es lo que ya hacen su chip y su bola. Se resuelve aquí para
/// que quien pinte no tenga que saber esa regla —y para que el día que un mood
/// propio tenga color de verdad, se cambie en un sitio.
extension AcentoMoodPropio on MoodPropio {
  Mood get acentoMood => base;
}

/// ¿Se lee texto blanco encima de este color?
///
/// Es el contraste de la WCAG, con el umbral en 4,5:1 (texto normal). No se
/// baja a 3:1 "porque el texto del botón es grande": el mismo relleno se usa
/// en el círculo del check, que es un icono de 15 px.
bool _legibleEnBlanco(Color c) => _contraste(c, T.white) >= 4.5;

double _contraste(Color a, Color b) {
  final la = _luminancia(a), lb = _luminancia(b);
  final claro = math.max(la, lb), oscuro = math.min(la, lb);
  return (claro + 0.05) / (oscuro + 0.05);
}

/// Luminancia relativa (WCAG 2.x).
double _luminancia(Color c) {
  double canal(double v) {
    final s = v;
    return s <= 0.03928 ? s / 12.92 : math.pow((s + 0.055) / 1.055, 2.4).toDouble();
  }

  return 0.2126 * canal(c.r) + 0.7152 * canal(c.g) + 0.0722 * canal(c.b);
}
