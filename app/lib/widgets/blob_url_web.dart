import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:typed_data';

/// `URL.createObjectURL(new Blob([bytes], {type}))`.
///
/// Mismo camino que ya usa `data/meta_share_web.dart` para compartir ficheros:
/// interoperabilidad a pelo con `dart:js_interop`, sin paquetes de por medio.
String? urlDeBytes(Uint8List bytes, String contentType) {
  try {
    final opciones = JSObject()..['type'] = contentType.toJS;
    final bloque = (globalContext['Blob'] as JSFunction).callAsConstructor<JSObject>(
      <JSAny>[bytes.toJS].toJS,
      opciones,
    );
    final url = globalContext['URL'] as JSObject;
    return url.callMethod<JSString>('createObjectURL'.toJS, bloque).toDart;
  } catch (_) {
    return null;
  }
}

void soltarUrl(String? url) {
  if (url == null || !url.startsWith('blob:')) return;
  try {
    (globalContext['URL'] as JSObject).callMethod<JSAny?>('revokeObjectURL'.toJS, url.toJS);
  } catch (_) {
    // Soltar una URL que ya no está no es un problema.
  }
}
