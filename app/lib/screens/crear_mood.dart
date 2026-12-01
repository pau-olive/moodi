import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/emoji_builder.dart';
import '../core/i18n.dart';
import '../core/menores.dart';
import '../core/mis_moods.dart';
import '../core/moderacion.dart';
import '../core/mood.dart';
import '../core/mood_propio.dart';
import '../core/tokens.dart';
import '../core/widgets.dart';
import '../state.dart';
import 'crear_emoji.dart';
// La lista entera de tus moods, detrás del 'Ver todo' de MIS MOODS. La
// dependencia es circular a propósito y Dart la admite: esa pantalla usa la
// tarjeta y el creador de aquí, y esta hoja usa la pantalla de allí.
import 'mis_moods_screen.dart' show MisMoodsScreen;

/// Hoja para **crearse un mood propio**: la bola y la frase. **Nada más.**
///
/// Se entra por el buscador: cuando lo que escribes no está en el catálogo de
/// estados, la hoja del catálogo ofrece «Crear "lo que has escrito"». Así el
/// buscador hace de puerta y Home no gana un botón más — y, sobre todo, sólo
/// aparece cuando hace falta, que es justo cuando el catálogo se ha quedado
/// corto.
///
/// ── Por qué sólo dos cosas ───────────────────────────────────────────────
/// Antes esta hoja pedía tres: la bola, la frase y **de qué mood cuelga**. Lo
/// tercero era un trámite: seis pastillas y un párrafo explicando una regla
/// interna del modelo de datos (que un mood inventado hereda el color de uno de
/// los seis) para una decisión que a quien lo usa no le dice nada. **Un mood
/// propio no cuelga de nada**: su color sale de su propia bola y la familia se
/// hereda en silencio del mood que ya llevabas puesto. Crear un mood es hacerse
/// la bola y escribir la frase, y nada más.
///
/// ── Por qué se ve dos veces ──────────────────────────────────────────────
/// Arriba, grande, para componerlo; y justo debajo a los tres tamaños que usa
/// el mapa de verdad, porque es ahí donde lo va a ver la gente. Ver
/// [VistaPreviaMapa].
///
/// ── Por qué la bola se compone y no se escribe ───────────────────────────
/// Antes había un campo de texto y doce emojis de atajo: el mood de uno era
/// literalmente el mismo carácter plano que el de cualquier otro. El mood es lo
/// más identitario del producto, así que se **compone**: color, ojos, boca y
/// accesorios sobre una pelota con volumen (ver `core/emoji_builder.dart`). Lo
/// que se guarda son tres índices, no una imagen, y se repinta a cualquier
/// tamaño.
///
/// Hubo en medio una versión que abría en un catálogo de ~430 emojis 3D con la
/// bola relegada a la última pestaña. Se ha retirado: elegir de una parrilla de
/// dibujos que tiene todo el mundo no es hacerse un mood **propio**, y con el
/// catálogo delante la bola no se encontraba. **Ya no se pueden crear moods de
/// catálogo**, pero los que se crearon entonces siguen viéndose: son un
/// `MoodPropio` con su emoji y sin `comp`, y `EmojiMoodOTexto` los pinta con su
/// imagen 3D igual que antes. No hay migración que hacer ni chip que se rompa.
///
/// El `emoji` de toda la vida NO desaparece: se rellena con el Unicode que más
/// se le parece a lo compuesto, para que las pantallas que aún pintan ese campo
/// como texto sigan enseñando algo con sentido.
///
/// Devuelve el mood creado, o `null` si se cancela. Quien la abre es quien lo
/// **pone**: aquí no se toca `users.moodPropio`. Lo único que sí se escribe
/// aquí es el cajón privado de "Mis moods" — guardar lo que acabas de componer
/// es parte de componerlo, y quien lo abre no tiene por qué saberlo.
Future<MoodPropio?> showCrearMoodSheet(BuildContext context, {String texto = '', Mood? base, MoodPropio? partiendoDe}) {
  final ctrlTexto = TextEditingController(text: limpiaTextoMood(partiendoDe?.texto ?? texto));
  var frase = ctrlTexto.text;
  // La familia no se elige: se hereda del mood que ya llevas puesto. Sigue
  // existiendo porque `users.currentMood` es OBLIGATORIO para que la
  // reciprocidad funcione (sin mood no ves a nadie ni te ve nadie: lo dicen las
  // reglas de Firestore, no la pantalla), pero ya no se le pide a nadie y ya no
  // decide nada que se vea: **el color sale de la bola** (`coloresDeBola`).
  final familiaPedida = partiendoDe?.base ?? base ?? Mood.conocerGente;
  // Se arranca con una bola hecha y no con un lienzo en blanco: así la vista
  // previa dice desde el primer segundo qué se está montando. Al retocar un
  // mood de los de catálogo (sin `comp`) se arranca igual, con la bola de
  // partida: aquí ya no hay otro camino que ofrecerle, y el mood original sigue
  // intacto en "Mis moods" hasta que se guarde este.
  var comp = partiendoDe?.comp ?? const EmojiComp();

  return showMSheet<MoodPropio>(context, (c) {
    return Consumer(
      builder: (c, ref, _) {
        final t = c.t;
        // Un menor no crea moods de fiesta/after ni con alcohol (ver
        // `core/menores.dart`): la familia se le baja a conocerGente y el
        // texto se le avisa aquí mismo, como el filtro de palabras.
        final adulto = esAdultoConfirmado(ref.watch(meProvider).value);
        final familia = moodApto(familiaPedida, adulto: adulto) ? familiaPedida : Mood.conocerGente;
        return StatefulBuilder(
          builder: (c, setSheet) {
            // El filtro de palabras malsonantes. **La pantalla sólo avisa**:
            // quien decide es el servidor, que retira el mood igual aunque un
            // cliente hecho a mano se salte esto. Aquí no hay validación de
            // texto propia — el motor entero vive en `core/moderacion.dart`.
            final revision = revisaTexto(frase);
            final conAlcohol = !textoApto(frase, adulto: adulto);
            final listo = frase.isNotEmpty && revision.publicable && !conAlcohol;

            /// Guarda en el cajón y devuelve el mood a quien abrió la hoja.
            ///
            /// El guardado **no bloquea** la vuelta: si el cajón está lleno o
            /// falla la escritura se avisa, pero el mood se pone igual. Que no
            /// quepa en el cajón no es motivo para quedarte sin mood.
            Future<void> usar() async {
              // Cinturón: el botón ya sale apagado, pero si algún día se
              // habilitara por otro camino, aquí no pasa.
              final rev = revisaTexto(frase);
              if (!rev.publicable) {
                showToast(c, textoModeracion(t, rev));
                return;
              }
              if (!textoApto(frase, adulto: adulto)) {
                showToast(c, t.moodSoloAdultos);
                return;
              }
              final m = MoodPropio(emoji: emojiAproximado(comp), texto: frase, base: familia, comp: comp);
              final lista = ref.read(misMoodsProvider).value ?? const <MoodGuardado>[];
              final repetido = lista.any((g) =>
                  g.mood.texto == m.texto && g.mood.base == m.base && g.mood.comp == m.comp);
              if (!repetido) {
                if (lista.length >= kMisMoodsMax) {
                  showToast(c, t.misMoodsFull(kMisMoodsMax));
                } else {
                  try {
                    await ref.read(repoProvider).addMiMood(m);
                  } catch (_) {
                    if (c.mounted) showToast(c, t.toastMiMoodError);
                  }
                }
              }
              if (c.mounted) Navigator.of(c).pop(m);
            }

            return Padding(
              // Sin esto el teclado tapa el campo mientras se escribe.
              padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(c).bottom),
              child: SingleChildScrollView(
                child: Padding(
                  padding: T.screenPad,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(t.createMoodTitle, style: T.title.copyWith(fontWeight: FontWeight.w700)),
                      const SizedBox(height: T.s3),

                      // ── El emoji ────────────────────────────────────────
                      // Sin rótulo encima ("ASÍ SE VERÁ") y sin el chip de
                      // muestra debajo: el emoji grande YA es la vista previa, y
                      // el chip repetía el mismo dibujo y la misma frase un
                      // tamaño más pequeño. Esta pantalla es para jugar, no
                      // para leerse a sí misma.
                      Center(
                        child: EmojiMood(comp, key: const Key('emoji-preview'), size: 150),
                      ),
                      const SizedBox(height: T.s3),

                      // ── Y a tamaño de mapa ──────────────────────────────
                      // El dibujo de arriba mide 150 px; en el mapa mide 22-46
                      // y el dibujo dentro de la chapa, la mitad. Sin esto se
                      // compone a ciegas y el chasco llega al ponerse el mood.
                      // Ver [VistaPreviaMapa].
                      Center(child: VistaPreviaMapa(comp)),
                      const SizedBox(height: T.s4),

                      // ── La frase ───────────────────────────────────────
                      // Va ANTES de las piezas: es lo que hay que escribir sí o
                      // sí para poder guardar (el botón está apagado sin
                      // frase), y dejarla debajo de doce filas de accesorios
                      // hacía que se llegara al final sin haber escrito nada.
                      //
                      // Sin rótulo "TU MOOD": el propio campo ya dice "Cómo
                      // estás hoy" en la marca de agua.
                      MField(
                        key: const Key('mood-texto'),
                        controller: ctrlTexto,
                        hint: t.createMoodTextHint,
                        // El tope se corta AQUÍ, en el campo, y no sólo al
                        // guardar: si se dejara escribir de más, la vista
                        // previa enseñaría la frase recortada mientras el
                        // campo enseña la larga, y lo que se guarda sería
                        // distinto de lo que se está leyendo. Se corta por
                        // longitud a secas —no se limpian espacios— porque
                        // quitarle el espacio a alguien que aún está
                        // escribiendo la siguiente palabra es pelearse con él.
                        onChanged: (v) {
                          var texto = v;
                          if (texto.length > kMoodPropioMaxLen) {
                            texto = texto.substring(0, kMoodPropioMaxLen);
                            ctrlTexto.value = TextEditingValue(
                              text: texto,
                              selection: TextSelection.collapsed(offset: texto.length),
                            );
                          }
                          setSheet(() => frase = limpiaTextoMood(texto));
                        },
                      ),
                      const SizedBox(height: 6),
                      Text(
                        t.createMoodTextCount(kMoodPropioMaxLen - frase.length),
                        style: T.caption.copyWith(fontSize: 12, fontWeight: FontWeight.w400),
                      ),
                      // El aviso del filtro, mientras se escribe. Qué frase
                      // toca lo decide `textoModeracion`, no esta pantalla.
                      if (conAlcohol)
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(
                            t.moodSoloAdultos,
                            style: T.caption.copyWith(fontSize: 12, color: T.pinkOn),
                          ),
                        )
                      else if (!revision.publicable)
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(
                            textoModeracion(t, revision),
                            style: T.caption.copyWith(fontSize: 12, color: T.pinkOn),
                          ),
                        )
                      // Y por qué está apagado el botón cuando NO hay frase.
                      // Sin esto, «Usar este mood» sale gris sin decir nada, y
                      // es el caso normal al retocar uno del catálogo: ésos no
                      // traen texto, así que se entra a la hoja con el campo
                      // vacío y el botón muerto. Va en gris y no en rosa: no es
                      // un error de lo que has escrito, es que falta algo.
                      else if (frase.isEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(
                            t.createMoodNeedsText,
                            style: T.caption.copyWith(fontSize: 12),
                          ),
                        ),
                      const SizedBox(height: T.s4),

                      // ── La bola, pieza a pieza ──────────────────────────
                      // Sin rótulo "EMOJI" encima: debajo hay una fila de
                      // pestañas que ya dice qué es cada cosa.
                      Row(
                        children: [
                          const Spacer(),
                          // "Sorpréndeme": el atajo que enseña el catálogo de
                          // piezas sin recorrer las cuatro pestañas a mano.
                          GestureDetector(
                            key: const Key('emoji-random'),
                            onTap: () => setSheet(() => comp = EmojiComp.aleatorio()),
                            child: Container(
                              height: T.hChipSmall,
                              padding: const EdgeInsets.symmetric(horizontal: 12),
                              decoration: BoxDecoration(color: T.pinkWash, borderRadius: T.brFull),
                              alignment: Alignment.center,
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(Icons.casino_outlined, size: 14, color: T.pinkOn),
                                  const SizedBox(width: 6),
                                  Text(
                                    t.emojiRandom,
                                    style: T.caption.copyWith(fontWeight: FontWeight.w600, color: T.pinkOn),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: T.s2),
                      ConstructorEmoji(
                        valor: comp,
                        onCambia: (v) => setSheet(() => comp = v),
                      ),
                      const SizedBox(height: T.s5),
                      // Ya no se anuncia que el mood se guarda en "Mis moods":
                      // era una nota al pie que se leía cada vez para contar
                      // algo que se descubre solo la primera vez, al volver y
                      // encontrárselo ahí.
                      PrimaryButton(
                        t.createMoodSave,
                        key: const Key('mood-guardar'),
                        onTap: listo ? usar : null,
                      ),
                      const SizedBox(height: T.s2),
                      GhostButton(t.commonCancel, onTap: () => Navigator.of(c).pop()),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }).whenComplete(ctrlTexto.dispose);
}

/// El chip de un mood propio: la bola + la frase, **con el color de la bola**.
///
/// Misma gramática que el chip de un estado del catálogo (fondo `soft`, borde
/// `solid`, texto `on`) porque es lo mismo con otra procedencia: si se pintara
/// distinto, un mood inventado parecería otra clase de cosa. Lo que cambia es
/// **de dónde sale el color**: de la bola que compuso su dueño, no del mood de
/// familia. Un mood propio no cuelga de ninguno de los seis, así que tampoco
/// toma prestado su color.
///
/// `comp` es opcional y por eso el chip vale para los tres mundos, en este
/// orden: con composición pinta la bola y se tiñe de ella; sin ella, si el
/// emoji está en el catálogo 3D, se tiñe del color de ese emoji —que se calculó
/// a partir de sus propios píxeles al generarlo—; y si tampoco está (un emoji
/// escrito con el teclado del sistema, de los moods de antes) no hay color del
/// que tirar y se cae al de `base`, que es lo único que tiene. Ninguna pantalla
/// tiene que elegir.
///
/// Los dos casos sin `comp` son **sólo de lectura**: el creador ya no los hace.
/// Se quedan porque hay moods guardados así y borrarlos del código los dejaría
/// como un hueco o como un glifo plano en mitad de una lista de bolas.
class ChipMoodPropio extends StatelessWidget {
  const ChipMoodPropio({
    super.key,
    required this.emoji,
    required this.texto,
    required this.base,
    this.comp,
    this.apagado = false,
    this.activo = false,
    this.conBorde = true,
    this.onTap,
    this.onQuitar,
  });

  final String emoji, texto;
  final Mood base;

  /// El emoji por piezas, si el mood lo lleva.
  final EmojiComp? comp;

  /// Vista previa a medio hacer: en gris, para que no parezca ya puesto.
  final bool apagado;

  /// Es el que llevas puesto ahora mismo. Añade el **check** al final, igual
  /// que la pastilla de mood de la fila de destacados: en una fila de chips
  /// todos iguales hace falta algo que diga cuál es el tuyo, y el aspa de
  /// `onQuitar` no sirve para eso (ahí significa "bórralo del cajón").
  final bool activo;

  /// El contorno de color. Va puesto en el creador y en "Mis moods", donde
  /// distingue un mood inventado de uno de la app y donde [activo] lo engorda
  /// para decir cuál llevas. En una LISTA de gente no pinta nada —ahí todos los
  /// chips tienen que verse iguales— y se apaga: ver la fila de Cerca.
  final bool conBorde;
  final VoidCallback? onTap, onQuitar;

  @override
  Widget build(BuildContext context) {
    final col = coloresDeBolaOEmoji(comp, emoji, base);
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: T.hChipSmall,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: apagado ? T.gray50 : col.soft,
          borderRadius: T.brFull,
          border: conBorde
              ? Border.all(
                  color: apagado ? T.gray200 : col.solid,
                  width: activo && !apagado ? 2 : 1,
                )
              : null,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            EmojiMoodOTexto(comp: comp, emoji: emoji, size: 15),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                texto,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: T.caption.copyWith(
                  fontWeight: FontWeight.w600,
                  color: apagado ? T.gray500 : col.on,
                ),
              ),
            ),
            if (activo && !apagado) ...[
              const SizedBox(width: 6),
              Icon(Icons.check, size: 14, color: col.on),
            ],
            if (onQuitar != null) ...[
              const SizedBox(width: 6),
              GestureDetector(
                onTap: onQuitar,
                child: Icon(Icons.close, size: 13, color: apagado ? T.gray500 : col.on),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// ¿Son el mismo mood propio? Sirve para marcar con el check, dentro de una
/// lista de guardados, el que se lleva puesto ahora mismo.
///
/// `MoodPropio` no tiene `==` (no es un valor, es un apunte que viaja a
/// Firestore), así que se comparan las tres cosas que lo identifican — las
/// mismas que ya usa el guardado para no duplicar: la frase, la familia y la
/// bola. El campo `emoji` no entra: se deriva de `comp`.
bool mismoMoodPropio(MoodPropio? a, MoodPropio? b) =>
    a != null && b != null && a.texto == b.texto && a.base == b.base && a.comp == b.comp;

/// Borra un mood del cajón, **con confirmación**. Un mood compuesto cuesta de
/// hacer y el aspa está a 6 px del texto.
///
/// Vive suelta porque el borrado sale en dos sitios —la tira de la hoja y la
/// pantalla "Mis moods"— y en los dos tiene que preguntar lo mismo.
Future<void> confirmaBorrarMiMood(BuildContext context, WidgetRef ref, MoodGuardado g) async {
  final t = context.t;
  final ok = await showDialog<bool>(
    context: context,
    builder: (d) => AlertDialog(
      backgroundColor: T.white,
      shape: RoundedRectangleBorder(borderRadius: T.brMd),
      title: Text(t.misMoodsDeleteTitle, style: T.heading),
      content: Text(t.misMoodsDeleteBody(g.mood.texto), style: T.caption.copyWith(fontWeight: FontWeight.w400)),
      actions: [
        TextButton(onPressed: () => Navigator.of(d).pop(false), child: Text(t.commonCancel)),
        TextButton(
          onPressed: () => Navigator.of(d).pop(true),
          child: Text(t.misMoodsDelete, style: T.label.copyWith(color: T.danger)),
        ),
      ],
    ),
  );
  if (ok != true) return;
  try {
    await ref.read(repoProvider).deleteMiMood(g.id);
    if (context.mounted) showToast(context, t.toastMiMoodDeleted);
  } catch (_) {
    if (context.mounted) showToast(context, t.toastMiMoodError);
  }
}

/// **Mis moods**: la tira de moods guardados, para reutilizarlos de un toque.
///
/// Vive aquí y no en Home porque es la otra mitad de esta pantalla: lo que se
/// compone aquí es lo que sale ahí. Se pinta sola —si no hay ninguno guardado
/// no ocupa nada— para que quien nunca se haya inventado un mood no vea una
/// sección vacía preguntándose qué le falta.
///
/// Cada chip: tocarlo lo pone, tocar su aspa lo borra del cajón. Borrar pide
/// confirmación, que un mood compuesto cuesta de hacer y el aspa está a 6 px
/// del texto.
class MisMoods extends ConsumerWidget {
  const MisMoods({super.key, required this.onUsar});

  final Future<void> Function(MoodPropio) onUsar;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.t;
    final lista = ref.watch(misMoodsProvider).value ?? const <MoodGuardado>[];
    if (lista.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Sólo el título: el "3 de 20" era un contador de un cajón que casi
        // nadie va a llenar, contando un tope que sólo importa el día que se
        // toca (y ese día ya se avisa con un toast).
        // El rótulo con su "Ver todo" a la derecha, igual que en "Elige tu
        // mood" y que en Home. Lo pidió el dueño el 21-ago sobre esta hoja
        // ("aquí ponle el ver mis moods"): en la tira caben tres o cuatro y
        // el cajón admite veinte, así que sin esta puerta el resto no se ve
        // desde aquí —y borrar, que solo se hace en esa pantalla, tampoco
        // se podía alcanzar sin salir de la hoja.
        //
        // Primero CIERRA la hoja y luego empuja la pantalla, con el mismo
        // `NavigatorState` guardado antes de cerrar: dejar la pantalla encima
        // de una hoja abierta hace que al volver reaparezca una hoja con
        // datos viejos, y el `context` de este widget ya no vale después del
        // `pop`.
        Padding(
          padding: T.screenPad,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(child: Overline(t.misMoodsTitle)),
              Semantics(
                container: true,
                button: true,
                label: t.discoverSeeAll,
                child: GestureDetector(
                  key: const Key('mis-moods-hoja-ver-todos'),
                  behavior: HitTestBehavior.opaque,
                  onTap: () {
                    final nav = Navigator.of(context);
                    nav.pop();
                    nav.push(MaterialPageRoute(builder: (_) => const MisMoodsScreen()));
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
                    child: Text(t.discoverSeeAll,
                        style: T.caption.copyWith(fontSize: 12, fontWeight: FontWeight.w600, color: T.pinkOn)),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        SizedBox(
          height: 36,
          child: ListView(
            key: const Key('mis-moods'),
            scrollDirection: Axis.horizontal,
            padding: T.screenPad,
            children: [
              for (final g in lista)
                Padding(
                  padding: const EdgeInsets.only(right: T.s2),
                  child: Center(
                    child: ChipMoodPropio(
                      key: Key('mi-mood-${g.id}'),
                      emoji: g.mood.emoji,
                      texto: g.mood.texto,
                      base: g.mood.base,
                      comp: g.mood.comp,
                      onTap: () => onUsar(g.mood),
                      onQuitar: () => confirmaBorrarMiMood(context, ref, g),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
