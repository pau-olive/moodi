import 'dart:typed_data';

import 'package:flutter/gestures.dart' show PointerScrollEvent, PointerSignalEvent;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/models.dart';
import '../core/perfil_piezas.dart';
import '../core/i18n.dart';
import '../core/tokens.dart';
import '../core/widgets.dart';

/// **Encuadrar la foto de fondo del perfil** (S·Fondo).
///
/// LA GUÍA ES LA CABECERA DE VERDAD. No un rectángulo con la proporción
/// aproximada ni una máscara: lo que se arrastra aquí dentro es la MISMA pieza
/// que pinta el perfil (`CabeceraPerfilColor`), con el nombre de verdad, la
/// arroba de verdad y los botones de verdad encima. Esa lección salió cara en
/// el editor de portadas de destacados, donde la guía era un círculo genérico
/// y lo que la tarjeta enseñaba después era otra cosa.
///
/// Y sirve para lo segundo que pidió el dueño sin nombrarlo: **ver si el texto
/// se lee**. Con la cabecera de verdad delante, una foto de nieve enseña al
/// momento si el nombre se ha quedado en blanco sobre blanco. (No pasa: el velo
/// vive dentro de la pieza y no se puede apagar. Pero se ve.)
///
/// EL RATÓN MANDA. El dueño prueba esto en un navegador de escritorio, así que
/// el encuadre se hace ARRASTRANDO con el ratón y el acercamiento con una barra
/// y con la rueda. Un pellizco de dos dedos aquí habría dejado a la mitad de la
/// gente sin poder acercar nada — el mismo error que ya se corrigió con el giro
/// del editor de portadas.
class EditorFondoPerfil extends ConsumerStatefulWidget {
  const EditorFondoPerfil({
    super.key,
    required this.bytes,
    required this.me,
    this.inicial,
  });

  /// La foto elegida, todavía SIN SUBIR. Ver `CabeceraPerfilColor.fondoImagen`:
  /// se encuadra antes de que exista ningún fichero, así que arrepentirse no
  /// deja basura en el bucket.
  final Uint8List bytes;

  /// La ficha, para pintar la cabecera de verdad: su color, su nombre, su
  /// arroba y su edad.
  final AppUser me;

  /// El encuadre que ya tenía, si está cambiando una foto que ya estaba.
  final FondoPerfil? inicial;

  @override
  ConsumerState<EditorFondoPerfil> createState() => _EditorFondoPerfilState();
}

class _EditorFondoPerfilState extends ConsumerState<EditorFondoPerfil> {
  late double _x = widget.inicial?.xSaturado ?? 0;
  late double _y = widget.inicial?.ySaturado ?? 0;
  late double _zoom = widget.inicial?.zoomSaturado ?? 1;

  late final MemoryImage _imagen = MemoryImage(widget.bytes);

  /// Cuánto se mueve la foto por píxel arrastrado.
  ///
  /// La alineación va de -1 a 1 sobre TODA la cabecera, así que un arrastre de
  /// punta a punta tiene que recorrer esas dos unidades: dividir por el tamaño
  /// del bloque es lo que hace que la foto siga al ratón en vez de irse
  /// disparada o quedarse pegada.
  void _arrastrar(DragUpdateDetails d, Size caja) {
    setState(() {
      _x = (_x - 2 * d.delta.dx / caja.width).clamp(-1.0, 1.0);
      _y = (_y - 2 * d.delta.dy / caja.height).clamp(-1.0, 1.0);
    });
  }

  void _rueda(PointerSignalEvent ev) {
    if (ev is! PointerScrollEvent) return;
    setState(() => _zoom = (_zoom - ev.scrollDelta.dy / 600).clamp(1.0, 4.0));
  }

  @override
  Widget build(BuildContext context) {
    final me = widget.me;
    final fondo = FondoPerfil(url: '', x: _x, y: _y, zoom: _zoom);

    return Scaffold(
      backgroundColor: T.white,
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            // La cabecera de verdad, viva. Arrastrar aquí dentro mueve la foto.
            LayoutBuilder(
              builder: (c, caja) {
                final tam = Size(caja.maxWidth, 320);
                return Listener(
                  onPointerSignal: _rueda,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onPanUpdate: (d) => _arrastrar(d, tam),
                    child: AbsorbPointer(
                      child: CabeceraPerfilColor(
                        color: me.colorPerfil,
                        fondo: fondo,
                        fondoImagen: _imagen,
                        avatar: MAvatar(me.name, size: 92, ring: false),
                        nombre: me.name,
                        subtitulo: [
                          if (me.arroba != null) '@${me.arroba}',
                          me.city.isEmpty ? '${me.age}' : '${me.age} · ${me.city}',
                        ].join(' · '),
                        rotulo: context.t.profileFondoFrame,
                      ),
                    ),
                  ),
                );
              },
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(T.s5, T.s5, T.s5, 0),
              child: Text(context.t.profileFondoHint, style: T.caption, textAlign: TextAlign.center),
            ),
            // El acercamiento, con barra: en un navegador de escritorio no hay
            // dos dedos con los que pellizcar.
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: T.s5),
              child: Row(
                children: [
                  const Icon(Icons.photo_size_select_large, size: 18, color: T.gray400),
                  Expanded(
                    child: Slider(
                      value: _zoom,
                      min: 1,
                      max: 4,
                      onChanged: (v) => setState(() => _zoom = v),
                    ),
                  ),
                  const Icon(Icons.zoom_in, size: 20, color: T.gray400),
                ],
              ),
            ),
            const Spacer(),
            Padding(
              padding: T.screenPad.add(const EdgeInsets.only(bottom: T.s4)),
              child: Row(
                children: [
                  Expanded(
                    child: GhostButton(
                      context.t.profileFondoReset,
                      onTap: () => setState(() {
                        _x = 0;
                        _y = 0;
                        _zoom = 1;
                      }),
                    ),
                  ),
                  const SizedBox(width: T.s3),
                  Expanded(
                    child: PrimaryButton(
                      context.t.storyEditorDone,
                      onTap: () => Navigator.of(context).pop(
                        FondoPerfil(url: '', x: _x, y: _y, zoom: _zoom),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
