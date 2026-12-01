import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../core/arroba.dart';
import '../core/color_perfil.dart';
import '../core/emoji_builder.dart' show EmojiMoodOTexto;
import '../core/perfil_piezas.dart';
import '../core/portada_destacado.dart';
// `portadaDe` vive en `core/portada_destacado.dart`: la pintan cuatro sitios
// (perfil, edición, compartir y el visor de historias) y tener la regla en
// una pantalla ya se saldó con una copia recortada en el visor. Se reexporta
// para no romper a quien la importa desde aquí.
export '../core/portada_destacado.dart' show portadaDe;

import '../core/grupos.dart';
import '../core/i18n.dart';
import '../core/menores.dart';
import '../core/locale.dart';
import '../core/models.dart';
import '../core/mood.dart';
import '../core/mood_propio.dart';
import '../core/tokens.dart';
import '../core/widgets.dart';
import '../data/fotos.dart';
// `gruposProvider` y `enviarAGrupo`: «Enviar a...» ofrece también los grupos.
import '../data/grupos_repo.dart';
import '../state.dart';
import 'archivo_historias.dart';
// La cámara propia (visor, filtros de color y de realidad aumentada). "Hacer
// una foto" tiene que abrir ESTA y no el selector del sistema: ver
// `abrirCamaraParaFoto`.
import 'camara.dart' show pedirFoto;
// `ChipMoodPropio` vive con el creador de moods (es su chip): aquí sólo se
// pinta, igual que hacen Home y la fila de destacados de Home.
import 'editar_destacado_screen.dart';
import 'editor_fondo_perfil.dart';
import 'resumen_mes.dart';
import 'editor_historia.dart';
// El visor de historias de siempre (barritas arriba, una por foto, y paso
// automático). Se IMPORTA, no se copia: abrir un destacado tiene que ser
// exactamente lo mismo que abrir las historias de alguien.
import 'historia.dart' show DiapositivaHistoria, abrirVisorHistoria, moodDeHistoria;
// Qué historias he visto ya (`fotos/{id}/vistas/{uid}`): es lo que decide si
// el aro del avatar va a color o gris. El provider vive con la tira de Home
// porque allí nació, pero lo mira toda la app.
import 'home_historias.dart' show historiasVistasProvider;
import 'legal.dart';
import 'musica.dart';
// Las listas de seguidores y seguidos, y los tres contadores de la cabecera.
import 'seguidores.dart';
// El ajuste de "a qué edades sales", que cuelga de Ajustes › Privacidad.
import 'ajustes_edad.dart';
// La bandeja de corazones: la pastilla de la cabecera lleva ahí.
import 'corazones.dart';

/// S60 · Perfil propio + ajustes rápidos
class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key, required this.onGoHome});

  final VoidCallback onGoHome;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(meProvider).value;
    if (me == null) return const SizedBox.shrink();
    // `null` mientras no se sabe. Un "0" durante la carga es AFIRMAR que no
    // tienes ninguno, y luego salta a 4: es el patrón que ha mordido media
    // docena de veces hoy. Sin dato, no se pinta número.
    final received = ref.watch(heartHitsProvider).value?.length;

    // (Aquí había un `push` para abrir pantallas desde esta cabecera. Se ha
    // quedado sin usuarios al cerrarse los tres atajos a Editar perfil — el
    // "EDITAR" de la píldora, el nombre y la descripción — y se va con ellos:
    // una utilidad sin llamadas es una invitación a volver a abrir otra puerta.)

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          // La suscripción a las fotos envuelve TODA la ficha, no sólo las
          // secciones de abajo: la cabecera también las necesita, porque tocar
          // el avatar abre tus historias. Sigue siendo una sola suscripción a
          // Firestore, que es lo que `FotosDe` viene a garantizar.
          child: FotosDe(
            uid: me.uid,
            builder: (_, fotos) {
              final destacadas = destacadasDe(fotos);
              final vivas = deHoyDe(fotos);
              // Qué se reproduce al tocar tu avatar: lo de hoy si hay algo de
              // hoy y, si no, tus destacadas. La regla que ha repetido el dueño
              // es que tus historias se vean COMO LAS DE CUALQUIERA: el mismo
              // visor a pantalla completa, no una pantalla propia.
              final mias = vivas.isNotEmpty ? vivas : destacadas;
              void verMisHistorias() {
                if (mias.isEmpty) {
                  // Sin ninguna historia el aro no lleva a ningún sitio: se
                  // ofrece publicar la primera, que es lo que espera quien toca
                  // su propia foto en cualquier app de historias.
                  anadirFoto(context, ref, historia: true);
                  return;
                }
                abrirHistoriasDelPerfil(
                  context,
                  mias,
                  0,
                  autor: me.name,
                  autorFoto: urlFoto(me.photoUrl),
                  autorMood: me.activeMood,
                  autorMoodPropio: me.activeMoodPropio,
                  propia: true,
                );
              }

              return ListView(
                // La cabecera de color sangra hasta los bordes y hasta arriba
                // del todo: nada de `screenPad` aquí, el margen lo pone cada
                // bloque.
                padding: const EdgeInsets.only(bottom: T.s6),
                children: [
                  _CabeceraPerfil(
                    me: me,
                    mias: mias,
                    verMisHistorias: verMisHistorias,
                    onGoHome: onGoHome,
                    recibidos: received,
                  ),
                  // Sólo el aire de después. El vuelo de la tarjeta (38) ya lo
                  // reserva `CabeceraPerfilColor`: mientras lo dejaba aquí, la
                  // tarjeta se pintaba FUERA de su padre y la mitad de abajo no
                  // recibía toques.
                  const SizedBox(height: T.s5),
                  // TE HAN RETIRADO EL MOOD. Va aquí, justo debajo de tu
                  // cabecera, porque es donde se ve TU mood: el aviso tiene que
                  // salir al lado de lo que falta. Sin esto, a quien se lo
                  // retiran ve su mood desaparecer y no sabe ni que ha pasado
                  // ni de qué se le acusa.
                  if (me.moodRetiradoPorDenuncia) const _AvisoMoodRetirado(),
                  // La descripción se LEE, no se toca. Era el tercer atajo a
                  // Editar perfil —con el "EDITAR" de la píldora y el nombre— y
                  // cae por la misma regla de arriba: abría un formulario. Y era
                  // el más escondido de los tres, porque nada anunciaba que un
                  // párrafo de texto fuera pulsable.
                  if (me.bio.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(T.s5, 0, T.s5, 0),
                      child: Text(
                        me.bio,
                        style: T.body.copyWith(fontSize: 14, height: 20 / 14, color: T.gray700),
                        textAlign: TextAlign.center,
                      ),
                    ),
                const SizedBox(height: T.s5),
                // Las dos secciones leen la MISMA colección `fotos` y lo que
                // las separa es el sentido, no el fichero: arriba lo que se
                // queda (destacadas), abajo lo de hoy, que caduca. Ver `Foto`.
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // En el perfil PROPIO la sección se pinta siempre,
                    // aunque esté vacía: el círculo "+" es el único sitio
                    // desde el que se crea un destacado, así que
                    // esconderlo cuando no hay ninguno dejaba al usuario
                    // sin forma de crear el primero.
                    //
                    // `pool` es de dónde se puede elegir al crearlo: TODAS
                    // las historias del usuario (las de hoy y las del
                    // archivo), no sólo las que ya están destacadas.
                    HistoriasDestacadas(
                      uid: me.uid,
                      fotos: destacadas,
                      pool: [for (final f in fotos) if (f.esHistoria) f],
                      propio: true,
                    ),
                    const SizedBox(height: 22),
                    FotosDeHoy(fotos: vivas, propio: true),
                  ],
                ),
                // Los ajustes viven en S62 (el engranaje de la cabecera): aquí
                // ya no se repiten, el perfil es perfil.
                ],
              );
            },
          ),
        ),
      ],
    );
  }
}


/// La paleta del color personal, en una hoja.
///
/// Se guarda EN CUANTO SE TOCA, sin botón de confirmar: el cambio se ve detrás
/// al momento y deshacerlo es tocar otro. Un "Guardar" aquí sólo añadiría un
/// paso a algo que ya se está viendo.
Future<void> elegirColorPerfil(BuildContext context, WidgetRef ref, ColorPerfil actual) async {
  await showMSheet<void>(context, (c) {
    var elegido = actual;
    return StatefulBuilder(
      builder: (c, poner) => Padding(
        padding: const EdgeInsets.fromLTRB(T.s5, T.s5, T.s5, T.s6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(context.t.profileBackgroundColor, style: T.heading),
            const SizedBox(height: T.s5),
            SelectorColorPerfil(
              elegido: elegido,
              onElegir: (v) {
                poner(() => elegido = v);
                ref.read(repoProvider).setColorPerfil(v);
              },
            ),
          ],
        ),
      ),
    );
  });
}

/// EL FONDO DE TU PERFIL: un color o una foto tuya.
///
/// El lápiz de la cabecera abría la paleta directamente. Ahora abre esto, que
/// es lo que pidió el dueño: *"en el color de fondo de perfil se ha de poder
/// poner tu foto y ajustarla en el tamaño correcto"*. El color no se va a
/// ningún sitio — sigue estando aquí, una fila más adentro, y es lo que queda
/// cuando se quita la foto.
///
/// "Quitar la foto" sólo sale si hay una. Ofrecer quitar lo que no está es
/// prometer un botón que no hace nada.
Future<void> elegirFondoPerfil(BuildContext context, WidgetRef ref, AppUser me) async {
  await showMSheet<void>(context, (ctx) {
    Future<void> cerrarY(Future<void> Function() que) async {
      Navigator.of(ctx).pop();
      await que();
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const SizedBox(height: T.s4),
        Text(context.t.profileBackgroundTitle, style: T.heading),
        const SizedBox(height: T.s3),
        SettingsRow(
          context.t.profileBackgroundColor,
          onTap: () => cerrarY(() => elegirColorPerfil(context, ref, me.colorPerfil)),
        ),
        SettingsRow(
          me.fondo == null ? context.t.profileBackgroundPhoto : context.t.profileBackgroundPhotoChange,
          onTap: () => cerrarY(() => ponerFotoDeFondo(context, ref, me)),
        ),
        if (me.fondo != null)
          SettingsRow(
            context.t.profileBackgroundPhotoRemove,
            // Sin chevron: no lleva a ninguna pantalla, hace la cosa y ya. Es
            // la misma regla que "Cerrar sesión" y "Eliminar cuenta".
            onTap: () => cerrarY(() async {
              await ref.read(repoProvider).quitarFondoPerfil(me.fondo);
            }),
          ),
        const SizedBox(height: T.s4),
      ],
    );
  });
}

/// Elegir la foto, ENCUADRARLA y guardarla.
///
/// El orden importa: primero se encuadra y sólo entonces se sube. Al revés,
/// cada vez que alguien abriera el editor y se arrepintiera quedaría un
/// fichero huérfano en el bucket que nadie borra — el fondo no tiene apunte en
/// Firestore, así que no hay disparador que lo limpie.
///
/// La foto se pide MÁS PEQUEÑA que las demás (1080 px, calidad 72): un fondo
/// va velado y detrás del texto, así que la diferencia no se ve, y esto se
/// descarga cada vez que alguien abre el perfil.
Future<void> ponerFotoDeFondo(BuildContext context, WidgetRef ref, AppUser me) async {
  final t = context.t;
  FotoElegida? elegida;
  try {
    elegida = await elegirFoto(ImageSource.gallery, lado: 1080, calidad: 72);
  } catch (e) {
    debugPrint('no se pudo abrir el selector para el fondo: $e');
    if (context.mounted) showToast(context, t.toastCameraOpenError);
    return;
  }
  if (elegida == null || !context.mounted) return;

  // El encuadre, sobre la cabecera de VERDAD. Ver `EditorFondoPerfil`.
  final encuadre = await Navigator.of(context).push<FondoPerfil>(
    MaterialPageRoute(
      builder: (_) => EditorFondoPerfil(bytes: elegida!.bytes, me: me, inicial: me.fondo),
    ),
  );
  if (encuadre == null || !context.mounted) return;

  showToast(context, context.t.profileBackgroundUploading);
  final repo = ref.read(repoProvider);
  final anterior = me.fondo;
  try {
    // A la carpeta `perfil`, que es donde ya viven las fotos de perfil: las
    // reglas de Storage la tienen abierta a su dueño y en lectura a cualquier
    // sesión, que es exactamente lo que un fondo necesita. Una carpeta nueva
    // habría obligado a tocar `storage.rules` sin ganar nada.
    final subida = await repo.fotos.subir(
      bytes: elegida.bytes,
      contentType: elegida.contentType,
      carpeta: 'perfil',
    );
    await repo.setFondoPerfil(FondoPerfil(
      url: subida.url,
      ruta: subida.ruta,
      x: encuadre.x,
      y: encuadre.y,
      zoom: encuadre.zoom,
    ));
    // La de antes ya no la mira nadie: si se deja, el bucket se llena de
    // fondos viejos que no se ven en ninguna pantalla. Que falle no puede
    // tumbar nada: el fondo nuevo ya está puesto.
    final vieja = anterior?.ruta;
    if (vieja != null && vieja.isNotEmpty) {
      try {
        await repo.fotos.borrar(vieja);
      } catch (e) {
        debugPrint('el fondo viejo sigue en el bucket: $e');
      }
    }
  } on FotoError catch (e) {
    if (context.mounted) showToast(context, mensajeFotoError(t, e));
  } catch (e) {
    debugPrint('no se pudo poner el fondo: $e');
    if (context.mounted) showToast(context, t.toastPhotoUploadError);
  }
}

/// EL AVISO DE QUE TE HAN RETIRADO EL MOOD, con la puerta para reclamarlo.
///
/// Tres personas distintas denunciaron tu mood en 24 h y el servidor lo retiró.
/// **El mood se guarda entero** (`moodRetiradoMood` en tu ficha), así que si el
/// texto está limpio se devuelve tal cual: reclamar no es escribirlo otra vez.
///
/// El aviso existe porque sin él la retirada es invisible y cruel a la vez: el
/// mood desaparece, la persona no sabe por qué y lo vuelve a poner. Lo que
/// pasa después lo dice el propio botón — si se devuelve, nadie puede volver a
/// denunciar ese texto durante unos días (`moderacionReclamaOk`); si no,
/// tampoco se podía publicar de todas formas (`moderacionReclamaNo`), y eso se
/// dice sin rodeos en vez de dejar el botón girando.
class _AvisoMoodRetirado extends ConsumerStatefulWidget {
  const _AvisoMoodRetirado();

  @override
  ConsumerState<_AvisoMoodRetirado> createState() => _AvisoMoodRetiradoState();
}

class _AvisoMoodRetiradoState extends ConsumerState<_AvisoMoodRetirado> {
  bool _pidiendo = false;

  Future<void> _reclamar() async {
    if (_pidiendo) return;
    setState(() => _pidiendo = true);
    final t = context.t;
    try {
      final dias = await ref.read(repoProvider).reclamarMood();
      if (mounted) showToast(context, t.moderacionReclamaOk(dias));
    } catch (e) {
      // `failed-precondition` es la respuesta NORMAL del servidor cuando el
      // texto no se puede publicar igualmente: no es una avería y no se
      // enseña como tal.
      debugPrint('no se pudo reclamar el mood: $e');
      if (mounted) showToast(context, t.moderacionReclamaNo);
    }
    if (mounted) setState(() => _pidiendo = false);
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    return Padding(
      padding: const EdgeInsets.fromLTRB(T.s5, 0, T.s5, T.s4),
      child: Container(
        padding: const EdgeInsets.all(T.s4),
        decoration: BoxDecoration(color: T.gray50, borderRadius: T.brMd),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.info_outline, size: 18, color: T.gray700),
                const SizedBox(width: T.s3),
                Expanded(
                  child: Text(
                    t.moderacionRetiradoDenuncia,
                    style: T.body.copyWith(fontSize: 14, color: T.gray700),
                  ),
                ),
              ],
            ),
            const SizedBox(height: T.s3),
            PrimaryButton(t.moderacionReclamar, loading: _pidiendo, onTap: _reclamar),
          ],
        ),
      ),
    );
  }
}

// ── Cabecera del perfil propio ────────────────────────────────────────────

/// El bloque de color con tu cara, tu nombre y tu mood, y la tarjeta blanca de
/// contadores montada sobre su borde.
///
/// EL COLOR ES EL PERSONAL, el que elige cada uno en el alta y cambia en
/// Ajustes (ver `ColorPerfil`). NO el del mood: el mood es estado y cambia cada
/// día, el color de tu perfil eres tú. Los dos conviven porque no comparten
/// sitio — el del mood manda en la tarjeta de Home y en la pantalla de elegir
/// mood, y aquí no aparece más que dentro de la pastilla del mood.
///
/// EL ARO DEL AVATAR significa HISTORIA, también aquí. Con historias, aro
/// blanco y grueso —el de la maqueta— y al pulsarlo se abren (se pide por
/// `MAvatar.conHistoria`, que ata el aro y el gesto). Sin ninguna, NO HAY ARO:
/// el toque sigue ofreciendo publicar la primera, pero nada lo anuncia. Es la
/// misma regla que en el resto de la app, y por eso en la maqueta se ve aro:
/// ese perfil tiene historias.
class _CabeceraPerfil extends ConsumerWidget {
  const _CabeceraPerfil({
    required this.me,
    required this.mias,
    required this.verMisHistorias,
    required this.onGoHome,
    required this.recibidos,
  });

  final AppUser me;

  /// Lo que se reproduce al tocar la cara: lo de hoy o, si no hay, tus
  /// destacadas. Vacío = todavía no has publicado nada.
  final List<Foto> mias;
  final VoidCallback verMisHistorias, onGoHome;
  final int? recibidos;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.t;
    final mood = me.activeMood;
    void push(Widget w) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => w));

    // El diámetro sale de la MAQUETA, medido: el círculo ocupa el 37% del
    // ancho de la pantalla (215 px sobre 576). A 430 px —el ancho al que la app
    // se planta, ver el marco de `main.dart`— eso son 160, no los 124 que había.
    // Se calcula y no se clava para que a 390 px siga cuadrando.
    final ladoAvatar = (MediaQuery.of(context).size.width * 0.37).clamp(120.0, 168.0);
    final avatar = SizedBox(
      width: ladoAvatar,
      height: ladoAvatar,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          if (mias.isEmpty)
            // SIN HISTORIAS, SIN ARO. El dueño ha fijado que el aro significa
            // historia (color = sin ver, gris = vista, sin aro = no hay), y esa
            // regla vale también aquí: en la maqueta se ve aro porque ese
            // perfil tiene historias. Un marco blanco "decorativo" sobre un
            // perfil vacío sería justo el aro que no lleva a ningún sitio que
            // se quitó de toda la app.
            //
            // El toque se queda —ofrece publicar la primera—, que es lo que
            // espera quien pulsa su propia cara, pero ya no lo anuncia un aro.
            Semantics(
              button: true,
              label: context.t.profileEmptyStoriesCta,
              child: GestureDetector(
                onTap: verMisHistorias,
                behavior: HitTestBehavior.opaque,
                child: MAvatar(me.name, mood: mood, size: ladoAvatar,
                    photoUrl: urlFoto(me.photoUrl)),
              ),
            )
          else
            // EL ARO SE APAGA A GRIS CUANDO YA ESTÁN TODAS VISTAS, igual que en
            // Home, en Cerca y en el mapa. **Todas**, no alguna: con dos
            // historias y una vista sigue de color, que es lo que queda por
            // ver. El apunte de qué he visto lo sirve `historiasVistasProvider`
            // (`fotos/{id}/vistas/{uid}`), el mismo de toda la app.
            //
            // Aquí el color "sin ver" no es el rosa de la marca sino el BLANCO
            // de la maqueta, porque el aro va sobre la cabecera de color; por
            // eso hay que pasar `ringColor` a mano además de `yaVistas`, que
            // por sí solo pintaría rosa.
            Builder(builder: (_) {
              final vistas = ref.watch(historiasVistasProvider).value ?? const <String>{};
              final todasVistas = mias.every((f) => vistas.contains(f.id));
              return MAvatar.conHistoria(me.name, mood: mood, size: ladoAvatar,
                  yaVistas: todasVistas,
                  ringColor: todasVistas ? T.gray400 : T.white,
                  ringWidth: 6, abrir: verMisHistorias, photoUrl: urlFoto(me.photoUrl));
            }),
          // Cambiar la foto. Va pegado al círculo, abajo a la derecha.
          Positioned(
            right: 2,
            bottom: 2,
            child: Semantics(
              button: true,
              label: context.t.profilePhotoChange,
              child: GestureDetector(
                onTap: () => anadirFoto(context, ref, historia: false, principal: true),
                behavior: HitTestBehavior.opaque,
                child: Container(
                  width: ladoAvatar * 0.25,
                  height: ladoAvatar * 0.25,
                  decoration: BoxDecoration(
                    color: T.pink,
                    shape: BoxShape.circle,
                    border: Border.all(color: T.white, width: 3),
                  ),
                  child: Icon(Icons.photo_camera, size: ladoAvatar * 0.11, color: T.white),
                ),
              ),
            ),
          ),
        ],
      ),
    );

    final urlFondo = urlFoto(me.fondo?.url);
    return CabeceraPerfilColor(
      color: me.colorPerfil,
      // La foto de fondo, si la hay. `urlFoto` la reapunta al almacenamiento
      // por el que se está mirando la app, igual que el avatar: la pieza no
      // sabe de emuladores y no tiene por qué.
      fondo: me.fondo,
      fondoImagen: urlFondo == null ? null : NetworkImage(urlFondo),
      avatar: avatar,
      nombre: me.name,
      // La arroba delante de la edad: es el IDENTIFICADOR, lo que distingue a
      // esta persona de las otras cuatro que se llaman igual. Las cuentas de
      // antes todavía no tienen, y entonces no se deja el hueco.
      subtitulo: [
        if (me.arroba != null) arrobaVisible(me.arroba!),
        me.city.isEmpty ? t.personAgeYears(me.age) : t.personAgeCity(me.age, me.city),
      ].join(' · '),
      rotulo: t.profileTitle,
      // ── LA CABECERA NO ABRE FORMULARIOS ──────────────────────────────
      //
      // Ésta es la línea, y está escrita aquí para que no se rediscuta cada
      // vez que alguien quiera añadir un atajo (dueño, 21-ago-2026):
      //
      //   **La cabecera del perfil no abre formularios; sí deja retocar lo
      //   que se ve.**
      //
      // De un lado quedan la CÁMARA del avatar y el LÁPIZ del fondo: los dos
      // cambian tu imagen, los dos actúan sobre lo que estás mirando, y el
      // resultado se ve ahí mismo. Del otro se han ido el "EDITAR" de la
      // píldora del mood y ESTO —tocar tu nombre—, porque los dos hacían lo
      // mismo: sacarte de la pantalla a rellenar campos.
      //
      // Editar perfil no se pierde: está en **Ajustes › Editar perfil**, que
      // es donde el dueño quiere los datos. Lo que se pierde es la sensación
      // de que la cabecera es un formulario disfrazado.
      //
      // `onNombre: null` no es un olvido: es lo que hace que el nombre deje de
      // anunciarse como botón (`CabeceraPerfilColor` sólo envuelve en
      // `Semantics(button: true)` si hay algo que tocar). Un nombre que dice
      // ser botón y no lleva a ningún sitio es peor que uno que no lo dice.
      onNombre: null,
      acciones: [
        _PastillaCorazones(recibidos),
        // EL LÁPIZ DEL FONDO. Se queda, y por la regla de arriba: no abre un
        // formulario, retoca lo que estás mirando. Se toca, sale una hoja, y la
        // cabecera cambia detrás AL MOMENTO — que es lo que hace que se
        // entienda qué se está editando sin tener que leerlo.
        //
        // Va pegado al engranaje y no dentro de la píldora del mood. Allí hubo
        // un "EDITAR" que ya no está: parecía editar el mood y abría Editar
        // perfil.
        BotonCabecera(
          icono: Icons.edit_outlined,
          etiqueta: context.t.profileBackgroundEdit,
          onTap: () => elegirFondoPerfil(context, ref, me),
        ),
        BotonCabecera(
          icono: Icons.settings_outlined,
          etiqueta: t.settingsTitle,
          onTap: () => push(const SettingsScreen()),
        ),
      ],
      pie: _PastillaMood(me: me, onMood: onGoHome),
      tarjeta: const ContadoresPerfil(enTarjeta: true),
    );
  }
}

/// Los corazones recibidos, en la cabecera de color.
///
/// No es `HeartCounter`: aquél es rosa sobre blanco y aquí el fondo es el color
/// del mood, donde el rosa sobre rosa no se lee. Lleva al mismo sitio.
class _PastillaCorazones extends StatelessWidget {
  const _PastillaCorazones(this.cuantos);

  /// `null` = todavía no se sabe. Entonces no se pinta cifra ninguna: ver el
  /// comentario de quien lo pasa.
  final int? cuantos;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: '${context.t.heartsTitle}${cuantos == null ? '' : ' $cuantos'}',
      excludeSemantics: true,
      child: GestureDetector(
        onTap: () => Navigator.of(context)
            .push(MaterialPageRoute(builder: (_) => const CorazonesScreen())),
        behavior: HitTestBehavior.opaque,
        child: Container(
          height: 34,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: T.white.withValues(alpha: 0.22),
            borderRadius: T.brFull,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.favorite, size: 15, color: T.white),
              if (cuantos != null) ...[
                const SizedBox(width: 5),
                Text('$cuantos',
                    style: T.tabular(T.caption).copyWith(fontWeight: FontWeight.w700, color: T.white)),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Un texto que **no se corta nunca**.
///
/// El dueño lo dijo con la píldora del mood: «ha de salir el mood entero»,
/// porque "Quiero conocer ge…" no dice nada — y el mood es justo lo que esa
/// persona está diciendo. Vale igual para el nombre de un destacado
/// ("Conc…" por "Conciertos"): un rótulo cortado a la tercera letra es un
/// rótulo que no está.
///
/// La escalera es la que pidió, en este orden:
///
///  1. **crecer** — quien lo coloca le da todo el ancho que hay;
///  2. **bajar de tamaño** un punto cada vez, hasta `minimo`, si no cabe;
///  3. **una línea más** si al mínimo sigue sin caber.
///
/// Se MIDE de verdad (`TextPainter`), no se cuentan letras: "Envie de
/// rencontrer du monde" y "Voglio conoscere gente" son el mismo mood en
/// francés y en italiano y ocupan cosas muy distintas, y encima los moods
/// propios los escribe cada uno.
///
/// `TextPainter` mide lo mismo que pinta `Text` (misma fuente, mismo
/// `textScaler`), así que esto no es una estimación: si dice que cabe, cabe.
class _TextoQueCabe extends StatelessWidget {
  const _TextoQueCabe(
    this.texto, {
    required this.estilo,
    this.lineas = 1,
    this.minimo = 11,
  });

  final String texto;
  final TextStyle estilo;

  /// Cuántas líneas se admiten antes de empezar a encoger.
  final int lineas;

  /// Suelo del tamaño de letra. Por debajo de esto no se lee, así que en vez
  /// de seguir bajando se gana una línea.
  final double minimo;

  /// El mayor tamaño de `estilo` con el que [texto] cabe en [ancho] sin pasar
  /// de [lineas]. `null` si no cabe ni al mínimo.
  double? _tamQueCabe(BuildContext context, double ancho) {
    final base = estilo.fontSize ?? 14;
    final escala = MediaQuery.textScalerOf(context);
    for (var t = base; t >= minimo; t -= 1) {
      final tp = TextPainter(
        text: TextSpan(text: texto, style: estilo.copyWith(fontSize: t)),
        maxLines: lineas,
        textDirection: Directionality.of(context),
        textScaler: escala,
      )..layout(maxWidth: ancho);
      if (!tp.didExceedMaxLines && tp.width <= ancho) return t;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      // Sin techo no hay nada que medir: se pinta tal cual y que lo resuelva
      // quien lo coloque.
      if (!c.hasBoundedWidth) return Text(texto, style: estilo);
      final t = _tamQueCabe(context, c.maxWidth);
      return Text(
        texto,
        style: estilo.copyWith(fontSize: t ?? minimo),
        // Al mínimo y sin caber, una línea más. La elipsis se queda como
        // última red: mejor cortar que desbordar y pintar amarillo y negro,
        // pero para llegar aquí hace falta un mood propio larguísimo.
        maxLines: t == null ? lineas + 1 : lineas,
        overflow: TextOverflow.ellipsis,
      );
    });
  }
}

/// La pastilla blanca del mood: la cara y el nombre a la izquierda, y "EDITAR"
/// detrás de una raya.
///
/// Son DOS toques distintos y a propósito: el mood lleva a Home, que es donde
/// se cambia, y "EDITAR" a los datos del perfil. Antes el nombre y la ciudad
/// abrían "Editar perfil" sin que nada lo dijera; ahora hay una palabra que lo
/// dice.
class _PastillaMood extends StatelessWidget {
  const _PastillaMood({required this.me, required this.onMood});

  final AppUser me;
  final VoidCallback onMood;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final propio = me.activeMoodPropio;
    final mood = me.activeMood;

    Widget cara() {
      if (propio != null) {
        return EmojiMoodOTexto(comp: propio.comp, emoji: propio.emoji, size: 20);
      }
      if (mood != null) return MoodEmoji3D(mood, size: 20);
      return const SizedBox.shrink();
    }

    final texto = propio?.texto.isNotEmpty == true
        ? propio!.texto
        : mood?.etiqueta(t) ?? t.profileChooseMood;
    final color = mood?.solid ?? T.gray700;

    // AJUSTADA A SU CONTENIDO, como en la maqueta — pero su contenido es el
    // mood ENTERO. Tenía un techo fijo de 300 px y con él "Quiero conocer
    // gente" salía "Quiero conocer ge…"; en francés el mismo mood es "Envie de
    // rencontrer du monde" y en italiano "Voglio conoscere gente", así que con
    // cualquier número clavado se vuelve a cortar en el idioma siguiente.
    //
    // Ahora el techo es EL ANCHO QUE HAYA (`maxWidth` de quien la coloca, que
    // en el perfil es la pantalla menos sus márgenes) y el rótulo se apaña
    // dentro con `_TextoQueCabe`: primero crece, luego baja un punto, y sólo
    // en un mood propio larguísimo pasa a dos líneas. Con moods cortos la
    // pastilla sigue siendo estrecha, que es lo de la maqueta: es `Row` de
    // tamaño mínimo, no estira.
    return Container(
      constraints: const BoxConstraints(minHeight: 48),
      decoration: BoxDecoration(color: T.white, borderRadius: T.brFull, boxShadow: T.e1),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            fit: FlexFit.loose,
            child: Semantics(
              button: true,
              label: texto,
              excludeSemantics: true,
              child: GestureDetector(
                onTap: onMood,
                behavior: HitTestBehavior.opaque,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(18, 0, 14, 0),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      cara(),
                      if (mood != null || propio != null) const SizedBox(width: 8),
                      Flexible(
                        child: _TextoQueCabe(
                          texto,
                          estilo: T.label.copyWith(color: color, fontWeight: FontWeight.w700),
                          minimo: 12,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          // AQUÍ VIVÍA "EDITAR", Y SE HA IDO (21-ago-2026, el dueño: "elimina el
          // editar de aquí, si es algún dato que se haga desde ajustes").
          //
          // Y tenía razón por partida doble, porque ese botón NO EDITABA EL
          // MOOD. Puesto dentro de la píldora del mood, entre el emoji y su
          // nombre, cualquiera leía "editar → el mood"; lo que abría era
          // **Editar perfil**, o sea el nombre y la descripción. Dos cosas que
          // no se tocan desde la cabecera.
          //
          // No se pierde ningún camino:
          //  · el MOOD se sigue cambiando tocando la píldora, que lleva a la
          //    Home, donde está la tarjeta grande y "Cambiar mood";
          //  · EDITAR PERFIL sigue en **Ajustes → Editar perfil**, y además en
          //    el nombre y en la descripción de la propia cabecera.
          //
          // Tampoco queda hueco: la línea divisoria se va con él y la píldora
          // vuelve a ajustarse a su contenido, que es lo de la maqueta.
        ],
      ),
    );
  }
}

/// El mes de hoy en `AAAA-MM`, que es lo que pide `ResumenMesScreen`.
///
/// A mano y no con `intl`: es un formato de MÁQUINA (una clave de mes), no algo
/// que lea nadie, así que no depende del idioma ni tiene que pasar por los
/// `.arb`. Lo que sí se lee —«Tu agosto»— lo compone la propia pantalla.
String _mesDeHoy() {
  final h = DateTime.now();
  return '${h.year}-${h.month.toString().padLeft(2, '0')}';
}

/// S61 · Editar perfil
class EditProfileScreen extends ConsumerStatefulWidget {
  const EditProfileScreen({super.key});

  @override
  ConsumerState<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends ConsumerState<EditProfileScreen> {
  TextEditingController? _name, _bio;
  bool _saving = false;

  @override
  void dispose() {
    _name?.dispose();
    _bio?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final me = ref.watch(meProvider).value;
    if (me == null) return const SizedBox.shrink();
    _name ??= TextEditingController(text: me.name);
    _bio ??= TextEditingController(text: me.bio);
    final b = me.birthDate;
    final birth = b == null ? '' : '${b.day.toString().padLeft(2, '0')}/${b.month.toString().padLeft(2, '0')}/${b.year}';

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            MHeader(back: true, title: context.t.editProfileTitle, titleStyle: T.body.copyWith(fontSize: 18, fontWeight: FontWeight.w600)),
            Expanded(
              child: ListView(
                padding: T.screenPad,
                children: [
                  const SizedBox(height: T.s4),
                  Center(
                    // El "+" del handoff no hacía nada: ahora abre el selector y
                    // la foto elegida pasa a ser la principal.
                    child: GestureDetector(
                      onTap: () => anadirFoto(context, ref, historia: false, principal: true),
                      child: SizedBox(
                        width: 96,
                        height: 96,
                        child: Stack(
                          children: [
                            // Aro GRIS, no rosa. Este avatar no abre
                            // historias —abre el selector de foto—, asi que el
                            // aro rosa prometia novedad donde no hay ninguna.
                            // Se deja el aro (y no `ring: false`) porque quitarlo
                            // agranda el circulo de dentro y se come el "+" de
                            // la esquina: lo que sobraba era el color, no el
                            // borde. Es el mismo gris que usa la cabecera del
                            // perfil cuando no tienes ninguna historia.
                            MAvatar(me.name, mood: me.activeMood, size: 88, ringColor: T.gray200, photoUrl: urlFoto(me.photoUrl)),
                            Positioned(
                              right: 0,
                              bottom: 2,
                              child: Container(
                                width: 32,
                                height: 32,
                                decoration: BoxDecoration(color: T.pink, shape: BoxShape.circle, border: Border.all(color: T.white, width: 3)),
                                child: const Icon(Icons.add, size: 16, color: T.white),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: T.s6),
                  MField(controller: _name, label: context.t.fieldName),
                  const SizedBox(height: T.s4),
                  const SizedBox(height: T.s4),
                  MField(controller: _bio, label: context.t.fieldBio, maxLines: 3),
                  const SizedBox(height: T.s4),
                  // La fecha de nacimiento no se puede cambiar tras el alta.
                  MField(label: context.t.fieldAge, value: context.t.editProfileAgeValue(me.age, birth), enabled: false),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
              child: PrimaryButton(context.t.commonSave, loading: _saving, onTap: () async {
                setState(() => _saving = true);
                await ref.read(repoProvider).updateProfile(
                  name: _name!.text,
                  bio: _bio!.text,
                );
                if (context.mounted) {
                  showToast(context, context.t.toastProfileUpdated);
                  Navigator.of(context).pop();
                }
              }),
            ),
          ],
        ),
      ),
    );
  }
}

/// S62 · Ajustes
/// BOTÓN DE SEGUIR para la ficha de otra persona.
///
/// SEGUIR NO ES PODER HABLAR, y es lo que más se confunde. En moodi la
/// conversación la abre la SOLICITUD DE MOOD, que tiene su propio botón y su
/// propia aceptación. Seguir sólo sirve para VER EL CONTENIDO de alguien. Los
/// dos caminos están separados a propósito, aquí y en las reglas: seguir no
/// habilita el chat, y tener chat no te hace seguidor.
///
/// Tampoco tiene nada que ver con Cerca. Allí la gente sale por cercanía y
/// mood; seguir a alguien no le hace aparecer ni dejar de seguirle le quita.
///
/// Si esa persona sólo recibe solicitudes de mood de quien la sigue
/// (Ajustes → Privacidad → "Solo me escribe quien me sigue"). En vivo, porque
/// puede cambiarlo con su ficha abierta delante.
final chatSoloSeguidoresProvider = StreamProvider.family<bool, String>((ref, uid) {
  ref.watch(authStateProvider);
  return ref.watch(repoProvider).watchChatSoloSeguidores(uid);
});

/// POR QUÉ CAMINO puedo llegar a hablar con esa persona. Es el espejo exacto de
/// las reglas (`entraDirecto` y `puedeEscribirA` en `firestore.rules`), y el
/// orden es el mismo:
///
///  1. si LE SIGO (aceptado) ⇒ `directo`: se le escribe y ya, sin solicitud.
///     Que sea "yo le sigo" y no "él me sigue" es la decisión del dueño puesta
///     en una línea: los seguidores entran directo, o sea, el interés lo pone
///     quien escribe. Al revés, seguir a alguien sería darle permiso para
///     escribirte, y el botón de seguir pasaría a ser un botón de invadir.
///  2. si no, y no tiene el chat cerrado ⇒ `solicitud`, la de siempre.
///  3. si lo tiene cerrado ⇒ `solicitud` sólo cuando ÉL me sigue (su interés ya
///     está declarado y negarle respuesta sería una trampa); si no, `cerrado`.
///
/// Un "sigue" PENDIENTE no cuenta en ningún punto, igual que en las reglas.
///
/// Mientras no se sabe se supone lo ABIERTO (`solicitud`, nunca `cerrado`). Al
/// revés que el botón de seguir, y a propósito: el chat abierto es lo de serie,
/// así que equivocarse hacia el candado pintaría una puerta cerrada a alguien
/// que sí acepta. Equivocarse hacia el botón cuesta, como mucho, un error — y
/// el servidor es quien manda de todos modos.
final viaContactoProvider = Provider.family<ViaContacto, String>((ref, uid) {
  final siguiendo = ref.watch(siguiendoProvider).value ?? const <String, EstadoSeguimiento>{};
  if (siguiendo[uid] == EstadoSeguimiento.siguiendo) return ViaContacto.directo;
  if (!(ref.watch(chatSoloSeguidoresProvider(uid)).value ?? false)) return ViaContacto.solicitud;
  return (ref.watch(seguidoresProvider).value ?? const <String>{}).contains(uid)
      ? ViaContacto.solicitud
      : ViaContacto.cerrado;
});

/// Si se le puede escribir de alguna de las dos maneras. Se deja por separado
/// porque es lo que mira `AvisoChatCerrado` y lo que necesita cualquier
/// pantalla que sólo quiera saber "¿hay puerta o no?".
final puedeEscribirAProvider = Provider.family<bool, String>(
    (ref, uid) => ref.watch(viaContactoProvider(uid)) != ViaContacto.cerrado);

/// El envoltorio de la acción de HABLAR en la ficha de otra persona.
///
/// Si se le puede escribir, pinta `child` tal cual (el botón de siempre). Si
/// no, lo sustituye por una explicación corta EN SU SITIO. Esconder el botón
/// sin decir nada dejaría un hueco que se lee como "esta app no deja hablar";
/// dejarlo puesto sería un botón que falla. Es el mismo trato que ya recibe el
/// contenido de un perfil privado con `profilePrivateLocked`.
///
/// El candado de verdad NO está aquí: está en la regla de `create` de `likes`
/// (`puedeEscribirA`). Esto sólo lo cuenta antes.
class AvisoChatCerrado extends ConsumerWidget {
  const AvisoChatCerrado({super.key, required this.uid, required this.child});

  /// De quién es la ficha.
  final String uid;

  /// Lo que se pinta cuando sí se le puede escribir.
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (ref.watch(puedeEscribirAProvider(uid))) return child;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Icon(Icons.lock_outline, size: 16, color: T.gray500),
        const SizedBox(width: T.s2),
        Expanded(child: Text(context.t.profileChatClosed, style: T.caption)),
      ],
    );
  }
}

/// Abre la conversación directa con alguien A QUIEN SIGUES y devuelve su id, o
/// null si no se pudo. Vive aquí y no en la ficha para que el camino directo
/// tenga UN solo sitio: quien lo llame no tiene que saber que por debajo es una
/// solicitud de mood que nace aceptada.
///
/// No comprueba el seguimiento —lo hace el servidor— pero sí se apoya en
/// `viaContactoProvider` para no ofrecerlo donde no toca.
Future<String?> abrirChatDirecto(BuildContext context, WidgetRef ref, String uid) async {
  final yo = ref.read(meProvider).value;
  if (yo == null) return null;
  final repo = ref.read(repoProvider);
  // El id del chat es determinista, así que se sabe ANTES de escribir nada. Se
  // apunta ya (ver `chatsAbiertosEnDirecto`) porque el documento puede aparecer
  // en `chatsProvider` mientras aquí todavía se espera a la Function: si se
  // apuntara al volver, la celebración habría saltado por el camino.
  final id = repo.chatIdCon(uid);
  if (id != null) chatsAbiertosEnDirecto.add(id);
  try {
    return await repo.abrirChatDirecto(uid, yo);
  } catch (_) {
    if (context.mounted) showToast(context, context.t.toastFollowError);
    return null;
  }
}

/// Conversaciones abiertas por la VÍA DIRECTA en esta sesión.
///
/// Está aquí para que la celebración de "Solicitud aceptada · Ya podéis hablar"
/// (`MoodAcceptedScreen`, que dispara `Shell` cuando aparece un chat nuevo) NO
/// salte cuando no ha habido solicitud ninguna. Por debajo el chat directo nace
/// exactamente igual que el aceptado —mismo documento, mismo id determinista—,
/// que es justo lo que se quería al montarlo, pero deja los dos caminos
/// indistinguibles desde fuera: el único que sabe cuál fue es quien lo abrió.
///
/// Se elige NO celebrar el camino directo en vez de darle un rótulo propio:
/// entrar en la conversación es lo que se ha pedido y lo que se obtiene, así
/// que una pantalla a pantalla completa por delante sólo sería un peaje. La
/// celebración se guarda para lo que sí es una transición: alguien pidió,
/// alguien aceptó.
///
/// No se vacía nunca: son unos pocos ids por sesión, y olvidarlos sólo serviría
/// para que el rótulo mentiroso volviera si la lista de chats se recarga.
final chatsAbiertosEnDirecto = <String>{};

/// Vive en `profile.dart` y no en `core/widgets.dart` porque necesita
/// Riverpod, y `widgets.dart` es deliberadamente tonto (sólo pinta).
class BotonSeguir extends ConsumerStatefulWidget {
  const BotonSeguir({super.key, required this.uid, this.expandido = true, this.compacto = false});

  /// A quién se sigue. Nunca el propio: la ficha de uno mismo no lo pinta.
  final String uid;

  /// Si ocupa todo el ancho disponible (dentro de una fila de botones) o sólo
  /// lo que necesita.
  final bool expandido;

  /// Versión de FILA DE LISTA: el mismo botón, a 34 px de alto en vez de los 56
  /// de `PrimaryButton`. Se hace con un parámetro y no con un botón aparte a
  /// propósito: los estados de seguir (seguir / solicitado / dejar de seguir),
  /// cuál pide permiso y qué se escribe en cada caso son la clase de cosa que
  /// no puede vivir en dos sitios. Lo único que cambia es el dibujo.
  final bool compacto;

  @override
  ConsumerState<BotonSeguir> createState() => _BotonSeguirState();
}

class _BotonSeguirState extends ConsumerState<BotonSeguir> {
  /// Escritura en vuelo. El botón no cambia de rótulo hasta que Firestore
  /// devuelve el cambio, así que entre el toque y el acuse hay un hueco en el
  /// que sigue diciendo «Seguir»: un segundo toque ahí mandaba una SEGUNDA
  /// escritura, y si la primera ya había llegado, la segunda era la contraria
  /// —seguir y dejar de seguir de dos toques seguidos—. Mientras dura, el botón
  /// no responde y se ve a media tinta, igual que los de fila de
  /// `descubre_personas.dart`.
  bool _ocupado = false;

  /// Cuándo se aceptó el último toque.
  ///
  /// El `_ocupado` de arriba no basta. La escritura de Firestore vuelve en
  /// decenas de milisegundos, así que dos toques seguidos rápidos caen uno a
  /// cada lado: el primero sigue, y el segundo —ya con el estado cambiado y el
  /// botón libre— DEJA DE SEGUIR. Medido el 21-ago-2026: dos clics a 80 ms
  /// acababan en «Seguir», o sea deshaciendo lo que la persona acababa de
  /// pedir, y sin que nada se lo dijera.
  ///
  /// Un segundo toque a menos de [_kRebote] del primero no es una decisión: es
  /// el dedo rebotando, o la impaciencia de quien ha pulsado y no ha visto
  /// respuesta. Se descarta. Pasado ese cuarto de segundo largo, el botón
  /// vuelve a obedecer y dejar de seguir sigue estando a un toque.
  DateTime? _ultimo;

  static const _kRebote = Duration(milliseconds: 600);

  @override
  Widget build(BuildContext context) {
    final uid = widget.uid;
    final expandido = widget.expandido;
    final compacto = widget.compacto;
    final t = context.t;
    final yo = ref.watch(meProvider).value;
    if (yo == null || yo.uid == uid) return const SizedBox.shrink();

    final estado = (ref.watch(siguiendoProvider).value ?? const <String, EstadoSeguimiento>{})[uid]
        ?? EstadoSeguimiento.no;
    // ── NO SE ADIVINA SI ES PRIVADO ─────────────────────────────────────
    //
    // Aquí se suponía «privado» mientras no se supiera, con la idea de que
    // equivocarse hacia «pide permiso» era inofensivo porque el servidor lo
    // corregía. **No lo corrige: lo deniega.** La regla exige que el estado
    // coincida exacto con la privacidad de la otra persona (`firestore.rules`
    // :941), así que mandar «pendiente» a un perfil PÚBLICO es un 403 y la
    // persona ve «No se ha podido hacer» sin haber hecho nada raro.
    //
    // Ahora, si el dato aún no ha llegado, `pulsar()` LO ESPERA. Tarda unas
    // décimas la primera vez y nada las demás (viene del mismo `snapshots` que
    // ya alimenta la ficha), y a cambio no hay error que enseñar.
    final privadoQuizas = ref.watch(perfilPrivadoProvider(uid)).value;

    Future<void> pulsar() async {
      if (_ocupado) return;
      final ahora = DateTime.now();
      if (_ultimo != null && ahora.difference(_ultimo!) < _kRebote) return;
      _ultimo = ahora;
      final repo = ref.read(repoProvider);
      setState(() => _ocupado = true);
      try {
        if (estado == EstadoSeguimiento.no) {
          // El `?? await` es el arreglo: sólo espera cuando de verdad no se
          // sabe todavía.
          final bool privado =
              privadoQuizas ?? (await ref.read(perfilPrivadoProvider(uid).future));
          await repo.seguir(uid, privado: privado);
          if (privado && context.mounted) showToast(context, t.toastFollowRequestSent);
        } else {
          // Dejar de seguir y cancelar una solicitud sin contestar son la
          // misma cosa: el mismo documento, que se borra.
          await repo.dejarDeSeguir(uid);
        }
      } catch (_) {
        if (context.mounted) showToast(context, t.toastFollowError);
      } finally {
        if (mounted) setState(() => _ocupado = false);
      }
    }

    final (texto, relleno) = switch (estado) {
      EstadoSeguimiento.no => (t.profileFollow, true),
      EstadoSeguimiento.pendiente => (t.profileFollowRequested, false),
      EstadoSeguimiento.siguiendo => (t.profileUnfollow, false),
    };

    // Relleno rosa sólo para "Seguir", que es la acción que se ofrece. Una vez
    // dentro ("Solicitado", "Dejar de seguir") el botón se apaga a gris: son
    // salidas, no invitaciones, y pintarlas igual de llamativas empuja a
    // deshacer lo que acabas de hacer.
    if (compacto) {
      return Semantics(
        button: true,
        label: texto,
        // `excludeSemantics` no es cosmetico: sin el, el Text de dentro deja su
        // propio nodo y el boton sale por duplicado ("Seguir Seguir"), con el
        // rotulo repartido entre padre e hijo y sin `aria-label` en ninguno de
        // los dos. Para un lector de pantalla —y para el barrido de QA, que es
        // la misma senal— el boton de la fila directamente no existia.
        excludeSemantics: true,
        child: GestureDetector(
          onTap: _ocupado ? null : pulsar,
          behavior: HitTestBehavior.opaque,
          child: Opacity(
            opacity: _ocupado ? 0.5 : 1,
            child: Container(
              height: 34,
              constraints: const BoxConstraints(maxWidth: 132),
              padding: const EdgeInsets.symmetric(horizontal: T.s3),
              decoration: BoxDecoration(
                color: relleno ? T.pink : T.gray100,
                borderRadius: T.brFull,
              ),
              alignment: Alignment.center,
              child: Text(
                texto,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: T.caption.copyWith(
                  fontWeight: FontWeight.w600,
                  color: relleno ? T.white : T.ink,
                ),
              ),
            ),
          ),
        ),
      );
    }

    final boton = PrimaryButton(
      texto,
      onTap: _ocupado ? null : pulsar,
      color: relleno ? null : T.gray100,
      textColor: relleno ? null : T.ink,
    );
    return expandido ? Expanded(child: boton) : boton;
  }
}

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(meProvider).value;
    if (me == null) return const SizedBox.shrink();
    final t = context.t;
    // `null` = seguir el idioma del teléfono, que es lo que hace por defecto.
    final idioma = ref.watch(localeProvider);
    void push(Widget w) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => w));

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            MHeader(back: true, title: t.settingsTitle, titleStyle: T.body.copyWith(fontSize: 18, fontWeight: FontWeight.w600)),
            Expanded(
              child: ListView(
                padding: T.screenPad,
                children: [
                  const SizedBox(height: T.s4),
                  Overline(t.settingsSectionAccount),
                  SettingsRow(t.editProfileTitle, onTap: () => push(const EditProfileScreen())),
                  SettingsRow(t.settingsNotifications, onTap: () => push(const NotifPrefsScreen())),
                  // El archivo de historias vive en Cuenta y no en Privacidad:
                  // es TU material guardado, no un ajuste de quien ve que.
                  SettingsRow(t.archiveTitle, onTap: () => push(const ArchivoHistoriasScreen())),
                  // Al lado del archivo y NO en Privacidad, por el mismo motivo
                  // que él: es tu material guardado, no un ajuste de quién ve
                  // qué. Con esta fila muere el atajo `?resumen=` de main.dart,
                  // que era el andamio mientras no había puerta.
                  SettingsRow(
                    t.resumenMesTitle,
                    // EL ÚLTIMO MES CERRADO, y sólo si no hay ninguno, el de
                    // hoy. Abrir siempre el de hoy hacía que en septiembre
                    // esta fila enseñara un septiembre a medias en vez del
                    // agosto que vienes a volver a ver — y volver a verlo es
                    // justo para lo que existe la fila, porque la entrada de
                    // la tira de historias caduca a los pocos días.
                    onTap: () => push(ResumenMesScreen(
                      mes: resumenUltimoMes ?? _mesDeHoy(),
                    )),
                  ),
                  SettingsRow(t.settingsBlockedUsers, trailing: '${me.blocked.length}', onTap: () => push(const BlockedScreen())),
                  // El idioma vive en Cuenta: es una preferencia del aparato,
                  // no de privacidad. Con null se sigue el del teléfono.
                  SettingsRow(
                    t.settingsLanguage,
                    trailing: idioma == null ? t.settingsLanguageSystem : nombreIdioma(idioma),
                    onTap: () => _elegirIdioma(context, ref, idioma),
                  ),
                  // (Aquí vivía el selector de aspecto. Retirado el
                  // 27-ago-2026: la app va siempre en claro, así que ofrecer
                  // una opción que no hace nada sería peor que no tenerla.
                  // Ver `main.dart`.)
                  // PRIVACIDAD. Aquí NO vuelve "Ocultar mi perfil", que se
                  // retiró por decisión de producto y era otra cosa: aquello
                  // te sacaba de Cerca. La ubicación y el Bluetooth siguen sin
                  // interruptor, porque sin ellos Cerca no funciona.
                  //
                  // Lo único que hay es el perfil privado, que no te esconde
                  // de nadie: sigues apareciendo en Cerca con tu nombre, tu
                  // foto y tu mood. Lo que tapa es tu CONTENIDO.
                  const SizedBox(height: T.s6),
                  Overline(t.settingsSectionPrivacy),
                  _FilaInterruptor(
                    t.settingsPrivateProfile,
                    explicacion: t.settingsPrivateProfileSubtitle,
                    value: me.profilePrivate,
                    onChanged: (v) => ref.read(repoProvider).setPerfilPrivado(v),
                  ),
                  // QUIÉN ME PUEDE ESCRIBIR. Va justo debajo del perfil
                  // privado porque son los dos ajustes de la misma sección,
                  // pero son INDEPENDIENTES: aquél decide quién VE lo que
                  // publicas, éste quién puede HABLARTE. Se pueden tener los
                  // cuatro estados, y esa separación (seguir es para ver, la
                  // solicitud de mood para hablar) es la de toda la app.
                  _FilaInterruptor(
                    t.settingsChatFollowersOnly,
                    explicacion: t.settingsChatFollowersOnlySubtitle,
                    value: me.chatSoloSeguidores,
                    onChanged: (v) => ref.read(repoProvider).setChatSoloSeguidores(v),
                  ),
                  // A QUÉ EDADES SALES. Va en Privacidad porque es de esa
                  // familia y no de la de los filtros: no recorta a quién ves
                  // tú —eso sería un buscador—, recorta a quién le sales. De
                  // serie no filtra, como los otros dos de aquí arriba.
                  SettingsRow(
                    'A qué edades sales', // settingsAgeRange (ver ajustes_edad.dart)
                    // Un menor tiene la suya fija (14–17): se enseña tal cual.
                    trailing: me.esMenor
                        ? '${franjaDelMundo(kMundoMenor).min}–${franjaDelMundo(kMundoMenor).max}'
                        : me.verMeEdadMin <= kMayoriaEdad && me.verMeEdadMax >= kEdadMaxima
                            ? 'Todas' // settingsAgeRangeAllShort
                            : '${me.verMeEdadMin}–${me.verMeEdadMax >= kEdadMaxima ? '+' : me.verMeEdadMax}',
                    onTap: () => push(const FranjaEdadScreen()),
                  ),
                  // La fila de solicitudes sólo tiene sentido con el perfil
                  // privado: con uno público nadie llega a pedir nada, así que
                  // enseñarla siempre sería prometer una pantalla vacía.
                  if (me.profilePrivate)
                    SettingsRow(
                      t.settingsFollowRequests,
                      trailing: '${ref.watch(solicitudesSeguimientoProvider).value?.length ?? 0}',
                      onTap: () => push(const SolicitudesSeguimientoScreen()),
                    ),
                  const SizedBox(height: T.s6),
                  Overline(t.settingsSectionAbout),
                  SettingsRow(t.legalTermsTitle, onTap: () => abrirLegal(context, privacidad: false)),
                  SettingsRow(t.legalPrivacyTitle, onTap: () => abrirLegal(context, privacidad: true)),
                  SettingsRow(t.settingsHelp, onTap: () => push(const FeedbackScreen())),
                  // ESTAS DOS NO SON FILAS DE AJUSTE, son ACCIONES, y por eso
                  // no llevan el chevron "›" que llevan las de arriba. El
                  // chevron promete "te llevo a otra pantalla y vuelves", y
                  // aquí una te saca de la sesión y la otra te borra la cuenta.
                  // Con el mismo dibujo que "Términos y condiciones" no había
                  // forma de distinguir lo reversible de lo que no lo es.
                  const SizedBox(height: T.s6),
                  _FilaAccion(
                    t.settingsSignOut,
                    icono: Icons.logout,
                    onTap: () async {
                      // El popUntil va SIEMPRE: si signOut lanza y no volvemos a
                      // la raíz, te quedas en Ajustes sin saber si tienes sesión.
                      try {
                        await FirebaseAuth.instance.signOut();
                      } catch (_) {}
                      if (context.mounted) Navigator.of(context).popUntil((route) => route.isFirst);
                    },
                  ),
                  const SizedBox(height: T.s3),
                  // Y ésta, además, tiene que VERSE peligrosa: es la única de
                  // toda la pantalla que no se puede deshacer. Fondo de aviso,
                  // papelera y el rojo de la app.
                  _FilaAccion(
                    t.settingsDeleteAccount,
                    icono: Icons.delete_outline,
                    peligrosa: true,
                    onTap: () => push(const DeleteAccountScreen()),
                  ),
                  const SizedBox(height: T.s6),
                  Center(child: Text(t.settingsVersion('1.0.0 beta'), style: T.overline.copyWith(fontWeight: FontWeight.w500, letterSpacing: 0, color: T.gray400))),
                  const SizedBox(height: T.s6),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Una fila de interruptor de Ajustes, con el título y el interruptor EN LA
/// MISMA LÍNEA.
///
/// Existe porque `ToggleRow` (core/widgets.dart) pone el interruptor centrado
/// sobre TODO el bloque —título más explicación—, y las dos filas de PRIVACIDAD
/// tienen explicaciones de cinco y seis líneas: el interruptor acababa a unos
/// 150 px de su propio título y pegado al título del de abajo, así que no se
/// sabía qué mando iba con qué texto. Aquí el interruptor está a la altura del
/// título que manda, y la explicación cuelga debajo ocupando el ancho entero.
///
/// Y lleva su separador explícito: las dos filas se quedaban pegadas sin línea
/// entre medias mientras el resto de la pantalla sí la llevaba.
///
/// Toda la fila es zona de toque (`opaque`, que es lo que hace que el toque no
/// se caiga por el hueco entre el texto y el interruptor).
class _FilaInterruptor extends StatelessWidget {
  const _FilaInterruptor(
    this.titulo, {
    required this.explicacion,
    required this.value,
    required this.onChanged,
  });

  final String titulo, explicacion;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => onChanged(!value),
      behavior: HitTestBehavior.opaque,
      child: Container(
        padding: const EdgeInsets.only(top: T.s3, bottom: T.s4),
        decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: T.gray200))),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: Text(titulo, style: T.body.copyWith(fontSize: 15, fontWeight: FontWeight.w600)),
                ),
                const SizedBox(width: T.s3),
                // `IgnorePointer`: el toque lo recoge la fila entera, arriba.
                // Sin esto el interruptor se lleva su propio toque y el mismo
                // clic contaría dos veces (encender y apagar) en el borde.
                IgnorePointer(
                  child: Transform.scale(scale: 0.85, child: Switch(value: value, onChanged: onChanged)),
                ),
              ],
            ),
            const SizedBox(height: 2),
            Text(explicacion, style: T.caption.copyWith(fontSize: 12, height: 1.35)),
          ],
        ),
      ),
    );
  }
}

/// Una fila de Ajustes que **hace algo aquí mismo** en vez de llevarte a otra
/// pantalla: cerrar sesión y eliminar la cuenta.
///
/// La diferencia con `SettingsRow` es justo la que hacía falta: **no lleva
/// chevron**. `SettingsRow` lo pinta siempre que haya `onTap`, y eso convertía
/// dos acciones terminales en algo con la misma pinta que "Términos y
/// condiciones".
///
/// `peligrosa` es para la que no se puede deshacer: fondo de aviso y rojo, para
/// que no se pulse por inercia bajando la lista.
class _FilaAccion extends StatelessWidget {
  const _FilaAccion(this.label, {required this.icono, required this.onTap, this.peligrosa = false});

  final String label;
  final IconData icono;
  final VoidCallback onTap;
  final bool peligrosa;

  @override
  Widget build(BuildContext context) {
    final color = peligrosa ? T.danger : T.gray700;
    return Semantics(
      button: true,
      label: label,
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: Container(
          height: 52,
          padding: const EdgeInsets.symmetric(horizontal: T.s4),
          decoration: BoxDecoration(
            color: peligrosa ? T.danger.withValues(alpha: 0.08) : T.gray50,
            borderRadius: T.brMd,
          ),
          child: Row(
            children: [
              Icon(icono, size: 19, color: color),
              const SizedBox(width: T.s3),
              Text(label, style: T.body.copyWith(fontSize: 15, fontWeight: FontWeight.w600, color: color)),
            ],
          ),
        ),
      ),
    );
  }
}

/// Quién ha pedido seguirte y aún no le has contestado.
///
/// Sólo se llena con el perfil PRIVADO puesto: con uno público el seguimiento
/// nace ya aceptado y no pasa por aquí. Aceptar deja ver tu contenido, y nada
/// más: no abre ninguna conversación (eso es la solicitud de mood, que va por
/// su lado).
class SolicitudesSeguimientoScreen extends ConsumerWidget {
  const SolicitudesSeguimientoScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.t;
    final solicitudes = ref.watch(solicitudesSeguimientoProvider).value ?? const <Seguimiento>[];
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            MHeader(back: true, title: t.followRequestsTitle, titleStyle: T.body.copyWith(fontSize: 18, fontWeight: FontWeight.w600)),
            Expanded(
              child: solicitudes.isEmpty
                  ? Center(
                      child: Padding(
                        padding: T.screenPad,
                        child: Text(t.followRequestsEmpty, style: T.caption, textAlign: TextAlign.center),
                      ),
                    )
                  : ListView.builder(
                      padding: T.screenPad,
                      itemCount: solicitudes.length,
                      itemBuilder: (_, i) => _FilaSolicitud(solicitudes[i]),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Una solicitud, con su nombre y sus dos botones.
///
/// El nombre se pide por `uid` porque la solicitud sólo guarda eso: guardar
/// dentro el nombre y la foto sería una copia que se queda vieja en cuanto la
/// persona se cambie cualquiera de las dos.
class _FilaSolicitud extends ConsumerWidget {
  const _FilaSolicitud(this.s);

  final Seguimiento s;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.t;
    final repo = ref.read(repoProvider);
    final ficha = ref.watch(fichaDeProvider(s.from)).value;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: T.s3),
      child: Row(
        children: [
          // La ficha se resuelve por uid (la solicitud sólo guarda eso, y
          // copiar dentro el nombre y la foto sería una copia que se queda
          // vieja). Mientras llega, el avatar sin inicial y el hueco del
          // nombre: antes se enseñaba el uid crudo, que no le dice nada a
          // nadie.
          // Sin aro: no consta que esta persona tenga ninguna historia
          // viva, y el aro es exactamente esa promesa. Ver el comentario largo
          // de la fila equivalente en `seguidores.dart`.
          MAvatar(ficha?.name ?? '', size: 44, ring: false, mood: ficha?.activeMood, photoUrl: urlFoto(ficha?.photoUrl)),
          const SizedBox(width: T.s3),
          Expanded(
            child: Text(ficha?.name ?? '', style: T.body.copyWith(fontSize: 14), maxLines: 1, overflow: TextOverflow.ellipsis),
          ),
          const SizedBox(width: T.s3),
          PrimaryButton(t.followRequestAccept, onTap: () => repo.aceptarSeguidor(s.from)),
          const SizedBox(width: T.s2),
          PrimaryButton(t.followRequestReject, color: T.gray100, textColor: T.ink,
              onTap: () => repo.rechazarSeguidor(s.from)),
        ],
      ),
    );
  }
}

/// Hoja del selector de idioma (S62).
///
/// Los nombres van **en su propio idioma** (`idiomasMoodi`, core/locale.dart):
/// poner "Francés" a quien no sabe castellano no ayuda a nadie. La primera
/// opción es seguir el del teléfono, que es el comportamiento por defecto.
Future<void> _elegirIdioma(BuildContext context, WidgetRef ref, Locale? actual) async {
  final t = context.t;
  final elegido = await showMSheet<Object>(context, (c) {
    Widget fila(String nombre, bool marcado, Object valor) => SettingsRow(
          nombre,
          icon: marcado ? Icons.check : null,
          onTap: () => Navigator.of(c).pop(valor),
        );
    return Padding(
      padding: T.screenPad,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Overline(t.settingsLanguage),
          // El centinela `#sistema` existe porque `pop(null)` no se distingue
          // de cerrar la hoja arrastrándola.
          fila(t.settingsLanguageSystem, actual == null, '#sistema'),
          for (final (loc, nombre) in idiomasMoodi)
            fila(nombre, actual?.languageCode == loc.languageCode, loc),
          const SizedBox(height: T.s4),
        ],
      ),
    );
  });
  if (elegido == null) return; // cerró la hoja sin elegir
  await ref.read(localeProvider.notifier).establecer(elegido is Locale ? elegido : null);
}

/// S63 · Notificaciones (preferencias)
class NotifPrefsScreen extends ConsumerWidget {
  const NotifPrefsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = ref.watch(prefsProvider).value ?? const NotifPrefs();
    final repo = ref.read(repoProvider);

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            MHeader(back: true, title: context.t.settingsNotifications, titleStyle: T.body.copyWith(fontSize: 18, fontWeight: FontWeight.w600)),
            Expanded(
              child: ListView(
                padding: T.screenPad,
                children: [
                  const SizedBox(height: T.s4),
                  Overline(context.t.notifPrefsWhen),
                  ToggleRow(context.t.notifPrefsIncoming, value: p.onIncoming, onChanged: (v) => repo.savePrefs(p.copyWith(onIncoming: v))),
                  ToggleRow(context.t.notifPrefsAccepted, value: p.onAccepted, onChanged: (v) => repo.savePrefs(p.copyWith(onAccepted: v))),
                  ToggleRow(context.t.notifPrefsMessage, value: p.onMessage, onChanged: (v) => repo.savePrefs(p.copyWith(onMessage: v))),
                  ToggleRow(context.t.notifPrefsExpiring, value: p.onExpiring, onChanged: (v) => repo.savePrefs(p.copyWith(onExpiring: v))),
                  const SizedBox(height: T.s6),
                  Overline(context.t.notifPrefsHow),
                  ToggleRow(context.t.notifPrefsSound, value: p.sound, onChanged: (v) => repo.savePrefs(p.copyWith(sound: v))),
                  ToggleRow(context.t.notifPrefsVibration, value: p.vibration, onChanged: (v) => repo.savePrefs(p.copyWith(vibration: v))),
                  const SizedBox(height: T.s6),
                  Overline(context.t.notifPrefsSchedule),
                  ToggleRow(
                    context.t.notifPrefsDndDay,
                    subtitle: context.t.notifPrefsDndDaySubtitle,
                    value: p.dndDay,
                    onChanged: (v) => repo.savePrefs(p.copyWith(dndDay: v)),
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

/// S64 · Usuarios bloqueados
class BlockedScreen extends ConsumerWidget {
  const BlockedScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(meProvider).value;
    if (me == null) return const SizedBox.shrink();
    final repo = ref.read(repoProvider);

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            MHeader(back: true, title: context.t.settingsBlockedUsers, titleStyle: T.body.copyWith(fontSize: 18, fontWeight: FontWeight.w600)),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
              child: Text(
                context.t.blockedNotice,
                style: T.caption.copyWith(fontWeight: FontWeight.w400),
              ),
            ),
            Expanded(
              child: me.blocked.isEmpty
                  ? EmptyState(
                      icon: Icons.block,
                      title: context.t.blockedEmptyTitle,
                      body: context.t.blockedEmptyBody,
                    )
                  : StreamBuilder<List<AppUser>>(
                      stream: repo.watchBlocked(me),
                      builder: (_, snap) {
                        final list = snap.data ?? const <AppUser>[];
                        return ListView.builder(
                          padding: T.screenPad,
                          itemCount: list.length,
                          itemBuilder: (_, i) {
                            final u = list[i];
                            return SizedBox(
                              height: T.hRow,
                              child: Row(
                                children: [
                                  MAvatar(u.name, size: 44, ring: false, photoUrl: urlFoto(u.photoUrl)),
                                  const SizedBox(width: T.s3),
                                  Expanded(child: Text(u.name, style: T.body.copyWith(fontSize: 16, fontWeight: FontWeight.w500))),
                                  GestureDetector(
                                    onTap: () async {
                                      try {
                                        await repo.unblock(u.uid);
                                      } catch (_) {
                                        if (context.mounted) showToast(context, context.t.toastUnblockError);
                                      }
                                    },
                                    child: Container(
                                      height: 34,
                                      padding: const EdgeInsets.symmetric(horizontal: 14),
                                      decoration: BoxDecoration(borderRadius: T.brFull, border: Border.all(color: T.gray200)),
                                      alignment: Alignment.center,
                                      child: Text(context.t.blockedUnblock, style: T.caption.copyWith(fontWeight: FontWeight.w600)),
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Comentarios dentro de la app (requisito de Google Play: mecanismo de envío
/// de comentarios sin salir de la app).
class FeedbackScreen extends ConsumerStatefulWidget {
  const FeedbackScreen({super.key});

  @override
  ConsumerState<FeedbackScreen> createState() => _FeedbackScreenState();
}

class _FeedbackScreenState extends ConsumerState<FeedbackScreen> {
  final _text = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ok = _text.text.trim().isNotEmpty;
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            MHeader(back: true, title: context.t.settingsHelp, titleStyle: T.body.copyWith(fontSize: 18, fontWeight: FontWeight.w600)),
            Expanded(
              child: ListView(
                padding: T.screenPad,
                children: [
                  const SizedBox(height: T.s4),
                  Text(context.t.feedbackTitle, style: T.title.copyWith(fontSize: 24, fontWeight: FontWeight.w700)),
                  const SizedBox(height: T.s2),
                  Text(context.t.feedbackSubtitle, style: T.body.copyWith(color: T.gray500)),
                  const SizedBox(height: T.s6),
                  MField(controller: _text, hint: context.t.feedbackHint, maxLines: 6, onChanged: (_) => setState(() {})),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
              child: PrimaryButton(
                context.t.feedbackSend,
                loading: _busy,
                onTap: ok
                    ? () async {
                        setState(() => _busy = true);
                        try {
                          final msg = _text.text.trim();
                          await ref.read(repoProvider).sendFeedback(msg.length > 2000 ? msg.substring(0, 2000) : msg);
                          if (context.mounted) {
                            showToast(context, context.t.toastFeedbackThanks);
                            Navigator.of(context).pop();
                          }
                        } catch (e) {
                          debugPrint('sendFeedback falló: $e');
                          if (context.mounted) {
                            showToast(context, context.t.toastFeedbackError);
                            setState(() => _busy = false);
                          }
                        }
                      }
                    : null,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// S65 · Eliminar cuenta
class DeleteAccountScreen extends ConsumerStatefulWidget {
  const DeleteAccountScreen({super.key});

  @override
  ConsumerState<DeleteAccountScreen> createState() => _DeleteAccountScreenState();
}

class _DeleteAccountScreenState extends ConsumerState<DeleteAccountScreen> {
  final _confirm = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _confirm.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // La palabra está traducida (DELETE / SUPPRIMER / ELIMINA…): compararla
    // con el literal castellano dejaría el botón muerto en los otros idiomas.
    final palabra = context.t.deleteConfirmWord;
    final ok = _confirm.text.trim().toUpperCase() == palabra.toUpperCase();

    Widget bullet(String text) => Padding(
          padding: const EdgeInsets.only(bottom: T.s3),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.close, size: 16, color: T.danger),
              const SizedBox(width: T.s2),
              Expanded(child: Text(text, style: T.body.copyWith(fontSize: 14))),
            ],
          ),
        );

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            MHeader(back: true, title: context.t.settingsDeleteAccount, titleStyle: T.body.copyWith(fontSize: 18, fontWeight: FontWeight.w600)),
            Expanded(
              child: ListView(
                padding: T.screenPad,
                children: [
                  const SizedBox(height: T.s4),
                  Text(context.t.deleteTitle, style: T.title.copyWith(fontSize: 24, fontWeight: FontWeight.w700)),
                  const SizedBox(height: T.s2),
                  Text(context.t.deleteSubtitle, style: T.body.copyWith(color: T.gray500)),
                  const SizedBox(height: T.s6),
                  bullet(context.t.deleteBulletProfile),
                  bullet(context.t.deleteBulletChats),
                  bullet(context.t.deleteBulletFindable),
                  const SizedBox(height: T.s4),
                  Text(context.t.deletePrompt(palabra), style: T.caption.copyWith(fontSize: 12, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 6),
                  // El placeholder NO puede ser la palabra pedida: parecía que
                  // el campo ya estaba relleno y el botón seguía apagado.
                  MField(controller: _confirm, hint: context.t.deleteInputHint, onChanged: (_) => setState(() {})),
                  const SizedBox(height: 8),
                  Text(
                    ok ? context.t.deleteReady : context.t.deleteNotReady,
                    style: T.caption.copyWith(fontSize: 12, color: ok ? T.pinkOn : T.gray500),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
              child: Column(
                children: [
                  PrimaryButton(
                    context.t.deleteButton,
                    color: T.danger,
                    loading: _busy,
                    onTap: ok
                        ? () async {
                            setState(() => _busy = true);
                            try {
                              await ref.read(repoProvider).deleteAccount();
                              // El Gate cambia a la bienvenida por debajo, pero
                              // estas pantallas siguen apiladas encima tapándola:
                              // sin esto te quedas mirando el spinner para siempre.
                              if (context.mounted) {
                                Navigator.of(context).popUntil((route) => route.isFirst);
                              }
                            } catch (e) {
                              debugPrint('deleteAccount falló: $e');
                              if (context.mounted) {
                                showToast(context, context.t.toastDeleteError);
                                setState(() => _busy = false);
                              }
                            }
                          }
                        : null,
                  ),
                  const SizedBox(height: T.s3),
                  GhostButton(context.t.commonCancel, onTap: () => Navigator.of(context).pop()),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ───────────────────────────────────────────────────────────────────────────
// Fotos del perfil e historias
//
// Cómo se ha entendido el encargo ("fotos tipo historia … y las fotos se verán
// en el perfil copiando exactamente el mismo significado"):
//
//  · Las **fotos de perfil** son la galería permanente. Se pueden subir varias,
//    se ven en el perfil propio y la que esté marcada como principal es el
//    avatar, que es lo que ven los demás en Cerca y en el chat.
//  · Las **historias** caducan a las 24 h como en Instagram, y quien las retira
//    es el servidor de verdad (`expireStories`), no el cliente escondiéndolas.
//    Caducar ya no es sinónimo de borrar: como se publica siempre con
//    `archivar: true`, al caducar se van a tu archivo privado. La purga sólo
//    borra lo que no está ni destacado ni archivado.
//  · "Que se sigan viendo en el perfil con el mismo significado" = **destacada**.
//    Una historia destacada, al caducar, deja de ser una historia viva (ya no
//    es novedad, ya no está en el anillo de "hay algo nuevo") pero **sigue en el
//    perfil como historia**: círculo, visor a pantalla completa, etiqueta de
//    destacada. No se convierte en una foto de galería más — eso le cambiaría el
//    significado, y era justo lo que pedía que no pasara.
//  · Y destacar es un **acto aparte**: publicar no destaca. Antes sí (el
//    apunte nacía con `destacada: true`) y cada historia publicada aparecía
//    sola en la fila de destacadas sin que nadie lo pidiera. Lo que se elige al
//    publicar es otra cosa, `archivar`: si al caducar se guarda en tu archivo
//    privado en vez de borrarse. Guardar no enseña; destacar sí. Ver `Foto`.
// ───────────────────────────────────────────────────────────────────────────

/// Pide una foto y la sube. Devuelve `true` si se subió algo.
///
/// Vive suelta (no dentro de un widget) porque la usan tres sitios: el "+" del
/// avatar en S61, el "+" de historias y el "+" de la galería.
Future<bool> anadirFoto(
  BuildContext context,
  WidgetRef ref, {
  required bool historia,
  bool principal = false,
}) async {
  final t = context.t;
  // La hoja y sus dos ramas viven en UN sitio (`pedirFoto`), no aquí: ver ahí
  // por qué dejaron de estar escritas dos veces.
  var elegida = await pedirFoto(context);
  if (elegida == null || !context.mounted) return false;

  // ── Editor de historia ────────────────────────────────────────────────
  // Sólo en historias: una foto de perfil no lleva texto ni música encima.
  // El editor devuelve la foto YA APLANADA (con el texto, los stickers y el
  // dibujo pintados dentro), la música y la descripción. Cancelarlo cancela la
  // historia entera: a diferencia del buscador de música de antes, aquí ya no
  // hay "seguir sin"; el botón de volver es el de volver.
  MusicaElegida? musica;
  // El editor ya no pide descripción: el texto de una historia se pone con el
  // botón Aa, encima de la imagen, con su fuente, su color y su sitio. Un
  // campo aparte hacía la misma función peor. Se publica sin frase.
  const frase = '';
  // Con qué mood se publica lo decide el editor, no esta pantalla. Lo que ya
  // no decide NADIE es si la historia "se queda": ese interruptor se ha
  // quitado (ver `abrirEditorHistoria`). Una historia dura 24 h y luego va a tu
  // archivo; destacarla es meterla a mano en una carpeta, después.
  Mood? moodElegido;
  List<AppUser> etiquetados = const [];
  if (historia) {
    if (!context.mounted) return false;
    final edicion = await abrirEditorHistoria(context, elegida);
    if (edicion == null) return false;
    elegida = edicion.foto;
    musica = edicion.musica;
    // El editor pregunta el mood al publicar, con la hoja de moods de siempre.
    // Si se cerró sin elegir, vale el que ya llevabas puesto.
    moodElegido = edicion.mood;
    etiquetados = edicion.etiquetados;
  }
  if (!context.mounted) return false;

  showToast(context, t.toastUploadingPhoto);
  final repo = ref.read(repoProvider);
  try {
    if (historia) {
      // La foto se publica CON un mood, como pide el handoff (S71). Desde el
      // perfil no se pregunta: va la que está puesta ahora, que es la verdad
      // del momento en que se sube. Sin mood puesto, la foto va sin chip.
      final fotoId = await repo.publicarHistoria(
        elegida,
        // Aquí NO se pasa `destacada`: publicar no destaca, y
        // `publicarHistoria` ya no acepta ese parámetro.
        mood: moodElegido ?? ref.read(meProvider).value?.activeMood,
        frase: frase,
        musicaTitulo: musica?.titulo,
        musicaUrl: musica?.url,
        musicaInicio: musica?.inicio ?? 0,
        musicaDuracion: musica?.duracion ?? 0,
      );
      // Las etiquetas del editor, si las hubo. Igual que al publicar desde la
      // cámara: DESPUÉS de la historia y aparte, para que un fallo aquí no se
      // lleve por delante la foto.
      final marcados = etiquetados;
      if (fotoId != null && marcados.isNotEmpty) {
        await repo.etiquetar(fotoId, marcados.map((u) => u.uid));
      }
    } else {
      await repo.subirFotoPerfil(elegida, principal: principal);
    }
    if (context.mounted) {
      showToast(context, historia ? t.toastStoryPublished : t.toastPhotoAdded);
    }
    return true;
  } on FotoError catch (e) {
    if (context.mounted) showToast(context, mensajeFotoError(t, e));
  } on MoodSoloAdultos {
    // Menor con fiesta/after o alcohol en la frase (`core/menores.dart`).
    if (context.mounted) showToast(context, t.moodSoloAdultos);
  } catch (e) {
    debugPrint('subida de foto fallida: $e');
    if (context.mounted) showToast(context, t.toastPhotoUploadError);
  }
  return false;
}

/// Escucha las fotos de alguien **una sola vez** por pantalla y se las pasa a
/// los bloques que las pintan. Sin esto, cada sección abriría su propia
/// suscripción a la misma consulta de Firestore.
class FotosDe extends ConsumerStatefulWidget {
  const FotosDe({super.key, required this.uid, required this.builder});

  final String uid;
  final Widget Function(BuildContext, List<Foto>) builder;

  @override
  ConsumerState<FotosDe> createState() => _FotosDeState();
}

class _FotosDeState extends ConsumerState<FotosDe> {
  // El stream se guarda una vez y no se rehace en cada `build`: la ficha se
  // reconstruye cada vez que cambia un provider (corazón, chats, solicitudes)
  // y con el stream creado en el build se resuscribiría a Firestore en cada
  // toque.
  late final Stream<List<Foto>> _fotos = ref.read(repoProvider).watchFotos(widget.uid);

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<Foto>>(
      stream: _fotos,
      builder: (c, snap) => widget.builder(c, snap.data ?? const <Foto>[]),
    );
  }
}

/// Las que se quedan en el perfil: historias marcadas como destacadas, vivan o
/// no. Primero las vivas (lo de ahora) y detrás las guardadas, como en el board.
List<Foto> destacadasDe(List<Foto> todas) {
  final d = todas.where((f) => f.esHistoria && f.destacada).toList();
  return [...d.where((f) => f.viva), ...d.where((f) => !f.viva)];
}

/// Las fotos de hoy: historias todavía vivas. A las 24 h dejan de estar vivas y
/// desaparecen de aquí, pero **ya no se borran**: desde que publicar escribe
/// siempre `archivar: true`, `expireStories` las manda al archivo privado. Sólo
/// borra de verdad las que no están ni destacadas ni archivadas, que a día de
/// hoy son únicamente las publicadas antes de ese cambio. Y quien las quita de
/// en medio es el servidor, no el cliente escondiéndolas (ver `Foto.viva`).
List<Foto> deHoyDe(List<Foto> todas) => todas.where((f) => f.viva).toList();

/// Cabecera de sección: overline a la izquierda y, si hay, una nota a la
/// derecha ("Duran 24 h").
class _CabeceraSeccion extends StatelessWidget {
  const _CabeceraSeccion(this.titulo, {this.nota});

  final String titulo;
  final String? nota;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, T.s3),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            // TÍTULO DE VERDAD, no un rótulo en versalitas. En la maqueta
            // "Destacadas" y "Tus fotos de hoy" pesan lo mismo que un titular:
            // son las dos secciones del perfil, no dos etiquetas de campo. Con
            // `overline` en mayúsculas quedaban por debajo de la nota gris de
            // al lado, que es sólo una aclaración.
            Flexible(
              child: Text(
                titulo,
                style: T.heading.copyWith(fontSize: 18, fontWeight: FontWeight.w700, letterSpacing: -0.3),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            if (nota != null) ...[
              const SizedBox(width: T.s3),
              Text(nota!, style: T.caption.copyWith(fontSize: 13)),
            ],
          ],
        ),
      );
}

/// Fila horizontal de **historias destacadas** (S30 y S60).
///
/// `propio` sólo añade el círculo "Nueva": lo que ve el otro tiene que ser
/// exactamente lo que veo yo, menos los botones.
///
/// S·Highlights: además de las destacadas sueltas de siempre, se enseñan los
/// **destacados agrupados** con nombre y portada propia (`Destacado`, estilo
/// Instagram). Agrupar es una capa encima del archivo de siempre: un destacado
/// sólo referencia `fotoIds` que ya son historias con `destacada: true`, así
/// que la foto sigue viva en el perfil aunque se saque del grupo o se borre el
/// grupo entero. Lo que no está en ningún grupo se sigue viendo suelto, como
/// hasta ahora — nada desaparece por no estar organizado.
class HistoriasDestacadas extends ConsumerWidget {
  /// Ancho de cada tarjeta. **96 y no 78** (21-ago-2026, "en las destacadas
  /// hazlo un poco más grande porfa"). Un poco: a 420 px de pantalla siguen
  /// entrando TRES enteras y se asoma la cuarta, que es lo que hace que la
  /// fila se lea como fila y no como una sola tarjeta que hay que arrastrar.
  /// Y con 96 el nombre completo empieza a caber, que era la otra queja
  /// ("Conc…" por "Conciertos").
  const HistoriasDestacadas({super.key, required this.uid, required this.fotos, this.pool, this.propio = false, this.size = 96});

  final String uid;

  /// Lo que se PINTA en la fila: las historias destacadas (sueltas o dentro de
  /// un grupo). No vale para elegir al crear un destacado, porque una historia
  /// recién publicada todavía no está destacada.
  final List<Foto> fotos;

  /// De dónde se ELIGE al crear o editar un destacado: todas las historias del
  /// usuario, vivas o caducadas. `null` = las mismas que se pintan (lo que
  /// hacía antes). Ver `crearDestacadoDesdeCero`.
  final List<Foto>? pool;
  final bool propio;
  final double size;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(meProvider).value;
    final albumes = propio ? (ref.watch(destacadosDeProvider(uid)).value ?? const <Destacado>[]) : const <Destacado>[];
    // Los archivados siguen "ocupando" sus fotos (no vuelven a la fila de
    // sueltas) pero no se pintan: es lo que distingue archivar de borrar.
    final visibles = albumes.where((a) => !a.archivada).toList();
    final porId = {for (final f in fotos) f.id: f};
    final enAlbum = <String>{for (final a in albumes) ...a.fotoIds};
    final sueltas = fotos.where((f) => !enAlbum.contains(f.id)).toList();
    final elegibles = pool ?? fotos;
    final vacia = fotos.isEmpty && visibles.isEmpty;

    // En la ficha AJENA, sin nada que enseñar no hay sección: ni cabecera ni
    // hueco. En el perfil PROPIO la sección se queda aunque esté vacía, porque
    // el "+" es la puerta para crear el primer destacado: escondiéndolo, la
    // única vía era mantener pulsada una historia ya publicada, y quien no
    // tiene ninguna se quedaba sin salida.
    if (!propio && vacia) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // La pista sólo en el perfil propio y sólo si hay algo que mantener
        // pulsado: en la ficha ajena no lo hay, y con la fila vacía la pista
        // señalaría a un sitio donde no hay nada.
        // La nota decia <<Toca (lapiz) para editar>> encima de tus
        // destacadas. Fuera, por encargo. Y de paso sobraba: el lapiz
        // esta en la propia tarjeta, asi que el rotulo explicaba con
        // palabras un boton que ya se ve.
        _CabeceraSeccion(context.t.sectionHighlightsShort),
        SizedBox(
          // 3:4 y sin rótulo debajo: el título va DENTRO de la tarjeta.
          height: size * 4 / 3,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: T.screenPad,
            children: [
              if (propio)
                // El "+" de esta fila crea un DESTACADO a partir de historias
                // ya publicadas; no publica una historia nueva (eso es el "+"
                // de "Tus fotos de hoy" y el del avatar). Antes llamaba a
                // `anadirFoto`, que es otra cosa.
                _TarjetaDestacada(
                  nueva: true,
                  ancho: size,
                  titulo: context.t.storyNew,
                  onTap: () => crearDestacadoDesdeCero(context, ref, uid, elegibles),
                ),
              for (final a in visibles)
                _TarjetaDestacada(
                  ancho: size,
                  titulo: a.nombre,
                  portada: portadaDe(a, porId),
                  onTap: () {
                    final fs = [for (final id in a.fotoIds) if (porId[id] != null) porId[id]!];
                    if (fs.isEmpty) {
                      showToast(context, context.t.highlightEmptyHint);
                      return;
                    }
                    // La carpeta se REPRODUCE: el visor de historias de
                    // siempre, con una barrita por foto y paso automático. La
                    // cabecera lleva el nombre del destacado y su portada, que
                    // es lo que le da sentido de carpeta.
                    abrirHistoriasDelPerfil(
                      context,
                      fs,
                      0,
                      autor: a.nombre,
                      autorFoto: portadaDe(a, porId),
                      autorMood: me?.activeMood,
                      autorMoodPropio: me?.activeMoodPropio,
                      propia: propio,
                    );
                  },
                  onLongPress: propio ? () => menuDestacado(context, ref, a, fotos, elegibles) : null,
                ),
              for (var i = 0; i < sueltas.length; i++)
                _TarjetaDestacada(
                  ancho: size,
                  titulo: sueltas[i].frase.isNotEmpty
                      ? sueltas[i].frase
                      : (sueltas[i].mood?.etiqueta(context.t) ?? context.t.sectionHighlights),
                  portada: urlFoto(sueltas[i].url),
                  // Una destacada suelta es una carpeta de una sola foto: se
                  // abre en el MISMO visor que las agrupadas, no en una
                  // pantalla de gestión aparte. Quitar de destacadas y borrar
                  // siguen a un toque largo (`menuHistoria`) y dentro del
                  // visor, deslizando hacia arriba.
                  onTap: () => abrirHistoriasDelPerfil(
                    context,
                    sueltas,
                    i,
                    autor: me?.name ?? '',
                    autorFoto: urlFoto(me?.photoUrl),
                    autorMood: me?.activeMood,
                    autorMoodPropio: me?.activeMoodPropio,
                    propia: propio,
                  ),
                  onLongPress: propio ? () => menuHistoria(context, ref, sueltas[i]) : null,
                ),
            ],
          ),
        ),
      ],
    );
  }
}


/// Menú de opciones al **mantener pulsado** un destacado del perfil propio:
/// editar, archivar, borrar y **enviarlo a un chat o a un grupo de moodi**.
///
/// **Ya no hay «Copiar enlace», ni «Mostrar código QR», ni «Compartir en...»**
/// (21-ago-2026, decisión del dueño). moodi no tiene páginas web: no existe
/// ningún `moodi.app/d/<uid>/<id>` que nadie pueda abrir —el dominio ni
/// siquiera resuelve—, así que esos tres botones repartían una dirección que
/// no llevaba a ninguna parte. Y aunque la hubiera: un enlace se reenvía a
/// cualquiera, mientras que aquí quién puede ver a quién depende de que os
/// sigáis y de que estéis cerca. Compartir es mandarlo DENTRO de moodi.
///
/// `pool` son las destacadas que se pintan y `elegibles` todas las historias
/// entre las que se puede elegir al editarlo; sin `elegibles` se usa `pool`.
Future<void> menuDestacado(BuildContext context, WidgetRef ref, Destacado d, List<Foto> pool, [List<Foto>? elegibles]) async {
  final t = context.t;
  final accion = await showMSheet<String>(
    context,
    (c) => Padding(
      padding: T.screenPad,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Overline(d.nombre),
          SettingsRow(t.highlightEditTitle, icon: Icons.edit_outlined, onTap: () => Navigator.of(c).pop('editar')),
          SettingsRow(t.highlightArchive, icon: Icons.archive_outlined, onTap: () => Navigator.of(c).pop('archivar')),
          SettingsRow(t.highlightDelete, icon: Icons.delete_outline, color: T.danger, onTap: () => Navigator.of(c).pop('borrar')),
          SettingsRow(t.highlightSendTo, icon: Icons.send_outlined, onTap: () => Navigator.of(c).pop('enviar')),
          const SizedBox(height: T.s3),
        ],
      ),
    ),
  );
  if (accion == null || !context.mounted) return;
  switch (accion) {
    case 'editar':
      await editarDestacado(context, ref, d, elegibles ?? pool);
    case 'archivar':
      await _archivarDestacado(context, ref, d);
    case 'borrar':
      await _borrarDestacadoDesdeMenu(context, ref, d);
    case 'enviar':
      await _enviarDestacado(context, ref, d);
  }
}

Future<void> _archivarDestacado(BuildContext context, WidgetRef ref, Destacado d) async {
  final t = context.t;
  try {
    await ref.read(repoProvider).archivarDestacado(d.id, true);
    if (context.mounted) showToast(context, t.toastHighlightArchived);
  } catch (e) {
    debugPrint('no se pudo archivar el destacado: $e');
    if (context.mounted) showToast(context, t.toastHighlightError);
  }
}

Future<void> _borrarDestacadoDesdeMenu(BuildContext context, WidgetRef ref, Destacado d) async {
  final t = context.t;
  try {
    await ref.read(repoProvider).borrarDestacado(d.id);
    if (context.mounted) showToast(context, t.toastHighlightDeleted);
  } catch (e) {
    debugPrint('no se pudo borrar el destacado: $e');
    if (context.mounted) showToast(context, t.toastHighlightError);
  }
}

/// Manda el destacado a un chat o a un grupo de moodi, **sin ningún enlace**.
///
/// El mensaje sólo dice qué destacado es; quien lo recibe lo abre desde el
/// perfil, que es donde ya se comprueba si puede verlo. Antes iba con una URL
/// dentro (`moodi.app/d/...`) que no abría nada y que, además, se podía
/// reenviar a quien no debería llegar.
///
/// Los destinos son **la gente y los grupos con los que ya puedes hablar**: no
/// hay contactos "de fuera" en moodi, así que la lista sale de los mismos
/// chats (`chatsProvider`) y grupos (`gruposProvider`) de siempre. Eso respeta
/// los permisos que ya existen sin comprobar nada aparte.
Future<void> _enviarDestacado(BuildContext context, WidgetRef ref, Destacado d) async {
  final t = context.t;
  final chats = ref.read(chatsProvider).value ?? const <Chat>[];
  final grupos = ref.read(gruposProvider).value ?? const <Grupo>[];
  if (chats.isEmpty && grupos.isEmpty) {
    showToast(context, t.highlightSendToEmpty);
    return;
  }
  // (id del destino, ¿es un grupo?)
  final destino = await showMSheet<(String, bool)>(context, (c) {
    return Padding(
      padding: T.screenPad,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Overline(t.highlightSendTo),
          // Con muchos chats y grupos la hoja se salía de la pantalla: la
          // lista va en su propio hueco con tope y se desliza dentro.
          Flexible(
            child: ListView(
              shrinkWrap: true,
              children: [
                for (final ch in chats)
                  SettingsRow(ch.otherName, icon: Icons.person_outline, onTap: () => Navigator.of(c).pop((ch.id, false))),
                for (final g in grupos)
                  SettingsRow(g.nombre, icon: Icons.group_outlined, onTap: () => Navigator.of(c).pop((g.id, true))),
              ],
            ),
          ),
          const SizedBox(height: T.s2),
        ],
      ),
    );
  });
  if (destino == null || !context.mounted) return;
  final texto = t.highlightSendMessage(d.nombre);
  try {
    if (destino.$2) {
      await ref.read(repoProvider).enviarAGrupo(destino.$1, texto);
    } else {
      // El modo va sellado con el de la conversación: las reglas rechazan un
      // mensaje "fijo" en un hilo temporal, y este envío se quedaba fuera.
      final ch = chats.firstWhere((c) => c.id == destino.$1);
      await ref.read(repoProvider).sendMessage(ch.id, texto, mode: ch.mode);
    }
    if (context.mounted) showToast(context, t.toastHighlightSent);
  } catch (e) {
    debugPrint('no se pudo enviar el destacado: $e');
    if (context.mounted) showToast(context, t.toastHighlightError);
  }
}

/// Abre el destacado para gestionarlo: nombre, portada y qué historias lleva.
/// A PANTALLA COMPLETA (`EditarDestacadoScreen`, ver
/// `screens/editar_destacado_screen.dart`) — antes era una hoja, pero con dos
/// pestañas ("Seleccionado" / "Historias") no cabía cómoda a media pantalla.
/// Devuelve cuando se cierra; no hace falta que diga qué pasó porque los
/// providers ya se refrescan solos. Borrar y archivar viven ahora en el menú
/// de `menuDestacado`, no aquí.
///
/// `pool` es de dónde se puede elegir: todas las historias destacadas
/// (sueltas o ya en otro grupo — una misma historia puede estar en varios
/// destacados, como en Instagram).
Future<void> editarDestacado(BuildContext context, WidgetRef ref, Destacado d, List<Foto> pool) async {
  await Navigator.of(context).push(MaterialPageRoute(builder: (_) => EditarDestacadoScreen(destacado: d, pool: pool)));
}

/// Crea un destacado **desde cero**: es lo que hace el círculo "+" de la fila
/// de destacadas del perfil propio.
///
/// Dos pasos, como en los diseños: primero "Añadir al contenido"
/// (`NuevoDestacadoScreen`, rejilla de 3 con casilla y "Siguiente") y después
/// la MISMA pantalla de edición de siempre (`EditarDestacadoScreen`) partiendo
/// de un destacado nuevo y vacío, para ponerle nombre y portada. No se duplica
/// la pantalla: un destacado sin `id` es "todavía sin guardar" y esa pantalla
/// lo crea al pulsar "Listo".
///
/// El `pool` son TODAS las historias del usuario, también las caducadas del
/// archivo: un destacado existe justo para sobrevivir a las 24 h, así que
/// ofrecer sólo las de hoy lo dejaría inservible al día siguiente.
Future<void> crearDestacadoDesdeCero(BuildContext context, WidgetRef ref, String uid, List<Foto> pool) async {
  await Navigator.of(context).push(MaterialPageRoute(
    builder: (_) => NuevoDestacadoScreen(
      uid: uid,
      pool: pool,
      onPublicarHistoria: () => anadirFoto(context, ref, historia: true),
    ),
  ));
}

/// Añade una historia (ya destacada) a un destacado con nombre: a uno que ya
/// exista, o a uno nuevo que se crea con sólo el nombre. Es la puerta de
/// entrada al agrupado desde el menú de la propia foto.
Future<void> agregarADestacado(BuildContext context, WidgetRef ref, Foto f) async {
  final t = context.t;
  final repo = ref.read(repoProvider);
  final albumes = ref.read(destacadosDeProvider(f.userId)).value ?? const <Destacado>[];

  final elegido = await showMSheet<String>(context, (c) {
    return Padding(
      padding: T.screenPad,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Overline(t.highlightAddTitle),
          for (final a in albumes)
            SettingsRow(a.nombre, icon: Icons.bookmark_border, onTap: () => Navigator.of(c).pop(a.id)),
          SettingsRow(t.highlightNewOne, icon: Icons.add_circle_outline, onTap: () => Navigator.of(c).pop('__nuevo__')),
          const SizedBox(height: T.s2),
        ],
      ),
    );
  });
  if (elegido == null || !context.mounted) return;

  if (elegido == '__nuevo__') {
    final ctrl = TextEditingController();
    final nombre = await showMSheet<String>(context, (c) {
      return Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(c).bottom),
        child: Padding(
          padding: T.screenPad,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(t.highlightNewTitle, style: T.title.copyWith(fontWeight: FontWeight.w700)),
              const SizedBox(height: T.s3),
              MField(controller: ctrl, hint: t.highlightNameHint),
              const SizedBox(height: T.s4),
              PrimaryButton(t.commonSave, onTap: () => Navigator.of(c).pop(ctrl.text.trim())),
              const SizedBox(height: T.s2),
              GhostButton(t.commonCancel, onTap: () => Navigator.of(c).pop()),
            ],
          ),
        ),
      );
    });
    ctrl.dispose();
    if (nombre == null || nombre.isEmpty || !context.mounted) return;
    try {
      await repo.crearDestacado(nombre, [f.id]);
      if (context.mounted) showToast(context, t.toastHighlightSaved);
    } catch (e) {
      debugPrint('no se pudo crear el destacado: $e');
      if (context.mounted) showToast(context, t.toastHighlightError);
    }
    return;
  }

  final album = albumes.where((a) => a.id == elegido).firstOrNull;
  if (album == null) return;
  if (album.fotoIds.contains(f.id)) {
    showToast(context, t.toastHighlightAlready);
    return;
  }
  try {
    await repo.actualizarFotosDestacado(elegido, [...album.fotoIds, f.id]);
    if (context.mounted) showToast(context, t.toastHighlightSaved);
  } catch (e) {
    debugPrint('no se pudo actualizar el destacado: $e');
    if (context.mounted) showToast(context, t.toastHighlightError);
  }
}

/// **Fotos de hoy**: las historias vivas. En el perfil propio en rejilla de 3
/// con el hueco "Subir" (S60); en el ajeno, tiras de 96×120 (S30).
class FotosDeHoy extends ConsumerWidget {
  /// `titulo` es opcional: sin él se usa el del perfil propio ("Tus fotos de
  /// hoy"); la ficha ajena pasa el suyo. No puede tener valor por defecto en el
  /// constructor porque depende del idioma.
  /// **Quién publicó estas historias.** No es un adorno de la cabecera del
  /// visor: era un FALLO. La rama ajena abría el visor con `me?.name`, o sea
  /// con el nombre de QUIEN MIRA, así que en la ficha de otra persona sus
  /// historias salían firmadas por ti. Sin estos datos la rejilla sólo vale
  /// para el perfil propio, y por eso llegó a haber una copia entera de esta
  /// pieza en la ficha ajena.
  ///
  /// `null` = las mías (perfil propio): se cogen de `meProvider`.
  const FotosDeHoy({
    super.key,
    required this.fotos,
    this.propio = false,
    this.titulo,
    this.autor,
    this.autorFoto,
    this.autorMood,
    this.autorMoodPropio,
  });

  final List<Foto> fotos;
  final bool propio;
  final String? titulo;
  final String? autor, autorFoto;
  final Mood? autorMood;
  final MoodPropio? autorMoodPropio;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!propio && fotos.isEmpty) return const SizedBox.shrink();
    final me = ref.watch(meProvider).value;

    // Una historia de hoy se abre como historia que es: el visor de siempre, a
    // pantalla completa y con las barritas. Da igual que esté destacada o no —
    // la pantalla de gestión que había antes enseñaba "Quitar de destacadas"
    // en historias que ni siquiera lo estaban.
    // De quién son estas historias. Lo que llegue por parámetro manda; sólo si
    // no llega nada se cae a mi ficha, que es lo correcto en el perfil propio y
    // lo único que había antes — de ahí que en la ficha ajena saliera mi
    // nombre sobre las historias de otra persona.
    final quien = autor ?? me?.name ?? '';
    final quienFoto = autorFoto ?? urlFoto(me?.photoUrl);
    final quienMood = autorMood ?? (autor == null ? me?.activeMood : null);
    final quienMoodPropio = autorMoodPropio ?? (autor == null ? me?.activeMoodPropio : null);

    void abrir(int i) => abrirHistoriasDelPerfil(
          context,
          fotos,
          i,
          autor: quien,
          autorFoto: quienFoto,
          autorMood: quienMood,
          autorMoodPropio: quienMoodPropio,
          propia: propio,
        );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _CabeceraSeccion(titulo ?? context.t.sectionPhotosToday, nota: context.t.photosTodayNote),
        if (propio)
          Padding(
            padding: T.screenPad,
            child: GridView.count(
              // DOS columnas, no tres. A 420 px de ancho, con tres la baldosa
              // se queda en 128 px y la pastilla del mood ("Quiero conocer
              // gente") entra encogida hasta no leerse. Con dos, la foto manda
              // y el mood se lee entero.
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              childAspectRatio: 3 / 4,
              mainAxisSpacing: T.s3,
              crossAxisSpacing: T.s3,
              children: [
                for (var i = 0; i < fotos.length; i++)
                  _FotoDeHoy(
                    foto: fotos[i],
                    onTap: () => abrir(i),
                    onLongPress: () => menuHistoria(context, ref, fotos[i]),
                    // Sólo se usa en las historias antiguas, que no guardaron
                    // su mood: el respaldo es el mood de QUIEN LAS PUBLICÓ.
                    autorMood: quienMood,
                    autorMoodPropio: quienMoodPropio,
                  ),
                _CuadroSubir(onTap: () => anadirFoto(context, ref, historia: true)),
              ],
            ),
          )
        else
          SizedBox(
            height: 120,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: T.screenPad,
              itemCount: fotos.length,
              separatorBuilder: (_, _) => const SizedBox(width: T.s2),
              itemBuilder: (_, i) => SizedBox(
                width: 96,
                child: _FotoDeHoy(
                  foto: fotos[i],
                  onTap: () => abrir(i),
                  // La chapita del tiempo también aquí: una historia dura 24 h
                  // sea de quien sea, y esconderlo en la ficha ajena era la
                  // razón por la que hacía falta otra rejilla.
                  autorMood: quienMood,
                  autorMoodPropio: quienMoodPropio,
                ),
              ),
            ),
          ),
      ],
    );
  }
}


/// Abre el VISOR DE HISTORIAS de siempre (`screens/historia.dart`) sobre unas
/// cuantas fotos del perfil: a pantalla completa, con una barrita por foto
/// arriba y pasando sola de una a la siguiente.
///
/// Es lo que se usa al tocar cualquier burbuja de destacadas —una carpeta o una
/// suelta—, porque el modelo mental es ése: cada burbuja es una carpeta con tus
/// historias, y abrirla las REPRODUCE.
///
/// Antes había aquí una pantalla PROPIA para las historias propias (`VisorFotos`:
/// la foto encajada en medio, cabecera "Historia · 23 h" y botones de "Quitar de
/// destacadas" y "Eliminar" debajo). Se ha borrado, no desactivado: tocar una
/// historia tuya tiene que llevar exactamente al mismo sitio que tocar la de otra
/// persona. Las acciones de gestión viven en el toque largo y, dentro del visor,
/// en el panel que sale al deslizar hacia arriba (`historia.dart`).
void abrirHistoriasDelPerfil(
  BuildContext context,
  List<Foto> fotos,
  int i, {
  required String autor,
  String? autorFoto,
  Mood? autorMood,
  MoodPropio? autorMoodPropio,
  bool propia = true,
}) {
  if (fotos.isEmpty) return;
  abrirVisorHistoria(
    context,
    diapositivas: [for (final f in fotos) DiapositivaHistoria.deFoto(f)],
    inicial: i.clamp(0, fotos.length - 1),
    autor: autor,
    autorFoto: autorFoto,
    autorMood: autorMood,
    autorMoodPropio: autorMoodPropio,
    propia: propia,
  );
}

/// Borra una foto y avisa. Suelta porque la usan el visor y el menú de la
/// pulsación larga, y el aviso de error tiene que ser el mismo en los dos.
Future<bool> borrarFotoConAviso(BuildContext context, WidgetRef ref, Foto f) async {
  try {
    await ref.read(repoProvider).borrarFoto(f);
    if (context.mounted) showToast(context, context.t.toastPhotoDeleted);
    return true;
  } catch (e) {
    debugPrint('no se pudo borrar la foto: $e');
    if (context.mounted) showToast(context, context.t.toastPhotoDeleteError);
    return false;
  }
}

/// Destaca o quita de destacadas una historia YA PUBLICADA. Devuelve `true` si
/// algo cambió.
///
/// Vive suelta porque la usan tres sitios (el menú del círculo, el de la
/// rejilla y el visor) y sobre todo porque la parte delicada no puede quedar
/// duplicada: **quitar de destacadas una historia que ya caducó no la desmarca,
/// la borra**, y eso hay que avisarlo antes.
///
/// El porqué de borrar: al caducar, `expireStories` le quita el `expiresAt` a
/// la destacada — es lo que la saca de la purga y la deja en el perfil. Si
/// además se pudiera poner `destacada: false`, el apunte quedaría sin caducidad
/// y sin destacar: fuera de la consulta de la purga, o sea eterno e invisible,
/// con su fichero ocupando sitio. Las reglas de Firestore ya no lo permiten
/// (sólo se toca `destacada` mientras la historia está viva), así que la única
/// salida honesta es la que dice el aviso: se pierde para siempre.
///
/// **Salvo que esté en el archivo** (`archivar`, elegido al publicarla). Ahí no
/// hay nada irreversible que avisar: el apunte no depende de `destacada` para
/// existir, así que quitarla de destacadas la devuelve al archivo y ya está.
/// Y por el mismo motivo se puede destacar una caducada que esté archivada: no
/// se rescata nada de la purga, ya estaba fuera por decisión del usuario — es
/// justo lo que hace falta para poder montar carpetas de destacados con
/// historias de días pasados.
Future<bool> cambiarDestacada(BuildContext context, WidgetRef ref, Foto f) async {
  final t = context.t;
  final repo = ref.read(repoProvider);
  if (!f.esHistoria) return false;
  // Destacar una historia caducada que NO está archivada la resucitaría a
  // posteriori (y las reglas lo rechazan). No debería llegar aquí: una caducada
  // así ya no existe, la borró la purga.
  if (!f.viva && !f.destacada && !f.archivar) return false;

  if (f.destacada && !f.viva && !f.archivar) {
    if (!await _confirmarPerderDestacada(context)) return false;
    if (!context.mounted) return false;
    final ok = await borrarFotoConAviso(context, ref, f);
    // El aviso genérico de "Foto eliminada" se queda corto aquí: lo que acaba
    // de pasar es que se ha perdido para siempre, y así se dice.
    if (ok && context.mounted) showToast(context, t.toastStoryRemovedForever);
    return ok;
  }

  final nueva = !f.destacada;
  try {
    await repo.setDestacada(f, nueva);
  } catch (e) {
    debugPrint('no se pudo cambiar destacada: $e');
    if (context.mounted) showToast(context, t.toastStoryHighlightError);
    return false;
  }
  if (context.mounted) showToast(context, nueva ? t.toastStoryKept : t.toastStoryWillExpire);
  return true;
}

/// Hoja de confirmación de lo irreversible: quitar de destacadas una historia
/// que ya caducó. No es un toast ni un "deshacer": una vez borrada no vuelve,
/// así que se pregunta antes y con el botón en rojo.
Future<bool> _confirmarPerderDestacada(BuildContext context) async {
  final t = context.t;
  final r = await showMSheet<bool>(
    context,
    (c) => Padding(
      padding: T.screenPad,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(t.storyRemoveForeverTitle, style: T.title),
          const SizedBox(height: T.s2),
          Text(t.storyRemoveForeverBody, style: T.body.copyWith(fontSize: 15, color: T.gray500)),
          const SizedBox(height: T.s5),
          PrimaryButton(t.storyRemoveForeverConfirm, color: T.danger, onTap: () => Navigator.of(c).pop(true)),
          const SizedBox(height: T.s3),
          GhostButton(t.commonCancel, onTap: () => Navigator.of(c).pop(false)),
        ],
      ),
    ),
  );
  return r ?? false;
}

/// Menú de la historia al **mantener pulsada** su foto, que es el gesto de
/// Instagram: se destaca y se quita de destacadas desde la propia foto, sin
/// abrir el visor. Sólo sale en el perfil propio (`propio`), porque sólo el
/// dueño puede tocarlo — y las reglas lo comprueban aparte, no basta con
/// esconder el menú.
Future<void> menuHistoria(BuildContext context, WidgetRef ref, Foto f) async {
  final t = context.t;
  final accion = await showMSheet<String>(
    context,
    (c) => Padding(
      padding: T.screenPad,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Overline(t.storyMenuTitle),
          SettingsRow(
            f.destacada ? t.storyUnhighlight : t.storyHighlight,
            icon: f.destacada ? Icons.star : Icons.star_border,
            // Si ya caducó, quitarla es borrarla: se dice aquí, ANTES de tocar,
            // y la fila va en rojo para que no parezca un interruptor más.
            // Pero SÓLO si no está archivada: desde que publicar guarda siempre
            // en el archivo (`archivar: true`), quitar de destacadas devuelve la
            // historia al archivo en vez de borrarla, y el aviso rojo mentía —
            // asustaba con algo irreversible que no iba a pasar. La condición
            // tiene que ser la misma que decide el borrado en
            // `cambiarDestacada`: destacada + caducada + NO archivada.
            subtitle: f.destacada && !f.viva && !f.archivar ? t.storyUnhighlightExpiredHint : null,
            color: f.destacada && !f.viva && !f.archivar ? T.danger : null,
            onTap: () => Navigator.of(c).pop('destacada'),
          ),
          // Agrupar en un destacado con nombre (S·Highlights) sólo tiene
          // sentido sobre algo que YA es destacada: si no, se le borraría el
          // grupo al caducar sin avisar (ver `Destacado`, doc comment).
          if (f.destacada)
            SettingsRow(t.highlightAddTitle, icon: Icons.bookmark_border, onTap: () => Navigator.of(c).pop('agrupar')),
          SettingsRow(t.commonDelete, icon: Icons.delete_outline, color: T.danger, onTap: () => Navigator.of(c).pop('borrar')),
          const SizedBox(height: T.s3),
        ],
      ),
    ),
  );
  if (accion == null || !context.mounted) return;
  if (accion == 'destacada') {
    await cambiarDestacada(context, ref, f);
  } else if (accion == 'agrupar') {
    await agregarADestacado(context, ref, f);
  } else {
    await borrarFotoConAviso(context, ref, f);
  }
}



/// Foto de hoy: la imagen, el chip de su mood abajo a la izquierda y, en el
/// perfil propio, lo que le queda arriba a la derecha.
class _FotoDeHoy extends StatelessWidget {
  const _FotoDeHoy({
    required this.foto,
    required this.onTap,
    this.onLongPress,
    this.autorMood,
    this.autorMoodPropio,
  });

  final Foto foto;
  final VoidCallback onTap;
  /// Igual que en el círculo: el menú de Instagram, sólo para el dueño.
  final VoidCallback? onLongPress;

  /// El mood de quien la publicó, SÓLO como red para las historias antiguas
  /// (las que no guardaron el suyo). Ver `moodDeHistoria`.
  final Mood? autorMood;
  final MoodPropio? autorMoodPropio;

  @override
  Widget build(BuildContext context) {
    // La pastilla se dimensiona a su texto, pero NUNCA más ancha que la
    // baldosa: la etiqueta de un mood largo ("Quiero conocer gente") se salía
    // por la derecha y el `ClipRRect` la segaba a media palabra, sin puntos
    // suspensivos y sin margen (tocaba los dos bordes). Con `FittedBox` el
    // rótulo ENCOGE hasta caber en vez de cortarse — nada de elipsis, que un
    // título tiene que leerse entero. Es la misma solución que `_CabeceraFicha`
    // en `nearby.dart`. Que quepa depende también de quien la coloca: el
    // `Positioned` tiene que darle un ancho máximo (ver abajo).
    // La chapita del TIEMPO va blanca con letra oscura (así está en la maqueta,
    // y así se lee sobre cualquier foto); la del MOOD va oscura con letra
    // blanca, dentro de la banda degradada de abajo.
    // OJO con el `alignment`: un `Container` que lo lleva se ESTIRA hasta llenar
    // el hueco, y aquí el hueco es toda la baldosa (el `Positioned` da `left` y
    // `right`, o sea un ancho fijo). Con él, la chapita de "22 h" salía como
    // una banda blanca de lado a lado en vez de una pastilla en la esquina. Se
    // centra con el `Row` de dentro, que sí se ajusta a su contenido.
    Widget chapaClara(String texto) => Container(
          height: 22,
          padding: const EdgeInsets.symmetric(horizontal: 9),
          decoration: BoxDecoration(color: T.white, borderRadius: T.brFull, boxShadow: T.e1),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Text(
              texto,
              maxLines: 1,
              style: T.overline.copyWith(fontSize: 11, letterSpacing: 0, color: T.ink),
            ),
          ]),
        );


    // QUÉ mood rotula la miniatura. Por la puerta de siempre
    // (`moodDeHistoria`) y no leyendo los campos a mano: si la historia trae
    // mood manda la historia, y sólo se cae al autor en las antiguas, que no
    // guardaron ninguno.
    //
    // Aquí se leía `foto.mood` a secas y se ignoraba `foto.moodPropio`, así que
    // una historia publicada con un mood propio —"🎧 Modo cascos"— salía
    // rotulada con la FAMILIA de la que cuelga, "Relax": el mood equivocado. Y
    // como `Foto.moodPropio` guarda la composición entera y no una referencia,
    // esto sigue siendo correcto aunque el autor haya cambiado de mood o lo
    // haya borrado de "Mis moods".
    final suyo = moodDeHistoria(
      historia: foto.mood,
      historiaPropio: foto.moodPropio,
      autor: autorMood,
      autorPropio: autorMoodPropio,
    );
    final propioTexto = suyo.propio?.texto ?? '';
    final etiquetaMood =
        propioTexto.isNotEmpty ? propioTexto : suyo.mood?.etiqueta(context.t);

    // `behavior: opaque` y no el de serie: sin él el toque sólo cuenta donde el
    // hijo pinta algo OPACO, y aquí el hijo es una foto de red — mientras
    // carga, o si no llega, la baldosa es transparente y el toque se cae al
    // vacío. Con el rediseño la baldosa pasó de 124 a 184 px de ancho, así que
    // el agujero se hizo grande y dejó de abrirse el visor.
    //
    // Y con rótulo: sin `Semantics` esto no era un botón para nadie —ni para un
    // lector de pantalla ni para un barrido de QA—, así que la avería no se veía
    // venir.
    return Semantics(
      button: true,
      label: etiquetaMood ?? context.t.sectionPhotosToday,
      excludeSemantics: true,
      child: GestureDetector(
      onTap: onTap,
      onLongPress: onLongPress,
      behavior: HitTestBehavior.opaque,
      child: ClipRRect(
        borderRadius: T.brMd,
        child: Stack(
          fit: StackFit.expand,
          children: [
            ImagenDeRed(foto.url),
            // El mood con el que se publicó. Las fotos de antes de que se
            // guardara el mood no llevan chip: no se inventa ninguno.
            //
            // `left` Y `right` a la vez: es lo que le pone techo al ancho. Con
            // sólo `left` el `Positioned` deja la anchura suelta, la pastilla
            // se hacía tan larga como su texto y se salía de la baldosa. El
            // `Align` la devuelve a la esquina izquierda sin estirarla.
            // El mood, abajo y a lo ancho sobre un degradado, como en la
            // maqueta: emoji delante y el rótulo en blanco. La pastilla suelta
            // que había se leía peor sobre fotos claras y no llevaba la cara.
            if (etiquetaMood != null)
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: Container(
                  padding: const EdgeInsets.fromLTRB(10, 20, 10, 9),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [T.ink.withValues(alpha: 0), T.ink.withValues(alpha: 0.75)],
                    ),
                  ),
                  child: Row(
                    children: [
                      if (suyo.propio != null)
                        EmojiMoodOTexto(comp: suyo.propio!.comp, emoji: suyo.propio!.emoji, size: 15)
                      else if (suyo.mood != null)
                        MoodEmoji3D(suyo.mood!, size: 15),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          etiquetaMood,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: T.caption.copyWith(
                              fontSize: 12, fontWeight: FontWeight.w700, color: T.white),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            if (foto.restante(context.t).isNotEmpty)
              Positioned(
                left: 6,
                right: 6,
                top: 6,
                child: Align(
                  alignment: Alignment.centerRight,
                  child: chapaClara(foto.restante(context.t)),
                ),
              ),
          ],
        ),
      ),
      ),
    );
  }
}

/// Imagen de red que **se le nota cuando falla**.
///
/// Todas las fotos del perfil salen de Storage, y cuando una URL deja de servir
/// (token caducado, fichero resembrado, 403) `Image.network` se queda con lo
/// que le dijera el `errorBuilder`. Antes era un `Container(color: T.gray100)`:
/// un rectángulo gris liso, exactamente igual que el hueco de "todavía
/// cargando". La foto rota y la foto que tarda se veían igual, para siempre, y
/// no había forma de saber cuál era cuál ni de volver a intentarlo.
///
/// Ahora el fallo tiene cara —un icono de imagen rota sobre el gris— y se puede
/// **tocar para reintentar**: cambiar la `key` obliga a Flutter a tirar la
/// imagen vieja y pedirla otra vez (un 403 por token caducado se arregla solo en
/// cuanto Firestore trae la URL nueva). No lleva texto a propósito: cabe en un
/// círculo de 62 px y en una baldosa de la rejilla sin recortarse, y no hace
/// falta una clave de traducción nueva para un caso de error.
///
/// El gesto de reintentar se come el toque de lo que haya debajo (abrir el
/// visor), y es lo que se quiere: no hay nada que abrir si la foto no ha
/// cargado.
///
/// ── Y LA BALDOSA TIENE FONDO SIEMPRE, CARGUE O NO ──────────────────────
///
/// El fallo ya tenía cara, pero la ESPERA no: `Image.network` no pinta nada
/// hasta que ha descodificado, así que mientras baja la foto la baldosa era
/// TRANSPARENTE. En el perfil del dueño se veía la chapita del "23 h" flotando
/// sobre el fondo de la página, sin tarjeta ni imagen debajo (21-ago-2026), y
/// no era un fallo raro: sus historias pesan 850 KB, así que ese hueco duraba
/// segundos en cada visita.
///
/// El color de debajo va SIEMPRE puesto —no dentro del `errorBuilder`, no
/// dentro de un `loadingBuilder`—, porque los tres casos que dejan la baldosa
/// vacía son distintos y sólo uno de ellos avisa: la que TARDA, la que FALLA y
/// la que es un PNG con transparencia. Con el color debajo, los tres pintan
/// tarjeta.
///
/// Y es lo mismo que ya se aprendió con `behavior: opaque` en `_FotoDeHoy`: una
/// baldosa con foto de red no puede fiarse de que la foto esté. Aquello arregló
/// el TOQUE; esto, lo que se ve.
class ImagenDeRed extends StatefulWidget {
  const ImagenDeRed(this.url, {super.key, this.fit = BoxFit.cover});

  final String url;
  final BoxFit fit;

  @override
  State<ImagenDeRed> createState() => _ImagenDeRedState();
}

class _ImagenDeRedState extends State<ImagenDeRed> {
  /// Sube en cada reintento. Va dentro de la `key` de la `Image`, que es lo que
  /// la hace nacer de cero en vez de reusar el error ya cacheado.
  int _intento = 0;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: T.gray100,
      child: Image.network(
      widget.url,
      key: ValueKey('${widget.url}#$_intento'),
      fit: widget.fit,
      // La foto ENTRA, no aparece de golpe sobre el gris. `wasSync` es cuando
      // ya estaba en memoria (volver a esta pantalla): entonces no se anima,
      // que un parpadeo en algo instantáneo se lee como un fallo.
      frameBuilder: (_, hijo, cuadro, wasSync) => wasSync
          ? hijo
          : AnimatedOpacity(
              opacity: cuadro == null ? 0 : 1,
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOut,
              child: hijo,
            ),
      errorBuilder: (_, _, _) => GestureDetector(
        onTap: () => setState(() => _intento++),
        child: Container(
          color: T.gray100,
          alignment: Alignment.center,
          // El icono se ajusta al hueco: en la rejilla se ve entero con su
          // flecha de reintentar debajo; en un círculo pequeño, sólo el icono.
          child: LayoutBuilder(
            builder: (_, c) {
              final grande = c.maxHeight >= 84;
              return Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.broken_image_outlined, size: grande ? 24 : 18, color: T.gray400),
                  if (grande) ...[
                    const SizedBox(height: 4),
                    const Icon(Icons.refresh, size: 14, color: T.gray400),
                  ],
                ],
              );
            },
          ),
        ),
      ),
      ),
    );
  }
}

/// Hueco "Subir" de la rejilla de fotos de hoy (S60).
class _CuadroSubir extends StatelessWidget {
  const _CuadroSubir({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: CustomPaint(
        painter: DiscontinuoPainter(circulo: false),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.add, size: 20, color: T.gray400),
            const SizedBox(height: 6),
            Text(context.t.gridUpload, style: T.overline.copyWith(fontSize: 10, letterSpacing: 0)),
          ],
        ),
      ),
    );
  }
}

/// Borde discontinuo (el círculo "Nueva" y el hueco "Subir" del handoff).
/// Flutter no sabe pintar `border: dashed`, así que se dibuja el trazo a mano
/// recorriendo el contorno con `PathMetric`.
/// Una DESTACADA de la fila del perfil: tarjeta redondeada con la portada y el
/// título abajo, sobre un degradado oscuro.
///
/// Sustituye a los tres círculos que había (nueva / carpeta / historia suelta).
/// Eran tres widgets con el mismo dibujo y el rótulo DEBAJO; la maqueta pide
/// una tarjeta con el título DENTRO, y con tres copias eso habría que
/// arreglarlo tres veces. Aquí el caso "nueva" es un parámetro, no otro widget.
class _TarjetaDestacada extends StatelessWidget {
  const _TarjetaDestacada({
    required this.titulo,
    required this.onTap,
    required this.ancho,
    this.portada,
    this.onLongPress,
    this.nueva = false,
  });

  final String titulo;
  final VoidCallback onTap;

  /// El menú de siempre (Editar · Archivar · Eliminar · Compartir). **Se
  /// queda**: a quien lo conoce le sirve. Lo que le faltaba era una forma
  /// VISIBLE de llegar, y ésa es el lápiz de la esquina (ver `onEditar`).
  final VoidCallback? onLongPress;
  final double ancho;
  final String? portada;

  /// El recuadro discontinuo de "+ Nueva", que es la única puerta para crear
  /// un destacado.
  final bool nueva;

  @override
  Widget build(BuildContext context) {
    // 3:4 como las fotos de hoy: las dos filas del perfil riman.
    final alto = ancho * 4 / 3;

    final cuerpo = nueva
        ? CustomPaint(
            painter: const DiscontinuoPainter(circulo: false),
            child: SizedBox(
              width: ancho,
              height: alto,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.add, size: 22, color: T.pink),
                  const SizedBox(height: 6),
                  Text(titulo,
                      style: T.caption.copyWith(color: T.pink, fontWeight: FontWeight.w600)),
                ],
              ),
            ),
          )
        : ClipRRect(
            borderRadius: T.brMd,
            child: SizedBox(
              width: ancho,
              height: alto,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if ((portada ?? '').isNotEmpty)
                    ImagenDeRed(portada!)
                  else
                    Container(color: T.gray100),
                  // El degradado no es adorno: sin él, un título blanco sobre
                  // una foto clara no se lee.
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    child: Container(
                      padding: const EdgeInsets.fromLTRB(8, 18, 8, 8),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [T.ink.withValues(alpha: 0), T.ink.withValues(alpha: 0.72)],
                        ),
                      ),
                      // El nombre ENTERO. Salía "Conc…" por "Conciertos", y un
                      // nombre corto es la excepción, no la norma: la gente
                      // llama a sus carpetas "Fin de semana" o "Conciertos
                      // 2026". Con la tarjeta más ancha ya caben muchos; el
                      // resto baja un punto y, si aún no, ocupa dos líneas.
                      child: _TextoQueCabe(
                        titulo,
                        estilo: T.caption.copyWith(color: T.white, fontWeight: FontWeight.w700),
                        lineas: 1,
                        minimo: 10,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );

    final tarjeta = Semantics(
      button: true,
      label: titulo,
      excludeSemantics: true,
      child: GestureDetector(
        onTap: onTap,
        onLongPress: onLongPress,
        behavior: HitTestBehavior.opaque,
        child: cuerpo,
      ),
    );

    return Padding(
      padding: const EdgeInsets.only(right: T.s3),
      child: onLongPress == null
          ? tarjeta
          // EL LÁPIZ. El menú por toque largo funciona (probado con ratón),
          // pero **no se descubre y no dice qué hace**: quien no lo sabe no
          // tiene forma de editar un destacado. Esto no lo sustituye, lo
          // anuncia — llama exactamente al mismo menú.
          //
          // Va FUERA del `Semantics` de la tarjeta a propósito: aquél lleva
          // `excludeSemantics`, y dentro el lápiz no existiría ni para un
          // lector de pantalla ni para un barrido de QA.
          : Stack(
              children: [
                tarjeta,
                Positioned(
                  top: 5,
                  right: 5,
                  child: Semantics(
                    button: true,
                    label: context.t.highlightEditAction,
                    excludeSemantics: true,
                    child: GestureDetector(
                      onTap: onLongPress,
                      behavior: HitTestBehavior.opaque,
                      child: Container(
                        width: 26,
                        height: 26,
                        decoration: BoxDecoration(
                          color: T.white.withValues(alpha: 0.92),
                          shape: BoxShape.circle,
                          boxShadow: T.e1,
                        ),
                        child: const Icon(Icons.edit, size: 14, color: T.ink),
                      ),
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}

class DiscontinuoPainter extends CustomPainter {
  const DiscontinuoPainter({required this.circulo});

  final bool circulo;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..color = T.gray400;
    final rect = Offset.zero & size;
    final contorno = circulo
        ? (Path()..addOval(rect.deflate(0.75)))
        : (Path()..addRRect(RRect.fromRectAndRadius(rect.deflate(0.75), const Radius.circular(T.rMd))));
    for (final m in contorno.computeMetrics()) {
      var d = 0.0;
      while (d < m.length) {
        canvas.drawPath(m.extractPath(d, (d + 5).clamp(0, m.length)), p);
        d += 9;
      }
    }
  }

  @override
  bool shouldRepaint(DiscontinuoPainter old) => old.circulo != circulo;
}
