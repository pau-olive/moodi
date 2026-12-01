import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/acento.dart';
import '../core/estados.dart';
import '../core/i18n.dart';
import '../core/menores.dart';
import '../core/mis_moods.dart';
import '../core/mood.dart';
import '../core/tokens.dart';
import '../core/widgets.dart';
import '../state.dart';
import 'crear_mood.dart';
import 'home.dart' show aplicaEstado, guardaMoodPropio;
import 'home_destacados.dart' show moodsDestacadosProvider;
import 'mis_moods_screen.dart' show MisMoodsScreen, creaYPonMoodPropio;

/// El catálogo entero, en un orden que se puede explicar en una frase.
///
/// ── Por qué ya no hay un tope ────────────────────────────────────────────
/// Había uno, `_kTop = 12`, y con él un rótulo que decía "Top 12". El dueño:
/// «no no, en cambiar el mood, todos los moods de más usado a menos». Doce se
/// acaban enseguida, y "Top 40" sería cambiar un número arbitrario por otro.
///
/// ── LO QUE EL DATO DA, Y LO QUE NO ───────────────────────────────────────
/// «De más usado a menos» pedía un uso POR FRASE, y ése hoy no existe. Está
/// medido (21-ago-2026): 118 fichas, 51 con mood vivo, **28 frases distintas y
/// un máximo de 2 por frase**. El catálogo tiene 1.540 frases, así que aunque
/// cada persona con mood eligiera una distinta se cubriría el 2,7 %: ordenar
/// mil quinientas filas por un contador que vale 0 en el 97 % de ellas no es
/// un orden por uso, es el orden del catálogo con ruido encima. Y un orden
/// que se rebaraja solo, sin que se note por qué, es peor que uno fijo.
///
/// Lo que SÍ es un dato de verdad es el recuento **por familia de mood** que
/// escribe el servidor cada diez minutos en `paises/{código}` (`topMoods`):
/// seis familias, con volumen suficiente para que el orden signifique algo.
/// Así que el orden es ése, y se cuenta entero aquí:
///
///  1. **la familia**, según `topMoods` del país donde estás (o del global);
///     las que no aparecen, detrás, en el orden del catálogo;
///  2. dentro de una familia, **las frases que lleva gente que tienes cerca
///     AHORA**, de más a menos — y esas filas enseñan su número al lado, así
///     que el orden va justificado a la vista de quien lo lee;
///  3. y el resto, en el orden del propio catálogo (`estados`), que es una
///     lista `const`: estable por definición, no depende de ningún dato que
///     cambie solo y no se rebaraja entre dos lecturas.
///
/// Ninguno de los tres se inventa un número en el cliente. Cuando el servidor
/// tenga el recuento acumulado POR FRASE —se está montando sobre el registro
/// de altas de moods— entra como criterio 2 y lo demás se queda igual.
///
/// El país **no se enseña en pantalla**: es cómo se agrupa el recuento, no una
/// etiqueta. Por eso `resumenMoodsPaisProvider` devuelve familias y no el
/// código.
List<({Estado estado, int cuantos})> _catalogoOrdenado(
  List<Mood> familias,
  Map<String, int> cerca, {
  required bool adulto,
}) {
  final rango = <Mood, int>{for (var i = 0; i < familias.length; i++) familias[i]: i};
  final orden = <String, int>{
    for (var i = 0; i < estados.length; i++) estados[i].texto: i,
  };
  // A un menor no se le ofrece fiesta/after ni nada con alcohol
  // (`core/menores.dart`): el catálogo que se ordena ya es el suyo.
  final lista = [
    for (final e in estadosPara(adulto: adulto)) (estado: e, cuantos: cerca[e.texto] ?? 0),
  ];
  lista.sort((a, b) {
    final ra = rango[a.estado.mood] ?? familias.length;
    final rb = rango[b.estado.mood] ?? familias.length;
    if (ra != rb) return ra.compareTo(rb);
    final porCerca = b.cuantos.compareTo(a.cuantos);
    if (porCerca != 0) return porCerca;
    return (orden[a.estado.texto] ?? 0).compareTo(orden[b.estado.texto] ?? 0);
  });
  return lista;
}

/// El id del resumen de TODO EL MUNDO. Es a donde se cae quien no tiene país
/// resuelto en su ficha, y no es un cajón de restos: es el total.
const String kResumenGlobal = 'GLOBAL';

/// Las familias de mood más llevadas donde estás, de más a menos.
///
/// ── UNA lectura para la pantalla entera, no una por fila ──────────────────
/// Son dos `get` de documento suelto —tu ficha, para saber el país, y el
/// resumen de ese país— y el provider los cachea. Con el catálogo entero a la
/// vista, cualquier cosa que se consultara por fila serían mil quinientas
/// consultas; ése es exactamente el error que dejó vacía la tira de historias.
///
/// `list` sobre `paises` está PROHIBIDO en las reglas y no es un descuido:
/// listar esa colección repartiría de una sentada en qué países hay gente de
/// moodi y cuánta. Aquí se hace `get` de un id concreto, que es lo permitido.
///
/// Si algo falla —sin sesión, sin país, sin documento todavía— se devuelve la
/// lista vacía y el catálogo sale en su orden de siempre. Un fallo de red no
/// puede dejar la pantalla en blanco: lo que se pierde es el orden, no las
/// frases.
final resumenMoodsPaisProvider = FutureProvider.autoDispose<List<Mood>>((ref) async {
  final repo = ref.watch(repoProvider);
  final yo = repo.uid;
  if (yo == null) return const <Mood>[];

  Future<List<Mood>> leer(String id) async {
    final doc = await repo.db.doc('paises/$id').get();
    final top = doc.data()?['topMoods'];
    if (top is! List) return const <Mood>[];
    final out = <Mood>[];
    for (final e in top) {
      if (e is! Map) continue;
      final m = Mood.fromKey(e['mood'] as String?);
      // Una familia que ya no existe en la app se salta en vez de romper: el
      // resumen lo escribe el servidor y puede ir por delante del cliente.
      if (m != null && !out.contains(m)) out.add(m);
    }
    return out;
  }

  try {
    var pais = kResumenGlobal;
    final ficha = await repo.db.doc('users/$yo').get();
    final cc = ficha.data()?['paisDerivado'];
    if (cc is String && cc.length == 2) pais = cc;
    final propio = await leer(pais);
    // Sin país, o con el resumen del tuyo todavía vacío, se cae al global. Que
    // esté vacío es lo normal el primer cuarto de hora de un país nuevo: el
    // recuento se recalcula cada diez minutos.
    if (propio.isNotEmpty) return propio;
    return pais == kResumenGlobal ? propio : await leer(kResumenGlobal);
  } catch (_) {
    return const <Mood>[];
  }
});

/// Lo que llevas seleccionado en la pantalla, antes de guardarlo.
///
/// Puede ser un estado del catálogo o uno de tus moods propios, y por eso no
/// es un `Estado?` a secas. La pantalla **no aplica nada al tocar**: se elige,
/// se ve marcado, y se guarda con el botón de abajo. Es lo que pide la maqueta
/// y además es lo correcto aquí — ponerse un mood se ve desde fuera, así que
/// un toque de más en una lista larga no puede cambiar lo que ve tu barrio.
sealed class _Elegido {
  const _Elegido();
  String get nombre;

  /// De qué mood es lo elegido. Es lo que tiñe la pantalla entera: el botón de
  /// guardar y el check. Un mood propio hereda el de su familia (`base`), que
  /// es la misma regla que ya siguen su chip y su bola.
  Mood get mood;
}

class _ElegidoEstado extends _Elegido {
  const _ElegidoEstado(this.estado);
  final Estado estado;
  @override
  String get nombre => estado.texto;
  @override
  Mood get mood => estado.mood;
}

class _ElegidoPropio extends _Elegido {
  const _ElegidoPropio(this.guardado);
  final MoodGuardado guardado;
  @override
  String get nombre => guardado.mood.texto;
  @override
  Mood get mood => guardado.mood.base;
}

/// **Elige tu mood** — la pantalla de la maqueta del 20-ago.
///
/// Es a donde llevan la flecha de "Mis moods" y la píldora "Cambiar mood" de
/// la tarjeta grande de Home. Reúne en un sitio las cuatro maneras de ponerse
/// un mood, que antes estaban repartidas por media app:
///
///  1. **buscar** en el catálogo entero (`buscarEstados`);
///  2. **crearte el tuyo**, en la tarjeta de degradado de arriba;
///  3. **repetir uno de los tuyos**, en la fila de "Mis moods";
///  4. **sumarte a lo que se lleva cerca**, en la lista de más usados.
///
/// ── Lo que cuesta pintarla ───────────────────────────────────────────────
/// Nada de servidor. Los "N personas cerca" **no son una consulta por fila**:
/// salen de `moodsDestacadosProvider`, que cuenta sobre la lista de gente que
/// ya está en memoria (`nearbyProvider`) y que la app baja igualmente para
/// Cerca. Se pasa una vez a un `Map<String,int>` y cada fila lo mira de ahí:
/// mil filas son mil lecturas de un mapa, no mil viajes.
///
/// La lista es el CATÁLOGO ENTERO (más de mil quinientas frases) ordenado por
/// uso, así que todo va dentro de un `ListView.builder`: se construye sólo lo
/// que se ve. Ordenar sí recorre la lista entera, pero una vez por pintada y
/// sobre datos que ya están en memoria; montar mil quinientas filas para
/// enseñar ocho es lo que no se puede hacer.
///
/// Con esta longitud, **buscar es la forma principal de encontrar el tuyo**, y
/// no bajar: el campo de arriba va por `buscarEstados`, que desde el enchufe
/// del motor compartido perdona erratas ("fista" → Fiesta) y entiende
/// sinónimos ("birra" → las de cerveza).
class ElegirMoodScreen extends ConsumerStatefulWidget {
  const ElegirMoodScreen({super.key});

  @override
  ConsumerState<ElegirMoodScreen> createState() => _ElegirMoodScreenState();
}

class _ElegirMoodScreenState extends ConsumerState<ElegirMoodScreen> {
  final _ctrl = TextEditingController();
  String _consulta = '';
  _Elegido? _elegido;
  bool _guardando = false;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _guardar() async {
    final e = _elegido;
    if (e == null || _guardando) return;
    setState(() => _guardando = true);
    final me = ref.read(meProvider).value;
    try {
      switch (e) {
        // Un estado del catálogo se aplica con el mismo camino de siempre:
        // arrastra su mood, así que ponerlo cambia las dos cosas a la vez.
        case _ElegidoEstado(:final estado):
          await aplicaEstado(context, ref, estado, me?.activeMood);
        case _ElegidoPropio(:final guardado):
          await guardaMoodPropio(context, ref, guardado.mood, me?.activeMood);
      }
      if (mounted) Navigator.of(context).maybePop();
    } finally {
      if (mounted) setState(() => _guardando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final adulto = esAdultoConfirmado(ref.watch(meProvider).value);
    final mios = [
      for (final g in ref.watch(misMoodsProvider).value ?? const <MoodGuardado>[])
        if (moodApto(g.mood.base, adulto: adulto) && textoApto(g.mood.texto, adulto: adulto)) g,
    ];
    final buscando = _consulta.trim().isNotEmpty;
    final resultados = buscando
        ? [for (final e in buscarEstados(_consulta)) if (estadoApto(e, adulto: adulto)) e]
        : const <Estado>[];
    // El recuento de los que se llevan cerca, en UN mapa. Cada fila lo
    // consulta con una lectura de mapa; nada de recorrer la lista por fila,
    // que con el catálogo entero sería cuadrático.
    final uso = {
      for (final d in ref.watch(moodsDestacadosProvider).lista)
        if (d.cuantos > 0) d.estado.texto: d.cuantos,
    };
    // Las familias más llevadas del sitio donde estás. Mientras el resumen no
    // ha llegado la lista sale en el orden del catálogo, que es estable: no se
    // enseña un orden provisional que luego salte a otro sin avisar.
    final familias = ref.watch(resumenMoodsPaisProvider).value ?? const <Mood>[];
    final top = buscando
        ? const <({Estado estado, int cuantos})>[]
        : _catalogoOrdenado(familias, uso, adulto: adulto);

    return Scaffold(
      backgroundColor: T.white,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── Cabecera ──────────────────────────────────────────────
            Padding(
              padding: const EdgeInsets.fromLTRB(20, T.s3, 20, 0),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Semantics(
                    container: true,
                    button: true,
                    label: t.commonBack,
                    child: GestureDetector(
                      key: const Key('elegir-mood-atras'),
                      behavior: HitTestBehavior.opaque,
                      onTap: () => Navigator.of(context).maybePop(),
                      child: Container(
                        width: T.touchMin,
                        height: T.touchMin,
                        decoration: const BoxDecoration(color: T.gray100, shape: BoxShape.circle),
                        child: const Icon(Icons.arrow_back, size: 20, color: T.ink),
                      ),
                    ),
                  ),
                  const SizedBox(width: T.s3),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(t.chooseMoodTitle,
                            style: T.title.copyWith(fontSize: 24, fontWeight: FontWeight.w700, letterSpacing: -0.5)),
                        const SizedBox(height: 2),
                        // El número es el del catálogo de verdad. Escrito a
                        // mano se quedaría viejo en la primera tanda de frases
                        // nuevas, que es justo lo que pasó con "los 1000".
                        Text(t.chooseMoodSubtitle(estadosPara(adulto: adulto).length), style: T.caption),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: T.s4),
            Padding(
              padding: T.screenPad,
              child: MSearchPill(
                hint: t.homeSearchMoods,
                controller: _ctrl,
                onChanged: (v) => setState(() => _consulta = v),
              ),
            ),
            const SizedBox(height: T.s4),
            Expanded(
              child: ListView.builder(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, T.s4),
                // Cabeceras + resultados. El `builder` importa de verdad: con
                // el buscador vacío es el catálogo entero, y buscando "a" son más
                // de mil, y construirlas todas para enseñar ocho es tragarse
                // la memoria por nada.
                itemCount: _cabeceras(buscando, mios).length +
                    (buscando ? (resultados.isEmpty ? 1 : resultados.length) : top.length),
                itemBuilder: (context, i) {
                  final cab = _cabeceras(buscando, mios);
                  if (i < cab.length) return cab[i];
                  final j = i - cab.length;
                  if (buscando) {
                    if (resultados.isEmpty) {
                      return Padding(
                        padding: const EdgeInsets.only(top: T.s5),
                        child: Text(t.chooseMoodNoResults, style: T.caption),
                      );
                    }
                    return _FilaMood(
                      estado: resultados[j],
                      // Buscando no se enseña recuento: el contador es de los
                      // que se llevan cerca, y un cero al lado de cada
                      // resultado se leería como "esto no lo lleva nadie" en
                      // vez de "aquí no se está midiendo eso".
                      cuantos: null,
                      elegido: _esEstado(resultados[j]),
                      onTap: () => setState(() => _elegido = _ElegidoEstado(resultados[j])),
                    );
                  }
                  return _FilaMood(
                    estado: top[j].estado,
                    cuantos: top[j].cuantos,
                    elegido: _esEstado(top[j].estado),
                    onTap: () => setState(() => _elegido = _ElegidoEstado(top[j].estado)),
                  );
                },
              ),
            ),
            // ── El botón de guardar, fijo abajo ───────────────────────
            // Fijo y no al final de la lista: en una lista de mil, un botón
            // que hay que ir a buscar al fondo no existe.
            // ── El botón de guardar, del color del mood elegido ───────
            // Es lo que pedía el dueño con "más estructurado": la pantalla
            // responde al mood que estás eligiendo. Con Fiesta el botón es
            // morado y con Relax, azul. El color sale de `acentoRelleno`, que
            // es el único sitio donde vive esa regla (la comparten la cabecera
            // de Home y el perfil).
            if (_elegido != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, T.s2, 20, T.s3),
                child: Row(
                  children: [
                    Expanded(
                      child: PrimaryButton(
                        t.chooseMoodSave(_elegido!.nombre),
                        color: _elegido!.mood.acentoRelleno,
                        onTap: _guardando ? null : _guardar,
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

  bool _esEstado(Estado e) =>
      _elegido is _ElegidoEstado && (_elegido! as _ElegidoEstado).estado.texto == e.texto;

  /// Las piezas que van ANTES de la lista: la tarjeta de crear, "Mis moods" y
  /// el rótulo de la lista. Van dentro del mismo `ListView` para que scrolleen
  /// con ella —si no, la pantalla se queda con media pantalla fija y una
  /// ventanita de lista debajo.
  List<Widget> _cabeceras(bool buscando, List<MoodGuardado> mios) {
    final t = context.t;
    final me = ref.read(meProvider).value;
    final puesto = me?.activeMoodPropio;
    return [
      // La tarjeta de crear va ARRIBA DEL TODO y sale siempre, se esté
      // buscando o no: si buscas algo que no está, crearlo es justo lo que
      // quieres hacer, y tenerlo delante ahorra volver a subir.
      _TarjetaCrear(onTap: () => creaYPonMoodPropio(context, ref, me?.activeMood)),
      const SizedBox(height: T.s5),
      // "Mis moods" sólo con moods propios guardados. Sin ellos no se enseña
      // un rótulo con un hueco debajo: la puerta para el primero es la
      // tarjeta de arriba, que ya está a la vista.
      if (mios.isNotEmpty && !buscando) ...[
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(child: Overline(t.misMoodsTitle)),
            // "Ver todo" lleva a la pantalla donde se BORRAN. Aquí no hay
            // aspas a propósito: el cajón tiene tope de veinte, así que borrar
            // hace falta, pero un aspa a seis píxeles del nombre dentro de una
            // rejilla que se toca para elegir es un borrado por accidente
            // esperando a pasar. Es el mismo reparto que en Home: elegir
            // donde se elige, borrar donde hay sitio para preguntar.
            Semantics(
              container: true,
              button: true,
              label: t.discoverSeeAll,
              child: GestureDetector(
                key: const Key('elegir-mood-ver-todos'),
                behavior: HitTestBehavior.opaque,
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const MisMoodsScreen()),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                  child: Text(t.discoverSeeAll,
                      style: T.caption.copyWith(fontSize: 12, fontWeight: FontWeight.w600, color: T.pinkOn)),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: T.s3),
        Wrap(
          spacing: T.s2,
          runSpacing: T.s2,
          children: [
            for (final g in mios)
              ChipMoodPropio(
                key: Key('elegir-mi-mood-${g.id}'),
                emoji: g.mood.emoji,
                texto: g.mood.texto,
                base: g.mood.base,
                comp: g.mood.comp,
                activo: _elegido is _ElegidoPropio
                    ? (_elegido! as _ElegidoPropio).guardado.id == g.id
                    : mismoMoodPropio(puesto, g.mood),
                onTap: () => setState(() => _elegido = _ElegidoPropio(g)),
              ),
          ],
        ),
        const SizedBox(height: T.s5),
      ],
      // Sin el "Top 12" de la derecha: ya no hay doce ni hay top, y poner el
      // número de verdad (1.536) no informa de nada, asusta un poco y
      // envejece solo en cuanto se añade una frase.
      // "Todos los moods" y no "Moods más usados". Es el catálogo ENTERO
      // (1.540 frases): llamarlo "los más usados" prometía dos cosas que no
      // hay, un recorte de los de arriba y un uso por frase. Va ordenado por
      // uso de familia, pero eso es el ORDEN, no un filtro — y el rótulo de
      // una lista dice qué hay dentro, no cómo está ordenada.
      Overline(buscando ? t.chooseMoodResults : t.chooseMoodAllMoods),
      const SizedBox(height: T.s3),
    ];
  }
}

/// La tarjeta de degradado que abre el constructor.
///
/// Rosa y no del color del mood: no representa ningún mood, representa la
/// acción de inventarse uno, y el rosa es el color de acción de la app.
class _TarjetaCrear extends StatelessWidget {
  const _TarjetaCrear({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    return Semantics(
      container: true,
      button: true,
      label: t.chooseMoodCreateTitle,
      child: GestureDetector(
        key: const Key('elegir-mood-crear'),
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(T.s4),
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(T.rLg), gradient: T.brandGradient),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: T.white.withValues(alpha: 0.22),
                  borderRadius: BorderRadius.circular(T.rSm),
                ),
                child: const Icon(Icons.auto_awesome, size: 22, color: T.white),
              ),
              const SizedBox(width: T.s3),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(t.chooseMoodCreateTitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: T.label.copyWith(fontSize: 17, fontWeight: FontWeight.w700, color: T.white)),
                    const SizedBox(height: 2),
                    Text(t.chooseMoodCreateBody,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: T.caption.copyWith(fontWeight: FontWeight.w400, color: T.white.withValues(alpha: 0.9))),
                  ],
                ),
              ),
              const SizedBox(width: T.s2),
              const Icon(Icons.arrow_forward, size: 20, color: T.white),
            ],
          ),
        ),
      ),
    );
  }
}

/// Una fila de la lista: el emoji del mood sobre su color, el nombre, cuánta
/// gente lo lleva cerca, y el círculo de elegido.
class _FilaMood extends StatelessWidget {
  const _FilaMood({
    required this.estado,
    required this.cuantos,
    required this.elegido,
    required this.onTap,
  });

  final Estado estado;

  /// `null` = aquí no se está contando (búsqueda). Distinto de `0`, que es
  /// "no lo lleva nadie cerca" y sí se dice.
  final int? cuantos;
  final bool elegido;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final m = estado.mood;
    return Padding(
      padding: const EdgeInsets.only(bottom: T.s2),
      child: Semantics(
        container: true,
        button: true,
        selected: elegido,
        label: estado.texto,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              // Elegido: el color del propio mood, no un morado fijo. La regla
              // de un mood = un color vale también aquí, y así al marcarlo se
              // ve de qué color se te va a poner la ficha.
              color: elegido ? m.acentoTinte : T.white,
              borderRadius: T.brMd,
              border: Border.all(color: elegido ? m.acentoBorde : T.gray200, width: elegido ? 2 : 1),
            ),
            child: Row(
              children: [
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(color: m.acentoTinte, borderRadius: T.brSm),
                  alignment: Alignment.center,
                  child: MoodEmoji3D(m, size: 28),
                ),
                const SizedBox(width: T.s3),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(estado.texto,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: T.label.copyWith(fontWeight: FontWeight.w600)),
                      // ── EL RECUENTO, SÓLO CUANDO DICE ALGO ──────────
                      // De dos para arriba. Y son dos motivos distintos:
                      //
                      //  · con UNO, la cifra ata esa frase a la única persona
                      //    que la lleva, y eso es señalar a alguien. Es la
                      //    misma regla que la fila de Home.
                      //  · con CERO, "Nadie cerca todavía" se repetía en las
                      //    MIL QUINIENTAS filas del catálogo. Una línea que
                      //    sale siempre y dice lo mismo no informa: es ruido
                      //    debajo de cada nombre, y encima hace que las pocas
                      //    filas que SÍ tienen gente no se distingan de un
                      //    vistazo, que es justo para lo que sirve el dato.
                      if (cuantos != null && cuantos! >= 2) ...[
                        const SizedBox(height: 2),
                        Text(t.chooseMoodPeopleNearby(cuantos!),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: T.caption.copyWith(fontSize: 12, fontWeight: FontWeight.w400)),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: T.s2),
                Container(
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(
                    // Relleno con blanco encima: aquí sí importa el contraste,
                    // que el check es un icono de 15 px.
                    color: elegido ? m.acentoRelleno : Colors.transparent,
                    shape: BoxShape.circle,
                    border: elegido ? null : Border.all(color: T.gray200),
                  ),
                  child: elegido ? const Icon(Icons.check, size: 15, color: T.white) : null,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
