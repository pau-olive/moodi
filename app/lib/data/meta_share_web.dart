import "dart:js_interop";
import "dart:js_interop_unsafe";
import "dart:typed_data";

/// Compartir la imagen desde el navegador.
///
/// **En web NO se puede compartir a historias de Instagram ni de Facebook.** El
/// flujo *Sharing to Stories* de Meta es un intent de Android y un esquema de
/// URL de iOS: las dos cosas necesitan la app instalada y sistema operativo
/// debajo. Desde una pestaña no hay equivalente, ni oficial ni por la puerta de
/// atrás, y no lo va a haber: es el propio sistema el que le pasa el fichero a
/// la app de Meta. Así que aquí se hace lo único que sí existe:
///
/// 1. **Web Share API nivel 2** (`navigator.share` con `files`), que en Android
///    abre el menú de compartir del sistema y ahí sí aparece Instagram — pero
///    como "compartir una imagen", no como "poner esto de fondo en tu historia",
///    y el usuario elige destino. En iOS Safari abre la hoja de compartir. En
///    escritorio casi ningún navegador lo admite con ficheros.
/// 2. Si no hay Web Share, **descargar el PNG**. No es compartir; es darle al
///    usuario el fichero para que lo suba él. Que la pantalla lo diga así.
///
/// Se habla con el navegador por `dart:js_interop` a pelo, sin `package:web` ni
/// ningún paquete: son cuatro llamadas y así no entra una dependencia nueva (y
/// con ella el `flutter clean` obligatorio que cuenta el README).
///
/// Devuelve `"compartido"`, `"descargado"` o `"cancelado"`.
Future<String> compartirEnNavegador({
  required Uint8List bytes,
  required String nombre,
  required String contentType,
  String texto = "",
}) async {
  final bloque = _blob(bytes, contentType);
  final navegador = globalContext["navigator"] as JSObject;

  // `canShare` es obligatorio antes de `share`: pasar ficheros a un navegador
  // que no los admite lanza una excepción en vez de devolver false.
  if (navegador.has("share") && navegador.has("canShare")) {
    final datos = JSObject();
    datos["files"] = <JSAny>[_file(bloque, nombre, contentType)].toJS;
    if (texto.isNotEmpty) {
      datos["text"] = texto.toJS;
      datos["title"] = texto.toJS;
    }
    if (navegador.callMethod<JSBoolean>("canShare".toJS, datos).toDart) {
      try {
        await navegador.callMethod<JSPromise<JSAny?>>("share".toJS, datos).toDart;
        return "compartido";
      } catch (e) {
        // Cerrar el menú sin elegir nada llega como `AbortError`, y eso no es un
        // fallo. Cualquier otra cosa (Safari fuera de un gesto del usuario,
        // permisos) cae al plan B de abajo en vez de dejar al usuario a medias.
        if (e.toString().contains("AbortError")) return "cancelado";
      }
    }
  }

  _descargar(bloque, nombre);
  return "descargado";
}

/// `new Blob([bytes], {type})`.
JSObject _blob(Uint8List bytes, String contentType) {
  final opciones = JSObject()..["type"] = contentType.toJS;
  return (globalContext["Blob"] as JSFunction).callAsConstructor<JSObject>(
    <JSAny>[bytes.toJS].toJS,
    opciones,
  );
}

/// `new File([blob], nombre, {type})`. El Web Share API exige `File`, no `Blob`:
/// necesita un nombre para enseñárselo a la app de destino.
JSObject _file(JSObject bloque, String nombre, String contentType) {
  final opciones = JSObject()..["type"] = contentType.toJS;
  return (globalContext["File"] as JSFunction).callAsConstructor<JSObject>(
    <JSAny>[bloque].toJS,
    nombre.toJS,
    opciones,
  );
}

/// Descarga clásica: un `<a download>` con una URL de blob y un clic sintético.
void _descargar(JSObject bloque, String nombre) {
  final url = globalContext["URL"] as JSObject;
  final href = url.callMethod<JSString>("createObjectURL".toJS, bloque).toDart;
  final doc = globalContext["document"] as JSObject;
  final ancla = doc.callMethod<JSObject>("createElement".toJS, "a".toJS)
    ..["href"] = href.toJS
    ..["download"] = nombre.toJS;
  ancla.callMethod<JSAny?>("click".toJS);
  // Liberar la URL, pero no en el mismo tick: revocarla antes de que el
  // navegador haya empezado a escribir el fichero cancela la descarga.
  Future<void>.delayed(const Duration(seconds: 30), () {
    url.callMethod<JSAny?>("revokeObjectURL".toJS, href.toJS);
  });
}
