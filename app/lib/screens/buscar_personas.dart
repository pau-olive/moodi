import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/backend.dart';
import '../core/arroba.dart';
import '../core/busqueda.dart';
import '../core/busqueda_moodi.dart';
import '../core/i18n.dart';
import '../core/models.dart';
import '../core/mood.dart';
import '../core/tokens.dart';
import '../core/widgets.dart';
import '../data/arrobas.dart';
import '../core/abrir_ficha.dart';
import '../state.dart';
import '../widgets/arroba_etiqueta.dart';
import 'nearby.dart' show PersonDetailScreen;

/// **Buscar personas**, en toda la app.
///
/// ── Qué cambió y por qué ─────────────────────────────────────────────────
/// Esto era una hoja pequeña asomada desde abajo que buscaba SÓLO entre la
/// gente que la pantalla ya tenía cargada, y lo decía en letra pequeña
/// ("entre la gente que tienes cerca ahora"). El dueño lo vio y fue claro:
/// «esto es horrible, ha de abrir un buscador normal», y antes: «el buscar
/// persona es global y ha de funcionar como otra pestaña: pones el nombre y te
/// salga».
///
/// De ahí las cuatro decisiones de esta pantalla:
///
///  1. **Es una pantalla, no un cajón.** Se empuja como ruta entera. Un
///     buscador es un sitio al que vas, no algo que se asoma y te deja media
///     pantalla.
///  2. **Es global.** Los nombres los busca el servidor en TODA la base
///     (`buscarPersonas`, en `firebase/functions/index.js`), no en lo que
///     hubiera cargado. Ya no hay ninguna aclaración que leer: lo que se
///     promete es lo que hace.
///  3. **Se puede usar nada más abrirla.** El foco entra solo en el campo. Sin
///     un toque previo para empezar a escribir.
///  4. **El hueco vacío hace algo.** Mientras no hay consulta no se pone un
///     cartel en medio de la nada: se enseña a la gente que tienes cerca, que
///     la app ya se ha bajado para Cerca y no cuesta ni una consulta más. Es lo
///     más parecido a "lo que ibas a buscar" que se puede ofrecer gratis.
///
/// ── El reparto del trabajo ───────────────────────────────────────────────
/// Firestore sólo sabe buscar por prefijo, así que:
///
///   · el SERVIDOR criba por prefijo del nombre y de cada palabra del nombre,
///     y de paso quita a quien te ha bloqueado, a quien has bloqueado, a quien
///     se ha escondido y a quien ha pedido no ser encontrado — eso último sólo
///     puede hacerlo él, porque depende de quién pregunta;
///   · esta pantalla AFINA con `core/busqueda.dart`, el motor de siempre, que
///     perdona erratas y ordena por parecido.
///
/// Lo que no se puede, dicho aquí para que nadie lo descubra a base de
/// pruebas: si la errata está en las primeras letras ("tiste" por "triste"),
/// la criba del servidor no llega a ver esa fila y no hay nada que afinar.
/// "tirste" sí sale, porque el prefijo "ti" acierta.
Future<void> abrirBuscarPersonas(BuildContext context) =>
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => const BuscarPersonasScreen()));

/// El nombre viejo, que es como lo llama Home hoy.
///
/// Se mantiene A PROPOSITO en vez de cambiar la llamada en `home.dart`: ese
/// fichero lo esta tocando otro agente ahora mismo y una linea cambiada por los
/// dos lados es un conflicto tonto. Ya no abre ninguna hoja —abre la pantalla
/// entera—, asi que el buscador nuevo esta en pie sin que nadie tenga que
/// tocar nada. Cuando Home quede libre, la llamada buena es
/// `abrirBuscarPersonas(context)` y esto se puede borrar.
Future<void> showBuscarPersonasSheet(BuildContext context) => abrirBuscarPersonas(context);

/// Lo justo para pintar una fila: es TODO lo que el servidor manda de alguien
/// que no conoces. Ni mood, ni ciudad, ni distancia: eso es de la ficha, y la
/// ficha ya tiene sus reglas sobre quién ve qué.
class PersonaEncontrada {
  const PersonaEncontrada({
    required this.uid,
    required this.nombre,
    this.photoUrl,
    this.privado = false,
    this.arroba,
  });

  final String uid, nombre;
  final String? photoUrl;
  final bool privado;

  /// El IDENTIFICADOR ÚNICO. Es lo que hace que dos filas con el mismo nombre
  /// dejen de ser la misma fila: «Marta» y «Marta» son indistinguibles,
  /// «@marta.ruiz» y «@marta_g» no. `null` en las cuentas que aún no lo tienen.
  final String? arroba;

  static PersonaEncontrada? de(Object? v) {
    if (v is! Map) return null;
    final uid = v['uid'];
    final nombre = v['nombre'];
    if (uid is! String || uid.isEmpty || nombre is! String) return null;
    return PersonaEncontrada(
      uid: uid,
      nombre: nombre,
      photoUrl: v['photoUrl'] as String?,
      privado: v['privado'] == true,
      arroba: v['arroba'] as String?,
    );
  }
}

class BuscarPersonasScreen extends ConsumerStatefulWidget {
  const BuscarPersonasScreen({super.key});

  @override
  ConsumerState<BuscarPersonasScreen> createState() => _BuscarPersonasScreenState();
}

class _BuscarPersonasScreenState extends ConsumerState<BuscarPersonasScreen> {
  final _ctrl = TextEditingController();
  final _foco = FocusNode();
  // El mismo anti-rebote que el resto de buscadores de moodi: sin él, escribir
  // "claudia" son siete llamadas al servidor; con 220 ms son una o dos. Aquí se
  // espera algo más que en los buscadores locales (120 ms) porque cada llamada
  // sale a la red, no a una lista que ya está en memoria.
  final _rebote = AntiRebote(espera: const Duration(milliseconds: 220));

  String _q = '';
  List<PersonaEncontrada> _res = const [];
  bool _buscando = false;
  bool _fallo = false;

  @override
  void dispose() {
    _rebote.cancela();
    _ctrl.dispose();
    _foco.dispose();
    super.dispose();
  }

  void _alEscribir(String v) {
    setState(() {
      _q = v;
      _fallo = false;
      // Se vacía YA, sin esperar al rebote: dejar en pantalla los resultados de
      // lo que ya no está escrito es peor que no enseñar nada.
      if (v.trim().length < 2) _res = const [];
    });
    final cancelado = _rebote.pide(() => _busca(v));
    // `cancelado` lo devuelve el anti-rebote para poder abandonar una búsqueda
    // vieja. Aquí la usa `_busca` al volver de la red.
    _cancelado = cancelado;
  }

  bool Function()? _cancelado;

  Future<void> _busca(String bruta) async {
    final q = bruta.trim();
    if (q.length < 2) return;
    final miCancelado = _cancelado;
    setState(() => _buscando = true);
    try {
      final r = await Backend.callable(FirebaseFunctions.instance, 'buscarPersonas').call({'q': q});
      // Mientras la red iba, quien busca ha seguido escribiendo: lo que llega
      // ya no es de lo que hay en el campo y pintarlo sería un parpadeo.
      if (miCancelado?.call() ?? false) return;
      final datos = r.data;
      final lista = datos is Map ? datos['personas'] : null;
      final crudas = <PersonaEncontrada>[
        if (lista is List)
          for (final x in lista) ?PersonaEncontrada.de(x),
      ];
      // El motor de siempre, sólo para ORDENAR y perdonar erratas dentro de lo
      // que el servidor ya ha traído. El servidor criba, esto afina.
      final ordenadas = soloItems(buscaEn<PersonaEncontrada>(
        q,
        crudas,
        (p) => camposDePersona(nombre: p.nombre),
      ));
      final lista2 = ordenadas.isEmpty ? crudas : ordenadas;
      // ── ESCRIBIR UNA ARROBA ES PREGUNTAR POR UNA PERSONA CONCRETA ────────
      // Quien escribe el identificador de alguien no está buscando "algo que se
      // parezca": está nombrando a una persona. Eso no es una criba por
      // prefijo, es un `get` a un id exacto, y va DELANTE de todo lo demás
      // porque es la única fila de la que se sabe con certeza que es la que se
      // pedía.
      //
      // Con `@` o sin él: ver `_porArroba`. Y no se salta ningún filtro: los
      // bloqueos en los dos sentidos se comprueban allí igual que los comprueba
      // `buscarPersonas`.
      final exacta = await _porArroba(bruta);
      if (miCancelado?.call() ?? false) return;
      if (!mounted) return;
      setState(() {
        // Si el afinado se queda sin nada —puede pasar cuando la errata es rara
        // y ninguna candidata llega al mínimo de parecido— se enseña lo que
        // trajo el servidor antes que una lista vacía: él ya ha dicho que esos
        // nombres empiezan por lo que se ha escrito.
        _res = exacta == null
            ? lista2
            : [exacta, ...lista2.where((p) => p.uid != exacta.uid)];
        _buscando = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _buscando = false;
        _fallo = true;
        _res = const [];
      });
    }
  }

  /// La persona que tiene EXACTAMENTE esa arroba, o `null`.
  ///
  /// ── CON `@` Y SIN `@` ─────────────────────────────────────────────────────
  /// Antes esto sólo se intentaba si la consulta empezaba por `@`, para no
  /// pagar una lectura por cada palabra que alguien teclee. El razonamiento era
  /// bueno y el resultado, malo: **nadie escribe `@` antes de buscar a
  /// alguien**. El dueño escribió el identificador de una persona, no salió
  /// nadie, y desde fuera eso es "el buscador no funciona" — que es exactamente
  /// lo que dijo. Un ahorro que sólo se nota cuando la función no hace lo que
  /// promete no es un ahorro.
  ///
  /// Así que ahora se busca por arroba SIEMPRE, con `@` y sin él.
  ///
  /// ── Lo que cuesta, medido (21-ago-2026, contra el emulador) ───────────────
  /// **+1 lectura** cuando no hay nadie con esa arroba, **+2** cuando sí (el
  /// documento de reserva y la ficha). Contra lo que ya gasta la criba por
  /// nombre del servidor —de 0 a 5 documentos con los datos de hoy, y hasta 120
  /// por diseño: dos consultas de `TOPE_CANDIDATOS`= 60—, es ruido. Y con el
  /// tope de 40 búsquedas por minuto y persona que ya tiene `buscarPersonas`,
  /// el techo es de 40 lecturas por minuto y persona. La preocupación era
  /// teórica.
  ///
  /// Y se abarata sola: sólo se intenta si lo escrito **puede ser** una arroba
  /// ([validaArroba]). Los prefijos de una y dos letras no pagan nada, ni
  /// "marta ruiz" (lleva espacio), ni "josé" (lleva tilde), ni las palabras
  /// reservadas —que no puede tenerlas nadie—. O sea que buena parte de lo que
  /// se teclea de verdad no cuesta ni esa lectura.
  ///
  /// ── El regalo, que no se pierde ──────────────────────────────────────────
  /// La clave de confusión trabaja aquí de segundo oficio: quien escriba
  /// `pauo1ive` con un uno en vez de la ele cae en el MISMO documento y
  /// encuentra a quien buscaba. La red anti-suplantación perdona erratas gratis,
  /// y ahora también sin `@`.
  Future<PersonaEncontrada?> _porArroba(String bruta) async {
    final yo = ref.read(meProvider).value;
    if (yo == null) return null;
    final a = normalizaArroba(bruta);
    if (validaArroba(a) != null) return null;
    try {
      final uid = await ref.read(arrobasProvider).uidDe(a);
      if (uid == null || uid == yo.uid) return null;
      if (yo.blocked.contains(uid)) return null;
      final v = (await FirebaseFirestore.instance.doc('users/$uid').get()).data();
      if (v == null) return null;
      // Los mismos filtros que aplica `buscarPersonas`, uno a uno: quien se ha
      // escondido, quien ha pedido no ser encontrado y quien te ha bloqueado no
      // salen porque la consulta sea de otra clase.
      if (v['visibility'] != true) return null;
      if (v['buscable'] == false) return null;
      final suyos = v['blocked'];
      if (suyos is List && suyos.contains(yo.uid)) return null;
      final nombre = v['name'];
      return PersonaEncontrada(
        uid: uid,
        nombre: nombre is String ? nombre : '',
        photoUrl: v['photoUrl'] as String?,
        privado: v['profilePrivate'] == true,
        arroba: v['arroba'] as String?,
      );
    } catch (_) {
      // Que no se pueda resolver la arroba no puede tumbar la búsqueda normal:
      // se devuelve nada y la lista de siempre sigue en pie.
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final q = _q.trim();
    final cerca = ref.watch(nearbyProvider).value ?? const <NearbyUser>[];

    return Scaffold(
      backgroundColor: T.white,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── Cabecera: volver + campo ───────────────────────────────
            Padding(
              padding: const EdgeInsets.fromLTRB(T.s2, T.s2, T.s4, T.s2),
              child: Row(
                children: [
                  Semantics(
                    button: true,
                    label: MaterialLocalizations.of(context).backButtonTooltip,
                    child: IconButton(
                      icon: const Icon(Icons.arrow_back, color: T.ink),
                      onPressed: () => Navigator.of(context).maybePop(),
                    ),
                  ),
                  Expanded(child: _campo(t)),
                ],
              ),
            ),
            Expanded(child: _cuerpo(t, q, cerca)),
          ],
        ),
      ),
    );
  }

  /// El campo va aquí y no con `MSearchPill` porque necesita FOCO AUTOMÁTICO y
  /// la píldora compartida no lo ofrece — y no se le añade sólo por esto: la
  /// usan ocho pantallas y ninguna otra quiere abrirse con el teclado puesto.
  Widget _campo(AppLocalizations t) => Container(
        height: 48,
        padding: const EdgeInsets.symmetric(horizontal: T.s4),
        decoration: BoxDecoration(color: T.gray100, borderRadius: T.brFull),
        child: Row(
          children: [
            const Icon(Icons.search, size: 19, color: T.gray500),
            const SizedBox(width: 10),
            Expanded(
              child: TextField(
                controller: _ctrl,
                focusNode: _foco,
                autofocus: true,
                onChanged: _alEscribir,
                style: T.body,
                cursorColor: T.pink,
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                  isDense: true,
                  border: InputBorder.none,
                  hintText: t.homeSearchPeople,
                  hintStyle: T.body.copyWith(fontWeight: FontWeight.w400, color: T.gray500),
                ),
              ),
            ),
            if (_q.isNotEmpty)
              Semantics(
                button: true,
                label: MaterialLocalizations.of(context).deleteButtonTooltip,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () {
                    _ctrl.clear();
                    _alEscribir('');
                    // EL FOCO SE PIDE DESPUÉS DEL FOTOGRAMA, y no aquí mismo.
                    //
                    // `_alEscribir('')` hace `setState`, y al quedarse el campo
                    // vacío este mismo aspa desaparece (`if (_q.isNotEmpty)`):
                    // la fila se reconstruye entera y se lleva por delante el
                    // foco que se acababa de pedir. Medido con ratón: borrabas,
                    // escribías, y no entraba ni una letra — el campo se
                    // quedaba vacío y parecía que el buscador no respondía.
                    //
                    // Pidiéndolo cuando el fotograma ya está montado, el foco
                    // se pide sobre el árbol nuevo y se queda.
                    //
                    // ⚠️ ANOTADO, NO RESUELTO (21-ago-2026). Con el navegador de
                    // pruebas, después de pulsar esta aspa **`onChanged` no
                    // vuelve a dispararse**: se teclea y no entra nada, el campo
                    // se ve vacío y parece que el buscador está roto. El rastro
                    // de consola no enseña NI UNA llamada a la búsqueda, y
                    // `document.activeElement` es el `<input>` de Flutter con el
                    // texto dentro (`val="adria"`) — o sea que las teclas llegan
                    // al DOM y no al campo.
                    //
                    // Lo que se descartó midiendo, para que nadie lo repita: no
                    // es el servidor ni las reglas (el documento de la arroba se
                    // lee con 200 y un token de cliente), no es la resolución
                    // por identificador (con rastro: resuelve bien), no es el
                    // tope de búsquedas por minuto, y no es el foco del DOM.
                    // Tampoco lo arregló mantener el aspa en el árbol con
                    // `Opacity`+`IgnorePointer` — se probó y se quitó, para no
                    // dejar un cambio que no arregla lo que dice arreglar.
                    //
                    // NO se ha reproducido fuera del teclado sintético del
                    // navegador de pruebas, así que puede ser sólo de ahí. Si
                    // alguien lo ve A MANO, con ratón y teclado de verdad,
                    // entonces es de la app y el sitio por donde entrar es la
                    // conexión de edición de texto de Flutter web al vaciar el
                    // controlador por código. `qa/arroba-buscador.mjs` encadena
                    // sus búsquedas reabriendo la pantalla justo por esto.
                    WidgetsBinding.instance.addPostFrameCallback((_) {
                      if (mounted) _foco.requestFocus();
                    });
                  },
                  child: const Padding(
                    padding: EdgeInsets.only(left: 8),
                    child: Icon(Icons.close, size: 18, color: T.gray500),
                  ),
                ),
              ),
          ],
        ),
      );

  Widget _cuerpo(AppLocalizations t, String q, List<NearbyUser> cerca) {
    // Sin consulta: el hueco se llena con quien tienes cerca. Ya está en
    // memoria (`nearbyProvider`, lo carga Cerca), así que no cuesta nada, y es
    // lo único honesto que se puede sugerir sin inventar.
    if (q.length < 2) {
      if (cerca.isEmpty) return const SizedBox.shrink();
      return ListView.builder(
        padding: const EdgeInsets.fromLTRB(20, T.s2, 20, T.s4),
        itemCount: cerca.length + 1,
        itemBuilder: (_, i) => i == 0
            ? Padding(
                padding: const EdgeInsets.only(bottom: T.s2),
                child: Text(t.nearbyTitle.toUpperCase(),
                    style: T.caption.copyWith(fontSize: 11, letterSpacing: 0.6, color: T.gray500)),
              )
            : _FilaCerca(cerca[i - 1]),
      );
    }

    if (_fallo) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(20, T.s3, 20, 0),
        child: Text(t.toastProfileOpenError, style: T.caption),
      );
    }
    if (_res.isEmpty) {
      // Mientras la primera búsqueda va, no se dice "no hay nadie": todavía no
      // se sabe. Se deja el hueco quieto, que es menos ruidoso que un cartel
      // que aparece y desaparece a cada letra.
      if (_buscando) return const SizedBox.shrink();
      return Padding(
        padding: const EdgeInsets.fromLTRB(20, T.s3, 20, 0),
        child: Text(t.followsNoResults, style: T.caption),
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(20, T.s2, 20, T.s4),
      itemCount: _res.length,
      itemBuilder: (_, i) => _FilaEncontrada(_res[i]),
    );
  }
}

/// Fila de alguien que tienes cerca: se abre directa, porque de esa persona ya
/// se tiene la ficha entera.
class _FilaCerca extends StatelessWidget {
  const _FilaCerca(this.p);

  final NearbyUser p;

  @override
  Widget build(BuildContext context) => _Fila(
        nombre: p.name,
        photoUrl: p.photoUrl,
        mood: p.mood,
        pie: p.mood?.etiqueta(context.t),
        onTap: () => Navigator.of(context)
            .push(MaterialPageRoute(builder: (_) => PersonDetailScreen(person: p))),
      );
}

/// Fila de un resultado global. La ficha pide un `NearbyUser` entero y aquí
/// sólo hay uid, nombre y foto, así que se arma con `personById` — el mismo
/// camino que usan la lista de seguidores y la cabecera de un chat.
class _FilaEncontrada extends ConsumerStatefulWidget {
  const _FilaEncontrada(this.p);

  final PersonaEncontrada p;

  @override
  ConsumerState<_FilaEncontrada> createState() => _FilaEncontradaState();
}

class _FilaEncontradaState extends ConsumerState<_FilaEncontrada> {
  bool _abriendo = false;

  Future<void> _abrir() async {
    await abrirFichaPersona(
      context,
      ref,
      widget.p.uid,
      ocupado: () => _abriendo,
      marcarOcupado: (v) => setState(() => _abriendo = v),
    );
  }

  @override
  Widget build(BuildContext context) => _Fila(
        nombre: widget.p.nombre,
        photoUrl: widget.p.photoUrl,
        arroba: widget.p.arroba,
        // El candado se dice con palabras, no sólo con un icono: "Perfil
        // privado" ya está escrito y traducido en los cinco idiomas.
        pie: widget.p.privado ? context.t.settingsPrivateProfile : null,
        onTap: _abrir,
      );
}

class _Fila extends StatelessWidget {
  const _Fila({
    required this.nombre,
    required this.onTap,
    this.photoUrl,
    this.mood,
    this.pie,
    this.arroba,
  });

  final String nombre;
  final VoidCallback onTap;
  final String? photoUrl, pie;
  final Mood? mood;

  /// El identificador único, DEBAJO del nombre y en gris. Es lo que desempata
  /// dos filas que se llaman igual; no compite con el nombre, que sigue siendo
  /// lo que se lee.
  final String? arroba;

  @override
  Widget build(BuildContext context) => Semantics(
        container: true,
        button: true,
        // El lector de pantalla dice las dos cosas: sin la arroba, dos filas
        // idénticas suenan idénticas, que es justo el problema que esto viene a
        // resolver.
        label: arroba == null || arroba!.isEmpty ? nombre : '$nombre ${arrobaVisible(arroba!)}',
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: T.s2),
            child: Row(
              children: [
                MAvatar(nombre, mood: mood, size: 40, photoUrl: photoUrl),
                const SizedBox(width: T.s3),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(nombre, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.label),
                      if (arroba != null && arroba!.isNotEmpty)
                        ArrobaEtiqueta(arroba),
                      if (pie != null) ...[
                        const SizedBox(height: 2),
                        Text(pie!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: T.caption.copyWith(fontSize: 12, fontWeight: FontWeight.w400)),
                      ],
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right, size: 20, color: T.gray400),
              ],
            ),
          ),
        ),
      );
}
