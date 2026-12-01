import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/models.dart';
import 'core/widgets.dart';
import 'screens/camara.dart';
import 'screens/chat.dart';
import 'screens/home.dart';
import 'screens/nearby.dart';
import 'screens/profile.dart';
import 'state.dart';

/// Contenedor de pestañas. Encima viven las capas globales: el sheet del mood
/// entrante y la pantalla de mood aceptado.
class Shell extends ConsumerStatefulWidget {
  const Shell({super.key});

  @override
  ConsumerState<Shell> createState() => _ShellState();
}

class _ShellState extends ConsumerState<Shell> {
  int _index = 0;
  final _shown = <String>{};
  final _celebrated = <String>{};
  bool _busy = false;

  /// Si ya ha llegado la PRIMERA lista de solicitudes pendientes.
  ///
  /// Las que ya estaban esperando cuando abriste la app no se sacan solas:
  /// tienen su sitio (la campana y la pantalla de Solicitudes) y sacarlas
  /// encima de esa misma lista es lo que hacía que, nada más entrar, te
  /// saltara la hoja de una persona sobre la fila de otra.
  bool _colaArrancada = false;

  /// Las pestañas que se pueden pedir por URL, con el nombre que se escribe.
  ///
  /// La 2 no está: es el hueco del botón de la cámara, que no es una pestaña.
  static const _pestanasPorNombre = {
    'home': 0, 'cerca': 1, 'chat': 3, 'chats': 3, 'perfil': 4,
  };

  @override
  void initState() {
    super.initState();
    // Cada arranque con sesión refresca `lastOnline`. Cerca descarta a quien
    // lleva más de 24 h sin él, y hasta ahora sólo se escribía al dar la
    // ubicación (alta, botón de Home o tirar para refrescar en Cerca): quien
    // ya tenía posición guardada desaparecía de Cerca para todos al día
    // siguiente aunque abriera la app cada día. `touch()` ya existía y no lo
    // llamaba nadie. (9-nov-2026, visto en producción con la cuenta demo.)
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ref.read(repoProvider).touch();
    });
    // `?ir=perfil` abre directamente esa pestaña. Se hace aquí y con `go()`
    // —no poniendo `_index` a mano— porque la pestaña vive en dos sitios (el
    // `IndexedStack` y `pestanaActivaProvider`) y `go()` es lo único que mueve
    // los dos a la vez.
    final pedida = _pestanasPorNombre[Uri.base.queryParameters['ir']];
    if (pedida != null && pedida != _index) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) go(pedida);
      });
    }
  }

  void go(int i) {
    setState(() => _index = i);
    // Que la pantalla que se abre pueda enterarse. Con `IndexedStack` no se
    // vuelve a montar nada al cambiar de pestaña, así que sin esto una
    // pantalla no distingue "llevo aquí toda la sesión" de "me acaban de
    // abrir". Ver `pestanaActivaProvider`.
    ref.read(pestanaActivaProvider.notifier).pon(i);
  }

  @override
  Widget build(BuildContext context) {
    // ── Cola de moods entrantes ──────────────────────────────────────────
    // Sólo se saca sola la solicitud que llega MIENTRAS estás mirando: un id
    // que no estaba en la emisión anterior. Antes se sacaba "la primera que no
    // hayas visto ya", y esa frase, con la lista cambiando debajo, es lo que
    // el dueño describió como «cuando aceptas una en solicitudes se abre la
    // otra»:
    //
    //   aceptas a Bruno → `incomingProvider` vuelve a emitir porque Bruno ya
    //   no está pendiente → quedan Aitana y Claudia, ninguna "vista" → se abre
    //   sola la hoja de Claudia encima. Tú no habías tocado a Claudia, y la
    //   pantalla de "Solicitud aceptada" que sí tocaba no llegaba a verse
    //   porque la hoja se le ponía delante.
    //
    // Comprobado el 21-ago con tres solicitudes a la vez (`qa/acepta3.mjs`):
    // en la BASE se aceptaba a quien tocaba —el fallo nunca fue ése, no se ha
    // abierto ningún chat con quien no debía—, lo que se abría de más era esta
    // hoja. Mirando los ids nuevos, resolver una no abre ninguna: al resolver,
    // la lista sólo ENCOGE, y de una lista que encoge no sale ningún id nuevo.
    ref.listen<AsyncValue<List<Like>>>(incomingProvider, (prev, next) {
      final list = next.value;
      if (list == null) return;
      if (!_colaArrancada) {
        // La primera hornada se da por vista sin enseñarla: estaban ahí antes
        // de que abrieras la app.
        _colaArrancada = true;
        for (final l in list) _shown.add(l.id);
        return;
      }
      if (list.isEmpty || _busy) return;
      final antes = {for (final l in prev?.value ?? const <Like>[]) l.id};
      Like? nueva;
      for (final l in list) {
        if (!antes.contains(l.id) && !_shown.contains(l.id)) { nueva = l; break; }
      }
      if (nueva == null) return;
      final like = nueva;
      _shown.add(like.id);
      _busy = true;
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        await showIncomingMoodSheet(context, ref, like);
        _busy = false;
      });
    });

    // Mood aceptado: se celebra una sola vez por conversación.
    ref.listen<AsyncValue<List<Chat>>>(chatsProvider, (prev, next) {
      final before = prev?.value;
      final now = next.value;
      if (before == null || now == null) return;
      final ids = before.map((c) => c.id).toSet();
      // Los nuevos, EL MÁS RECIENTE PRIMERO. Recorrer `now` tal cual dejaba la
      // elección en manos del orden en que Firestore devuelve los documentos
      // (por id), así que si en la misma emisión aparecían dos chats se
      // celebraba uno cualquiera de los dos. Con `lastUpdate` se celebra el
      // que acaba de abrirse, que es el que la persona está esperando ver.
      final nuevos = [for (final c in now) if (!ids.contains(c.id)) c]
        ..sort((a, b) => (b.lastUpdate ?? DateTime(0)).compareTo(a.lastUpdate ?? DateTime(0)));
      for (final c in nuevos) {
        if (!_celebrated.contains(c.id)) {
          _celebrated.add(c.id);
          // El chat abierto por la vía DIRECTA no se celebra: ahí no ha habido
          // solicitud ni aceptación que marcar, y entrar en la conversación ya
          // es la confirmación. Se deja apuntado como celebrado igual, para que
          // el rótulo no aparezca más tarde por la puerta de atrás.
          //
          // Se mira TAMBIÉN `esDirecto`, que viene del documento del chat: la
          // lista en memoria sólo la rellena quien abre la conversación, así
          // que al OTRO le saltaba "Solicitud aceptada · Ya podéis hablar" por
          // un chat que nadie le había pedido ni él había aceptado. Es el
          // mismo rótulo dando por hecho un solo lado que la nota del hilo.
          if (chatsAbiertosEnDirecto.contains(c.id) || c.esDirecto) continue;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) =>
                    MoodAcceptedScreen(chat: c, myName: ref.read(meProvider).value?.name ?? '', onMessage: () => go(3)),
                fullscreenDialog: true,
              ),
            );
          });
          break;
        }
      }
    });

    final chats = ref.watch(chatsProvider).value ?? const <Chat>[];
    final unread = chats.where((c) => c.unread > 0).length;
    final pending = (ref.watch(incomingProvider).value ?? const <Like>[]).isNotEmpty;

    return Scaffold(
      body: IndexedStack(
        index: _index,
        children: [
          // El hueco del medio se queda con un widget vacío para NO mover los
          // índices de las demás pestañas: la cámara ya no es una pestaña (el
          // FAB abre su flujo por encima de todo), pero Home sigue siendo la 0,
          // Cerca la 1, Chat la 3 y Perfil la 4, como en la barra.
          HomeScreen(
              onGoNearby: () => go(1),
              onGoShare: () => abrirFlujoFoto(context),
              onGoProfile: () => go(4)),
          const NearbyScreen(),
          const SizedBox.shrink(),
          ChatsScreen(onDiscover: () => go(1)),
          ProfileScreen(onGoHome: () => go(0)),
        ],
      ),
      bottomNavigationBar: MTabBar(
        index: _index,
        onTap: go,
        // El botón central del handoff nuevo es la cámara: abre S70 → S71 → S73.
        onCamera: () => abrirFlujoFoto(context),
        chatBadge: unread,
        profileDot: pending,
      ),
    );
  }
}
