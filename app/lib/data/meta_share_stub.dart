import "dart:typed_data";

/// Sustituto del camino de navegador en todo lo que no sea web.
///
/// En móvil nunca se llega aquí: el canal nativo responde. Existe solo para que
/// `meta_share.dart` pueda importar condicionalmente sin que la compilación a
/// Android o iOS arrastre `dart:js_interop`, que ahí no existe.
Future<String> compartirEnNavegador({
  required Uint8List bytes,
  required String nombre,
  required String contentType,
  String texto = "",
}) async => "noSoportado";
