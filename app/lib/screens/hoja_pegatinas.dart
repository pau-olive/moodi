import 'package:flutter/material.dart';

import '../core/i18n.dart';
import '../core/pegatinas.dart';
import '../core/tokens.dart';
import '../core/widgets.dart';

/// La hoja de pegatinas del editor de historia.
///
/// **Por qué está en su propio fichero.** Vivía dentro de `editor_historia.dart`
/// como un método de treinta líneas, y con dieciocho pegatinas eso sobraba: una
/// rejilla y ya. Al pasar a 347 la hoja deja de ser una rejilla y se convierte
/// en una pantalla con estado propio —categoría elegida, texto buscado, foco
/// del campo—, y meter todo eso en el editor lo hace ilegible y multiplica las
/// colisiones con quien esté tocando el editor por otra cosa.
///
/// **Por qué categorías y buscador.** 347 en una rejilla plana se navegan
/// exactamente igual de mal que 18: hay que desplazarse a ciegas. La tira de
/// arriba corta el catálogo en doce trozos que se cambian de un toque, y el
/// buscador es para quien ya sabe lo que quiere ("perro") y no piensa
/// adivinar en qué pestaña lo han puesto.
///
/// **El peso.** No se precarga nada. `Image.asset` en web es una petición al
/// PNG suelto y `GridView.builder` sólo construye lo visible, así que abrir la
/// hoja baja la veintena de casillas que se ven, no las 347. Ver la nota en
/// `PegatinaView`.
Future<String?> showHojaPegatinas(BuildContext context) {
  return showMSheet<String>(context, (c) => const _HojaPegatinas());
}

/// Textos de la hoja, **provisionales**, en los cinco idiomas de la app.
///
/// Van aquí y no en los `.arb` porque los ficheros de idiomas los lleva otro
/// agente y pisarlos rompería su trabajo. Cuando existan las claves
/// (`storyStickerSearch`, `storyStickerNoResults` y las `storyStickerCat*` que
/// están en `pegatinas_catalogo.dart`) esto se sustituye por `context.t...` y
/// este mapa desaparece.
const _textos = <String, Map<String, String>>{
  'buscar': {
    'es': 'Buscar pegatina',
    'en': 'Search stickers',
    'fr': 'Chercher un sticker',
    'it': 'Cerca uno sticker',
    'ca': 'Cerca un adhesiu',
  },
  'sinResultados': {
    'es': 'Nada con ese nombre',
    'en': 'Nothing by that name',
    'fr': 'Rien à ce nom',
    'it': 'Niente con quel nome',
    'ca': 'Res amb aquest nom',
  },
};

String _txt(BuildContext c, String clave) {
  final idioma = Localizations.localeOf(c).languageCode;
  final m = _textos[clave]!;
  return m[idioma] ?? m['es']!;
}

class _HojaPegatinas extends StatefulWidget {
  const _HojaPegatinas();

  @override
  State<_HojaPegatinas> createState() => _HojaPegatinasState();
}

class _HojaPegatinasState extends State<_HojaPegatinas> {
  final _buscador = TextEditingController();

  /// Una llave por pastilla, para poder traer a la vista la que se elige.
  final _llaves = {for (final c in kCategoriasPegatinas) c.clave: GlobalKey()};

  String _categoria = kCategoriasPegatinas.first.clave;
  String _consulta = '';

  @override
  void dispose() {
    _buscador.dispose();
    super.dispose();
  }

  /// Elige categoría y **trae la pastilla al centro de la tira**.
  ///
  /// Sin esto, elegir una que estaba medio fuera la deja medio fuera: se
  /// enciende de rosa donde no se ve, y la hoja parece no haber hecho caso.
  ///
  /// Elegir categoría **borra lo buscado**: son dos formas de decir lo mismo y
  /// dejar el texto puesto haría que la rejilla siguiera enseñando la
  /// búsqueda con una pastilla encendida detrás, que no es lo que se ha
  /// pedido.
  void _elegir(String clave) {
    _buscador.clear();
    setState(() {
      _categoria = clave;
      _consulta = '';
    });
    final ctx = _llaves[clave]?.currentContext;
    if (ctx != null) {
      Scrollable.ensureVisible(ctx, alignment: 0.5, duration: T.mBase, curve: Curves.easeOut);
    }
  }

  @override
  Widget build(BuildContext context) {
    final idioma = Localizations.localeOf(context).languageCode;
    final buscando = _consulta.trim().isNotEmpty;
    final lista = buscando ? buscarPegatinas(_consulta) : pegatinasDe(_categoria);
    // Con el teclado abierto la hoja se queda en nada si se pide un alto fijo:
    // se descuenta lo que ocupa el teclado antes de repartir.
    final alto = MediaQuery.sizeOf(context).height;
    final teclado = MediaQuery.viewInsetsOf(context).bottom;

    return Padding(
      // El teclado empuja la hoja hacia arriba en vez de taparla.
      padding: EdgeInsets.only(bottom: teclado),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: T.screenPad,
            child: Text(
              context.t.storyEditorSticker,
              style: T.title.copyWith(fontWeight: FontWeight.w700),
            ),
          ),
          const SizedBox(height: T.s3),
          Padding(
            padding: T.screenPad,
            child: SizedBox(
              height: T.hInput,
              child: TextField(
                controller: _buscador,
                onChanged: (v) => setState(() => _consulta = v),
                textInputAction: TextInputAction.search,
                style: T.body,
                decoration: InputDecoration(
                  hintText: _txt(context, 'buscar'),
                  hintStyle: T.body.copyWith(color: T.gray400),
                  prefixIcon: const Icon(Icons.search_rounded, size: 20, color: T.gray500),
                  suffixIcon: buscando
                      ? Semantics(
                          button: true,
                          label: context.t.commonClose,
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () {
                              _buscador.clear();
                              setState(() => _consulta = '');
                            },
                            child: const Icon(Icons.close_rounded, size: 20, color: T.gray500),
                          ),
                        )
                      : null,
                  filled: true,
                  fillColor: T.gray100,
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(vertical: 14),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(T.rSm),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: T.s3),
          // La tira de categorías. Se cambia de un toque, no con un menú: un
          // desplegable esconde justo lo que hay que enseñar, que es que la
          // hoja tiene doce sitios donde mirar.
          //
          // **Se arrastra con el ratón** porque el `dragDevices` del ratón lo
          // declara `MoodiScrollBehavior` (core/theme.dart) una sola vez en el
          // `MaterialApp`, y la hoja cuelga del mismo `Navigator`. Sin eso, en
          // escritorio la tira sólo se movería con la rueda.
          //
          // Mientras se busca **no se apaga ninguna**: los resultados salen de
          // todo el catálogo y encender una sería mentira. Pero la tira sigue
          // ahí, y a propósito: quitarla del árbol mientras se busca la
          // rehacía al borrar el texto, y volvía al principio dejando la
          // categoría elegida fuera de la vista (visto en QA 21-ago-2026).
          SizedBox(
              height: T.hChipSmall + T.s2,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: T.screenPad,
                itemCount: kCategoriasPegatinas.length,
                separatorBuilder: (_, _) => const SizedBox(width: T.s2),
                itemBuilder: (_, i) {
                  final cat = kCategoriasPegatinas[i];
                  final activa = !buscando && cat.clave == _categoria;
                  return Semantics(
                    button: true,
                    selected: activa,
                    label: cat.etiqueta(idioma),
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => _elegir(cat.clave),
                      child: AnimatedContainer(
                        key: _llaves[cat.clave],
                        duration: T.mFast,
                        height: T.hChipSmall,
                        padding: const EdgeInsets.symmetric(horizontal: T.s3),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: activa ? T.pink : T.gray100,
                          borderRadius: T.brFull,
                        ),
                        child: Text(
                          cat.etiqueta(idioma),
                          style: T.label.copyWith(
                            fontSize: 14,
                            color: activa ? T.white : T.gray700,
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          const SizedBox(height: T.s2),
          SizedBox(
            // Con el teclado fuera la hoja se queda con menos sitio: la rejilla
            // cede antes que el buscador, que es lo que se está usando.
            height: (alto - teclado) * (teclado > 0 ? 0.30 : 0.42),
            child: lista.isEmpty
                ? Center(
                    child: Text(_txt(context, 'sinResultados'), style: T.caption),
                  )
                : GridView.builder(
                    padding: T.screenPad,
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 5,
                      mainAxisSpacing: 6,
                      crossAxisSpacing: 6,
                    ),
                    itemCount: lista.length,
                    itemBuilder: (_, i) {
                      final p = lista[i];
                      return Semantics(
                        button: true,
                        label: p.nombre,
                        child: GestureDetector(
                          onTap: () => Navigator.of(context).pop(p.nombre),
                          behavior: HitTestBehavior.opaque,
                          // En la hoja se mueven: es lo que enseña cuáles
                          // tienen meneo antes de ponerlas.
                          child: Padding(
                            padding: const EdgeInsets.all(4),
                            child: PegatinaView(nombre: p.nombre, lado: 52),
                          ),
                        ),
                      );
                    },
                  ),
          ),
          const SizedBox(height: T.s3),
        ],
      ),
    );
  }
}
