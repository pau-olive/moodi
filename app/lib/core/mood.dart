import 'package:flutter/material.dart';
import 'emoji_builder.dart';
import 'i18n.dart';
import 'tokens.dart';

/// Los 6 moods. Un mood = un color, siempre (handoff · Design Tokens).
enum Mood {
  conocerGente('conocer_gente', 'Quiero conocer gente', Color(0xFFFF3E7F), Color(0xFFFFE1EC), Color(0xFFB01050), Icons.waving_hand_outlined, '👋'),
  fiesta('fiesta', 'Fiesta', Color(0xFF7C5CFC), Color(0xFFEDE7FF), Color(0xFF4527C7), Icons.celebration_outlined, '🎉'),
  buenRollo('buen_rollo', 'Buen rollo', Color(0xFFF4B740), Color(0xFFFDF0D2), Color(0xFF6B4A00), Icons.sentiment_satisfied_outlined, '😊'),
  after('after', 'After', Color(0xFFFF8A3D), Color(0xFFFFE9D6), Color(0xFFB85300), Icons.local_bar_outlined, '🍹'),
  relax('relax', 'Relax', Color(0xFF4DA3FF), Color(0xFFDCE8FF), Color(0xFF2456C7), Icons.nightlight_outlined, '🌙'),
  noMolestar('no_molestar', 'No molestar', Color(0xFF9AA0A6), Color(0xFFF1F2F4), Color(0xFF6B7280), Icons.do_not_disturb_alt_outlined, '🚫');

  const Mood(this.key, this.label, this.solid, this.soft, this.on, this.icon, this.emoji3d);

  final String key;

  /// Etiqueta en castellano, la de origen. **No se pinta**: para la pantalla
  /// está `etiqueta(t)`, que es la traducida. Se queda aquí porque el enum se
  /// construye en tiempo de compilación y una constante no puede depender del
  /// idioma; sirve de respaldo y de referencia para quien lea el código.
  final String label;

  /// Anillo del avatar y chip activo.
  final Color solid;

  /// Fondo del chip pequeño.
  final Color soft;

  /// Texto e icono sobre `soft`.
  final Color on;

  /// El pictograma plano de Material con el que nacieron los seis moods.
  ///
  /// **Se va**: la cara de un mood es ahora `emoji3d`. Se queda mientras queden
  /// pantallas por pasar (inventario en el resumen del encargo), para no dejar
  /// medio producto sin dibujo por el camino. Cuando no lo use nadie, fuera.
  final IconData icon;

  /// La cara del mood: un emoji 3D del catalogo de `assets/moods3d/`.
  ///
  /// Por que un emoji y no el icono de linea: desde que el usuario puede
  /// hacerse su propio mood —una bola compuesta o un emoji del catalogo—, un
  /// icono gris de un solo trazo al lado de una bola con volumen se lee como
  /// dos idiomas en la misma pantalla. Con esto, **donde se vea un mood se ve
  /// un emoji**, sea de la app o de quien lo escribio.
  ///
  /// El color NO viene de aqui: cada mood conserva `solid`/`soft`/`on`, que es
  /// lo que da lectura al mapa y a los chips. El emoji sustituye al pictograma,
  /// nunca al color (por eso el confeti va sobre morado y la copa sobre
  /// naranja, y no al reves).
  ///
  /// Los seis estan en el catalogo, asi que ninguno cae al glifo de la fuente
  /// —que en web puede no existir— y ninguno suma peso: el catalogo entero ya
  /// viaja en el paquete y se pide fichero a fichero al pintarlo.
  final String emoji3d;

  /// El único mood que oculta de Cerca.
  bool get hides => this == Mood.noMolestar;

  /// Los dos moods que ocupan las dos columnas de la rejilla de Home.
  bool get fullWidth => this == Mood.conocerGente || this == Mood.noMolestar;

  static Mood? fromKey(String? k) {
    if (k == null) return null;
    for (final m in Mood.values) {
      if (m.key == k) return m;
    }
    return null;
  }
}

/// Etiqueta traducida del mood.
///
/// Es un método y no un campo **a propósito**: el enum es `const` y se
/// construye en tiempo de compilación, donde no hay `BuildContext` ni idioma
/// elegido. La traducción tiene que entrar desde fuera, y por eso todas las
/// pantallas llaman a `m.etiqueta(context.t)` (ver docs/i18n.md).
extension MoodEtiquetaCorta on Mood {
  /// Para las pastillas en fila, donde la etiqueta larga no cabe.
  String etiquetaCorta(AppLocalizations t) =>
      this == Mood.conocerGente ? t.moodShortConocerGente : etiqueta(t);
}

extension MoodEtiqueta on Mood {
  String etiqueta(AppLocalizations t) => switch (this) {
    Mood.conocerGente => t.moodConocerGente,
    Mood.fiesta => t.moodFiesta,
    Mood.buenRollo => t.moodBuenRollo,
    Mood.after => t.moodAfter,
    Mood.relax => t.moodRelax,
    Mood.noMolestar => t.moodNoMolestar,
  };
}

/// Etiquetas secundarias de "Más moods" — sin color propio (handoff · S10).
///
/// **Van en castellano y no se traducen**: no son texto de pantalla, son las
/// claves con las que `estados.dart` busca en el catálogo, y el texto elegido
/// se guarda tal cual en `users.currentEstado`. Ver docs/i18n.md §6.
const extraMoods = <String>[
  'Con mis amigos',
  'Cumpleaños',
  'Solo mirando',
  'Me voy en breve',
  'Haciendo fotos',
];

/// Los tres tramos, en metros. Es LA lista: la que se pinta en cada fila, la
/// que ofrece el filtro de Cerca y la que dibuja los anillos del radar.
/// Mientras sean la misma, el filtro no puede contradecir a lo que se lee
/// debajo de cada nombre.
///
/// **50 / 200 / 500** y no un reparto proporcional del antiguo 20/35/50:
///  - 50 m es "el mismo sitio" (el local, la plaza) y es además el alcance
///    realista del Bluetooth, así que el tramo corto y la detección por aire
///    hablan de lo mismo en vez de contradecirse.
///  - 200 m es "a la vuelta de la esquina" (dos manzanas del Eixample).
///  - 500 m es "el barrio", el radio máximo del producto.
/// Un tramo corto de 200 m habría hecho que dos personas en la misma barra
/// leyeran "a 200 m", que es justo lo contrario de lo que promete moodi.
/// Cuatro y no tres: con 50/200/500, en un radio de 500 m media lista decía
/// "a 50 m" y la otra media "a 200 m". Sigue sin darse la distancia exacta
/// —eso es la promesa— pero se distingue quién está en la puerta de quién
/// está a dos calles.
const kTramosDistancia = <double>[50, 150, 300, 500];

/// Buckets de distancia: 50 / 200 / 500 m. Nunca la posición exacta.
///
/// Reciben el `AppLocalizations` por el mismo motivo que `Mood.etiqueta`: son
/// funciones puras, sin contexto del que sacar el idioma.
String distanceBucket(AppLocalizations t, double meters) =>
    t.distanceBucketShort(distanceBucketMeters(meters).round());

String distanceBucketLong(AppLocalizations t, double meters) =>
    t.distanceBucketLong(distanceBucketMeters(meters).round());

/// El tramo en el que cae una distancia. Filtrar por esto —y no por los metros
/// crudos— es lo que hace que "a menos de 50 m" signifique lo mismo arriba y
/// abajo. Y de paso no se filtra por un dato que el producto promete no dar.
/// Se deriva de `kTramosDistancia` para que no puedan separarse nunca.
double distanceBucketMeters(double meters) {
  for (final t in kTramosDistancia) {
    if (meters < t) return t;
  }
  return kTramosDistancia.last;
}

/// Anillo del radar: 0 (interior) · 1 · 2 (exterior).
int distanceRing(double meters) {
  for (var i = 0; i < kTramosDistancia.length; i++) {
    if (meters < kTramosDistancia[i]) return i;
  }
  return kTramosDistancia.length - 1;
}

/// El amanecer que cierra el día del mood (las 06:00 locales que vienen).
DateTime moodDawn(DateTime from) {
  var dawn = DateTime(from.year, from.month, from.day, 6);
  if (!dawn.isAfter(from)) dawn = dawn.add(const Duration(days: 1));
  return dawn;
}

/// Caduca a las 8 h o al amanecer (06:00 local), lo que ocurra antes.
DateTime moodExpiry(DateTime from) {
  final plus8 = from.add(const Duration(hours: 8));
  final dawn = moodDawn(from);
  return plus8.isBefore(dawn) ? plus8 : dawn;
}

/// Ángulo del radar: hash estable del uid. Decorativo — jamás derivado de
/// coordenadas, para que no se pueda triangular a nadie.
double radarAngle(String uid) {
  var h = 0;
  for (final c in uid.codeUnits) {
    h = (h * 31 + c) & 0x7fffffff;
  }
  return (h % 3600) / 3600 * 2 * 3.141592653589793;
}

/// Iniciales para el marcador de foto (las fotos reales faltan en el handoff).
String initials(String name) => name.trim().isEmpty ? '?' : name.trim()[0].toUpperCase();

Color avatarTint(Mood? m) => m?.soft ?? T.gray100;

/// La cara del mood, pintada en 3D.
///
/// Es la sustituta de `Icon(m.icon, ...)`. Pasa por `EmojiMoodOTexto` y no por
/// `Emoji3D` a pelo **a proposito**: en las mismas listas conviven moods de la
/// app y moods propios, y asi los dos salen del mismo sitio y con la misma
/// compensacion de tamano. Un mood de la app y uno inventado se ven iguales de
/// grandes en la misma fila, que es justo lo que se estaba rompiendo.
///
/// `size` es el tamano del dibujo, en la misma escala que el `size` de un
/// `Icon`: `MoodEmoji3D(m, size: 20)` ocupa lo que ocupaba `Icon(m.icon,
/// size: 20)`.
class MoodEmoji3D extends StatelessWidget {
  const MoodEmoji3D(this.mood, {super.key, this.size = 20});

  final Mood mood;
  final double size;

  @override
  Widget build(BuildContext context) =>
      EmojiMoodOTexto(comp: null, emoji: mood.emoji3d, size: size);
}
