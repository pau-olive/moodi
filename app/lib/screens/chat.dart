import 'dart:async';
import 'dart:ui' as ui;

import 'package:audioplayers/audioplayers.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';


import '../core/busqueda_moodi.dart';
import '../core/grupos.dart';
import '../core/filtros.dart';
import '../core/i18n.dart';
import '../core/models.dart';
import '../core/mood.dart';
import '../core/abrir_ficha.dart';
import '../core/fechas.dart';
import '../core/tokens.dart';
import '../core/widgets.dart';
import '../data/fotos.dart';
import '../data/grupos_repo.dart';
import '../state.dart';
import '../widgets/grupo_fila.dart';
import '../widgets/video_historia.dart';
import 'camara.dart';
import 'grupos_nuevo.dart';
import 'llamada.dart';
import 'nearby.dart';
// Sólo por `fichaDeProvider`: la ficha de alguien por uid, cacheada. Es de
// donde sale la FOTO de la lista de chats — ver `_ChatRow`.
import 'seguidores.dart' show fichaDeProvider;

/// Las fotos del chat (normales y de ver una vez) viven en su propio fichero
/// pero son parte de esta pantalla: comparten la paleta del hilo y las piezas
/// de la burbuja, que no tienen por qué salir de aquí.
part 'chat_foto.dart';

/// Las notas de voz: grabarlas en el compositor y escucharlas en el hilo. Está
/// aparte por tamaño, no por independencia — es otra pieza de esta pantalla.
part 'chat_voz.dart';

/// El editor a pantalla completa por el que pasa toda foto antes de enviarse.
part 'chat_editor.dart';

/// El catálogo de stickers y la fuente de emoji que hace que se vean.
part 'chat_emoji.dart';

/// La hora de un mensaje. Nulo = sin hora todavía (aún no ha llegado el sello
/// del servidor), y entonces no se pinta nada en vez de un hueco raro.
String _hhmm(DateTime? d) => d == null ? '' : hhmm(d);

/// La marca de tiempo de una FILA de la lista de chats.
///
/// Hoy, la hora. Esta semana, el día. Más atrás, la fecha corta.
///
/// Antes era siempre `hh:mm` **sin el día**, y eso hacía que la lista pareciera
/// mal ordenada: salía 08:09, 07:59, 07:28 y un 14:16 al final. No estaba mal
/// ordenada —el de las 14:16 era de ayer— pero se leía como si fuera de hoy más
/// tarde, y una lista que parece desordenada hace dudar de toda la pantalla.
///
/// Los nombres de día y la fecha corta salen de `intl` con el idioma de quien
/// mira, no de claves nuevas: "lun", "Mon", "lun." los sabe ya la librería, y
/// el orden de día y mes también cambia solo donde toca.
/// **Una sola marca de hora para toda la bandeja.**
///
/// Esto era una copia byte a byte de `marcaDeFila` (`core/fechas.dart`). Daba
/// igual mientras cada lista fuera por su lado; desde que los grupos van
/// mezclados con las conversaciones, las dos filas de una misma lista se
/// formatean con este código y con aquél — y en cuanto uno de los dos cambie,
/// la lista enseña dos formatos de hora distintos uno encima de otro.
///
/// Se queda el nombre local porque lo usa medio fichero; lo que se va es la
/// copia.
String _cuando(BuildContext context, DateTime? d) => marcaDeFila(context, d);

/// Paleta de la conversación según el modo.
///
/// En temporal el hilo entero se pone en oscuro: es la señal que no deja lugar
/// a dudas de dónde estás escribiendo, igual que hace Instagram. Todo sale de
/// los tokens — aquí no se inventa ni un color.
class _Paleta {
  const _Paleta(bool t)
    : fondo = t ? T.ink : T.white,
      texto = t ? T.white : T.ink,
      burbujaOtro = t ? T.gray700 : T.gray100,
      textoOtro = t ? T.white : T.ink,
      tenue = T.gray400,
      chip = t ? T.gray700 : T.gray100,
      textoChip = t ? T.gray200 : T.gray700,
      campo = t ? T.gray700 : T.gray100;

  final Color fondo, texto, burbujaOtro, textoOtro, tenue, chip, textoChip, campo;
}

/// S40 · Lista de chats · S42 · vacío
class ChatsScreen extends ConsumerStatefulWidget {
  const ChatsScreen({super.key, required this.onDiscover});

  final VoidCallback onDiscover;

  @override
  ConsumerState<ChatsScreen> createState() => _ChatsScreenState();
}

class _ChatsScreenState extends ConsumerState<ChatsScreen> {
  final _busca = TextEditingController();
  String _consulta = '';

  @override
  void dispose() {
    _busca.dispose();
    super.dispose();
  }

  /// Buscador de conversaciones (handoff · Navegación). Lo hace el motor
  /// compartido: perdona erratas y entiende sinónimos, que es más de lo que
  /// hacía el "quitar tildes y `contains`" de aquí.
  ///
  /// La regla del modo temporal la respeta él: de un chat temporal busca **sólo
  /// el nombre, nunca el último mensaje**. De ése no se guarda el texto a
  /// propósito, y encontrarlo por su contenido resucitaría justo lo que el modo
  /// promete no dejar. Comprobado en `buscaChats` antes de cambiarlo.
  List<Chat> _filtra(List<Chat> chats) => buscaChats(_consulta, chats);

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final todos = ref.watch(chatsProvider).value;
    final chats = todos == null ? null : _filtra(todos);
    final buscando = _consulta.trim().isNotEmpty;
    // **Un grupo es un chat más**, y por eso va en esta misma lista y no en un
    // bloque fijo arriba. Con el bloque, un grupo de pruebas sin un solo
    // mensaje salía por encima de alguien que había escrito hace un rato: la
    // lista dejaba de estar ordenada por lo que ha pasado, que es lo único
    // que se le pide a una bandeja.
    //
    // La mezcla y el orden viven en `widgets/grupo_fila.dart`; aquí sólo se
    // elige qué widget pinta cada fila. `mezclaBandeja` filtra los grupos con
    // la MISMA consulta del buscador, así que buscar sigue valiendo para todo.
    final grupos = ref.watch(gruposProvider).value ?? const <Grupo>[];
    // Las invitaciones también van en la lista, por cuándo te invitaron. Se
    // distinguen por dentro —la fila dice quién te invita—, no por estar
    // apartadas.
    final invitaciones =
        ref.watch(invitacionesGrupoProvider).value ?? const <InvitacionGrupo>[];
    final filas = chats == null
        ? null
        : mezclaBandeja(chats, grupos, invitaciones: invitaciones, consulta: _consulta);

    return SafeArea(
      bottom: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // "Chats" a la izquierda y "Solicitudes" a la derecha, en color de
          // enlace: la forma que pidió el dueño con la referencia delante.
          // El botón de grupo nuevo va a la IZQUIERDA de «Solicitudes», que es
          // donde lo puso el dueño con una flecha. Lo tenía a la derecha por un
          // razonamiento mío —«lo de crear, al borde»— que en pantalla no se
          // sostiene: el icono quedaba en la esquina, pegado al filo, y partía
          // en dos el bloque rosa de «Solicitudes ●».
          //
          // Puestos así se leen como lo que son: primero la herramienta (abrir
          // algo nuevo), y luego el aviso con su punto, que es el que tiene que
          // quedar junto al borde porque es lo que se mira de un vistazo.
          MHeader(
            title: t.chatsTitle,
            actions: const [BotonNuevoGrupo(), SizedBox(width: 6), _EnlaceSolicitudes()],
          ),
          // El buscador sólo aparece si hay algo que buscar: sobre el estado
          // vacío (S42) sería un campo que no puede dar ningún resultado.
          if (todos != null && todos.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, T.s3),
              child: MSearchPill(
                hint: t.chatsSearchHint,
                controller: _busca,
                height: 44,
                iconSize: 18,
                onChanged: (v) => setState(() => _consulta = v),
              ),
            ),
          // El bloque de arriba se apaga entero: `yaEnLaLista` es el
          // interruptor del traspaso, y va en el MISMO commit que la mezcla de
          // abajo. Sin él los grupos saldrían dos veces —una aquí y otra en la
          // lista—; quitándolo antes de que la lista los recogiera se caían de
          // la pantalla del todo.
          const SeccionGrupos(yaEnLaLista: true),
          Expanded(
            child: filas == null
                ? ListView(padding: T.screenPad, children: List.generate(4, (_) => const RowSkeleton()))
                // `filas` y no `chats`: con el vacío mirando sólo los chats, el
                // "aquí empieza la conversación" tapaba una lista que sí tenía
                // grupos.
                : filas.isEmpty
                ? (buscando
                      ? EmptyState(
                          icon: Icons.search_off,
                          title: t.chatsSearchEmptyTitle,
                          body: t.chatsSearchEmptyBody,
                        )
                      : EmptyState(
                          icon: Icons.chat_bubble_outline,
                          title: t.chatsEmptyTitle,
                          body: t.chatsEmptyBody,
                          cta: t.chatsEmptyCta,
                          ghost: false,
                          onCta: widget.onDiscover,
                        ))
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
                    itemCount: filas.length,
                    itemBuilder: (_, i) {
                      final f = filas[i];
                      return switch (f) {
                        ItemGrupo() => FilaGrupo(f.grupo),
                        ItemInvitacion() => FilaInvitacionGrupo(f.inv),
                        ItemChat() => _ChatRow(f.chat),
                      };
                    },
                  ),
          ),
          // Estaba dentro del bloque de grupos y al deshacerse el bloque se
          // quedó suelto. Sin grupos dormidos pinta un `SizedBox.shrink()`.
          const PieDeGruposDormidos(),
        ],
      ),
    );
  }
}

/// **El enlace "Solicitudes" de la cabecera de Chat.**
///
/// El dueño lo pidió con una referencia delante: la cabecera pone "Mensajes" a
/// la izquierda y "Solicitudes" a la derecha, en color de enlace. **No es una
/// fila** entre las conversaciones ni una tarjeta — que era el primer intento y
/// ocupaba sitio —: es un enlace, y por eso resuelve solo el problema de no
/// mezclarse con los chats.
///
/// Lleva el número cuando hay alguna, y sigue estando cuando no hay ninguna:
/// aquí no estorba (es una palabra en una cabecera que ya existe) y la pantalla
/// de detrás explica de qué va. Un enlace que aparece y desaparece se lee como
/// que la app hace cosas raras.
class _EnlaceSolicitudes extends ConsumerWidget {
  const _EnlaceSolicitudes();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final n = (ref.watch(incomingProvider).value ?? const <Like>[]).length;
    return Semantics(
      button: true,
      label: context.t.chatRequestsLink,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => const SolicitudesChatScreen()),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(context.t.chatRequestsLink, style: T.label.copyWith(fontSize: 15, color: T.pink)),
              // **Un punto, no una chapa con el número.** Llevaba el número
              // dentro de un círculo rosa y el dueño lo cortó en seco: «el
              // icono de 3 este es muy feo, quítalo». Y tenía razón dos veces:
              // en su propia referencia "Solicitudes" es sólo texto en color de
              // enlace, sin nada pegado.
              //
              // Se queda el punto de 8 px y no nada, porque sin él el enlace no
              // distingue "hay tres esperando" de "no hay ninguna" y habría que
              // entrar a mirar cada vez. Es el MISMO punto que ya usa la
              // campana de Avisos (`core/widgets.dart`, 8×8 en `T.pink`), así
              // que no se inventa un estilo nuevo: se repite el que hay.
              if (n > 0) ...[
                const SizedBox(width: 6),
                const DecoratedBox(
                  decoration: BoxDecoration(color: T.pink, shape: BoxShape.circle),
                  child: SizedBox(width: 8, height: 8),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// **Pantalla de solicitudes de chat.** Su propia pantalla, con su flecha de
/// volver, como en la referencia.
///
/// **No es una segunda gestión**: aquí no hay botones de aceptar ni de ignorar.
/// Cada fila abre `showIncomingMoodSheet` (`nearby.dart`), la hoja de siempre y
/// el ÚNICO sitio donde se contesta — la misma que abren Avisos y la que salta
/// sola desde `shell.dart`. Todo sale de `incomingProvider`, así que no hay dos
/// estados que puedan desincronizarse: esta pantalla es una puerta, no un
/// registro paralelo. Aceptar manda la conversación a la lista normal; ignorar
/// la borra sin que la otra persona se entere (lo dice la propia hoja).
///
/// **El vacío no es un hueco.** Icono grande dentro de un círculo, un titular
/// que dice que no hay ninguna y una línea que cuenta qué controla quien mira:
/// en Ajustes se elige quién puede mandarte solicitudes (`settingsChatFollowersOnly`).
/// Un vacío que sólo dice "no hay nada" desperdicia la única pantalla en la que
/// alguien está mirando justo eso.
class SolicitudesChatScreen extends ConsumerWidget {
  const SolicitudesChatScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pendientes = [...(ref.watch(incomingProvider).value ?? const <Like>[])]
      ..sort((a, b) => (b.createdAt ?? DateTime(0)).compareTo(a.createdAt ?? DateTime(0)));

    return Scaffold(
      backgroundColor: T.white,
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            MHeader(title: context.t.chatRequestsTitle, back: true, titleStyle: T.title),
            Expanded(
              child: pendientes.isEmpty
                  ? _VacioSolicitudes(titulo: context.t.chatRequestsEmptyTitle, cuerpo: context.t.chatRequestsEmptyBody)
                  : ListView.builder(
                      padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
                      itemCount: pendientes.length,
                      itemBuilder: (_, i) => _FilaSolicitud(pendientes[i]),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

/// El vacío de la pantalla de solicitudes: icono en círculo, titular y la línea
/// que explica qué se puede hacer. No usa `EmptyState` porque aquél pinta el
/// icono suelto y aquí el círculo es parte de lo que se pidió — y `widgets.dart`
/// lo comparte media app, así que no se toca por una pantalla.
class _VacioSolicitudes extends StatelessWidget {
  const _VacioSolicitudes({required this.titulo, required this.cuerpo});

  final String titulo, cuerpo;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 40),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 104,
            height: 104,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              // El rosa a media tinta: el círculo enmarca el icono, no compite
              // con él. `Color` a pelo y no `withValues` para que la decoración
              // pueda ser `const` (es la misma en cada pintada).
              border: Border.fromBorderSide(BorderSide(color: Color(0x73FF2E74), width: 2)),
            ),
            alignment: Alignment.center,
            child: const Icon(Icons.mark_chat_unread_outlined, size: 44, color: T.pink),
          ),
          const SizedBox(height: T.s6),
          Text(titulo, textAlign: TextAlign.center, style: T.title),
          const SizedBox(height: T.s2),
          Text(cuerpo, textAlign: TextAlign.center, style: T.body.copyWith(color: T.gray500)),
        ],
      ),
    ),
  );
}

/// Una solicitud en la lista. Cara, la frase de siempre con el nombre, su mood
/// y la flecha: tocar abre la hoja donde se contesta.
class _FilaSolicitud extends ConsumerWidget {
  const _FilaSolicitud(this.like);

  final Like like;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final foto = ref.watch(fichaDeProvider(like.from)).value?.photoUrl;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => showIncomingMoodSheet(context, ref, like),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            MAvatar(like.fromName, mood: like.fromMood, size: 48, photoUrl: urlFoto(foto)),
            const SizedBox(width: T.s3),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    context.t.incomingTitle(like.fromName),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: T.label.copyWith(fontSize: 15),
                  ),
                  // El mensaje que dejó, si dejó alguno. Es lo que hace que la
                  // lista sirva para decidir sin abrir una por una.
                  if (like.mensaje.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      like.mensaje,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: T.caption.copyWith(fontSize: 13, color: T.gray500),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: T.s2),
            const Icon(Icons.chevron_right, size: 20, color: T.gray400),
          ],
        ),
      ),
    );
  }
}

class _ChatRow extends ConsumerWidget {
  const _ChatRow(this.chat);

  final Chat chat;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.t;
    final me = ref.watch(meProvider).value;
    final mine = chat.lastSender != null && chat.lastSender == me?.uid;

    // En un chat temporal el servidor no guarda el texto del último mensaje
    // (sobreviviría al borrado y se leería aquí para siempre), así que la
    // vista previa la construimos nosotros y nunca enseña contenido.
    final String preview;
    if (chat.esTemporal) {
      preview = chat.lastSender == null
          ? t.chatPreviewTemporalEmpty
          : (mine ? t.chatPreviewTemporalMine : t.chatPreviewTemporal);
    } else {
      // QUÉ era el último mensaje lo dice el servidor en código
      // (`Chat.lastKind`) y la frase la pone AQUÍ la app. Antes el resumen lo
      // redactaba el servidor y se quedaba guardado en castellano para siempre:
      // en inglés se leía "You: Nota de voz", y lo mismo veían los dos lados del
      // chat hablaran el idioma que hablaran.
      //
      // En `texto` no hay nada que traducir —lo escribió una persona— y se pinta
      // `lastMessage` tal cual. Es también lo que sale en los chats de ANTES de
      // este cambio, que no traen código: ahí `lastMessage` lleva el castellano
      // que ya estaba escrito y se sigue leyendo igual que siempre.
      final cuerpo = switch (chat.lastKind) {
        ChatUltimo.unaVez => t.chatPhotoOnceLabel,
        ChatUltimo.voz => t.conversationVoiceNote,
        ChatUltimo.foto => t.chatPreviewPhoto,
        ChatUltimo.texto => chat.lastMessage,
      };
      // **Sin mensajes no se previsualiza nada.** Aquí salía "Rompe el hielo
      // 👋" (`chatPreviewEmpty`), y el dueño lo vio en SIETE de nueve filas: la
      // lista entera decía lo mismo y no se podía distinguir de un vistazo
      // dónde había algo que leer. Una vista previa que sale siempre no es una
      // vista previa, es ruido con forma de mensaje — encima ocupaba el mismo
      // sitio y el mismo estilo que "¿La has visto? 😄", así que de lejos
      // parecían lo mismo.
      //
      // No se sustituye por otra frase: el hueco vacío ya dice "aquí no hay
      // nada", y quien lo pregunta de verdad es la chapa NUEVO de al lado.
      // La línea se reserva igualmente (ver abajo) para que la fila no cambie
      // de alto entre las que tienen mensaje y las que no.
      preview = cuerpo.isEmpty ? '' : (mine ? t.chatPreviewMine(cuerpo) : cuerpo);
    }

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => ConversationScreen(chatId: chat.id, otherName: chat.otherName, mood: chat.otherMood),
        ),
      ),
      child: SizedBox(
        height: T.hRow,
        child: Row(
          children: [
            // **La cara, no la inicial.** `Chat` no trae la foto —lo que el
            // servidor copia en el documento del chat son los NOMBRES— y aquí
            // se pintaba `MAvatar` sin `photoUrl`, así que salía siempre la
            // inicial aunque esa persona tuviera foto puesta. No era que no la
            // tuvieran: era que no se pedía. La ficha se resuelve por uid con
            // `fichaDeProvider`, que cachea y ya la usan los avisos y el perfil,
            // así que no es una lectura por fila cada vez que se pinta. Mientras
            // llega, la inicial — que es el respaldo correcto y el que se queda
            // para quien de verdad no tiene foto.
            MAvatar(
              chat.otherName,
              mood: chat.otherMood,
              size: 48,
              photoUrl: ref.watch(fichaDeProvider(chat.otherUid)).value?.photoUrl,
            ),
            const SizedBox(width: T.s3),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(chat.otherName, style: T.heading, maxLines: 1, overflow: TextOverflow.ellipsis),
                      ),
                      if (chat.isNew) ...[
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                          decoration: BoxDecoration(color: T.pinkSoft, borderRadius: T.brSm),
                          child: Text(t.chatNewBadge, style: T.overline.copyWith(color: T.pinkOn)),
                        ),
                      ],
                      // El modo se ve ya en la lista: entrar a un chat temporal
                      // sin saberlo sería la peor sorpresa posible.
                      if (chat.esTemporal) ...[
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                          decoration: BoxDecoration(color: T.ink, borderRadius: T.brSm),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.timer_outlined, size: 10, color: T.white),
                              const SizedBox(width: 3),
                              Text(t.chatTemporalBadge, style: T.overline.copyWith(color: T.white)),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(
                    // El espacio no es un descuido: un `Text('')` mide cero de
                    // ancho pero la fila va centrada dentro de una altura fija,
                    // y sin una línea que ocupar el nombre se descolgaba hacia
                    // abajo sólo en las filas sin mensaje. Con la línea
                    // reservada, todas las filas se leen a la misma altura.
                    preview.isEmpty ? ' ' : preview,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: T.body.copyWith(
                      fontSize: 14,
                      color: T.gray500,
                      fontStyle: chat.esTemporal ? FontStyle.italic : FontStyle.normal,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: T.s2),
            Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  _cuando(context, chat.lastUpdate),
                  style: T.overline.copyWith(fontWeight: FontWeight.w500, letterSpacing: 0, color: T.gray400),
                ),
                const SizedBox(height: 6),
                if (chat.unread > 0)
                  Container(
                    width: 20,
                    height: 20,
                    decoration: const BoxDecoration(color: T.pink, shape: BoxShape.circle),
                    alignment: Alignment.center,
                    child: Text(
                      '${chat.unread}',
                      style: T.overline.copyWith(color: T.white, fontWeight: FontWeight.w700, letterSpacing: 0),
                    ),
                  )
                else
                  const SizedBox(height: 20),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// S41 · Conversación.
///
/// El handoff decía "solo texto y emoji". Se amplía con FOTOS por encargo
/// expreso: normales y de **ver una vez**. Lo que no entra sigue sin entrar —
/// ni vídeo, ni audio, ni llamadas—. Todo lo de las fotos está en
/// `chat_foto.dart`, incluida la explicación de cómo conviven con el modo
/// temporal de la conversación.
class ConversationScreen extends ConsumerStatefulWidget {
  const ConversationScreen({super.key, required this.chatId, required this.otherName, this.mood});

  final String chatId, otherName;
  final Mood? mood;

  @override
  ConsumerState<ConversationScreen> createState() => _ConversationScreenState();
}

class _ConversationScreenState extends ConsumerState<ConversationScreen> {
  final _input = TextEditingController();
  final _scroll = ScrollController();

  /// Cuánto se lleva tirado hacia arriba con la lista ya al final. El gesto de
  /// Instagram para entrar y salir del modo desaparición es justo ese.
  double _tiron = 0;
  bool _cambiando = false;
  bool _abriendoFicha = false;

  /// Cuántos mensajes se pintaron la última vez. `-1` = todavía no ha llegado
  /// el primer lote, que es el que hay que aterrizar abajo sin animación.
  int _pintados = -1;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => ref.read(repoProvider).markChatOpened(widget.chatId));
  }

  /// Colocar el hilo en el último mensaje.
  ///
  /// **Por qué no basta con `reverse: true` en la lista**, que es lo que suele
  /// hacerse: el gesto que cambia de modo mira `OverscrollNotification` con
  /// `overscroll > 0`, o sea tirar del final hacia arriba. Invirtiendo la lista
  /// ese mismo signo pasaría a ser tirar hacia abajo y el gesto cambiaría de
  /// dirección. Así que la lista se queda en su orden natural y lo que se mueve
  /// es el scroll.
  ///
  /// Se hace en dos tiempos: el salto del frame siguiente coloca lo que ya está
  /// medido, y el segundo (200 ms) recoge lo que crece después — las fotos del
  /// hilo terminan de cargar y alargan la lista por debajo.
  void _alFondo({required bool animar}) {
    void ir() {
      if (!mounted || !_scroll.hasClients) return;
      final fin = _scroll.position.maxScrollExtent;
      if (animar) {
        _scroll.animateTo(fin, duration: T.mBase, curve: Curves.easeOut);
      } else {
        _scroll.jumpTo(fin);
      }
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      ir();
      Future<void>.delayed(const Duration(milliseconds: 200), ir);
    });
  }

  @override
  void dispose() {
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _send(ChatMode modo) async {
    final text = _input.text.trim();
    if (text.isEmpty) return;
    // Se vacía ya (la UI es optimista) pero si falla se devuelve el texto:
    // antes se perdía el mensaje sin decir nada.
    _input.clear();
    HapticFeedback.lightImpact();
    try {
      // El modo va explícito: las reglas exigen que coincida con el del chat,
      // así que si alguien lo cambió hace un instante el envío se rechaza y el
      // texto vuelve al campo en vez de irse con el modo equivocado.
      await ref.read(repoProvider).sendMessage(widget.chatId, text, mode: modo);
    } catch (_) {
      if (mounted) {
        _input.text = text;
        showToast(context, context.t.toastMessageSendError);
      }
      return;
    }
    // El mensaje propio siempre manda al final, esté donde esté el hilo: acabas
    // de escribirlo y lo que quieres es verlo.
    if (mounted) _alFondo(animar: true);
  }

  /// Manda un texto tal cual, sin pasar por el campo de escribir. Lo usa el
  /// sticker, que es un mensaje de texto como cualquier otro.
  Future<void> _enviarTextoDirecto(String text, ChatMode modo) async {
    HapticFeedback.lightImpact();
    try {
      await ref.read(repoProvider).sendMessage(widget.chatId, text, mode: modo);
      if (mounted) _alFondo(animar: true);
    } catch (_) {
      if (mounted) showToast(context, context.t.toastMessageSendError);
    }
  }

  Future<void> _abrirStickers(ChatMode modo) async {
    final emoji = await elegirSticker(context);
    if (emoji != null && mounted) await _enviarTextoDirecto(emoji, modo);
  }

  /// Manda la nota de voz que acaba de soltar el compositor.
  ///
  /// El micro ya no es un sitio reservado: graba, sube y manda. Todo el camino
  /// está en `chat_voz.dart`; aquí sólo queda el envío, que es el mismo patrón
  /// que el de las fotos — el repo sube el fichero y escribe el mensaje, y si
  /// algo falla se dice y no se pierde en silencio.
  Future<void> _enviarNotaDeVoz(_VozGrabada voz, ChatMode modo) async {
    HapticFeedback.lightImpact();
    try {
      await ref.read(repoProvider).enviarNotaDeVoz(
        widget.chatId,
        voz.bytes,
        contentType: voz.contentType,
        ms: voz.ms,
        mode: modo,
      );
      if (mounted) _alFondo(animar: true);
    } on FotoError catch (e) {
      if (mounted) showToast(context, mensajeFotoError(context.t, e));
    } catch (e) {
      debugPrint('moodi-voz: no se pudo enviar la nota: $e');
      if (mounted) showToast(context, context.t.chatVoiceSendError);
    }
  }

  void _llamar(TipoLlamada tipo, String otherName) {
    Navigator.of(context).push(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => LlamadaScreen(tipo: tipo, nombre: otherName, mood: widget.mood),
      ),
    );
  }

  Future<void> _cambiarModo(ChatMode destino) async {
    if (_cambiando) return;
    setState(() => _cambiando = true);
    HapticFeedback.mediumImpact();
    try {
      await ref.read(repoProvider).setChatMode(widget.chatId, destino);
      if (mounted) {
        showToast(
          context,
          destino == ChatMode.temporal ? context.t.toastChatModeTemporal : context.t.toastChatModeFixed,
          icon: destino == ChatMode.temporal ? Icons.timer_outlined : Icons.push_pin_outlined,
        );
      }
    } catch (_) {
      if (mounted) showToast(context, context.t.toastChatModeError);
    } finally {
      if (mounted) setState(() => _cambiando = false);
    }
  }

  /// Abrir la ficha de la otra persona desde la cabecera (avatar o nombre).
  ///
  /// La ficha (`PersonDetailScreen`) pide un `NearbyUser` completo y aquí sólo
  /// hay el nombre y el mood que trajo la fila del chat, así que se pide el
  /// perfil entero con `personById` — la misma foto de datos que arma Cerca,
  /// distancia incluida. Es una llamada a la red: mientras va, el avatar se
  /// queda como está y un segundo toque no la repite.
  Future<void> _abrirFicha(String otherUid) async {
    await abrirFichaPersona(
      context,
      ref,
      otherUid,
      ocupado: () => _abriendoFicha,
      marcarOcupado: (v) => setState(() => _abriendoFicha = v),
    );
  }

  /// Tirar hacia arriba con la lista al final alterna el modo, como en
  /// Instagram. El umbral (90 px) evita que un scroll normal lo dispare, y el
  /// centinela negativo impide repetirlo hasta soltar el dedo.
  bool _onScroll(ScrollNotification n, ChatMode actual) {
    if (n is ScrollEndNotification) {
      _tiron = 0;
      return false;
    }
    if (n is OverscrollNotification && n.overscroll > 0) {
      _tiron += n.overscroll;
      if (_tiron > 90) {
        _tiron = -100000;
        _cambiarModo(actual == ChatMode.temporal ? ChatMode.fijo : ChatMode.temporal);
      }
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final me = ref.watch(meProvider).value;
    final msgs = ref.watch(messagesProvider(widget.chatId)).value;
    final other = widget.otherName;
    final chatsAsync = ref.watch(chatsProvider);
    final chats = chatsAsync.value ?? const <Chat>[];
    final chat = chats.where((c) => c.id == widget.chatId).firstOrNull;

    // Bloquear borra el chat por los dos lados. Si desaparece mientras estás
    // dentro, esta pantalla se queda huérfana: salimos solos.
    if (chatsAsync.hasValue && chat == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) Navigator.of(context).maybePop();
      });
    }

    // EL MODO SALE DE SU PROPIO DOCUMENTO, no de la fila de la lista de chats.
    //
    // De aquí cuelga el aspecto entero de la pantalla, y de la lista llegaba
    // con segundos de retraso (ver `Repo.watchChatMode`): al volver al modo
    // fijo el aviso decía "Modo fijo" y el hilo seguía oscuro un buen rato.
    // `chat?.mode` se queda sólo como red mientras el listener del documento
    // da su primer valor, que es el mismo dato por otra puerta.
    final modo = ref.watch(chatModeProvider(widget.chatId)).value ?? chat?.mode ?? ChatMode.fijo;
    final temporal = modo == ChatMode.temporal;
    // Todo el color se deriva AQUÍ, en cada `build`, de `modo` y de nada más:
    // no hay ningún color guardado ni ninguna bandera de "estuve en temporal",
    // así que alternar mil veces deja siempre el aspecto que toca.
    final p = _Paleta(temporal);

    // Bajar al final cuando cambia el número de mensajes. La primera vez es un
    // salto seco (entrar en la conversación tiene que aterrizar ya abajo, no
    // enseñar el historial deslizándose); después sólo se sigue al hilo si
    // estabas mirando el final, para no arrancarte de donde estabas leyendo.
    if (msgs != null && msgs.length != _pintados) {
      final primera = _pintados < 0;
      final pegado =
          !_scroll.hasClients || _scroll.position.pixels >= _scroll.position.maxScrollExtent - 150;
      _pintados = msgs.length;
      if (primera || pegado) _alFondo(animar: !primera);
    }

    return AnimatedContainer(
      duration: T.mBase,
      color: p.fondo,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          child: Column(
            children: [
              _ChatHeader(
                name: other,
                mood: widget.mood,
                temporal: temporal,
                paleta: p,
                onToggleMode: () => _cambiarModo(temporal ? ChatMode.fijo : ChatMode.temporal),
                onMore: () {
                  if (chat != null) showBlockReportSheet(context, ref, chat.otherUid, other, widget.mood);
                },
                onOpenProfile: chat == null ? null : () => _abrirFicha(chat.otherUid),
                onCallVoice: () => _llamar(TipoLlamada.voz, other),
                onCallVideo: () => _llamar(TipoLlamada.video, other),
              ),
              Expanded(
                child: msgs == null
                    ? const Center(child: CircularProgressIndicator(color: T.pink, strokeWidth: 2.4))
                    : NotificationListener<ScrollNotification>(
                        onNotification: (n) => _onScroll(n, modo),
                        // EL RATON TAMBIEN TIENE QUE PODER ARRASTRAR LA LISTA.
                        //
                        // El modo temporal se cambia tirando del hilo hacia
                        // arriba (`_onScroll` mira el `OverscrollNotification`),
                        // y eso es justo lo que la pista de abajo anuncia. Pero
                        // Flutter, en web y en escritorio, deja el raton FUERA
                        // de los aparatos que pueden arrastrar un scrollable:
                        // con el dedo el tiron llegaba y con el raton no se
                        // generaba ningun scroll, asi que no habia overscroll,
                        // no habia notificacion y el modo no cambiaba nunca.
                        // El boton del reloj de la cabecera si funcionaba, que
                        // es por lo que parecia "a medias".
                        // Que el raton cuente como un dedo NO se arregla aqui:
                        // lo declara `MoodiScrollBehavior` (core/theme.dart) una
                        // sola vez en el `MaterialApp` y baja hasta este hilo.
                        child: ListView(
                          controller: _scroll,
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
                          children: [
                            // LA NOTA DEL PRINCIPIO CUENTA CÓMO NACIÓ ESTE HILO.
                            //
                            // Antes era fija: "X ha aceptado tu mood". En una
                            // conversación DIRECTA —la que abre quien ya sigue
                            // al otro— eso es mentira por los dos lados: nadie
                            // ha aceptado nada. Y el directo es asimétrico,
                            // así que tampoco vale una sola frase: quien
                            // escribe sabe por qué puede hacerlo, y quien lo
                            // recibe necesita que le expliquen por qué le
                            // aparece esta conversación (por eso NO se deja sin
                            // nota: sin nada, el que recibe se queda con un
                            // chat de alguien que le ha escrito sin más).
                            //
                            // El origen sale del documento del chat
                            // (`Chat.origen`, que sella el servidor), no de una
                            // bandera en memoria: así sobrevive a la recarga y
                            // lo ven igual los dos.
                            //
                            // El camino de SOLICITUD tiene el mismo problema, y
                            // por eso también se reparte por lados: uno pidió y
                            // el otro aceptó, así que "X ha aceptado tu mood"
                            // sólo es verdad para quien pidió. Al que aceptó le
                            // decía que había aceptado el otro cuando el que
                            // aceptó fue él.
                            //
                            // Quién aceptó sale de `Chat.aceptadoPor`, sellado
                            // por el servidor al nacer el chat. Cuando no
                            // consta —chats de antes del campo, y el cruce
                            // instantáneo en el que pidieron los dos— se queda
                            // la nota de siempre, que es la que veían hasta
                            // ahora y en el cruce es verdad para ambos.
                            //
                            // Mientras la lista de chats no ha llegado no se
                            // pinta ninguna: más vale un hueco un instante que
                            // una frase que a lo mejor hay que desdecir.
                            if (chat != null)
                              _NotaSistema(
                                !chat.esDirecto
                                    ? (chat.loAcepte(me?.uid)
                                        ? t.conversationOpenedByMe(other)
                                        : t.conversationOpened(other))
                                    : chat.loAbri(me?.uid)
                                        ? t.conversationOpenedDirectMine(other)
                                        : t.conversationOpenedDirectTheirs(other),
                                paleta: p,
                              ),
                            const SizedBox(height: T.s4),
                            for (final m in msgs)
                              if (m.system)
                                _NotaSistema(textoAvisoSistema(t, m), paleta: p)
                              // El sobre de ver una vez va ANTES que la foto
                              // normal a propósito: nunca lleva `fotoUrl` (si
                              // la llevara habría miniatura), pero el orden
                              // deja escrito cuál manda.
                              else if (m.unaVez)
                                _SobreUnaVez(
                                  message: m,
                                  mine: m.sender == me?.uid,
                                  paleta: p,
                                  chatId: widget.chatId,
                                  otro: other,
                                )
                              // La NOTA DE VOZ va antes que la foto normal por
                              // el mismo motivo que el sobre de ver una vez:
                              // nunca lleva `fotoUrl`, pero el orden deja
                              // escrito cuál manda si algún día llevara las dos.
                              else if (m.esNotaVoz)
                                _BurbujaVoz(message: m, mine: m.sender == me?.uid, paleta: p)
                              else if (m.esFotoNormal)
                                _BurbujaFoto(message: m, mine: m.sender == me?.uid, paleta: p)
                              else if (m.esCompartido)
                                _BurbujaCompartido(message: m, mine: m.sender == me?.uid, paleta: p)
                              else
                                _Bubble(message: m, mine: m.sender == me?.uid, paleta: p),
                          ],
                        ),
                      ),
              ),
              _PistaModo(temporal: temporal, paleta: p),
              _Composer(
                controller: _input,
                onSend: () => _send(modo),
                onCamara: () => enviarFotoCamaraAlChat(
                  context,
                  ref,
                  chatId: widget.chatId,
                  modoChat: modo,
                  otroNombre: other,
                  otroMood: widget.mood,
                ),
                onGaleria: () => enviarFotoGaleriaAlChat(
                  context,
                  ref,
                  chatId: widget.chatId,
                  modoChat: modo,
                  otroNombre: other,
                  otroMood: widget.mood,
                ),
                onVoz: (voz) => _enviarNotaDeVoz(voz, modo),
                onSticker: () => _abrirStickers(modo),
                paleta: p,
                temporal: temporal,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ChatHeader extends StatelessWidget {
  const _ChatHeader({
    required this.name,
    required this.temporal,
    required this.paleta,
    this.mood,
    this.onMore,
    this.onToggleMode,
    this.onOpenProfile,
    this.onCallVoice,
    this.onCallVideo,
  });

  final String name;
  final Mood? mood;
  final bool temporal;
  final _Paleta paleta;
  final VoidCallback? onMore;
  final VoidCallback? onToggleMode;

  /// Abre la ficha de la otra persona. El avatar y el nombre son el camino que
  /// todo el mundo prueba primero; sin esto, desde el chat no había forma de
  /// llegar a sus historias ni a su perfil.
  final VoidCallback? onOpenProfile;

  /// Llamada de voz y videollamada — abren `LlamadaScreen` (ver `llamada.dart`
  /// para qué es real ahí y qué no).
  ///
  /// Van con el MISMO color neutro que el resto de iconos de la cabecera
  /// (`paleta.texto`: tinta sobre claro, blanco sobre el oscuro del modo
  /// temporal). Antes el teléfono iba en ámbar y la cámara en lila: eran las
  /// dos únicas cosas de color de toda la barra y, al no significar nada el
  /// color, se leían como tres iconos sin relación entre ellos. La cabecera es
  /// una fila de acciones del mismo rango y así se pinta.
  final VoidCallback? onCallVoice, onCallVideo;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    return SizedBox(
      height: T.hHeader,
      child: Padding(
        padding: T.screenPad,
        child: Row(
          children: [
            GestureDetector(
              onTap: () => Navigator.of(context).maybePop(),
              behavior: HitTestBehavior.opaque,
              child: SizedBox(
                width: 34,
                height: T.touchMin,
                child: Icon(Icons.arrow_back_ios_new, size: 20, color: paleta.texto),
              ),
            ),
            // Avatar y nombre son un solo destino: llevan a la ficha.
            Expanded(
              child: Semantics(
                container: true,
                button: true,
                label: t.conversationOpenProfile(name),
                // La acción va también en el nodo de semántica, no sólo en el
                // `GestureDetector`: con la capa de accesibilidad encendida es
                // ese nodo el que recibe el toque, y sin `onTap` se lo tragaba
                // sin llamar a nadie (comprobado con Playwright).
                onTap: onOpenProfile,
                excludeSemantics: true,
                child: GestureDetector(
                  onTap: onOpenProfile,
                  behavior: HitTestBehavior.opaque,
                  child: Row(
                    children: [
                      MAvatar(name, mood: mood, size: 36, ringWidth: 2),
                      const SizedBox(width: T.s3),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              name,
                              style: T.body.copyWith(fontSize: 16, fontWeight: FontWeight.w600, color: paleta.texto),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 2),
                            Row(
                              children: [
                                // En temporal el subtítulo deja de hablar del
                                // mood y dice lo único que importa saber ahí
                                // dentro.
                                if (temporal)
                                  const Icon(Icons.timer_outlined, size: 11, color: T.pink)
                                else
                                  Container(
                                    width: 6,
                                    height: 6,
                                    decoration: BoxDecoration(color: mood?.solid ?? T.gray400, shape: BoxShape.circle),
                                  ),
                                const SizedBox(width: 5),
                                Flexible(
                                  child: Text(
                                    temporal
                                        ? t.conversationHeaderTemporal
                                        : t.conversationStatus(mood?.etiqueta(t) ?? t.moodNone),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: T.overline.copyWith(
                                      fontWeight: FontWeight.w500,
                                      letterSpacing: 0,
                                      color: temporal ? T.pink : T.gray500,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            Semantics(
              button: true,
              label: context.t.conversationCallVoice,
              child: IconAction(Icons.call_outlined, color: paleta.texto, onTap: onCallVoice, size: 21),
            ),
            Semantics(
              button: true,
              label: context.t.conversationCallVideo,
              child: IconAction(Icons.videocam_outlined, color: paleta.texto, onTap: onCallVideo, size: 22),
            ),
            // El gesto solo no basta: quien no lo conozca necesita un botón.
            // El relleno del reloj ya dice que el modo temporal está puesto, y
            // el color se queda en el neutro de la fila: si sólo éste cambiara
            // de color volveríamos a tener tres iconos de tres colores.
            IconAction(temporal ? Icons.timer : Icons.timer_outlined, color: paleta.texto, onTap: onToggleMode),
            IconAction(Icons.more_horiz, color: paleta.texto, onTap: onMore),
          ],
        ),
      ),
    );
  }
}

/// La frase de un aviso del sistema, en el idioma de quien mira.
///
/// El servidor sella un CÓDIGO (`Message.evento`) y el nombre de quien lo hizo
/// (`Message.actor`), y la frase se monta aquí. Tiene que ser así: el aviso se
/// guarda en el hilo para siempre y **lo leen los dos**, que no tienen por qué
/// compartir idioma. Redactado en el servidor sólo podía estar en uno —hasta
/// hoy, en castellano— y ahí se quedaba.
///
/// Sin código se devuelve el texto guardado tal cual, que es lo que llevan los
/// avisos escritos ANTES de este cambio: siguen leyéndose como siempre en vez de
/// desaparecer del hilo.
String textoAvisoSistema(AppLocalizations t, Message m) => switch (m.evento) {
  'modoTemporal' => t.conversationModeTemporalNotice(m.actor),
  'modoFijo' => t.conversationModeFixedNotice(m.actor),
  _ => m.text,
};

/// Aviso centrado dentro del hilo. Lo usan tanto la cabecera de "ha aceptado
/// tu mood" como los cambios de modo, que el servidor escribe como mensaje
/// para que las dos personas los vean por escrito.
class _NotaSistema extends StatelessWidget {
  const _NotaSistema(this.text, {required this.paleta});

  final String text;
  final _Paleta paleta;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Center(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: BoxDecoration(color: paleta.chip, borderRadius: T.brSm),
          child: Text(
            text,
            textAlign: TextAlign.center,
            style: T.caption.copyWith(fontSize: 12, color: paleta.textoChip),
          ),
        ),
      ),
    );
  }
}

/// Pista del gesto, justo encima del campo de escribir. Sin esto el modo
/// temporal sería una función que nadie encuentra.
///
/// La flecha apunta **siempre hacia arriba** y el texto dice siempre "hacia
/// arriba", en los dos sentidos: el gesto es el mismo para entrar y para salir
/// (`_onScroll` sólo mira `overscroll > 0`). Antes, en temporal, decía "Desliza
/// para volver al modo fijo" con la flecha hacia abajo y quien tiraba hacia
/// abajo no conseguía nada.
class _PistaModo extends StatelessWidget {
  const _PistaModo({required this.temporal, required this.paleta});

  final bool temporal;
  final _Paleta paleta;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 2),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.keyboard_arrow_up, size: 14, color: paleta.tenue),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              temporal ? context.t.conversationHintToFixed : context.t.conversationHintToTemporal,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: T.overline.copyWith(fontWeight: FontWeight.w500, letterSpacing: 0, color: paleta.tenue),
            ),
          ),
        ],
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble({required this.message, required this.mine, required this.paleta});

  final Message message;
  final bool mine;
  final _Paleta paleta;

  @override
  Widget build(BuildContext context) {
    // Un sticker (o cualquier emoji suelto) no lleva burbuja: se pinta grande,
    // igual que hacen el resto de apps de chat con un emoji único. Y se pinta
    // con la fuente de emoji de la app, que es lo que hace que en web sea un
    // emoji y no un cuadradito — ver `chat_emoji.dart`.
    final sticker = _esStickerEmoji(message.text);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: mine ? CrossAxisAlignment.end : CrossAxisAlignment.start,
        children: [
          sticker
              ? Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Text(message.text, style: estiloEmoji(const TextStyle(fontSize: 46))),
                )
              : ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.76),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    decoration: BoxDecoration(
                      color: mine ? T.pink : paleta.burbujaOtro,
                      borderRadius: BorderRadius.only(
                        topLeft: const Radius.circular(20),
                        topRight: const Radius.circular(20),
                        bottomLeft: Radius.circular(mine ? 20 : 6),
                        bottomRight: Radius.circular(mine ? 6 : 20),
                      ),
                    ),
                    // `estiloEmoji`: un "vale 👍" dentro de una frase también
                    // tiene que verse, no sólo el emoji suelto.
                    child: Text(
                      message.text,
                      style: estiloEmoji(T.body.copyWith(color: mine ? T.white : paleta.textoOtro)),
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

/// Hora, reloj del modo temporal y ✓ de leído. Está aparte porque lo llevan
/// igual las tres burbujas: texto, foto normal y sobre de ver una vez.
class _PieBurbuja extends StatelessWidget {
  const _PieBurbuja({required this.message, required this.mine, required this.paleta});

  final Message message;
  final bool mine;
  final _Paleta paleta;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Un mensaje temporal lleva su reloj: se sabe cuál se va a ir
        // aunque el hilo tenga mensajes de los dos modos mezclados.
        if (message.esTemporal) ...[Icon(Icons.timer_outlined, size: 11, color: paleta.tenue), const SizedBox(width: 3)],
        Text(
          _hhmm(message.createdAt),
          style: T.overline.copyWith(fontWeight: FontWeight.w500, letterSpacing: 0, color: paleta.tenue),
        ),
        // **LOS TICS. Tres estados, y los tres se pueden MEDIR.**
        //
        // Aquí había un solo tic que cambiaba de color, y no distinguía «ha
        // salido» de «lo ha leído»: el mismo dibujo para las dos cosas y sólo
        // un tono de diferencia.
        //
        //   · reloj   → `pending`: todavía no está escrito en el servidor;
        //   · un tic  → escrito. Enviado;
        //   · dos tics en rosa → `read`: la otra persona lo ha abierto.
        //
        // **NO hay «entregado»** —los dos tics grises de otras apps— y no es un
        // olvido: en moodi no existe el dato. Nadie acusa recibo desde el
        // aparato de la otra persona; sólo se sabe que el mensaje está escrito
        // (eso es el tic) y que lo ha leído (eso es `read`). Pintar dos tics
        // grises entre medias sería inventarse un estado que no mide nada. Lo
        // que haría falta para tenerlo está escrito en `docs/vistos.md`.
        if (mine) ...[
          const SizedBox(width: 3),
          Icon(
            message.pending
                ? Icons.schedule
                : message.read
                    ? Icons.done_all
                    : Icons.check,
            size: 12,
            color: message.read ? T.pink : paleta.tenue,
          ),
        ],
      ],
    );
  }
}

/// Compositor completo: cámara propia (círculo de color), campo con
/// mic/galería/sticker dentro de la píldora y enviar.
///
/// **Ya no hay botón "+"**. Colgaban de él "compartir mood" y "compartir
/// ubicación", y el dueño las quitó las dos: un mood ya se ve en la cabecera y
/// en el avatar, y una ubicación mandada como enlace de Google Maps no era
/// moodi. Al irse, la barra queda con dos círculos rosas —cámara y enviar— uno
/// a cada lado de la píldora, simétricos y con el mismo hueco.
///
/// Sólo esos dos llevan color de fondo — el resto son iconos outline neutros,
/// como en la referencia.
class _Composer extends StatefulWidget {
  const _Composer({
    required this.controller,
    required this.onSend,
    required this.onCamara,
    required this.onGaleria,
    required this.onVoz,
    required this.onSticker,
    required this.paleta,
    required this.temporal,
  });

  final TextEditingController controller;
  final VoidCallback onSend, onCamara, onGaleria, onSticker;

  /// Se llama con la nota ya grabada. Mandarla es cosa de la pantalla;
  /// grabarla, de aquí. Devuelve un `Future` a propósito: mientras sube, el
  /// compositor enseña que está enviando en vez de quedarse mudo.
  final Future<void> Function(_VozGrabada) onVoz;
  final _Paleta paleta;
  final bool temporal;

  @override
  State<_Composer> createState() => _ComposerState();
}

class _ComposerState extends State<_Composer> {
  final _grabadora = _Grabadora();

  bool _grabando = false;

  /// Grabando SIN el dedo puesto. Es el camino principal (ver la explicación
  /// larga en el micro, más abajo): mientras es `true` la barra recibe toques
  /// —la papelera funciona— y la flecha es la que envía.
  bool _manosLibres = false;
  bool _cancelando = false;
  bool _ocupado = false;

  /// Subiendo la nota. La flecha se pone en espera para que no parezca que no
  /// ha hecho nada mientras el fichero viaja.
  bool _subiendo = false;
  Duration _tiempo = Duration.zero;
  Timer? _reloj;
  StreamSubscription<Amplitude>? _subNivel;
  final _niveles = <double>[];

  @override
  void dispose() {
    _reloj?.cancel();
    _subNivel?.cancel();
    // Si la pantalla se cierra con el dedo puesto, la grabación se tira: no se
    // manda una nota que nadie llegó a soltar.
    if (_grabando) _grabadora.cancelar();
    _grabadora.soltar();
    super.dispose();
  }

  /// Empezar a grabar. El permiso se pide AQUÍ y su negativa se dice: un micro
  /// que no hace nada y no explica por qué es lo que ya se encontró el dueño
  /// una vez.
  Future<void> _empezar({required bool manosLibres}) async {
    if (_grabando || _ocupado || _subiendo) return;
    final t = context.t;
    setState(() => _ocupado = true);
    try {
      final ok = await _grabadora.tienePermiso();
      if (!ok) {
        if (mounted) showToast(context, t.chatVoiceNoPermission, icon: Icons.mic_off_outlined);
        return;
      }
      await _grabadora.empezar();
    } catch (e) {
      // Se deja rastro en la consola además del aviso en pantalla: el fallo que
      // tuvo esto la primera vez —`MissingPluginException`, el registrante de
      // plugins de web se había quedado viejo en la caché de compilación— era
      // invisible desde la interfaz y sólo se vio por aquí.
      debugPrint('moodi-voz: no se pudo arrancar la grabación: $e');
      if (mounted) showToast(context, t.chatVoiceRecordError, icon: Icons.mic_off_outlined);
      return;
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
    if (!mounted) return;
    HapticFeedback.mediumImpact();
    setState(() {
      _grabando = true;
      _manosLibres = manosLibres;
      _cancelando = false;
      _tiempo = Duration.zero;
      _niveles.clear();
    });
    _reloj = Timer.periodic(const Duration(milliseconds: 100), (_) {
      if (!mounted) return;
      setState(() => _tiempo += const Duration(milliseconds: 100));
      // Tope: se corta y se manda lo grabado. Perder dos minutos de voz por
      // pasarse un segundo sería el peor final posible.
      if (_tiempo >= kNotaVozMax) {
        showToast(context, context.t.chatVoiceMaxReached, icon: Icons.timer_outlined);
        _terminar(enviar: true);
      }
    });
    _subNivel = _grabadora.nivel.listen((a) {
      if (!mounted) return;
      // `current` viene en dBFS (0 es el máximo, -45 el silencio de sala).
      final v = ((a.current + 45) / 45).clamp(0.0, 1.0);
      setState(() {
        _niveles.add(v);
        // Caben unas 16 barras en el hueco que deja el contador; guardar más
        // sólo servía para que se salieran por el lado.
        if (_niveles.length > 16) _niveles.removeAt(0);
      });
    });
  }

  Future<void> _terminar({required bool enviar}) async {
    if (!_grabando) return;
    _reloj?.cancel();
    _reloj = null;
    await _subNivel?.cancel();
    _subNivel = null;
    final duracion = _tiempo;
    setState(() {
      _grabando = false;
      _manosLibres = false;
      _cancelando = false;
      _niveles.clear();
    });

    if (!enviar) {
      await _grabadora.cancelar();
      if (mounted) showToast(context, context.t.chatVoiceCancelled, icon: Icons.delete_outline);
      return;
    }
    if (duracion < _kNotaVozMin) {
      await _grabadora.cancelar();
      if (mounted) showToast(context, context.t.chatVoiceTooShort, icon: Icons.mic_none_outlined);
      return;
    }
    try {
      final voz = await _grabadora.parar(duracion);
      if (voz == null) {
        if (mounted) showToast(context, context.t.chatVoiceRecordError, icon: Icons.mic_off_outlined);
        return;
      }
      setState(() => _subiendo = true);
      await widget.onVoz(voz);
      if (mounted) setState(() => _subiendo = false);
    } catch (e) {
      if (mounted) setState(() => _subiendo = false);
      debugPrint('moodi-voz: no se pudo cerrar la grabación: $e');
      if (mounted) showToast(context, context.t.chatVoiceRecordError, icon: Icons.mic_off_outlined);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final paleta = widget.paleta;
    final temporal = widget.temporal;
    final controller = widget.controller;
    final onSend = widget.onSend;
    final onCamara = widget.onCamara;
    final onGaleria = widget.onGaleria;
    final onSticker = widget.onSticker;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 8, 20, 12 + MediaQuery.of(context).viewInsets.bottom),
      child: Stack(
        children: [
          Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          // Cámara propia (con filtros): abre `CamaraScreen` directamente, sin
          // hoja de por medio — es el único botón "de color" del compositor.
          Semantics(
            button: true,
            label: t.conversationOpenCamera,
            child: GestureDetector(
              // Fuera de la barra y por tanto pulsable: mientras se graba se
              // apaga, que abrir la cámara a media nota no lleva a nada bueno.
              onTap: _grabando || _subiendo ? null : onCamara,
              child: Container(
                width: 44,
                height: 44,
                alignment: Alignment.center,
                decoration: const BoxDecoration(color: T.pink, shape: BoxShape.circle),
                child: const Icon(Icons.photo_camera_outlined, size: 20, color: T.white),
              ),
            ),
          ),
          const SizedBox(width: T.s2),
          Expanded(
            child: Container(
              height: 48,
              padding: const EdgeInsets.only(left: 18, right: 4),
              decoration: BoxDecoration(color: paleta.campo, borderRadius: T.brFull),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: controller,
                      textAlignVertical: TextAlignVertical.center,
                      style: T.body.copyWith(color: paleta.texto),
                      cursorColor: T.pink,
                      maxLength: 1000,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => onSend(),
                      decoration: InputDecoration(
                        isDense: true,
                        counterText: '',
                        border: InputBorder.none,
                        // El campo también dice el modo: es lo último que se
                        // mira antes de escribir.
                        hintText: temporal ? t.conversationInputHintTemporal : t.conversationInputHint,
                        hintStyle: T.body.copyWith(color: temporal ? T.gray400 : T.gray500),
                      ),
                    ),
                  ),
                  // ── EL MICRO ────────────────────────────────────────
                  //
                  // **Un toque corto graba y SE QUEDA GRABANDO**, sin sujetar
                  // nada. Ése es el camino principal, y no es una preferencia:
                  // sujetar el dedo obliga a grabar con el móvil en la mano y
                  // la mano quieta, y deja sin salida a quien levanta el dedo
                  // —que es exactamente lo que pasó—. Con las manos libres, lo
                  // que cierra la nota es la FLECHA, y lo que la tira es la
                  // PAPELERA de la barra. Dos salidas visibles y con etiqueta.
                  //
                  // Mantener pulsado sigue funcionando para quien lo trae
                  // aprendido de WhatsApp: graba mientras sujetas y al soltar
                  // envía. Con una red importante — si sueltas antes del mínimo
                  // (0,7 s), en vez de tirar la nota **se pasa a manos
                  // libres**. Si no, un toque un poco largo (los 500 ms que
                  // Flutter necesita para llamarlo pulsación larga) caería en
                  // el hueco entre las dos formas y no grabaría nada, que es la
                  // peor manera de estrenar una función.
                  //
                  // NO hay `onLongPressCancel`: se dispara también al final de
                  // un toque corto, y ahí cancelaría la grabación que ese mismo
                  // toque acaba de arrancar.
                  Semantics(
                    button: true,
                    label: t.conversationVoiceNote,
                    hint: t.chatVoiceTapHint,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () {
                        if (_grabando) return; // ya está grabando: manda la flecha
                        _empezar(manosLibres: true);
                      },
                      onLongPressStart: (_) => _empezar(manosLibres: false),
                      onLongPressMoveUpdate: (d) {
                        final cancelar = d.localOffsetFromOrigin.dx < -_kCancelarPx;
                        if (cancelar != _cancelando) {
                          HapticFeedback.selectionClick();
                          setState(() => _cancelando = cancelar);
                        }
                      },
                      onLongPressEnd: (_) {
                        if (_cancelando) {
                          _terminar(enviar: false);
                          return;
                        }
                        // Soltar demasiado pronto no tira la nota: la deja
                        // grabando sola. Ver la explicación de arriba.
                        if (_grabando && _tiempo < _kNotaVozMin) {
                          setState(() => _manosLibres = true);
                          return;
                        }
                        _terminar(enviar: true);
                      },
                      child: SizedBox(
                        width: 34,
                        height: 44,
                        child: Icon(
                          _grabando ? Icons.mic : Icons.mic_none_outlined,
                          size: 21,
                          color: _grabando ? T.pink : paleta.texto,
                        ),
                      ),
                    ),
                  ),
                  _MiniIcon(icon: Icons.image_outlined, label: t.conversationOpenGallery, color: paleta.texto, onTap: onGaleria),
                  _MiniIcon(icon: Icons.emoji_emotions_outlined, label: t.conversationStickers, color: paleta.texto, onTap: onSticker),
                ],
              ),
            ),
          ),
          // Mismo hueco que a la izquierda de la píldora: sin el "+" la barra
          // queda simétrica y los dos círculos rosas se leen como pareja.
          const SizedBox(width: T.s2),
          // EL BOTÓN DE ENVIAR, MIENTRAS SE GRABA, ENVÍA LA NOTA.
          //
          // Aquí estaba el fallo de "le doy a enviar y no se envía": la forma
          // de mandar una nota es soltar el micro, pero el círculo rosa seguía
          // siendo el de enviar TEXTO y, con el campo vacío, `_send` se iba por
          // la puerta de atrás sin decir nada. Cualquiera que grabe con un dedo
          // y toque el botón con otro se encuentra con que no pasa nada.
          //
          // La interacción sigue siendo UNA: mantener pulsado graba, soltar
          // envía. Lo que se arregla es que este botón deje de ser un callejón
          // sin salida — hace lo mismo que soltar, no una segunda forma de
          // grabar. Por eso durante la grabación no cambia de sitio ni de
          // color: es el mismo "enviar" de siempre, aplicado a lo que hay entre
          // manos, que ahora es una nota de voz.
          // Y APAGADO CUANDO NO HAY NADA QUE ENVIAR.
          //
          // Con el campo vacío salía rosa sólido, idéntico al activo, y al
          // pulsarlo no pasaba nada: un botón que se ofrece y no responde se
          // lee como la app rota, no como "escribe algo primero". Grabando una
          // nota sí hay algo que enviar aunque el campo esté vacío, así que
          // entonces sigue encendido.
          ValueListenableBuilder<TextEditingValue>(
            valueListenable: controller,
            builder: (context, valor, _) {
              final hayQueEnviar = _grabando || _subiendo || valor.text.trim().isNotEmpty;
              return Semantics(
            button: true,
            enabled: hayQueEnviar,
            label: _grabando ? t.chatVoiceSend : t.conversationSend,
            child: GestureDetector(
              onTap: !hayQueEnviar || _subiendo ? null : (_grabando ? () => _terminar(enviar: true) : onSend),
              behavior: HitTestBehavior.opaque,
              child: Container(
                width: 44,
                height: 44,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: hayQueEnviar ? T.pink : paleta.chip,
                  shape: BoxShape.circle,
                ),
                // Mientras la nota sube, el botón lo dice. Un botón que se
                // queda igual durante dos segundos de subida se lee como un
                // botón que no ha hecho nada, que es de lo que venimos.
                child: _subiendo
                    ? const SizedBox(
                        width: 19,
                        height: 19,
                        child: CircularProgressIndicator(strokeWidth: 2.2, color: T.white),
                      )
                    : Icon(
                        _grabando
                            ? Icons.arrow_upward
                            : (temporal ? Icons.timer_outlined : Icons.arrow_forward),
                        size: 19,
                        color: hayQueEnviar ? T.white : paleta.tenue,
                      ),
              ),
            ),
              );
            },
          ),
            ],
          ),
          // La barra de grabar va ENCIMA, tapando la píldora, y NO recibe
          // toques: el dedo tiene que seguir llegando al micro de debajo o el
          // `onLongPressEnd` no llegaría nunca y soltar no pararía nada.
          if (_grabando)
            Positioned(
              left: 44 + T.s2,
              right: 44 + T.s2,
              top: 0,
              bottom: 0,
              // Sujetando el dedo, la barra NO puede recibir toques: el dedo
              // tiene que seguir llegando al micro de debajo o el
              // `onLongPressEnd` no llegaría nunca y soltar no pararía nada.
              // Con las manos libres es al revés: la barra es lo único que hay
              // ahí y su papelera tiene que funcionar.
              child: IgnorePointer(
                ignoring: !_manosLibres,
                child: _BarraGrabando(
                  tiempo: _tiempo,
                  niveles: _niveles,
                  cancelando: _cancelando,
                  paleta: paleta,
                  onCancelar: _manosLibres ? () => _terminar(enviar: false) : null,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Icono pequeño con etiqueta de accesibilidad, para los botones del
/// compositor que no llevan círculo de color: galería y sticker.
class _MiniIcon extends StatelessWidget {
  const _MiniIcon({required this.icon, required this.label, required this.color, required this.onTap});

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: SizedBox(width: 34, height: 44, child: Icon(icon, size: 21, color: color)),
      ),
    );
  }
}
