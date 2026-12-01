/// **La pantalla de un grupo: el hilo, la tira de caras y su cabecera.**
///
/// El dueño la probó y dijo: «faltan como mil pantallas que hacen falta en los
/// grupos». Tenía razón — estaba el esqueleto (crear, invitar, escribir,
/// administrar) y faltaba lo que hace que un grupo sea **un sitio donde se
/// está**. El inventario entero, con lo que falta y en qué orden, está en
/// `docs/grupos.md` §8. Esto es el cajón 1.
///
/// Lo que sostiene esta pantalla y no es evidente:
///
///  · **se abre por el FINAL.** Un hilo permanente con doscientos mensajes que
///    abre por arriba es inservible: lo último es lo único que importa;
///  · **cada mensaje ajeno lleva cara, y la cara lleva su mood.** En un uno a
///    uno sobra —sólo hay una persona— y en un grupo de treinta es la
///    diferencia entre leer y adivinar. El mood porque es la moneda de moodi:
///    un avatar sin mood aquí sería el único de la app que no lo lleva;
///  · **tocar a alguien abre su ficha**, en el hilo y en la tira. Antes no
///    hacía nada, que es de las cosas que hacen que una pantalla parezca rota;
///  · **separadores de día**, porque un grupo dura meses y «14:20» sin fecha no
///    dice nada;
///  · **buscador dentro del grupo**, con el motor de `core/busqueda.dart` —el
///    que perdona erratas y entiende sinónimos— y sobre lo que ya está cargado,
///    sin estrenar ninguna consulta;
///  · **el aviso de que hay alguien a quien bloqueaste**, con salida de un
///    toque. Ver el bloque largo en `_AvisoBloqueado`.
///
/// Fotos, voz y vídeo siguen fuera y **no es pereza**: el coste está medido en
/// `docs/grupos.md` §8, y es una decisión del dueño, no mía.
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/abrir_ficha.dart';
import '../core/busqueda.dart';
import '../core/fechas.dart';
import '../core/grupos.dart';
import '../core/i18n.dart';
import '../core/grupos_textos.dart';
import '../core/models.dart';
import '../core/mood.dart';
import '../core/tokens.dart';
import '../core/widgets.dart';
import '../data/grupos_repo.dart';
import '../widgets/grupo_fila.dart';
import '../state.dart';
import 'grupo_ajustes.dart';

/// Abre **Info. del grupo** y, si esa pantalla pide buscar, avisa con [onBuscar].
///
/// El buscador vive en el HILO y no en la ficha a propósito: busca sobre los
/// mensajes que esa pantalla ya tiene cargados, sin estrenar ninguna consulta
/// (mismo motivo escrito en `buscaPersonas`). La ficha sólo lo pide, y por eso
/// esto devuelve la petición en vez de resolverla.
Future<void> abreInfoGrupo(
  BuildContext context,
  String grupoId, {
  VoidCallback? onBuscar,
}) async {
  final r = await Navigator.of(context).push<String>(
    MaterialPageRoute(builder: (_) => GrupoAjustesScreen(grupoId)),
  );
  if (r == kGrupoPideBuscar) onBuscar?.call();
}

class GrupoScreen extends ConsumerStatefulWidget {
  const GrupoScreen(this.grupoId, {super.key});

  final String grupoId;

  @override
  ConsumerState<GrupoScreen> createState() => _GrupoScreenState();
}

class _GrupoScreenState extends ConsumerState<GrupoScreen> {
  final _campo = TextEditingController();
  final _busca = TextEditingController();
  final _scroll = ScrollController();
  bool _hayTexto = false, _buscando = false, _abriendoFicha = false;
  String _consulta = '';

  /// El mensaje al que se está respondiendo, o `null`. Vive aquí y no en el
  /// compositor porque lo pone la burbuja (al mantener pulsado) y lo quita la
  /// barra de arriba: son dos sitios distintos tocando la misma cosa.
  CitaGrupo? _cita;

  /// Cuántos mensajes había la última vez que se bajó solo. Sirve para bajar
  /// cuando llega uno nuevo y **no** cuando el hilo sólo se ha repintado.
  int _vistos = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(repoProvider).marcarGrupoLeido(widget.grupoId);
    });
  }

  @override
  void dispose() {
    _campo.dispose();
    _busca.dispose();
    _scroll.dispose();
    super.dispose();
  }

  /// Al final del todo. `jumpTo` la primera vez (abrir el hilo ya colocado, sin
  /// que se vea el viaje) y animado después, que es lo que se espera cuando
  /// entra un mensaje mientras miras.
  void _alFinal({bool animado = true}) {
    if (!_scroll.hasClients) return;
    final fin = _scroll.position.maxScrollExtent;
    if (animado) {
      _scroll.animateTo(fin, duration: T.mBase, curve: Curves.easeOut);
    } else {
      _scroll.jumpTo(fin);
    }
  }

  Future<void> _enviar() async {
    final t = _campo.text.trim();
    if (t.isEmpty) return;
    final cita = _cita;
    _campo.clear();
    setState(() {
      _hayTexto = false;
      _cita = null;
    });
    await ref.read(repoProvider).enviarAGrupo(widget.grupoId, t, cita: cita);
  }

  /// **Qué se puede hacer con un mensaje.** Se abre manteniéndolo pulsado, que
  /// es donde lo busca cualquiera.
  ///
  /// Dos reglas, y las dos son de no ofrecer lo que no se puede:
  ///
  ///  · **los avisos del sistema no tienen hoja.** No se pueden responder (no
  ///    los dijo nadie) ni borrar (los firma `sender: 'system'`, que no es el
  ///    uid de nadie, así que la regla los deniega siempre). Un botón que
  ///    siempre falla es peor que no tenerlo — y en este caso el botón que
  ///    falla sería justo el de tapar el rastro de una expulsión;
  ///  · **borrar sale sólo en los tuyos.** Ni los administradores borran lo
  ///    ajeno: un admin que puede borrar lo que dijo otro es un admin que puede
  ///    reescribir lo que pasó.
  Future<void> _acciones(MensajeGrupo mg, bool mio, String nombre) async {
    if (mg.m.system) return;
    final txt = TextosGrupos.de(context);
    final que = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (c) => SafeArea(
        top: false,
        child: Container(
          decoration: const BoxDecoration(
            color: T.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(T.rXl)),
          ),
          padding: const EdgeInsets.symmetric(vertical: T.s4),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.reply, color: T.ink),
                title: Text(txt.responder, style: T.body),
                onTap: () => Navigator.of(c).pop('responder'),
              ),
              if (mio)
                ListTile(
                  leading: const Icon(Icons.delete_outline, color: T.danger),
                  title: Text(txt.borrarMensaje,
                      style: T.body.copyWith(color: T.danger)),
                  onTap: () => Navigator.of(c).pop('borrar'),
                ),
            ],
          ),
        ),
      ),
    );
    if (que == null || !mounted) return;
    if (que == 'responder') {
      setState(() => _cita = CitaGrupo(
            id: mg.m.id,
            texto: mg.m.text,
            autor: mio ? txt.tu : nombre,
          ));
      return;
    }
    final si = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: T.white,
        content: Text(txt.borrarConfirma, style: T.body),
        actions: [
          TextButton(onPressed: () => Navigator.of(c).pop(false),
              child: Text(txt.rechazar, style: T.label)),
          TextButton(onPressed: () => Navigator.of(c).pop(true),
              child: Text(txt.borrarMensaje,
                  style: T.label.copyWith(color: T.danger))),
        ],
      ),
    );
    if (si != true || !mounted) return;
    await ref.read(repoProvider).borrarMensajeGrupo(widget.grupoId, mg.m.id);
  }

  void _enciendeBuscador() {
    if (mounted) setState(() => _buscando = true);
  }

  Future<void> _abre(String uid) => abrirFichaPersona(
        context,
        ref,
        uid,
        ocupado: () => _abriendoFicha,
        marcarOcupado: (v) { if (mounted) setState(() => _abriendoFicha = v); },
      );

  @override
  Widget build(BuildContext context) {
    final txt = TextosGrupos.de(context);
    final grupo = ref.watch(grupoProvider(widget.grupoId)).value;
    final todos = ref.watch(mensajesGrupoProvider(widget.grupoId)).value;
    final yo = ref.watch(authStateProvider).value?.uid;
    final caras = ref.watch(fichasGrupoProvider(widget.grupoId)).value;

    // A QUIEN HE BLOQUEADO YO, y sólo eso: mi propia lista, que ya tengo. El
    // otro sentido —quién me ha bloqueado a mí— no se mira ni se puede mirar, y
    // es a propósito: ver `_AvisoBloqueado`.
    final bloqueados = ref.watch(meProvider).value?.blocked ?? const <String>[];

    // Sus mensajes no se pintan. Bloquear en moodi significa que no os veis, y
    // que eso valga en el uno a uno pero no en un grupo sería la mitad de un
    // bloqueo. No se deja hueco ni marca: un «mensaje oculto» es el mensaje.
    final visibles =
        todos?.where((m) => !bloqueados.contains(m.m.sender)).toList();

    final mensajes = visibles == null
        ? null
        : (_consulta.trim().isEmpty ? visibles : _filtra(visibles));

    // Bajar solo cuando entra algo nuevo, no en cada repintado.
    if (mensajes != null && mensajes.length != _vistos && _consulta.isEmpty) {
      final primera = _vistos == 0;
      _vistos = mensajes.length;
      WidgetsBinding.instance.addPostFrameCallback((_) => _alFinal(animado: !primera));
    }

    final enElGrupo = <String>{
      for (final f in [...?caras?.dentro, ...?caras?.pendientes]) f.uid,
    };
    final hayBloqueado = bloqueados.any(enElGrupo.contains);

    return Scaffold(
      backgroundColor: T.white,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            _Cabecera(
              grupoId: widget.grupoId,
              grupo: grupo,
              txt: txt,
              buscando: _buscando,
              onBuscarDesdeInfo: _enciendeBuscador,
              onBuscar: () => setState(() {
                _buscando = !_buscando;
                if (!_buscando) {
                  _busca.clear();
                  _consulta = '';
                }
              }),
            ),
            if (_buscando)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, T.s2),
                child: MSearchPill(
                  hint: txt.buscarEnGrupo,
                  controller: _busca,
                  height: 44,
                  iconSize: 18,
                  onChanged: (v) => setState(() => _consulta = v),
                ),
              ),
            if (hayBloqueado)
              _AvisoBloqueado(
                txt: txt,
                onSalir: () async {
                  await ref.read(repoProvider).salirDeGrupo(widget.grupoId);
                  if (context.mounted) Navigator.of(context).maybePop();
                },
              ),
            if (!_buscando)
              _TiraDeCaras(widget.grupoId, txt,
                  onTocar: _abre, onBuscarDesdeInfo: _enciendeBuscador),
            // **«Solo quedas tú».** Un grupo del que se ha ido todo el mundo y
            // no lo dice es una pantalla que miente por omisión: se sigue
            // escribiendo a nadie sin saberlo. Se dice, y se dan las dos
            // salidas que hay (invitar, o salir y que desaparezca).
            if (grupo != null &&
                grupo.miembrosCount <= 1 &&
                (caras?.pendientes.isEmpty ?? false))
              _SoloQuedasTu(txt),
            Expanded(
              child: mensajes == null
                  ? ListView(
                      padding: T.screenPad,
                      children: List.generate(3, (_) => const RowSkeleton()))
                  : mensajes.isEmpty
                      ? EmptyState(
                          icon: _consulta.isEmpty
                              ? Icons.groups_2_outlined
                              : Icons.search_off,
                          title: _consulta.isEmpty
                              ? txt.vacioTitulo
                              : txt.sinResultados,
                          body: _consulta.isEmpty ? txt.vacioCuerpo : txt.buscarEnGrupo,
                        )
                      : ListView.builder(
                          controller: _scroll,
                          padding: const EdgeInsets.fromLTRB(20, T.s3, 20, T.s3),
                          itemCount: mensajes.length,
                          itemBuilder: (_, i) {
                            final m = mensajes[i];
                            final antes = i == 0 ? null : mensajes[i - 1];
                            // Cara y nombre sólo cuando CAMBIA quien habla: con
                            // seis mensajes seguidos de la misma persona, seis
                            // caras es ruido y no información.
                            final abre = antes == null ||
                                antes.m.sender != m.m.sender ||
                                antes.m.system != m.m.system;
                            final ficha = _fichaDe(caras, m.m.sender);
                            final nombre = ficha?.name ?? m.m.actor;
                            return Column(
                              children: [
                                if (_separa(antes, m))
                                  _SeparadorDia(m.m.createdAt, txt),
                                _Burbuja(
                                  m,
                                  mio: m.m.sender == yo,
                                  color: grupo?.mood ?? Mood.buenRollo,
                                  txt: txt,
                                  conCara: abre,
                                  ficha: ficha,
                                  // ¿SIGUE AHÍ el mensaje que cita? Se busca
                                  // entre los que están cargados. La cita en sí
                                  // es una copia y sobrevive —una cita es lo que
                                  // se dijo entonces— pero saber si el original
                                  // aún existe es lo que permite decirlo en vez
                                  // de dejar la burbuja coja.
                                  citadoSigue: !m.responde ||
                                      todos!.any((x) => x.m.id == m.respondeA),
                                  onTocarPersona: () => _abre(m.m.sender),
                                  onAcciones: () =>
                                      _acciones(m, m.m.sender == yo, nombre),
                                ),
                              ],
                            );
                          },
                        ),
            ),
            if (!_buscando && _cita != null)
              _BarraCita(
                cita: _cita!,
                txt: txt,
                onQuitar: () => setState(() => _cita = null),
              ),
            if (!_buscando)
              _Compositor(
                controller: _campo,
                hint: txt.escribe,
                activo: _hayTexto,
                onChanged: (v) => setState(() => _hayTexto = v.trim().isNotEmpty),
                onEnviar: _enviar,
              ),
          ],
        ),
      ),
    );
  }

  /// El buscador del grupo. Usa el motor compartido —perdona erratas y entiende
  /// sinónimos— y **no estrena ninguna consulta**: busca sobre los mensajes que
  /// la pantalla ya tiene, por el mismo motivo escrito en `buscaPersonas`. Los
  /// avisos del sistema se quedan fuera: buscar «expulsado» y que salga el
  /// cartel del sistema no ayuda a encontrar lo que se dijo.
  List<MensajeGrupo> _filtra(List<MensajeGrupo> ms) =>
      soloItems(buscaEn<MensajeGrupo>(
        _consulta,
        ms.where((m) => !m.m.system),
        (m) => [
          Campo(m.m.text),
          if (m.m.actor.isNotEmpty) Campo(m.m.actor, peso: 0.5),
        ],
      ));

  FichaMiembro? _fichaDe(
      ({List<FichaMiembro> dentro, List<FichaMiembro> pendientes})? caras, String uid) {
    for (final f in [...?caras?.dentro, ...?caras?.pendientes]) {
      if (f.uid == uid) return f;
    }
    return null;
  }

  bool _separa(MensajeGrupo? antes, MensajeGrupo ahora) {
    final b = ahora.m.createdAt;
    if (b == null) return false;
    final a = antes?.m.createdAt;
    if (a == null) return true;
    return a.year != b.year || a.month != b.month || a.day != b.day;
  }
}

/// **«Hay alguien a quien has bloqueado en este grupo.»**
///
/// Es el aviso más delicado de la función, y tiene tres decisiones dentro:
///
/// **1 · No te auto-expulsa.** Sería regalar un botón de echar gente: entro en
/// tu grupo y te quedas fuera. La salida la das tú.
///
/// **2 · No dice QUIÉN es.** Con el nombre delante, el aviso se convierte en
/// «mira, está aquí», que es exactamente lo que alguien que bloqueó a otra
/// persona no quiere que le pongan en la cara cada vez que abre el grupo. Sus
/// mensajes no se pintan y su nombre no aparece: eso ya es la respuesta.
///
/// **3 · Sólo lo ve quien bloqueó.** Si a ti te ha bloqueado alguien, aquí no
/// sale nada — porque decírtelo sería contarte que esa persona te ha
/// bloqueado, que es un dato suyo, no tuyo. El bloqueo sigue funcionando igual
/// de bien: su cliente esconde tus mensajes con SU propia lista, como el tuyo
/// esconde los suyos con la tuya. Simétrico, y sin que el servidor tenga que
/// contarle a nadie nada de nadie.
///
/// Por eso todo esto se resuelve con **tu propia lista de bloqueados** y ni una
/// lectura de más. Se intentó primero devolviéndolo desde `miembrosDeGrupo`, y
/// se descartó: cualquier lista que el servidor devuelva con «estos no los ves»
/// permite restar y averiguar quién te ha bloqueado.
class _AvisoBloqueado extends StatelessWidget {
  const _AvisoBloqueado({required this.txt, required this.onSalir});

  final TextosGrupos txt;
  final VoidCallback onSalir;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(20, 0, 20, T.s2),
      padding: const EdgeInsets.symmetric(horizontal: T.s3, vertical: 10),
      decoration: BoxDecoration(
        color: T.gray100,
        borderRadius: BorderRadius.circular(T.rMd),
      ),
      child: Row(
        children: [
          const Icon(Icons.block, size: 18, color: T.gray500),
          const SizedBox(width: T.s2),
          Expanded(child: Text(txt.hayBloqueado, style: T.caption)),
          const SizedBox(width: T.s2),
          // De UN toque. Una salida que hay que ir a buscar a los ajustes no es
          // una salida cuando lo que quieres es irte ya.
          Semantics(
            button: true,
            label: txt.salirYa,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onSalir,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
                child: Text(txt.salirYa,
                    style: T.label.copyWith(fontSize: 14, color: T.danger)),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Cabecera extends StatelessWidget {
  const _Cabecera({
    required this.grupoId,
    required this.grupo,
    required this.txt,
    required this.buscando,
    required this.onBuscar,
    required this.onBuscarDesdeInfo,
  });

  final VoidCallback onBuscarDesdeInfo;

  final String grupoId;
  final Grupo? grupo;
  final TextosGrupos txt;
  final bool buscando;
  final VoidCallback onBuscar;

  @override
  Widget build(BuildContext context) {
    final g = grupo;
    return SizedBox(
      height: T.hHeader,
      child: Padding(
        padding: T.screenPad,
        child: Row(
          children: [
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => Navigator.of(context).maybePop(),
              child: const SizedBox(
                width: T.touchMin,
                height: T.touchMin,
                child: Icon(Icons.arrow_back_ios_new, size: 20, color: T.ink),
              ),
            ),
            const SizedBox(width: T.s1),
            // El circulo y el nombre son UN solo gesto: a ojo son la misma
            // cosa, y partirlos en dos zonas con destinos distintos es de las
            // cosas que hacen que una cabecera se sienta rota.
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: g == null
                  ? null
                  : () => abreInfoGrupo(context, grupoId, onBuscar: onBuscarDesdeInfo),
              child: CirculoGrupo(g?.nombre ?? '', g?.mood ?? Mood.buenRollo,
                  fotoUrl: g?.fotoUrl, size: 34),
            ),
            const SizedBox(width: T.s2),
            // Tocar el nombre abre los ajustes, que es donde lo busca todo el
            // mundo. Ahí está salir, denunciar, silenciar y quién manda.
            Expanded(
              child: Semantics(
                button: true,
                label: g?.nombre ?? '',
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: g == null
                      ? null
                      : () => abreInfoGrupo(context, grupoId, onBuscar: onBuscarDesdeInfo),
                  child: Text(txt.tituloDe(g?.nombre ?? ''),
                      style: T.heading,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis),
                ),
              ),
            ),
            Semantics(
              button: true,
              label: txt.buscarEnGrupo,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: onBuscar,
                child: SizedBox(
                  width: T.touchMin,
                  height: T.touchMin,
                  child: Icon(buscando ? Icons.close : Icons.search,
                      size: 20, color: T.ink),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SeparadorDia extends StatelessWidget {
  const _SeparadorDia(this.cuando, this.txt);

  final DateTime? cuando;
  final TextosGrupos txt;

  @override
  Widget build(BuildContext context) {
    final d = cuando;
    if (d == null) return const SizedBox.shrink();
    final hoy = DateTime.now();
    final ayer = hoy.subtract(const Duration(days: 1));
    bool mismo(DateTime a, DateTime b) =>
        a.year == b.year && a.month == b.month && a.day == b.day;
    final etiqueta = mismo(d, hoy)
        ? txt.hoy
        : mismo(d, ayer)
            ? txt.ayer
            : d.year == hoy.year
                ? '${d.day} ${mesDelAno(context.t, d.month)}'
                : '${d.day}/${d.month}/${d.year}';
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: T.s3),
      child: Center(child: Text(etiqueta, style: T.overline)),
    );
  }
}

class _Burbuja extends StatelessWidget {
  const _Burbuja(
    this.mg, {
    required this.mio,
    required this.color,
    required this.txt,
    required this.conCara,
    required this.citadoSigue,
    required this.onTocarPersona,
    required this.onAcciones,
    this.ficha,
  });

  final MensajeGrupo mg;
  final bool mio, conCara, citadoSigue;
  final Mood color;
  final TextosGrupos txt;
  final FichaMiembro? ficha;
  final VoidCallback onTocarPersona, onAcciones;

  Message get m => mg.m;

  @override
  Widget build(BuildContext context) {
    if (m.system) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: T.s2),
        child: Center(
          child: Text(txt.sistema(m.evento, m.actor, m.text),
              style: T.caption, textAlign: TextAlign.center),
        ),
      );
    }
    final burbuja = GestureDetector(
      // Mantener pulsado abre lo que se puede hacer con el mensaje. No hay
      // botón a la vista a propósito: un icono por burbuja en un hilo de
      // treinta personas es ruido en la única cosa que hay que leer.
      onLongPress: onAcciones,
      child: Container(
      constraints:
          BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.66),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: mio ? color.solid : T.gray100,
        borderRadius: BorderRadius.circular(T.rLg),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          if (mg.responde)
            _Citado(mg: mg, mio: mio, sigue: citadoSigue, txt: txt),
          Text(m.text, style: T.body.copyWith(color: mio ? T.white : T.ink)),
          if (m.createdAt != null)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(
                hhmm(m.createdAt!),
                style: T.overline.copyWith(
                    color: mio ? T.white.withValues(alpha: 0.8) : T.gray500),
              ),
            ),
        ],
      ),
      ),
    );

    if (mio) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 3),
        child: Row(
            mainAxisAlignment: MainAxisAlignment.end, children: [burbuja]),
      );
    }

    // La cara del que habla, con SU MOOD en el aro: es la moneda de moodi y un
    // avatar sin mood aquí sería el único de la app que no lo lleva. Y toca:
    // lleva a su ficha, igual que en Cerca o en la lista de seguidores.
    return Padding(
      padding: EdgeInsets.only(bottom: 3, top: conCara ? T.s2 : 0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 32,
            child: conCara
                ? GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: onTocarPersona,
                    child: MAvatar(ficha?.name ?? m.actor,
                        photoUrl: ficha?.photoUrl, mood: ficha?.mood, size: 30),
                  )
                : null,
          ),
          const SizedBox(width: T.s2),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (conCara && (ficha?.name ?? m.actor).isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(left: 4, bottom: 2),
                  child: Semantics(
                    button: true,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: onTocarPersona,
                      child: Text(ficha?.name ?? m.actor, style: T.overline),
                    ),
                  ),
                ),
              burbuja,
            ],
          ),
        ],
      ),
    );
  }
}

/// Las caras del grupo: dentro a todo color, pendientes apagadas y con reloj.
///
/// Se sirve con la invocable `miembrosDeGrupo` y no con una consulta: el
/// documento del grupo NO lleva la lista de uids, así que un `list` obligaría a
/// la regla a hacer un `exists` por documento devuelto —treinta accesos contra
/// un tope de diez, o sea la tira vacía—. Ver `docs/grupos.md` §5.1.
class _TiraDeCaras extends ConsumerWidget {
  const _TiraDeCaras(this.grupoId, this.txt,
      {required this.onTocar, required this.onBuscarDesdeInfo});

  final String grupoId;
  final TextosGrupos txt;
  final ValueChanged<String> onTocar;
  final VoidCallback onBuscarDesdeInfo;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final caras = ref.watch(fichasGrupoProvider(grupoId)).value;
    if (caras == null) return const SizedBox.shrink();
    final bloqueados = ref.watch(meProvider).value?.blocked ?? const <String>[];
    // A quien has bloqueado tampoco sale en la tira: su nombre y su cara son
    // justo lo que no quieres ver.
    final dentro = caras.dentro.where((f) => !bloqueados.contains(f.uid)).toList();
    final pend = caras.pendientes.where((f) => !bloqueados.contains(f.uid)).toList();
    final todas = [
      ...dentro,
      ...pend.map((f) => FichaMiembro(
          uid: f.uid, name: f.name, photoUrl: f.photoUrl, pendiente: true)),
    ];
    if (todas.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // La línea del reparto ABRE LA INFO DEL GRUPO. Es de donde sale la
        // flecha que dibujó el dueño sobre la captura: mira la tira de caras y
        // espera llegar a la ficha del grupo. Las caras llevan a la persona
        // —eso también lo espera cualquiera— así que la puerta al grupo es esta
        // línea y el «+».
        Semantics(
          button: true,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () =>
                abreInfoGrupo(context, grupoId, onBuscar: onBuscarDesdeInfo),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, T.s2),
              child: Row(
                children: [
                  Text(
                    // El reparto en números, no un total falso: «10 personas»
                    // cuando siete no han contestado sería la mentira que este
                    // diseño evita.
                    pend.isEmpty
                        ? txt.nDentro(dentro.length)
                        : '${txt.nDentro(dentro.length)} · ${txt.nPendientes(pend.length)}',
                    style: T.caption,
                  ),
                  const SizedBox(width: 2),
                  const Icon(Icons.chevron_right, size: 16, color: T.gray400),
                ],
              ),
            ),
          ),
        ),
        SizedBox(
          height: 66,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 20),
            children: [
              for (final f in todas)
                Padding(
                  padding: const EdgeInsets.only(right: T.s3),
                  child: Opacity(
                    opacity: f.pendiente ? 0.4 : 1,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => onTocar(f.uid),
                      child: Column(
                        children: [
                          Stack(
                            children: [
                              // CON SU MOOD. Es la moneda de moodi, y esta tira
                              // era el único sitio de la app donde un avatar no
                              // lo llevaba. Caducado no se pinta: no tener mood
                              // significa algo y fingirlo sería mentir.
                              MAvatar(f.name,
                                  photoUrl: f.photoUrl, mood: f.mood, size: 44),
                              if (f.pendiente)
                                const Positioned(
                                  right: 0,
                                  bottom: 0,
                                  child: Icon(Icons.schedule,
                                      size: 14, color: T.gray700),
                                ),
                            ],
                          ),
                          const SizedBox(height: 2),
                          SizedBox(
                            width: 52,
                            child: Text(f.name,
                                style: T.overline,
                                maxLines: 1,
                                textAlign: TextAlign.center,
                                overflow: TextOverflow.ellipsis),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () =>
                    abreInfoGrupo(context, grupoId, onBuscar: onBuscarDesdeInfo),
                child: Container(
                  width: 44,
                  height: 44,
                  decoration: const BoxDecoration(
                      color: T.gray100, shape: BoxShape.circle),
                  child: const Icon(Icons.add, size: 20, color: T.ink),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: T.s2),
      ],
    );
  }
}

class _Compositor extends StatelessWidget {
  const _Compositor({
    required this.controller,
    required this.hint,
    required this.activo,
    required this.onChanged,
    required this.onEnviar,
  });

  final TextEditingController controller;
  final String hint;
  final bool activo;
  final ValueChanged<String> onChanged;
  final VoidCallback onEnviar;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
          20, T.s2, 20, T.s3 + MediaQuery.of(context).viewInsets.bottom),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Container(
              constraints: const BoxConstraints(minHeight: 44),
              padding: const EdgeInsets.symmetric(horizontal: 16),
              decoration: BoxDecoration(
                color: T.gray100,
                borderRadius: BorderRadius.circular(T.rFull),
              ),
              child: TextField(
                controller: controller,
                onChanged: onChanged,
                minLines: 1,
                maxLines: 4,
                inputFormatters: [LengthLimitingTextInputFormatter(1000)],
                style: T.body,
                decoration: InputDecoration(
                  hintText: hint,
                  hintStyle: T.body.copyWith(color: T.gray400),
                  border: InputBorder.none,
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(vertical: 12),
                ),
              ),
            ),
          ),
          const SizedBox(width: T.s2),
          Semantics(
            button: true,
            enabled: activo,
            child: GestureDetector(
              onTap: activo ? onEnviar : null,
              child: Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: activo ? T.pink : T.gray200,
                  shape: BoxShape.circle,
                ),
                child: Icon(Icons.arrow_upward,
                    size: 20, color: activo ? T.white : T.gray500),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SoloQuedasTu extends StatelessWidget {
  const _SoloQuedasTu(this.txt);

  final TextosGrupos txt;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(20, 0, 20, T.s2),
      padding: const EdgeInsets.symmetric(horizontal: T.s3, vertical: 10),
      decoration: BoxDecoration(
        color: T.gray100,
        borderRadius: BorderRadius.circular(T.rMd),
      ),
      child: Row(
        children: [
          const Icon(Icons.person_outline, size: 18, color: T.gray500),
          const SizedBox(width: T.s2),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(txt.soloQuedasTu, style: T.label.copyWith(fontSize: 14)),
                const SizedBox(height: 2),
                Text(txt.soloQuedasTuPie, style: T.caption),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// **El trozo citado, dentro de la burbuja que responde.**
///
/// Se pinta con la COPIA que viaja en el propio mensaje, no yendo a buscar el
/// original: si no, cada burbuja con cita costaría una lectura y un hilo con
/// veinte respuestas serían veinte por repintado.
///
/// **Y si el original ya no está, lo dice.** Es la consecuencia visible de que
/// una cita sea una copia: el texto citado sigue ahí —*una cita es lo que se
/// dijo entonces*— pero la burbuja no puede fingir que aquel mensaje sigue en
/// el hilo. Sin esto, responder a algo que luego se borra deja una burbuja coja
/// que parece un fallo.
class _Citado extends StatelessWidget {
  const _Citado({
    required this.mg,
    required this.mio,
    required this.sigue,
    required this.txt,
  });

  final MensajeGrupo mg;
  final bool mio, sigue;
  final TextosGrupos txt;

  @override
  Widget build(BuildContext context) {
    // Sobre el rosa de lo mío, blanco a media tinta; sobre el gris de lo ajeno,
    // la tinta de siempre. La barra de la izquierda es lo que hace que se lea
    // como una cita y no como un párrafo más.
    final tinta = mio ? T.white : T.ink;
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.fromLTRB(8, 5, 8, 5),
      decoration: BoxDecoration(
        color: (mio ? T.white : T.ink).withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(T.rSm),
        border: Border(
          left: BorderSide(color: tinta.withValues(alpha: 0.55), width: 3),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (mg.respondeAutor.isNotEmpty)
            Text(mg.respondeAutor,
                style: T.overline.copyWith(color: tinta.withValues(alpha: 0.85))),
          const SizedBox(height: 1),
          Text(
            sigue ? mg.respondeTexto : txt.mensajeNoEsta,
            style: T.caption.copyWith(
              color: tinta.withValues(alpha: sigue ? 0.85 : 0.6),
              fontStyle: sigue ? FontStyle.normal : FontStyle.italic,
            ),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}

/// La barra de «respondiendo a…», encima del compositor. Con su X: entrar en
/// una respuesta y no poder salirse sin escribir es de las cosas que hacen
/// cerrar la pantalla.
class _BarraCita extends StatelessWidget {
  const _BarraCita({required this.cita, required this.txt, required this.onQuitar});

  final CitaGrupo cita;
  final TextosGrupos txt;
  final VoidCallback onQuitar;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(20, 0, 20, 0),
      padding: const EdgeInsets.fromLTRB(10, 8, 4, 8),
      decoration: BoxDecoration(
        color: T.gray50,
        borderRadius: BorderRadius.circular(T.rSm),
        border: const Border(left: BorderSide(color: T.pink, width: 3)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(txt.respondiendo(cita.autor),
                    style: T.overline.copyWith(color: T.pinkOn)),
                const SizedBox(height: 1),
                Text(cita.textoRecortado,
                    style: T.caption, maxLines: 1, overflow: TextOverflow.ellipsis),
              ],
            ),
          ),
          Semantics(
            button: true,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onQuitar,
              child: const SizedBox(
                width: 36,
                height: 36,
                child: Icon(Icons.close, size: 18, color: T.gray500),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
