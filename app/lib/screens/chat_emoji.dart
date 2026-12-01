part of 'chat.dart';

/// Los STICKERS del chat: emojis de verdad.
///
/// ── Por qué salían cuadraditos y cómo se arregla ─────────────────────────
///
/// moodi se sirve como web y se dibuja con CanvasKit, que **no usa las fuentes
/// del sistema**: se lleva las suyas (Poppins y las del editor de historias) y
/// ninguna tiene glifos de emoji, así que 👋 🎉 😊 salían como el cuadradito
/// del carácter que no existe. En Android y en iOS no pasaba —esos sí tienen su
/// fuente de emoji— y por eso el mismo sticker se veía bien en el móvil y roto
/// en el navegador.
///
/// El arreglo es **la causa, no el síntoma**: la app embarca una fuente de
/// emoji, `NotoColorEmoji` (Google, licencia SIL Open Font, uso comercial
/// permitido — ver `assets/fonts/OFL-NotoColorEmoji.txt`). Un intento anterior
/// cambió los emojis por círculos dibujados; se veían, sí, pero ya no eran
/// emojis, y eso no era lo que se pedía.
///
/// **Va SUBSETEADA.** La fuente entera son 10,6 MB y eso se paga en cada carga
/// de la web. La que viaja lleva sólo los emojis que esta app usa de verdad
/// (los de aquí abajo más los de los moods), y pesa unos pocos KB. Se regenera
/// con `tools/emoji-subset.sh`, que **lee los emojis de este mismo fichero**:
/// añadir uno a `kEmojisMoodi` y volver a correr el script es todo el
/// procedimiento — no hay una segunda lista que se pueda quedar vieja.
///
/// ── Cómo se usa ──────────────────────────────────────────────────────────
///
/// Los estilos de `tokens.dart` fijan `fontFamily: 'Poppins'`, y una familia
/// explícita gana a la de la app: por eso el texto que puede llevar emoji pide
/// la fuente a mano con [estiloEmoji]. Para el texto que NO fija familia basta
/// con el `fontFamilyFallback` del tema (`core/theme.dart`).

/// El estilo de cualquier texto que pueda llevar un emoji.
///
/// `fontFamilyFallback` y no `fontFamily`: así las letras las sigue poniendo
/// Poppins y sólo los caracteres que Poppins no tiene —los emojis— caen en
/// NotoColorEmoji. Con `fontFamily` a secas, un "¡Hola 👋!" saldría entero con
/// la fuente de emoji.
TextStyle estiloEmoji([TextStyle? base]) =>
    (base ?? const TextStyle()).copyWith(fontFamilyFallback: const ['NotoColorEmoji']);

/// El catálogo de stickers de moodi.
///
/// Los seis primeros son los de los moods, en el mismo orden que la rejilla de
/// Home: son los de la casa y por eso abren la lista. Detrás, un juego general
/// para que el selector sirva de algo — antes eran seis y nada más.
///
/// **Sólo emojis de un código o con `FE0F`**: nada de secuencias con ZWJ
/// (familias, banderas, tonos de piel). No es purismo — el subsetting de una
/// fuente de bitmaps las trata aparte y una secuencia mal recortada sale como
/// dos emojis sueltos, que es peor que no tenerla.
const kEmojisMoodi = <String>[
  // Los seis moods.
  '👋', '🎉', '😊', '🍸', '🌙', '🚫',
  // Caras.
  '😀', '😃', '😄', '😁', '😆', '😅', '🤣', '😂', '🙂', '🙃',
  '😉', '😌', '😍', '🥰', '😘', '😗', '😜', '🤪', '🤗', '🤔',
  '🤨', '😐', '😏', '😒', '😴', '🤤', '😎', '🥳', '🤩', '😭',
  '😢', '😤', '😡', '🥺', '😱', '🤯', '😳', '🥵', '🥶', '🤒',
  // Manos y gestos.
  '👍', '👎', '👏', '🙌', '🤝', '✌️', '🤞', '🙏', '💪', '👀',
  '🤙', '🫶', '👉', '👈',
  // Corazones y señales.
  '❤️', '🧡', '💛', '💚', '💙', '💜', '🖤', '🤍', '💔', '💕',
  '💖', '💗', '💘', '💯', '✨', '⭐', '🌟', '🔥', '💫', '❗',
  // Fiesta y salir.
  '🥂', '🍻', '🍺', '🍷', '🍹', '🎈', '🎁', '🎂', '🕺', '💃',
  '🎶', '🎵', '🎧', '🪩', '🎤',
  // Comer.
  '🍕', '🍔', '🍟', '🌮', '🍣', '🍦', '🍩', '☕', '🍫', '🍿',
  // Fuera de casa.
  '☀️', '🌈', '🌊', '⚽', '🏀', '🚗', '✈️', '📸', '💬', '🏠',
  // Bichos y otros.
  '👻', '💀', '🤖', '😈', '🦄', '🐶', '🐱', '🌵', '🍀', '🎯',
];

/// ¿Este mensaje es SÓLO un emoji (o dos)? Entonces se pinta grande y sin
/// burbuja, como hace cualquier chat con un emoji suelto.
///
/// El corte por `0x2100` deja fuera letras, números y puntuación pero deja
/// dentro los símbolos y los emojis; `FE0F` y `200D` entran porque son las
/// piezas invisibles que acompañan a algunos.
bool _esStickerEmoji(String s) {
  final t = s.trim();
  if (t.isEmpty || t.length > 8) return false;
  return t.runes.every((r) => r > 0x2100 || r == 0xFE0F || r == 0x200D);
}

/// Hoja de stickers del compositor: el catálogo entero, con los seis de moodi
/// arriba del todo.
class _HojaStickers extends StatelessWidget {
  const _HojaStickers();

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    return Padding(
      padding: T.screenPad,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(t.chatStickersTitle, style: T.title),
          const SizedBox(height: T.s3),
          // Alto fijo y scroll dentro: el catálogo no cabe en pantalla y una
          // hoja que crece hasta taparlo todo no deja ver el hilo de detrás.
          SizedBox(
            height: 320,
            child: SingleChildScrollView(
              child: Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final e in kEmojisMoodi)
                    Semantics(
                      button: true,
                      label: e,
                      child: GestureDetector(
                        onTap: () {
                          HapticFeedback.selectionClick();
                          Navigator.of(context).pop(e);
                        },
                        behavior: HitTestBehavior.opaque,
                        child: SizedBox(
                          width: 52,
                          height: 52,
                          child: Center(
                            child: Text(e, style: estiloEmoji(const TextStyle(fontSize: 30))),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: T.s2),
        ],
      ),
    );
  }
}

/// Abre la hoja de stickers y devuelve el emoji elegido, o `null` si se cerró
/// sin elegir nada.
Future<String?> elegirSticker(BuildContext context) => showMSheet<String>(context, (_) => const _HojaStickers());
