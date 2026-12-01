import 'dart:async';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';

import '../core/i18n.dart';
import '../core/mood.dart';
import '../core/tokens.dart';
import '../core/widgets.dart';

/// Pantalla de llamada — voz y vídeo comparten la MISMA estructura: arriba
/// minimizar/más, en el centro el avatar con el nombre y el estado, y abajo
/// la píldora oscura con los 4 controles.
///
/// ════════════════════════════════════════════════════════════════════════
/// LO QUE ES REAL AQUÍ. Los permisos de cámara y micrófono se piden de
/// verdad al navegador/al sistema, con el mismo paquete `camera` que ya usa
/// `camara.dart` (no `permission_handler`: ese paquete no tiene soporte
/// fiable en web, y `camera` ya dispara el `getUserMedia` real del
/// navegador). La vista previa de tu propia cámara es la cámara de verdad
/// del dispositivo. Los controles de cámara/micrófono actúan sobre ese
/// `CameraController` real (pausar/reanudar el preview).
///
/// LO QUE NO ES REAL — Y POR QUÉ. La llamada en sí no existe: nada de lo que
/// pasa en esta pantalla llega a la otra persona. Se revisó el proyecto
/// (`core/`, `data/`) y no hay ni rastro de WebRTC, Agora, Twilio ni ningún
/// servidor de señalización — moodi no tiene hoy ninguna infraestructura de
/// tiempo real para llamadas. El paso de "Contactando…" a "02:34" es un
/// `Timer` local de 2 segundos, sólo para poder enseñar la pantalla
/// completa con sus dos estados. Para que esto sea una llamada de verdad
/// hace falta construir esa capa de backend — WebRTC con un servidor de
/// señalización propio, o un proveedor gestionado (Agora, Twilio, LiveKit…)
/// — que decida quién llama a quién, negocie la conexión entre los dos
/// dispositivos y lleve el audio/vídeo de uno a otro. Nada de eso se ha
/// simulado como si funcionara: micrófono y altavoz sólo cambian un estado
/// local (no hay ninguna sesión de audio real que silenciar o enrutar).
/// ════════════════════════════════════════════════════════════════════════
enum TipoLlamada { voz, video }

class LlamadaScreen extends StatefulWidget {
  const LlamadaScreen({super.key, required this.tipo, required this.nombre, this.mood});

  final TipoLlamada tipo;
  final String nombre;
  final Mood? mood;

  @override
  State<LlamadaScreen> createState() => _LlamadaScreenState();
}

class _LlamadaScreenState extends State<LlamadaScreen> {
  CameraController? _camCtrl;
  List<CameraDescription> _camaras = const [];
  int _indiceCam = 0;

  bool _iniciando = true;
  bool _permisoDenegado = false;

  late bool _camaraOn;
  bool _micOn = true;
  late bool _altavozOn;

  DateTime? _conectadaEn;
  Duration _duracion = Duration.zero;
  Timer? _tConectar, _tReloj;

  @override
  void initState() {
    super.initState();
    // Vídeo empieza con la cámara puesta y el altavoz activado (como
    // cualquier videollamada); voz empieza a auricular, sin cámara — pero
    // los 4 controles están siempre disponibles en las dos, como pide el
    // handoff: se puede encender la cámara en medio de una llamada de voz.
    _camaraOn = widget.tipo == TipoLlamada.video;
    _altavozOn = widget.tipo == TipoLlamada.video;
    _arrancar();
  }

  Future<void> _arrancar() async {
    try {
      _camaras = await availableCameras();
      if (_camaras.isEmpty) throw Exception('sin cámaras disponibles');
      _indiceCam = _camaras.indexWhere((c) => c.lensDirection == CameraLensDirection.front);
      if (_indiceCam < 0) _indiceCam = 0;
      // `enableAudio: true` pide cámara Y micrófono en el mismo permiso: es
      // lo que necesitaría una llamada real cuando exista la señalización.
      final ctrl = CameraController(_camaras[_indiceCam], ResolutionPreset.medium, enableAudio: true);
      await ctrl.initialize();
      if (!mounted) {
        await ctrl.dispose();
        return;
      }
      if (!_camaraOn) await ctrl.pausePreview();
      setState(() {
        _camCtrl = ctrl;
        _iniciando = false;
      });
    } catch (e) {
      debugPrint('llamada: no se pudo obtener cámara/micrófono: $e');
      if (mounted) {
        setState(() {
          _iniciando = false;
          _permisoDenegado = true;
        });
      }
    }
    _simularConexion();
  }

  /// Ver la nota de cabecera: esto no avisa a nadie, es sólo para poder
  /// enseñar los dos estados de la pantalla ("Contactando…" y conectada).
  void _simularConexion() {
    _tConectar = Timer(const Duration(seconds: 2), () {
      if (!mounted) return;
      setState(() => _conectadaEn = DateTime.now());
      _tReloj = Timer.periodic(const Duration(seconds: 1), (_) {
        if (!mounted) return;
        setState(() => _duracion = DateTime.now().difference(_conectadaEn!));
      });
    });
  }

  Future<void> _toggleCamara() async {
    final ctrl = _camCtrl;
    if (ctrl == null) return;
    final activar = !_camaraOn;
    setState(() => _camaraOn = activar);
    try {
      if (activar) {
        await ctrl.resumePreview();
      } else {
        await ctrl.pausePreview();
      }
    } catch (e) {
      debugPrint('llamada: no se pudo alternar la cámara: $e');
    }
  }

  /// El micrófono y el altavoz sólo cambian el estado local — ver la nota de
  /// cabecera: no hay ninguna sesión de audio real que silenciar o enrutar
  /// todavía, porque no hay llamada de verdad. El estado se guarda igual
  /// para el día que exista la señalización.
  void _toggleMic() => setState(() => _micOn = !_micOn);
  void _toggleAltavoz() => setState(() => _altavozOn = !_altavozOn);

  Future<void> _cambiarCamara() async {
    if (_camaras.length < 2) return;
    final nuevoIndice = (_indiceCam + 1) % _camaras.length;
    final nuevo = CameraController(_camaras[nuevoIndice], ResolutionPreset.medium, enableAudio: true);
    try {
      await nuevo.initialize();
      if (!_camaraOn) await nuevo.pausePreview();
      final anterior = _camCtrl;
      if (!mounted) {
        await nuevo.dispose();
        return;
      }
      setState(() {
        _camCtrl = nuevo;
        _indiceCam = nuevoIndice;
      });
      await anterior?.dispose();
    } catch (e) {
      debugPrint('llamada: no se pudo cambiar de cámara: $e');
      await nuevo.dispose();
    }
  }

  void _colgar() {
    _tConectar?.cancel();
    _tReloj?.cancel();
    Navigator.of(context).maybePop();
  }

  Future<void> _mostrarMas(BuildContext context) {
    return showMSheet<void>(
      context,
      (c) => Padding(
        padding: T.screenPad,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(c.t.callMore, style: T.title),
            const SizedBox(height: T.s3),
            SettingsRow(
              c.t.callSwitchCamera,
              icon: Icons.cameraswitch_outlined,
              onTap: () {
                Navigator.of(c).pop();
                _cambiarCamara();
              },
            ),
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    _tConectar?.cancel();
    _tReloj?.cancel();
    _camCtrl?.dispose();
    super.dispose();
  }

  String _mmss(Duration d) {
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final conectada = _conectadaEn != null;
    final estado = conectada ? _mmss(_duracion) : t.callConnecting;
    final previewVisible = _camCtrl != null && _camCtrl!.value.isInitialized && _camaraOn;

    return Scaffold(
      backgroundColor: T.ink,
      body: SafeArea(
        child: Stack(
          children: [
            const Positioned.fill(child: DecoratedBox(decoration: BoxDecoration(gradient: T.brandGradient))),
            Positioned.fill(child: Container(color: T.ink.withValues(alpha: 0.6))),
            Column(
              children: [
                SizedBox(
                  height: T.hHeader,
                  child: Padding(
                    padding: T.screenPad,
                    child: Row(
                      children: [
                        Semantics(
                          button: true,
                          label: t.callMinimize,
                          child: IconAction(Icons.keyboard_arrow_down, color: T.white, size: 26, onTap: () => Navigator.of(context).maybePop()),
                        ),
                        const Spacer(),
                        Semantics(
                          button: true,
                          label: t.callMore,
                          child: IconAction(Icons.more_horiz, color: T.white, onTap: () => _mostrarMas(context)),
                        ),
                      ],
                    ),
                  ),
                ),
                if (_permisoDenegado)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
                    child: Container(
                      padding: const EdgeInsets.all(T.s3),
                      decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.35), borderRadius: T.brMd),
                      child: Text(
                        t.callPermissionDenied,
                        textAlign: TextAlign.center,
                        style: T.caption.copyWith(color: T.white),
                      ),
                    ),
                  ),
                Expanded(
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // El unico aro que NO es de historias: un marco BLANCO sobre la
                        // pantalla oscura de la llamada, para despegar la cara del
                        // fondo. Por eso se pide a mano y no por `MAvatar.conHistoria`.
                        MAvatar(widget.nombre, mood: widget.mood, size: 132, ring: true, ringWidth: 3, ringColor: T.white),
                        const SizedBox(height: T.s4),
                        Text(widget.nombre, style: T.titleXl.copyWith(color: T.white)),
                        const SizedBox(height: T.s2),
                        Text(
                          _iniciando ? t.callConnecting : estado,
                          style: T.body.copyWith(color: T.white.withValues(alpha: 0.85)),
                        ),
                      ],
                    ),
                  ),
                ),
                _CallControls(
                  camaraOn: _camaraOn,
                  micOn: _micOn,
                  altavozOn: _altavozOn,
                  onCamara: _toggleCamara,
                  onMic: _toggleMic,
                  onAltavoz: _toggleAltavoz,
                  onColgar: _colgar,
                ),
              ],
            ),
            // Vista previa propia, esquina superior derecha — sólo si hay
            // cámara real inicializada y está encendida.
            if (previewVisible)
              Positioned(
                top: T.hHeader + T.s3,
                right: T.s4,
                child: ClipRRect(
                  borderRadius: T.brMd,
                  child: Container(
                    width: 96,
                    height: 132,
                    color: T.gray700,
                    child: CameraPreview(_camCtrl!),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Píldora oscura con los 4 controles: cámara, micrófono, altavoz y colgar
/// (más grande, rojo, a la derecha).
class _CallControls extends StatelessWidget {
  const _CallControls({
    required this.camaraOn,
    required this.micOn,
    required this.altavozOn,
    required this.onCamara,
    required this.onMic,
    required this.onAltavoz,
    required this.onColgar,
  });

  final bool camaraOn, micOn, altavozOn;
  final VoidCallback onCamara, onMic, onAltavoz, onColgar;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.45), borderRadius: T.brFull),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            _CallControlButton(
              icon: camaraOn ? Icons.videocam_outlined : Icons.videocam_off_outlined,
              activo: camaraOn,
              label: t.callToggleCamera,
              onTap: onCamara,
            ),
            _CallControlButton(
              icon: micOn ? Icons.mic_none_outlined : Icons.mic_off_outlined,
              activo: micOn,
              label: t.callToggleMic,
              onTap: onMic,
            ),
            _CallControlButton(
              icon: altavozOn ? Icons.volume_up_outlined : Icons.volume_off_outlined,
              activo: altavozOn,
              label: t.callToggleSpeaker,
              onTap: onAltavoz,
            ),
            Semantics(
              button: true,
              label: t.callHangup,
              child: GestureDetector(
                onTap: onColgar,
                child: Container(
                  width: 60,
                  height: 60,
                  decoration: const BoxDecoration(color: T.danger, shape: BoxShape.circle),
                  child: const Icon(Icons.call_end, color: T.white, size: 28),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Un control de la píldora. Activo = translúcido con icono blanco (como el
/// resto de la píldora); desactivado ("tachado") = círculo blanco sólido con
/// icono oscuro, para que salte a la vista que ese control está apagado.
class _CallControlButton extends StatelessWidget {
  const _CallControlButton({required this.icon, required this.activo, required this.label, required this.onTap});

  final IconData icon;
  final bool activo;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: T.mFast,
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            color: activo ? Colors.white.withValues(alpha: 0.18) : T.white,
            shape: BoxShape.circle,
          ),
          child: Icon(icon, color: activo ? T.white : T.ink, size: 22),
        ),
      ),
    );
  }
}
