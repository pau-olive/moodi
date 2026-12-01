import 'dart:typed_data';

import 'blob_url_stub.dart' if (dart.library.js_interop) 'blob_url_web.dart' as impl;

/// Una URL que un reproductor pueda abrir para unos bytes que sólo están en
/// memoria.
///
/// Hace falta porque un vídeo recién grabado con la cámara no está en ningún
/// sitio todavía: no se ha subido, no tiene URL de red, y `video_player` no
/// sabe reproducir un `Uint8List`. En **web** se resuelve con un `blob:` del
/// navegador, que es exactamente para esto.
///
/// **Fuera de web devuelve `null`**, y quien lo llame tiene que saber
/// apañárselo (el editor de historia enseña el fondo quieto en vez de la
/// previsualización en marcha). No se ha puesto la versión de escritorio y
/// móvil porque haría falta escribir un fichero temporal y el proyecto no
/// tiene `path_provider`; moodi hoy se prueba y se sirve como web. Está dicho
/// aquí para que se vea que falta y no parezca que funciona en todas partes.
String? urlDeBytes(Uint8List bytes, String contentType) => impl.urlDeBytes(bytes, contentType);

/// Suelta una URL creada con [urlDeBytes]. Sin esto, los bytes del vídeo se
/// quedan retenidos por el navegador hasta que se recargue la página.
void soltarUrl(String? url) => impl.soltarUrl(url);
