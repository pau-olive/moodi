/// **Que las formas no rompan lo que ya hay guardado.**
///
/// Un mood propio se guarda como un puñado de enteros en `users.moodPropio`
/// (`EmojiComp.toMap`), y ese apunte lleva meses escribiéndose sin la clave de
/// la forma. La regla es simple y es la que se prueba aquí: **sin `s` es la
/// pelota**, y la pelota **no escribe `s`**, así que el apunte de un mood de
/// antes sigue saliendo idéntico byte a byte.
import 'package:flutter_test/flutter_test.dart';
import 'package:moodi/core/emoji_builder.dart';

void main() {
  test('un mood guardado ANTES de las formas sigue siendo la pelota', () {
    final viejo = EmojiComp.fromMap({'t': 5, 'o': 3, 'b': 9, 'x': [1, 5]})!;
    expect(viejo.forma, 0);
    // Y al reescribirlo sale el mismo mapa: ni una clave más.
    expect(viejo.toMap(), {'t': 5, 'o': 3, 'b': 9, 'x': [1, 5]});
  });

  test('la `c` del modelo antiguo se sigue IGNORANDO', () {
    // `c` era «forma de la cara» y significaba otra cosa. Si la forma nueva
    // hubiera reutilizado esa clave, estos documentos cambiarían de dibujo.
    final conC = EmojiComp.fromMap({'c': 3, 'f': 2, 't': 1, 'o': 0, 'b': 0, 'x': <int>[]})!;
    expect(conC.forma, 0);
  });

  test('una forma nueva sí viaja, y sólo cuando no es la pelota', () {
    final nuevo = EmojiComp.fromMap({'s': 1, 't': 2, 'o': 1, 'b': 1, 'x': <int>[]})!;
    expect(nuevo.forma, 1);
    expect(nuevo.toMap()['s'], 1);
    expect(const EmojiComp().toMap().containsKey('s'), isFalse);
  });

  test('un índice imposible se satura en vez de dejar un hueco', () {
    expect(EmojiComp.fromMap({'s': 99, 't': 0, 'o': 0, 'b': 0, 'x': <int>[]})!.forma, kEmojiFormas - 1);
    expect(EmojiComp.fromMap({'s': -4, 't': 0, 'o': 0, 'b': 0, 'x': <int>[]})!.forma, 0);
  });

  test('cada forma tiene su emoji de respaldo, y la pelota no lo pisa', () {
    expect(emojiAproximado(const EmojiComp(forma: 1)), '💀');
    expect(emojiAproximado(const EmojiComp(forma: 6)), '🔥');
    // La pelota sigue mandando ojos y boca, como siempre.
    expect(emojiAproximado(const EmojiComp(ojos: 3)), '😍');
  });
}
