part of 'chat.dart';

/// Fotos dentro de la conversación: normales y de **ver una vez**.
///
/// Es un `part` de `chat.dart` y no un fichero suelto para poder compartir la
/// paleta del hilo y las piezas de la burbuja sin sacarlas a público: son
/// detalles de esta pantalla y de ninguna más.
///
/// ── Cómo conviven con el modo temporal del chat ──────────────────────────
///
/// Son dos cosas de distinto nivel y no se pisan:
///
///  · el **modo** (fijo | temporal) es de la CONVERSACIÓN, se ve en la cabecera
///    y manda sobre el texto y sobre las fotos normales;
///  · **ver una vez** es de la FOTO, se elige al enviarla, va sellado en el
///    mensaje y es SIEMPRE más estricto que el modo.
///
/// De ahí salen los cuatro casos, todos definidos y sin sorpresas:
///
/// | | chat fijo | chat temporal |
/// |---|---|---|
/// | foto normal | se queda en el hilo | desaparece cuando el otro lee, como el texto |
/// | foto de ver una vez | se abre una vez y queda el rastro | se abre una vez y no queda ni el rastro |
///
/// Cambiar el modo del chat no toca lo ya enviado: cada mensaje va sellado con
/// el modo que había, igual que el texto.

// ── Enviar ────────────────────────────────────────────────────────────────

/// Botón de CÁMARA del compositor: ya no pasa por una hoja de "¿de dónde
/// sale?" — el círculo de color llama directo a `abrirCamaraParaFoto`
/// (`camara.dart`), que ya hornea el filtro elegido antes de devolver la foto.
/// El icono de galería es un botón aparte (`enviarFotoGaleriaAlChat`): el
/// handoff quiere las dos puertas visibles a la vez, no detrás de una hoja.
Future<void> enviarFotoCamaraAlChat(
  BuildContext context,
  WidgetRef ref, {
  required String chatId,
  required ChatMode modoChat,
  required String otroNombre,
  Mood? otroMood,
}) => _enviarFotoDeOrigen(
  context,
  ref,
  chatId: chatId,
  modoChat: modoChat,
  otroNombre: otroNombre,
  otroMood: otroMood,
  obtener: () => abrirCamaraParaFoto(context),
);

/// Icono de GALERÍA del compositor: mismo selector del sistema que usa el
/// resto de la app para elegir foto de perfil.
Future<void> enviarFotoGaleriaAlChat(
  BuildContext context,
  WidgetRef ref, {
  required String chatId,
  required ChatMode modoChat,
  required String otroNombre,
  Mood? otroMood,
}) => _enviarFotoDeOrigen(
  context,
  ref,
  chatId: chatId,
  modoChat: modoChat,
  otroNombre: otroNombre,
  otroMood: otroMood,
  obtener: () => elegirFoto(ImageSource.gallery),
);

/// Lo que comparten los dos botones: pedir la foto a `obtener`, preguntar
/// normal/ver-una-vez y mandarla. Sólo cambia de dónde sale la foto.
Future<void> _enviarFotoDeOrigen(
  BuildContext context,
  WidgetRef ref, {
  required String chatId,
  required ChatMode modoChat,
  required String otroNombre,
  required Mood? otroMood,
  required Future<FotoElegida?> Function() obtener,
}) async {
  FotoElegida? foto;
  try {
    foto = await obtener();
  } on FotoError catch (e) {
    // `e.mensaje` es la frase castellana de los registros: lo que ve el usuario
    // sale del código del error traducido (ver docs/i18n.md §5).
    if (context.mounted) showToast(context, mensajeFotoError(context.t, e));
    return;
  } catch (_) {
    // En web la cámara sólo existe en contexto seguro; es la misma trampa que
    // ya documenta el README para S70. Si no se puede, se dice y ya está.
    if (context.mounted) showToast(context, context.t.toastCameraOpenError);
    return;
  }
  if (foto == null || !context.mounted) return;

  // VÍDEO recién grabado con la cámara: todavía no se puede mandar por el chat,
  // y se dice en vez de mandarlo mal.
  //
  // No es un capricho del editor: un vídeo del chat son DOS ficheros —el vídeo
  // y su PORTADA, que es la que pinta la burbuja (`fotoUrl`)— y la cámara, en
  // modo chat, devuelve sólo el vídeo (`_entregar` hace `pop(f)` y se acabó).
  // Sin portada, `repo.enviarFotoNormal` subiría el vídeo al campo de la foto y
  // el hilo intentaría pintarlo como imagen: una burbuja rota para los dos.
  // Para el flujo de historia la cámara SÍ entrega las dos cosas (pasa por
  // `abrirEditorHistoria`, que devuelve `foto` = portada y `video`); el día que
  // haga lo mismo para el chat, aquí sólo hay que llamar a `enviarFotoNormal`
  // con `video:` y `videoDuracion:`, que ya existen.
  if (Fotos.esTipoVideo(foto.contentType)) {
    showToast(context, context.t.chatVideoNotYet, icon: Icons.videocam_off_outlined);
    return;
  }

  // El EDITOR sustituye a la vieja hoja de "¿normal o de ver una vez?": ahí se
  // escribe, se pega y se pinta encima, y de paso se elige lo mismo que
  // preguntaba la hoja — el interruptor "Permitir ver de nuevo". Ver
  // `chat_editor.dart`.
  final r = await Navigator.of(context).push<ResultadoEditor>(
    MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) => EditorEnvioScreen(foto: foto!, otroNombre: otroNombre, otroMood: otroMood),
    ),
  );
  if (r == null || !context.mounted) return;

  HapticFeedback.lightImpact();
  try {
    final repo = ref.read(repoProvider);
    if (!r.verDeNuevo) {
      await repo.enviarFotoUnaVez(chatId, r.foto);
    } else {
      await repo.enviarFotoNormal(chatId, r.foto, mode: modoChat);
    }
  } on FotoError catch (e) {
    if (context.mounted) showToast(context, mensajeFotoError(context.t, e));
  } catch (_) {
    if (context.mounted) showToast(context, context.t.toastPhotoSendError);
  }
}

// ── En el hilo ────────────────────────────────────────────────────────────

/// Burbuja de una foto NORMAL: **la foto, vista**.
///
/// Aquí había una pastilla de «Toca para ver la foto» que, después de abrirla,
/// se relabelaba a «↺ Ver de nuevo». El dueño mandó quitar ese botón dos veces
/// y tenía razón por un motivo más gordo que el aspecto: en un hilo donde
/// existe la foto de ver una vez, **un botón que dice «Ver de nuevo» contradice
/// la única promesa que hace la otra**. Daba igual que colgara de la foto
/// normal —que sí se puede reabrir, y por eso NO era un agujero: `_vista` era
/// un `bool` de la pantalla, no tocaba el servidor y jamás llegó a los mensajes
/// de ver una vez—; en pantalla decía otra cosa.
///
/// La solución no es cambiarle el rótulo: es que una foto que se queda **se
/// vea**, como en cualquier chat. Y entonces el botón sobra solo.
///
/// Y esto es lo que hace todo el trabajo de distinguir: **la normal se ve y la
/// de ver una vez no se ve hasta que la abres**. Un sobre cerrado al lado de
/// una foto abierta no se confunde, y no hay que explicarlo con letras ni con
/// bordes de colores. Ver `_SobreUnaVez`.
///
/// Tocarla la abre a pantalla completa (para verla grande o hacer zoom), que es
/// lo que hace cualquier chat. En uno temporal la burbuja entera desaparece con
/// el resto cuando el otro lee — el reloj del pie ya lo avisa.
class _BurbujaFoto extends StatefulWidget {
  const _BurbujaFoto({required this.message, required this.mine, required this.paleta});

  final Message message;
  final bool mine;
  final _Paleta paleta;

  @override
  State<_BurbujaFoto> createState() => _BurbujaFotoState();
}

class _BurbujaFotoState extends State<_BurbujaFoto> {
  Future<void> _abrir() async {
    final m = widget.message;
    // Un VÍDEO del chat es una foto normal con un fichero más: `fotoUrl` es su
    // portada —por eso esta misma burbuja lo pinta sin enterarse— y `videoUrl`
    // es el vídeo. Lo que cambia es qué se abre al tocar.
    if (m.esVideo) {
      await _abrirVisorVideo(context, m.videoUrl!, NetworkImage(m.fotoUrl!));
    } else {
      await _abrirVisorFoto(context, NetworkImage(m.fotoUrl!), titulo: context.t.chatPhotoViewerTitle);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.paleta;
    final m = widget.message;
    final esVideo = m.esVideo;
    final radio = BorderRadius.only(
      topLeft: const Radius.circular(20),
      topRight: const Radius.circular(20),
      bottomLeft: Radius.circular(widget.mine ? 20 : 6),
      bottomRight: Radius.circular(widget.mine ? 6 : 20),
    );

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: widget.mine ? CrossAxisAlignment.end : CrossAxisAlignment.start,
        children: [
          GestureDetector(
            onTap: _abrir,
            child: ConstrainedBox(
              // Ancho como el de cualquier burbuja, y alto con tope: una foto
              // vertical sin tope se come la pantalla y esconde el mensaje
              // siguiente. `cover` recorta; para verla entera se toca.
              constraints: BoxConstraints(
                maxWidth: MediaQuery.of(context).size.width * 0.76,
                maxHeight: 320,
              ),
              child: ClipRRect(
                borderRadius: radio,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Image.network(
                      m.fotoUrl!,
                      fit: BoxFit.cover,
                      // Mientras baja, un rectángulo del color de la burbuja y
                      // no un hueco transparente: si no, el hilo pega saltos al
                      // llegar cada foto.
                      loadingBuilder: (c, hijo, progreso) => progreso == null
                          ? hijo
                          : Container(
                              width: 220,
                              height: 160,
                              color: p.burbujaOtro,
                              alignment: Alignment.center,
                              child: const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(strokeWidth: 2.2, color: T.pink),
                              ),
                            ),
                      // Y si no llega, se dice. Un cuadro vacío se lee como que
                      // el otro mandó algo raro.
                      errorBuilder: (c, _, _) => Container(
                        width: 220,
                        height: 120,
                        color: p.burbujaOtro,
                        alignment: Alignment.center,
                        child: Icon(Icons.broken_image_outlined, size: 26, color: p.tenue),
                      ),
                    ),
                    // Un VÍDEO es una foto normal con un fichero más: `fotoUrl`
                    // es su portada. Lo que lo distingue es el play encima y la
                    // duración, no un rótulo.
                    if (esVideo) ...[
                      const DecoratedBox(
                        decoration: BoxDecoration(color: Colors.black38, shape: BoxShape.circle),
                        child: Padding(
                          padding: EdgeInsets.all(6),
                          child: Icon(Icons.play_arrow_rounded, size: 34, color: T.white),
                        ),
                      ),
                      if (m.videoDuracion > 0)
                        Positioned(
                          right: 8,
                          bottom: 8,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.55),
                              borderRadius: T.brFull,
                            ),
                            child: Text(
                              _mmss(Duration(seconds: m.videoDuracion)),
                              style: T.caption.copyWith(
                                fontSize: 12,
                                color: T.white,
                                fontFeatures: const [FontFeature.tabularFigures()],
                              ),
                            ),
                          ),
                        ),
                    ],
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 3),
          _PieBurbuja(message: widget.message, mine: widget.mine, paleta: p),
        ],
      ),
    );
  }
}

/// El sobre cerrado de una foto de **ver una vez**.
///
/// Nunca hay miniatura, y eso es la función entera: si se previsualiza, ya se
/// ha visto y "una vez" no significa nada. Lo que se enseña es que hubo una
/// foto y en qué estado está — sin abrir, abierta o caducada—, que es el rastro
/// que dejan las demás apps y el que se pidió aquí.
class _SobreUnaVez extends ConsumerStatefulWidget {
  const _SobreUnaVez({
    required this.message,
    required this.mine,
    required this.paleta,
    required this.chatId,
    required this.otro,
  });

  final Message message;
  final bool mine;
  final _Paleta paleta;
  final String chatId, otro;

  @override
  ConsumerState<_SobreUnaVez> createState() => _SobreUnaVezState();
}

class _SobreUnaVezState extends ConsumerState<_SobreUnaVez> {
  bool _abriendo = false;

  /// **Se toca y se abre.** Sin hoja de confirmación.
  ///
  /// Aquí salía un «Abrir la foto / Abrir una vez / Ahora no» con un párrafo
  /// dentro. Existía por un buen motivo —abrir es un viaje de ida: el servidor
  /// entrega los bytes y borra el fichero en la misma llamada— pero cobraba el
  /// peaje SIEMPRE, y en un chat abres estas fotos una detrás de otra. El
  /// dueño lo cortó: se pulsa y se abre.
  ///
  /// Lo que compensa el peaje quitado no es un aviso, es que **el sobre ya lo
  /// dice antes de tocarlo**: la propia burbuja pone «Se abre una vez y
  /// desaparece». La advertencia llega antes del gesto en vez de después, que
  /// es cuando sirve. Y el sobre nunca enseña la foto, así que tocarlo no puede
  /// ser un «se me ha abierto sola» — ves un sobre cerrado y decides.
  ///
  /// **Y no se dispara al desplazar la lista**: es `onTap`, no `onTapDown`, y
  /// un `onTap` PIERDE la puja de la arena de Flutter en cuanto el puntero se
  /// mueve lo bastante para que el scroll la gane. Bajar el hilo con el dedo
  /// encima de un sobre no lo abre. Esto no es un detalle de estilo: con la
  /// confirmación quitada, era la única red que quedaba, así que se deja
  /// escrito para que nadie lo cambie a `onTapDown` buscando que «responda
  /// antes».
  Future<void> _abrir() async {
    setState(() => _abriendo = true);
    try {
      final bytes = await ref.read(repoProvider).abrirFotoUnaVez(widget.chatId, widget.message.id);
      if (!mounted) return;
      HapticFeedback.mediumImpact();
      await _abrirVisorFoto(
        context,
        MemoryImage(bytes),
        titulo: context.t.chatPhotoOnceTitle,
        pie: context.t.chatPhotoOnceViewerNote,
        // El contador: sólo aquí. La foto normal se puede reabrir con "Ver de
        // nuevo", así que meterle prisa sería teatro.
        cuentaAtras: _unaVezVisor,
      );
    } on FirebaseFunctionsException catch (e) {
      // El servidor manda: "ya se abrió", "ha caducado", "no la abre quien la
      // manda". Su mensaje se enseña tal cual —viene del backend, que escribe
      // en castellano a propósito (docs/i18n.md §6.4)— y sólo si no lo trae se
      // cae al aviso traducido.
      if (mounted) showToast(context, e.message ?? context.t.toastPhotoOpenError);
    } catch (_) {
      if (mounted) showToast(context, context.t.toastPhotoOpenError);
    } finally {
      if (mounted) setState(() => _abriendo = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final m = widget.message;
    final p = widget.paleta;
    final gastada = m.abiertaAt != null || m.caducada;
    // Sólo puede abrirla quien la recibe, y sólo mientras no esté gastada. El
    // servidor lo comprueba igualmente: esto es no ofrecer lo que no se puede.
    final puedeAbrir = !widget.mine && !gastada;

    final IconData icono;
    final String detalle;
    if (m.abiertaAt != null) {
      icono = Icons.check_circle_outline;
      detalle = widget.mine ? t.chatPhotoOnceOpenedAt(_hhmm(m.abiertaAt)) : t.chatPhotoOnceOpenedGone;
    } else if (m.caducada) {
      icono = Icons.timer_off_outlined;
      detalle = t.chatPhotoOnceExpired;
    } else if (widget.mine) {
      icono = Icons.looks_one_outlined;
      detalle = t.chatPhotoOnceUnopened;
    } else {
      icono = Icons.looks_one_outlined;
      detalle = t.chatPhotoOnceTapToOpen;
    }

    final fondo = widget.mine ? T.pink : p.burbujaOtro;
    final tinta = widget.mine ? T.white : p.textoOtro;
    // Gastada = apagada. Sigue estando (es el rastro) pero ya no llama.
    final opacidad = gastada ? 0.55 : 1.0;

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: widget.mine ? CrossAxisAlignment.end : CrossAxisAlignment.start,
        children: [
          Opacity(
            opacity: opacidad,
            child: GestureDetector(
              onTap: puedeAbrir && !_abriendo ? _abrir : null,
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.76),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  decoration: BoxDecoration(
                    color: fondo,
                    borderRadius: BorderRadius.only(
                      topLeft: const Radius.circular(20),
                      topRight: const Radius.circular(20),
                      bottomLeft: Radius.circular(widget.mine ? 20 : 6),
                      bottomRight: Radius.circular(widget.mine ? 6 : 20),
                    ),
                    // **Sin borde.**
                    //
                    // Aquí el sobre sin abrir llevaba un borde rosa, y el dueño
                    // preguntó por qué había fotos «diferentes» en el mismo
                    // hilo. El borde era el motivo: decía «ésta es especial»
                    // sin decir QUÉ tiene de especial, que es exactamente lo
                    // que le pasaba al aro del contador. Y como era el único
                    // adorno del hilo, la burbuja no se leía como otro
                    // contenido sino como otro componente.
                    //
                    // Las palabras ya distinguen solas, y dicen justo lo que el
                    // borde no decía: «Foto de ver una vez · Toca para abrirla
                    // una vez» contra «Toca para ver la foto». Más el icono ⑴,
                    // que es el mismo que remata el visor.
                    //
                    // NO se unifican las dos: una se destruye al abrirla y la
                    // otra no, y pintarlas igual sería mentir. Lo que se quita
                    // es la decoración, no la diferencia.
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox(
                        width: 22,
                        height: 22,
                        child: _abriendo
                            ? CircularProgressIndicator(strokeWidth: 2.2, color: tinta)
                            : Icon(icono, size: 21, color: tinta),
                      ),
                      const SizedBox(width: T.s3),
                      Flexible(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(t.chatPhotoOnceLabel, style: T.label.copyWith(color: tinta)),
                            const SizedBox(height: 2),
                            Text(
                              detalle,
                              style: T.caption.copyWith(
                                fontSize: 12,
                                color: widget.mine ? T.white : p.tenue,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 3),
          _PieBurbuja(message: m, mine: widget.mine, paleta: p),
        ],
      ),
    );
  }
}

/// Burbuja de CONTENIDO COMPARTIDO: miniatura con botón de reproducir e
/// icono de reenviar, al estilo de un reel/historia reenviada dentro de un
/// chat (referencia visual de Instagram que pide el handoff).
///
/// **Pieza sólo visual — no hay ningún flujo que la produzca todavía.** No
/// existe en moodi compartir un vídeo o una historia dentro de una
/// conversación: no hay callable en `repo.dart` ni campo que las reglas del
/// servidor dejen escribir para eso. Se construye igualmente el widget,
/// leyendo `Message.sharedTitle`/`sharedThumbUrl`/`sharedKind` (ver el
/// comentario de esos campos en `core/models.dart`), para que el día que esa
/// función exista de verdad sólo haga falta escribir esos campos — el hilo ya
/// sabe pintarlos. Por lo mismo, el icono de reenviar de aquí abajo no reenvía
/// nada real: no hay contenido real que reenviar todavía.
class _BurbujaCompartido extends StatelessWidget {
  const _BurbujaCompartido({required this.message, required this.mine, required this.paleta});

  final Message message;
  final bool mine;
  final _Paleta paleta;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: mine ? CrossAxisAlignment.end : CrossAxisAlignment.start,
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 200),
            child: ClipRRect(
              borderRadius: T.brMd,
              child: AspectRatio(
                aspectRatio: 9 / 16,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    message.sharedThumbUrl == null
                        ? Container(color: paleta.burbujaOtro)
                        : Image.network(message.sharedThumbUrl!, fit: BoxFit.cover),
                    Container(color: Colors.black.withValues(alpha: 0.12)),
                    Center(
                      child: Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.45), shape: BoxShape.circle),
                        child: Semantics(
                          button: true,
                          label: t.chatSharedPlay,
                          child: const Icon(Icons.play_arrow, color: T.white, size: 26),
                        ),
                      ),
                    ),
                    Positioned(
                      top: 8,
                      right: 8,
                      child: Semantics(
                        button: true,
                        label: t.chatSharedForward,
                        child: Container(
                          width: 30,
                          height: 30,
                          decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.45), shape: BoxShape.circle),
                          child: const Icon(Icons.forward_outlined, color: T.white, size: 16),
                        ),
                      ),
                    ),
                    if ((message.sharedTitle ?? '').isNotEmpty)
                      Positioned(
                        left: 8,
                        right: 8,
                        bottom: 8,
                        child: Text(
                          message.sharedTitle!,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: T.caption.copyWith(color: T.white, fontSize: 11),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 3),
          _PieBurbuja(message: message, mine: mine, paleta: paleta),
        ],
      ),
    );
  }
}

// ── Visor a pantalla completa ─────────────────────────────────────────────

/// Visor de un VÍDEO del chat: negro, el vídeo entero y un botón de cerrar.
///
/// El reproductor es `VideoHistoria`, el mismo de las historias, y no una copia
/// propia: dos `VideoPlayerController` con dos ciclos de vida distintos es la
/// clase de duplicado que acaba arreglándose sólo en uno de los dos. Ese widget
/// ya suelta el controlador en su `dispose`, así que cerrar esta pantalla para
/// el vídeo — no hace falta nada más aquí.
///
/// Con sonido (a diferencia de las historias, que lo callan cuando llevan
/// música): un vídeo de un chat no compite con nada, y si alguien lo manda
/// hablando, callarlo sería perder el mensaje.
Future<void> _abrirVisorVideo(BuildContext context, String url, ImageProvider portada) {
  return Navigator.of(context).push(
    MaterialPageRoute(
      fullscreenDialog: true,
      builder: (c) => Scaffold(
        backgroundColor: T.ink,
        body: SafeArea(
          child: Column(
            children: [
              SizedBox(
                height: T.hHeader,
                child: Padding(
                  padding: T.screenPad,
                  child: Row(
                    children: [
                      Expanded(child: Text(c.t.chatVideoViewerTitle, style: T.label.copyWith(color: T.white))),
                      IconAction(Icons.close, color: T.white, onTap: () => Navigator.of(c).maybePop()),
                    ],
                  ),
                ),
              ),
              Expanded(child: Center(child: VideoHistoria(url: url, portada: portada))),
            ],
          ),
        ),
      ),
    ),
  );
}

/// Visor simple: fondo negro, la foto entera y un botón de cerrar.
///
/// No es el visor de historias (S72): aquél tiene barras de progreso, autor y
/// respuesta, y aquí no pinta nada de eso — una foto de un chat no es una
/// historia. `pie` es la frase de aviso de las de ver una vez.
/// Cuánto se ve una foto de **ver una vez** antes de cerrarse sola.
///
/// Unos segundos, no un minuto: "ver una vez" es echarle un vistazo, y un
/// plazo largo invita a quedarse mirando —o a ir a por el móvil de al lado—.
/// Diez es lo que dan de sí las apps que hacen esto y da tiempo de sobra a
/// mirar una foto entera.
const _unaVezVisor = Duration(seconds: 10);

/// La foto a pantalla completa. Con [cuentaAtras] es una foto de **ver una
/// vez**: se ve el tiempo bajando y se cierra sola al llegar a cero.
Future<void> _abrirVisorFoto(
  BuildContext context,
  ImageProvider imagen, {
  required String titulo,
  String? pie,
  Duration? cuentaAtras,
}) {
  return Navigator.of(context).push(
    MaterialPageRoute(
      fullscreenDialog: true,
      builder: (c) => _VisorFoto(imagen: imagen, titulo: titulo, pie: pie, cuentaAtras: cuentaAtras),
    ),
  );
}

/// **El contador de las fotos de ver una vez.**
///
/// Por qué existe: sin ver el tiempo bajar, "ver una vez" es una promesa que
/// no se cumple delante de nadie — la foto se cerraba cuando tú querías, y
/// quien la mandó no tenía forma de saber que aquello era de verdad efímero.
/// Ahora se abre, se ve el aro vaciándose con los segundos dentro, y se cierra
/// sola.
///
/// Tres cosas que no son adorno:
///
/// - **Se cierra de verdad.** Al llegar a cero hace `pop`, no se queda con la
///   imagen debajo de un velo.
/// - **No se puede hacer trampa dejándola abierta.** Si la pestaña pierde el
///   foco —cambiar de pestaña, minimizar, bloquear el móvil— se cierra en el
///   acto (`didChangeAppLifecycleState`). Quedarse con la foto congelada en
///   segundo plano mientras el contador "duerme" era la trampa evidente.
/// - **Recargar no la devuelve.** Y esto no hay que programarlo aquí: el
///   servidor entrega los bytes y BORRA el fichero en la misma llamada
///   (`abrirFotoUnaVez` de `functions/index.js`) y sella `abiertaAt`. O sea que
///   a mitad de visor la foto ya no existe en ningún sitio más que en la
///   memoria de esta pantalla: recargar la pierde, que es exactamente lo que
///   tiene que pasar. Por eso el contador puede vivir sólo en el cliente sin
///   abrir un agujero.
class _VisorFoto extends StatefulWidget {
  const _VisorFoto({required this.imagen, required this.titulo, this.pie, this.cuentaAtras});

  final ImageProvider imagen;
  final String titulo;
  final String? pie;
  final Duration? cuentaAtras;

  @override
  State<_VisorFoto> createState() => _VisorFotoState();
}

class _VisorFotoState extends State<_VisorFoto>
    with WidgetsBindingObserver, SingleTickerProviderStateMixin {
  /// El reloj de la cuenta atrás, de 0 a 1 en lo que dura la foto.
  ///
  /// Es un `AnimationController` y ya no un `Timer.periodic` de un segundo
  /// porque lo que se ve ahora es una LÍNEA vaciándose, no un número: con un
  /// tic por segundo la línea daría diez saltos en vez de consumirse. El
  /// controlador va al ritmo de la pantalla, así que el borde se come solo y
  /// de paso el cierre cae exacto al acabarse (`completed`), sin depender de
  /// que el contador entero llegue a cero.
  AnimationController? _reloj;

  bool get _cuenta => widget.cuentaAtras != null;

  @override
  void initState() {
    super.initState();
    if (!_cuenta) return;
    WidgetsBinding.instance.addObserver(this);
    _reloj = AnimationController(vsync: this, duration: widget.cuentaAtras)
      ..addStatusListener((e) {
        if (e == AnimationStatus.completed) _cerrar();
      })
      ..forward();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState estado) {
    // Perder el foco cierra la foto. Es la trampa obvia: dejarla abierta y
    // cambiar de pestaña para que el contador se congele con la imagen puesta.
    if (estado != AppLifecycleState.resumed) _cerrar();
  }

  void _cerrar() {
    // Parar el reloj ANTES del `pop`: si no, el `completed` de la animación
    // volvería a entrar aquí con la pantalla ya saliendo.
    _reloj?.stop();
    if (mounted && Navigator.of(context).canPop()) Navigator.of(context).pop();
  }

  @override
  void dispose() {
    _reloj?.dispose();
    if (_cuenta) WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// **EL TEMPORIZADOR: una línea blanca finísima pegada al borde de arriba.**
  ///
  /// Antes había aquí una pastilla con un icono de reloj y los segundos en
  /// cifras. Contaba bien, pero obligaba a LEER un número justo cuando sólo
  /// tienes diez segundos para mirar la foto — apartas la vista de lo único
  /// que importa. El dueño la quiere como en el visor de historias: el tiempo
  /// se mira de reojo, no se lee.
  ///
  /// Está copiada a propósito del `_progreso` de `historia.dart` (S72) para
  /// que las dos cuentas atrás de la app se vean iguales: carril de blanco al
  /// 35 % debajo y relleno blanco encima, 3 px de alto. Aquel widget no se
  /// reutiliza tal cual porque es un método privado del estado del visor de
  /// historias y habla de diapositivas y de personas: aquí sólo hay un tramo.
  ///
  /// Tres detalles que no son adorno:
  ///
  /// - **El carril.** Sin la pista semitransparente debajo, sobre una foto
  ///   clara la línea blanca desaparece y no se ve que quede tiempo.
  /// - **De lado a lado y sin márgenes.** Es el borde de la pantalla, no un
  ///   elemento de la cabecera; la de historias sí lleva márgenes porque tiene
  ///   que dejar ver los huecos entre barritas, y aquí no hay huecos.
  /// - **Dentro del `SafeArea`**, así que en un móvil con muesca queda debajo
  ///   de ella y no partida por el recorte.
  ///
  /// Se consume de derecha a izquierda: lo que queda pintado es el tiempo que
  /// queda, que es lo que se está midiendo.
  Widget _lineaTiempo(BuildContext c) {
    final reloj = _reloj!;
    return AnimatedBuilder(
      animation: reloj,
      builder: (_, _) {
        final queda = (1 - reloj.value).clamp(0.0, 1.0);
        // El rótulo para el lector de pantalla sigue siendo en SEGUNDOS: una
        // línea no se puede leer en voz alta, pero el dato es el mismo.
        final segundos = (queda * (widget.cuentaAtras?.inSeconds ?? 0)).ceil();
        return Semantics(
          label: c.t.chatPhotoOnceSecondsLeft(segundos),
          liveRegion: true,
          child: SizedBox(
            height: 3,
            width: double.infinity,
            child: Stack(
              fit: StackFit.expand,
              children: [
                ColoredBox(color: T.white.withValues(alpha: 0.35)),
                if (queda > 0)
                  FractionallySizedBox(
                    alignment: Alignment.centerLeft,
                    widthFactor: queda,
                    child: const ColoredBox(color: T.white),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext c) {
    return Scaffold(
      backgroundColor: T.ink,
      body: SafeArea(
        child: Column(
          children: [
            // La cuenta atrás va ARRIBA DEL TODO, encima de la cabecera y
            // pegada al borde: es el tiempo de vida de la pantalla entera.
            if (_cuenta) _lineaTiempo(c),
            SizedBox(
              height: T.hHeader,
              child: Padding(
                padding: T.screenPad,
                child: Row(
                  children: [
                    Expanded(child: Text(widget.titulo, style: T.label.copyWith(color: T.white))),
                    IconAction(Icons.close, color: T.white, onTap: _cerrar),
                  ],
                ),
              ),
            ),
            Expanded(
              child: InteractiveViewer(
                minScale: 1,
                maxScale: 4,
                child: Center(child: Image(image: widget.imagen, fit: BoxFit.contain)),
              ),
            ),
            if (widget.pie != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, T.s3, 20, T.s4),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.looks_one_outlined, size: 14, color: T.gray400),
                    const SizedBox(width: 6),
                    Text(widget.pie!, style: T.caption.copyWith(fontSize: 12, color: T.gray400)),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
