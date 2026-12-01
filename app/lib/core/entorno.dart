import 'package:firebase_core/firebase_core.dart';

/// Contra QUÉ Firebase corre esta compilación: el emulador de la demo o un
/// proyecto de verdad.
///
/// **Por qué existe.** Hoy moodi solo corre contra el emulador (`demo-moodi`) y
/// eso está bien defendido a propósito: `main.dart` enchufa los cuatro SDK al
/// emulador y el parche de `vendor/firebase_auth_web` corta de raíz cualquier
/// llamada a Firebase de producción. Con eso, un proyecto real no podría
/// funcionar ni aunque existiera. Este fichero es el interruptor: **un solo
/// sitio** decide si estamos en la demo, y lo consultan `main.dart` (para no
/// enchufar los emuladores), `core/sesion.dart` (para entrar con la ventana de
/// Google/Apple de verdad en vez de con la credencial de mentira) y el parche
/// de `vendor/firebase_auth_web` (para no instalar el cortafuegos).
///
/// **Cómo se cambia de entorno.** No hay que tocar código: todo entra por
/// `--dart-define` al compilar. Mientras no se pase nada, el valor por defecto
/// es `demo-moodi` y la app se comporta EXACTAMENTE igual que hasta ahora.
///
/// ```
/// flutter build web --release \
///   --dart-define=MOODI_PROJECT_ID=moodi-XXXX \
///   --dart-define=MOODI_API_KEY=AIza… \
///   --dart-define=MOODI_APP_ID=1:123…:web:abc… \
///   --dart-define=MOODI_SENDER_ID=123… \
///   --dart-define=MOODI_AUTH_DOMAIN=moodi-XXXX.firebaseapp.com \
///   --dart-define=MOODI_STORAGE_BUCKET=moodi-XXXX.appspot.com
/// ```
///
/// La regla de "esto es la demo" es que el identificador del proyecto empiece
/// por `demo-`: es la misma convención de Firebase (con un proyecto `demo-` los
/// SDK ni siquiera intentan salir a la red real), así que no hay dos verdades.
///
/// Los pasos que faltan para que un proyecto real funcione están en
/// `docs/login-produccion.md`.
class Entorno {
  const Entorno._();

  static const projectId =
      String.fromEnvironment('MOODI_PROJECT_ID', defaultValue: 'demo-moodi');
  static const _apiKey =
      String.fromEnvironment('MOODI_API_KEY', defaultValue: 'demo-key');
  static const _appId =
      String.fromEnvironment('MOODI_APP_ID', defaultValue: '1:1:web:moodi');
  static const _senderId =
      String.fromEnvironment('MOODI_SENDER_ID', defaultValue: '1');
  static const _authDomain = String.fromEnvironment('MOODI_AUTH_DOMAIN');
  static const _storageBucket = String.fromEnvironment('MOODI_STORAGE_BUCKET');

  /// ¿Esta compilación va contra el emulador?
  ///
  /// ⚠️ La misma regla está repetida en `app/vendor/firebase_auth_web`, por lo
  /// mismo que ya pasa con `origenEmuladorMoodi()`: allí hay que decidirlo
  /// antes de que corra una línea de la app y no se puede importar este
  /// fichero. Si cambia la convención, hay que tocar los dos sitios.
  ///
  /// (Es un getter y no un `const` porque `startsWith` no se puede evaluar en
  /// tiempo de compilación; el valor sale igualmente de un `--dart-define`.)
  static bool get emulador => projectId.startsWith('demo-');

  /// Lo contrario, dicho en positivo porque se lee mejor en los `if`.
  static bool get produccion => !emulador;

  static FirebaseOptions get opciones => FirebaseOptions(
        apiKey: _apiKey,
        appId: _appId,
        messagingSenderId: _senderId,
        projectId: projectId,
        authDomain: _authDomain == '' ? null : _authDomain,
        storageBucket: _storageBucket == '' ? null : _storageBucket,
      );
}
