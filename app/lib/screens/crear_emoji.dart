import 'package:flutter/material.dart';

import '../core/emoji_builder.dart';
import '../core/i18n.dart';
import '../core/tokens.dart';

/// **El creador de la bola.**
///
/// Es un widget y no una pantalla suya a propósito: se monta dentro de la hoja
/// de crear el mood, debajo de la vista previa, para que **la bola y la frase
/// se vean juntas mientras se componen**. Sacarlo a otra pantalla obligaría a
/// ir y volver para saber si lo que has montado pega con lo que has escrito,
/// que es justo lo que hay que decidir.
///
/// ── Veinticuatro formas, no una ──────────────────────────────────────────
/// La primera pestaña es **la forma**: pelota, calavera, fantasma, corazón,
/// estrella, luna, llama, gota, flor, nube, gema, hoja, galleta, montaña, rayo,
/// bocadillo, seta, cohete, cactus, casa, pin, pez, chispa o cucurucho. Va la
/// primera porque es la decisión gorda —lo que se ve de un mood a tamaño de
/// mapa es la silueta, no la expresión— y porque entrar en el creador y ver la
/// rejilla llena de siluetas distintas es lo que invita a trastear; abriendo
/// por «Color», la variedad no se descubría.
///
/// La rejilla **se desborda hacia abajo, no hacia los lados** (`Wrap`, que es
/// lo que ya había): con veinticuatro casillas de 58 px salen cuatro o cinco
/// filas, y la hoja ya se desplaza en vertical. Nada que arrastrar en
/// horizontal, que es la regla de esta pantalla desde que la fila de pestañas
/// dejó de moverse con el ratón.
///
/// Debajo de la vista previa grande está [VistaPreviaMapa]: el mismo mood, a
/// los tamaños a los que se pinta **de verdad** en el mapa. Es la parte
/// aburrida y la que evita el chasco: en el creador todo se ve enorme.
///
/// ── Por qué la bola y sólo la bola ───────────────────────────────────────
/// Hubo una versión con un catálogo de ~430 emojis 3D de apertura y la bola
/// relegada a la octava pestaña. Se ha quitado: elegir de una parrilla de
/// cientos de dibujos que tiene todo el mundo es lo contrario de hacerse un
/// mood **propio**, y con el catálogo delante la bola no se encontraba. El
/// mood de uno se compone; no se busca en una lista.
///
/// El catálogo no desaparece del todo por debajo: los moods que ya se
/// guardaron eligiendo un emoji siguen pintándose con su imagen 3D
/// (`EmojiMoodOTexto` → `Emoji3D`). Lo que ya no hay es **manera de crear uno
/// nuevo así**.
///
/// No guarda nada ni conoce Firestore: recibe la composición y avisa de los
/// cambios. Quien lo usa decide qué hacer con ella.
class ConstructorEmoji extends StatefulWidget {
  const ConstructorEmoji({super.key, required this.valor, required this.onCambia});

  final EmojiComp valor;
  final ValueChanged<EmojiComp> onCambia;

  @override
  State<ConstructorEmoji> createState() => _ConstructorEmojiState();
}

/// Las pestañas, en el orden en que se hace una bola: primero de qué color es,
/// luego lo que la hace expresiva (ojos y boca), y al final lo que se le pega.
/// Son **cuatro**: la forma de la cara y el fondo ya no existen —una pelota no
/// tiene forma que elegir y no cuelga de ningún fondo—, así que las cuatro
/// caben de una en cualquier móvil y no hay que arrastrar la fila.
enum _Pieza { forma, tono, ojos, boca, extras }

class _ConstructorEmojiState extends State<ConstructorEmoji> {
  _Pieza _pieza = _Pieza.tono;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final c = widget.valor;

    String etiqueta(_Pieza p) => switch (p) {
      _Pieza.forma => t.emojiTabShape,
      _Pieza.tono => t.emojiTabSkin,
      _Pieza.ojos => t.emojiTabEyes,
      _Pieza.boca => t.emojiTabMouth,
      _Pieza.extras => t.emojiTabExtras,
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // ── Las pestañas ──────────────────────────────────────────────
        // Cuatro y en una fila fija (`Row`, no `ListView`): al caber todas no
        // hay nada que arrastrar, y una fila que no se mueve se lee de un
        // vistazo. No es un detalle estético: la fila arrastrable que llegó a
        // haber aquí cuando eran ocho pestañas **no se podía mover con el
        // ratón** —con el dedo sí— y la última se quedaba fuera de la pantalla
        // sin manera de llegar a ella. Nada que se arrastre para poder usarse.
        Row(
          children: [
            for (final p in _Pieza.values)
              Expanded(
                child: GestureDetector(
                  key: Key('emoji-tab-${p.name}'),
                  behavior: HitTestBehavior.opaque,
                  onTap: () => setState(() => _pieza = p),
                  child: Container(
                    height: 36,
                    margin: EdgeInsets.only(right: p == _Pieza.values.last ? 0 : 6),
                    decoration: BoxDecoration(
                      color: _pieza == p ? T.pink : T.gray100,
                      borderRadius: T.brFull,
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      etiqueta(p),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: T.caption.copyWith(
                        fontWeight: FontWeight.w600,
                        color: _pieza == p ? T.white : T.gray700,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: T.s3),

        // ── Las piezas de la pestaña abierta ──────────────────────────
        // Cada casilla se pinta con la bola ENTERA y esa pieza cambiada: así se
        // ve cómo va a quedar con la que ya llevas, no la pieza suelta fuera de
        // contexto.
        Wrap(
          spacing: T.s2,
          runSpacing: T.s2,
          children: switch (_pieza) {
            // La forma, con la cara y los accesorios que ya llevas puestos: lo
            // que se decide aquí es «cómo quedaría LO MÍO en una calavera», no
            // cómo es una calavera. Es la única pestaña que no se pinta sobre
            // una pieza neutra, y por eso: cambiar de forma no cambia nada más.
            _Pieza.forma => [
              for (var i = 0; i < kEmojiFormas; i++)
                _Casilla(
                  clave: 'forma-$i',
                  nombre: '${etiqueta(_Pieza.forma)} ${i + 1}',
                  elegida: c.forma == i,
                  onTap: () => widget.onCambia(c.copyWith(forma: i)),
                  child: EmojiMood(c.copyWith(forma: i), size: 46),
                ),
            ],
            _Pieza.tono => [
              for (var i = 0; i < kEmojiTonos; i++)
                _Casilla(
                  clave: 'tono-$i',
                  nombre: '${etiqueta(_Pieza.tono)} ${i + 1}',
                  elegida: c.tono == i,
                  onTap: () => widget.onCambia(c.copyWith(tono: i)),
                  // Sobre la forma que ya llevas, no sobre una bola: con la
                  // calavera y el fantasma el tono se corrige (tiran a hueso y
                  // a sábana), así que una muestra redonda mentiría.
                  child: EmojiMood(c.copyWith(tono: i, extras: const []), size: 46),
                ),
            ],
            _Pieza.ojos => [
              for (var i = 0; i < kEmojiOjos; i++)
                _Casilla(
                  clave: 'ojos-$i',
                  nombre: '${etiqueta(_Pieza.ojos)} ${i + 1}',
                  elegida: c.ojos == i,
                  onTap: () => widget.onCambia(c.copyWith(ojos: i)),
                  child: EmojiMood(c.copyWith(ojos: i, extras: const []), size: 46),
                ),
            ],
            _Pieza.boca => [
              for (var i = 0; i < kEmojiBocas; i++)
                _Casilla(
                  clave: 'boca-$i',
                  nombre: '${etiqueta(_Pieza.boca)} ${i + 1}',
                  elegida: c.boca == i,
                  onTap: () => widget.onCambia(c.copyWith(boca: i)),
                  child: EmojiMood(c.copyWith(boca: i, extras: const []), size: 46),
                ),
            ],
            _Pieza.extras => [
              for (var i = 0; i < kEmojiExtras; i++)
                _Casilla(
                  clave: 'extra-$i',
                  nombre: '${etiqueta(_Pieza.extras)} ${i + 1}',
                  elegida: c.tieneExtra(i),
                  onTap: () => widget.onCambia(c.conExtra(i)),
                  // El accesorio, sobre un cuerpo neutro: con la cara de verdad,
                  // unas gafas de sol y una corona se confundían entre sí. La
                  // forma sí se respeta —una corona no se apoya igual en una
                  // llama que en una bola— porque eso es justo lo que se está
                  // decidiendo.
                  child: EmojiMood(EmojiComp(forma: c.forma, tono: c.tono, extras: [i]), size: 46),
                ),
            ],
          },
        ),
        // El único texto que queda: el tope de accesorios. No es adorno —al
        // llegar a él, tocar el siguiente no hace nada, y sin decirlo eso se
        // lee como que la app está rota.
        if (_pieza == _Pieza.extras) ...[
          const SizedBox(height: 6),
          Text(
            t.emojiExtrasHint(kEmojiMaxExtras),
            style: T.caption.copyWith(fontSize: 12, fontWeight: FontWeight.w400),
          ),
        ],
      ],
    );
  }
}

/// Una casilla del menú. Cuadrada y de 58 —por encima del mínimo táctil de
/// 44— con el borde rosa cuando es la elegida.
///
/// Lleva `Semantics` con nombre y estado porque su contenido es un dibujo:
/// sin etiqueta, un lector de pantalla anuncia diez botones idénticos y sin
/// `selected` no hay forma de saber cuál se lleva puesta. El nombre se compone
/// con la etiqueta de la pestaña, ya traducida, y el número de la pieza: las
/// piezas no tienen nombre propio que traducir —no hay una palabra para "los
/// ojos en espiral" que valga en cinco idiomas— y "Ojos 9" sí se entiende.
class _Casilla extends StatelessWidget {
  const _Casilla({
    required this.clave,
    required this.nombre,
    required this.elegida,
    required this.onTap,
    required this.child,
  });

  final String clave, nombre;
  final bool elegida;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: elegida,
      label: nombre,
      child: GestureDetector(
        key: Key(clave),
        onTap: onTap,
        child: AnimatedContainer(
          duration: T.mFast,
          width: 58,
          height: 58,
          decoration: BoxDecoration(
            color: elegida ? T.pinkWash : T.gray50,
            borderRadius: T.brSm,
            border: Border.all(color: elegida ? T.pink : T.gray200, width: elegida ? 2 : 1),
          ),
          alignment: Alignment.center,
          child: child,
        ),
      ),
    );
  }
}

/// **El mismo mood, a los tamaños a los que se ve de verdad en el mapa.**
///
/// Existe porque el creador miente por naturaleza: ahí el dibujo mide 150 px y
/// en el mapa mide 22-46 (`radar.dart`, `_tamAvatar`), con el dibujo al 50 % de
/// la chapa. Ya pasó una vez —la insignia acababa pintando la bola a 8 px y no
/// se distinguía nada— y la lección es que **el tamaño en el que se juzga un
/// mood no es el tamaño en el que se compone**. Así que se enseña aquí, al
/// lado, mientras se compone: si tu calavera con corona y gafas es una mancha,
/// se ve antes de ponérsela.
///
/// Los tres números no son decorativos: son los extremos y el medio de lo que
/// el mapa pinta de verdad (mínimo alejado, normal, máximo con zoom). Y la
/// chapa se copia tal cual del mapa —círculo blanco con filete del color del
/// mood— para que la comparación sea honesta y no un dibujo sobre blanco.
class VistaPreviaMapa extends StatelessWidget {
  const VistaPreviaMapa(this.comp, {super.key});

  final EmojiComp comp;

  /// Los mismos que `_MapaMoodisState._tamAvatar`: `(34 * escala).clamp(22, 46)`.
  static const _lados = <double>[22, 34, 46];

  @override
  Widget build(BuildContext context) {
    final col = coloresDeBola(comp);
    return Column(
      children: [
        Text(
          context.t.emojiPreviewMap,
          style: T.caption.copyWith(fontSize: 12, fontWeight: FontWeight.w400),
        ),
        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            for (final lado in _lados)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 9),
                child: Container(
                  key: Key('previa-mapa-${lado.round()}'),
                  width: lado,
                  height: lado,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: T.white,
                    shape: BoxShape.circle,
                    border: Border.all(color: col.solid, width: 2),
                    boxShadow: const [
                      BoxShadow(color: Color(0x22241F2E), blurRadius: 4, offset: Offset(0, 2)),
                    ],
                  ),
                  // El 0,5 es el del mapa, no uno elegido aquí: si se cambiara,
                  // esto dejaría de ser una vista previa y pasaría a ser otro
                  // dibujo más.
                  child: EmojiMood(comp, size: lado * 0.5 * 1.4),
                ),
              ),
          ],
        ),
      ],
    );
  }
}
