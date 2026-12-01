import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/i18n.dart';
import '../core/models.dart';
import '../core/mood.dart';
import '../core/tokens.dart';
import '../core/widgets.dart';
import '../data/fotos.dart';
import '../state.dart';
// Se REUTILIZAN, no se copian: el visor de historias es el mismo de siempre
// (`historia.dart`), la apertura de las historias de otra persona es la de
// Cerca (`nearby.dart`) y la subida de una historia normal es la del perfil
// (`profile.dart`). Esta pantalla sólo pone la tira y el caso nuevo —la de ver
// una vez—, que es el único camino que no existía.
import 'camara.dart' show pedirFoto;
import 'historia.dart'
    show
        DiapositivaHistoria,
        abrirVisorHistoria,
        emojiDePersona,
        moodDeHistoria,
        puedoVerContenidoDeProvider;
import 'nearby.dart' show abrirColaHistoriasDe, PersonaConHistorias;
import 'profile.dart' show anadirFoto, deHoyDe;
import 'resumen_mes.dart' show resumenTiraProvider, TarjetaResumenMes;

/// Los uid de la gente que tienes cerca, en una sola cadena.
///
/// Parece un rodeo y no lo es: `nearbyProvider` vuelve a emitir cada vez que
/// alguien se mueve un metro, y una `List<String>` nueva nunca es igual a la
/// anterior, así que la consulta de historias se rehacía en cada latido del
/// GPS. Comparando cadenas, sólo se rehace cuando cambia **quién** hay cerca.
///
/// Se recorta a 30 porque es el tope de `whereIn` de Firestore. Van los más
/// cercanos primero (la lista ya viene ordenada), que es el recorte honesto:
/// "historias cerca de mí" empieza por lo más cerca.
///
/// **Y se cae de la consulta quien tiene el perfil privado y no le sigues.**
/// Ya no es porque tumbara la consulta: desde que cada foto lleva el sello
/// `autorPrivado`, la tira acota `autorPrivado == false` y las suyas ni se
/// rozan. Se quitan porque ocupar uno de los treinta huecos sin poder aportar
/// una sola historia es tirarlo: que los treinta sean los más cercanos de
/// entre los que SÍ tienen algo que enseñarte. Ver
/// `puedoVerContenidoDeProvider`.
///
/// Esa persona **no desaparece de Cerca**: la lista y el mapa los pinta
/// `nearbyProvider`, que no pasa por aquí. Lo único que pierde es el aro de
/// historia, porque de verdad no hay ninguna que puedas ver.
///
/// El recorte a 30 va DESPUÉS de quitarlos: si no, un puñado de privados se
/// comería los huecos de la consulta sin aportar una sola historia.
///
/// ── EL TOPE DE 30 NO ES UN DETALLE TÉCNICO: SE VE ─────────────────────────
///
/// El `.take(30)` es el tope de `whereIn` de Firestore, y aquí está bien
/// resuelto —se recorta lo que menos aporta—, pero conviene dejar escrito lo
/// que significa en la calle, porque **no avisa de nada cuando muerde**.
///
/// En una plaza llena con 36 personas cerca publicando, seis de ellas no
/// entran en esta consulta: **sus historias no salen en la tira de Home y
/// nadie se entera**. No hay error, no hay «y 6 más», no hay hueco. Quien
/// publicó y no aparece concluye que la app se ha tragado su historia, y quien
/// mira concluye que esas seis personas no han publicado.
///
/// Se midió el 21-ago-2026 sembrando gente de prueba: con 24 personas de
/// demostración ya dentro del radio, meter 12 más dejaba a seis fuera de la
/// tira. Por eso la siembra de pruebas pone 12 y no 30
/// (`firebase/seed-poblacion.js`).
///
/// Aquí NO se arregla —esta pantalla la lleva otro agente— y además el arreglo
/// no es subir el número: es paginar, o elegir a quién se recorta con un
/// criterio que se pueda contar (los más cercanos, los que no has visto). Lo
/// que no puede quedarse es que el recorte sea invisible.
final uidsCercaProvider = Provider<String>((ref) {
  final cerca = ref.watch(nearbyProvider).value ?? const <NearbyUser>[];
  return cerca
      .where((p) => ref.watch(puedoVerContenidoDeProvider(p.uid)))
      .take(30)
      .map((p) => p.uid)
      .join(',');
});

/// Los de aquí cerca que tienen el perfil privado y ya te aceptaron.
///
/// Se piden aparte porque son justo los que NO puede traer la consulta grande:
/// su contenido lleva el sello `autorPrivado: true` y la tira general acota
/// `autorPrivado == false`. Ver `historiasCercaProvider`.
///
/// Van sobre `uidsCercaProvider`, que ya ha dejado fuera a los privados que no
/// te aceptan: lo que queda privado aquí es, por definición, gente a la que
/// sigues.
final uidsPrivadosCercaProvider = Provider<String>((ref) {
  final ids = ref.watch(uidsCercaProvider);
  if (ids.isEmpty) return '';
  return ids
      .split(',')
      .where((u) => ref.watch(perfilPrivadoProvider(u)).value == true)
      .join(',');
});

/// Cuántos autores privados caben en UNA consulta.
///
/// Sin el filtro `autorPrivado == false` las reglas tienen que mirar autor por
/// autor, y Firestore corta a **diez los documentos que una regla abre por
/// consulta**. Pasado ese tope no devuelve menos historias: **deniega la
/// consulta entera**. Medido contra el emulador: diez pasan, once ya no.
///
/// Sólo afecta a esta rama pequeña —los privados a los que sigues—; la tira
/// general no abre ni un documento y no tiene este tope.
///
/// Son NUEVE, no diez, desde los dos mundos: si quien consulta es menor, la
/// regla abre además su propia ficha (para que quien acaba de cumplir 18 no
/// siga viendo lo de los menores con el token viejo; ver `puedeListarApunte`
/// en `firestore.rules`), y eso gasta uno de los diez. A un adulto le
/// seguirían cabiendo diez, pero una tanda menos no se nota y así no hay dos
/// números según quién mire.
const _kPrivadosPorConsulta = 9;

/// Junta varias consultas de historias en un solo flujo, con lo último de cada
/// una. Una que falle no puede dejar sin tira a las demás: se queda vacía y las
/// otras siguen — la tira general y la de los privados son independientes.
Stream<List<Foto>> _juntarHistorias(List<Stream<List<Foto>>> fuentes) {
  final ultimas = List<List<Foto>>.filled(fuentes.length, const <Foto>[]);
  final subs = <StreamSubscription<List<Foto>>>[];
  late final StreamController<List<Foto>> salida;
  void emitir() {
    if (salida.isClosed) return;
    final todas = [for (final l in ultimas) ...l];
    todas.sort((a, b) => (b.createdAt ?? DateTime(0)).compareTo(a.createdAt ?? DateTime(0)));
    salida.add(todas);
  }

  salida = StreamController<List<Foto>>(
    onListen: () {
      for (var i = 0; i < fuentes.length; i++) {
        final j = i;
        subs.add(fuentes[j].listen(
          (l) { ultimas[j] = l; emitir(); },
          onError: (Object e) { debugPrint('historias: una tanda no ha venido ($e)'); ultimas[j] = const <Foto>[]; emitir(); },
        ));
      }
    },
    onCancel: () async {
      for (final s in subs) { await s.cancel(); }
      subs.clear();
    },
  );
  return salida.stream;
}

/// Historias vivas de la gente de alrededor.
///
/// **Sin mood no hay tira.** Es la regla del producto, la misma que hace que
/// Cerca esté vacía: sin mood no ves a nadie, así que tampoco sus historias.
/// No hace falta comprobarlo dos veces —sin mood `nearbyProvider` ya viene
/// vacío y el servidor tampoco daría la lista—, pero se deja explícito porque
/// es una regla, no una consecuencia.
final historiasCercaProvider = StreamProvider<List<Foto>>((ref) {
  final me = ref.watch(meProvider).value;
  if (me == null || me.activeMood == null) return Stream.value(const []);
  final ids = ref.watch(uidsCercaProvider);
  if (ids.isEmpty) return Stream.value(const []);
  final repo = ref.watch(repoProvider);
  final todos = ids.split(',');

  // DOS consultas, no ocho tandas.
  //
  // La grande, con TODO el mundo de golpe: acotando `autorPrivado == false`
  // las reglas demuestran el permiso con lo que la propia consulta dice y no
  // abren un solo documento, así que aquí el único tope es el `whereIn` de
  // Firestore (30) — el mismo con el que llega la lista.
  //
  // Y la pequeña, con los privados que ya te aceptaron, que por definición no
  // salen en la anterior. Esa sí abre un documento por autor, así que va en
  // tandas de diez (ver `_kPrivadosPorConsulta`).
  final publicas = repo.watchHistoriasDe(todos, soloPublicas: true, mundo: me.mundo);
  final privados = ref.watch(uidsPrivadosCercaProvider);
  if (privados.isEmpty) return publicas;
  final suyos = privados.split(',');
  final tandas = <List<String>>[
    for (var i = 0; i < suyos.length; i += _kPrivadosPorConsulta)
      suyos.sublist(i, i + _kPrivadosPorConsulta > suyos.length ? suyos.length : i + _kPrivadosPorConsulta),
  ];
  // Juntas, y una que falle no puede dejar sin tira a la otra.
  return _juntarHistorias([publicas, for (final t in tandas) repo.watchHistoriasDe(t)]);
});

/// Las historias de ver una vez que YA he abierto.
///
/// El apunte de quién ha visto qué lo escribe el servidor en
/// `fotos/{id}/vistas/{uid}` y cada uno sólo puede leer el suyo: una lista de
/// espectadores legible por cualquiera diría quién ha visto qué, que no es
/// asunto de nadie más.
final historiasVistasProvider = StreamProvider<Set<String>>((ref) {
  ref.watch(authStateProvider);
  return ref.watch(repoProvider).watchHistoriasVistas();
});

/// Tira de historias estilo Instagram con la gente que tienes cerca (Home).
///
/// Sólo se pinta con mood puesto: quien la llama ya está dentro de la rama con
/// mood de Home, y el provider lo vuelve a comprobar.
class TiraHistoriasCerca extends ConsumerStatefulWidget {
  const TiraHistoriasCerca({super.key});

  @override
  ConsumerState<TiraHistoriasCerca> createState() => _TiraHistoriasCercaState();
}

class _TiraHistoriasCercaState extends ConsumerState<TiraHistoriasCerca> {
  /// Qué historias estaban vistas **al entrar en la pantalla**.
  ///
  /// El orden de la rejilla se decide con esto y no con lo que está visto
  /// AHORA, y es a propósito. Las vistas van al final —lo que te falta,
  /// arriba—, pero si eso se recalcula en vivo, al cerrar el visor la tarjeta
  /// que acabas de mirar salta al fondo de la rejilla delante de tus ojos: la
  /// pantalla se mueve sola justo cuando vuelves a ella y pierdes de vista
  /// dónde estabas.
  ///
  /// Así que el borde SÍ se apaga en el momento (eso es información, y en su
  /// sitio no molesta) y el ORDEN espera a la próxima vez que entres. Es la
  /// misma regla que usan las bandejas de correo con lo leído.
  ///
  /// ── LAS DOS COSAS QUE HACÍAN QUE «AL ENTRAR» NO FUERA NUNCA ───────────
  /// El dueño mandó una captura con una historia SIN VER en tercer lugar,
  /// detrás de dos ya vistas, y tenía toda la razón: el orden no se aplicaba.
  /// No era el criterio, era CUÁNDO se tomaba la foto. Dos fallos a la vez:
  ///
  ///  1 · **«Al entrar» pasaba una sola vez por sesión.** Las cinco pestañas
  ///      viven en un `IndexedStack`, así que este `State` se monta al arrancar
  ///      la app y no se destruye jamás: cambiar de pestaña y volver no lo
  ///      remonta. Con un `??=` que sólo se cumple una vez, la foto era la del
  ///      arranque y no se refrescaba nunca más. Ahora se vuelve a tomar cada
  ///      vez que Home pasa a ser la pestaña activa (`pestanaActivaProvider`),
  ///      que es lo que de verdad significa «vuelvo a entrar».
  ///
  ///  2 · **Se tomaba antes de saber nada.** `historiasVistasProvider` es un
  ///      flujo, y hasta que el servidor contesta no tiene valor; quien lo lee
  ///      cae en `?? const {}`. Si la foto se tomaba en ese hueco —y se tomaba,
  ///      porque la gente de cerca llega antes que las vistas—, quedaba
  ///      CONGELADO EL CONJUNTO VACÍO: para esta rejilla no había ninguna
  ///      vista, así que ninguna iba al final. En toda la sesión. Por eso ahora
  ///      sólo se congela cuando el flujo ya ha emitido de verdad (`hasValue`).
  Set<String>? _ordenAlEntrar;

  /// La pestaña que se miraba la última vez que se pintó esto. Sirve para
  /// distinguir «sigo aquí» de «acabo de volver».
  int _pestanaAnterior = 0;

  @override
  Widget build(BuildContext context) {
    final fotos = ref.watch(historiasCercaProvider).value ?? const <Foto>[];
    final cerca = ref.watch(nearbyProvider).value ?? const <NearbyUser>[];
    // El AsyncValue entero y no sólo su `.value`: hace falta saber si el
    // servidor ya ha contestado (`hasValue`) para no congelar el orden con un
    // conjunto vacío que todavía no significa "no hay ninguna vista".
    final vistasAsync = ref.watch(historiasVistasProvider);
    final vistas = vistasAsync.value ?? const <String>{};

    // EL RESUMEN DEL MES. `null` casi siempre —lo decide el servidor
    // (`resumenParaTira`), que aplica el umbral y la ventana de días—, y `null`
    // significa que no sale NADA: ni entrada apagada ni «este mes no hay». Con
    // el umbral, la mayoría no tiene resumen, y una entrada de más en la tira
    // de quien no lo tiene es peor que una de menos. Ver `resumen_mes.dart`.
    final resumen = ref.watch(resumenTiraProvider).value;

    // ── Volver a Home descongela el orden ───────────────────────────────
    // Sin esto, «las vistas al final» sólo se calculaba en el arranque de la
    // app. Se hace en el build y no en un `listen` porque lo único que se
    // quiere es que la PRÓXIMA pintada use una foto nueva.
    final pestana = ref.watch(pestanaActivaProvider);
    if (pestana != _pestanaAnterior) {
      if (pestana == 0) _ordenAlEntrar = null;
      _pestanaAnterior = pestana;
    }
    final porUid = {for (final p in cerca) p.uid: p};

    // Vivas y de alguien que sigue estando cerca. Lo segundo importa: entre la
    // consulta y este build alguien puede haberse ido, y una historia de quien
    // ya no está no es "cerca de mí".
    final vivas = deHoyDe(
      fotos,
    ).where((f) => porUid.containsKey(f.userId)).toList();

    // Las de ver una vez **sin abrir**: una ya gastada no es nada que ver, y
    // dejar su tarjeta ahí es prometer una historia que no existe.
    final unaVez = vivas
        .where((f) => f.unaVez && !vistas.contains(f.id))
        .toList();
    final normales = <String, List<Foto>>{};
    for (final f in vivas.where((f) => !f.unaVez)) {
      (normales[f.userId] ??= <Foto>[]).add(f);
    }

    // **Sólo quien tiene algo que ver.** Aquí salían todos los de la zona,
    // tuvieran historia o no, y las tarjetas sin historia llevaban a la ficha:
    // una rejilla de perfiles disfrazada de historias. Ahora entra quien tiene
    // historia viva —normal o de ver una vez sin abrir— y nadie más.
    //
    // El orden es el de Cerca (por cercanía), con las de ver una vez delante
    // porque son las que se pierden.
    //
    // Y **las ya vistas al final** (ver `porVer` justo debajo).
    final conNormales = cerca
        .where(
          (p) =>
              (normales[p.uid] ?? const <Foto>[]).isNotEmpty &&
              !unaVez.any((f) => f.userId == p.uid),
        )
        .toList();

    // **Lo ya visto, al final.** Una tira de historias es una lista de cosas
    // pendientes: lo que ya has mirado no puede seguir ocupando el primer
    // sitio, o cada vez cuesta más encontrar lo nuevo. Dentro de cada grupo se
    // respeta el orden de Cerca (por cercanía), que es el criterio de quien
    // pinta la lista; esto sólo parte la lista en dos.
    //
    // "Vista" es haber mirado TODAS sus historias, no una: a quien le quedan
    // dos por ver sigue teniendo algo que enseñarte.
    // La foto del "qué había visto" se toma la primera vez que hay algo que
    // ordenar, y no se vuelve a tocar mientras la pantalla siga montada.
    // Sólo se congela con las dos cosas puestas: algo que ordenar Y el flujo
    // de vistas ya emitido. Con `hasValue` en falso, lo que hay es "todavía no
    // se sabe", no "no hay ninguna".
    if (conNormales.isNotEmpty && vistasAsync.hasValue) {
      _ordenAlEntrar ??= {...vistas};
    }
    final congelado = _ordenAlEntrar ?? vistas;
    bool porVerAlEntrar(NearbyUser p) {
      final suyas = normales[p.uid] ?? const <Foto>[];
      return suyas.any((f) => !congelado.contains(f.id));
    }

    conNormales.sort((a, b) {
      final va = porVerAlEntrar(a), vb = porVerAlEntrar(b);
      if (va != vb) return va ? -1 : 1;
      // Desempate FIJO dentro de cada grupo. `List.sort` de Dart no es
      // estable, así que devolver 0 aquí dejaba el orden dentro de "por ver"
      // a lo que decidiera el algoritmo esa vez: la rejilla se rebarajaba
      // sola entre refrescos aunque no hubiera cambiado nada. El uid no
      // cambia nunca.
      return a.uid.compareTo(b.uid);
    });

    // La cola del visor: la MISMA lista y el MISMO orden que las tarjetas. Así
    // lo que ves al pasar de persona es exactamente lo que tenías debajo en la
    // rejilla, ya vistas incluidas y en el mismo sitio.
    final cola = [
      for (final p in conNormales) (persona: p, fotos: normales[p.uid]!),
    ];

    // Lo que se enseña de verdad, que es lo que tiene que contar la cabecera:
    // con "18 a 500 m" encima de seis tarjetas el número miente.
    final cuantas = unaVez.length + conNormales.length + (resumen == null ? 0 : 1);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Sólo el rótulo. El "29 a 500 m" de la derecha lo quitó el dueño el
        // 20-ago: contaba la misma gente que ya se ve en la rejilla de abajo,
        // y el radio (500 m) es una constante de la app, no una noticia. Se
        // leía como un dato y no lo era.
        Overline(context.t.homeZoneMoods),
        // El otro lado del aire de la cabecera. Va a la par que el hueco de
        // encima (`home.dart`): si sólo se sube uno, el rótulo deja de estar
        // apretado para quedar descentrado entre sus dos bloques.
        const SizedBox(height: T.s3),
        // El board pide **tarjetas con la foto**, en dos columnas, no una tira
        // de círculos: la gracia es ver a la gente, y en un círculo de 62 no
        // se ve nada. El nombre y el mood van encima de la foto, con un velo
        // oscuro debajo para que se lean sobre cualquier imagen.
        LayoutBuilder(
          builder: (context, c) {
            const hueco = T.s3;
            final ancho = (c.maxWidth - hueco) / 2;
            return Wrap(
              spacing: hueco,
              runSpacing: hueco,
              children: [
                // EL PRIMERO, y con otra cara: no es la historia de nadie.
                // Va delante incluso de las de ver una vez a propósito — dura
                // unos días y es de otra clase, así que no compite con ellas
                // por el sitio; se lo cede solo en cuanto se acaba su ventana.
                if (resumen != null)
                  SizedBox(width: ancho, child: TarjetaResumenMes(datos: resumen)),
                for (final f in unaVez)
                  SizedBox(
                    width: ancho,
                    child: _TarjetaPersona(
                      persona: porUid[f.userId]!,
                      fotos: const <Foto>[],
                      unaVez: f,
                    ),
                  ),
                for (final p in conNormales)
                  SizedBox(
                    width: ancho,
                    child: _TarjetaPersona(
                      persona: p,
                      fotos: normales[p.uid]!,
                      cola: cola,
                    ),
                  ),
              ],
            );
          },
        ),
        // Sin nadie que enseñar, una línea que lo dice. La sección no se
        // esconde entera a propósito: el título es la respuesta a "¿y las
        // historias?", y sin él el hueco parecería la app rota.
        if (cuantas == 0) ...[
          const SizedBox(height: 2),
          Text(
            context.t.homeStoriesEmpty,
            style: T.caption.copyWith(
              fontSize: 12,
              fontWeight: FontWeight.w400,
            ),
          ),
        ],
      ],
    );
  }
}

/// Círculo de una historia **de ver una vez**.
///
/// Se distingue a simple vista y a propósito: no lleva miniatura —no puede,
/// no hay URL que pintar— sino un sobre cerrado, la misma señal que ya usa el
/// chat para lo mismo. Sin abrir va en negro con el aro rosa; abierta, en gris
/// y con el sobre ya abierto. Que no se parezca a una historia normal es la
/// mitad de la función: al tocarla se gasta.
class _CirculoUnaVez extends ConsumerWidget {
  const _CirculoUnaVez({
    required this.size,
    required this.foto,
    required this.persona,
    required this.vista,
  });

  final double size;
  final Foto foto;
  final NearbyUser persona;
  final bool vista;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Semantics(
      button: true,
      label: context.t.storyOnceA11y(persona.name),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => _abrir(context, ref),
        child: Padding(
          padding: const EdgeInsets.only(right: 14),
          child: Column(
            children: [
              Container(
                width: size,
                height: size,
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: vista ? T.gray200 : T.pink,
                    width: vista ? 1.5 : 2.5,
                  ),
                ),
                child: Container(
                  decoration: BoxDecoration(
                    color: vista ? T.gray100 : T.ink,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    vista ? Icons.drafts_outlined : Icons.mail_outline,
                    size: 22,
                    color: vista ? T.gray500 : T.white,
                  ),
                ),
              ),
              const SizedBox(height: 7),
              _Pie(
                vista ? context.t.storyOnceSeen : persona.name,
                ancho: size + 8,
                color: vista ? T.gray500 : T.ink,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _abrir(BuildContext context, WidgetRef ref) async {
    final t = context.t;
    if (vista) {
      showToast(context, t.storyOnceAlreadySeen);
      return;
    }
    // Se avisa antes: al tocar se gasta, y eso no puede ser una sorpresa.
    final seguro = await showMSheet<bool>(context, (c) {
      return Padding(
        padding: T.screenPad,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              t.storyOnceOpenTitle,
              style: T.title.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 6),
            Text(
              t.storyOnceOpenBody(persona.name),
              style: T.body.copyWith(
                fontSize: 15,
                color: T.gray700,
                height: 21 / 15,
              ),
            ),
            const SizedBox(height: T.s4),
            PrimaryButton(
              t.storyOnceOpenConfirm,
              onTap: () => Navigator.of(c).pop(true),
            ),
            const SizedBox(height: T.s2),
            GhostButton(
              t.commonCancel,
              onTap: () => Navigator.of(c).pop(false),
            ),
          ],
        ),
      );
    });
    if (seguro != true || !context.mounted) return;

    try {
      final bytes = await ref.read(repoProvider).abrirHistoriaUnaVez(foto.id);
      if (!context.mounted) return;
      // El visor es el de siempre. `DiapositivaHistoria` acepta un
      // `ImageProvider`, así que los bytes que devuelve la callable entran tal
      // cual con `MemoryImage`: no hay URL, no hay fichero en el móvil y no
      // hace falta un segundo visor.
      await abrirVisorHistoria(
        context,
        diapositivas: [
          DiapositivaHistoria(
            imagen: MemoryImage(bytes),
            mood: foto.mood,
            moodPropio: foto.moodPropio,
            creada: foto.createdAt,
            frase: foto.frase.isEmpty ? null : foto.frase,
          ),
        ],
        autor: persona.name,
        autorUid: persona.uid,
        autorMood: persona.mood,
        autorMoodPropio: persona.moodPropio,
        autorFoto: urlFoto(persona.photoUrl),
        distancia: persona.distancia(t),
      );
    } catch (e) {
      debugPrint('no se pudo abrir la historia de ver una vez: $e');
      if (context.mounted) showToast(context, t.storyOnceOpenError);
    }
  }
}

/// Publicar una historia desde Home: normal o **de ver una vez**.
///
/// La normal no se reimplementa: es `anadirFoto(historia: true)`, la misma del
/// perfil. La de ver una vez es la única que necesita camino propio, porque los
/// bytes no pueden pasar por Storage desde el móvil (ver `Repo`).
Future<void> publicarHistoriaDesdeHome(
  BuildContext context,
  WidgetRef ref,
) async {
  final t = context.t;
  final modo = await showMSheet<String>(context, (c) {
    return Padding(
      padding: T.screenPad,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            t.storyPublishTitle,
            style: T.title.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: T.s3),
          _FilaModo(
            icon: Icons.auto_awesome_outlined,
            titulo: t.storyPublishNormal,
            cuerpo: t.storyPublishNormalBody,
            onTap: () => Navigator.of(c).pop('normal'),
          ),
          _FilaModo(
            icon: Icons.mail_outline,
            titulo: t.storyPublishOnce,
            cuerpo: t.storyPublishOnceBody,
            onTap: () => Navigator.of(c).pop('unavez'),
          ),
          const SizedBox(height: T.s4),
          GhostButton(t.commonCancel, onTap: () => Navigator.of(c).pop()),
        ],
      ),
    );
  });
  if (modo == null || !context.mounted) return;

  if (modo == 'normal') {
    // El camino de siempre, que ahora pasa por el editor de historia (elegir
    // foto → colocar texto, stickers, dibujo y música → publicar). Se sigue
    // llamando a `anadirFoto` y no se copia aquí: la subida, los errores y los
    // avisos son los mismos que desde el perfil, y duplicarlos garantizaría
    // que se separaran al primer arreglo.
    await anadirFoto(context, ref, historia: true);
    return;
  }

  // ── De ver una vez ────────────────────────────────────────────────────
  // La misma hoja que el resto de la app, escrita una sola vez: `pedirFoto`.
  final elegida = await pedirFoto(context);
  if (elegida == null || !context.mounted) return;

  showToast(context, t.toastUploadingPhoto);
  try {
    await ref
        .read(repoProvider)
        .publicarHistoriaUnaVez(
          elegida,
          mood: ref.read(meProvider).value?.activeMood,
        );
    if (context.mounted) showToast(context, t.toastStoryOncePublished);
  } on FotoError catch (e) {
    if (context.mounted) showToast(context, mensajeFotoError(t, e));
  } catch (e) {
    debugPrint('no se pudo publicar la historia de ver una vez: $e');
    if (context.mounted) showToast(context, t.toastPhotoUploadError);
  }
}

class _FilaModo extends StatelessWidget {
  const _FilaModo({
    required this.icon,
    required this.titulo,
    required this.cuerpo,
    required this.onTap,
  });

  final IconData icon;
  final String titulo, cuerpo;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: onTap,
    behavior: HitTestBehavior.opaque,
    child: Container(
      padding: const EdgeInsets.symmetric(vertical: 14),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: T.gray100)),
      ),
      child: Row(
        children: [
          Icon(icon, size: 20, color: T.gray700),
          const SizedBox(width: T.s3),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(titulo, style: T.label),
                const SizedBox(height: 2),
                Text(
                  cuerpo,
                  style: T.caption.copyWith(
                    fontSize: 12,
                    fontWeight: FontWeight.w400,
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

/// Historia destacada de una persona de la zona: muestra su propia historia,
/// nunca la foto de perfil. El mood visible identifica la historia; al acabar
/// una persona el visor carga la primera historia de la siguiente de la cola.
class _TarjetaPersona extends ConsumerWidget {
  const _TarjetaPersona({
    required this.persona,
    required this.fotos,
    this.cola = const [],
    this.unaVez,
  });

  final NearbyUser persona;

  /// Sus historias normales vivas. Vacía sólo cuando la tarjeta es de una de
  /// ver una vez (`unaVez`), que no tiene miniatura que enseñar.
  final List<Foto> fotos;

  /// El resto de la rejilla, en su orden. Al acabarse las historias de esta
  /// persona el visor sigue por la siguiente de aquí, no se cierra.
  final List<PersonaConHistorias> cola;

  /// Historia de ver una vez: no se puede previsualizar, así que la tarjeta va
  /// tapada. Si se enseñara la foto ya no sería de ver una vez.
  final Foto? unaVez;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // **El mood que se pinta es el de LA HISTORIA**, no el que su autor lleve
    // ahora. La tarjeta enseña una historia concreta —la miniatura es
    // `fotos.first`, y tocarla abre por ahí—, así que el mood, el color del
    // anillo y la frase son los de esa historia. Antes salía `persona.mood`
    // con `persona.moodPropio`: cambiar de mood reescribía la tira entera y una
    // historia publicada "de fiesta" pasaba a decir "relax". Ver
    // `moodDeHistoria` en `historia.dart`.
    final laQueSeVe = unaVez ?? (fotos.isEmpty ? null : fotos.first);
    final suyo = moodDeHistoria(
      historia: laQueSeVe?.mood,
      historiaPropio: laQueSeVe?.moodPropio,
      autor: persona.mood,
      autorPropio: persona.moodPropio,
    );
    final mood = suyo.mood;
    final propio = suyo.propio;
    final foto = unaVez != null ? null : urlFoto(fotos.first.url);

    // Estado del anillo: sin ver (el color del mood, igual que siempre) /
    // vista (ya la he mirado entera: gris apagado, como el resto de la app
    // marca "esto ya no es novedad") / destacada (sobrevive a las 24 h: un
    // acento propio de la paleta, no el color del mood). Una de ver una vez no
    // tiene "vista": en cuanto se mira desaparece de esta tira, así que aquí
    // siempre está sin ver.
    //
    // Desde el 21-ago el borde es lo ÚNICO que lo cuenta en esta tarjeta: la
    // estrella que acompañaba a "destacada" se quitó por encargo del dueño.
    final vistas = ref.watch(historiasVistasProvider).value ?? const <String>{};
    final idsPersona = unaVez != null ? const <String>[] : fotos.map((f) => f.id);
    // TODAS, no alguna: con dos historias y una vista sigue a color, que es lo
    // que queda por ver. Y si esa persona publica una nueva después, la cuenta
    // cambia sola y el borde vuelve a color sin que nadie lo toque.
    final vistaEntera = unaVez == null && idsPersona.isNotEmpty && idsPersona.every(vistas.contains);
    final destacada = unaVez == null && fotos.any((f) => f.destacada);
    // ── El borde, con la misma regla que el aro del resto de la app ─────
    // Aquí no hay `MAvatar.conHistoria` que valga —esto son tarjetas con foto,
    // no avatares—, así que lo que hace de aro es el borde. Se le aplica la
    // misma regla, palabra por palabra, porque significan lo mismo y el dueño
    // los ve en la misma pantalla:
    //
    //  · ya vistas TODAS → `T.gray400` (era `gray200`, que sobre blanco casi
    //    no se distinguía de no tener borde: de ahí "no se queda gris");
    //  · sin ver → el rosa de marca, **no el color del mood**. El aro dejó de
    //    teñirse con el mood en toda la app por lo mismo: si cada persona lo
    //    tiene de un color, el color no puede significar además "sin ver".
    //
    // Destacada se queda como matiz del "sin ver" (rosa oscuro) y ya NO gana
    // sobre vista: si ganara, una destacada nunca se apagaría, que es
    // justamente lo que se estaba arreglando. Es además lo único que sigue
    // contando "destacada" en esta tarjeta desde que se quitó la estrella.
    final bordeColor = vistaEntera ? T.gray400 : (destacada ? T.pinkOn : T.pink);
    final bordeAncho = vistaEntera ? 1.5 : 2.5;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => unaVez != null
          ? abrirFotoUnaVezDeHistoria(context, ref, unaVez!, persona)
          : abrirColaHistoriasDe(context, cola, persona, 0),
      child: AspectRatio(
        // 5/6, que es el punto intermedio. El recorrido fue 3/4 (245 px de
        // alto en un móvil de 420, que la barra de abajo cortaba por la
        // mitad) → 4/5 (230) → 1/1 (184), y en cuadrado el dueño las vio
        // achatadas: "alarga un poco más las historias". Tiene razón de
        // fondo, una historia es VERTICAL y una portada cuadrada le recorta
        // arriba y abajo.
        //
        // 5/6 son 221 px en ese mismo móvil de 420: 37 px más que el cuadrado
        // y 9 menos que el 4/5 que ya se había descartado por grande. Las dos
        // condiciones que mandan siguen cumpliéndose y se han vuelto a medir
        // con el navegador: entra la PRIMERA FILA ENTERA sin bajar (acaba muy
        // por encima de la barra de abajo, y encima se ganaron los ~21 px de
        // la línea de "N personas con este mood cerca", que se quitó el mismo
        // día) y siguen cabiendo DOS POR FILA —eso lo fija el `Wrap` de
        // arriba, que reparte el ancho a la mitad, no esta proporción.
        aspectRatio: 5 / 6,
        child: Container(
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: avatarTint(mood),
            borderRadius: T.brLg,
            border: Border.all(color: bordeColor, width: bordeAncho),
          ),
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (foto != null)
                Image.network(
                  foto,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => _Inicial(persona: persona),
                )
              else
                _Inicial(persona: persona, sobre: unaVez != null),
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.center,
                    end: Alignment.bottomCenter,
                    colors: [Color(0x00000000), Color(0xB3000000)],
                  ),
                ),
              ),
              // Aquí iban dos distintivos y los dos se han ido (21-ago, el
              // dueño: "esta estrella y el punto, quítalo"). No se pierde
              // ninguna información con ellos:
              //
              //  · el PUNTO de arriba a la izquierda era el color del mood, y
              //    el mood ya está dos veces más en la misma tarjeta — en el
              //    borde y, con su emoji y su nombre, en la línea de abajo;
              //  · la ESTRELLA marcaba una historia destacada, que se sigue
              //    leyendo en el borde (rosa oscuro en vez del color del
              //    mood) y, donde de verdad importa, en los destacados del
              //    perfil de quien la publicó. En una rejilla de gente que no
              //    eres tú, "esta la tiene guardada" tampoco decía nada.
              //
              // `color` y `destacada` siguen usándose los dos ahí arriba, en
              // `bordeColor` y `bordeAncho`: no queda ningún cálculo huérfano.
              Positioned(
                left: 12,
                right: 12,
                bottom: 12,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      persona.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      // Ya vista = nombre apagado, además del anillo gris. Con
                      // el anillo solo, en una rejilla de fotos de colores, la
                      // diferencia no se ve: el nombre en blanco lleno seguía
                      // gritando lo mismo que el de una sin ver.
                      style: T.label.copyWith(
                        fontSize: 15,
                        fontWeight: vistaEntera ? FontWeight.w600 : FontWeight.w700,
                        color: vistaEntera ? T.white.withValues(alpha: 0.62) : T.white,
                      ),
                    ),
                    if (mood != null) ...[
                      const SizedBox(height: 3),
                      Row(
                        children: [
                          // El emoji de la persona, no el icono del mood: quien
                          // se ha compuesto una cara la enseña aquí, y quien usa
                          // un mood de la app enseña la suya. Nunca sin emoji.
                          emojiDePersona(propio: propio, mood: mood, size: 14),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              propio?.texto.isNotEmpty == true
                                  ? propio!.texto
                                  : mood.etiquetaCorta(context.t),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: T.caption.copyWith(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: T.white,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Respaldo cuando no hay foto (o no carga): la inicial sobre el tinte del
/// mood, que es lo mismo que hace el avatar en el resto de la app.
class _Inicial extends StatelessWidget {
  const _Inicial({required this.persona, this.sobre = false});

  final NearbyUser persona;
  final bool sobre;

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: avatarTint(persona.mood),
    child: Center(
      child: sobre
          ? Icon(
              Icons.mark_email_unread_outlined,
              size: 34,
              color: persona.mood?.on ?? T.gray700,
            )
          : Text(
              initials(persona.name),
              style: T.title.copyWith(
                fontSize: 34,
                color: persona.mood?.on ?? T.gray700,
              ),
            ),
    ),
  );
}

/// Abre una historia de ver una vez desde la rejilla de la zona.
///
/// Reutiliza el aviso y el visor del círculo de siempre en vez de copiarlos:
/// son el mismo gesto con la misma consecuencia —la foto se gasta— y duplicarlo
/// habría dejado dos avisos que se separan con cada arreglo.
Future<void> abrirFotoUnaVezDeHistoria(
  BuildContext context,
  WidgetRef ref,
  Foto foto,
  NearbyUser persona,
) => _CirculoUnaVez(
  size: 62,
  foto: foto,
  persona: persona,
  vista: false,
)._abrir(context, ref);

/// Pie de un círculo: el nombre debajo, recortado si no cabe.
class _Pie extends StatelessWidget {
  const _Pie(this.texto, {required this.ancho, this.color});

  final String texto;
  final double ancho;
  final Color? color;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: ancho,
    child: Text(
      texto,
      textAlign: TextAlign.center,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: T.overline.copyWith(
        fontWeight: FontWeight.w500,
        letterSpacing: 0,
        color: color ?? T.gray700,
      ),
    ),
  );
}
