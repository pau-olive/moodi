import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/i18n.dart';
import '../core/mood.dart';
import '../core/tokens.dart';
import '../core/widgets.dart';
import '../data/meta_share.dart';
import '../state.dart';
import 'historia.dart';

/// S73 · Compartir tu foto — cierra el flujo de la cámara.
///
/// Sustituye a la antigua S50 "Compartir", que en el handoff nuevo desaparece:
/// ya no se comparte "tu mood" en abstracto desde una pestaña, se comparte la
/// foto que acabas de publicar.
///
/// La tarjeta se pinta con widgets y se pasa a PNG **en el propio móvil**
/// (`RepaintBoundary.toImage`): no hay que subir nada a ningún sitio ni montar
/// un renderizador en el servidor, y funciona igual en web y en Android. Quien
/// se lleva ese PNG a donde toque es `data/meta_share.dart` (intent nativo a
/// las historias de Instagram, hoja del sistema, o Web Share / descarga).
///
/// **Aquí NO hay «Copiar enlace»** (21-ago-2026): moodi no tiene páginas web y
/// el `https://moodi.app` que se copiaba no existe (el dominio ni resuelve).
/// Lo que sale de la app es la tarjeta, una imagen que uno ha hecho con su
/// propia foto — no una dirección que prometa una pantalla al otro lado.
class CompartirFotoScreen extends ConsumerStatefulWidget {
  const CompartirFotoScreen({super.key, required this.bytes, required this.mood});

  /// La foto tal cual se ha subido, todavía en memoria: enseñarla desde aquí
  /// es instantáneo y no depende de que Firestore ya tenga el apunte.
  final Uint8List bytes;
  final Mood mood;

  @override
  ConsumerState<CompartirFotoScreen> createState() => _CompartirFotoScreenState();
}

class _CompartirFotoScreenState extends ConsumerState<CompartirFotoScreen> {
  final _tarjeta = GlobalKey();
  bool _ocupado = false;

  void _cerrar() => Navigator.of(context).popUntil((r) => r.isFirst);

  /// Pasa la tarjeta a PNG. `pixelRatio` 3 para que no se vea pixelada al
  /// subirla a una historia, que la escala a pantalla completa.
  Future<Uint8List?> _png() async {
    final obj = _tarjeta.currentContext?.findRenderObject();
    if (obj is! RenderRepaintBoundary) return null;
    final img = await obj.toImage(pixelRatio: 3);
    final datos = await img.toByteData(format: ui.ImageByteFormat.png);
    img.dispose();
    return datos?.buffer.asUint8List();
  }

  /// Ninguno de los tres destinos se esconde cuando no hay app.
  ///
  /// `MetaShare.hayApp` permitiría quitar el botón de Instagram, pero en web
  /// devuelve `false` siempre y ahí el camino que sí funciona es el menú del
  /// navegador. Esconderlo dejaría la pantalla sin salida; contar qué ha pasado
  /// es más honesto que no ofrecerlo.
  Future<void> _instagram() {
    // El reclamo que acompaña a la imagen cuando se cae al menú del navegador.
    // Se saca antes del await, como en los otros dos destinos.
    final texto = context.t.shareCardFindMe;
    return _lanzar(
      () async => MetaShare.aHistoria(
        fondo: (await _png())!,
        destino: DestinoHistoria.instagram,
        textoAlCompartir: texto,
      ),
      quien: 'Instagram',
    );
  }

  /// WhatsApp no tiene (ni necesita) intent propio: va por la hoja del sistema,
  /// donde el usuario lo elige entre lo que tenga instalado.
  Future<void> _whatsapp() {
    // El texto se resuelve AQUÍ, antes de cualquier await: leer `context.t`
    // después de un await es tocar el contexto cruzando un hueco asíncrono.
    //
    // Va SIN enlace (21-ago-2026): moodi no tiene páginas web, así que la URL
    // que llevaba antes (`moodi.app`) no abría nada. Lo que se comparte es la
    // tarjeta, que ya lleva la marca.
    final texto = context.t.shareCardFindMe;
    return _lanzar(
      () async => MetaShare.compartirImagen(bytes: (await _png())!, texto: texto),
      quien: 'WhatsApp',
    );
  }

  Future<void> _compartir() {
    final texto = context.t.shareCardFindMe;
    return _lanzar(() async => MetaShare.compartirImagen(bytes: (await _png())!, texto: texto));
  }

  Future<void> _lanzar(Future<ResultadoCompartir> Function() accion, {String? quien}) async {
    if (_ocupado) return;
    // Mismo motivo: las cadenas se sacan antes del await y luego sólo se usan.
    final t = context.t;
    setState(() => _ocupado = true);
    try {
      final r = await accion();
      if (!mounted) return;
      final aviso = switch (r) {
        ResultadoCompartir.compartido || ResultadoCompartir.compartidoGenerico || ResultadoCompartir.cancelado => null,
        ResultadoCompartir.descargado => t.shareDownloaded,
        ResultadoCompartir.appNoInstalada => t.shareNoApp(quien ?? t.shareSomeApp),
        // Sin App ID de Meta o sin ningún camino: se dice y punto. Antes aquí
        // se copiaba `https://moodi.app` al portapapeles y se anunciaba
        // «enlace copiado»: una dirección que no existe.
        ResultadoCompartir.sinAppId || ResultadoCompartir.noSoportado => t.shareNoWay,
      };
      if (aviso != null && mounted) showToast(context, aviso);
    } catch (e) {
      debugPrint('no se pudo compartir: $e');
      if (mounted) showToast(context, t.shareError);
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final me = ref.watch(meProvider).value;
    return Scaffold(
      backgroundColor: T.white,
      body: SafeArea(
        child: Column(
          children: [
            SizedBox(
              height: T.hHeader,
              child: Row(
                children: [
                  const SizedBox(width: T.s5),
                  Expanded(child: Text(context.t.sharePublishedTitle, style: T.titleXl)),
                  IconAction(Icons.close, size: 20, onTap: _cerrar),
                  const SizedBox(width: T.s3),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(28, T.s4, 28, 0),
                children: [
                  GestureDetector(
                    // Vista previa: se abre el visor con la foto recién
                    // publicada, tal cual la verán los demás (S72).
                    onTap: () => abrirVisorHistoria(
                      context,
                      diapositivas: [
                        DiapositivaHistoria(
                          imagen: MemoryImage(widget.bytes),
                          mood: widget.mood,
                          creada: DateTime.now(),
                        ),
                      ],
                      autor: me?.name ?? context.t.radarYou,
                      autorMood: widget.mood,
                      autorFoto: me?.photoUrl,
                      propia: true,
                    ),
                    child: RepaintBoundary(
                      key: _tarjeta,
                      child: _Tarjeta(bytes: widget.bytes, mood: widget.mood, ciudad: me?.city ?? ''),
                    ),
                  ),
                  const SizedBox(height: 28),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: T.s2),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        // Instagram y WhatsApp son marcas: no se traducen.
                        _Destino(icon: Icons.camera_alt_outlined, label: 'Instagram', onTap: _instagram),
                        _Destino(icon: Icons.chat_bubble_outline, label: 'WhatsApp', onTap: _whatsapp),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, T.s5, 20, T.s5),
              child: PrimaryButton(context.t.shareTitle, loading: _ocupado, onTap: _compartir),
            ),
          ],
        ),
      ),
    );
  }
}

/// La tarjeta 9:13 que se comparte. Es lo único que acaba en el PNG.
class _Tarjeta extends StatelessWidget {
  const _Tarjeta({required this.bytes, required this.mood, required this.ciudad});

  final Uint8List bytes;
  final Mood mood;
  final String ciudad;

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: 9 / 13,
      child: ClipRRect(
        borderRadius: T.brXl,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Image.memory(bytes, fit: BoxFit.cover),
            // Sin el degradado, el texto blanco se pierde en una foto clara.
            const Align(
              alignment: Alignment.bottomCenter,
              child: SizedBox(
                height: 180,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.bottomCenter,
                      end: Alignment.topCenter,
                      colors: [Color(0xB80E0E10), Color(0x000E0E10)],
                    ),
                  ),
                  child: SizedBox.expand(),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(T.s5),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'moodi',
                        style: T.titleXl.copyWith(
                          fontSize: 20,
                          height: 26 / 20,
                          letterSpacing: -0.8,
                          color: T.white,
                          shadows: const [Shadow(color: Color(0x590E0E10), blurRadius: 6, offset: Offset(0, 1))],
                        ),
                      ),
                      Container(
                        height: 28,
                        padding: const EdgeInsets.symmetric(horizontal: T.s3),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(color: T.ink.withValues(alpha: 0.55), borderRadius: T.brFull),
                        child: Text(
                          context.t.shareCard24h,
                          style: T.caption.copyWith(fontSize: 12, fontWeight: FontWeight.w600, color: T.white),
                        ),
                      ),
                    ],
                  ),
                  const Spacer(),
                  Container(
                    height: T.hChipSmall,
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    decoration: BoxDecoration(color: mood.solid, borderRadius: T.brFull),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // 17 por lo mismo que la pastilla de destacados: a
                        // 14 px el confeti y la copa se quedan en mancha, y
                        // esta tarjeta es la que se comparte fuera. Cabe: la
                        // pastilla mide `T.hChipSmall` (32).
                        MoodEmoji3D(mood, size: 17),
                        const SizedBox(width: 6),
                        Text(
                          mood.etiqueta(context.t),
                          style: T.caption.copyWith(fontWeight: FontWeight.w600, color: T.white),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    context.t.shareCardFindMe,
                    style: T.title.copyWith(fontSize: 20, height: 26 / 20, letterSpacing: -0.4, color: T.white),
                  ),
                  if (ciudad.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Text(ciudad, style: T.caption.copyWith(fontSize: 14, color: T.white.withValues(alpha: 0.9))),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Destino extends StatelessWidget {
  const _Destino({required this.icon, required this.label, required this.onTap});

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(color: T.gray100, borderRadius: BorderRadius.circular(18)),
            child: Icon(icon, size: 24, color: T.gray700),
          ),
          const SizedBox(height: T.s2),
          Text(label, style: T.caption.copyWith(fontSize: 12, color: T.gray700)),
        ],
      ),
    );
  }
}
