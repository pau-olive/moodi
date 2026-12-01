// `services` ya reexporta Uint8List, asi que dart:typed_data sobra.
import "package:flutter/services.dart";

// El camino del navegador va aparte porque necesita `dart:js_interop`, que solo
// existe compilando a web. La condición elige la implementación de verdad y en
// móvil se queda el stub, que no compila ni una línea de JS.
import "meta_share_stub.dart" if (dart.library.js_interop) "meta_share_web.dart";

/// A dónde va la historia. Instagram y Facebook son dos apps distintas con dos
/// intents distintos, aunque el flujo sea calcado.
enum DestinoHistoria { instagram, facebook }

/// Qué ha pasado al intentar compartir. Se devuelve en vez de lanzar porque
/// ninguno de estos casos es un error del programa: son estados normales que la
/// pantalla tiene que saber contar (no tienes Instagram, no hay App ID…).
enum ResultadoCompartir {
  /// Se le ha pasado a la app de Meta y ha abierto su editor de historias.
  compartido,

  /// Web: no hay forma de abrir el editor de historias, así que se ha usado el
  /// menú de compartir del navegador (Web Share API) con la imagen adjunta.
  compartidoGenerico,

  /// Web sin Web Share API (o escritorio): la imagen se ha descargado y el
  /// usuario tendrá que subirla a mano.
  descargado,

  /// El usuario ha cerrado el menú sin elegir nada.
  cancelado,

  /// La app de destino no está instalada en el móvil.
  appNoInstalada,

  /// Falta el App ID de Meta al compilar. Sin él Instagram enseña "la app desde
  /// la que compartes no admite compartir en historias", así que ni se intenta.
  sinAppId,

  /// Plataforma sin ningún camino posible (por ejemplo, escritorio).
  noSoportado,
}

/// Compartir una imagen a las **historias** de Instagram y de Facebook.
///
/// **Qué es esto y qué no es.** Meta no deja publicar una historia por API sin
/// que el usuario la vea: lo que hay es el flujo *Sharing to Stories*, que abre
/// la app de Instagram o de Facebook con nuestra imagen ya puesta de fondo y es
/// el usuario quien decide publicarla. Eso es exactamente lo que hace esta
/// clase. En Android es un intent implícito y en iOS un esquema de URL con el
/// portapapeles; ver `docs/instagram-facebook.md` para las fuentes, los
/// requisitos de Meta y por qué en web no se puede.
///
/// **Hace falta un App ID de Meta**, obligatorio desde enero de 2023. Se pasa al
/// compilar para no meterlo en el repositorio ni depender de una llamada:
///
/// ```
/// flutter build apk --dart-define=MOODI_META_APP_ID=1234567890
/// ```
///
/// **Cómo se usa desde la pantalla de compartir (S73).** La tarjeta 9:16 ya se
/// renderiza a PNG con un `RepaintBoundary`; esos bytes son justo lo que hay que
/// pasar aquí:
///
/// ```dart
/// final r = await MetaShare.aHistoria(
///   fondo: pngDeLaTarjeta,          // Uint8List, 1080×1920 va perfecto
///   destino: DestinoHistoria.instagram,
/// );
/// if (r == ResultadoCompartir.appNoInstalada) { /* esconder el botón */ }
/// ```
///
/// Y para saber **antes de pintar** si el botón de Instagram tiene sentido:
///
/// ```dart
/// final hay = await MetaShare.hayApp(DestinoHistoria.instagram);
/// ```
class MetaShare {
  MetaShare._();

  static const _canal = MethodChannel("moodi/meta_share");

  /// App ID de Meta. Vacío = no configurado (ver la nota de arriba).
  static const appId = String.fromEnvironment("MOODI_META_APP_ID");

  /// Fondo por defecto del editor de historias cuando la imagen no llena la
  /// pantalla. Es el gris que usa Meta de serie, así no se ve un salto.
  static const _colorFondo = "#222222";

  /// ¿Se puede compartir a historias de verdad a este destino?
  ///
  /// Devuelve `true` solo si estamos en Android/iOS, la app de Meta está
  /// instalada y hay App ID. En web siempre `false`: no existe manera de abrir
  /// el editor de historias desde el navegador, y fingir que sí es peor que
  /// decirlo.
  static Future<bool> hayApp(DestinoHistoria destino) async {
    if (appId.isEmpty) return false;
    try {
      final r = await _canal.invokeMethod<bool>("hayApp", {"destino": destino.name});
      return r ?? false;
    } on MissingPluginException {
      // Web y cualquier plataforma sin el canal nativo.
      return false;
    } on PlatformException {
      return false;
    }
  }

  /// Manda `fondo` a las historias del destino.
  ///
  /// - [fondo]: la imagen de la tarjeta, PNG o JPEG. Meta pide 9:16 (mínimo
  ///   720×1280); lo que se salga de esa proporción lo rellena con el degradado.
  /// - [pegatina]: capa opcional encima del fondo, que el usuario puede mover y
  ///   escalar. Recomendado 640×480. Si va sola (sin fondo útil) el editor pone
  ///   el degradado de [colorArriba]/[colorAbajo] detrás.
  /// - [enlace]: enlace de atribución ("Ver más"). **Ojo**: Instagram solo lo
  ///   respeta si Meta ha aprobado la app para poner enlaces; si no, lo ignora
  ///   sin avisar. Por eso es opcional y no se pasa por defecto.
  ///
  /// En web no intenta nada de Meta: prueba el menú de compartir del navegador
  /// con el fichero adjunto y, si el navegador no lo admite, descarga el PNG.
  static Future<ResultadoCompartir> aHistoria({
    required Uint8List fondo,
    required DestinoHistoria destino,
    String contentType = "image/png",
    Uint8List? pegatina,
    String colorArriba = _colorFondo,
    String colorAbajo = _colorFondo,
    String? enlace,
    String textoAlCompartir = "¡Encuéntrame en moodi!",
  }) async {
    if (appId.isEmpty) {
      // En móvil esto sería un fallo de configuración; en web da igual porque
      // el camino nativo no existe. Se distingue por el resultado del fallback.
      final web = await _fallback(fondo, contentType, textoAlCompartir);
      return web == ResultadoCompartir.noSoportado ? ResultadoCompartir.sinAppId : web;
    }
    try {
      final ok = await _canal.invokeMethod<bool>("aHistoria", {
        "destino": destino.name,
        "appId": appId,
        "fondo": fondo,
        "contentType": contentType,
        "pegatina": pegatina,
        "colorArriba": colorArriba,
        "colorAbajo": colorAbajo,
        "enlace": enlace,
      });
      return ok == true ? ResultadoCompartir.compartido : ResultadoCompartir.appNoInstalada;
    } on MissingPluginException {
      return _fallback(fondo, contentType, textoAlCompartir);
    } on PlatformException {
      return _fallback(fondo, contentType, textoAlCompartir);
    }
  }

  /// Compartir la imagen por el menú del sistema (WhatsApp, correo, lo que haya).
  /// Es lo que necesita el destino "WhatsApp" de S73, y también el plan B cuando
  /// [aHistoria] dice que no hay app de Meta.
  ///
  /// ```dart
  /// await MetaShare.compartirImagen(bytes: pngDeLaTarjeta, texto: "¡Encuéntrame en moodi!");
  /// ```
  static Future<ResultadoCompartir> compartirImagen({
    required Uint8List bytes,
    String contentType = "image/png",
    String texto = "",
  }) async {
    try {
      final ok = await _canal.invokeMethod<bool>("compartirImagen", {
        "bytes": bytes,
        "contentType": contentType,
        "texto": texto,
      });
      return ok == true ? ResultadoCompartir.compartido : ResultadoCompartir.cancelado;
    } on MissingPluginException {
      return _fallback(bytes, contentType, texto);
    } on PlatformException {
      return _fallback(bytes, contentType, texto);
    }
  }

  /// Camino de web (y de cualquier plataforma sin canal nativo).
  static Future<ResultadoCompartir> _fallback(Uint8List bytes, String contentType, String texto) async {
    final r = await compartirEnNavegador(
      bytes: bytes,
      nombre: "moodi-${DateTime.now().millisecondsSinceEpoch}.${contentType == "image/jpeg" ? "jpg" : "png"}",
      contentType: contentType,
      texto: texto,
    );
    return switch (r) {
      "compartido" => ResultadoCompartir.compartidoGenerico,
      "descargado" => ResultadoCompartir.descargado,
      "cancelado" => ResultadoCompartir.cancelado,
      _ => ResultadoCompartir.noSoportado,
    };
  }
}
