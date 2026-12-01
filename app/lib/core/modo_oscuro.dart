import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'tokens.dart';
import 'widgets.dart';

/// **Cómo se elige la piel: sigue al sistema, y se puede forzar.**
///
/// Las tres opciones eran seguir al sistema y punto, un interruptor en Ajustes
/// y punto, o las dos. Va la tercera, y no por quedar bien con las dos:
///
///  · **Por defecto sigue al sistema** porque el sistema ya sabe la respuesta
///    y la sabe mejor que nosotros: el móvil de mucha gente cambia solo al
///    anochecer, y moodi es una app que se usa justo entonces —sales, miras
///    quién hay cerca—. Arrancar en claro a las once de la noche en un
///    teléfono que ya está en oscuro se lee como que la app está mal hecha, y
///    obliga a ir a Ajustes para arreglar algo que no debería haberse roto.
///
///  · **Y se puede forzar** porque "el sistema" no siempre acierta: hay quien
///    tiene el móvil en automático y quiere moodi siempre oscura, y hay quien
///    lo tiene en oscuro y ve mejor la app en claro. Además, sin la opción no
///    hay forma humana de MIRAR la otra piel — ni la de quien la prueba ni la
///    nuestra para las capturas de QA.
///
/// Tres estados y no un interruptor de dos, que es el error habitual: con un
/// `bool` no existe "sigue al sistema", sólo "encendido" y "apagado", y el
/// primer cambio de modo del teléfono deja al usuario clavado en el que
/// eligió sin saber por qué.
enum ModoMoodi {
  /// El del teléfono. Es el de fábrica.
  sistema('sistema', ThemeMode.system),
  claro('claro', ThemeMode.light),
  oscuro('oscuro', ThemeMode.dark);

  const ModoMoodi(this.clave, this.themeMode);

  /// Lo que se guarda en el aparato. Se guarda la clave y no el índice: así se
  /// puede reordenar la lista sin cambiarle el modo a nadie.
  final String clave;
  final ThemeMode themeMode;

  static ModoMoodi desde(String? v) {
    for (final m in values) {
      if (m.clave == v) return m;
    }
    return sistema;
  }
}

/// **Con qué piel arranca quien no ha elegido nada.**
///
/// Lo correcto es `sistema`, y ahí volverá. Hoy es `claro`, y el motivo es una
/// medida, no una opinión: la auditoría de contraste dice que **19 de las 23
/// pantallas** tienen texto que no se lee en oscuro —en Corazones, el 67,7 % de
/// su texto, con el titular de cada fila a 1,04:1— porque quedan 1.198 colores
/// que no siguen a la piel. Enchufar el oscuro a todo el que tenga el móvil en
/// oscuro es repartir esa app a la mayoría sin que nadie la haya pedido: el
/// dueño la vio así y lo primero que dijo fue «el modo oscuro es horrible».
///
/// La opción **no se quita**: quien lo quiera lo enciende en Ajustes, y
/// «Como el móvil» sigue estando. Lo que cambia es a quién se le da sin
/// preguntar. Cuando la migración de colores termine, esto vuelve a
/// [ModoMoodi.sistema] y se borra esta constante.
const kModoDeFabrica = ModoMoodi.claro;

/// El modo elegido. Por defecto [kModoDeFabrica].
final modoOscuroProvider = NotifierProvider<ModoOscuroNotifier, ModoMoodi>(ModoOscuroNotifier.new);

class ModoOscuroNotifier extends Notifier<ModoMoodi> {
  /// Mismo prefijo `moodi_` que el idioma y la identidad de la cuenta, para
  /// que todo lo nuestro se vea de un vistazo en el almacenamiento.
  static const _clave = 'moodi_modo';

  /// **La puerta de atras para MIRAR la otra piel: `?modo=oscuro`.**
  ///
  /// Mientras el ajuste de Ajustes no este puesto (esa pantalla tiene otro
  /// dueno; la linea exacta esta en el resumen del encargo), no hay forma de
  /// ver el oscuro salvo cambiando el sistema entero del ordenador — y para
  /// una captura de QA de las dos pieles lado a lado eso no sirve.
  ///
  /// Es la misma treta que ya usa el mapa con `?mapa=malva`, y con el mismo
  /// limite: manda sobre lo guardado pero NO se guarda. Se cierra la pestana y
  /// se acabo, asi que no puede dejar a nadie atrapado en una piel que no
  /// eligio.
  ///
  ///   `?modo=oscuro`  ·  `?modo=claro`  ·  `?modo=sistema`
  static ModoMoodi? get _deLaUrl {
    final v = Uri.base.queryParameters['modo'];
    if (v == null || v.isEmpty) return null;
    for (final m in ModoMoodi.values) {
      if (m.clave == v) return m;
    }
    return null;
  }

  @override
  ModoMoodi build() {
    final url = _deLaUrl;
    if (url != null) return url;
    // Igual que el idioma: leer del disco es asíncrono y el árbol no puede
    // esperar. Se arranca siguiendo al sistema —que es lo correcto para quien
    // no ha elegido nada— y si había algo guardado el estado cambia y
    // MaterialApp se reconstruye solo, antes del primer fotograma en la
    // práctica. Ver core/locale.dart, que hace lo mismo.
    unawaited(_cargar());
    return kModoDeFabrica;
  }

  Future<void> _cargar() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      // Si la URL manda, lo guardado no pinta nada en esta carga.
      if (_deLaUrl != null) return;
      final v = prefs.getString(_clave);
      if (v == null || v.isEmpty) return;
      state = ModoMoodi.desde(v);
    } catch (e) {
      // Almacenamiento local caído (navegador en modo privado). Nadie se queda
      // sin app por un color: se sigue con el del teléfono.
      debugPrint('no se pudo leer el modo guardado: $e');
    }
  }

  /// Cambia de piel. El estado se aplica **antes** de guardar: la pantalla
  /// tiene que responder al instante aunque el disco tarde o falle.
  Future<void> establecer(ModoMoodi modo) async {
    state = modo;
    try {
      final prefs = await SharedPreferences.getInstance();
      // Las TRES se guardan, «Como el móvil» incluida. Antes ésa se guardaba
      // borrando la clave, y funcionaba mientras el valor de fábrica era
      // seguir al sistema: sin clave, salía lo mismo que se había elegido.
      // Ahora el valor de fábrica es claro, así que borrarla convertiría
      // «Como el móvil» en «Claro» a la siguiente visita — un ajuste que se
      // deshace solo, que es peor que no tenerlo.
      await prefs.setString(_clave, modo.clave);
    } catch (e) {
      debugPrint('no se pudo guardar el modo: $e');
    }
  }
}

/// **La pieza para Ajustes, ya montada. Enchufarla es UNA línea.**
///
/// `screens/profile.dart` tiene otro dueño y no se entra ahí. Esto es la fila
/// entera —rótulo, valor de la derecha y hoja de las tres opciones—, hecha con
/// los mismos `SettingsRow` / `Overline` / `showMSheet` que la fila de idioma
/// que ya está justo encima, para que no desentone.
///
/// **La línea, al lado de la de idioma** (hoy `profile.dart:1240`, dentro del
/// mismo bloque de Cuenta):
///
/// ```dart
///   const FilaModoOscuro(),
/// ```
///
/// y el import `import '../core/modo_oscuro.dart';`. Nada más: la fila se lee
/// el estado sola y se guarda sola.
///
/// **Lo que falta y NO es mío**: los cinco textos van en castellano a pelo
/// porque los `.arb` son terreno de otro. Las claves que harían falta son
/// `settingsAppearance`, `settingsAppearanceSystem`, `settingsAppearanceLight`,
/// `settingsAppearanceDark` — con la de "sistema" reaprovechable de
/// `settingsLanguageSystem`, que ya existe y dice justo eso. En cuanto estén,
/// se cambian aquí las cuatro cadenas y ya.
class FilaModoOscuro extends ConsumerWidget {
  const FilaModoOscuro({super.key});

  /// Los textos de la fila, en los cinco idiomas de moodi.
  ///
  /// **Por qué no están en los `.arb`**, que es donde deberían estar: los cinco
  /// ficheros de traducción y el `app_localizations.dart` generado los está
  /// tocando otra media docena de agentes ahora mismo, y meter cuatro claves
  /// ahí obliga a regenerar el fichero entero — que es la forma más rápida de
  /// pisarle el trabajo a alguien. El texto vive aquí, con tildes y con los
  /// cinco idiomas puestos, y **pasarlo a los `.arb` es un cambio mecánico**
  /// para quien sea dueño de ellos: claves `settingsAppearance`,
  /// `settingsAppearanceLight`, `settingsAppearanceDark`, y para la tercera
  /// vale la que ya existe, `settingsLanguageSystem`.
  ///
  /// El orden es el del interruptor: claro, oscuro, y el del móvil el último
  /// aunque sea el de fábrica —es el que no hay que elegir—. En la hoja sale
  /// primero, como en la de idioma.
  static const _textos = <String, List<String>>{
    //           aspecto        claro       oscuro      como el móvil
    'es': ['Aspecto', 'Claro', 'Oscuro', 'Como el móvil'],
    'en': ['Appearance', 'Light', 'Dark', 'Match phone'],
    'ca': ['Aspecte', 'Clar', 'Fosc', 'Com el mòbil'],
    'fr': ['Apparence', 'Clair', 'Sombre', 'Comme le téléphone'],
    'it': ['Aspetto', 'Chiaro', 'Scuro', 'Come il telefono'],
  };

  static List<String> _t(BuildContext c) =>
      _textos[Localizations.localeOf(c).languageCode] ?? _textos['es']!;

  /// El rótulo de la fila y de la hoja.
  static String titulo(BuildContext c) => _t(c)[0];

  static String nombre(BuildContext c, ModoMoodi m) => switch (m) {
        ModoMoodi.claro => _t(c)[1],
        ModoMoodi.oscuro => _t(c)[2],
        ModoMoodi.sistema => _t(c)[3],
      };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final modo = ref.watch(modoOscuroProvider);
    return SettingsRow(
      titulo(context),
      trailing: nombre(context, modo),
      onTap: () => elegirModo(context, ref, modo),
    );
  }
}

/// Hoja de las tres opciones. Misma forma que la del idioma.
///
/// El centinela no hace falta aquí —las tres opciones son valores del enum y
/// `pop(null)` sólo pasa al cerrar la hoja—, así que cerrar sin elegir deja el
/// modo como estaba.
Future<void> elegirModo(BuildContext context, WidgetRef ref, ModoMoodi actual) async {
  final elegido = await showMSheet<ModoMoodi>(context, (c) {
    return Padding(
      padding: T.screenPad,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Overline(FilaModoOscuro.titulo(c)),
          for (final m in ModoMoodi.values)
            SettingsRow(
              FilaModoOscuro.nombre(c, m),
              icon: m == actual ? Icons.check : null,
              onTap: () => Navigator.of(c).pop(m),
            ),
          const SizedBox(height: T.s4),
        ],
      ),
    );
  });
  if (elegido == null) return;
  await ref.read(modoOscuroProvider.notifier).establecer(elegido);
}
