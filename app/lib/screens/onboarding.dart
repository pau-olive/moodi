import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show KeyDownEvent, LogicalKeyboardKey;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/arroba.dart';
import '../core/arroba_pospuesta.dart';
import '../core/i18n.dart';
import '../core/logos.dart';
import '../core/models.dart' show edadEn, kEdadMinima, kMayoriaEdad;
import '../core/sesion.dart';
import '../core/tokens.dart';
import '../core/widgets.dart';
import '../data/arrobas.dart';
import '../state.dart';
import '../widgets/campo_arroba.dart';
import '../core/color_perfil.dart';
import '../core/perfil_piezas.dart';
import 'legal.dart';

/// S01 · Bienvenida / Auth
// ── TEXTOS del alta nueva ─────────────────────────────────────────────────
// Provisionales y en castellano: los `.arb` son de otro agente. Con la clave
// propuesta delante.
const _kSalir = 'Salir';                    // commonClose
const _kGuardarArroba = 'Guardar';           // commonSave
const _kCrearCuenta2 = 'Crear cuenta';        // welcomeCreateAccount
const _kYaTengo = '¿Ya tienes cuenta?';      // welcomeAlreadyHaveAccount
const _kEntrarSub = 'Con el correo con el que te registraste.';
const _kCrearSub = 'Un minuto y estás dentro. Luego eliges tu mood.';
const _kOlvide = '¿Has olvidado la contraseña?';
const _kMinimo = 'Mínimo 6 caracteres.';
const _kRepite = 'Repite la contraseña';     // commonPasswordConfirm
const _kNoCoinciden = 'Las dos contraseñas no son iguales.';
const _kEscribeCorreo = 'Escribe primero tu correo y vuelve a tocar aquí.';
const _kCorreoEnviado =
    'Si esa dirección tiene cuenta en moodi, te acaba de llegar un correo para '
    'poner una contraseña nueva. Mira también el spam.';
const _kCorreo = 'Correo';                   // commonEmail
const _kClave = 'Contraseña';                // commonPassword
const _kEntrar = 'Entrar';                   // commonSignIn
const _kCrearCuenta = 'Crear cuenta';        // commonCreateAccount
const _kNoTengoCuenta = 'No tengo cuenta';   // welcomeNoAccount

// El aviso de confirmar el correo. **Es una PUERTA** (31-ago-2026, decisión
// del dueño): quien entró con correo y contraseña no pasa de aquí hasta que
// confirme la dirección. Antes se podía seguir sin tocarlo, y eso llenaba la
// base de cuentas con direcciones que no existían — nadie podía recuperar la
// contraseña ni recibir un aviso, y no había forma de saber quién era real.
//
// Quien entra con Google o Apple NO ve nada de esto: esos proveedores ya dan
// la dirección confirmada de origen (ver `correoSinConfirmar`).
//
// Sus textos —y los del paso 2— viven en los `.arb` (`signupEmail*`,
// `signupWho*`) como el resto de la app. Nacieron aquí como constantes
// «provisionales» mientras la pantalla se decidía; ya está decidida, y un
// texto que se queda en el código es un texto que sólo existe en castellano.

class WelcomeScreen extends ConsumerStatefulWidget {
  const WelcomeScreen({super.key});

  @override
  ConsumerState<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends ConsumerState<WelcomeScreen> {
  /// En iPhone no se ofrece Google (ver el comentario del botón).
  static bool get _esIOS =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;

  String? _loading;

  Future<void> _signIn(String provider) async {
    setState(() => _loading = provider);
    try {
      // Los dos caminos —la credencial de mentira del emulador y la ventana de
      // Google/Apple de verdad— viven en `core/sesion.dart`, y se elige uno u
      // otro en marcha según contra qué Firebase corra esta compilación
      // (`core/entorno.dart`). Aquí no hay que saber en cuál estamos.
      await entrarConProveedor(provider);
    } catch (e) {
      debugPrint('inicio de sesión falló: $e');
      if (mounted) {
        showToast(context, context.t.welcomeSignInError);
        setState(() => _loading = null);
      }
      return;
    }
    if (mounted) setState(() => _loading = null);
  }

  /// Lleva a la pantalla de correo, en el modo que toque. Al volver, si se
  /// entró, el propio `authStateChanges` se lleva la pantalla por delante:
  /// aquí no hay que navegar a ningún sitio.
  Future<void> _irACorreo({required bool creando}) async {
    setState(() => _loading = proveedorCorreo);
    await Navigator.of(context).push<void>(MaterialPageRoute(
      builder: (_) => _PantallaCorreo(creando: creando),
    ));
    if (mounted) setState(() => _loading = null);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // **El fondo, escrito y no heredado.** Sin esto lo pone el tema, y con
      // el móvil en oscuro la puerta de entrada salía negra: el dueño lo pidió
      // expresamente — *«en el login que no se escoja el color del fondo»*.
      // Aquí no se elige nada: es el papel de moodi, siempre.
      backgroundColor: T.gray50,
      body: SafeArea(
        child: Padding(
          padding: T.screenPad,
          child: Column(
            children: [
              const Spacer(flex: 3),
              Container(
                width: 96,
                height: 96,
                decoration: BoxDecoration(gradient: T.brandGradient, borderRadius: T.brXl),
                alignment: Alignment.center,
                child: Text('m', style: T.display.copyWith(fontSize: 52, color: T.white, height: 1)),
              ),
              const SizedBox(height: T.s6),
              Text('moodi', style: T.display.copyWith(fontSize: 44, letterSpacing: -2, height: 1.1)),
              const SizedBox(height: T.s4),
              SizedBox(
                width: 280,
                child: Text(
                  context.t.welcomeTagline,
                  textAlign: TextAlign.center,
                  style: T.title,
                ),
              ),
              const Spacer(flex: 4),
              // ── SIN BOTÓN DE APPLE, DE MOMENTO (27-ago-2026) ──────────
              //
              // El proveedor de Apple **no está activado** en el proyecto de
              // Firebase, así que el botón existía para fallar: se pulsaba, se
              // abría una ventana y volvía con un error. Un botón que no puede
              // funcionar es peor que no tenerlo.
              //
              // Vuelve el día que se active — el camino entero sigue escrito
              // en `core/sesion.dart` (`proveedorApple`), no hay nada que
              // rehacer. Y **hará falta para iOS**: la norma 4.8 de Apple
              // exige «Iniciar sesión con Apple» junto a los accesos sociales,
              // así que antes de subir a la App Store hay que volver a ponerlo.
              // ── SIN GOOGLE EN iOS (10-nov-2026) ──────────────────────
              //
              // La norma 4.8 de Apple: si ofreces Google como inicio de sesión,
              // tienes que ofrecer también «Iniciar sesión con Apple» (u otro
              // equivalente que oculte el correo). Apple no está activado en
              // Firebase, así que en iPhone se entra solo con correo y
              // contraseña —la cuenta propia de moodi, que la 4.8 no exige
              // acompañar—. El día que se active Apple, se vuelven a poner los
              // dos botones aquí.
              if (!_esIOS) ...[
              _ProviderButton(
                label: context.t.welcomeContinueGoogle,
                logo: const GoogleLogo(),
                background: T.white,
                foreground: T.ink,
                bordered: true,
                loading: _loading == proveedorGoogle,
                onTap: _loading == null ? () => _signIn(proveedorGoogle) : null,
              ),
              const SizedBox(height: T.s3),
              ],
              // **Crear cuenta es la acción principal de esta pantalla**, y por
              // eso va en rosa y sólida: quien llega aquí por primera vez es a
              // lo que viene. Entrar es un enlace debajo, para quien vuelve.
              _ProviderButton(
                label: _kCrearCuenta2,
                background: T.pink,
                foreground: T.white,
                loading: _loading == proveedorCorreo,
                onTap: _loading == null ? () => _irACorreo(creando: true) : null,
              ),
              const SizedBox(height: T.s3),
              Semantics(
                button: true,
                label: _kEntrar,
                child: GestureDetector(
                  onTap: _loading == null ? () => _irACorreo(creando: false) : null,
                  behavior: HitTestBehavior.opaque,
                  child: SizedBox(
                    height: T.hGhost,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(_kYaTengo, style: T.body.copyWith(color: T.gray500)),
                        const SizedBox(width: T.s1 + 2),
                        Text(_kEntrar, style: T.label.copyWith(color: T.pink)),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: T.s2),
              SizedBox(
                width: 320,
                // El aviso NO se parte en trozos: cada idioma coloca los dos
                // enlaces donde le conviene, así que la frase entera vive en
                // el ARB con marcadores (ver core/i18n.dart).
                child: Text.rich(
                  TextSpan(
                    style: T.caption,
                    children: spansConEnlaces(
                      context.t.welcomeLegalNotice,
                      estiloBase: T.caption,
                      enlaces: {
                        'terms': (context.t.legalTermsLink, () => abrirLegal(context, privacidad: false)),
                        'privacy': (context.t.legalPrivacyLink, () => abrirLegal(context, privacidad: true)),
                      },
                      estiloEnlace: const TextStyle(color: T.pink, fontWeight: FontWeight.w600),
                    ),
                  ),
                  textAlign: TextAlign.center,
                ),
              ),
              const SizedBox(height: T.s6),
            ],
          ),
        ),
      ),
    );
  }
}

class _ProviderButton extends StatelessWidget {
  const _ProviderButton({
    required this.label,
    this.logo,
    required this.background,
    required this.foreground,
    required this.loading,
    this.bordered = false,
    this.onTap,
  });

  final String label;
  /// Opcional: el boton de enviar de la hoja de correo no lleva ninguno, y un
  /// hueco de 10 px delante del texto lo dejaria descentrado.
  final Widget? logo;
  final Color background, foreground;
  final bool loading, bordered;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          height: T.hPrimary,
          decoration: BoxDecoration(
            color: background,
            borderRadius: T.brMd,
            border: bordered ? Border.all(color: T.gray200, width: 1.5) : null,
          ),
          alignment: Alignment.center,
          child: loading
              ? SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.4, color: foreground))
              : Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (logo != null) ...[logo!, const SizedBox(width: 10)],
                    Text(label, style: T.label.copyWith(color: foreground)),
                  ],
                ),
        ),
      ),
    );
  }
}

/// S02 · Crear perfil
class CreateProfileScreen extends ConsumerStatefulWidget {
  const CreateProfileScreen({super.key});

  @override
  ConsumerState<CreateProfileScreen> createState() => _CreateProfileScreenState();
}

class _CreateProfileScreenState extends ConsumerState<CreateProfileScreen>
    with WidgetsBindingObserver {
  /// Tope del nombre. **Es el mismo número que la regla de Firestore**
  /// (`request.resource.data.name.size() <= 20` en `firebase/firestore.rules`),
  /// y no una manía de diseño: si el cliente deja escribir más, el servidor
  /// deniega la creación de la ficha y el alta se queda muerta sin que se vea
  /// por qué. Pasó el 14-ago-2026 y tumbó el alta entera: el nombre venía
  /// relleno del proveedor, quien escribía encima se pasaba de 20 sin darse
  /// cuenta, y la cuenta no llegaba a crearse.
  static const kNombreMax = 20;

  final _name = TextEditingController();

  /// El IDENTIFICADOR único (`@pauolivee`), que no es el nombre visible: el
  /// nombre se repite —hay muchas Martas— y la arroba no. Se pide aquí porque
  /// es lo que hace falta para que alguien pueda apuntar a otra persona sin
  /// ambigüedad; la pieza que valida y comprueba es `CampoArroba`, y el estado
  /// que devuelve es lo que enciende o apaga "Entrar".
  final _arroba = TextEditingController();
  EstadoCampoArroba _estadoArroba = EstadoCampoArroba.vacio;

  DateTime? _birth;
  bool _consent = false, _saving = false;

  /// Mientras se reenvía el correo de confirmación, para no mandar tres
  /// seguidos a base de toques (el servidor ya frena un minuto por dirección,
  /// pero entonces el segundo toque no haría nada Y no se vería por qué).
  bool _reenviando = false;

  /// ¿Su correo sigue sin confirmar? Es una COPIA en el estado y no una
  /// llamada suelta a `correoSinConfirmar()` dentro del `build`, porque
  /// `emailVerified` lo trae la sesión CACHEADA: hasta que no se le pide a
  /// Firebase que la recargue, alguien que acaba de abrir el enlace del correo
  /// seguiría viendo el botón apagado. Ver [_refrescaConfirmacion].
  bool _correoPendiente = false;

  /// Pregunta sola cada pocos segundos. **Es lo que hace que el paso 1
  /// funcione**: sin esto la pantalla dice que espera y no espera nada, y quien
  /// abre el enlace en el correo se queda mirando la rueda para siempre.
  ///
  /// Se para cuando la pantalla NO SE VE (ver [didChangeAppLifecycleState]): en
  /// una pestaña de fondo o con la app minimizada no hay nadie mirando, y
  /// preguntarle a Firebase cada cuatro segundos durante media hora es gastar
  /// batería y cuota por un salto que nadie va a ver. Al volver se pregunta al
  /// instante, que es justo el caso que importa — se abre el enlace en otra
  /// pestaña y se vuelve a ésta.
  Timer? _relojCorreo;

  /// ¿Esta cuenta ha pasado por el paso del correo? Se congela al entrar y no
  /// se recalcula: es lo que decide si la barra de arriba cuenta DOS pasos o
  /// uno. Quien entra con Google o Apple no tiene paso 1 —su dirección ya
  /// viene confirmada— y verle una barra a medias sería contarle un paso que
  /// nunca ha existido.
  bool _huboPasoCorreo = false;

  /// El color personal, elegido aquí y viéndolo aplicado al momento. Ver
  /// `ColorPerfil`.
  ColorPerfil _color = ColorPerfil.porDefecto;

  /// Lo que trajo el proveedor. El correo NO se pide a mano: o lo da él o no
  /// lo hay. El nombre sí se puede corregir, y ya no se anuncia de dónde vino:
  /// ese aviso se retiró el 28-ago-2026 con los otros dos textos de ayuda.
  String _correo = '';

  /// Lo que falta por rellenar, con el nombre que cada campo tiene en pantalla.
  /// Se reaprovechan las marcas de agua de los propios campos: así la lista y
  /// el formulario no pueden decir cosas distintas.
  List<String> get _faltan => [
    if (_name.text.trim().isEmpty) context.t.profileNameHint,
    // `error` NO cuenta como que falte: no falta, es que no se ha podido
    // comprobar. Listarlo ahí decía "te falta tu identificador" con el
    // identificador escrito delante, que es lo que dejaba a la gente mirando el
    // campo sin entender qué más quería la pantalla.
    if (_estadoArroba != EstadoCampoArroba.libre &&
        _estadoArroba != EstadoCampoArroba.mia &&
        _estadoArroba != EstadoCampoArroba.error)
      context.t.arrobaLabel,
    if (_birth == null || !_tieneEdadMinima(_birth!)) context.t.profileBirthDateHint,
    if (!_consent) context.t.profileConsentShort,
    // El correo NO se lista aquí: desde que es un paso propio (el 1), nadie
    // llega a ver este formulario con el correo sin confirmar. Sigue en
    // `_valid` como red, pero como aviso no tendría a quién avisar.
  ];

  /// Recorta a `kNombreMax`. Cuenta por puntos de código (`runes`) y no por
  /// posiciones de la cadena, para no partir por la mitad un emoji o una letra
  /// fuera del alfabeto latino y dejar media pareja suelta.
  static String _recorta(String s) {
    final r = s.runes.toList();
    return r.length <= kNombreMax ? s : String.fromCharCodes(r.take(kNombreMax));
  }

  /// LO IMPRESCINDIBLE PARA ENTRAR, y nada más: nombre, fecha (que es la
  /// puerta del 18+) y aceptar las condiciones. Las dos primeras son lo que la
  /// app necesita para que existas; la tercera es legal.
  ///
  /// Lo que se ha ido del alta y por qué: el TELÉFONO era opcional y estorbaba
  /// —se pide en Ajustes cuando haga falta—, y la DESCRIPCIÓN era obligatoria
  /// sin decirlo, así que el botón se quedaba apagado y nadie sabía por qué.
  /// Nadie sabe qué escribir sobre sí mismo en su primera pantalla. Se rellena
  /// después, en Editar perfil, cuando ya tienes algo que contar.
  bool get _valid =>
      _name.text.trim().isNotEmpty &&
      // `libre`, `mia`… **y `error`**. Ni vacía, ni con falta de forma, ni
      // cogida: dejar seguir con una que ya se SABE cogida es prometer algo que
      // va a fallar seguro, y la comprobación no es la reserva de todas formas
      // (entre el "libre" y el botón, otro puede habérsela llevado).
      //
      // PERO `error` SÍ DEJA ENTRAR, y esto es lo importante. "No se ha podido
      // comprobar" no es "está cogida": es que no hubo respuesta. Con el
      // criterio de antes, un tropiezo de red **cerraba el alta entera** — el
      // dueño se quedó fuera con una arroba perfectamente libre y el icono de
      // sin conexión (21-ago-2026). Un alta que se cierra porque no hay red es
      // un alta rota.
      //
      // Y entrar sin comprobarla no arriesga nada, porque quien manda es la
      // RESERVA, que va después y en el servidor: si estaba cogida, la reserva
      // falla, la cuenta queda sin arroba y se vuelve a pedir. Es exactamente
      // lo que ya pasa cuando la reserva revienta por cualquier otro motivo
      // (ver el comentario de `_hazlo`): se entra igual.
      (_estadoArroba == EstadoCampoArroba.libre ||
          _estadoArroba == EstadoCampoArroba.mia ||
          _estadoArroba == EstadoCampoArroba.error) &&
      _birth != null &&
      _tieneEdadMinima(_birth!) &&
      _consent &&
      // LA PUERTA DEL CORREO (31-ago-2026). Sólo afecta a quien se dio de alta
      // con correo y contraseña; con Google o Apple `_correoPendiente` nunca es
      // cierto. No se comprueba aquí con `correoSinConfirmar()` sino con la
      // copia del estado, que es la que se refresca de verdad contra Firebase.
      !_correoPendiente;

  @override
  void initState() {
    super.initState();
    // El color de partida NO es el mismo para todos: sale de su uid. Si fuera
    // una constante, casi nadie tocaría el selector y todas las cuentas nuevas
    // acabarían del mismo violeta — que es justo lo que pasaba.
    _color = ColorPerfil.porUid(FirebaseAuth.instance.currentUser?.uid ?? '');
    WidgetsBinding.instance.addObserver(this);
    _correo = correoDelProveedor();
    _correoPendiente = correoSinConfirmar();
    _huboPasoCorreo = _correoPendiente;
    if (_correoPendiente) {
      // 4 s: lo bastante rápido para que el salto de "confirmado" parezca
      // instantáneo al volver del correo, y lo bastante lento para no
      // machacar a Firebase durante todo el rato que se tarda en rellenar el
      // formulario. El reloj se para solo en cuanto confirma.
      _arrancaReloj();
    }
    _traerDelProveedor();
  }

  /// Rellena lo que ya sabemos por el proveedor de identidad en vez de pedirlo
  /// en blanco. Si no dio nada, no pasa nada: los campos se quedan vacíos.
  Future<void> _traerDelProveedor() async {
    final nombre = await nombreDelProveedor();
    if (!mounted) return;
    setState(() {
      // Una arroba de partida sacada del nombre, para no poner el campo en
      // blanco: se cambia si no gusta, pero nadie se queda mirando un hueco.
      if (_arroba.text.isEmpty) {
        _arroba.text = proponArroba(nombre.isEmpty ? _name.text : nombre);
        // Y si esa primera está cogida, se busca una libre ANTES de que se
        // vea. Ver [_arrobaLibreDePartida].
        unawaited(_arrobaLibreDePartida(nombre.isEmpty ? _name.text : nombre));
      }
      if (nombre.isNotEmpty && _name.text.trim().isEmpty) {
        // Recortado al tope: hay nombres de proveedor mucho más largos que 20
        // ("María del Carmen Rodríguez"), y meterlos enteros era garantizar
        // que el servidor rechazara la ficha.
        _name.text = _recorta(nombre);
      }
    });
  }

  /// **Que la arroba de partida esté LIBRE, no sólo bien formada.**
  ///
  /// `proponArroba` sólo mira el nombre: no sabe quién existe. Con un nombre
  /// corriente —y son los corrientes los que se repiten— la primera propuesta
  /// suele estar cogida, así que el alta se abría con el campo en ROJO y
  /// «alguien ya la tiene» debajo, antes de que nadie hubiera escrito nada.
  ///
  /// Recuperarse se recuperaba (el campo ofrece alternativas libres), pero la
  /// primera impresión del alta era un error propio, y de los que no se
  /// entienden: no has hecho nada y ya está mal.
  ///
  /// Se prueban las variaciones del PROPIO nombre que ya calcula
  /// `proponArrobas` —el otro apellido, sin punto, la inicial delante—, nunca
  /// un número detrás: un número no es el identificador de nadie, es un número
  /// de orden. Si ninguna está libre o la red no contesta, se deja la primera y
  /// el campo dirá lo que tenga que decir: **es mejor una propuesta en rojo que
  /// una espera en blanco**.
  ///
  /// Y si mientras se preguntaba la persona ha tocado el campo, manda ella:
  /// cambiarle debajo del dedo lo que acaba de escribir sería peor que el
  /// rojo.
  Future<void> _arrobaLibreDePartida(String nombre) async {
    final partida = _arroba.text;
    final repo = ref.read(arrobasProvider);
    final uid = FirebaseAuth.instance.currentUser?.uid;
    try {
      for (final c in proponArrobas(nombre, cuantas: 6)) {
        final e = await repo
            .comprueba(c, miUid: uid)
            .timeout(const Duration(seconds: 6));
        if (e != EstadoArroba.libre) continue;
        if (!mounted || _arroba.text != partida) return;
        setState(() => _arroba.text = c);
        return;
      }
    } catch (e) {
      debugPrint('no se pudo buscar una arroba libre de partida: $e');
    }
  }

  /// moodi admite desde los 14 años ([kEdadMinima]; antes era 18+, se abrió a
  /// menores en noviembre de 2026). De 14 a 17 se entra al mundo de los
  /// menores, separado del de los adultos (ver `functions/mundos.js`). El
  /// selector ya limita a fechas de hace 14 años o más (`_pickDate`), pero se
  /// revalida aquí por si `_birth` llegara de otro sitio — y si llega, se dice
  /// debajo del campo (`profileUnder14`), no se queda el botón apagado sin más.
  static bool _tieneEdadMinima(DateTime birth) => edadEn(birth) >= kEdadMinima;

  /// 4 s: lo bastante rápido para que el salto parezca instantáneo al volver
  /// del correo, y lo bastante lento para no machacar a Firebase durante todo
  /// el rato que se tarda en abrir el buzón. El reloj se para solo en cuanto
  /// confirma (ver [_refrescaConfirmacion]).
  void _arrancaReloj() {
    _relojCorreo?.cancel();
    _relojCorreo = Timer.periodic(
      const Duration(seconds: 4),
      (_) => _refrescaConfirmacion(),
    );
  }

  /// **El sondeo no corre cuando no hay nadie delante.**
  ///
  /// Y al volver se pregunta EN EL ACTO, sin esperar al siguiente tic: el
  /// camino normal es abrir el enlace en el correo —otra pestaña, otra app— y
  /// volver aquí, así que ése es el momento exacto en que la respuesta ha
  /// cambiado.
  @override
  void didChangeAppLifecycleState(AppLifecycleState estado) {
    if (!_correoPendiente) return;
    if (estado == AppLifecycleState.resumed) {
      _arrancaReloj();
      unawaited(_refrescaConfirmacion());
    } else {
      _relojCorreo?.cancel();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _relojCorreo?.cancel();
    _name.dispose();
    _arroba.dispose();
    super.dispose();
  }

  /// **Le vuelve a preguntar a Firebase si la dirección ya está confirmada.**
  ///
  /// `currentUser.emailVerified` es una foto del momento en que se abrió la
  /// sesión: abrir el enlace del correo NO la cambia sola. Hay que pedir
  /// `reload()` y volver a leer el usuario — con el de antes, `emailVerified`
  /// seguiría diciendo que no para siempre.
  ///
  /// Si la red falla no se toca nada: quedarse pendiente por un tropiezo es
  /// recuperable (el reloj vuelve a intentarlo dentro de 4 s), pero dar por
  /// confirmado lo que no se ha podido comprobar abriría la puerta sin llave.
  Future<void> _refrescaConfirmacion() async {
    try {
      await FirebaseAuth.instance.currentUser?.reload();
    } catch (e) {
      debugPrint('confirmación: no se pudo recargar la sesión ($e)');
    }
    if (!mounted) return;
    final sigue = correoSinConfirmar();
    if (!sigue) _relojCorreo?.cancel();
    setState(() => _correoPendiente = sigue);
  }

  /// Abre el calendario. [desdeTeclado] cambia POR DÓNDE se entra, y no es un
  /// detalle: es lo que hace que el alta se pueda terminar sin ratón.
  ///
  /// ── LA TRAMPA DEL CALENDARIO ────────────────────────────────────────────
  ///
  /// Con ratón, este calendario abre por AÑOS y está bien: una fecha de
  /// nacimiento está a 25 saltos de distancia y abrir por meses obligaba a
  /// retroceder más de 300 de uno en uno.
  ///
  /// Con teclado, esa misma decisión lo convierte en una ratonera. Medido con
  /// el barrido (21-ago-2026): **cada año de la lista es una parada del
  /// tabulador**, y son más de ochenta. El recorrido va 1974, 1975, 1976… y ni
  /// siquiera en orden — se cuela la cabecera y sigue. En veinte pulsaciones no
  /// se llega ni a ACEPTAR ni al lápiz de escribir la fecha. O sea: **quien no
  /// usa ratón no podía poner su fecha, y sin fecha no hay alta**. Y el alta es
  /// la única puerta de la app.
  ///
  /// Así que quien llega con el teclado entra por el CUADRO DE TEXTO: una
  /// parada para escribir la fecha, otra para ACEPTAR. Quien llega con el dedo
  /// o el ratón sigue viendo el calendario por años, que es lo que le conviene.
  /// No es un modo "de accesibilidad" aparte: es la misma pantalla, entrada por
  /// donde cada uno puede.
  Future<void> _pickDate({bool desdeTeclado = false}) async {
    final now = DateTime.now();
    // moodi es para mayores de 14: el calendario no deja elegir una fecha más
    // reciente que "hace 14 años". Y si se TECLEA una (modo texto), el propio
    // calendario la rechaza con `errorInvalidText`, que dice por qué en vez
    // del «fuera de rango» genérico.
    final tope = DateTime(now.year - kEdadMinima, now.month, now.day);
    final d = await showDatePicker(
      context: context,
      initialDate: _birth ?? DateTime(now.year - 25, now.month, now.day),
      firstDate: DateTime(now.year - 100),
      lastDate: tope,
      errorInvalidText: context.t.profileUnder14,
      // SE EMPIEZA POR EL AÑO, no por el día. Es una fecha de NACIMIENTO: el
      // día concreto es lo último que importa y el año está a 25 saltos de
      // distancia. Abriendo por meses había que retroceder más de 300 de uno
      // en uno.
      initialDatePickerMode: DatePickerMode.year,
      // Ver el comentario de arriba: con teclado se entra escribiendo.
      initialEntryMode:
          desdeTeclado ? DatePickerEntryMode.input : DatePickerEntryMode.calendar,
      helpText: context.t.profileBirthDateHint,
      // La disposición apaisada mete la fecha grande a la izquierda y el
      // calendario a la derecha, y en una ventana estrecha sale todo cortado
      // ("Fecha de naci…", "agosto d…"). En vertical cabe holgado.
      builder: (context, hijo) {
        // La orientación no se pone a mano: el calendario la deduce del TAMAÑO
        // que le llega. Así que se le da uno alto, y con eso elige la
        // disposición vertical.
        final mq = MediaQuery.of(context);
        final alto = mq.size.height > mq.size.width ? mq.size.height : mq.size.width + 1;
        return MediaQuery(
          data: mq.copyWith(size: Size(mq.size.width, alto)),
          child: hijo!,
        );
      },
    );
    if (d != null) setState(() => _birth = d);
  }

  Future<void> _submit() async {
    setState(() => _saving = true);
    try {
      // Con tope de tiempo A PROPÓSITO: cuando Firestore no llega al servidor,
      // `set()` NO falla — se guarda la escritura y espera a poder mandarla,
      // así que el `await` no vuelve nunca. Sin esto, el botón se queda girando
      // para siempre y no hay error que enseñar (14-ago-2026: el emulador se
      // atragantó y el alta parecía muerta). Reintentar es inofensivo: la
      // escritura es la misma ficha con el mismo identificador.
      // LA PUERTA DEL IDENTIFICADOR NO PUEDE VOLVER A PREGUNTAR LO QUE ACABAS
      // DE CONTESTAR. Esto va ANTES de crear la ficha, y ese orden es todo el
      // arreglo.
      //
      // `main.dart` decide qué pantalla toca mirando la ficha: en cuanto existe
      // y está completa, si `arroba == null` enseña `ElegirArrobaScreen`. Pero
      // la arroba NO se escribe en la ficha aquí — la pone el servidor al
      // reservarla, y la reserva necesita la ficha ya creada. O sea que entre
      // "la ficha existe" y "la ficha tiene arroba" hay un hueco de dos viajes
      // al servidor, y la puerta lo gana siempre: el dueño escribia su
      // identificador en el alta, entraba, y la app se lo volvia a pedir
      // inmediatamente (21-ago-2026). Una pantalla que se llama "sólo para las
      // cuentas que ya existían" saliendole a una cuenta de hace un segundo.
      //
      // Marcarlo ANTES cierra el hueco entero: durante ese rato la puerta ya
      // sabe que no tiene nada que preguntar. Si la reserva sale bien se
      // olvida la marca justo después (no deja rastro); si sale mal, se
      // preguntará mañana — que es lo correcto, porque entonces sí falta.
      await ref.read(arrobaPospuestaProvider.notifier).posponer();

      // EL TOPE DE 20 s NO PUEDE LLEVARSE POR DELANTE LA RESERVA.
      //
      // El tope hace falta: cuando Firestore no llega al servidor, `set()` no
      // falla —encola la escritura y el `await` no vuelve nunca—, así que sin
      // él el botón se queda girando para siempre. Pero estaba dentro del mismo
      // `try` que la reserva, y al saltar **se saltaba también la reserva**,
      // que venía detrás. Mientras tanto la escritura encolada SÍ acababa
      // llegando al servidor.
      //
      // Resultado, y es literalmente lo que se veía: la ficha creada y correcta,
      // `arroba` vacía, ninguna reserva en `arrobas/`, y NI UNA llamada a
      // `reservarArroba` en el registro del servidor. La persona entraba a Home
      // y la puerta del identificador se lo volvía a pedir. Tres de tres en la
      // regresión del 21-ago-2026.
      //
      // Así que el tope se caza AQUÍ y no tumba lo que viene después: si salta,
      // la ficha va de camino y la reserva ya sabe esperarla
      // (`reservaConEspera` reintenta mientras el motivo sea temporal).
      var fichaTardo = false;
      try {
        await ref.read(repoProvider).createProfile(
          name: _name.text,
          birthDate: _birth!,
          // **La descripción ya no se pide en el alta** (31-ago-2026): se pone
          // dentro, en Editar perfil. El parámetro se queda porque el servidor
          // lo acepta y la ficha lo guarda; entra vacío y se rellena después.
          bio: '',
          color: _color,
          // El correo NO va al documento público de la ficha: vive en
          // `users/{uid}/private/contacto`, que solo lee su dueño. Ver
          // `data/repo.dart`. El teléfono ya no se pide aquí.
          email: _correo.isEmpty ? null : _correo,
        ).timeout(const Duration(seconds: 20));
      } on TimeoutException {
        // NO se relanza: la escritura sigue su camino y la ficha aparecerá. Lo
        // que no se puede hacer es dar el alta por fallida y dejar a alguien
        // fuera por una máquina lenta.
        fichaTardo = true;
        debugPrint('la ficha tardó más de 20 s; sigue de camino, se reserva igual');
      }

      // EL SELLO DEL MUNDO, antes de entrar. Las reglas fallan cerrado sin
      // `mundo` y `edad` en el token, y el token que hay ahora es de antes de
      // tener ficha: sin esto, la primera pantalla no podría leer la ficha de
      // nadie hasta que el token se renovara solo (hasta una hora). Con tope y
      // sin relanzar: si no llega, `watchMe` lo vuelve a intentar al traer la
      // ficha (`Repo.recordarMiFicha`).
      try {
        await ref.read(repoProvider).asegurarSelloMundo(forzar: true).timeout(const Duration(seconds: 10));
      } catch (e) {
        debugPrint('el sello del mundo no llegó a tiempo: $e');
      }

      // LA ARROBA VA DESPUÉS DE LA FICHA, Y SI FALLA NO SE ENTERA NADIE.
      //
      // El orden lo exigen las reglas (la reserva necesita la ficha ya creada),
      // pero además protege lo importante: si esto revienta queda una cuenta
      // SIN arroba —que se vuelve a pedir y se arregla en tres segundos— y no
      // una arroba reservada sin cuenta detrás, que no se arregla sola.
      //
      // Y NO se relanza: el alta no puede caerse por esto. Ya se rompió una vez
      // hoy por un campo de más y nadie podía registrarse.
      // Y la reserva INSISTE, en vez de rendirse al primer no: si la ficha
      // tardó, la reserva llegará antes que ella y el servidor contestará que
      // no la encuentra. Eso no es un fallo, es llegar pronto.
      final r = await ref
          .read(arrobasProvider)
          .reservaConEspera(_arroba.text, intentos: fichaTardo ? 5 : 4);
      if (!r.ok) {
        debugPrint('la arroba no se pudo reservar: ${r.fallo}');
        // Y AHORA SE LE DICE. Antes esto era un `debugPrint` y nada más: la
        // persona entraba, no se enteraba de nada, y se topaba con la puerta
        // del identificador sin saber por qué. Un aviso no arregla la reserva,
        // pero convierte «la app me lo vuelve a pedir» en «no se pudo guardar,
        // te lo pido otra vez», que es lo que de verdad ha pasado.
        //
        // Sigue SIN bloquear el alta: se entra igual, con o sin arroba.
        if (mounted) showToast(context, context.t.arrobaErrorRed);
        // Y como no la tiene, la puerta sí debe volver a preguntársela: se
        // retira el aplazamiento que se puso arriba para cerrar el hueco.
        await ref.read(arrobaPospuestaProvider.notifier).olvidar();
      }
      // AQUÍ NO SE LLAMA A `olvidar()`, aunque la reserva haya ido bien, y es
      // a propósito: probado y visto fallar.
      //
      // Parecía lo limpio —reservada, marca fuera, sin rastro—, pero `olvidar()`
      // apaga la marca EN EL ACTO mientras la arroba recién reservada todavía
      // está de camino a la ficha por el `snapshots()`. O sea que **reabre
      // exactamente la carrera que la marca acaba de cerrar**, y la puerta
      // vuelve a preguntar. Se comprobó con el barrido: con `olvidar()`, "Tu
      // identificador" seguía saliendo justo después del alta.
      //
      // Dejarla puesta no cuesta nada: la puerta ya no se abre porque la ficha
      // trae su arroba, y la marca caduca sola en un día.
    } catch (e) {
      // El motivo se enseña, no solo se dice "no se pudo". Un alta que falla en
      // silencio deja a la persona pulsando un botón que no hace nada, y a
      // quien lo mire después sin saber si fue la red, un permiso o un campo.
      debugPrint('el alta falló: $e');
      if (mounted) {
        showToast(context, '${context.t.profileCreateError} ${_motivo(e)}');
        setState(() => _saving = false);
      }
    }
  }

  /// Lo justo del error para saber por dónde mirar, sin soltar un volcado.
  /// `FirebaseException` la trae ya `firebase_auth` (de ahí salen los códigos
  /// `permission-denied`, `unavailable`…).
  static String _motivo(Object e) {
    if (e is FirebaseException) return '[${e.code}]';
    final t = e.toString();
    return t.length > 80 ? '${t.substring(0, 80)}…' : t;
  }

  /// **PASO 1 · «Confirma tu correo».** La pantalla entera, no un cartel.
  ///
  /// Era un aviso metido encima del formulario, y ahí tenía el peor de los dos
  /// mundos: lo bastante pequeño para no leerse y lo bastante importante para
  /// dejar el botón del final apagado — se rellenaban cuatro campos para
  /// descubrir abajo del todo que no se podía pasar. Como paso propio se lee
  /// solo y no se puede saltar.
  ///
  /// **Sólo la ve quien se dio de alta con correo y contraseña**: con Google o
  /// Apple `_correoPendiente` nunca es cierto (ver `correoSinConfirmar`).
  ///
  /// Los dos botones no son el mismo: **Ya lo he confirmado** es para cuando el
  /// enlace ya se ha abierto —vuelve a preguntarle a Firebase, ver
  /// [_refrescaConfirmacion]— y **Reenviar** para cuando el correo no llegó.
  Widget _pantallaCorreo(BuildContext context) {
    final t = context.t;
    return Scaffold(
      // El papel de moodi, ESCRITO. Igual que en la portada: en el alta no se
      // elige color, y sin esto el tema del sistema en oscuro pintaba una
      // pantalla negra donde el diseño es claro.
      backgroundColor: T.gray50,
      body: SafeArea(
        child: Column(
          children: [
            _cabeceraPasos(paso: 1),
            Expanded(
              child: SingleChildScrollView(
                padding: T.screenPad.add(const EdgeInsets.only(top: T.s2)),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(t.signupEmailTitle, style: T.titleXl),
                    const SizedBox(height: T.s2),
                    Text(t.signupEmailBody, style: T.body.copyWith(color: T.gray500)),
                    const SizedBox(height: T.s6),
                    // El sobre, grande: en un paso propio hay sitio para que la
                    // pantalla diga de qué va sin leer una palabra.
                    Center(
                      child: Container(
                        width: 132,
                        height: 132,
                        decoration: const BoxDecoration(color: T.pinkSoft, shape: BoxShape.circle),
                        child: const Icon(Icons.mail_outline, size: 58, color: T.pinkOn),
                      ),
                    ),
                    const SizedBox(height: T.s6),
                    // LA DIRECCIÓN, grande y sola. Es el único sitio del alta
                    // donde se puede ver que se tecleó con una errata, que es
                    // la causa más común de que el correo "no llegue".
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(T.s4),
                      decoration: BoxDecoration(
                        color: T.white,
                        borderRadius: T.brMd,
                        border: Border.all(color: T.gray200),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(t.signupEmailSentTo, style: T.caption.copyWith(fontSize: 12, fontWeight: FontWeight.w600)),
                          const SizedBox(height: 4),
                          // GRANDE: es lo único que hay que LEER de esta
                          // tarjeta. Una errata en la dirección es la causa
                          // más común de que el correo "no llegue", y en
                          // cuerpo pequeño no se ve.
                          Text(_correo, style: T.heading.copyWith(fontSize: 21, fontWeight: FontWeight.w700)),
                          const SizedBox(height: 4),
                          // «cámbialo» ES UN ENLACE, y es la salida de la
                          // ratonera: si la dirección está mal escrita, esta
                          // pantalla no se pasa nunca sola y sin esto no
                          // habría por dónde salir más que cerrando sesión.
                          Text.rich(
                            TextSpan(
                              style: T.caption,
                              children: spansConEnlaces(
                                t.signupEmailWrong,
                                estiloBase: T.caption,
                                enlaces: {
                                  'cambiar': (t.signupEmailChangeLink, _cambiarDireccion),
                                },
                                estiloEnlace: const TextStyle(color: T.pink, fontWeight: FontWeight.w600),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            // ── SIN BOTÓN DE «YA LO HE CONFIRMADO» (31-ago-2026) ──────────
            //
            // Lo había, y era un botón que se podía pulsar sin haber abierto
            // nada: *«cuando le des, está confirmado»* — parecía que pulsarlo
            // confirmara la cuenta. No lo hacía (siempre preguntó a Firebase, y
            // sin confirmar contestaba que no), pero **lo que una pantalla
            // parece hacer es lo que hace** para quien la usa, y aquí el
            // parecido era justo con la puerta que se está intentando cerrar.
            //
            // Lo que queda es lo que de verdad pasa: la pantalla está mirando
            // —`_relojCorreo` vuelve a preguntar cada 4 s— y salta sola en
            // cuanto el enlace se abre, aunque se abra en otro aparato. No hay
            // que volver aquí ni pulsar nada. La única acción es reenviar, que
            // es la única que sirve para algo.
            Padding(
              padding: T.screenPad.add(const EdgeInsets.only(top: T.s4, bottom: T.s5)),
              child: Column(
                children: [
                  Container(
                    height: 52,
                    decoration: BoxDecoration(color: T.pinkSoft, borderRadius: T.brMd),
                    alignment: Alignment.center,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2.4, color: T.pinkOn),
                        ),
                        const SizedBox(width: T.s3),
                        Text(
                          t.signupEmailWaiting,
                          style: T.label.copyWith(fontSize: 14, color: T.pinkOn),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: T.s4),
                  PulsableConTeclado(
                    onTap: _reenviando ? null : _reenviarConfirmacion,
                    etiqueta: t.signupEmailResend,
                    radio: T.brSm,
                    child: IgnorePointer(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6, horizontal: T.s3),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(t.signupEmailNotArrived, style: T.caption),
                            const SizedBox(width: 6),
                            Text(
                              t.signupEmailResend,
                              style: T.caption.copyWith(
                                color: _reenviando ? T.gray500 : T.pink,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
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

  /// La cabecera de los dos pasos: la flecha de salir y la barra de progreso.
  ///
  /// **La flecha CIERRA LA SESIÓN**, no vuelve atrás — no hay atrás: el alta es
  /// lo primero que hay después de entrar. Sin ella te quedas atrapado si
  /// entraste con la cuenta equivocada, porque al reabrir la app la sesión
  /// sigue viva y aterrizas otra vez aquí.
  ///
  /// Con un solo paso (Google y Apple, que no pasan por el correo) no se pinta
  /// barra: contar "1 de 1" no es contar nada.
  Widget _cabeceraPasos({required int paso}) {
    final total = _huboPasoCorreo ? 2 : 1;
    Widget tramo(bool hecho) => Expanded(
          child: Container(
            height: 4,
            decoration: BoxDecoration(
              color: hecho ? T.pink : T.gray200,
              borderRadius: T.brFull,
            ),
          ),
        );
    return SizedBox(
      height: T.hHeader,
      child: Row(
        children: [
          PulsableConTeclado(
            onTap: _saving
                ? null
                : () async {
                    try {
                      await FirebaseAuth.instance.signOut();
                    } catch (_) {}
                  },
            etiqueta: _kSalir,
            redondo: true,
            child: const IgnorePointer(
              child: SizedBox(
                width: T.touchMin,
                height: T.touchMin,
                child: Icon(Icons.arrow_back_ios_new, size: 20, color: T.ink),
              ),
            ),
          ),
          if (total > 1) ...[
            const SizedBox(width: T.s2),
            tramo(true),
            const SizedBox(width: 6),
            tramo(paso >= 2),
            const SizedBox(width: T.s3),
            Text(context.t.signupStepOf(paso, total), style: T.caption.copyWith(fontWeight: FontWeight.w600)),
          ] else
            const Spacer(),
          const SizedBox(width: T.s5),
        ],
      ),
    );
  }

  /// **CORREGIR LA DIRECCIÓN cuando está mal escrita.**
  ///
  /// Es la salida de la única ratonera que tiene el paso 1: si te equivocaste
  /// al teclear, el correo se fue a una dirección que no es tuya, no va a
  /// llegar nunca, y «Reenviar» lo único que hace es mandarlo otra vez al
  /// mismo sitio equivocado. Sin esto la pantalla no se pasa jamás.
  ///
  /// ── Por qué se REHACE el alta y no se cambia el correo a secas ──────────
  ///
  /// Lo natural sería `updateEmail` y volver a mandarlo. **No existe**:
  /// `firebase_auth` 6.x lo retiró y sólo deja `verifyBeforeUpdateEmail`, que
  /// no sirve aquí por dos motivos, y cada uno basta:
  ///
  ///  · el correo lo manda FIREBASE, desde `noreply@…firebaseapp.com` — que es
  ///    justo el remitente que el dueño cortó (ver `mandaVerificacionDeCorreo`,
  ///    que existe para que salga de `support@bemoodi.com`);
  ///  · su enlace llega con `mode=verifyAndChangeEmail`, y nuestra página de
  ///    acciones (`panel/fijos/accion.html`) sólo entiende `verifyEmail` y
  ///    `resetPassword`. O sea que el enlace acabaría en una página que no
  ///    sabe qué hacer con él.
  ///
  /// Así que se hace lo honesto: **se deshace esta cuenta y se empieza otra
  /// vez**. No se pierde nada —una cuenta sin confirmar no tiene ficha, ni
  /// arroba, ni nada dentro— y la dirección mal escrita queda libre en vez de
  /// quedarse ocupada para siempre por una cuenta fantasma. El precio es tener
  /// que volver a escribir la contraseña, y se dice antes de hacerlo.
  ///
  /// Si el borrado falla se sale igual (`signOut`): lo que no puede pasar es
  /// que tocar la salida te deje donde estabas.
  Future<void> _cambiarDireccion() async {
    final t = context.t;
    final seguir = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: T.white,
        title: Text(t.signupChangeEmailTitle, style: T.heading),
        content: Text(t.signupChangeEmailBody, style: T.caption),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(t.commonCancel, style: T.label.copyWith(color: T.gray500)),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(t.signupChangeEmailCta, style: T.label.copyWith(color: T.pink)),
          ),
        ],
      ),
    );
    if (seguir != true || !mounted) return;

    // El reloj primero: si se queda vivo seguirá preguntando por una sesión
    // que ya no existe y llenando el registro de errores.
    _relojCorreo?.cancel();
    try {
      // `delete()` sin volver a pedir la contraseña: la sesión es de hace un
      // momento, que es lo que Firebase exige para las operaciones sensibles.
      await FirebaseAuth.instance.currentUser?.delete();
    } catch (e) {
      debugPrint('no se pudo borrar la cuenta sin confirmar: $e');
      try {
        await FirebaseAuth.instance.signOut();
      } catch (e2) {
        debugPrint('tampoco se pudo cerrar la sesión: $e2');
        if (mounted) showToast(context, t.signupChangeEmailFailed);
        return;
      }
    }
    // No se navega a ningún sitio: `authStateChanges` se lleva esta pantalla
    // por delante y deja la portada, que es de donde se vuelve a empezar.
  }

  /// **El aviso de vuelta es el mismo pase lo que pase**, igual que en el de
  /// recuperar la contraseña: el servidor no dice si la cuenta existe y aquí
  /// tampoco se traduce ningún fallo a algo que lo delate.
  Future<void> _reenviarConfirmacion() async {
    if (_reenviando) return;
    setState(() => _reenviando = true);
    try {
      await mandaVerificacionDeCorreo(_correo);
    } catch (e) {
      debugPrint('reenviar confirmación falló: $e');
    }
    if (!mounted) return;
    setState(() => _reenviando = false);
    showToast(context, context.t.signupEmailResent);
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final b = _birth;

    // ── EL ALTA SON DOS PASOS ──────────────────────────────────────────────
    //
    // Confirmar el correo primero, y luego quién eres. No es un formulario con
    // un aviso encima: mientras el correo no esté confirmado, el formulario NO
    // EXISTE. Se rellenaba entero para descubrir al final —en el "Te falta:"
    // de debajo del botón— que no se podía pasar.
    if (_correoPendiente) return _pantallaCorreo(context);

    return Scaffold(
      backgroundColor: T.gray50,
      body: SafeArea(
        child: Column(
          children: [
            _cabeceraPasos(paso: 2),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.only(bottom: T.s6),
                children: [
                  // FUERA LA CABECERA DE COLOR CON LA FOTO (31-ago-2026, el
                  // dueño: *«no me gusta ese cuadro verde»*, *«quita foto de
                  // perfil y descripción, eso ya lo pondrán dentro»*).
                  //
                  // Era media pantalla de un color sacado del uid, con el
                  // círculo de la foto encima. La idea era "tu perfil
                  // llenándose", pero lo que pedía —una foto y una
                  // descripción— es justo lo que nadie tiene decidido ANTES de
                  // haber visto la app: las dos se ponen dentro, en Editar
                  // perfil. Aquí queda lo imprescindible para existir.
                  //
                  // El color personal NO se ha ido: se sigue guardando en el
                  // alta (`_color`, derivado del uid) y manda en la cabecera
                  // del perfil de verdad. Lo que se ha ido es enseñarlo aquí.
                  Padding(
                    padding: T.screenPad,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(t.signupWhoTitle, style: T.titleXl),
                        const SizedBox(height: 6),
                        Text(t.signupWhoSubtitle, style: T.body.copyWith(color: T.gray500)),
                        // El correo que se acaba de confirmar, a la vista: es
                        // el paso que ya está cerrado, y verlo cerrado explica
                        // por qué aquí ya no hay ningún aviso.
                        if (_huboPasoCorreo) ...[
                          const SizedBox(height: T.s4),
                          Container(
                            height: 44,
                            padding: const EdgeInsets.symmetric(horizontal: T.s3),
                            decoration: BoxDecoration(
                              color: T.white,
                              borderRadius: T.brSm,
                              border: Border.all(color: T.gray200),
                            ),
                            child: Row(
                              children: [
                                const Icon(Icons.check_circle_outline, size: 18, color: T.ok),
                                const SizedBox(width: T.s2),
                                Expanded(
                                  child: Text(
                                    _correo,
                                    style: T.caption,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                Text(
                                  t.signupEmailConfirmed,
                                  style: T.caption.copyWith(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: T.ok,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                const SizedBox(height: T.s6),
                Padding(
                  padding: T.screenPad,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      MField(
                        controller: _name,
                        // CON ETIQUETA ENCIMA, como el identificador y la
                        // fecha. Sólo con la marca de agua, el nombre que trae
                        // el proveedor la tapa y el campo se queda sin nombre:
                        // una caja con "Marta Ruiz" dentro y nada que diga qué
                        // es.
                        label: t.profileNameHint,
                        hint: t.profileNameHint,
                        onChanged: (v) {
                          // El campo no deja pasar de `kNombreMax`: es lo que
                          // acepta el servidor, y llegar al botón con un nombre
                          // que la regla va a rechazar es no poder entrar.
                          if (v != _recorta(v)) {
                            final corto = _recorta(v);
                            _name.value = TextEditingValue(
                              text: corto,
                              selection: TextSelection.collapsed(offset: corto.length),
                            );
                          }
                          setState(() {});
                        },
                      ),
                      // (Aquí iba «Lo hemos traído de tu cuenta, cámbialo si
                      // quieres». Retirado: el nombre YA SE VE escrito en el
                      // campo y en la cabecera de arriba, así que la frase no
                      // añadía nada que no estuviera delante.)
                      const SizedBox(height: T.s3),
                      // La arroba. `miUid` va nulo a propósito: aquí todavía no
                      // hay ficha, así que "ya es tuya" no existe como caso.
                      CampoArroba(
                        controller: _arroba,
                        onEstado: (e) => setState(() => _estadoArroba = e),
                        // Sin el párrafo de «es único en moodi y sirve para
                        // que te encuentren sin confusiones»: son dos líneas
                        // explicando lo que la palabra «identificador» y el
                        // `@` ya dicen. Los avisos de estado —«ya está
                        // cogida», «libre»— se quedan: ésos no son ayuda, son
                        // la respuesta a lo que acabas de escribir.
                        mostrarAyuda: false,
                      ),
                      const SizedBox(height: T.s3),
                      // La fecha se puede TECLEAR o elegir en el calendario, y
                      // las dos tienen que acabar en lo mismo. Antes sólo valía
                      // el calendario: se podía escribir dentro, se veía la
                      // fecha puesta, `_birth` seguía nula y "Entrar" seguía
                      // apagado sin decir por qué.
                      Focus(
                        onKeyEvent: (nodo, ev) {
                          if (ev is! KeyDownEvent) return KeyEventResult.ignored;
                          final k = ev.logicalKey;
                          if (k == LogicalKeyboardKey.enter ||
                              k == LogicalKeyboardKey.numpadEnter ||
                              k == LogicalKeyboardKey.space) {
                            // Se llegó aquí con el TECLADO —esto es un
                            // `onKeyEvent`—, así que el calendario abre por el
                            // cuadro de texto. Ver `_pickDate`.
                            _pickDate(desdeTeclado: true);
                            return KeyEventResult.handled;
                          }
                          return KeyEventResult.ignored;
                        },
                        child: Builder(
                          builder: (context) => Container(
                            decoration: BoxDecoration(
                              borderRadius: T.brSm,
                              border: Border.all(
                                color: Focus.of(context).hasFocus ? T.pink : Colors.transparent,
                                width: 2,
                              ),
                            ),
                            child: MField(
                              label: t.profileBirthDateHint,
                              hint: t.profileBirthDateHint,
                              value: b == null
                                  ? t.profileBirthDateHint
                                  : '${b.day.toString().padLeft(2, '0')}/${b.month.toString().padLeft(2, '0')}/${b.year}',
                              // La edad, PEGADA A LA DERECHA y en gris, no
                              // colgando de la fecha con un punto en medio.
                              // Es la lectura de lo que se acaba de escribir
                              // —un año mal tecleado canta en "25 años", no en
                              // el "1998"— y leyéndose aparte se ve que es
                              // eso, un resultado, y no parte de la fecha.
                              sufijo: b == null
                                  ? null
                                  : Text(
                                      t.personAgeYears(_edad(b)),
                                      style: T.caption.copyWith(color: T.gray500),
                                    ),
                              enabled: b != null,
                              onTap: _pickDate,
                            ),
                          ),
                        ),
                      ),
                      // Debajo de la fecha, lo que esa fecha significa. Por
                      // debajo de 14 no se puede entrar y se DICE (el botón
                      // apagado sin más es un error silencioso); de 14 a 17 se
                      // avisa de que se entra al espacio de los menores, con
                      // el perfil privado de serie.
                      if (b != null && edadEn(b) < kEdadMinima) ...[
                        const SizedBox(height: T.s2),
                        Text(t.profileUnder14, style: T.caption.copyWith(color: T.danger)),
                      ] else if (b != null && edadEn(b) < kMayoriaEdad) ...[
                        const SizedBox(height: T.s2),
                        Text(t.profileMinorNotice, style: T.caption.copyWith(color: T.gray500)),
                      ],
                      const SizedBox(height: T.s5),
                      // LA CASILLA ENTRA EN EL RECORRIDO DEL TABULADOR, y no es
                      // un detalle de accesibilidad menor: sin ella el alta no
                      // se puede terminar sin ratón, y el alta es la ÚNICA
                      // puerta de entrada a la app. Era un `GestureDetector` a
                      // secas, que responde al dedo y al ratón y a nada más.
                      //
                      // El toque sigue cogiendo la FILA ENTERA (`opaque`): el
                      // cuadradito son 22 px y nadie apunta ahí.
                      //
                      // SIN `etiqueta`: dentro van los enlaces a los Términos y
                      // a la Política de privacidad, que se anuncian y se pulsan
                      // por su cuenta. Metiéndolos en un `Semantics` de una sola
                      // pieza desaparecían del árbol — dejaban de existir para
                      // un lector de pantalla y para el QA. Aquí sólo se añade
                      // el foco de teclado.
                      PulsableConTeclado(
                        onTap: () => setState(() => _consent = !_consent),
                        seleccionado: _consent,
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              width: 22,
                              height: 22,
                              decoration: BoxDecoration(
                                color: _consent ? T.pink : T.white,
                                borderRadius: BorderRadius.circular(7),
                                border: Border.all(color: _consent ? T.pink : T.gray200, width: 1.5),
                              ),
                              child: _consent ? const Icon(Icons.check, size: 15, color: T.white) : null,
                            ),
                            const SizedBox(width: T.s3),
                            Expanded(
                              child: Text.rich(
                                TextSpan(
                                  style: T.caption.copyWith(color: T.gray700),
                                  children: spansConEnlaces(
                                    t.profileConsentNotice,
                                    estiloBase: T.caption.copyWith(color: T.gray700),
                                    enlaces: {
                                      'terms': (t.legalTermsLink, () => abrirLegal(context, privacidad: false)),
                                      'privacy': (t.legalPrivacyLink, () => abrirLegal(context, privacidad: true)),
                                    },
                                    estiloEnlace: const TextStyle(color: T.pink, fontWeight: FontWeight.w600),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                ],
              ),
            ),
            Padding(
              padding: T.screenPad.add(const EdgeInsets.only(bottom: T.s4)),
              child: Column(
              children: [
                // "Entrar" también se alcanza con el tabulador. `PrimaryButton`
                // es otro `GestureDetector`: llegar hasta aquí con el teclado y
                // no poder pulsarlo sería quedarse en la puerta con la llave en
                // la mano. Apagado NO coge foco, que es lo correcto: si no se
                // puede pulsar, no debería pararse ahí el tabulador.
                PulsableConTeclado(
                  onTap: _valid && !_saving ? _submit : null,
                  etiqueta: t.profileCreateSubmit,
                  radio: T.brMd,
                  // `IgnorePointer` y NO "el de dentro con un onTap vacío": en
                  // Flutter el `GestureDetector` de DENTRO gana el toque, así
                  // que con un vacío ahí el botón dejaría de funcionar con el
                  // ratón. `onTap` sigue puesto porque `PrimaryButton` decide
                  // por él si se pinta encendido o apagado.
                  child: IgnorePointer(
                    child: PrimaryButton(
                      t.profileCreateSubmit,
                      loading: _saving,
                      onTap: _valid ? () {} : null,
                    ),
                  ),
                ),
                // Un botón apagado sin motivo es lo que hace que la gente se
                // quede mirando la pantalla sin saber qué le falta.
                if (!_valid && !_saving) ...[
                  const SizedBox(height: 8),
                  Text(
                    t.profileMissing(_faltan.join(' · ')),
                    textAlign: TextAlign.center,
                    style: T.caption.copyWith(fontSize: 12),
                  ),
                ],
              ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Los años que tiene alguien nacido en [b]. Es lo que se enseña bajo el
  /// nombre en cuanto se elige la fecha: parte de "verlo aparecer".
  static int _edad(DateTime b) {
    final h = DateTime.now();
    var e = h.year - b.year;
    if (h.month < b.month || (h.month == b.month && h.day < b.day)) e -= 1;
    return e;
  }
}

/// S02b · **Elige tu identificador** — sólo para las cuentas que ya existían.
///
/// La arroba llegó después que ellas, así que hay gente dentro de la app sin
/// una. Esta pantalla se la pide UNA vez, al entrar, y no se puede saltar.
///
/// ── Por qué se pide y no se genera ───────────────────────────────────────────
/// Un guion podría sacarla del nombre y ahorrarse la pantalla. Se ha decidido
/// que no, por dos motivos y el segundo es el que manda:
///
///  · una arroba es tu identidad, y ponértela otro no es ponértela;
///  · **te ocuparía la buena**. Las arrobas se comparan por su esqueleto
///    (`claveArroba`: las confusiones visuales se colapsan), así que si el
///    guion te pone `@pau.olive` ya no puedes coger `@pauolivee` — para el
///    sistema son la misma, y la tendrías cogida tú mismo sin haberla elegido.
///
/// Se elige en tres segundos: el campo llega con una propuesta escrita.
///
/// ── Y no puede dejar a nadie encerrado ───────────────────────────────────────
/// No hay salida, pero tampoco hay callejón: si la reserva falla —porque otro
/// la cogió entre medias, o porque se cayó la red— se dice y se puede volver a
/// intentar. Lo que no se hace es tragarse el error y quedarse en la pantalla
/// sin explicación, que es como se pierden las tardes.
class ElegirArrobaScreen extends ConsumerStatefulWidget {
  const ElegirArrobaScreen({super.key, required this.nombre, required this.uid});

  final String nombre, uid;

  @override
  ConsumerState<ElegirArrobaScreen> createState() => _ElegirArrobaScreenState();
}

class _ElegirArrobaScreenState extends ConsumerState<ElegirArrobaScreen> {
  late final TextEditingController _arroba =
      TextEditingController(text: proponArroba(widget.nombre));
  EstadoCampoArroba _estado = EstadoCampoArroba.vacio;
  bool _guardando = false;
  String? _error;

  @override
  void dispose() {
    _arroba.dispose();
    super.dispose();
  }

  Future<void> _guardar() async {
    setState(() { _guardando = true; _error = null; });
    final r = await ref.read(arrobasProvider).reserva(_arroba.text);
    if (!mounted) return;
    if (r.ok) {
      // No hay que navegar: `meProvider` emite la ficha con su arroba y el
      // portero (`_Gate`) deja pasar solo. Navegar aquí a mano sería una
      // segunda verdad sobre dónde estás.
      await ref.read(arrobaPospuestaProvider.notifier).olvidar();
      // Y AQUÍ HACE FALTA MIRAR `mounted` OTRA VEZ. Al reservar, la ficha emite
      // con su arroba y el portero cambia a la Home: esta pantalla puede estar
      // ya destruida cuando vuelve el `await`, y un `setState` sobre un widget
      // muerto revienta. Lo que se pierde si eso pasa es nada — el aspa de
      // «guardando» se va con la pantalla.
      if (!mounted) return;
      setState(() => _guardando = false);
      return;
    }
    setState(() {
      _guardando = false;
      _error = switch (r.fallo) {
        FalloReserva.cogida => context.t.arrobaCogida,
        FalloReserva.red => context.t.arrobaErrorRed,
        _ => context.t.arrobaErrorRed,
      };
    });
  }

  @override
  Widget build(BuildContext context) {
    final tx = context.t;
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: T.screenPad,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Spacer(flex: 2),
              Text(tx.arrobaLabel, style: T.titleXl, textAlign: TextAlign.center),
              const SizedBox(height: T.s3),
              Text(tx.arrobaAyuda,
                  textAlign: TextAlign.center, style: T.body.copyWith(color: T.gray500)),
              const SizedBox(height: T.s6),
              CampoArroba(
                controller: _arroba,
                miUid: widget.uid,
                autofocus: true,
                // El título de la pantalla YA dice «Tu identificador», en
                // grande. La etiqueta del campo lo repetía tres líneas más
                // abajo en pequeño.
                mostrarLabel: false,
                // Para que, si la suya está cogida, pueda ofrecerle otras
                // sacadas de su propio nombre en vez de dejarla en blanco.
                nombre: widget.nombre,
                onEstado: (e) => setState(() => _estado = e),
              ),
              if (_error != null) ...[
                const SizedBox(height: T.s3),
                Text(_error!, style: T.caption.copyWith(color: T.danger), textAlign: TextAlign.center),
              ],
              const Spacer(flex: 3),
              PulsableConTeclado(
                onTap: _estado == EstadoCampoArroba.libre && !_guardando ? _guardar : null,
                etiqueta: _kGuardarArroba,
                radio: T.brMd,
                child: IgnorePointer(
                  child: PrimaryButton(
                    _kGuardarArroba,
                    loading: _guardando,
                    onTap: _estado == EstadoCampoArroba.libre ? () {} : null,
                  ),
                ),
              ),
              const SizedBox(height: T.s3),
              // ── LA SALIDA ────────────────────────────────────────────────
              //
              // Esta pantalla estaba SIN salida a propósito, y por eso hubo que
              // ponerle una: el botón de arriba sólo se enciende con el campo
              // en «Libre», y para saber si está libre hay que preguntárselo al
              // servidor. Si esa pregunta no se puede hacer —la red, el
              // servidor, un fallo nuestro— el campo nunca llega a «Libre», el
              // botón nunca se enciende y la persona se queda fuera de su
              // propia app, sin poder ni cerrar sesión. Pasó hoy.
              //
              // No es renunciar a pedir la arroba: es volver a pedirla dentro
              // de un día (ver `core/arroba_pospuesta.dart`) en vez de exigirla
              // en este instante o nunca. Y va SIEMPRE activo, pase lo que pase
              // con el campo — un botón de emergencia que se apaga cuando hay
              // problemas no es un botón de emergencia.
              PulsableConTeclado(
                onTap: _guardando ? null : _masTarde,
                etiqueta: tx.arrobaMasTarde,
                radio: T.brMd,
                child: IgnorePointer(
                  child: GhostButton(tx.arrobaMasTarde, onTap: () {}),
                ),
              ),
              const SizedBox(height: T.s8),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _masTarde() async {
    await ref.read(arrobaPospuestaProvider.notifier).posponer();
    // No se navega: al cambiar el provider, el portero (`_Gate`) deja pasar
    // solo. Misma razón que en `_guardar`.
  }
}

/// S03 · Priming de ubicación. Sin salida "Ahora no": la reciprocidad es
/// obligatoria — sin ubicación no ves a nadie ni apareces.
class LocationPrimingScreen extends ConsumerStatefulWidget {
  const LocationPrimingScreen({super.key});

  @override
  ConsumerState<LocationPrimingScreen> createState() => _LocationPrimingScreenState();
}

class _LocationPrimingScreenState extends ConsumerState<LocationPrimingScreen> {
  @override
  Widget build(BuildContext context) {
    final state = ref.watch(locationProvider);
    return Padding(
      padding: T.screenPad,
      child: Column(
        children: [
          const Spacer(flex: 2),
          const _PulseGraphic(),
          const SizedBox(height: T.s8),
          Text(context.t.locationTitle, style: T.titleXl, textAlign: TextAlign.center),
          const SizedBox(height: T.s3),
          Text(
            context.t.locationBody,
            textAlign: TextAlign.center,
            style: T.body.copyWith(color: T.gray500),
          ),
          const Spacer(flex: 3),
          PrimaryButton(
            context.t.locationAllow,
            loading: state == LocState.asking,
            onTap: () => ref.read(locationProvider.notifier).request(),
          ),
          const SizedBox(height: T.s4),
          Text(
            state == LocState.denied ? context.t.locationDenied : context.t.locationHint,
            textAlign: TextAlign.center,
            style: T.caption.copyWith(color: state == LocState.denied ? T.danger : T.gray500),
          ),
          const SizedBox(height: T.s8),
        ],
      ),
    );
  }
}

class _PulseGraphic extends StatefulWidget {
  const _PulseGraphic();

  @override
  State<_PulseGraphic> createState() => _PulseGraphicState();
}

class _PulseGraphicState extends State<_PulseGraphic> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(seconds: 2))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    Widget ring(double d) => Container(
          width: d,
          height: d,
          decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: T.gray200)),
        );
    return SizedBox(
      width: 180,
      height: 180,
      child: Stack(
        alignment: Alignment.center,
        children: [
          ring(180),
          ring(124),
          ring(68),
          AnimatedBuilder(
            animation: _c,
            builder: (_, _) => Opacity(
              opacity: (0.55 * (1 - _c.value)).clamp(0.0, 1.0),
              child: Transform.scale(
                scale: 0.5 + _c.value * 0.5,
                child: Container(
                  width: 180,
                  height: 180,
                  decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: T.pink, width: 2)),
                ),
              ),
            ),
          ),
          Container(width: 20, height: 20, decoration: const BoxDecoration(color: T.pink, shape: BoxShape.circle)),
        ],
      ),
    );
  }
}

/// S04 · Priming de notificaciones. Aquí sí hay salida: los avisos son
/// opcionales, la ubicación no.
class NotifPrimingScreen extends ConsumerWidget {
  const NotifPrimingScreen({super.key, required this.onDone});

  final VoidCallback onDone;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: T.screenPad,
          child: Column(
            children: [
              const Spacer(flex: 2),
              Container(
                width: 96,
                height: 96,
                decoration: const BoxDecoration(color: T.pinkSoft, shape: BoxShape.circle),
                child: const Icon(Icons.notifications_none, size: 42, color: T.pink),
              ),
              const SizedBox(height: T.s6),
              Text(context.t.notifPrimingTitle, style: T.titleXl, textAlign: TextAlign.center),
              const SizedBox(height: T.s3),
              Text(
                context.t.notifPrimingBody,
                textAlign: TextAlign.center,
                style: T.body.copyWith(color: T.gray500),
              ),
              const Spacer(flex: 3),
              PrimaryButton(context.t.notifPrimingAllow, onTap: onDone),
              const SizedBox(height: T.s4),
              GestureDetector(
                onTap: onDone,
                child: Text(context.t.notifPrimingSkip, style: T.label.copyWith(color: T.gray700)),
              ),
              const SizedBox(height: T.s8),
            ],
          ),
        ),
      ),
    );
  }
}


/// **La pantalla de correo y contraseña**, una por modo.
///
/// Nació como una hoja por abajo con un enlace que la convertía de «entrar» en
/// «crear cuenta». El dueño lo cortó: *«para la página de registro y login
/// quiero una pantalla para cada»*. Y es mejor así — media pantalla con un
/// enlace que la cambia de significado es donde se pierde quien no está seguro
/// de si ya tiene cuenta.
///
/// Sigue habiendo una sola clase y no dos: lo único que cambia entre entrar y
/// registrarse son el título, el botón y a qué función de `core/sesion.dart`
/// se llama. Dos clases con el 90 % del código repetido se desincronizan a la
/// tercera semana.
class _PantallaCorreo extends StatefulWidget {
  const _PantallaCorreo({required this.creando});

  /// `true` = crear cuenta. `false` = entrar.
  final bool creando;

  @override
  State<_PantallaCorreo> createState() => _PantallaCorreoState();
}

class _PantallaCorreoState extends State<_PantallaCorreo> {
  final _correo = TextEditingController();
  final _clave = TextEditingController();

  /// **La contraseña, repetida.** Sólo al CREAR cuenta.
  ///
  /// No es burocracia: aquí no hay «he olvidado la contraseña» que valga si el
  /// correo está mal escrito o si la contraseña se tecleó con una errata — la
  /// cuenta queda creada con algo que nadie sabe, y la siguiente vez no se
  /// puede entrar ni recuperar. Un campo más ahora evita una cuenta perdida
  /// para siempre.
  ///
  /// Al ENTRAR no se pide, obviamente: ahí la contraseña ya existe y una
  /// errata sólo cuesta un intento.
  final _clave2 = TextEditingController();
  bool _cargando = false;
  bool _verClave = false;
  String? _error;

  @override
  void dispose() {
    _correo.dispose();
    _clave.dispose();
    _clave2.dispose();
    super.dispose();
  }

  /// Las dos escritas y distintas: es lo que enciende el aviso. Mientras la
  /// segunda esté a medias no se dice nada — regañar mientras se teclea es
  /// ruido.
  bool get _desiguales =>
      widget.creando && _clave2.text.isNotEmpty && _clave2.text != _clave.text;

  bool get _vale {
    final base = _correo.text.contains('@') &&
        _correo.text.contains('.') &&
        _clave.text.length >= 6;
    if (!widget.creando) return base;
    return base && _clave2.text == _clave.text;
  }

  Future<void> _enviar() async {
    if (!_vale || _cargando) return;
    setState(() {
      _cargando = true;
      _error = null;
    });
    try {
      if (widget.creando) {
        await registrarConCorreo(_correo.text, _clave.text);
      } else {
        await entrarConCorreo(_correo.text, _clave.text);
      }
      // **Hay que SALIR de esta ruta.** Cuando esto era una hoja por abajo,
      // bastaba con no hacer nada: al cambiar la sesión, el portero de la app
      // cambiaba la pantalla de debajo y la hoja se iba con ella. Ahora es una
      // ruta EMPUJADA, así que se queda encima del árbol nuevo: el portero
      // pone detrás la pantalla que toca y el usuario sigue viendo esto, con
      // la rueda girando para siempre. Se vio en la primera prueba: la cuenta
      // se creaba de verdad en el servidor y la pantalla no se movía.
      //
      // `popUntil` hasta la primera ruta y no un `pop` a secas: da igual si se
      // llegó aquí desde la bienvenida o cambiando de modo a mitad.
      if (mounted) Navigator.of(context).popUntil((r) => r.isFirst);
    } catch (e) {
      debugPrint('correo (${widget.creando ? 'alta' : 'entrada'}) falló: $e');
      if (mounted) {
        setState(() {
          _error = motivoDeCorreo(e);
          _cargando = false;
        });
      }
    }
  }

  /// Un campo con la etiqueta ARRIBA y el texto debajo, no un `TextField` con
  /// `labelText` flotante: así la caja mide siempre lo mismo esté vacía o
  /// llena, y la pantalla no da un salto al escribir la primera letra.
  Widget _campo({
    required String etiqueta,
    required TextEditingController control,
    required bool clave,
    bool autofoco = false,
    TextInputType? teclado,
    List<String>? autorrelleno,
    TextInputAction accion = TextInputAction.next,
    VoidCallback? alEnviar,
  }) {
    return Container(
      height: 64,
      padding: const EdgeInsets.symmetric(horizontal: T.s4),
      decoration: BoxDecoration(
        color: T.white,
        borderRadius: T.brMd,
        border: Border.all(color: T.gray200, width: 1.5),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(etiqueta, style: T.caption.copyWith(fontSize: 12)),
                SizedBox(
                  height: 24,
                  child: TextField(
                    controller: control,
                    autofocus: autofoco,
                    // El ojo vale para las dos contraseñas a la vez: si se
                  // tapan por separado, comparar a ciegas es exactamente el
                  // problema que este campo venía a resolver.
                  obscureText: clave && !_verClave,
                    keyboardType: teclado,
                    autofillHints: autorrelleno,
                    textInputAction: accion,
                    style: T.body,
                    onChanged: (_) => setState(() {}),
                    onSubmitted: (_) => alEnviar?.call(),
                    decoration: const InputDecoration(
                      isDense: true,
                      contentPadding: EdgeInsets.zero,
                      border: InputBorder.none,
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (clave)
            GestureDetector(
              onTap: () => setState(() => _verClave = !_verClave),
              behavior: HitTestBehavior.opaque,
              child: Padding(
                padding: const EdgeInsets.only(left: T.s3),
                child: Icon(
                  _verClave ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                  size: 20,
                  color: T.gray500,
                ),
              ),
            ),
        ],
      ),
    );
  }

  /// **El enlace de «¿Has olvidado la contraseña?».**
  ///
  /// Usa el correo que ya está escrito arriba en vez de abrir otra pantalla a
  /// pedirlo: quien toca esto acaba de intentar entrar, así que lo tiene
  /// puesto. Si está vacío, se le dice — y no se abre nada.
  ///
  /// El aviso de vuelta es **el mismo exista la cuenta o no**: ver
  /// `olvideLaContrasena` en `core/sesion.dart`.
  Future<void> _olvide() async {
    final correo = _correo.text.trim();
    if (!correo.contains('@') || !correo.contains('.')) {
      setState(() => _error = _kEscribeCorreo);
      return;
    }
    setState(() {
      _cargando = true;
      _error = null;
    });
    try {
      await olvideLaContrasena(correo);
      if (mounted) showToast(context, _kCorreoEnviado);
    } catch (e) {
      debugPrint('recuperar contraseña falló: $e');
      if (mounted) setState(() => _error = motivoDeCorreo(e));
    } finally {
      if (mounted) setState(() => _cargando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final crear = widget.creando;
    return Scaffold(
      // El mismo papel que la puerta, escrito y no heredado del tema.
      backgroundColor: T.gray50,
      appBar: AppBar(
        backgroundColor: T.gray50,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new, size: 20, color: T.ink),
          onPressed: () => Navigator.of(context).maybePop(),
        ),
      ),
      body: SafeArea(
        top: false,
        child: Padding(
          padding: T.screenPad,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: Text(crear ? _kCrearCuenta : _kEntrar, style: T.titleXl),
              ),
              const SizedBox(height: T.s2),
              Align(
                alignment: Alignment.centerLeft,
                child: Text(crear ? _kCrearSub : _kEntrarSub, style: T.body.copyWith(color: T.gray500)),
              ),
              const SizedBox(height: T.s8),
              _campo(
                etiqueta: _kCorreo,
                control: _correo,
                clave: false,
                autofoco: true,
                teclado: TextInputType.emailAddress,
                autorrelleno: const [AutofillHints.email],
              ),
              const SizedBox(height: T.s3),
              _campo(
                etiqueta: _kClave,
                control: _clave,
                clave: true,
                autorrelleno: const [AutofillHints.newPassword],
                accion: crear ? TextInputAction.next : TextInputAction.done,
                alEnviar: crear ? null : _enviar,
              ),
              if (crear) ...[
                const SizedBox(height: T.s3),
                _campo(
                  etiqueta: _kRepite,
                  control: _clave2,
                  clave: true,
                  autorrelleno: const [AutofillHints.newPassword],
                  accion: TextInputAction.done,
                  alEnviar: _enviar,
                ),
              ],
              const SizedBox(height: T.s3),
              Align(
                alignment: crear ? Alignment.centerLeft : Alignment.centerRight,
                child: crear
                    ? Text(
                        _desiguales ? _kNoCoinciden : _kMinimo,
                        style: T.caption.copyWith(color: _desiguales ? T.pink : T.gray500),
                      )
                    : Semantics(
                        button: true,
                        label: _kOlvide,
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: _cargando ? null : _olvide,
                          // Ocho píxeles de aire alrededor: el texto mide 18 de
                          // alto y un dedo son cuarenta y cuatro.
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: T.s3, horizontal: T.s1),
                            child: Text(_kOlvide, style: T.caption.copyWith(color: T.pink)),
                          ),
                        ),
                      ),
              ),
              if (_error != null) ...[
                const SizedBox(height: T.s3),
                Text(_error!, style: T.caption.copyWith(color: T.pink)),
              ],
              const SizedBox(height: T.s6),
              _ProviderButton(
                label: crear ? _kCrearCuenta : _kEntrar,
                background: _vale ? T.pink : T.gray200,
                foreground: T.white,
                loading: _cargando,
                onTap: _vale && !_cargando ? _enviar : null,
              ),
              const Spacer(),
              // El camino contrario, siempre a la vista y siempre abajo: quien
              // se equivocó de puerta la encuentra sin volver atrás.
              Semantics(
                button: true,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: _cargando
                      ? null
                      : () => Navigator.of(context).pushReplacement(MaterialPageRoute(
                            builder: (_) => _PantallaCorreo(creando: !crear),
                          )),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: T.s5),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(crear ? _kYaTengo : _kNoTengoCuenta,
                            style: T.body.copyWith(color: T.gray500)),
                        const SizedBox(width: T.s1 + 2),
                        Text(crear ? _kEntrar : _kCrearCuenta,
                            style: T.label.copyWith(color: T.pink)),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
