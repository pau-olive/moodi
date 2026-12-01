import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart' show SemanticsRole;
import 'package:flutter/services.dart';
import '../screens/corazones.dart';
import 'i18n.dart';
import 'mood.dart';
import 'paleta.dart';
import 'tokens.dart';

// ── Avatar ──────────────────────────────────────────────────────────────
/// Avatar redondo. Con `photoUrl` enseña la foto de perfil; sin ella cae al
/// marcador con la inicial sobre el tinte del mood, que es lo que hacía siempre
/// (y lo que sigue haciendo cualquier llamada que no pase foto).
class MAvatar extends StatelessWidget {
  const MAvatar(
    this.name, {
    super.key,
    this.mood,
    this.size = 48,
    this.ring = false,
    this.ringWidth = 2.5,
    this.ringColor,
    this.photoUrl,
  })  : yaVistas = false,
        _abrir = null;

  /// Avatar de alguien que **tiene una historia que ver**: pinta el aro y, al
  /// pulsarlo, la abre.
  ///
  /// Existe para que las dos cosas no se puedan separar. Eran decisiones
  /// sueltas —una pantalla pintaba el aro y otra decidía qué hacía el toque— y
  /// se separaron: en el mapa, tocar una cara con aro abría una tarjeta con sus
  /// datos en vez de la historia. El dueño lo dijo así: «siempre que me ponga
  /// en la foto de perfil que alguien tiene redondita, ha de abrir la historia
  /// sí o sí».
  ///
  /// Pedir el aro por aquí es pasar **cómo se abre**, así que un aro que no
  /// lleve a ninguna parte no se puede escribir. Y al revés: si no hay
  /// historia, `MAvatar` a secas, sin aro y sin gesto.
  const MAvatar.conHistoria(
    this.name, {
    super.key,
    required VoidCallback abrir,
    this.yaVistas = false,
    this.mood,
    this.size = 48,
    this.ringWidth = 2.5,
    this.ringColor,
    this.photoUrl,
  })  : ring = true,
        _abrir = abrir;

  /// Avatar con **el aro de historia, pero sin gesto propio**: quien lo
  /// envuelve es el que abre.
  ///
  /// Es la excepción que [ring] ya contemplaba —«el que ya trae su propio gesto
  /// por fuera»— escrita con nombre, para no tener que poner `ring: true` a
  /// mano y, sobre todo, para no repetir en cada pantalla de qué color va el
  /// aro según [yaVistas]: eso se decide AQUÍ, en un solo sitio, que es lo que
  /// impedía que los tres estados del aro se separasen.
  ///
  /// Existe por la chincheta del mapa (28-ago-2026). El dueño pidió que tocar
  /// una chincheta abra SIEMPRE el cartel de la persona, tenga historia o no
  /// («da igual que tenga una historia; en el mapa se ha de abrir ese menú»), y
  /// que la historia se entre por el botón «Historia» de ese cartel. Con
  /// [MAvatar.conHistoria] eso no se puede: el avatar se quedaba el toque y el
  /// cartel no llegaba a verse nunca.
  ///
  /// **La regla de fondo no se rompe.** Lo que prohíbe [ring] es un aro que no
  /// lleve a ninguna parte, y aquí sí lleva: el marcador entero es un botón y
  /// el cartel que abre tiene el botón «Historia» a un toque. Quien use este
  /// constructor está prometiendo eso, y por eso es un constructor con nombre y
  /// no un `ring: true` suelto — se ve en la llamada quién hace la promesa.
  const MAvatar.aroHistoria(
    this.name, {
    super.key,
    this.yaVistas = false,
    this.mood,
    this.size = 48,
    this.ringWidth = 2.5,
    this.photoUrl,
  })  : ring = true,
        ringColor = null,
        _abrir = null;

  /// Ya las has visto TODAS: el aro se pinta gris en vez de a color.
  ///
  /// Son tres estados, no dos, y el tercero es el que hace que el aro sirva
  /// para algo: sin historia no hay aro, con historia sin ver el aro va a
  /// color, y con todo visto se apaga a gris. Si todo estuviera siempre de
  /// color, el aro no distinguiría nada —que era la queja: "no se pone la
  /// redondita gris"—.
  ///
  /// **Todas**, no alguna: con dos historias y una vista, sigue a color, que es
  /// lo que queda por ver. Y si esa persona publica una nueva después, la
  /// cuenta cambia sola y el aro vuelve a color sin que nadie lo toque.
  ///
  /// Gris `T.gray400` y no `gray200`: tiene que verse sobre el blanco de la app
  /// y sobre el mapa claro, y a la vez no confundirse con no tener aro.
  final bool yaVistas;

  /// Abrir SU historia. Sólo lo pone `MAvatar.conHistoria`, y cuando está
  /// puesto el aro también: los dos salen del mismo sitio a propósito.
  final VoidCallback? _abrir;

  final String name;
  final Mood? mood;
  final double size, ringWidth;

  /// El aro **hay que pedirlo**. Venía de serie, y eso convertía a cada
  /// pantalla nueva en una promesa sin comprobar: en la app el aro de color
  /// alrededor de una cara significa "tiene historias que mirar", así que los
  /// sitios que no decían nada prometían historias que nadie había mirado si
  /// existen. Es lo que vio el dueño ("se les marca una redonda cuando no
  /// tienen ninguna historia") y lo que ya había mordido en la lista de
  /// seguidores, en las solicitudes y en Editar perfil.
  ///
  /// Con el defecto al revés, olvidarse sale barato --un avatar sin aro-- en
  /// vez de caro: quien de verdad tiene historias, que lo diga.
  ///
  /// **Y si hay aro, pulsarlo tiene que abrir la historia.** Para eso está
  /// `MAvatar.conHistoria`, que pide las dos cosas de una vez. Poner `ring:
  /// true` a mano es decir "aro sin historia detrás", y eso es justo lo que no
  /// puede haber: un aro que no lleva a ninguna parte engaña más que no
  /// ponerlo. Queda para el aro que NO es de historias --el marco blanco de la
  /// pantalla de llamada-- y para el que ya trae su propio gesto por fuera.
  final bool ring;
  final Color? ringColor;

  /// Foto de perfil. `null` (lo normal en quien no ha subido ninguna) ⇒ inicial.
  final String? photoUrl;

  @override
  Widget build(BuildContext context) {
    final cara = _cara(context);
    if (_abrir == null) return cara;
    // El objetivo táctil es el avatar entero, aro incluido: quien apunta al
    // borde de colores está apuntando justo a lo que le prometieron.
    return Semantics(
      button: true,
      label: context.t.personA11yOpenStories(name),
      child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: _abrir, child: cara),
    );
  }

  Widget _cara(BuildContext context) {
    // El color del aro NO sale del mood. Salía (`mood?.solid`), y por eso en la
    // lista había aros rosas, morados, naranjas, azules y amarillos: uno por
    // mood. Mientras el aro signifique "mood" no puede significar "historia sin
    // ver", que es para lo único que sirve; y el mood ya se ve en su chapita y
    // en el texto, no necesita el aro además.
    //
    // Tampoco el color personal del perfil, por lo mismo: serían otra vez dos
    // significados peleándose por el mismo círculo. Un solo color de marca para
    // "te queda por ver", igual para todos, y el gris para "ya vista". Dos
    // estados que se distinguen de lejos y que se ven tanto sobre el blanco de
    // la app como sobre el mapa claro.
    //
    // `ringColor` sigue mandando cuando se pide a mano: el marco blanco de la
    // pantalla de llamada y el gris de Editar perfil no son aros de historia.
    final p = context.p;
    final rc = ringColor ?? (yaVistas ? p.tintaTenue : p.accion);
    final inner = size - (ring ? (ringWidth + T.s1) * 2 : 0);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: ring ? Border.all(color: rc, width: ringWidth) : null,
      ),
      child: Center(
        child: Container(
          width: inner,
          height: inner,
          decoration: BoxDecoration(shape: BoxShape.circle, color: avatarTint(mood)),
          alignment: Alignment.center,
          clipBehavior: Clip.antiAlias,
          child: (photoUrl == null || photoUrl!.isEmpty)
              ? Text(
                  initials(name),
                  style: T.label.copyWith(fontSize: inner * 0.4, color: mood?.onEn(context) ?? p.tintaSobreRelleno, fontWeight: FontWeight.w600),
                )
              // Si la foto no carga (URL caducada, red caída) se vuelve a la
              // inicial en vez de dejar el hueco roto: el avatar nunca falla.
              : Image.network(
                  photoUrl!,
                  width: inner,
                  height: inner,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => Text(
                    initials(name),
                    style: T.label.copyWith(fontSize: inner * 0.4, color: mood?.onEn(context) ?? p.tintaSobreRelleno, fontWeight: FontWeight.w600),
                  ),
                ),
        ),
      ),
    );
  }
}

// ── Chips de mood ───────────────────────────────────────────────────────
/// El emoji de un mood **apagado**: el que está ahí pero con el que ahora
/// mismo no puedes hacer nada.
///
/// Hace falta porque un icono y un emoji no se apagan igual. Al icono se le
/// cambiaba el color y ya —`T.gray400` sobre el chip claro, `T.gray200` sobre
/// la bolita oscura del mapa—; un emoji trae sus colores dentro de la imagen y
/// no hay `color:` que valga.
///
/// Lo que se hace, entonces, es **quitarle el color, no la luz**. Apagado
/// significa "sin color": es la misma señal que daba el icono gris, se lee
/// igual sobre fondo claro y sobre fondo oscuro y —lo importante— **conserva
/// el dibujo**. Bajar sólo la opacidad no servía: sobre la bolita oscura del
/// mapa, acercar el emoji al fondo es acercarlo al negro, y el confeti o la
/// copa desaparecían justo donde tenían que seguir viéndose.
///
/// De ahí los dos modos, que son el mismo criterio con dos fondos distintos:
///  - **claro** (chip sin elegir, selector de la cámara): grises tal cual y
///    55 % de opacidad, que sobre `T.gray100` cae donde caía `T.gray400`.
///  - **oscuro** (`sobreOscuro`, la bolita de ambiente): los grises se
///    comprimen hacia arriba (`0,55·luz + 105`) en vez de bajar la opacidad,
///    así que el emoji sale en la banda clara de `T.gray200` y se recorta
///    contra el disco oscuro en lugar de fundirse con él.
class MoodEmoji3DApagado extends StatelessWidget {
  const MoodEmoji3DApagado(this.mood, {super.key, this.size = 20, this.sobreOscuro = false});

  final Mood mood;
  final double size;

  /// El emoji va sobre un fondo oscuro y hay que apagarlo hacia el gris claro,
  /// no hacia el fondo.
  final bool sobreOscuro;

  /// Luminancia de toda la vida (Rec. 709), la misma para los tres canales.
  static const List<double> _grises = <double>[
    0.2126, 0.7152, 0.0722, 0, 0, //
    0.2126, 0.7152, 0.0722, 0, 0, //
    0.2126, 0.7152, 0.0722, 0, 0, //
    0, 0, 0, 1, 0, //
  ];

  /// La misma luminancia, pero metida en la banda 105-245: sobre un disco
  /// oscuro el gris tiene que ser claro para verse. El canal alfa se queda
  /// intacto, así que lo transparente del emoji sigue transparente y el
  /// sumando no pinta un cuadrado gris alrededor.
  static const List<double> _grisesClaros = <double>[
    0.1169, 0.3934, 0.0397, 0, 105, //
    0.1169, 0.3934, 0.0397, 0, 105, //
    0.1169, 0.3934, 0.0397, 0, 105, //
    0, 0, 0, 1, 0, //
  ];

  @override
  Widget build(BuildContext context) {
    final emoji = MoodEmoji3D(mood, size: size);
    return ColorFiltered(
      colorFilter: ColorFilter.matrix(sobreOscuro ? _grisesClaros : _grises),
      child: sobreOscuro ? emoji : Opacity(opacity: 0.55, child: emoji),
    );
  }
}

class MoodChipLarge extends StatefulWidget {
  const MoodChipLarge({super.key, required this.mood, required this.active, required this.onTap, this.cuantos = 0});

  final Mood mood;
  final bool active;
  final VoidCallback onTap;

  /// Gente cerca con este mood. Cero no se pinta: un puñado de ceros se lee
  /// como "aquí no hay nadie nunca" y encima llena la rejilla de ruido.
  final int cuantos;

  @override
  State<MoodChipLarge> createState() => _MoodChipLargeState();
}

class _MoodChipLargeState extends State<MoodChipLarge> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: T.mFast, lowerBound: 0, upperBound: 1);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  Future<void> _pop() async {
    HapticFeedback.lightImpact();
    await _c.forward();
    await _c.reverse();
  }

  @override
  Widget build(BuildContext context) {
    final m = widget.mood;
    final on = widget.active;
    final reduce = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    return GestureDetector(
      onTap: () {
        if (!reduce) _pop();
        widget.onTap();
      },
      child: AnimatedBuilder(
        animation: _c,
        builder: (_, child) => Transform.scale(scale: 1 + _c.value * 0.06, child: child),
        child: AnimatedContainer(
          duration: T.mFast,
          height: T.hMoodChip,
          padding: const EdgeInsets.symmetric(horizontal: T.s4),
          decoration: BoxDecoration(
            color: on ? m.solidEn(context) : context.p.relleno,
            borderRadius: T.brMd,
            boxShadow: on ? context.p.sombra1 : null,
          ),
          child: Row(
            children: [
              // 20 px: el emoji ocupa lo que ocupaba el icono, que aquí ya
              // era holgado. Sin elegir va apagado —ver [MoodEmoji3DApagado]—,
              // que es el papel que hacía el `T.gray400`.
              on ? MoodEmoji3D(m, size: 20) : MoodEmoji3DApagado(m, size: 20),
              const SizedBox(width: T.s2),
              Expanded(
                child: Text(
                  m.etiqueta(context.t),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: T.label.copyWith(color: on ? m.sobreSolidEn(context) : context.p.tintaSuave),
                ),
              ),
              if (widget.cuantos > 0) ...[
                Semantics(
                  label: context.t.moodPeopleCount(widget.cuantos),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                    decoration: BoxDecoration(
                      color: on ? m.sobreSolidEn(context).withValues(alpha: 0.22) : context.p.superficie,
                      borderRadius: T.brFull,
                    ),
                    child: Text(
                      '${widget.cuantos}',
                      style: T.tabular(T.caption).copyWith(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: on ? m.sobreSolidEn(context) : m.solidEn(context),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
              ],
              if (on) Icon(Icons.check, size: 18, color: m.sobreSolidEn(context)),
            ],
          ),
        ),
      ),
    );
  }
}

class MoodChipSmall extends StatelessWidget {
  const MoodChipSmall(this.mood, {super.key, this.compact = false});

  final Mood mood;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: T.hChipSmall,
      constraints: const BoxConstraints(maxWidth: double.infinity),
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(color: mood.softEn(context), borderRadius: T.brFull),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          // 17 y no los 14 del icono: a 14 px el confeti de Fiesta y la copa
          // del After pierden el dibujo y quedan en mancha de color, que es
          // justo lo que el emoji venía a arreglar. Caben de sobra: el chip
          // mide `T.hChipSmall` (32) y el texto de al lado no se mueve.
          MoodEmoji3D(mood, size: 17),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              mood.etiqueta(context.t),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: T.caption.copyWith(color: mood.onEn(context), fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}

// ── Botones ─────────────────────────────────────────────────────────────
class PrimaryButton extends StatelessWidget {
  const PrimaryButton(this.label, {super.key, this.onTap, this.icon, this.loading = false, this.color, this.textColor});

  final String label;
  final VoidCallback? onTap;
  final IconData? icon;
  final bool loading;
  final Color? color, textColor;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null && !loading;
    final p = context.p;
    final bg = enabled ? (color ?? p.accion) : p.rellenoAlto;
    final fg = enabled ? (textColor ?? p.sobreAccion) : p.tintaTenue;
    return Semantics(
      button: true,
      enabled: enabled,
      label: label,
      child: GestureDetector(
        onTap: enabled ? onTap : null,
        child: Container(
          height: T.hPrimary,
          decoration: BoxDecoration(color: bg, borderRadius: T.brMd),
          alignment: Alignment.center,
          child: loading
              ? SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.4, color: fg))
              : Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(label, style: T.label.copyWith(color: fg)),
                    if (icon != null) ...[const SizedBox(width: T.s2), Icon(icon, size: 18, color: fg)],
                  ],
                ),
        ),
      ),
    );
  }
}

class GhostButton extends StatelessWidget {
  const GhostButton(this.label, {super.key, this.onTap, this.color});

  final String label;
  final VoidCallback? onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    // El mismo botón aparece en pantallas claras y sobre el negro del visor de
    // fotos. Con `T.ink` fijo, allí se pintaba negro sobre negro: se veía el
    // recuadro y ningún texto (QA 10-ago-2026 #3). El call-site del visor está
    // en otra pantalla, así que el color se decide aquí, mirando el fondo del
    // `Scaffold` que lo contiene. En una hoja modal no hay `Scaffold` encima
    // (la hoja vive en el overlay del `Navigator`), así que cae a claro, que es
    // lo que son todas las hojas de moodi.
    final fondo = Scaffold.maybeOf(context)?.widget.backgroundColor;
    final oscuro = fondo != null && ThemeData.estimateBrightnessForColor(fondo) == Brightness.dark;
    return Semantics(
      button: true,
      label: label,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          height: T.hGhost,
          decoration: BoxDecoration(
            borderRadius: T.brMd,
            border: Border.all(color: oscuro ? T.white.withValues(alpha: 0.55) : context.p.borde, width: 1.5),
          ),
          alignment: Alignment.center,
          child: Text(label, style: T.label.copyWith(color: color ?? (oscuro ? T.white : context.p.tinta))),
        ),
      ),
    );
  }
}

// ── Cabecera ────────────────────────────────────────────────────────────
class MHeader extends StatelessWidget {
  const MHeader({super.key, this.title, this.wordmark = false, this.back = false, this.actions = const [], this.onBack, this.titleStyle});

  final String? title;
  final bool wordmark, back;
  final List<Widget> actions;
  final VoidCallback? onBack;
  final TextStyle? titleStyle;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: T.hHeader,
      child: Padding(
        padding: T.screenPad,
        child: Row(
          children: [
            if (back)
              // Con rotulo («Atrás»): la flecha pelada salia al arbol de
              // accesibilidad como un nodo SIN nombre, asi que con lector de
              // pantalla no habia manera de salir de Avisos (ni de ninguna
              // pantalla con esta cabecera), y el barrido tampoco la encontraba.
              Semantics(
                container: true,
                button: true,
                label: MaterialLocalizations.of(context).backButtonTooltip,
                child: GestureDetector(
                  onTap: onBack ?? () => Navigator.of(context).maybePop(),
                  behavior: HitTestBehavior.opaque,
                  child: SizedBox(width: T.touchMin, height: T.touchMin, child: Icon(Icons.arrow_back_ios_new, size: 20, color: context.p.tinta)),
                ),
              ),
            if (wordmark)
              Text('moodi', style: T.title.tinta(context).copyWith(fontSize: 24, fontWeight: FontWeight.w700, letterSpacing: -1))
            else if (title != null)
              Expanded(child: Text(title!, style: titleStyle ?? T.titleXl.tinta(context), maxLines: 1, overflow: TextOverflow.ellipsis)),
            if (wordmark) const Spacer(),
            // Sin título no hay `Expanded` que empuje, así que las acciones se
            // quedaban pegadas a la flecha de atrás, arriba a la izquierda.
            if (!wordmark && title == null) const Spacer(),
            ...actions,
          ],
        ),
      ),
    );
  }
}

/// Contador fijo de CORAZONES recibidos (pastilla rosa del header) y única
/// puerta de la bandeja S12: los corazones no tienen pestaña propia.
///
/// Por eso el `onTap` por defecto abre la pantalla — así funciona igual en las
/// cuatro cabeceras (Home, Cerca, Radar y Perfil) sin que ninguna tenga que
/// enterarse. Sí, esto hace que `core/` conozca una pantalla; es la manera de
/// que "se abre sólo desde el contador" sea verdad en todas a la vez.
class HeartCounter extends StatelessWidget {
  const HeartCounter(this.count, {super.key, this.onTap});

  final int count;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    // Con rotulo, como la campana de al lado: sin el, un lector de pantalla
    // solo decia «0» y no habia forma de saber que era (ni de pulsarlo por su
    // nombre). Los hijos se excluyen para que no repita el numero suelto.
    return Semantics(
      container: true,
      button: true,
      excludeSemantics: true,
      label: '${context.t.heartsTitle}: $count',
      child: GestureDetector(
      onTap: onTap ??
          () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const CorazonesScreen())),
      child: Container(
        height: 32,
        padding: const EdgeInsets.symmetric(horizontal: 11),
        decoration: BoxDecoration(color: context.p.accionSuave, borderRadius: T.brFull),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.favorite, size: 15, color: context.p.accionTexto),
            const SizedBox(width: 5),
            Text('$count', style: T.tabular(T.caption).copyWith(fontWeight: FontWeight.w700, color: context.p.sobreAccionSuave)),
          ],
        ),
      ),
      ),
    );
  }
}

class IconAction extends StatelessWidget {
  const IconAction(this.icon, {super.key, this.onTap, this.color, this.size = 22, this.badge = false});

  final IconData icon;
  final VoidCallback? onTap;
  final Color? color;
  final double size;
  final bool badge;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: SizedBox(
        width: T.touchMin,
        height: T.touchMin,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Icon(icon, size: size, color: color ?? context.p.tinta),
            if (badge)
              Positioned(
                right: 9,
                top: 10,
                child: Container(width: 8, height: 8, decoration: BoxDecoration(color: context.p.accion, shape: BoxShape.circle)),
              ),
          ],
        ),
      ),
    );
  }
}

// ── Segmented (Lista | Radar) ───────────────────────────────────────────
class Segmented extends StatelessWidget {
  const Segmented({super.key, required this.options, required this.index, required this.onChanged});

  final List<String> options;
  final int index;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 40,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(color: context.p.relleno, borderRadius: T.brFull),
      child: Row(
        children: List.generate(options.length, (i) {
          final on = i == index;
          return Expanded(
            child: GestureDetector(
              onTap: () => onChanged(i),
              behavior: HitTestBehavior.opaque,
              child: AnimatedContainer(
                duration: T.mFast,
                decoration: BoxDecoration(
                  color: on ? context.p.superficieAlta : Colors.transparent,
                  borderRadius: T.brFull,
                  boxShadow: on ? context.p.sombra1 : null,
                ),
                alignment: Alignment.center,
                child: Text(options[i], style: T.label.copyWith(color: on ? context.p.tinta : context.p.tintaSuave)),
              ),
            ),
          );
        }),
      ),
    );
  }
}

// ── Tab bar con FAB central de cámara ───────────────────────────────────
class MTabBar extends StatelessWidget {
  const MTabBar({super.key, required this.index, required this.onTap, required this.onCamera, this.chatBadge = 0, this.profileDot = false});

  final int index;
  final ValueChanged<int> onTap;
  /// El FAB central. En el handoff nuevo ya no abre "Compartir" (la antigua
  /// S50, que desaparece) sino el flujo de la foto: S70 → S71 → S73.
  final VoidCallback onCamera;
  final int chatBadge;
  final bool profileDot;

  // AQUI ESTABA EL MOOD EN LA PESTANA DE PERFIL, y ya no esta.
  //
  // Se puso por encargo (ha de salir el emoji del mood en cuestion) y el
  // dueno lo corto al verlo. Tenia razon: las otras cuatro pestanas son cuatro
  // siluetas del mismo gris, y una de ellas cambiando de dibujo cada vez que
  // cambias de mood no se lee como identidad, se lee como que la barra baila.
  // Una barra de pestanas es un mapa, y un mapa que se mueve deja de servir
  // para orientarse.
  //
  // Tu mood ya se ve donde importa: en tu tarjeta de Home, en tu cara y en tu
  // ficha. La pestana solo tiene que decir aqui esta tu perfil.

  static const _icons = [Icons.home_outlined, Icons.my_location_outlined, null, Icons.chat_bubble_outline, Icons.person_outline];

  @override
  Widget build(BuildContext context) {
    // Las etiquetas ya no pueden ser `static const`: dependen del idioma, así
    // que se arman en el build con el contexto delante.
    final labels = [context.t.navHome, context.t.navNearby, '', context.t.navChats, context.t.navProfile];
    final p = context.p;
    return Container(
      decoration: BoxDecoration(color: p.superficie, border: Border(top: BorderSide(color: p.borde, width: 0.5))),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: T.hTabBar,
          child: Row(
            children: List.generate(5, (i) {
              if (i == 2) {
                return Expanded(
                  child: Center(
                    child: GestureDetector(
                      onTap: onCamera,
                      child: Container(
                        width: 52,
                        height: 52,
                        decoration: const BoxDecoration(color: T.pink, shape: BoxShape.circle, boxShadow: T.eFab),
                        child: const Icon(Icons.photo_camera_outlined, size: 23, color: T.white),
                      ),
                    ),
                  ),
                );
              }
              final on = i == index;
              return Expanded(
                // La pestaña activa se anuncia como SELECCIONADA. Es lo que
                // sostiene la accesibilidad ahora que lo único que la distingue
                // a la vista es la negrita: un lector de pantalla no ve el
                // grosor de la letra, pero sí lee "seleccionado".
                //
                // Con `button: true` a secas NO llegaba: el motor web de
                // Flutter sólo saca `aria-selected` al DOM cuando el nodo es
                // una PESTAÑA, así que un botón "seleccionado" se anunciaba
                // igual estando dentro que fuera. Con `SemanticsRole.tab` sale
                // `role="tab" aria-selected="true"`, que es lo mismo que hace
                // el `NavigationBar` de Material.
                //
                // Y va con `MergeSemantics` porque el toque lo pone el
                // `GestureDetector` de dentro y el nombre el `Text` del fondo:
                // sin fundirlos salen tres nodos sueltos y el lector no dice
                // "Inicio, pestaña, seleccionado" sino tres cosas a medias.
                //
                // Lo que NO se hace es marcar la fila entera como
                // `SemanticsRole.tabBar`: eso obliga a que TODOS sus hijos sean
                // pestañas, y el botón de la cámara del centro no lo es.
                child: MergeSemantics(
                  child: Semantics(
                    role: SemanticsRole.tab,
                    selected: on,
                    // El nombre lo pone el propio `Text` de abajo: repetirlo
                    // aquí haría que el lector dijera "Inicio Inicio".
                    child: GestureDetector(
                    onTap: () => onTap(i),
                    behavior: HitTestBehavior.opaque,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Stack(
                          clipBehavior: Clip.none,
                          children: [
                            // El icono NO cambia de color con la pestaña activa
                            // (encargo del dueño, 14-ago-2026: "solo la negrita").
                            Icon(_icons[i], size: 22, color: p.tintaSobreRelleno),
                            if (i == 3 && chatBadge > 0)
                              Positioned(
                                right: -7,
                                top: -5,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                                  decoration: BoxDecoration(color: p.accion, borderRadius: T.brFull),
                                  child: Text(chatBadge > 9 ? '9+' : '$chatBadge',
                                      style: T.overline.copyWith(color: p.sobreAccion, fontWeight: FontWeight.w700, letterSpacing: 0)),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 3),
                        // La ÚNICA diferencia de la pestaña activa: la negrita.
                        // Ni color de texto ni de icono ni fondo ni relleno — el
                        // dueño lo pidió así el 14-ago-2026.
                        Text(
                          labels[i],
                          style: T.overline.copyWith(
                            fontSize: 10,
                            letterSpacing: 0,
                            color: p.tintaSobreRelleno,
                            fontWeight: on ? FontWeight.w700 : FontWeight.w500,
                          ),
                        ),
                        const SizedBox(height: 2),
                        // El punto rosa ya NO dice "estás aquí": sólo avisa de
                        // novedades en Perfil (`profileDot`). Los mensajes sin
                        // leer de Chat siguen con su globo numerado de arriba,
                        // que es otro aviso y se queda como estaba.
                        if (i == 4 && profileDot)
                          Container(width: 4, height: 4, decoration: BoxDecoration(color: p.accion, shape: BoxShape.circle))
                        else
                          const SizedBox(height: 4),
                      ],
                      ),
                    ),
                  ),
                ),
              );
            }),
          ),
        ),
      ),
    );
  }
}

// ── Inputs ──────────────────────────────────────────────────────────────
class MField extends StatelessWidget {
  const MField({super.key, this.controller, this.hint, this.label, this.enabled = true, this.readOnly = false, this.onTap, this.value, this.keyboardType, this.onChanged, this.error, this.maxLines = 1, this.sufijo});

  final TextEditingController? controller;
  final String? hint, label, value, error;
  final bool enabled, readOnly;
  final VoidCallback? onTap;
  final TextInputType? keyboardType;
  final ValueChanged<String>? onChanged;

  /// >1 hace crecer el campo (descripción del perfil).
  final int maxLines;

  /// Lo que va PEGADO AL BORDE DERECHO, dentro de la caja: hoy, la edad al
  /// lado de la fecha de nacimiento. Va dentro y no debajo porque es la
  /// lectura de lo que acabas de escribir, no un aviso aparte — un año mal
  /// tecleado canta en «25 años», no en «1998».
  final Widget? sufijo;

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (label != null) ...[
          Text(label!, style: T.caption.tintaSuave(context).copyWith(fontSize: 12, fontWeight: FontWeight.w600)),
          const SizedBox(height: 6),
        ],
        GestureDetector(
          onTap: onTap,
          child: Container(
            height: maxLines > 1 ? null : T.hInput,
            constraints: maxLines > 1 ? const BoxConstraints(minHeight: T.hInput) : null,
            padding: EdgeInsets.symmetric(horizontal: T.s4, vertical: maxLines > 1 ? T.s3 : 0),
            decoration: BoxDecoration(
              color: p.oscuro ? p.relleno : T.gray50,
              borderRadius: T.brSm,
              border: Border.all(color: error != null ? p.peligro : p.borde),
            ),
            alignment: Alignment.centerLeft,
            child: IgnorePointer(
              ignoring: onTap != null,
              child: _conSufijo(value != null
                  ? Text(value!, style: T.body.copyWith(color: enabled ? p.tinta : p.tintaSuave))
                  : TextField(
                      controller: controller,
                      enabled: enabled,
                      readOnly: readOnly,
                      keyboardType: maxLines > 1 ? TextInputType.multiline : keyboardType,
                      maxLines: maxLines,
                      onChanged: onChanged,
                      style: T.body.tinta(context),
                      decoration: InputDecoration(
                        isDense: true,
                        border: InputBorder.none,
                        hintText: hint,
                        hintStyle: T.body.copyWith(color: p.tintaSuave),
                      ),
                    )),
            ),
          ),
        ),
        if (error != null) ...[
          const SizedBox(height: 6),
          Text(error!, style: T.caption.copyWith(color: p.peligro)),
        ],
      ],
    );
  }

  /// Sin [sufijo] no se envuelve en NADA: meter un `Row` de más alrededor de
  /// todos los campos de la app para un caso que sólo usa uno cambiaría el
  /// alto de piezas que hoy están bien.
  Widget _conSufijo(Widget campo) {
    final s = sufijo;
    if (s == null) return campo;
    return Row(
      children: [
        Expanded(child: campo),
        const SizedBox(width: T.s2),
        s,
      ],
    );
  }
}

// ── Filas de ajustes ────────────────────────────────────────────────────
/// Buscador en pastilla del handoff: Home 48 px ("Buscar moods") y Chats 44 px
/// ("Buscar en tus chats"). Es el mismo componente en los dos sitios porque en
/// el board es el mismo dibujo; sólo cambian la altura y el texto.
///
/// Con `onTap` no se escribe aquí (el toque abre una hoja); sin él es un campo
/// de verdad y aparece la aspa para vaciarlo — sin ella, en el móvil, borrar la
/// consulta obliga a mantener pulsado el retroceso.
class MSearchPill extends StatelessWidget {
  const MSearchPill({
    super.key,
    required this.hint,
    this.controller,
    this.onChanged,
    this.onTap,
    this.height = 48,
    this.iconSize = 19,
  });

  final String hint;
  final TextEditingController? controller;
  final ValueChanged<String>? onChanged;
  final VoidCallback? onTap;
  final double height, iconSize;

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    final c = controller;
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        height: height,
        padding: const EdgeInsets.symmetric(horizontal: T.s4),
        decoration: BoxDecoration(color: p.relleno, borderRadius: T.brFull),
        child: Row(
          children: [
            Icon(Icons.search, size: iconSize, color: p.tintaSuave),
            const SizedBox(width: 10),
            Expanded(
              child: onTap != null || c == null
                  ? Text(hint, style: T.body.copyWith(fontWeight: FontWeight.w400, color: p.tintaSuave))
                  : TextField(
                      controller: c,
                      onChanged: onChanged,
                      style: T.body.tinta(context),
                      cursorColor: p.accionTexto,
                      textInputAction: TextInputAction.search,
                      decoration: InputDecoration(
                        isDense: true,
                        border: InputBorder.none,
                        hintText: hint,
                        hintStyle: T.body.copyWith(fontWeight: FontWeight.w400, color: p.tintaSuave),
                      ),
                    ),
            ),
            if (c != null && onTap == null)
              ValueListenableBuilder<TextEditingValue>(
                valueListenable: c,
                builder: (_, v, _) => v.text.isEmpty
                    ? const SizedBox.shrink()
                    : GestureDetector(
                        onTap: () {
                          c.clear();
                          onChanged?.call('');
                        },
                        behavior: HitTestBehavior.opaque,
                        child: Padding(
                          padding: const EdgeInsets.only(left: T.s2),
                          child: Icon(Icons.close, size: 18, color: p.tintaSuave),
                        ),
                      ),
              ),
          ],
        ),
      ),
    );
  }
}

class Overline extends StatelessWidget {
  const Overline(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) =>
      Padding(padding: const EdgeInsets.only(bottom: T.s2), child: Text(text.toUpperCase(), style: T.overline.tintaSuave(context)));
}

class SettingsRow extends StatelessWidget {
  const SettingsRow(this.label, {super.key, this.onTap, this.trailing, this.color, this.subtitle, this.icon});

  final String label;
  final String? subtitle, trailing;
  final VoidCallback? onTap;
  final Color? color;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        constraints: const BoxConstraints(minHeight: 56),
        decoration: BoxDecoration(border: Border(bottom: BorderSide(color: context.p.divisor))),
        child: Row(
          children: [
            if (icon != null) ...[Icon(icon, size: 20, color: color ?? context.p.tintaSobreRelleno), const SizedBox(width: T.s3)],
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: T.body.copyWith(fontSize: 15, color: color ?? context.p.tinta)),
                  if (subtitle != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(subtitle!, style: T.caption.copyWith(fontSize: 12)),
                    ),
                ],
              ),
            ),
            if (trailing != null) Text(trailing!, style: T.caption.tintaSuave(context)),
            if (onTap != null) Padding(padding: const EdgeInsets.only(left: 6), child: Icon(Icons.chevron_right, size: 18, color: context.p.tintaTenue)),
          ],
        ),
      ),
    );
  }
}

class ToggleRow extends StatelessWidget {
  const ToggleRow(this.label, {super.key, required this.value, required this.onChanged, this.subtitle});

  final String label;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    // min-height 56 SIN padding vertical (con padding la pantalla desborda).
    return Container(
      constraints: const BoxConstraints(minHeight: 56),
      decoration: BoxDecoration(border: Border(bottom: BorderSide(color: context.p.divisor))),
      child: Row(
        children: [
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: T.body.tinta(context).copyWith(fontSize: 15)),
                if (subtitle != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 2, right: T.s4),
                    child: Text(subtitle!, style: T.caption.tintaSuave(context).copyWith(fontSize: 12)),
                  ),
              ],
            ),
          ),
          Transform.scale(scale: 0.85, child: Switch(value: value, onChanged: onChanged)),
        ],
      ),
    );
  }
}

// ── Estados ─────────────────────────────────────────────────────────────
class EmptyState extends StatelessWidget {
  const EmptyState({super.key, required this.icon, required this.title, required this.body, this.cta, this.onCta, this.ghost = true});

  final IconData icon;
  final String title, body;
  final String? cta;
  final VoidCallback? onCta;
  final bool ghost;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 40),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 64, color: context.p.accionTexto),
            const SizedBox(height: T.s6),
            Text(title, textAlign: TextAlign.center, style: T.title.tinta(context)),
            const SizedBox(height: T.s2),
            Text(body, textAlign: TextAlign.center, style: T.body.tintaSuave(context)),
            if (cta != null) ...[
              const SizedBox(height: T.s6),
              SizedBox(
                width: 200,
                child: ghost ? GhostButton(cta!, onTap: onCta) : PrimaryButton(cta!, onTap: onCta),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class RowSkeleton extends StatelessWidget {
  const RowSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    Widget bar(double w, double h) => Container(width: w, height: h, decoration: BoxDecoration(color: context.p.relleno, borderRadius: T.brSm));
    return SizedBox(
      height: T.hRow,
      child: Row(
        children: [
          Container(width: 48, height: 48, decoration: BoxDecoration(color: context.p.relleno, shape: BoxShape.circle)),
          const SizedBox(width: T.s3),
          Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [bar(110, 12), const SizedBox(height: 8), bar(80, 12)]),
        ],
      ),
    );
  }
}

// ── Sheet base ──────────────────────────────────────────────────────────
/// Hoja de abajo con asa y **equis de salida**.
///
/// El asa sola bastaba en el móvil: se arrastra hacia abajo y ya. En una
/// pantalla apaisada, o con una hoja larga como la de "Más filtros", la hoja
/// ocupa casi todo el alto y deja un dedo de fondo oscuro que nadie ve como
/// botón; arrastrar con el ratón no se le ocurre a nadie, y la sensación es que
/// la app te ha encerrado dentro de la hoja (QA 19-ago-2026: "no me deja
/// salir"). Por eso la equis va **aquí** y no en cada llamada: sale gratis en
/// todas las hojas y no hay ninguna que pueda olvidarse de ponerla.
///
/// Sólo aparece cuando `dismissible`: si una hoja se declara obligatoria, la
/// equis sería una salida que su autor no quiso. Cerrar por la equis devuelve
/// `null`, igual que tocar el fondo, así que quien la llama no cambia nada.
Future<R?> showMSheet<R>(BuildContext context, Widget Function(BuildContext) builder, {bool dismissible = true}) {
  return showModalBottomSheet<R>(
    context: context,
    backgroundColor: Colors.transparent,
    // El velo de detras se aprieta en oscuro: sobre una app ya oscura un 45 %
    // de negro no separa la hoja del fondo, solo lo ensucia.
    barrierColor: Color(0x730E0E10).withValues(alpha: context.p.oscuro ? 0.66 : 0.45),
    isScrollControlled: true,
    isDismissible: dismissible,
    enableDrag: dismissible,
    builder: (c) => Container(
      decoration: BoxDecoration(color: c.p.superficie, borderRadius: const BorderRadius.vertical(top: Radius.circular(T.rLg))),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              height: 34,
              child: Stack(
                children: [
                  Align(
                    alignment: Alignment.topCenter,
                    child: Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: Container(width: 36, height: 4, decoration: BoxDecoration(color: c.p.rellenoAlto, borderRadius: T.brFull)),
                    ),
                  ),
                  if (dismissible)
                    Positioned(
                      top: 0,
                      right: T.s2,
                      child: Semantics(
                        button: true,
                        label: c.t.commonClose,
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () => Navigator.of(c).pop(),
                          // 44×34: el ancho del dedo, aunque el icono sea de 20.
                          child: SizedBox(
                            width: 44,
                            height: 34,
                            child: Center(child: Icon(Icons.close_rounded, size: 20, color: c.p.tintaSuave)),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: T.s3),
            Flexible(child: builder(c)),
            const SizedBox(height: T.s4),
          ],
        ),
      ),
    ),
  );
}

// ── Toast ───────────────────────────────────────────────────────────────
/// Aviso flotante. **El texto se ajusta y salta de línea si hace falta.**
///
/// Antes era un `Row` de altura fija con un `Text` sin `Flexible` y márgenes de
/// 40 px: en 390 px de ancho quedaban ~310 px y cualquier frase más larga
/// perdía el final, en cualquier idioma (QA 10-ago-2026 #1). Y las frases que
/// importan son justo las largas: "Para escribirle hace falta un mood
/// aceptado." salía cortada a media palabra, que es cuando el usuario cree que
/// la app está rota.
///
/// De ahí las tres decisiones de aquí: márgenes de 20, altura **mínima** en vez
/// de fija (crece con las líneas) y `Flexible` alrededor del texto para que el
/// `Row` le deje envolver. El aviso corto se sigue viendo igual: una línea
/// centrada en su píldora.
void showToast(BuildContext context, String message, {IconData? icon}) {
  final m = ScaffoldMessenger.maybeOf(context);
  if (m == null) return;
  final p = context.p;
  m.clearSnackBars();
  m.showSnackBar(
    SnackBar(
      // Un aviso de tres líneas no se lee en segundo y medio.
      duration: Duration(milliseconds: message.length > 40 ? 3200 : 1800),
      behavior: SnackBarBehavior.floating,
      backgroundColor: Colors.transparent,
      elevation: 0,
      padding: EdgeInsets.zero,
      margin: const EdgeInsets.fromLTRB(T.s5, 0, T.s5, 90),
      content: Container(
        constraints: const BoxConstraints(minHeight: 44),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 11),
        // `brLg` y no `brFull`: con una línea se sigue leyendo como píldora, y
        // con tres no queda el óvalo raro que deja un radio de 999.
        decoration: BoxDecoration(color: p.toastFondo, borderRadius: T.brLg, boxShadow: p.sombra2),
        alignment: Alignment.center,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (icon != null) ...[Icon(icon, size: 16, color: p.toastTinta), const SizedBox(width: T.s2)],
            Flexible(
              child: Text(
                message,
                textAlign: TextAlign.center,
                softWrap: true,
                style: T.label.copyWith(color: p.toastTinta),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
