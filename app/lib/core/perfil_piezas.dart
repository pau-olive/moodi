import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show KeyDownEvent, LogicalKeyboardKey;

import 'color_perfil.dart';
import 'models.dart' show FondoPerfil;
import 'tokens.dart';

/// LAS PIEZAS DE LA ESTÉTICA DEL PERFIL, sueltas y reutilizables.
///
/// Viven aquí y no dentro de `screens/profile.dart` a propósito: la misma
/// estética la quiere el dueño en **el perfil propio, en la ficha de otra
/// persona y en el alta**, y son tres pantallas de tres sitios distintos. Si la
/// cabecera viviera dentro de una de ellas, las otras dos acabarían con una
/// copia — y las copias se separan a la semana.
///
/// Quien las usa hoy:
///  · `screens/profile.dart` — tu perfil
///  · `screens/onboarding.dart` — el alta, que ES tu perfil rellenándose
///  · `screens/nearby.dart` — la ficha de otra persona (otro agente)
///
/// Son piezas TONTAS: no leen Firestore ni Riverpod, sólo pintan lo que les
/// dan. El avatar se pasa hecho porque cada pantalla decide qué significa
/// tocarlo (abrir tus historias, cambiar tu foto, nada).

/// Algo que se pulsa y que **también se alcanza con el tabulador**.
///
/// Toda la app está hecha de `GestureDetector`, que responde al dedo y al ratón
/// y **a nada más**: no entra en el recorrido del tabulador y no reacciona a
/// Intro. Eso, en una pantalla cualquiera, es una molestia; en EL ALTA es una
/// puerta cerrada — la casilla de "Acepto los Términos" y el botón "Entrar" no
/// se podían alcanzar sin ratón, así que quien no lo usa **no podía entrar en
/// la app**. Y el alta es la única puerta que hay.
///
/// El cerco de foco se pinta con `foregroundDecoration`, ENCIMA del hijo y sin
/// ocupar sitio: un borde normal metería 4 px a cada pieza y descolocaría la
/// paleta de colores y la cabecera. Con esto, tener foco no mueve nada.
///
/// `redondo` para las piezas circulares (los colores, la ✕ de la cabecera);
/// `radio` para las rectangulares.
class PulsableConTeclado extends StatelessWidget {
  const PulsableConTeclado({
    super.key,
    required this.onTap,
    this.etiqueta,
    required this.child,
    this.seleccionado,
    this.redondo = false,
    this.radio,
    this.autofoco = false,
  });

  /// `null` = apagado: ni se pulsa ni entra en el recorrido del tabulador.
  final VoidCallback? onTap;

  /// Lo que dice de sí mismo, como un botón de una sola pieza.
  ///
  /// `null` = **no se toca el árbol de semántica**: se añade sólo el foco de
  /// teclado y el hijo se sigue anunciando tal cual. Hace falta cuando dentro
  /// hay cosas que se anuncian por su cuenta y no se pueden tapar — la casilla
  /// legal del alta lleva dentro los enlaces a los Términos y a la Política de
  /// privacidad, y meterla en un `Semantics` con `excludeSemantics` los borraba
  /// del árbol: dejaban de existir para un lector de pantalla y para el QA.
  final String? etiqueta;
  final Widget child;

  /// Para las piezas de una paleta o una lista: marca cuál está elegida.
  final bool? seleccionado;

  final bool redondo;
  final BorderRadius? radio;
  final bool autofoco;

  @override
  Widget build(BuildContext context) {
    final foco = Focus(
        autofocus: autofoco,
        canRequestFocus: onTap != null,
        // Intro Y barra espaciadora: son las dos que espera cualquiera sobre
        // un botón, y la barra es la que se usa para marcar una casilla.
        onKeyEvent: (nodo, ev) {
          if (ev is! KeyDownEvent || onTap == null) return KeyEventResult.ignored;
          final k = ev.logicalKey;
          if (k == LogicalKeyboardKey.enter ||
              k == LogicalKeyboardKey.numpadEnter ||
              k == LogicalKeyboardKey.space) {
            onTap!();
            return KeyEventResult.handled;
          }
          return KeyEventResult.ignored;
        },
        child: Builder(builder: (context) {
          final conFoco = Focus.of(context).hasFocus;
          final Widget pulsable = GestureDetector(
            onTap: onTap,
            behavior: HitTestBehavior.opaque,
            child: Container(
              foregroundDecoration: conFoco
                  ? BoxDecoration(
                      shape: redondo ? BoxShape.circle : BoxShape.rectangle,
                      borderRadius: redondo ? null : (radio ?? T.brSm),
                      border: Border.all(color: T.pink, width: 2.5),
                    )
                  : null,
              child: child,
            ),
          );
          if (etiqueta == null) return pulsable;
          // ── EL RÓTULO VA DENTRO DEL `Focus`, NO FUERA ──────────────────
          //
          // Parece indiferente y no lo es: `excludeSemantics: true` borra el
          // árbol de semántica de TODO lo que tiene debajo. Puesto por fuera
          // del `Focus`, lo que borraba era el propio nodo del `Focus` — el que
          // dice «esto se puede enfocar» — y de ahí saca Flutter web el
          // `tabindex`. Resultado: un botón que se ve, se pulsa con el ratón y
          // **con el teclado no existe**.
          //
          // Medido en el alta el 21-ago-2026, con el DOM delante: había tres
          // paradas de tabulador —la vista, la fecha y la casilla— y «Entrar»
          // no estaba. Con el formulario entero relleno, no había forma de
          // entrar sin ratón, y el alta es la única puerta de moodi. Y no era
          // sólo el alta: esto es TODO botón de la app que lleve rótulo.
          //
          // Dentro, el `Focus` queda por encima y su nodo sobrevive; lo que se
          // borra es sólo lo de debajo, que es lo que se quería (que el gesto
          // no se anuncie por su cuenta y duplique el rótulo).
          return Semantics(
            button: true,
            enabled: onTap != null,
            selected: seleccionado,
            label: etiqueta,
            // La ACCIÓN, además del gesto de abajo: `excludeSemantics` se lleva
            // la que aportaba el `GestureDetector`, y un botón que no declara
            // saber pulsarse no es un botón para nadie que no use el dedo.
            onTap: onTap,
            excludeSemantics: true,
            child: pulsable,
          );
        }),
      );
    return foco;
  }
}

/// El bloque de color con la cara, el nombre y los datos, y —si se le da— una
/// tarjeta blanca montada sobre su borde de abajo.
///
/// EL COLOR ES EL PERSONAL, el que elige cada uno (ver [ColorPerfil]), no el
/// del mood. El mood manda en Home y en la pantalla de elegirlo; aquí manda la
/// identidad, que es lo que no cambia cada día.
class CabeceraPerfilColor extends StatelessWidget {
  const CabeceraPerfilColor({
    super.key,
    required this.color,
    required this.avatar,
    required this.nombre,
    this.subtitulo,
    this.rotulo,
    this.acciones = const [],
    this.pie,
    this.tarjeta,
    this.alturaTarjeta = 38,
    this.onNombre,
    this.fondo,
    this.fondoImagen,
  });

  final ColorPerfil color;

  /// LA FOTO DE FONDO, si esa persona ha puesto una. `null` = sólo el color,
  /// que es lo que tiene todo el mundo hasta que elige una.
  ///
  /// El color se sigue pintando SIEMPRE debajo: es lo que se ve mientras la
  /// foto baja y lo que queda si el fichero ya no está. Por eso quitar la foto
  /// devuelve el color elegido y no un violeta de fábrica.
  ///
  /// Encima de la foto va un VELO oscuro. No es decoración: el nombre, la
  /// arroba y los botones de la cabecera son blancos, y sobre una foto clara
  /// —nieve, una pared blanca, un cielo a mediodía— desaparecen. El velo es lo
  /// que hace que el texto se lea con CUALQUIER foto, y por eso no es
  /// opcional ni configurable.
  final FondoPerfil? fondo;

  /// De dónde salen los píxeles. Va aparte de [fondo] —que sólo lleva el
  /// encuadre— porque estas piezas son TONTAS: no saben de backends ni de
  /// emuladores, así que no pueden convertir la URL guardada en la del
  /// almacenamiento por el que se está mirando la app. Eso lo hace quien las
  /// usa, con `urlFoto`, y pasa aquí el `NetworkImage` ya montado.
  ///
  /// Y hay una segunda razón, que es la que decidió el diseño: el EDITOR de
  /// encuadre trabaja con una foto que **todavía no se ha subido**. Con un
  /// `ImageProvider` le pasa un `MemoryImage` y ve el resultado de verdad
  /// antes de que exista ningún fichero; con una URL habría que subir primero
  /// y dejar basura en el bucket cada vez que alguien se arrepiente.
  final ImageProvider? fondoImagen;

  /// La cara, ya montada. La pinta quien llama porque sólo esa pantalla sabe
  /// qué hace el toque: abrir tus historias, elegir foto, o nada.
  final Widget avatar;

  final String nombre;

  /// "25 años · Barcelona". Sin él no se deja el hueco.
  final String? subtitulo;

  /// Arriba a la izquierda ("Mi perfil"). Opcional: la ficha de otra persona no
  /// lleva rótulo.
  final String? rotulo;

  /// Arriba a la derecha: la pastilla de corazones, el engranaje, una ✕…
  final List<Widget> acciones;

  /// Debajo de los datos: la pastilla del mood, el selector de color…
  final Widget? pie;

  /// La tarjeta blanca que monta sobre el borde. Quien la coloca tiene que
  /// dejar debajo [alturaTarjeta] px de aire, porque sobresale.
  final Widget? tarjeta;
  final double alturaTarjeta;

  /// Tocar el nombre. Sin esto el nombre no es pulsable.
  final VoidCallback? onNombre;

  @override
  Widget build(BuildContext context) {
    final nombreWidget = Text(
      nombre,
      style: T.titleXl.copyWith(color: T.white),
      textAlign: TextAlign.center,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    );

    // EL HUECO DE LA TARJETA SE RESERVA AQUÍ, y no es un ajuste de márgenes:
    // es lo que hace que la tarjeta SE PUEDA PULSAR.
    //
    // Estaba puesta con `Positioned(bottom: -alturaTarjeta)` y `Clip.none`, o
    // sea volando POR FUERA del Stack. En Flutter, un hijo que se pinta fuera
    // de los límites de su padre se ve pero **no recibe toques**: el toque no
    // llega ni a probarse, porque el propio Stack rechaza cualquier punto que
    // caiga fuera de su tamaño. La mitad de abajo de la tarjeta —justo donde
    // están los rótulos "Seguidores" y "Seguidos"— era zona muerta.
    //
    // Con este relleno transparente el Stack mide lo que ocupa TODO, incluida
    // la parte que monta por debajo del color, y la tarjeta va a `bottom: 0`:
    // se ve exactamente igual y ahora sí se pulsa entera. Quien lo coloca ya
    // no tiene que dejar hueco después (ver los `SizedBox` de profile.dart y
    // de nearby.dart, que bajaron de `38 + T.s5` a `T.s5`).
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Padding(
          padding: EdgeInsets.only(bottom: tarjeta == null ? 0 : alturaTarjeta),
          child: _ConFondo(
            color: color,
            fondo: fondo,
            fondoImagen: fondoImagen,
            child: Container(
          width: double.infinity,
          decoration: BoxDecoration(
            // El color va SIEMPRE, haya foto o no. Con foto queda debajo —se
            // ve mientras baja y si el fichero ya no está—, así que quitarla
            // devuelve el color elegido sin tener que guardar nada más.
            gradient: fondo == null ? degradadoPerfil(color.color) : null,
            color: fondo == null ? null : Colors.transparent,
            borderRadius: const BorderRadius.vertical(bottom: Radius.circular(T.rXl)),
          ),
          // El hueco de abajo es donde cae la tarjeta. Sin tarjeta no hace
          // falta, y dejarlo sería un pegote de color vacío.
          padding: EdgeInsets.fromLTRB(
            T.s5,
            MediaQuery.of(context).padding.top + T.s4,
            T.s5,
            // Con tarjeta, el bloque termina ANTES y ella monta más: en la
            // maqueta la tarjeta se come casi la mitad del borde de color. Con
            // 54 px de hueco y 30 de vuelo la cabecera salía larga y la tarjeta
            // apenas asomaba por debajo.
            tarjeta == null ? T.s6 : 40,
          ),
          child: Column(
            children: [
              if (rotulo != null || acciones.isNotEmpty)
                Row(
                  children: [
                    if (rotulo != null)
                      Text(rotulo!,
                          style: T.label.copyWith(
                              fontSize: 14, color: T.white.withValues(alpha: 0.92))),
                    const Spacer(),
                    for (final a in acciones) ...[a, const SizedBox(width: T.s2)],
                  ],
                ),
              const SizedBox(height: T.s5),
              avatar,
              const SizedBox(height: T.s4),
              // Nodo PROPIO, y de cabecera. Suelto, el texto se fundía en el
              // nodo de la cabecera, que también lleva los botones de arriba, y
              // en web un nodo con hijos pierde su rótulo: el lector de
              // pantalla no decía de quién era el perfil (lo cazó el barrido
              // seguir-ficha: «Ana Privada» se veía y no estaba en el árbol).
              if (onNombre == null)
                Semantics(container: true, header: true, child: nombreWidget)
              else
                Semantics(
                  button: true,
                  label: nombre,
                  excludeSemantics: true,
                  child: GestureDetector(
                    onTap: onNombre,
                    behavior: HitTestBehavior.opaque,
                    child: nombreWidget,
                  ),
                ),
              if (subtitulo != null) ...[
                const SizedBox(height: 2),
                Semantics(
                  container: true,
                  child: Text(subtitulo!,
                      style: T.body.copyWith(fontSize: 15, color: T.white.withValues(alpha: 0.86))),
                ),
              ],
              if (pie != null) ...[const SizedBox(height: T.s5), pie!],
            ],
          ),
        ),
        ),
        ),
        if (tarjeta != null)
          Positioned(left: T.s5, right: T.s5, bottom: 0, child: tarjeta!),
      ],
    );
  }
}

/// El color, la foto y el velo detrás de la cabecera, en ese orden.
///
/// Existe como pieza aparte y no como tres líneas dentro de la cabecera porque
/// el EDITOR de encuadre tiene que pintar exactamente esto mismo mientras se
/// arrastra la foto. Si fueran dos trozos de código, lo que se ve al encuadrar
/// y lo que queda guardado se separarían — que es justo el error que ya se
/// pagó con la guía circular del editor de portadas: **la guía tiene que ser
/// la forma real en la que se va a ver**.
///
/// Sin foto no envuelve nada: devuelve el hijo tal cual, así que una cabecera
/// sin fondo se pinta EXACTAMENTE igual que antes de que esto existiera.
class _ConFondo extends StatelessWidget {
  const _ConFondo({
    required this.color,
    required this.fondo,
    required this.fondoImagen,
    required this.child,
  });

  final ColorPerfil color;
  final FondoPerfil? fondo;
  final ImageProvider? fondoImagen;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final f = fondo;
    final img = fondoImagen;
    if (f == null || img == null) return child;

    return Stack(
      children: [
        // 1 · EL COLOR. Debajo del todo y siempre: es lo que se ve mientras la
        //     foto baja, y lo que queda si el fichero ya no está.
        Positioned.fill(
          child: ClipRRect(
            borderRadius: const BorderRadius.vertical(bottom: Radius.circular(T.rXl)),
            child: DecoratedBox(decoration: BoxDecoration(gradient: degradadoPerfil(color.color))),
          ),
        ),
        // 2 · LA FOTO, encuadrada. `cover` llena el bloque y la alineación la
        //     corre por el eje que sobra; el zoom la acerca por encima de eso.
        //     `ClipRect` es obligatorio: sin él, una foto acercada se sale del
        //     bloque y se pinta sobre la pantalla de debajo.
        Positioned.fill(
          child: ClipRRect(
            borderRadius: const BorderRadius.vertical(bottom: Radius.circular(T.rXl)),
            child: Transform.scale(
              scale: f.zoomSaturado,
              child: Image(
                image: img,
                fit: BoxFit.cover,
                alignment: Alignment(f.xSaturado, f.ySaturado),
                // Si la foto no baja, no se pinta un icono roto: se deja ver el
                // color de debajo, que es un perfil correcto y no uno averiado.
                errorBuilder: (_, _, _) => const SizedBox.shrink(),
              ),
            ),
          ),
        ),
        // 3 · EL VELO. Ver el comentario de `CabeceraPerfilColor.fondo`: el
        //     texto de encima es BLANCO y sin esto desaparece sobre cualquier
        //     foto clara. Es más denso arriba y abajo —donde están los botones
        //     y el nombre— y más suave en medio, que es donde suele estar la
        //     cara.
        Positioned.fill(
          child: ClipRRect(
            borderRadius: const BorderRadius.vertical(bottom: Radius.circular(T.rXl)),
            child: const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0x8C000000), Color(0x59000000), Color(0x99000000)],
                  stops: [0, 0.45, 1],
                ),
              ),
            ),
          ),
        ),
        child,
      ],
    );
  }
}

/// Un botón redondo y translúcido para la cabecera de color (el engranaje, la
/// ✕ del alta).
class BotonCabecera extends StatelessWidget {
  const BotonCabecera({super.key, required this.icono, required this.etiqueta, required this.onTap});

  final IconData icono;
  final String etiqueta;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => PulsableConTeclado(
        onTap: onTap,
        etiqueta: etiqueta,
        redondo: true,
        child: Container(
          width: 34,
          height: 34,
          decoration:
              BoxDecoration(color: T.white.withValues(alpha: 0.22), shape: BoxShape.circle),
          child: Icon(icono, size: 18, color: T.white),
        ),
      );
}

/// La paleta de colores personales, para elegir uno.
///
/// Se pinta igual en el alta y en Ajustes: son el mismo gesto y no pueden
/// verse distintos.
class SelectorColorPerfil extends StatelessWidget {
  const SelectorColorPerfil({
    super.key,
    required this.elegido,
    required this.onElegir,
    this.sobreColor = false,
  });

  final ColorPerfil elegido;
  final ValueChanged<ColorPerfil> onElegir;

  /// Sobre el propio bloque de color (en el alta) el marcador de "elegido" va
  /// en blanco; sobre fondo blanco (Ajustes), en tinta.
  final bool sobreColor;

  @override
  Widget build(BuildContext context) {
    final marca = sobreColor ? T.white : T.ink;
    return Wrap(
      spacing: T.s3,
      runSpacing: T.s3,
      alignment: WrapAlignment.center,
      children: [
        for (final c in ColorPerfil.values)
          PulsableConTeclado(
            onTap: () => onElegir(c),
            etiqueta: c.clave,
            seleccionado: c == elegido,
            redondo: true,
            child: Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: c.color,
                shape: BoxShape.circle,
                border: c == elegido ? Border.all(color: marca, width: 3) : null,
              ),
              child: c == elegido
                  ? Icon(Icons.check, size: 18, color: T.white)
                  : null,
            ),
          ),
      ],
    );
  }
}
