/// Entrar en moodi con Google, con Apple o con correo y contraseña.
///
/// **Los dos caminos, y por qué hay dos.** Contra el emulador no existe ninguna
/// ventana de Google: se le pasa a Auth una credencial de mentira con los
/// datos del "proveedor" dentro, que es como el emulador espera que se haga. Con
/// un proyecto de verdad eso no vale, y hay que abrir la ventana del proveedor
/// (`signInWithPopup` en web, `signInWithProvider` en móvil).
///
/// El camino se decide **en marcha**, mirando `Entorno.emulador`, igual que
/// `core/backend.dart` decide dónde vive cada emulador mirando el esquema de la
/// URL. Sin `--dart-define` de por medio, `Entorno.emulador` es cierto y la app
/// se comporta exactamente como antes: el botón de Google entra directo, que es
/// de lo que dependen las pruebas.
///
/// **Sin paquetes nuevos a propósito.** Se usa el flujo de proveedor del propio
/// `firebase_auth` y no `google_sign_in` / `sign_in_with_apple`: sirve para web
/// y para móvil con el mismo código, no añade dependencias y, sobre todo, no
/// toca `pubspec.yaml`. Si algún día se quiere la hoja nativa de Google en
/// Android (la de "elige una cuenta" del sistema, sin navegador), ese es el
/// momento de añadir `google_sign_in`: el resto de la app no se entera porque
/// todo pasa por aquí.
///
/// Lo que falta para que el camino de producción funcione de verdad está en
/// `docs/login-produccion.md`.
library;

import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'backend.dart';

import 'entorno.dart';

const proveedorGoogle = 'google';
const proveedorApple = 'apple';

/// El tercero, y el único que no depende de nadie de fuera.
const proveedorCorreo = 'correo';

/// Nombre que dio el proveedor la primera vez. Ver `_recordarNombre`.
const _kNombreProveedor = 'moodi_nombre_proveedor';

/// Entra con el proveedor pedido. Lanza si no se puede (lo recoge la pantalla).
Future<void> entrarConProveedor(String proveedor) =>
    Entorno.emulador ? _entrarEnEmulador(proveedor) : _entrarDeVerdad(proveedor);

// ── Correo y contraseña ────────────────────────────────────────────────────
//
// **Por qué existe, además de Google y Apple** (26-ago-2026, por encargo del
// dueño: *«que pregunte correo y contraseña»*).
//
// Los dos proveedores de arriba dependen de que alguien de fuera te deje
// entrar: en el emulador es una credencial de mentira, y en producción hace
// falta el proyecto de Firebase configurado, las huellas SHA registradas y, en
// iOS, el URL scheme. Hasta que eso esté, **por Google no entra nadie que no
// sea nosotros**.
//
// El correo y la contraseña no necesitan nada de eso: los gestiona el propio
// Firebase Auth. Es el mismo código contra el emulador y contra el proyecto de
// verdad, sin ventanas, sin paquetes nuevos y sin nada que registrar. Lo único
// que hay que acordarse de hacer en producción es **activar el proveedor
// "Correo electrónico/contraseña"** en la consola: viene apagado de fábrica.
//
// Y en iOS resuelve de paso la norma 4.8 de Apple a medias: exige una opción
// que no comparta datos con terceros junto a los inicios de sesión sociales.
// Esto lo es. (Lo que Apple pide expresamente es «Iniciar sesión con Apple»,
// que ya está; esto suma.)

/// Entra con una cuenta que ya existe.
Future<void> entrarConCorreo(String correo, String clave) async {
  await FirebaseAuth.instance
      .signInWithEmailAndPassword(email: correo.trim(), password: clave);
}

/// Crea la cuenta y entra. El nombre se pide después, en el alta de siempre.
///
/// **Y le manda el correo de confirmación al momento.** Va aquí y no en la
/// pantalla porque el alta tiene tres puertas (la de correo, y el día de mañana
/// cualquier otra que cree cuentas) y el correo tiene que salir en todas: si se
/// deja en la pantalla, la siguiente que se escriba se olvidará de mandarlo.
///
/// Se hace `await` a propósito —el envío tarda un par de segundos y la pantalla
/// ya está enseñando la rueda—, pero **si falla no se rompe el alta**: quedarse
/// sin cuenta porque el buzón no contestó sería peor que quedarse sin confirmar,
/// que se arregla con el botón de «Reenviar».
Future<void> registrarConCorreo(String correo, String clave) async {
  await FirebaseAuth.instance
      .createUserWithEmailAndPassword(email: correo.trim(), password: clave);
  try {
    await mandaVerificacionDeCorreo(correo);
  } catch (e) {
    debugPrint('verificar: no se pudo mandar el correo del alta ($e)');
  }
}

/// **Mandar el correo para confirmar la dirección.**
///
/// El mismo camino que `olvideLaContrasena`, y por el mismo motivo: nuestro
/// servidor le pide a Firebase el ENLACE y compone el correo él, desde
/// `support@bemoodi.com`. Ver `panel/recuperar.py` (no incluido en este repositorio). Si se dejara en manos de
/// Firebase saldría de `noreply@<proyecto>.firebaseapp.com`, que es justo lo
/// que el dueño cortó.
///
/// **Tampoco dice nunca si la cuenta existe**: el servidor contesta lo mismo
/// haya cuenta o no, y quien llama a esto enseña el mismo aviso siempre.
///
/// Si el servidor no contesta se cae a `sendEmailVerification`, que sólo puede
/// pedirlo la sesión abierta (por eso mira `currentUser`): más vale un correo
/// con el remitente feo que una cuenta que no se pueda confirmar.
Future<void> mandaVerificacionDeCorreo(String correo) async {
  final url = Uri.parse('${Backend.raizApp}/api/verificar');
  try {
    final r = await http
        .post(url,
            headers: const {'Content-Type': 'application/json'},
            body: jsonEncode({'correo': correo.trim(), 'demo': Entorno.emulador}))
        .timeout(const Duration(seconds: 20));
    if (r.statusCode == 200) return;
    debugPrint('verificar: el servidor contestó ${r.statusCode}');
  } catch (e) {
    debugPrint('verificar: no se pudo hablar con el servidor ($e)');
  }

  try {
    await FirebaseAuth.instance.currentUser?.sendEmailVerification();
  } on FirebaseAuthException catch (e) {
    // Pedirlo demasiadas veces no es un error para quien lo pide: ya tiene uno.
    if (e.code == 'too-many-requests') return;
    rethrow;
  }
}

/// ¿Esta sesión entró con correo y contraseña y aún no lo ha confirmado?
///
/// Es lo que enciende el aviso de «Reenviar». Se pregunta por el PROVEEDOR y no
/// sólo por `emailVerified` porque Google y Apple ya dan la dirección
/// confirmada de origen, y en el emulador la credencial de mentira también:
/// enseñarles un aviso de confirmar sería pedirles algo que no pueden hacer.
bool correoSinConfirmar() {
  final u = FirebaseAuth.instance.currentUser;
  if (u == null || u.emailVerified) return false;
  if ((u.email ?? '').trim().isEmpty) return false;
  return u.providerData.any((p) => p.providerId == 'password');
}

/// **Mandar el correo para volver a poner la contraseña.**
///
/// Firebase se encarga del enlace, de su caducidad y de la pantalla donde se
/// escribe la nueva: aquí sólo se pide que lo mande.
///
/// **No se dice nunca si el correo existe o no.** Quien llama a esto enseña el
/// mismo mensaje pase lo que pase, y por eso se traga `user-not-found`: si la
/// app contestara «esa cuenta no existe», cualquiera podría averiguar quién
/// está en moodi probando direcciones — en una app de geolocalización eso no
/// es un detalle de seguridad, es la privacidad de la gente.
Future<void> olvideLaContrasena(String correo) async {
  // ── LO MANDA NUESTRO SERVIDOR, NO FIREBASE ──────────────────────────────
  //
  // `sendPasswordResetEmail` funciona, pero el correo sale de
  // `noreply@<proyecto>.firebaseapp.com`, y cambiar esa dirección exige el
  // plan de pago. El dueño lo cortó: *«el reseteo de contraseña ha de ir con
  // un correo de support de @bemoodi»*.
  //
  // Solución: el
  // servidor le pide a Firebase el ENLACE (gratis) y compone el correo él,
  // desde `support@bemoodi.com`. Ver `panel/recuperar.py` (no incluido en este repositorio).
  //
  // **`demo` dice contra qué moodi hay que pedirlo.** Hay dos corriendo: la app
  // de la demostración habla con el emulador de Auth del servidor y la de
  // producción con el proyecto de Firebase. El servidor no puede adivinarlo —el
  // mismo correo puede estar en los dos, y las dos apps se sirven del mismo
  // host—, así que lo dice quien sí lo sabe: nosotros. Sin esto, quien se
  // registraba en la demo no recibía nada.
  //
  // Si el servidor no contesta se cae a Firebase: más vale un correo con el
  // remitente feo que quedarse sin poder entrar.
  final url = Uri.parse('${Backend.raizApp}/api/recuperar');
  try {
    final r = await http
        .post(url,
            headers: const {'Content-Type': 'application/json'},
            body: jsonEncode({'correo': correo.trim(), 'demo': Entorno.emulador}))
        .timeout(const Duration(seconds: 20));
    if (r.statusCode == 200) return;
    debugPrint('recuperar: el servidor contestó ${r.statusCode}');
  } catch (e) {
    debugPrint('recuperar: no se pudo hablar con el servidor ($e)');
  }

  try {
    await FirebaseAuth.instance.sendPasswordResetEmail(email: correo.trim());
  } on FirebaseAuthException catch (e) {
    // Un correo que no existe NO es un error para quien lo pide.
    if (e.code == 'user-not-found' || e.code == 'invalid-email') return;
    rethrow;
  }
}

/// El texto que hay que enseñarle a quien falla al entrar.
///
/// Se traduce aquí y no en la pantalla porque los códigos son de Firebase y
/// cambian con el paquete: que el sitio donde se miran sea uno solo.
String motivoDeCorreo(Object e) {
  if (e is! FirebaseAuthException) return 'No se ha podido entrar.';
  return switch (e.code) {
    'invalid-email' => 'Ese correo no tiene buena pinta.',
    'user-disabled' => 'Esa cuenta está desactivada.',
    'user-not-found' ||
    'wrong-password' ||
    'invalid-credential' =>
      'El correo o la contraseña no son correctos.',
    'email-already-in-use' => 'Ya hay una cuenta con ese correo. Entra en vez de crearla.',
    'weak-password' => 'La contraseña es muy corta: mínimo seis caracteres.',
    'too-many-requests' => 'Demasiados intentos. Prueba en un rato.',
    'operation-not-allowed' =>
      'El acceso con correo está desactivado en el servidor.',
    'network-request-failed' => 'Sin conexión con el servidor.',
    _ => 'No se ha podido entrar (${e.code}).',
  };
}

// ── Emulador ───────────────────────────────────────────────────────────────

/// Identidad estable de este aparato para el proveedor.
///
/// Si el almacenamiento local falla, **entrar es más importante que recordar la
/// cuenta**: se cae a una identidad de sesión en vez de dejarte fuera.
Future<String> _identidad(String proveedor) async {
  final nueva = '${proveedor}_${DateTime.now().microsecondsSinceEpoch}';
  final clave = 'moodi_sub_$proveedor';
  try {
    final prefs = await SharedPreferences.getInstance();
    final guardada = prefs.getString(clave);
    if (guardada != null) return guardada;
    await prefs.setString(clave, nueva);
    return nueva;
  } catch (e) {
    debugPrint('no se pudo guardar la identidad: $e');
    return nueva;
  }
}

/// Contra el emulador de Auth la identidad del proveedor se pasa como
/// credencial directa: no hace falta ventana emergente (que el navegador
/// bloquea al perderse la activación de usuario a través del canvas).
///
/// El identificador se guarda en el aparato y se reutiliza: si no, cada vez que
/// entras te creaba una cuenta NUEVA y perdías tu perfil.
///
/// Las claims imitan lo que manda un proveedor de verdad, **`name` incluido**:
/// así el alta puede traer el nombre ya puesto también en la demo y ese camino
/// se prueba de verdad, en vez de descubrir en producción que no funcionaba.
Future<void> _entrarEnEmulador(String proveedor) async {
  final sub = await _identidad(proveedor);
  final claims = jsonEncode({
    'sub': sub,
    'email': '$sub@moodi.test',
    'email_verified': true,
    'name': _nombreDeMentira(proveedor),
  });
  final credencial = proveedor == proveedorApple
      ? OAuthProvider('apple.com').credential(idToken: claims)
      : GoogleAuthProvider.credential(idToken: claims);
  final cred = await FirebaseAuth.instance.signInWithCredential(credencial);
  await _recordarNombre(cred);
}

/// El "nombre del proveedor" de la demo. Es de mentira y se ve que lo es: no se
/// trata de engañar a nadie, sino de que el campo llegue relleno como llegará
/// en producción.
String _nombreDeMentira(String proveedor) =>
    proveedor == proveedorApple ? 'Prueba Apple' : 'Prueba Google';

// ── Producción ─────────────────────────────────────────────────────────────

Future<void> _entrarDeVerdad(String proveedor) async {
  final auth = FirebaseAuth.instance;
  final AuthProvider p;
  if (proveedor == proveedorApple) {
    // Apple manda el nombre UNA sola vez, en el primer inicio de sesión, y solo
    // si se le piden estos dos ámbitos. Si no se piden aquí, no hay forma de
    // recuperarlos después.
    p = AppleAuthProvider()
      ..addScope('email')
      ..addScope('name');
  } else {
    p = GoogleAuthProvider()
      ..addScope('email')
      ..addScope('profile');
  }

  if (kIsWeb) {
    try {
      final cred = await auth.signInWithPopup(p);
      await _recordarNombre(cred);
      return;
    } on FirebaseAuthException catch (e) {
      // La ventana emergente se pierde en cuanto el navegador decide que el
      // toque no la autorizaba (pasa con el canvas de Flutter) o si hay un
      // bloqueador de por medio. En ese caso se va por redirección: la página
      // se recarga sola al volver y `authStateChanges` hace el resto.
      if (!_ventanaImposible(e.code)) rethrow;
      debugPrint('ventana de $proveedor bloqueada (${e.code}); voy por redirección');
      await auth.signInWithRedirect(p);
      return;
    }
  }

  // Android / iOS: el propio SDK abre la pestaña del navegador del sistema.
  final cred = await auth.signInWithProvider(p);
  await _recordarNombre(cred);
}

bool _ventanaImposible(String codigo) => const {
      'popup-blocked',
      'popup-closed-by-user',
      'cancelled-popup-request',
      'operation-not-supported-in-this-environment',
      'web-context-canceled',
    }.contains(codigo);

// ── Lo que llega del proveedor ─────────────────────────────────────────────

/// Guarda el nombre que dio el proveedor y, si Auth se quedó sin él, se lo pone.
///
/// **Por qué no basta con `user.displayName`.** Con Apple el nombre llega en el
/// primer inicio de sesión y **solo en esa respuesta**: si no se recoge ahí, ya
/// no vuelve nunca. Se copia a `displayName` (que es donde lo busca todo el
/// mundo) y además se deja una copia en el aparato, por si el alta se completa
/// en otra carga.
Future<void> _recordarNombre(UserCredential cred) async {
  final u = cred.user;
  if (u == null) return;
  final delPerfil = _nombreDelPerfil(cred.additionalUserInfo?.profile);
  final nombre = (u.displayName ?? '').trim().isNotEmpty
      ? u.displayName!.trim()
      : delPerfil;
  if (nombre.isEmpty) return;

  if ((u.displayName ?? '').trim().isEmpty) {
    try {
      await u.updateDisplayName(nombre);
    } catch (e) {
      debugPrint('no se pudo guardar el nombre del proveedor: $e');
    }
  }
  try {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kNombreProveedor, nombre);
  } catch (_) {
    // Sin almacenamiento local seguimos: el nombre ya está en `displayName`.
  }
}

/// Apple manda `{name: {firstName, lastName}}`; Google, `name` a secas.
String _nombreDelPerfil(Map<String, dynamic>? perfil) {
  if (perfil == null) return '';
  final n = perfil['name'];
  if (n is String) return n.trim();
  if (n is Map) {
    final partes = [n['firstName'], n['lastName']]
        .whereType<String>()
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty);
    return partes.join(' ');
  }
  final dado = perfil['given_name'], familia = perfil['family_name'];
  if (dado is String) {
    return [dado, if (familia is String) familia].join(' ').trim();
  }
  return '';
}

/// Nombre con el que precargar el alta: el del proveedor si lo dio.
Future<String> nombreDelProveedor() async {
  final u = FirebaseAuth.instance.currentUser;
  final directo = (u?.displayName ?? '').trim();
  if (directo.isNotEmpty) return directo;
  try {
    final prefs = await SharedPreferences.getInstance();
    return (prefs.getString(_kNombreProveedor) ?? '').trim();
  } catch (_) {
    return '';
  }
}

/// Correo del proveedor. NO se pide a mano: o lo da él, o no lo hay.
String correoDelProveedor() =>
    (FirebaseAuth.instance.currentUser?.email ?? '').trim();

/// Teléfono, si el proveedor lo diera. Google y Apple no lo dan (solo lo trae
/// una cuenta creada con SMS), pero si algún día llega, el alta lo aprovecha en
/// vez de volver a preguntarlo.
String telefonoDelProveedor() =>
    (FirebaseAuth.instance.currentUser?.phoneNumber ?? '').trim();
