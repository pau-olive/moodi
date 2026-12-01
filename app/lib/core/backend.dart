import "package:cloud_functions/cloud_functions.dart";

import "entorno.dart";

/// Dónde vive el backend según cómo se haya abierto la app.
///
/// El emulador de Firebase solo habla HTTP en claro. Mientras la app se sirve
/// por HTTP (la LAN, el APK) eso da igual, pero servida por HTTPS el navegador
/// bloquea cualquier llamada en claro y no se puede ni entrar. Por eso, cuando
/// la página va por HTTPS, cada emulador se busca en su propio subdominio con
/// certificado — un Caddy delante que traduce a los puertos de siempre:
///
///   app-moodi.…  → la app          auth-moodi.… → :9099
///   fs-moodi.…   → :8181           fn-moodi.…   → :5001
///   st-moodi.…   → :9199 (fotos)
class Backend {
  /// La app se ha servido por HTTPS ⇒ todo lo demás también tiene que serlo.
  ///
  /// ── Y EL CASO QUE FALTABA: LA APP INSTALADA (26-ago-2026) ───────────────
  ///
  /// Esto miraba **sólo** el esquema de la página, y en un APK o un IPA no hay
  /// página: `Uri.base` es un `file://`. O sea que la app instalada se iba
  /// siempre por la rama de HTTP en claro, contra [hostLlano], que sin
  /// `--dart-define` vale **`localhost`**. Traducido: el paquete que se subiría
  /// a Play buscaba el servidor **dentro del propio móvil**. Se instalaba, se
  /// abría, y no dejaba entrar — sin un solo error que lo contara.
  ///
  /// Se descubrió al preparar la subida a las tiendas, mirando adónde apuntaba
  /// el `.aab` recién compilado. No lo habría cazado nadie probando en web.
  ///
  /// Con `--dart-define=MOODI_SEGURO=1` la app instalada usa los subdominios
  /// con certificado, igual que la web servida por HTTPS. Es lo único que
  /// llega desde fuera de casa: los puertos de los emuladores no están
  /// abiertos al mundo, sólo el 443 del Caddy.
  static bool get seguro =>
      const String.fromEnvironment("MOODI_SEGURO") == "1" ||
      Uri.base.scheme == "https";

  /// `app-moodi.dominio` ⇒ `moodi.dominio`. Así los nombres salen del propio
  /// dominio desde el que abres la app y no hay nada escrito a fuego.
  ///
  /// En la app instalada no hay dominio del que deducirlo, así que se fija al
  /// compilar con `--dart-define=MOODI_HOST=…`. Se admite tanto con el `app-`
  /// delante como sin él: quien lo escriba va a copiar la dirección de la
  /// barra del navegador, y ahí sale con `app-`.
  static String get _raiz {
    const fijo = String.fromEnvironment("MOODI_HOST");
    final h = fijo.isNotEmpty ? fijo : Uri.base.host;
    return h.startsWith("app-") ? h.substring(4) : h;
  }

  /// ⚠️ Esta misma regla está repetida en `origenEmuladorMoodi()`, dentro de
  /// `app/vendor/firebase_auth_web`. No es un descuido: el emulador de Auth hay
  /// que conectarlo antes de que el SDK toque la red, o sea antes de que corra
  /// una línea de la app, y ahí no se puede importar este fichero. Si cambian
  /// los subdominios, hay que tocar los dos sitios.
  static String get auth => "auth-$_raiz";
  static String get firestore => "fs-$_raiz";
  static String get funciones => "https://fn-$_raiz";

  /// **La raíz desde la que se sirve la app**, para hablar con NUESTRO
  /// servidor (`/api/recuperar` y `/api/verificar`: los correos de la cuenta,
  /// que manda moodi y no Firebase — ver `panel/recuperar.py`).
  ///
  /// En web sale de la propia página, así que vale igual servida por
  /// `app-moodi.…` que por `app.bemoodi.com`. En un APK no hay página: se usa
  /// el `MOODI_HOST` de compilación, con `app-` delante, que es donde vive.
  static String get raizApp {
    if (Uri.base.scheme == 'http' || Uri.base.scheme == 'https') {
      return Uri.base.origin;
    }
    const fijo = String.fromEnvironment('MOODI_HOST');
    if (fijo.isEmpty) return 'https://app.example.com';
    return fijo.startsWith('app-') ? 'https://$fijo' : 'https://app-$fijo';
  }

  /// Puerto del emulador de Storage (el de serie de Firebase).
  static const puertoStorage = 9199;

  /// Host de toda la vida cuando no hay HTTPS: en el APK no hay URL de la que
  /// deducirlo, así que se fija al compilar con `--dart-define`; en web sale de
  /// la propia página. Es la misma cuenta que hace `main.dart` para los otros
  /// tres emuladores.
  static String get hostLlano {
    const fijo = String.fromEnvironment("MOODI_HOST");
    if (fijo.isNotEmpty) return fijo;
    final h = Uri.base.host;
    return h.isEmpty ? "localhost" : h;
  }

  /// Raíz de la API REST del almacenamiento de fotos. Con la app por HTTPS sale
  /// por su subdominio (`st-moodi.…` → :9199 en Caddy); por HTTP, al puerto de
  /// siempre. Ver `data/fotos.dart`: ahí está por qué se habla REST y no SDK.
  static String get almacenamiento => Entorno.produccion
      ? _fotosProd
      : (seguro ? "https://st-$_raiz" : "http://$hostLlano:$puertoStorage");

  // ── PRODUCCIÓN SIN BLAZE (9-nov-2026) ─────────────────────────────────
  //
  // El proyecto de Firebase está en el plan Spark: Auth y Firestore son de Google, pero
  // ni Cloud Functions ni Storage se pueden usar sin pagar. Las mismas
  // funciones corren en un servidor propio (`servidor/api`, servicio `moodi-api`) y
  // las fotos viven en su disco (`servidor/fotos`, servicio `moodi-fotos`,
  // que habla la misma API REST que Storage y aplica `storage.rules`).
  static const _apiProd = String.fromEnvironment("MOODI_API",
      defaultValue: "https://api.example.com");
  static const _fotosProd = String.fromEnvironment("MOODI_FOTOS_URL",
      defaultValue: "https://fotos.example.com");

  /// Las Functions no tienen equivalente a `sslEnabled`: el SDK arma la URL del
  /// emulador con `http://` a fuego. Se esquiva llamándolas por URL completa.
  static HttpsCallable callable(FirebaseFunctions fns, String nombre) {
    if (Entorno.produccion) return fns.httpsCallableFromUrl("$_apiProd/$nombre");
    return seguro
        ? fns.httpsCallableFromUrl("$funciones/demo-moodi/us-central1/$nombre")
        : fns.httpsCallable(nombre);
  }
}
