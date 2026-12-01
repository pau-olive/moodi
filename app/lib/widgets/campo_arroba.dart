import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/arroba.dart';
import '../core/i18n.dart';
import '../core/busqueda.dart' show AntiRebote;
import '../core/paleta.dart';
import '../core/tokens.dart';
import '../data/arrobas.dart';

/// **El campo del identificador único**, listo para enchufar en el alta.
///
/// Es una pieza suelta a propósito: la pantalla de alta la está rehaciendo otro
/// agente ahora mismo, así que esto no la toca. Quien la enchufe sólo tiene que
/// darle un `TextEditingController` y escuchar [onEstado]; el resto —validar,
/// comprobar con anti-rebote, pintar el veredicto— lo hace ella.
///
/// ── Lo que hace mientras escribes ────────────────────────────────────────────
/// Tres cosas, y en este orden, porque cuestan cosas muy distintas:
///
///  1. **Filtra la tecla.** Lo que no es una arroba válida no llega a entrar:
///     las mayúsculas se pasan a minúscula al vuelo y lo demás no se escribe.
///     Es mejor que dejar teclear y luego regañar — con `José` la única salida
///     sería borrar y volver a empezar.
///  2. **Valida en local**, sin red: longitud, forma, reservadas. Instantáneo.
///  3. **Pregunta al servidor** si está libre, y sólo si lo de arriba pasó.
///     Con anti-rebote de [_espera]: sin él, escribir "pauolivee" son nueve
///     lecturas de Firestore; con él, una o dos.
///
/// ── Lo que NO hace, y hay que decirlo ────────────────────────────────────────
/// **Esto no reserva nada.** «Libre» es una foto de hace un momento, no una
/// promesa: entre que se pinta y se pulsa el botón, otra persona puede haberla
/// cogido. La reserva es [Arrobas.reserva], la hace el servidor en una
/// transacción, y es la única que decide. Si esta pantalla dijera «libre» y el
/// botón fallara, no es un fallo: es el sistema funcionando.
class CampoArroba extends ConsumerStatefulWidget {
  const CampoArroba({
    super.key,
    required this.controller,
    this.onEstado,
    this.miUid,
    this.autofocus = false,
    this.mostrarAyuda = true,
    this.mostrarLabel = true,
    this.nombre,
  });

  /// Lo tiene la pantalla que lo usa: el alta ya guarda así el nombre y la
  /// fecha, y necesita leer el texto al pulsar «Crear perfil».
  final TextEditingController controller;

  /// Se llama en cada cambio de veredicto. Es lo que el alta necesita para
  /// encender o apagar su botón: sólo [EstadoCampoArroba.libre] (o
  /// [EstadoCampoArroba.mia], al cambiarla desde Ajustes) valen para seguir.
  final ValueChanged<EstadoCampoArroba>? onEstado;

  /// Quién eres, para distinguir «cogida» de «ya es tuya». En el alta todavía
  /// no hay ficha, así que va `null` y no pasa nada.
  final String? miUid;

  final bool autofocus;

  /// La línea de «es único en moodi…». Se puede apagar donde ya se haya
  /// explicado (Ajustes).
  final bool mostrarAyuda;

  /// La etiqueta «Tu identificador» encima del campo. Se apaga donde la
  /// pantalla ya lo dice de título: en `ElegirArrobaScreen` salía DOS VECES, en
  /// cuerpo grande y otra vez en pequeño tres líneas más abajo. La etiqueta de
  /// un campo está para nombrarlo cuando no se sabe qué es; debajo de un título
  /// que lo acaba de decir sólo repite.
  final bool mostrarLabel;

  /// El nombre visible, SÓLO para poder ofrecer alternativas cuando la que se
  /// pide está cogida. Sin él el campo funciona igual, pero no sugiere nada:
  /// las alternativas salen del nombre (`@marta.lopez`, `@martaruiz`), no de
  /// pegarle un número a lo que se tecleó.
  final String? nombre;

  @override
  ConsumerState<CampoArroba> createState() => _CampoArrobaState();
}

/// El veredicto que ve quien usa el campo.
enum EstadoCampoArroba {
  /// Sin escribir nada todavía. No es un error: no se pinta en rojo.
  vacio,

  /// Se ha saltado una regla. El motivo va en [_CampoArrobaState._fallo].
  noVale,

  /// Se está preguntando al servidor.
  comprobando,
  libre,
  cogida,

  /// Ya es la tuya: no hay nada que reservar.
  mia,

  /// No se pudo preguntar. **No** es «cogida»: si la red falla, no se le puede
  /// decir a alguien que su arroba es de otro.
  error,
}

class _CampoArrobaState extends ConsumerState<CampoArroba> {
  /// 350 ms y no los 220 del buscador global: aquí no se está leyendo una lista
  /// que va apareciendo, se está esperando un sí o un no. Preguntar a media
  /// palabra y contestar «cogida» sobre algo que aún no se ha terminado de
  /// escribir es peor que esperar un pelo más.
  static const _espera = Duration(milliseconds: 350);

  final _rebote = AntiRebote(espera: _espera);

  EstadoCampoArroba _estado = EstadoCampoArroba.vacio;
  FalloArroba? _fallo;

  /// Lo último que se preguntó. Sirve para tirar la respuesta de una consulta
  /// vieja que llegue tarde: sin esto, teclear rápido puede pintar el veredicto
  /// de una arroba que ya no es la que hay en el campo.
  String _pedida = '';

  /// Alternativas que están LIBRES, cuando la pedida está cogida.
  List<String> _libres = const [];

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_alEscribir);
    // Puede llegar con texto puesto (una propuesta sacada del nombre, o la
    // arroba que ya se tiene en Ajustes): se valida de entrada.
    if (widget.controller.text.isNotEmpty) _alEscribir();
  }

  @override
  void dispose() {
    widget.controller.removeListener(_alEscribir);
    _rebote.cancela();
    super.dispose();
  }

  void _pon(EstadoCampoArroba e, {FalloArroba? fallo}) {
    if (!mounted) return;
    if (_estado == e && _fallo == fallo) return;
    setState(() {
      _estado = e;
      _fallo = fallo;
      // Las alternativas son de la arroba que se acaba de rechazar: en cuanto
      // el veredicto cambia dejan de venir a cuento.
      if (e != EstadoCampoArroba.cogida) _libres = const [];
    });
    widget.onEstado?.call(e);
  }

  /// ── QUÉ OFRECER CUANDO LA QUE QUIERES ESTÁ COGIDA ──────────────────────
  ///
  /// Con nombres comunes esto va a pasar constantemente: hay muchas Martas y
  /// `@marta` la tendrá una sola. Dejar a la segunda mirando un «ya lo tiene
  /// otra persona» es mandarla a inventarse algo en la pantalla en la que menos
  /// ganas tiene de pensar — el alta.
  ///
  /// Lo que se ofrece son combinaciones del PROPIO nombre —el otro apellido,
  /// sin punto, la inicial delante—, nunca `@marta2`: un número pegado detrás
  /// no es el identificador de nadie, es un número de orden que dice «llegaste
  /// tarde». Ver `proponArrobas`.
  ///
  /// Cuesta una lectura por candidata y **sólo se paga cuando la pedida está
  /// cogida**, que es justo cuando hace falta. Se para en las tres primeras
  /// libres: una lista larga de arrobas parecidas no se lee, se cierra.
  ///
  /// No van con encabezado a propósito: van debajo de «ya lo tiene otra
  /// persona», y tres arrobas en fila justo ahí se leen solas. Un rótulo más
  /// sería una línea de texto para explicar lo que ya se entiende.
  Future<void> _buscaLibres(String pedida) async {
    final n = widget.nombre;
    if (n == null || n.trim().isEmpty) return;
    final claveP = claveArroba(pedida);
    final libres = <String>[];
    for (final c in proponArrobas(n, cuantas: 8)) {
      if (libres.length >= 3) break;
      if (claveArroba(c) == claveP) continue;   // es la misma que ya está cogida
      try {
        final e = await ref
            .read(arrobasProvider)
            .comprueba(c, miUid: widget.miUid)
            .timeout(const Duration(seconds: 6));
        if (e == EstadoArroba.libre) libres.add(c);
      } catch (_) {
        break;   // sin red, mejor no ofrecer nada que ofrecer algo que no vale
      }
    }
    // Mientras se preguntaba, quien escribe ha seguido: lo de ahora manda.
    if (!mounted || _pedida != pedida || _estado != EstadoCampoArroba.cogida) return;
    setState(() => _libres = libres);
  }

  void _alEscribir() {
    final a = normalizaArroba(widget.controller.text);
    _pedida = a;

    if (a.isEmpty) {
      _rebote.cancela();
      _pon(EstadoCampoArroba.vacio);
      return;
    }
    final fallo = validaArroba(a);
    if (fallo != null) {
      _rebote.cancela();
      _pon(EstadoCampoArroba.noVale, fallo: fallo);
      return;
    }

    _pon(EstadoCampoArroba.comprobando);
    _rebote.pide(() => _consulta(a));
  }

  /// Cuánto se espera al veredicto.
  ///
  /// **15 s, y no los 8 de antes.** Ocho parecía de sobra hasta que se vio de
  /// dónde salía el fallo: esta es LA PRIMERA lectura de Firestore de una
  /// sesión recién nacida, y el SDK todavía está montando su canal. Él mismo
  /// tolera diez segundos antes de quejarse ("Could not reach Cloud Firestore
  /// backend"), así que rendirse a los ocho era rendirse ANTES que el propio
  /// SDK: el campo daba "no se ha podido comprobar" mientras la conexión se
  /// estaba abriendo con toda normalidad. Y como el alta exigía `libre` para
  /// dejar entrar, **eso cerraba el registro** (21-ago-2026, el dueño con
  /// `@pauolivez` y el icono de sin conexión).
  static const _paciencia = Duration(seconds: 15);

  Future<void> _consulta(String a, {bool segundoIntento = false}) async {
    try {
      final r = await ref
          .read(arrobasProvider)
          .comprueba(a, miUid: widget.miUid)
          .timeout(_paciencia);
      // Una respuesta que llega tarde no pinta nada: `_pedida` es lo que hay
      // en el campo AHORA, y sin esto teclear rápido enseña el veredicto de
      // una arroba que ya no es la que se está escribiendo.
      if (_pedida != a) return;
      if (r == EstadoArroba.cogida) unawaited(_buscaLibres(a));
      _pon(switch (r) {
        EstadoArroba.libre => EstadoCampoArroba.libre,
        EstadoArroba.cogida => EstadoCampoArroba.cogida,
        EstadoArroba.mia => EstadoCampoArroba.mia,
        EstadoArroba.noVale => EstadoCampoArroba.noVale,
      });
    } catch (e) {
      if (_pedida != a) return;
      // UN TROPIEZO NO ES UNA AVERÍA: se vuelve a preguntar UNA vez antes de
      // decirle a nadie que no se ha podido comprobar. El primer intento de una
      // sesión nueva es justo el que más se cae, y el segundo va sobre un canal
      // ya abierto. Sólo una vez: reintentar en bucle dejaría el campo girando
      // para siempre cuando de verdad no hay red.
      if (!segundoIntento) {
        debugPrint('la arroba no se pudo comprobar, se reintenta: $e');
        // CON UNA ESPERA ENTRE MEDIAS, y no pegado al anterior. Si lo que falla
        // es que la máquina está atragantada —que es el caso medido: con carga,
        // la primera consulta de una sesión nueva pasa de 10 s—, repreguntar en
        // el mismo instante cae en el mismo atasco y el "reintento" no reintenta
        // nada. Un segundo basta para que el canal termine de abrirse.
        //
        // Mientras tanto se sigue enseñando «comprobando»: un error que aparece
        // y desaparece solo es peor que esperar un segundo más.
        _pon(EstadoCampoArroba.comprobando);
        await Future<void>.delayed(const Duration(seconds: 1));
        if (!mounted || _pedida != a) return;
        await _consulta(a, segundoIntento: true);
        return;
      }
      debugPrint('la arroba sigue sin poder comprobarse: $e');
      _pon(EstadoCampoArroba.error);
    }
  }

  /// Volver a preguntar a mano. Es lo que hace tocar el icono de sin conexión:
  /// sin esto, "Inténtalo otra vez" era una instrucción sin botón — había que
  /// adivinar que se arreglaba borrando una letra y volviéndola a escribir.
  void reintenta() {
    final a = _pedida;
    if (a.isEmpty) return;
    _pon(EstadoCampoArroba.comprobando);
    unawaited(_consulta(a));
  }

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    final tx = context.t;
    final malo = _estado == EstadoCampoArroba.noVale ||
        _estado == EstadoCampoArroba.cogida ||
        _estado == EstadoCampoArroba.error;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (widget.mostrarLabel) ...[
          Text(
            tx.arrobaLabel,
            style: T.caption.tintaSuave(context).copyWith(fontSize: 12, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 6),
        ],
        Container(
          height: T.hInput,
          padding: const EdgeInsets.symmetric(horizontal: T.s4),
          decoration: BoxDecoration(
            color: p.oscuro ? p.relleno : T.gray50,
            borderRadius: T.brSm,
            border: Border.all(color: malo ? p.peligro : p.borde),
          ),
          alignment: Alignment.centerLeft,
          child: Row(
            children: [
              // La arroba va PINTADA y no escrita: si estuviera dentro del
              // texto habría que quitarla al guardar, y quien la borrara sin
              // querer se quedaría con un campo que no parece lo que es.
              Text('@', style: T.body.copyWith(color: p.tintaSuave)),
              Expanded(
                child: TextField(
                  controller: widget.controller,
                  autofocus: widget.autofocus,
                  autocorrect: false,
                  enableSuggestions: false,
                  textCapitalization: TextCapitalization.none,
                  keyboardType: TextInputType.text,
                  style: T.body.tinta(context),
                  inputFormatters: const [_FormatoArroba()],
                  decoration: InputDecoration(
                    isDense: true,
                    border: InputBorder.none,
                    hintText: tx.arrobaHint,
                    hintStyle: T.body.copyWith(color: p.tintaSuave),
                  ),
                ),
              ),
              _Veredicto(estado: _estado, onReintentar: reintenta),
            ],
          ),
        ),
        if (_pie(tx) case final texto?) ...[
          const SizedBox(height: 6),
          Text(
            texto,
            // TRES colores y no dos: rojo lo que no vale, VERDE lo que sí, y
            // gris lo que todavía no es un veredicto («comprobando…», la
            // ayuda). Pintar «Libre» del mismo gris que la ayuda era esconder
            // la única respuesta que la persona está esperando.
            style: T.caption.copyWith(
              color: malo
                  ? p.peligro
                  : (_estado == EstadoCampoArroba.libre || _estado == EstadoCampoArroba.mia)
                      ? T.ok
                      : p.tintaSuave,
            ),
          ),
        ],
        if (_libres.isNotEmpty) ...[
          // DEBAJO del motivo, no encima: primero por qué no vale la que
          // pediste, después qué puedes coger. Al revés se lee la solución
          // antes que el problema y hay que releer.
          const SizedBox(height: T.s2),
          Wrap(
            spacing: T.s2,
            runSpacing: T.s2,
            children: [
              for (final a in _libres)
                Semantics(
                  button: true,
                  label: arrobaVisible(a),
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    // Al elegir una se escribe en el campo, y el campo la vuelve
                    // a comprobar: no se da por libre lo que se miró hace unos
                    // segundos. Es el mismo cuidado que con la reserva — la foto
                    // de «libre» no es una promesa.
                    onTap: () {
                      widget.controller.text = a;
                      widget.controller.selection =
                          TextSelection.collapsed(offset: a.length);
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: T.s3, vertical: 8),
                      decoration: BoxDecoration(
                        color: p.accionSuave,
                        borderRadius: T.brFull,
                        border: Border.all(color: p.oscuro ? p.accionTexto.withValues(alpha: 0.35) : T.pinkSoft),
                      ),
                      child: Text(arrobaVisible(a),
                          style: T.caption.copyWith(color: p.sobreAccionSuave, fontWeight: FontWeight.w600)),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ],
    );
  }

  /// La línea de debajo: el motivo si algo va mal, la ayuda si no.
  /// El motivo de rechazo, escrito.
  ///
  /// Vivía en `ArrobaTextos.fallo`, que era un catálogo de textos en paralelo
  /// a los `.arb`. Se queda aquí, que es el único sitio que lo llama, y no en
  /// `core/arroba.dart`: allí está la REGLA (qué se acepta), y esto es cómo se
  /// cuenta, que es otra cosa y cambia por idioma.
  ///
  /// Los dos topes van como ARGUMENTO y no escritos en la frase: son
  /// `kArrobaMin` y `kArrobaMax`, y escribir «3» y «20» dentro de diez
  /// traducciones garantiza que el día que cambien queden diez mentiras.
  String _textoFallo(AppLocalizations t, FalloArroba f) => switch (f) {
        FalloArroba.vacia => '',
        FalloArroba.corta => t.arrobaFalloCorta(kArrobaMin),
        FalloArroba.larga => t.arrobaFalloLarga(kArrobaMax),
        FalloArroba.caracter => t.arrobaFalloCaracter,
        FalloArroba.empiezaMal => t.arrobaFalloEmpiezaMal,
        FalloArroba.terminaMal => t.arrobaFalloTerminaMal,
        FalloArroba.dobleSeparador => t.arrobaFalloDobleSeparador,
        FalloArroba.reservada => t.arrobaFalloReservada,
      };

  String? _pie(AppLocalizations tx) => switch (_estado) {
        EstadoCampoArroba.noVale => _textoFallo(tx, _fallo ?? FalloArroba.caracter),
        EstadoCampoArroba.cogida => tx.arrobaCogida,
        EstadoCampoArroba.error => tx.arrobaErrorRed,
        EstadoCampoArroba.libre => tx.arrobaLibre,
        EstadoCampoArroba.mia => tx.arrobaTuya,
        EstadoCampoArroba.comprobando => tx.arrobaComprobando,
        EstadoCampoArroba.vacio => widget.mostrarAyuda ? tx.arrobaAyuda : null,
      };
}

/// El icono de la derecha del campo. Sin texto: lo dice la línea de debajo, y
/// repetirlo dentro del campo estrecha lo que se puede escribir.
class _Veredicto extends StatelessWidget {
  const _Veredicto({required this.estado, required this.onReintentar});

  final EstadoCampoArroba estado;

  /// Volver a preguntar. Sólo se usa en [EstadoCampoArroba.error]: el texto de
  /// debajo dice "Inténtalo otra vez" y hasta ahora no había NADA que tocar
  /// para intentarlo — había que adivinar que se arreglaba borrando una letra
  /// y volviéndola a escribir. Una instrucción sin botón no es una salida.
  final VoidCallback onReintentar;

  @override
  Widget build(BuildContext context) {
    return switch (estado) {
      EstadoCampoArroba.comprobando => SizedBox(
          width: 16,
          height: 16,
          child: CircularProgressIndicator(strokeWidth: 2, color: context.p.tintaTenue),
        ),
      // VERDE, no rosa. El rosa es el color de la ACCIÓN en moodi —los
      // botones, los enlaces—, así que un tic rosa dentro de un campo se lee
      // como algo que se puede tocar. Este tic no se toca: es un veredicto, y
      // va del mismo verde que la línea de «Libre» de debajo.
      EstadoCampoArroba.libre ||
      EstadoCampoArroba.mia =>
        const Icon(Icons.check_circle, size: 20, color: T.ok),
      EstadoCampoArroba.cogida ||
      EstadoCampoArroba.noVale =>
        Icon(Icons.error_outline, size: 20, color: context.p.peligro),
      // Con rótulo y con gesto: es el único estado del campo del que se sale
      // haciendo algo, así que es el único que es un botón.
      EstadoCampoArroba.error => Semantics(
          button: true,
          label: context.t.arrobaErrorRed,
          excludeSemantics: true,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onReintentar,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Icon(Icons.refresh, size: 20, color: context.p.tintaSobreRelleno),
            ),
          ),
        ),
      EstadoCampoArroba.vacio => const SizedBox(width: 20),
    };
  }
}

/// Lo que se puede teclear en el campo.
///
/// Pasa a minúscula y tira todo lo que no admite [validaArroba] —tildes, `ñ`,
/// espacios, otros alfabetos, emoji— **letra por letra**, así que pegar un
/// nombre entero desde el portapapeles también se limpia. El tope de longitud
/// también se aplica aquí: es más honesto que dejar escribir 40 y decir después
/// que sobran 20.
class _FormatoArroba extends TextInputFormatter {
  const _FormatoArroba();

  @override
  TextEditingValue formatEditUpdate(TextEditingValue antes, TextEditingValue ahora) {
    final b = StringBuffer();
    for (final r in ahora.text.toLowerCase().runes) {
      if (b.length >= kArrobaMax) break;
      final c = String.fromCharCode(r);
      final u = c.codeUnitAt(0);
      final vale = (u >= 0x61 && u <= 0x7a) ||
          (u >= 0x30 && u <= 0x39) ||
          u == 0x2e ||
          u == 0x5f;
      if (vale) b.write(c);
    }
    final limpio = b.toString();
    if (limpio == ahora.text) return ahora;
    // El cursor se recoloca contando cuántas letras han sobrevivido a su
    // izquierda: si no, escribir en medio salta al final en cada tecla.
    final antesDelCursor = ahora.text
        .substring(0, ahora.selection.baseOffset.clamp(0, ahora.text.length))
        .toLowerCase();
    var pos = 0;
    for (final r in antesDelCursor.runes) {
      if (pos >= kArrobaMax) break;
      final u = String.fromCharCode(r).codeUnitAt(0);
      if ((u >= 0x61 && u <= 0x7a) ||
          (u >= 0x30 && u <= 0x39) ||
          u == 0x2e ||
          u == 0x5f) {
        pos++;
      }
    }
    return TextEditingValue(
      text: limpio,
      selection: TextSelection.collapsed(offset: pos.clamp(0, limpio.length)),
    );
  }
}
