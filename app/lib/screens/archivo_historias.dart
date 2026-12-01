import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/i18n.dart';
import '../core/models.dart';
import '../core/tokens.dart';
import '../core/widgets.dart';
import '../data/fotos.dart' show urlFoto;
import '../state.dart';
import '../widgets/story_grid.dart';
import 'profile.dart' show abrirHistoriasDelPerfil;

/// S·Archivo — el archivo privado de historias del usuario.
///
/// Enseña TODAS las historias que ya han pasado (las que dejaron de estar
/// vivas), en la rejilla de 3 de siempre (`widgets/story_grid.dart`) y con la
/// fecha encima de cada miniatura. Cuatro pestañas sobre el mismo material:
///
///  · **Archivo** — todas, de la más reciente a la más antigua.
///  · **Me gusta** — las mismas, ordenadas por los "me gusta" que recibieron.
///  · **Calendario** — por meses: se elige el mes y salen las de ese mes.
///  · **Ubicación** — de momento, un estado vacío honrado (ver más abajo).
///
/// **Qué es "una historia pasada".** No es "borrada": el servidor
/// (`caducarHistorias`, firebase/functions/index.js) borra de verdad la
/// historia que caduca SIN estar marcada como destacada, y a la destacada le
/// quita `expiresAt` y le pone `caducadaAt`. O sea: lo que sobrevive a las 24 h
/// es lo que el usuario decidió que se quedara. El archivo enseña exactamente
/// eso, y el pie de la pantalla no promete nada más.
///
/// **Por qué no hay mapa.** Se comprobó antes de escribir la pestaña: el
/// documento de una historia (`Foto`, core/models.dart) no tiene ni `lat` ni
/// `lng`; `Repo.publicarHistoria` no escribe posición y `firestore.rules` ni la
/// contempla. La única posición que guarda moodi es la del usuario AHORA
/// (`users.lat/lng`, que se pisa cada vez que se mueve), y usar esa para
/// colocar una historia de hace tres semanas sería inventarse el dato. Así que
/// la pestaña dice la verdad y no pinta nada.
class ArchivoHistoriasScreen extends ConsumerStatefulWidget {
  const ArchivoHistoriasScreen({super.key, this.pestanaInicial = 0});

  /// Con qué pestaña se abre (0..3). Existe para el contador de "me gusta" del
  /// perfil, que lleva directamente a la pestaña que los ordena.
  final int pestanaInicial;

  @override
  ConsumerState<ArchivoHistoriasScreen> createState() => _ArchivoHistoriasScreenState();
}

/// Las historias del usuario que YA no están vivas, de la más reciente a la más
/// antigua. `watchFotos` ya las devuelve ordenadas por `createdAt` descendente;
/// aquí sólo se quedan las historias pasadas (`esHistoria && !viva`), que es el
/// mismo criterio con el que el perfil decide si una historia sigue contando
/// como novedad.
final _pasadasProvider = StreamProvider.autoDispose<List<Foto>>((ref) {
  final uid = ref.watch(meProvider).value?.uid;
  if (uid == null) return Stream.value(const <Foto>[]);
  return ref.watch(repoProvider).watchFotos(uid).map(
        (l) => [for (final f in l) if (f.esHistoria && !f.viva) f],
      );
});

/// Cuántos "me gusta" lleva cada historia pasada. `null` = no se pudo saber
/// (ver `Repo.contarMeGustaDe`), que NO es lo mismo que cero: la pestaña dice
/// una cosa u otra según el caso, en vez de fingir ceros.
final _meGustaProvider = FutureProvider.autoDispose<Map<String, int>?>((ref) async {
  final pasadas = ref.watch(_pasadasProvider).value ?? const <Foto>[];
  if (pasadas.isEmpty) return const <String, int>{};
  return ref.watch(repoProvider).contarMeGustaDe([for (final f in pasadas) f.id]);
});

class _ArchivoHistoriasScreenState extends ConsumerState<ArchivoHistoriasScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs =
      TabController(length: 4, vsync: this, initialIndex: widget.pestanaInicial.clamp(0, 3));

  /// Mes elegido en la pestaña Calendario, como `(año, mes)`. `null` = el más
  /// reciente que tenga historias (se resuelve al pintar, porque la lista llega
  /// del stream y aquí todavía no se conoce).
  (int, int)? _mes;

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  /// Abre el archivo en el visor de historias de siempre, igual que en el
  /// perfil: una historia se ve como historia, con sus barritas y a pantalla
  /// completa. Antes salía la pantalla de gestión (una foto encajada y dos
  /// botones), que enseñaba "Quitar de destacadas" incluso sobre historias que
  /// no lo estaban.
  void _abrir(List<Foto> lista, String id) {
    final i = lista.indexWhere((f) => f.id == id);
    if (i < 0) return;
    final me = ref.read(meProvider).value;
    abrirHistoriasDelPerfil(
      context,
      lista,
      i,
      autor: me?.name ?? '',
      autorFoto: urlFoto(me?.photoUrl),
      autorMood: me?.activeMood,
      autorMoodPropio: me?.activeMoodPropio,
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final pasadas = ref.watch(_pasadasProvider).value ?? const <Foto>[];
    // `.value` es null tanto mientras carga como cuando el dato no se ha
    // podido leer; en los dos casos la pestaña no puede afirmar nada, que es
    // justo lo que hace.
    final meGusta = ref.watch(_meGustaProvider).value;

    return Scaffold(
      backgroundColor: T.white,
      body: SafeArea(
        child: Column(
          children: [
            MHeader(
              back: true,
              title: t.archiveTitle,
              titleStyle: T.body.copyWith(fontSize: 18, fontWeight: FontWeight.w600),
            ),
            TabBar(
              controller: _tabs,
              labelColor: T.ink,
              unselectedLabelColor: T.gray500,
              indicatorColor: T.pink,
              labelPadding: const EdgeInsets.symmetric(horizontal: T.s1),
              labelStyle: T.label.copyWith(fontSize: 13),
              unselectedLabelStyle: T.body.copyWith(fontSize: 13),
              tabs: [
                Tab(text: t.archiveTabArchive),
                Tab(text: t.archiveTabLikes),
                Tab(text: t.archiveTabCalendar),
                Tab(text: t.archiveTabLocation),
              ],
            ),
            Expanded(
              child: TabBarView(
                controller: _tabs,
                children: [
                  _pestanaArchivo(t, pasadas),
                  _pestanaMeGusta(t, pasadas, meGusta),
                  _pestanaCalendario(t, pasadas),
                  _pestanaUbicacion(t),
                ],
              ),
            ),
            // El pie va FUERA de las pestañas a propósito: la promesa de
            // privacidad vale para las cuatro, no para la que se esté mirando.
            Padding(
              padding: T.screenPad.add(const EdgeInsets.symmetric(vertical: T.s3)),
              child: Text(t.archivePrivacy, style: T.caption, textAlign: TextAlign.center),
            ),
          ],
        ),
      ),
    );
  }

  // ── Archivo ─────────────────────────────────────────────────────────────
  Widget _pestanaArchivo(AppLocalizations t, List<Foto> pasadas) {
    if (pasadas.isEmpty) {
      return _Vacio(icon: Icons.inventory_2_outlined, texto: t.archiveEmpty, nota: t.archiveEmptyNote);
    }
    return Padding(
      padding: T.screenPad.add(const EdgeInsets.only(top: T.s3)),
      child: StoryGrid(
        items: [for (final f in pasadas) StoryGridItem(id: f.id, imageUrl: f.url)],
        onTap: (id) => _abrir(pasadas, id),
        overlayBuilder: (c, item) => _Etiqueta(_fechaCorta(t, _porId(pasadas, item.id)?.createdAt)),
      ),
    );
  }

  // ── Me gusta ────────────────────────────────────────────────────────────
  Widget _pestanaMeGusta(AppLocalizations t, List<Foto> pasadas, Map<String, int>? meGusta) {
    // Sin dato no hay nada honrado que ordenar: enseñar el archivo entero con
    // un 0 en cada foto diría que nadie dio ninguno, y lo que pasa es que no se
    // ha podido saber.
    if (meGusta == null) {
      return _Vacio(icon: Icons.favorite_border, texto: t.archiveLikesEmpty, nota: t.archiveLikesEmptyNote);
    }
    final conMeGusta = [for (final f in pasadas) if ((meGusta[f.id] ?? 0) > 0) f]
      ..sort((a, b) {
        final d = (meGusta[b.id] ?? 0).compareTo(meGusta[a.id] ?? 0);
        // A igual número de "me gusta", la más reciente primero: es el mismo
        // orden que el resto de la pantalla.
        return d != 0 ? d : (b.createdAt ?? DateTime(0)).compareTo(a.createdAt ?? DateTime(0));
      });
    if (conMeGusta.isEmpty) {
      return _Vacio(icon: Icons.favorite_border, texto: t.archiveLikesNone);
    }
    return Padding(
      padding: T.screenPad.add(const EdgeInsets.only(top: T.s3)),
      child: StoryGrid(
        items: [for (final f in conMeGusta) StoryGridItem(id: f.id, imageUrl: f.url)],
        onTap: (id) => _abrir(conMeGusta, id),
        overlayBuilder: (c, item) => _Etiqueta('${meGusta[item.id] ?? 0}', icon: Icons.favorite),
      ),
    );
  }

  // ── Calendario ──────────────────────────────────────────────────────────
  /// Por meses y no por días sueltos: una tira de días con una historia cada
  /// uno serían decenas de secciones de una foto. Se elige el mes arriba y
  /// debajo salen sus historias con el día encima de cada una.
  Widget _pestanaCalendario(AppLocalizations t, List<Foto> pasadas) {
    if (pasadas.isEmpty) {
      return _Vacio(icon: Icons.calendar_today_outlined, texto: t.archiveEmpty, nota: t.archiveEmptyNote);
    }
    // Meses con historias, del más reciente al más antiguo. Se recorre la lista
    // ya ordenada, así que basta con no repetir.
    final meses = <(int, int)>[];
    for (final f in pasadas) {
      final d = f.createdAt;
      if (d == null) continue;
      final k = (d.year, d.month);
      if (!meses.contains(k)) meses.add(k);
    }
    if (meses.isEmpty) {
      return _Vacio(icon: Icons.calendar_today_outlined, texto: t.archiveEmpty, nota: t.archiveEmptyNote);
    }
    // El mes elegido puede haber desaparecido (se borró su última historia):
    // en ese caso se cae al más reciente en vez de enseñar un mes vacío.
    final actual = _mes != null && meses.contains(_mes) ? _mes! : meses.first;
    final delMes = [
      for (final f in pasadas)
        if (f.createdAt != null && f.createdAt!.year == actual.$1 && f.createdAt!.month == actual.$2) f,
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: T.hChipSmall + T.s5,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: T.screenPad.add(const EdgeInsets.only(top: T.s3)),
            children: [
              for (final m in meses)
                Padding(
                  padding: const EdgeInsets.only(right: T.s2),
                  child: _ChipMes(
                    texto: t.archiveMonthYear(_mesNombre(t, m.$2), m.$1),
                    activo: m == actual,
                    onTap: () => setState(() => _mes = m),
                  ),
                ),
            ],
          ),
        ),
        Expanded(
          child: Padding(
            padding: T.screenPad.add(const EdgeInsets.only(top: T.s2)),
            child: StoryGrid(
              items: [for (final f in delMes) StoryGridItem(id: f.id, imageUrl: f.url)],
              onTap: (id) => _abrir(delMes, id),
              emptyLabel: t.archiveEmpty,
              overlayBuilder: (c, item) => _Etiqueta(_diaCorto(t, _porId(delMes, item.id)?.createdAt)),
            ),
          ),
        ),
      ],
    );
  }

  // ── Ubicación ───────────────────────────────────────────────────────────
  Widget _pestanaUbicacion(AppLocalizations t) =>
      _Vacio(icon: Icons.location_off_outlined, texto: t.archiveLocationEmpty, nota: t.archiveLocationNote);
}

Foto? _porId(List<Foto> l, String id) {
  for (final f in l) {
    if (f.id == id) return f;
  }
  return null;
}

// ── Fechas ────────────────────────────────────────────────────────────────
// Igual que en Home y en Corazones: los meses salen del ARB y no de `intl`,
// porque la app no carga datos de localización y `DateFormat` sin inicializar
// los devolvería en inglés.
String _mesNombre(AppLocalizations t, int mes) => [
      t.monthJanuary,
      t.monthFebruary,
      t.monthMarch,
      t.monthApril,
      t.monthMay,
      t.monthJune,
      t.monthJuly,
      t.monthAugust,
      t.monthSeptember,
      t.monthOctober,
      t.monthNovember,
      t.monthDecember,
    ][(mes - 1).clamp(0, 11)];

String _diaNombre(AppLocalizations t, int weekday) => [
      t.weekdayMonday,
      t.weekdayTuesday,
      t.weekdayWednesday,
      t.weekdayThursday,
      t.weekdayFriday,
      t.weekdaySaturday,
      t.weekdaySunday,
    ][(weekday - 1).clamp(0, 6)];

String _dosDigitos(int n) => n.toString().padLeft(2, '0');

/// "14/08/26" para la miniatura del archivo. Va con el año porque el archivo
/// mezcla años: sin él, dos fotos del mismo día de dos veranos distintos se
/// leerían como la misma fecha.
String _fechaCorta(AppLocalizations t, DateTime? d) =>
    d == null ? '' : t.archiveDateShort(_dosDigitos(d.day), _dosDigitos(d.month), _dosDigitos(d.year % 100));

/// "lun 14" para el calendario, donde el mes ya lo dice la pastilla de arriba.
String _diaCorto(AppLocalizations t, DateTime? d) =>
    d == null ? '' : t.archiveDayShort(_diaNombre(t, d.weekday), '${d.day}');

// ── Piezas ────────────────────────────────────────────────────────────────
/// Etiqueta oscura sobre la esquina de una miniatura (la fecha, el contador de
/// "me gusta"). Lleva su propio fondo y no un degradado sobre toda la foto:
/// sobre una foto clara el texto blanco a pelo no se lee.
class _Etiqueta extends StatelessWidget {
  const _Etiqueta(this.texto, {this.icon});

  final String texto;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    if (texto.isEmpty) return const SizedBox.shrink();
    return Align(
      alignment: Alignment.bottomLeft,
      child: Padding(
        padding: const EdgeInsets.all(T.s1 + 2),
        child: DecoratedBox(
          decoration: BoxDecoration(color: T.ink.withValues(alpha: 0.55), borderRadius: T.brFull),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: T.s2, vertical: 3),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (icon != null) ...[
                  Icon(icon, size: 11, color: T.white),
                  const SizedBox(width: 3),
                ],
                Text(
                  texto,
                  style: T.overline.copyWith(color: T.white, letterSpacing: 0),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Pastilla de mes del calendario.
class _ChipMes extends StatelessWidget {
  const _ChipMes({required this.texto, required this.activo, required this.onTap});

  final String texto;
  final bool activo;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: Container(
          height: T.hChipSmall,
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: T.s3),
          decoration: BoxDecoration(
            color: activo ? T.pink : T.gray100,
            borderRadius: T.brFull,
          ),
          child: Text(
            texto,
            style: T.label.copyWith(fontSize: 13, color: activo ? T.white : T.gray700),
          ),
        ),
      );
}

/// Estado vacío de una pestaña: icono, frase y, si hace falta, la explicación
/// de POR QUÉ está vacío — que es lo que evita que parezca una pantalla rota.
class _Vacio extends StatelessWidget {
  const _Vacio({required this.icon, required this.texto, this.nota});

  final IconData icon;
  final String texto;
  final String? nota;

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: T.screenPad,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 34, color: T.gray400),
              const SizedBox(height: T.s3),
              Text(texto, style: T.body, textAlign: TextAlign.center),
              if (nota != null) ...[
                const SizedBox(height: T.s2),
                Text(nota!, style: T.caption, textAlign: TextAlign.center),
              ],
            ],
          ),
        ),
      );
}
