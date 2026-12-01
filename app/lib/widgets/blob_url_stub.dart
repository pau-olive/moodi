import 'dart:typed_data';

/// Fuera de web no hay blobs. Ver el porqué en `blob_url.dart`.
String? urlDeBytes(Uint8List bytes, String contentType) => null;

void soltarUrl(String? url) {}
