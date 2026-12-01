import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/arroba_pospuesta.dart';
import 'core/backend.dart';
import 'core/entorno.dart';
import 'core/i18n.dart';
import 'core/locale.dart';
import 'core/paleta.dart';
import 'core/theme.dart';
import 'core/tokens.dart';
import 'screens/onboarding.dart';
import 'shell.dart';
import 'state.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Los emuladores se configuran ANTES de pintar nada, y si no se pueden
  // configurar la app NO arranca: ver `_configurarEmuladores`.
  //
  // Con un proyecto de VERDAD (`--dart-define=MOODI_PROJECT_ID=…`, ver
  // `core/entorno.dart`) no hay emuladores que configurar: se inicia Firebase
  // con sus datos y punto. Mientras no se pase nada, el proyecto es
  // `demo-moodi` y esto se comporta exactamente igual que siempre.
  try {
    await Firebase.initializeApp(options: Entorno.opciones);
    if (Entorno.emulador) await _configurarEmuladores();
  } catch (e) {
    runApp(_SinEmulador('$e'));
    return;
  }

  // Un enlace que entra solo en la cuenta de demostración. Ver más abajo.
  await _entrarComoDemoSiLoPideLaUrl();

  runApp(const ProviderScope(child: MoodiApp()));
}

/// Correo y contraseña de la cuenta de demostración.
///
/// Están a la vista a propósito: es una cuenta de una base de datos de mentira
/// que se borra y se vuelve a sembrar, y el enlace sólo funciona contra el
/// emulador. Ver `firebase/cuenta-demo.js`.
const _kDemoCorreo = 'demo@moodi.test';
const _kDemoClave = 'demo-moodi-123';

/// **`?entra=demo` en la URL entra solo en la cuenta de demostración.**
///
/// Para poder pasarle a alguien un enlace y que vea la app llena sin dictarle
/// un correo y una contraseña por el camino.
///
/// Los tres cierres, y ninguno es opcional:
///
///   · **sólo contra el emulador** (`Entorno.emulador`, el mismo interruptor
///     que decide si se habla con Firebase de verdad): en una compilación de
///     producción esto no hace nada aunque se ponga el parámetro a mano;
///   · **sólo si no hay sesión**: si ya hay alguien dentro no se toca nada, que
///     un enlace no puede echar a nadie de su cuenta;
///   · **si falla, en silencio**: sin cuenta sembrada se sigue a la bienvenida
///     de siempre, no se cae el arranque.
Future<void> _entrarComoDemoSiLoPideLaUrl() async {
  if (!Entorno.emulador) return;
  if (Uri.base.queryParameters['entra'] != 'demo') return;
  try {
    // `authStateChanges().first` y no `currentUser`: al arrancar, la sesión
    // guardada todavía no se ha leído del disco y `currentUser` sale `null`
    // aunque haya alguien dentro — con eso, el enlace echaría de su cuenta a
    // quien lo abriera.
    final quien = await FirebaseAuth.instance.authStateChanges().first
        .timeout(const Duration(seconds: 8), onTimeout: () => null);
    if (quien != null) return;
    await FirebaseAuth.instance
        .signInWithEmailAndPassword(email: _kDemoCorreo, password: _kDemoClave);
  } catch (e) {
    debugPrint('el enlace de demostración no ha podido entrar: $e');
  }
}

/// Apunta los cuatro SDK al emulador, o lanza.
///
/// **Por qué esto puede tirar la app entera (10-ago-2026).** Con proyecto
/// `demo-` el SDK no valida nada: si el emulador no queda configurado, sigue
/// tan feliz contra `identitytoolkit.googleapis.com`, o sea contra Google, y le
/// manda el idToken con el correo del usuario. Pasó: la mitad de las cargas
/// fallaban al entrar y en esas cargas el dato ya había salido. Un reintento no
/// lo arregla; lo que hay que garantizar es que **no exista** la posibilidad de
/// hablar con producción. De ahí las tres capas, y esta es la última:
///
///   1. el emulador de Auth se conecta dentro del propio plugin web, antes de
///      que Auth toque la red (`app/vendor/firebase_auth_web`, PARCHE moodi);
///   2. ese mismo parche envuelve `fetch` y `XMLHttpRequest` y bloquea de raíz
///      cualquier llamada a los dominios de Firebase de producción;
///   3. aquí: si algo de lo anterior no cuadra, se lanza y en vez de la app se
///      pinta una pantalla que lo dice. Mejor no entrar que filtrar.
Future<void> _configurarEmuladores() async {
  if (Backend.seguro) {
    // Servida por HTTPS: cada emulador por su subdominio con certificado, o el
    // navegador tumba las llamadas en claro. Ver core/backend.dart.
    await FirebaseAuth.instance.useAuthEmulator(Backend.auth, 443);
    FirebaseFirestore.instance.settings = Settings(
      host: Backend.firestore,
      sslEnabled: true,
      persistenceEnabled: false,
    );
    // Las Functions se resuelven llamada a llamada, en Backend.callable.
  } else {
    // En web el emulador vive en la misma máquina que sirve la app; en móvil
    // no hay URL, así que la IP se fija al compilar con --dart-define.
    const fixedHost = String.fromEnvironment('MOODI_HOST');
    final host = fixedHost.isNotEmpty ? fixedHost : (Uri.base.host.isEmpty ? 'localhost' : Uri.base.host);
    await FirebaseAuth.instance.useAuthEmulator(host, 9099);
    FirebaseFirestore.instance.useFirestoreEmulator(host, 8181);
    FirebaseFunctions.instance.useFunctionsEmulator(host, 5001);
  }
}

/// Pantalla de parada: el backend de la demo no está y no se sigue adelante.
///
/// No es un error de red cualquiera, así que no se disimula ni se reintenta en
/// silencio: se dice qué pasa y se ofrece recargar. Va sin `MaterialApp` ni
/// providers porque tiene que poder pintarse aunque no haya arrancado nada.
class _SinEmulador extends StatelessWidget {
  const _SinEmulador(this.detalle);

  final String detalle;

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Container(
        color: T.white,
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(gradient: T.brandGradient, borderRadius: T.brXl),
              alignment: Alignment.center,
              child: Text('m', style: T.display.copyWith(fontSize: 40, color: T.white, height: 1)),
            ),
            const SizedBox(height: T.s5),
            Text(
              'moodi no puede arrancar',
              textAlign: TextAlign.center,
              style: T.title,
            ),
            const SizedBox(height: T.s3),
            Text(
              Entorno.emulador
                  ? 'Esta es una demo contra el emulador de Firebase y no ha podido '
                        'conectarse a él. No seguimos: sin emulador, la app hablaría con '
                        'Firebase de producción y le mandaría tus datos. Vuelve a cargar '
                        'la página en un momento.'
                  : 'No se ha podido conectar con el servidor. Vuelve a cargar la '
                        'página en un momento.',
              textAlign: TextAlign.center,
              style: T.caption,
            ),
            const SizedBox(height: T.s4),
            Text(detalle, textAlign: TextAlign.center, style: T.caption),
          ],
        ),
      ),
    );
  }
}

class MoodiApp extends ConsumerWidget {
  const MoodiApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // `null` = el idioma del teléfono. Solo deja de serlo si el usuario elige
    // uno a mano en Ajustes (se guarda en el aparato: core/locale.dart).
    final locale = ref.watch(localeProvider);
    // ── SIEMPRE EN CLARO (27-ago-2026) ──────────────────────────────────
    //
    // Esto seguía a la piel del teléfono, y el dueño lo cortó: *«quita la
    // opción de modo oscuro»*, *«en el login que no se escoja el color del
    // fondo»*. Las dos frases son la misma cosa — con el móvil en oscuro, la
    // puerta de entrada salía negra y él no había elegido eso.
    //
    // Va `ThemeMode.light` a secas y no `sistema`: mientras la piel siga al
    // teléfono, la mitad de la gente ve una app que nadie ha diseñado. El
    // tema oscuro (`moodiThemeDark`) se queda escrito y sin usar, que el
    // trabajo está hecho y el día que se quiera volver es esta línea.

    return MaterialApp(
      title: 'moodi',
      debugShowCheckedModeBanner: false,
      theme: moodiTheme(),
      darkTheme: moodiThemeDark(),
      themeMode: ThemeMode.light,
      // El raton arrastra en TODA la app, no solo donde alguien se acordo de
      // ponerlo: ver `MoodiScrollBehavior` en core/theme.dart.
      scrollBehavior: const MoodiScrollBehavior(),
      locale: locale,
      // Los idiomas y los delegates salen del código generado por gen-l10n
      // (incluye los de Material/Widgets/Cupertino), así que añadir un idioma
      // es soltar un .arb y nada más. Ver docs/i18n.md.
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      home: const _Gate(),
      builder: (context, child) {
        // El diseño es de 390×844: en pantalla grande se centra en un marco.
        // El marco y el papel salen de la piel activa: con `T.canvas` y
        // `T.white` fijos, en oscuro quedaba un movil oscuro pegado sobre un
        // marco lila y un flash blanco entre pantalla y pantalla.
        final p = context.p;
        return Container(
          color: p.marco,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 430),
              child: Material(color: p.fondo, child: child),
            ),
          ),
        );
      },
    );
  }
}

/// Sesión y perfil deciden dónde entras.
class _Gate extends ConsumerWidget {
  const _Gate();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authStateProvider);

    return auth.when(
      loading: () => const _Splash(),
      error: (e, _) => _Splash(error: '$e'),
      data: (user) {
        if (user == null) return const WelcomeScreen();
        final me = ref.watch(meProvider);
        return me.when(
          loading: () => const _Splash(),
          error: (e, _) => _Splash(error: '$e'),
          data: (profile) {
            if (profile == null || !profile.isComplete) return const CreateProfileScreen();
            // LAS CUENTAS DE ANTES NO TIENEN ARROBA. Se les pide UNA vez, aquí,
            // y no se puede saltar: sin identificador no se puede apuntar a
            // nadie sin ambigüedad, que es justo lo que vino a resolver.
            //
            // No se genera por guion a propósito: ver `ElegirArrobaScreen`.
            // Y no hace falta navegar de vuelta — en cuanto la ficha trae su
            // arroba, este mismo `when` deja pasar.
            if (profile.arroba == null) {
              // …pero CON SALIDA. `null` = todavía se está leyendo del disco si
              // hay un «Más tarde» vigente: mientras no se sepa, no se enseña
              // nada, porque darlo por `false` hace que la puerta asome un
              // instante en cada arranque a quien ya dijo que ahora no.
              final pospuesta = ref.watch(arrobaPospuestaProvider);
              if (pospuesta == null) return const _Splash();
              if (!pospuesta) {
                return ElegirArrobaScreen(nombre: profile.name, uid: profile.uid);
              }
            }
            return const Shell();
          },
        );
      },
    );
  }
}

class _Splash extends StatelessWidget {
  const _Splash({this.error});

  final String? error;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 96,
              height: 96,
              decoration: BoxDecoration(gradient: T.brandGradient, borderRadius: T.brXl),
              alignment: Alignment.center,
              child: Text('m', style: T.display.copyWith(fontSize: 52, color: T.white)),
            ),
            const SizedBox(height: T.s6),
            if (error != null)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 40),
                child: Text(context.t.splashError(error!), textAlign: TextAlign.center, style: T.caption),
              )
            else
              const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.4, color: T.pink)),
          ],
        ),
      ),
    );
  }
}
