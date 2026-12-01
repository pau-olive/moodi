// ignore_for_file: require_trailing_commas
// Copyright 2020 The Chromium Authors. All rights reserved.
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:firebase_auth_platform_interface/firebase_auth_platform_interface.dart';
import 'package:firebase_auth_web/src/firebase_auth_web_multi_factor.dart';
import 'package:firebase_auth_web/src/utils/web_utils.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_core_web/firebase_core_web.dart';
import 'package:firebase_core_web/firebase_core_web_interop.dart'
    as core_interop;
// PARCHE moodi: ya no se usa `kDebugMode` (iba con el atajo de sessionStorage
// que se ha quitado), así que sobra el import de foundation.
import 'package:flutter_web_plugins/flutter_web_plugins.dart';
import 'package:web/web.dart' as web;

import 'src/firebase_auth_version.dart';

import 'src/firebase_auth_web_confirmation_result.dart';
import 'src/firebase_auth_web_recaptcha_verifier_factory.dart';
import 'src/firebase_auth_web_user.dart';
import 'src/firebase_auth_web_user_credential.dart';
import 'src/interop/auth.dart' as auth_interop;
import 'src/interop/multi_factor.dart' as multi_factor;

enum StateListener { authStateChange, userStateChange, idTokenChange }

// ═══════════════════════════════════════════════════════════════════════════
// PARCHE moodi · «que sea imposible hablar con Firebase de producción»
//
// EL FALLO QUE SE ARREGLA AQUÍ (10-ago-2026). La mitad de las cargas no dejaban
// iniciar sesión, y lo grave: mandaban a Google un idToken con el correo del
// usuario. Cadena exacta:
//
//   1. `Firebase.initializeApp()` llama a `ensurePluginInitialized` de este
//      paquete, que crea el Auth de JS y espera a `onWaitInitState()`.
//   2. Si había sesión guardada (indexedDB, o sea: cualquier recarga después de
//      entrar una vez), esa espera restaura el usuario y hace un
//      `accounts:lookup` CON EL idToken. Y como el emulador todavía NO está
//      configurado —eso lo hacía `main.dart` DESPUÉS—, esa llamada sale a
//      `https://identitytoolkit.googleapis.com`. Ahí está la fuga.
//   3. Esa primera llamada de red pone `_canInitEmulator = false` en el SDK de
//      JS. A partir de ahí `connectAuthEmulator` lanza `emulator-config-failed`
//      y el `try/catch` de `useAuthEmulator` se lo tragaba: la app se quedaba
//      entera contra producción, sin un solo aviso.
//   4. Google contesta 400 y el SDK borra la sesión guardada, así que la carga
//      siguiente vuelve a estar limpia y funciona. De ahí el «falla una sí y
//      una no» y el «recarga y ya entra».
//
// Se arregla en tres capas, y las tres son a propósito:
//   a) el emulador se conecta AQUÍ, antes de que Auth toque la red (abajo, en
//      `ensurePluginInitialized`);
//   b) si no queda conectado se LANZA, en vez de seguir contra producción;
//   c) cortafuegos: se envuelven `fetch` y `XMLHttpRequest.open` para que
//      ninguna llamada a los dominios de Firebase de producción llegue a salir,
//      pase lo que pase con (a) y (b).
// ═══════════════════════════════════════════════════════════════════════════

/// PARCHE moodi · ¿esta compilación va contra el EMULADOR?
///
/// Repite a propósito la regla de `app/lib/core/entorno.dart`, por lo mismo que
/// `origenEmuladorMoodi()` repite la de `app/lib/core/backend.dart`: aquí hay
/// que decidirlo antes de que corra una sola línea de la app, y desde el
/// paquete no se puede importar nada de ella. Si cambia la convención, hay que
/// tocar los dos sitios.
///
/// Con un proyecto de verdad (`--dart-define=MOODI_PROJECT_ID=moodi-XXXX`) las
/// dos protecciones de más abajo —enchufar el emulador y el cortafuegos— se
/// APAGAN: son justo lo que impediría que la app hablara con Google, que es lo
/// que en producción hay que hacer. Mientras no se pase nada, el proyecto es
/// `demo-moodi` y todo sigue como estaba.
const _proyectoMoodi =
    String.fromEnvironment('MOODI_PROJECT_ID', defaultValue: 'demo-moodi');

bool get contraElEmuladorMoodi => _proyectoMoodi.startsWith('demo-');

/// Origen del emulador de Auth, deducido de la propia página.
///
/// Repite a propósito la regla de `app/lib/core/backend.dart` (`app-moodi.x` ⇒
/// `auth-moodi.x` por el 443 con certificado; por HTTP, el 9099 de siempre).
/// Vive aquí porque aquí es el único sitio donde se puede aplicar A TIEMPO: si
/// dependiera de que la app llame a `useAuthEmulator`, volveríamos al fallo.
/// Si algún día cambian los subdominios, hay que tocar los dos sitios.
String origenEmuladorMoodi() {
  final protocolo = web.window.location.protocol;
  final host = web.window.location.hostname;
  if (protocolo == 'https:') {
    final raiz = host.startsWith('app-') ? host.substring(4) : host;
    return 'https://auth-$raiz:443';
  }
  return 'http://${host.isEmpty ? 'localhost' : host}:9099';
}

/// Dominios de Firebase/Google en producción. Nada de la demo debe tocarlos.
/// (`gstatic.com` no entra: de ahí salen el propio SDK y CanvasKit.)
bool _esFirebaseDeProduccion(String url) {
  final uri = Uri.tryParse(url);
  if (uri == null) return false;
  final host = uri.host.toLowerCase();
  if (host.isEmpty) return false;
  return host.endsWith('googleapis.com') ||
      host.endsWith('cloudfunctions.net') ||
      host.endsWith('firebaseio.com') ||
      host == 'securetoken.google.com';
}

String _urlDePeticion(JSAny? entrada) {
  if (entrada == null) return '';
  if (entrada.isA<JSString>()) return (entrada as JSString).toDart;
  if (entrada.isA<JSObject>()) {
    final u = (entrada as JSObject)['url'];
    if (u != null && u.isA<JSString>()) return (u as JSString).toDart;
  }
  return '';
}

Never _bloqueada(String url) {
  // Se lanza en vez de devolver un error de red silencioso: preferimos que se
  // vea el fallo a que se escape un dato. Es el cinturón de seguridad.
  throw StateError(
    'moodi · cortafuegos: bloqueada una llamada a Firebase de producción '
    '($url). Esta app es una demo contra el emulador y no debe salir a Google. '
    'Si esto salta, el emulador no quedó configurado: mira el PARCHE moodi de '
    'firebase_auth_web.dart.',
  );
}

/// Envuelve `fetch` y `XMLHttpRequest.open` para que las llamadas a producción
/// no lleguen a salir del navegador. Se instala en `registerWith`, o sea antes
/// de `main()`: no hay ventana en la que la app pueda filtrar nada.
void instalarCortafuegosProduccion() {
  if (globalContext.has('__moodiCortafuegos')) return;
  globalContext['__moodiCortafuegos'] = true.toJS;

  // ⚠️ Los parámetros van OPCIONALES a propósito. Una función de Dart llevada a
  // JS exige que la llamen con su número exacto de argumentos: con `fetch(url)`
  // (un solo argumento) una envoltura de dos parámetros obligatorios revienta
  // con `NoSuchMethodError: method not found: 'call'`, y ahí se cae la app
  // entera. Pasó al escribir esto. Con opcionales, JS puede llamar con los que
  // quiera. Y los que no vinieron NO se reenvían: pasar `null` donde JS esperaba
  // `async` convertiría la petición en síncrona.
  final fetchOriginal = globalContext['fetch'] as JSFunction?;
  if (fetchOriginal != null) {
    globalContext['fetch'] = ((JSAny? entrada, [JSAny? init]) {
      final url = _urlDePeticion(entrada);
      if (_esFirebaseDeProduccion(url)) _bloqueada(url);
      return init == null
          ? fetchOriginal.callAsFunction(globalContext, entrada)
          : fetchOriginal.callAsFunction(globalContext, entrada, init);
    }).toJS;
  }

  final prototipo = (globalContext['XMLHttpRequest'] as JSObject?)?['prototype']
      as JSObject?;
  final openOriginal = prototipo?['open'] as JSFunction?;
  if (prototipo != null && openOriginal != null) {
    // `toJSCaptureThis` para conservar el XHR sobre el que se llama.
    prototipo['open'] = ((
      JSObject self,
      JSAny? metodo, [
      JSAny? url,
      JSAny? asincrona,
      JSAny? usuario,
    ]) {
      final destino = (url != null && url.isA<JSString>())
          ? (url as JSString).toDart
          : '';
      if (_esFirebaseDeProduccion(destino)) _bloqueada(destino);
      if (asincrona == null) {
        return openOriginal.callAsFunction(self, metodo, url);
      }
      if (usuario == null) {
        return openOriginal.callAsFunction(self, metodo, url, asincrona);
      }
      return openOriginal.callAsFunction(self, metodo, url, asincrona, usuario);
    }).toJSCaptureThis;
  }
}

/// The web delegate implementation for [FirebaseAuth].
class FirebaseAuthWeb extends FirebaseAuthPlatform {
  static const String _libraryName = 'flutter-fire-auth';

  /// Stub initializer to allow the [registerWith] to create an instance without
  /// registering the web delegates or listeners.
  FirebaseAuthWeb._()
      : _webAuth = null,
        super(appInstance: null);

  Completer<void> _initialized = Completer();

  /// The entry point for the [FirebaseAuthWeb] class.
  FirebaseAuthWeb({required FirebaseApp app}) : super(appInstance: app) {
    // Create a app instance broadcast stream for both delegate listener events
    _createStreamListener(app.name, StateListener.authStateChange);
    _createStreamListener(app.name, StateListener.idTokenChange);
    _createStreamListener(app.name, StateListener.userStateChange);
  }

  /// Called by PluginRegistry to register this plugin for Flutter Web
  static void registerWith(Registrar registrar) {
    // PARCHE moodi (c): antes que nada, y desde luego antes de `main()`.
    // En producción NO se instala: bloquearía el inicio de sesión de verdad.
    if (contraElEmuladorMoodi) instalarCortafuegosProduccion();

    FirebaseCoreWeb.registerLibraryVersion(_libraryName, packageVersion);

    FirebaseCoreWeb.registerService(
      'auth',
      ensurePluginInitialized: (firebaseApp) async {
        final authDelegate = auth_interop.getAuthInstance(firebaseApp);

        // PARCHE moodi (a) — ESTE ORDEN ES EL ARREGLO, no lo muevas.
        //
        // `onWaitInitState()` restaura la sesión guardada, y restaurarla es una
        // llamada de red con el idToken dentro. Si el emulador no está puesto
        // ANTES, esa llamada sale a identitytoolkit.googleapis.com (fuga) y
        // además deja el SDK sin poder configurarse ya nunca
        // (`_canInitEmulator = false` ⇒ `emulator-config-failed`).
        //
        // Se hace aquí, y no en `main.dart`, porque aquí es el primer punto en
        // el que existe el Auth de JS y todavía no ha tocado la red. Lo que
        // `main.dart` llama después es el mismo origen: el SDK lo da por bueno.
        //
        // Se quitó de paso el atajo de `sessionStorage` que traía el paquete
        // (sólo para localhost en modo depuración): aquí el emulador se pone
        // siempre, así que no hay nada que recordar de una carga a otra.
        //
        // Con un proyecto de verdad no hay emulador que poner: se deja al
        // paquete hacer lo suyo, que es exactamente lo de arriba sin el rodeo.
        if (contraElEmuladorMoodi) {
          final origen = origenEmuladorMoodi();
          authDelegate.useAuthEmulator(origen);

          // PARCHE moodi (b): sin esto, un fallo al conectar deja la app entera
          // contra producción sin decir ni pío. Preferimos no arrancar.
          if (!authDelegate.emuladorConectado) {
            throw StateError(
              'moodi: el emulador de Auth NO quedó configurado ($origen). '
              'No se sigue: la app hablaría con Firebase de producción.',
            );
          }
        }

        await authDelegate.onWaitInitState();
      },
    );
    FirebaseAuthPlatform.instance = FirebaseAuthWeb.instance;
    PhoneMultiFactorGeneratorPlatform.instance = PhoneMultiFactorGeneratorWeb();
    TotpMultiFactorGeneratorPlatform.instance = TotpMultiFactorGeneratorWeb();
    RecaptchaVerifierFactoryPlatform.instance =
        RecaptchaVerifierFactoryWeb.instance;
  }

  static Map<String, StreamController<UserPlatform?>>
      _authStateChangesListeners = <String, StreamController<UserPlatform?>>{};

  static Map<String, StreamController<UserPlatform?>> _idTokenChangesListeners =
      <String, StreamController<UserPlatform?>>{};

  static Map<String, StreamController<UserPlatform?>> _userChangesListeners =
      <String, StreamController<UserPlatform?>>{};

  /// Initializes a stub instance to allow the class to be registered.
  static FirebaseAuthWeb get instance {
    return FirebaseAuthWeb._();
  }

  bool _cancelUserStream = false;
  bool _cancelIdTokenStream = false;

  void _createStreamListener(String appName, StateListener stateListener) {
    switch (stateListener) {
      case StateListener.authStateChange:
        _authStateChangesListeners[appName] =
            StreamController<UserPlatform?>.broadcast(
          onCancel: () {
            _authStateChangesListeners[appName]!.close();
            _authStateChangesListeners.remove(appName);
            delegate.authStateController?.close();
          },
        );
        delegate.onAuthStateChanged.map((auth_interop.User? webUser) {
          if (!_initialized.isCompleted) {
            _initialized.complete();
          }

          if (webUser == null) {
            return null;
          } else {
            return UserWeb(
              this,
              MultiFactorWeb(this, multi_factor.multiFactor(webUser)),
              webUser,
              _webAuth,
            );
          }
        }).listen((UserWeb? webUser) {
          _authStateChangesListeners[app.name]?.add(webUser);
        });
        break;
      case StateListener.idTokenChange:
        _cancelIdTokenStream = false;
        _idTokenChangesListeners[appName] =
            StreamController<UserPlatform?>.broadcast(
          onCancel: () {
            if (_userChangesListeners[appName] == null) {
              // We cannot remove if there is a userChanges listener as we use this stream for it
              _idTokenChangesListeners[appName]!.close();
              _idTokenChangesListeners.remove(appName);
              delegate.idTokenController?.close();
            } else {
              // We need to do this because if idTokenListener and userChanges are being listened to
              // We need to cancel both at the same time otherwise neither will be closed & removed
              _cancelIdTokenStream = true;
            }

            if (_cancelUserStream) {
              _userChangesListeners[appName]!.close();
              _userChangesListeners.remove(appName);
            }
          },
        );

        // Also triggers `userChanged` events
        delegate.onIdTokenChanged.map((auth_interop.User? webUser) {
          if (webUser == null) {
            return null;
          } else {
            return UserWeb(
              this,
              MultiFactorWeb(this, multi_factor.multiFactor(webUser)),
              webUser,
              _webAuth,
            );
          }
        }).listen((UserWeb? webUser) {
          _idTokenChangesListeners[app.name]?.add(webUser);
          _userChangesListeners[app.name]?.add(webUser);
        });
        break;
      case StateListener.userStateChange:
        _cancelUserStream = false;
        _userChangesListeners[appName] =
            StreamController<UserPlatform?>.broadcast(
          onCancel: () {
            if (_idTokenChangesListeners[appName] == null) {
              _userChangesListeners[appName]!.close();
              _userChangesListeners.remove(appName);
              // There is no delegate for userChanges as we use idTokenChanges
            } else {
              _cancelUserStream = true;
            }

            if (_cancelIdTokenStream) {
              // We need to do this because if idTokenListener and userChanges are being listened to
              // We need to cancel both at the same time otherwise neither will be closed & removed
              _idTokenChangesListeners[appName]!.close();
              _idTokenChangesListeners.remove(appName);
              delegate.idTokenController?.close();
            }
          },
        );
        break;
    }
  }

  /// instance of Auth from the web plugin
  auth_interop.Auth? _webAuth;

  auth_interop.Auth get delegate {
    _webAuth = auth_interop.getAuthInstance(core_interop.app(app.name));
    return _webAuth!;
  }

  @override
  FirebaseAuthPlatform delegateFor({required FirebaseApp app}) {
    return FirebaseAuthWeb(app: app);
  }

  @override
  FirebaseAuthWeb setInitialValues({
    InternalUserDetails? currentUser,
    String? languageCode,
  }) {
    // Values are already set on web
    return this;
  }

  @override
  UserPlatform? get currentUser {
    auth_interop.User? webCurrentUser = delegate.currentUser;

    if (webCurrentUser == null) {
      return null;
    }

    return UserWeb(
      this,
      MultiFactorWeb(this, multi_factor.multiFactor(delegate.currentUser!)),
      delegate.currentUser!,
      _webAuth,
    );
  }

  @override
  String? get tenantId {
    return delegate.tenantId;
  }

  @override
  set tenantId(String? tenantId) {
    delegate.tenantId = tenantId;
  }

  @override
  void sendAuthChangesEvent(String appName, UserPlatform? userPlatform) {
    assert(_userChangesListeners[appName] != null);

    _userChangesListeners[appName]!.add(userPlatform);
  }

  @override
  Future<void> applyActionCode(String code) async {
    await guardAuthExceptions(
      () => delegate.applyActionCode(code),
    );
  }

  @override
  Future<ActionCodeInfo> checkActionCode(String code) async {
    final actionCode = await guardAuthExceptions(
      () => delegate.checkActionCode(code),
    );

    return convertWebActionCodeInfo(actionCode)!;
  }

  @override
  Future<void> confirmPasswordReset(String code, String newPassword) async {
    return guardAuthExceptions(
      () => delegate.confirmPasswordReset(code, newPassword),
    );
  }

  @override
  Future<UserCredentialPlatform> createUserWithEmailAndPassword(
      String email, String password) async {
    final userCredential = await guardAuthExceptions(
      () => delegate.createUserWithEmailAndPassword(email, password),
    );

    return UserCredentialWeb(
      this,
      userCredential,
      _webAuth,
    );
  }

  @override
  Future<List<String>> fetchSignInMethodsForEmail(String email) async {
    return guardAuthExceptions(
      () => delegate.fetchSignInMethodsForEmail(email),
    );
  }

  @override
  Future<UserCredentialPlatform> getRedirectResult() async {
    final userCredential =
        await guardAuthExceptions(delegate.getRedirectResult);

    return UserCredentialWeb(
      this,
      userCredential,
      _webAuth,
    );
  }

  @override
  Stream<UserPlatform?> authStateChanges() async* {
    await _initialized.future;
    yield currentUser;
    if (_authStateChangesListeners[app.name] == null) {
      _createStreamListener(app.name, StateListener.authStateChange);
    }
    yield* _authStateChangesListeners[app.name]!.stream;
  }

  @override
  Stream<UserPlatform?> idTokenChanges() async* {
    await _initialized.future;
    yield currentUser;
    if (_idTokenChangesListeners[app.name] == null) {
      _createStreamListener(app.name, StateListener.idTokenChange);
    }
    yield* _idTokenChangesListeners[app.name]!.stream;
  }

  @override
  Stream<UserPlatform?> userChanges() async* {
    await _initialized.future;
    yield currentUser;
    if (_userChangesListeners[app.name] == null) {
      _createStreamListener(app.name, StateListener.userStateChange);
    }
    yield* _userChangesListeners[app.name]!.stream;
  }

  @override
  Future<void> sendPasswordResetEmail(
    String email, [
    ActionCodeSettings? actionCodeSettings,
  ]) async {
    return guardAuthExceptions(
      () => delegate.sendPasswordResetEmail(
        email,
        convertPlatformActionCodeSettings(
          actionCodeSettings,
        ),
      ),
    );
  }

  @override
  Future<void> sendSignInLinkToEmail(
    String email, [
    ActionCodeSettings? actionCodeSettings,
  ]) async {
    return guardAuthExceptions(
      () => delegate.sendSignInLinkToEmail(
        email,
        convertPlatformActionCodeSettings(
          actionCodeSettings,
        ),
      ),
    );
  }

  @override
  String get languageCode {
    return delegate.languageCode ?? 'en';
  }

  @override
  Future<void> setLanguageCode(String? languageCode) async {
    if (languageCode == null) {
      delegate.useDeviceLanguage();
    } else {
      delegate.languageCode = languageCode;
    }
  }

  @override
  Future<void> setSettings({
    bool? appVerificationDisabledForTesting,
    String? userAccessGroup,
    String? phoneNumber,
    String? smsCode,
    bool? forceRecaptchaFlow,
  }) async {
    delegate.settings.appVerificationDisabledForTesting =
        appVerificationDisabledForTesting?.toJS;
  }

  @override
  Future<void> setPersistence(Persistence persistence) async {
    return guardAuthExceptions(
      () => delegate.setPersistence(
        persistence,
      ),
    );
  }

  @override
  Future<UserCredentialPlatform> signInAnonymously() async {
    final userCredential = await guardAuthExceptions(
      delegate.signInAnonymously,
      auth: _webAuth,
    );

    return UserCredentialWeb(
      this,
      userCredential,
      _webAuth,
    );
  }

  @override
  Future<UserCredentialPlatform> signInWithCredential(
    AuthCredential credential,
  ) async {
    final authCredential = await guardAuthExceptions(
      () =>
          delegate.signInWithCredential(convertPlatformCredential(credential)!),
      auth: _webAuth,
    );

    return UserCredentialWeb(
      this,
      authCredential,
      _webAuth,
    );
  }

  @override
  Future<UserCredentialPlatform> signInWithCustomToken(String token) async {
    final userCredential = await guardAuthExceptions(
      () => delegate.signInWithCustomToken(token),
      auth: _webAuth,
    );

    return UserCredentialWeb(
      this,
      userCredential,
      _webAuth,
    );
  }

  @override
  Future<UserCredentialPlatform> signInWithEmailAndPassword(
      String email, String password) async {
    final userCredential = await guardAuthExceptions(
      () => delegate.signInWithEmailAndPassword(email, password),
      auth: _webAuth,
    );

    return UserCredentialWeb(
      this,
      userCredential,
      _webAuth,
    );
  }

  @override
  Future<UserCredentialPlatform> signInWithEmailLink(
      String email, String emailLink) async {
    final userCredential = await guardAuthExceptions(
      () => delegate.signInWithEmailLink(email, emailLink),
      auth: _webAuth,
    );

    return UserCredentialWeb(
      this,
      userCredential,
      _webAuth,
    );
  }

  @override
  Future<ConfirmationResultPlatform> signInWithPhoneNumber(
    String phoneNumber,
    RecaptchaVerifierFactoryPlatform applicationVerifier,
  ) async {
    // Do not inline - type is not inferred & error is thrown.
    auth_interop.RecaptchaVerifier verifier = applicationVerifier.delegate;

    final confirmationResult = await guardAuthExceptions(
      () => delegate.signInWithPhoneNumber(
        phoneNumber,
        verifier,
      ),
    );
    return ConfirmationResultWeb(
      this,
      confirmationResult,
      _webAuth,
    );
  }

  @override
  Future<UserCredentialPlatform> signInWithPopup(AuthProvider provider) async {
    final userCredential = await guardAuthExceptions(
      () => delegate.signInWithPopup(
        convertPlatformAuthProvider(provider),
      ),
      auth: _webAuth,
    );

    return UserCredentialWeb(
      this,
      userCredential,
      _webAuth,
    );
  }

  @override
  Future<void> signInWithRedirect(AuthProvider provider) async {
    return guardAuthExceptions(
      () => delegate.signInWithRedirect(
        convertPlatformAuthProvider(provider),
      ),
      auth: _webAuth,
    );
  }

  @override
  Future<void> signOut() async {
    return guardAuthExceptions(delegate.signOut);
  }

  @override
  Future<void> useAuthEmulator(String host, int port) async {
    // The generic platform interface is with host and port split to
    // centralize logic between android/ios native, but web takes the
    // origin as a single string
    // PARCHE moodi: el paquete fija `http://` a fuego. Servida la app por
    // HTTPS, el navegador bloquea esa llamada en claro (mixed content) y no
    // se puede ni iniciar sesion. Seguimos el esquema de la pagina: delante
    // del emulador hay un Caddy con certificado de verdad.
    final String esquema =
        web.window.location.protocol == 'https:' ? 'https' : 'http';
    final String origin = '$esquema://$host:$port';

    // PARCHE moodi (b) · aquí había DOS formas de no configurar nada y callar,
    // y las dos se han quitado porque son justo lo que escondía la fuga:
    //
    //  · un atajo que volvía sin hacer nada si el origen coincidía con el
    //    guardado en `sessionStorage`. Ese apunte lo escribía este mismo método
    //    y nadie garantizaba que el SDK siguiera configurado: bastaba un
    //    `connectAuthEmulator` fallido para que el apunte mintiera;
    //  · un `catch` que se tragaba `auth/emulator-config-failed`, que es
    //    exactamente el error que da el SDK cuando ya ha llamado a producción
    //    y no se le puede redirigir al emulador.
    //
    // Ahora, si no se puede configurar, se lanza. A estas alturas el emulador
    // ya debería estar puesto desde `ensurePluginInitialized` (parche (a)) y el
    // SDK acepta el mismo origen sin rechistar, así que esta llamada es una
    // segunda comprobación: si falla, es que algo va MAL de verdad.
    try {
      delegate.useAuthEmulator(origin);
    } catch (e) {
      throw StateError(
        'moodi: no se pudo apuntar Auth al emulador ($origin): $e. '
        'No se sigue: la app hablaría con Firebase de producción.',
      );
    }

    if (!delegate.emuladorConectado) {
      throw StateError(
        'moodi: Auth sigue sin emulador después de configurarlo ($origin). '
        'No se sigue: la app hablaría con Firebase de producción.',
      );
    }
  }

  @override
  Future<String> verifyPasswordResetCode(String code) async {
    return guardAuthExceptions(
      () => delegate.verifyPasswordResetCode(code),
    );
  }

  @override
  Future<void> verifyPhoneNumber({
    String? phoneNumber,
    PhoneMultiFactorInfo? multiFactorInfo,
    required PhoneVerificationCompleted verificationCompleted,
    required PhoneVerificationFailed verificationFailed,
    required PhoneCodeSent codeSent,
    required PhoneCodeAutoRetrievalTimeout codeAutoRetrievalTimeout,
    String? autoRetrievedSmsCodeForTesting,
    Duration timeout = const Duration(seconds: 30),
    int? forceResendingToken,
    MultiFactorSession? multiFactorSession,
  }) async {
    try {
      Map<String, dynamic>? data;
      if (multiFactorSession != null) {
        final _webMultiFactorSession =
            multiFactorSession as MultiFactorSessionWeb;
        if (multiFactorInfo != null) {
          data = {
            'multiFactorUid': multiFactorInfo.uid,
            'session': _webMultiFactorSession.webSession.jsObject,
          };
        } else {
          data = {
            'phoneNumber': phoneNumber,
            'session': _webMultiFactorSession.webSession.jsObject,
          };
        }
      }

      final phoneOptions = (data ?? phoneNumber)!;

      final provider = auth_interop.PhoneAuthProvider(_webAuth);
      final verifier = RecaptchaVerifierFactoryWeb(
        auth: this,
      ).delegate;

      /// We add the passthrough method for LegacyJsObject
      final verificationId =
          await provider.verifyPhoneNumber(phoneOptions.jsify(), verifier);

      codeSent(verificationId, null);
    } catch (e) {
      verificationFailed(getFirebaseAuthException(e));
    }
  }

  @override
  Future<void> revokeTokenWithAuthorizationCode(
      String authorizationCode) async {
    throw UnimplementedError(
      'revokeTokenWithAuthorizationCode() is only available on apple platforms.',
    );
  }

  @override
  Future<void> initializeRecaptchaConfig() async {
    await guardAuthExceptions(
      () => delegate.initializeRecaptchaConfig(),
    );
  }
}

String getOriginName(String appName) {
  return '$appName-firebaseEmulatorOrigin';
}
