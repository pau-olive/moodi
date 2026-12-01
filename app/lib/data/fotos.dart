import "dart:convert";
import "dart:typed_data";

import "package:firebase_auth/firebase_auth.dart";
import "package:http/http.dart" as http;
import "package:image_picker/image_picker.dart";

import "../core/backend.dart";
import "../core/entorno.dart";
import "../core/i18n.dart";

/// Qué ha fallado al subir. Es un código y no una frase porque aquí, en la
/// capa de datos, no hay `BuildContext` del que sacar el idioma: la pantalla
/// lo traduce con `mensajeFotoError` justo antes de enseñarlo.
enum FotoErrorTipo { sesion, tipo, tamano, permiso, subida, unaVezGrande }

/// Error de subida que se le puede enseñar al usuario.
class FotoError implements Exception {
  /// `tipo` va con nombre y con valor por defecto para que un `FotoError('…')`
  /// de una sola línea siga compilando: quien no lo ponga cae en el mensaje
  /// genérico de subida en vez de romper la compilación.
  const FotoError(this.mensaje, {this.tipo = FotoErrorTipo.subida});

  final FotoErrorTipo tipo;

  /// Texto en castellano, para los registros y por si alguien lo imprime.
  /// Lo que ve el usuario sale de `mensajeFotoError`.
  final String mensaje;

  @override
  String toString() => mensaje;
}

/// Traduce el error de subida. Vive aquí, al lado del enum, para que añadir un
/// caso nuevo obligue a pasar por este `switch` (que es exhaustivo).
String mensajeFotoError(AppLocalizations t, FotoError e) => switch (e.tipo) {
  FotoErrorTipo.sesion => t.photoErrorSignIn,
  FotoErrorTipo.tipo => t.photoErrorType,
  FotoErrorTipo.tamano => t.photoErrorSize,
  FotoErrorTipo.permiso => t.photoErrorPermission,
  FotoErrorTipo.subida => t.toastPhotoUploadError,
  FotoErrorTipo.unaVezGrande => t.photoErrorOneTimeSize,
};

/// Un fichero ya subido: la ruta dentro del bucket (lo que hay que borrar) y la
/// URL de descarga (lo que se guarda en Firestore y pinta la app).
class FotoSubida {
  const FotoSubida({required this.ruta, required this.url});

  final String ruta, url;
}

/// Una foto elegida en el móvil o en el navegador, ya en memoria.
class FotoElegida {
  const FotoElegida({required this.bytes, required this.contentType});

  final Uint8List bytes;
  final String contentType;
}

/// Almacén de fotos: Cloud Storage (aquí, su emulador) hablado por REST.
///
/// **Por qué a pelo y no con `firebase_storage`.** Es exactamente la trampa que
/// ya cuenta el README para Auth y Functions: el SDK construye la URL del
/// emulador con `http://` a fuego, y con la app servida por HTTPS el navegador
/// tumba la llamada por *mixed content* sin dejar ni un error en pantalla.
/// Functions se esquiva con `httpsCallableFromUrl`; en Storage no hay
/// equivalente, y parchear otro paquete en `vendor/` para una línea no compensa.
/// La API REST es la misma en el emulador y en producción (sólo cambia el
/// host), acepta el esquema que le den, y de paso nos ahorra un plugin con
/// implementación nativa — o sea, un `flutter clean` más y una vía menos de
/// romper la web.
///
/// Las reglas de `firebase/storage.rules` se siguen aplicando igual: cada
/// petición lleva `Authorization: Firebase <idToken>` y el emulador las evalúa.
class Fotos {
  Fotos(this.auth);

  final FirebaseAuth auth;

  /// Bucket por defecto del proyecto. En producción sale de la configuración de
  /// Firebase; aquí el proyecto es `demo-moodi` y el emulador usa el de serie.
  // En producción, el mismo nombre que usan las funciones (`STORAGE_BUCKET` de
  // `servidor/api`); `moodi-fotos` acepta también el `.firebasestorage.app`.
  static String get bucket =>
      Entorno.produccion
          ? "${Entorno.projectId}.appspot.com"
          : "demo-moodi.appspot.com";

  /// Tope de tamaño, el mismo que exigen las reglas de Storage. Se comprueba
  /// también aquí para no gastar la subida entera antes de que el servidor
  /// conteste 403 (y para poder decir por qué ha fallado).
  static const maxBytes = 8 * 1024 * 1024;

  /// Tope del VÍDEO, también el mismo que exigen las reglas. Es más alto que el
  /// de la foto porque un vídeo no se puede reescalar aquí como se hace con una
  /// imagen, pero sigue siendo un tope de producto: la cámara graba 20 s como
  /// mucho (`kVideoDura`), y 20 s de 720p rondan los 10-15 MB. Con 32 MB entra
  /// de sobra el peor caso y el bucket no se convierte en un disco duro.
  static const maxVideoBytes = 32 * 1024 * 1024;

  /// Lado máximo al que se reescala antes de subir. Una foto de móvil son 12 MP
  /// y aquí se ve, como mucho, a 430 px de ancho: subir el original sólo cuesta
  /// datos y espera.
  static const ladoMax = 1440.0;

  static const _tiposOk = {"image/jpeg", "image/jpg", "image/png", "image/webp"};

  /// Vídeos que se aceptan. `quicktime` es el `.mov` de iOS y `webm` el que
  /// devuelve `MediaRecorder` del navegador; sin esos dos, grabar en móvil o en
  /// web acabaría en un 403 sin explicación.
  static const _tiposVideoOk = {"video/mp4", "video/webm", "video/quicktime"};

  /// Audios que se aceptan, o sea: lo que sale de grabar una NOTA DE VOZ. El
  /// navegador da `audio/webm` (MediaRecorder con opus) y Android da
  /// `audio/mp4` (AAC); los demás están por si el grabador elige otro
  /// contenedor. Con la misma trampa del `;codecs=` que los vídeos, ya
  /// resuelta por `tipoNormalizado`.
  static const _tiposAudioOk = {"audio/webm", "audio/ogg", "audio/mp4", "audio/aac", "audio/mpeg"};

  /// Deja el `contentType` en su forma canónica: sin parámetros y en
  /// minúsculas. Hace falta de verdad, no es cosmética: en web el tipo llega
  /// como `video/webm;codecs=vp8,opus`, y las reglas de Storage comparan con
  /// `matches("video/(mp4|webm|quicktime)")`, que es coincidencia COMPLETA — el
  /// sufijo de códecs tumbaría la subida con un 403.
  static String tipoNormalizado(String contentType) =>
      contentType.split(";").first.trim().toLowerCase();

  /// ¿Ese `contentType` es de vídeo? Lo usan la cámara y el editor para saber
  /// si lo que llevan entre manos hay que tratarlo como vídeo (portada aparte)
  /// sin tener que repetir la lista de tipos.
  static bool esTipoVideo(String contentType) => _tiposVideoOk.contains(tipoNormalizado(contentType));

  String get _raiz => "${Backend.almacenamiento}/v0/b/$bucket/o";

  /// URL pública de descarga. Lleva el `token` que devuelve la subida: es el
  /// mismo mecanismo que usa Firebase en producción — la URL es impredecible y
  /// quien la tiene ve la foto. Tiene que ser así: una foto de perfil la abre
  /// el `<img>` del navegador, que no manda cabecera de sesión ninguna.
  String urlDe(String ruta, String? token) =>
      "$_raiz/${Uri.encodeComponent(ruta)}?alt=media${token == null ? "" : "&token=$token"}";

  /// Sube los bytes a `users/{uid}/{carpeta}/…`. La ruta lleva el uid a
  /// propósito: así las reglas saben de quién es el fichero sin ir a buscar
  /// metadatos a ningún sitio.
  ///
  /// Vale igual para FOTO y para VÍDEO: el esquema de rutas es el mismo (misma
  /// carpeta, cambia la extensión) y lo único que cambia es la lista de tipos
  /// y el tope de tamaño. Se hace así, y no con un `subirVideo` aparte, porque
  /// un vídeo de historia y su portada van al mismo sitio y con las mismas
  /// reglas: partir el método sólo duplicaría el camino de vuelta.
  Future<FotoSubida> subir({
    required Uint8List bytes,
    required String contentType,
    required String carpeta,
  }) async {
    final u = auth.currentUser;
    if (u == null) throw const FotoError("Necesitas iniciar sesión.", tipo: FotoErrorTipo.sesion);
    final tipo = tipoNormalizado(contentType);
    final video = _tiposVideoOk.contains(tipo);
    final audio = _tiposAudioOk.contains(tipo);
    if (!video && !audio && !_tiposOk.contains(tipo)) {
      throw const FotoError(
        "Ese fichero no es una foto (JPG, PNG o WebP), ni un vídeo (MP4, WebM o MOV), ni un audio.",
        tipo: FotoErrorTipo.tipo,
      );
    }
    if (bytes.lengthInBytes > (video ? maxVideoBytes : maxBytes)) {
      throw FotoError(
        video ? "El vídeo pesa demasiado (máximo 32 MB)." : "La foto pesa demasiado (máximo 8 MB).",
        tipo: FotoErrorTipo.tamano,
      );
    }

    final token = await u.getIdToken();
    final ruta = "users/${u.uid}/$carpeta/${DateTime.now().microsecondsSinceEpoch}.${_extDe(tipo)}";

    final r = await http.post(
      Uri.parse("$_raiz?uploadType=media&name=${Uri.encodeComponent(ruta)}"),
      headers: {"Authorization": "Firebase $token", "Content-Type": tipo},
      body: bytes,
    );
    if (r.statusCode != 200) {
      throw r.statusCode == 403
          ? const FotoError("No tienes permiso para subir eso.", tipo: FotoErrorTipo.permiso)
          : const FotoError("No se pudo subir el fichero.");
    }

    final d = jsonDecode(r.body) as Map<String, dynamic>;
    return FotoSubida(ruta: ruta, url: urlDe(ruta, d["downloadTokens"] as String?));
  }

  /// Borra el fichero. Normalmente NO hace falta llamarla desde la app: al
  /// borrar el apunte de Firestore, el trigger `onFotoDeleted` limpia el
  /// fichero en el servidor. Queda aquí para el camino de vuelta cuando la
  /// subida ya ha ido bien pero el apunte falla, que si no deja basura.
  Future<void> borrar(String ruta) async {
    final u = auth.currentUser;
    if (u == null) return;
    final token = await u.getIdToken();
    await http.delete(
      Uri.parse("$_raiz/${Uri.encodeComponent(ruta)}"),
      headers: {"Authorization": "Firebase $token"},
    );
  }

  static String _extDe(String contentType) => switch (contentType) {
    "audio/webm" => "weba",
    "audio/ogg" => "ogg",
    "audio/mp4" => "m4a",
    "audio/aac" => "aac",
    "audio/mpeg" => "mp3",
    "image/png" => "png",
    "image/webp" => "webp",
    "video/mp4" => "mp4",
    "video/webm" => "webm",
    "video/quicktime" => "mov",
    _ => "jpg",
  };
}

/// Reapunta una URL guardada al almacenamiento por el que se ha abierto la app.
///
/// La URL se guarda entera en Firestore, que es como funciona Firebase en
/// producción. Pero aquí el mismo emulador tiene dos nombres: `http://
/// <ip-de-la-lan>:9199` desde la LAN y el APK, y `https://st-moodi.…` con la app
/// servida por HTTPS. Sin reescribir el origen, una foto subida desde el móvil
/// no se vería en la web (el navegador tumba el `http://` por *mixed content*)
/// y las sembradas no se verían en ningún sitio menos en la LAN.
///
/// En producción no hace nada: el host es uno solo y la URL ya es la buena.
String? urlFoto(String? guardada) {
  if (guardada == null || guardada.isEmpty) return guardada;
  final i = guardada.indexOf("/v0/b/");
  if (i <= 0) return guardada;
  return "${Backend.almacenamiento}${guardada.substring(i)}";
}

/// Abre el selector del sistema. El reescalado y la compresión los hace el
/// propio `image_picker` (también en web, por canvas), así que no hace falta
/// meter un paquete de imagen ni descodificar nada a mano.
///
/// `lado` y `calidad` existen para la FOTO DE FONDO del perfil, que se pide
/// más pequeña que el resto a propósito: se descarga cada vez que alguien abre
/// ese perfil, y ahí es peso puro. Con los valores de siempre (1440 px, 85) una
/// foto de móvil ronda los 400 KB; con 1080 y 72 se queda en la mitad larga sin
/// que se note en un fondo velado. Quien no los pase sigue con los de antes.
Future<FotoElegida?> elegirFoto(ImageSource fuente, {double? lado, int calidad = 85}) async {
  final x = await ImagePicker().pickImage(
    source: fuente,
    maxWidth: lado ?? Fotos.ladoMax,
    maxHeight: lado ?? Fotos.ladoMax,
    imageQuality: calidad,
  );
  if (x == null) return null;
  return fotoDesdeArchivo(x);
}

/// Lee un `XFile` y deduce su tipo. Está aparte de `elegirFoto` porque la foto
/// no siempre viene del selector: el disparador de S70 la hace con el paquete
/// `camera`, que también devuelve un `XFile`.
/// Lee un `XFile` de VÍDEO. Hermano de `fotoDesdeArchivo` y por el mismo
/// motivo: el vídeo lo graba el paquete `camera` (mantener pulsado el
/// disparador) y también devuelve un `XFile`. En web el `mimeType` llega con
/// los códecs pegados, y de eso ya se encarga `Fotos.tipoNormalizado` al subir.
Future<FotoElegida> videoDesdeArchivo(XFile x) async {
  final bytes = await x.readAsBytes();
  var tipo = Fotos.tipoNormalizado(x.mimeType ?? "");
  if (!Fotos.esTipoVideo(tipo)) {
    final n = x.name.toLowerCase();
    tipo = n.endsWith(".webm")
        ? "video/webm"
        : n.endsWith(".mov")
            ? "video/quicktime"
            : "video/mp4";
  }
  return FotoElegida(bytes: bytes, contentType: tipo);
}

Future<FotoElegida> fotoDesdeArchivo(XFile x) async {
  final bytes = await x.readAsBytes();
  // En web el `mimeType` puede venir vacío; el reescalado de image_picker
  // devuelve JPEG salvo que el original fuera PNG con transparencia.
  var tipo = x.mimeType ?? "";
  if (tipo.isEmpty) tipo = x.name.toLowerCase().endsWith(".png") ? "image/png" : "image/jpeg";
  return FotoElegida(bytes: bytes, contentType: tipo);
}
