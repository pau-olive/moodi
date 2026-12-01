import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Los idiomas que ofrece moodi, con su nombre **en su propio idioma**: en un
/// selector de idioma poner "Francés" a alguien que no sabe castellano no
/// ayuda a nadie.
///
/// El orden es el de la lista de Ajustes. El castellano va primero por ser el
/// idioma de origen; el resto, por tamaño de mercado de la beta.
const idiomasMoodi = <(Locale, String)>[
  (Locale('es'), 'Castellano'),
  (Locale('en'), 'English'),
  (Locale('ca'), 'Català'),
  (Locale('fr'), 'Français'),
  (Locale('it'), 'Italiano'),
];

/// Nombre nativo de un idioma. Si llega uno que no ofrecemos (no debería:
/// `supportedLocales` lo impide) se devuelve el código a secas en vez de
/// reventar.
String nombreIdioma(Locale l) {
  for (final (loc, nombre) in idiomasMoodi) {
    if (loc.languageCode == l.languageCode) return nombre;
  }
  return l.languageCode;
}

/// Idioma elegido a mano. `null` = seguir el del teléfono (es el estado por
/// defecto y el que se le pasa a `MaterialApp.locale`, que con null delega la
/// resolución en `supportedLocales` + el idioma del sistema).
final localeProvider = NotifierProvider<LocaleNotifier, Locale?>(LocaleNotifier.new);

class LocaleNotifier extends Notifier<Locale?> {
  /// Clave de `SharedPreferences`. Mismo prefijo `moodi_` que la identidad de
  /// la cuenta en screens/onboarding.dart, para que todo lo nuestro se vea de
  /// un vistazo en el almacenamiento del aparato.
  static const _clave = 'moodi_idioma';

  @override
  Locale? build() {
    // La lectura del disco es asíncrona y el árbol de widgets no puede
    // esperarla: se arranca con el idioma del teléfono y, si había uno
    // guardado, el estado cambia y MaterialApp se reconstruye solo. En la
    // práctica ocurre antes del primer fotograma pintado.
    unawaited(_cargar());
    return null;
  }

  Future<void> _cargar() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final code = prefs.getString(_clave);
      if (code == null || code.isEmpty) return;
      // Si el idioma guardado ya no se ofrece (se retiró en una versión
      // posterior), se ignora y se vuelve al del teléfono.
      final existe = idiomasMoodi.any((e) => e.$1.languageCode == code);
      if (existe) state = Locale(code);
    } catch (e) {
      // El almacenamiento local puede fallar (web en modo privado). El idioma
      // no es motivo para dejar a nadie fuera: se sigue con el del teléfono.
      debugPrint('no se pudo leer el idioma guardado: $e');
    }
  }

  /// Cambia el idioma. `null` vuelve a seguir el del teléfono.
  ///
  /// El estado se aplica **antes** de guardar: la pantalla tiene que responder
  /// al instante aunque el disco tarde o falle.
  Future<void> establecer(Locale? locale) async {
    state = locale;
    try {
      final prefs = await SharedPreferences.getInstance();
      if (locale == null) {
        await prefs.remove(_clave);
      } else {
        await prefs.setString(_clave, locale.languageCode);
      }
    } catch (e) {
      debugPrint('no se pudo guardar el idioma: $e');
    }
  }
}
