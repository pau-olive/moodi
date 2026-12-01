import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_ca.dart';
import 'app_localizations_en.dart';
import 'app_localizations_es.dart';
import 'app_localizations_fr.dart';
import 'app_localizations_it.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('ca'),
    Locale('en'),
    Locale('es'),
    Locale('fr'),
    Locale('it'),
  ];

  /// Nombre de la app. Es marca: NO se traduce en ningún idioma.
  ///
  /// In es, this message translates to:
  /// **'moodi'**
  String get appTitle;

  /// Pantalla de arranque cuando Firebase o la sesión fallan. {error} es el mensaje técnico, no traducible.
  ///
  /// In es, this message translates to:
  /// **'No se pudo iniciar.\n{error}'**
  String splashError(String error);

  /// Botón de cancelar, en hojas y diálogos.
  ///
  /// In es, this message translates to:
  /// **'Cancelar'**
  String get commonCancel;

  /// Botón de aceptar una solicitud de mood entrante.
  ///
  /// In es, this message translates to:
  /// **'Aceptar'**
  String get commonAccept;

  /// Botón de ignorar una solicitud de mood entrante. No avisa a la otra persona.
  ///
  /// In es, this message translates to:
  /// **'Ignorar'**
  String get commonIgnore;

  /// Botón de guardar en Editar perfil.
  ///
  /// In es, this message translates to:
  /// **'Guardar cambios'**
  String get commonSave;

  /// Botón para abrir la conversación con alguien.
  ///
  /// In es, this message translates to:
  /// **'Enviar mensaje'**
  String get commonSendMessage;

  /// Botón rojo de borrar una foto en el visor.
  ///
  /// In es, this message translates to:
  /// **'Eliminar'**
  String get commonDelete;

  /// Etiqueta de accesibilidad de la X que cierra la pantalla de solicitud aceptada.
  ///
  /// In es, this message translates to:
  /// **'Cerrar'**
  String get commonClose;

  /// Distancia en metros suelta (extremos del deslizador, valor del filtro). Se traduce por si algún idioma cambia el separador.
  ///
  /// In es, this message translates to:
  /// **'{meters} m'**
  String commonMeters(int meters);

  /// Pestaña 1 de la barra inferior. Anglicismo aceptado en el tono de la app.
  ///
  /// In es, this message translates to:
  /// **'Home'**
  String get navHome;

  /// Pestaña 2: la gente que tienes al lado ahora mismo.
  ///
  /// In es, this message translates to:
  /// **'Cerca'**
  String get navNearby;

  /// Pestaña 4: las conversaciones abiertas.
  ///
  /// In es, this message translates to:
  /// **'Chat'**
  String get navChats;

  /// Pestaña 5: tu perfil.
  ///
  /// In es, this message translates to:
  /// **'Perfil'**
  String get navProfile;

  /// Día de la semana. Se usa en la píldora de Home y en la bandeja de corazones. Con mayúscula inicial: en algún sitio se pinta en mayúsculas enteras y en otro dentro de una frase.
  ///
  /// In es, this message translates to:
  /// **'Lunes'**
  String get weekdayMonday;

  /// Día de la semana. Ver weekdayMonday.
  ///
  /// In es, this message translates to:
  /// **'Martes'**
  String get weekdayTuesday;

  /// Día de la semana. Ver weekdayMonday.
  ///
  /// In es, this message translates to:
  /// **'Miércoles'**
  String get weekdayWednesday;

  /// Día de la semana. Ver weekdayMonday.
  ///
  /// In es, this message translates to:
  /// **'Jueves'**
  String get weekdayThursday;

  /// Día de la semana. Ver weekdayMonday.
  ///
  /// In es, this message translates to:
  /// **'Viernes'**
  String get weekdayFriday;

  /// Día de la semana. Ver weekdayMonday.
  ///
  /// In es, this message translates to:
  /// **'Sábado'**
  String get weekdaySaturday;

  /// Día de la semana. Ver weekdayMonday.
  ///
  /// In es, this message translates to:
  /// **'Domingo'**
  String get weekdaySunday;

  /// Mes. Sólo se usa en el encabezado de un día pasado de la bandeja de corazones, que se pinta en MAYÚSCULAS, así que la caja da igual.
  ///
  /// In es, this message translates to:
  /// **'enero'**
  String get monthJanuary;

  /// Mes. Ver monthJanuary.
  ///
  /// In es, this message translates to:
  /// **'febrero'**
  String get monthFebruary;

  /// Mes. Ver monthJanuary.
  ///
  /// In es, this message translates to:
  /// **'marzo'**
  String get monthMarch;

  /// Mes. Ver monthJanuary.
  ///
  /// In es, this message translates to:
  /// **'abril'**
  String get monthApril;

  /// Mes. Ver monthJanuary.
  ///
  /// In es, this message translates to:
  /// **'mayo'**
  String get monthMay;

  /// Mes. Ver monthJanuary.
  ///
  /// In es, this message translates to:
  /// **'junio'**
  String get monthJune;

  /// Mes. Ver monthJanuary.
  ///
  /// In es, this message translates to:
  /// **'julio'**
  String get monthJuly;

  /// Mes. Ver monthJanuary.
  ///
  /// In es, this message translates to:
  /// **'agosto'**
  String get monthAugust;

  /// Mes. Ver monthJanuary.
  ///
  /// In es, this message translates to:
  /// **'septiembre'**
  String get monthSeptember;

  /// Mes. Ver monthJanuary.
  ///
  /// In es, this message translates to:
  /// **'octubre'**
  String get monthOctober;

  /// Mes. Ver monthJanuary.
  ///
  /// In es, this message translates to:
  /// **'noviembre'**
  String get monthNovember;

  /// Mes. Ver monthJanuary.
  ///
  /// In es, this message translates to:
  /// **'diciembre'**
  String get monthDecember;

  /// Mood 1 de 6. Estado abierto: te apetece que se te acerquen.
  ///
  /// In es, this message translates to:
  /// **'Quiero conocer gente'**
  String get moodConocerGente;

  /// Mood 2 de 6. Salir de fiesta, marcha.
  ///
  /// In es, this message translates to:
  /// **'Fiesta'**
  String get moodFiesta;

  /// Mood 3 de 6. Ambiente tranquilo y amistoso, sin más pretensiones.
  ///
  /// In es, this message translates to:
  /// **'Buen rollo'**
  String get moodBuenRollo;

  /// Mood 4 de 6. El after, seguir después de cerrar el local. Palabra de uso corriente en la noche española; mantenerla si en el idioma destino también se dice.
  ///
  /// In es, this message translates to:
  /// **'After'**
  String get moodAfter;

  /// Mood 5 de 6. Plan tranquilo.
  ///
  /// In es, this message translates to:
  /// **'Relax'**
  String get moodRelax;

  /// Mood 6 de 6. El único que te oculta de Cerca.
  ///
  /// In es, this message translates to:
  /// **'No molestar'**
  String get moodNoMolestar;

  /// Cabecera de la conversación cuando la otra persona no tiene mood activo.
  ///
  /// In es, this message translates to:
  /// **'Sin mood'**
  String get moodNone;

  /// Etiqueta secundaria de 'Más moods' (Home). Sin color propio, es solo un matiz.
  ///
  /// In es, this message translates to:
  /// **'Con mis amigos'**
  String get extraMoodConAmigos;

  /// Etiqueta secundaria de 'Más moods': hoy es tu cumple.
  ///
  /// In es, this message translates to:
  /// **'Cumpleaños'**
  String get extraMoodCumple;

  /// Etiqueta secundaria de 'Más moods': estás de observador, sin plan.
  ///
  /// In es, this message translates to:
  /// **'Solo mirando'**
  String get extraMoodSoloMirando;

  /// Etiqueta secundaria de 'Más moods': te queda poco en el sitio.
  ///
  /// In es, this message translates to:
  /// **'Me voy en breve'**
  String get extraMoodMeVoy;

  /// Etiqueta secundaria de 'Más moods'.
  ///
  /// In es, this message translates to:
  /// **'Haciendo fotos'**
  String get extraMoodFotos;

  /// Distancia por tramos en la fila de la lista (50/200/500). Nunca es la distancia exacta.
  ///
  /// In es, this message translates to:
  /// **'a {meters} m'**
  String distanceBucketShort(int meters);

  /// Mismo tramo, versión larga de la ficha de persona (50/200/500).
  ///
  /// In es, this message translates to:
  /// **'A menos de {meters} m'**
  String distanceBucketLong(int meters);

  /// El Bluetooth sólo llega a unas decenas de metros: si te ve, está contigo. Versión corta de la lista, en minúscula.
  ///
  /// In es, this message translates to:
  /// **'aquí'**
  String get distanceHereShort;

  /// Igual que distanceHereShort pero en la ficha de persona.
  ///
  /// In es, this message translates to:
  /// **'Aquí mismo'**
  String get distanceHereLong;

  /// Última actividad: hace menos de un minuto. En castellano va en femenino porque el sujeto tácito es 'la persona'. Ojo: la ficha de persona la pinta en minúsculas dentro de una frase.
  ///
  /// In es, this message translates to:
  /// **'Activa ahora'**
  String get activityNow;

  /// Última actividad desconocida: no tenemos marca de tiempo.
  ///
  /// In es, this message translates to:
  /// **'Activa hace un rato'**
  String get activityWhileAgo;

  /// Última actividad en minutos (menos de una hora).
  ///
  /// In es, this message translates to:
  /// **'{minutes, plural, =1{Activa hace 1 min} other{Activa hace {minutes} min}}'**
  String activityMinutesAgo(int minutes);

  /// Última actividad en horas.
  ///
  /// In es, this message translates to:
  /// **'{hours, plural, =1{Activa hace 1 h} other{Activa hace {hours} h}}'**
  String activityHoursAgo(int hours);

  /// Frase de la pantalla de bienvenida, bajo el logo. Es el pitch de la app.
  ///
  /// In es, this message translates to:
  /// **'Descubre quién está en tu mismo mood.'**
  String get welcomeTagline;

  /// Botón de entrar con Apple. 'Apple' no se traduce.
  ///
  /// In es, this message translates to:
  /// **'Continuar con Apple'**
  String get welcomeContinueApple;

  /// Botón de entrar con Google. 'Google' no se traduce.
  ///
  /// In es, this message translates to:
  /// **'Continuar con Google'**
  String get welcomeContinueGoogle;

  /// Aviso flotante cuando falla el inicio de sesión.
  ///
  /// In es, this message translates to:
  /// **'No se pudo iniciar sesión.'**
  String get welcomeSignInError;

  /// Aviso legal de la bienvenida. IMPORTANTE: [[terms]] y [[privacy]] son marcadores que la app sustituye por enlaces pulsables (ver core/i18n.dart). Hay que dejarlos tal cual, sin traducir, y colocarlos donde toque en cada idioma.
  ///
  /// In es, this message translates to:
  /// **'Al continuar aceptas los [[terms]] y la [[privacy]].'**
  String get welcomeLegalNotice;

  /// Texto del enlace a los términos dentro de los avisos legales. Corto: es un enlace embebido en una frase.
  ///
  /// In es, this message translates to:
  /// **'Términos'**
  String get legalTermsLink;

  /// Texto del enlace a la política de privacidad dentro de los avisos legales.
  ///
  /// In es, this message translates to:
  /// **'Política de privacidad'**
  String get legalPrivacyLink;

  /// Título de la pantalla de alta.
  ///
  /// In es, this message translates to:
  /// **'Crea tu perfil'**
  String get profileCreateTitle;

  /// Subtítulo del alta: promete que es corto.
  ///
  /// In es, this message translates to:
  /// **'Rápido. En 30 segundos estás dentro.'**
  String get profileCreateSubtitle;

  /// Marcador dentro del círculo del avatar mientras no hay foto. En minúscula.
  ///
  /// In es, this message translates to:
  /// **'foto'**
  String get profilePhotoPlaceholder;

  /// Pista del campo de nombre en el alta.
  ///
  /// In es, this message translates to:
  /// **'Tu nombre'**
  String get profileNameHint;

  /// Pista del campo de fecha de nacimiento en el alta.
  ///
  /// In es, this message translates to:
  /// **'Fecha de nacimiento'**
  String get profileBirthDateHint;

  /// Título del calendario nativo al elegir la fecha de nacimiento.
  ///
  /// In es, this message translates to:
  /// **'Fecha de nacimiento'**
  String get profileBirthDateHelp;

  /// Pista del campo de descripción en el alta.
  ///
  /// In es, this message translates to:
  /// **'Tu descripción'**
  String get profileBioHint;

  /// Aclaración bajo la descripción: es el único texto libre que se muestra a los demás.
  ///
  /// In es, this message translates to:
  /// **'Esto sí lo ve la gente que te encuentre.'**
  String get profileBioHelp;

  /// Texto de la casilla de consentimiento del alta. [[terms]] y [[privacy]] son marcadores de enlace: dejarlos tal cual.
  ///
  /// In es, this message translates to:
  /// **'Acepto los [[terms]] y la [[privacy]].'**
  String get profileConsentNotice;

  /// Botón que crea el perfil y entra en la app.
  ///
  /// In es, this message translates to:
  /// **'Entrar'**
  String get profileCreateSubmit;

  /// Aviso flotante si falla la creación del perfil.
  ///
  /// In es, this message translates to:
  /// **'No se pudo crear el perfil.'**
  String get profileCreateError;

  /// Salida del alta: cerrar sesión y volver a la bienvenida si entraste con la cuenta equivocada.
  ///
  /// In es, this message translates to:
  /// **'Entrar con otra cuenta'**
  String get profileSwitchAccount;

  /// Debajo del botón Entrar del alta, cuando está apagado: lista de lo que queda por rellenar, separado por puntos.
  ///
  /// In es, this message translates to:
  /// **'Te falta: {campos}'**
  String profileMissing(String campos);

  /// Cómo se nombra la casilla legal en la lista de lo que falta. En minúscula: va dentro de una enumeración.
  ///
  /// In es, this message translates to:
  /// **'aceptar los Términos'**
  String get profileConsentShort;

  /// Marca de agua del campo de teléfono en el alta. El teléfono se pide pero no bloquea: por eso el (opcional) va en el propio campo.
  ///
  /// In es, this message translates to:
  /// **'Tu teléfono (opcional)'**
  String get profilePhoneHint;

  /// Aclaración debajo del campo de teléfono: para qué se pide y quién lo ve.
  ///
  /// In es, this message translates to:
  /// **'Nos sirve para avisarte si hay un problema con tu cuenta. No sale en tu perfil y no lo ve nadie más.'**
  String get profilePhoneHelp;

  /// Error del campo de teléfono: el número no tiene los dígitos que le tocan al prefijo elegido.
  ///
  /// In es, this message translates to:
  /// **'Ese número no encaja con el país elegido.'**
  String get profilePhoneInvalid;

  /// Aclaración bajo el nombre cuando venía ya relleno desde Google o Apple.
  ///
  /// In es, this message translates to:
  /// **'Lo hemos traído de tu cuenta. Cámbialo si quieres.'**
  String get profileNameFromProvider;

  /// Con qué correo has entrado. El correo lo da el proveedor y no se pide a mano.
  ///
  /// In es, this message translates to:
  /// **'Entras con {email}'**
  String profileSignedInAs(String email);

  /// Título de la hoja donde se elige el prefijo telefónico del país.
  ///
  /// In es, this message translates to:
  /// **'Prefijo de país'**
  String get phoneCountryTitle;

  /// Marca de agua del buscador de la hoja de prefijos.
  ///
  /// In es, this message translates to:
  /// **'Busca un país o un prefijo'**
  String get phoneCountrySearch;

  /// Título de la pantalla que pide el permiso de ubicación.
  ///
  /// In es, this message translates to:
  /// **'Encuentra gente cerca'**
  String get locationTitle;

  /// Explicación del permiso de ubicación. El compromiso de no enseñar la posición exacta es literal: solo se muestran tramos.
  ///
  /// In es, this message translates to:
  /// **'Usamos tu ubicación solo para ordenar quién está cerca. Nunca mostramos tu posición exacta a nadie.'**
  String get locationBody;

  /// Botón que lanza la petición de permiso de ubicación.
  ///
  /// In es, this message translates to:
  /// **'Permitir ubicación'**
  String get locationAllow;

  /// Aclaración bajo el botón: la reciprocidad es obligatoria.
  ///
  /// In es, this message translates to:
  /// **'Sin ubicación activada no ves a nadie ni apareces para los demás.'**
  String get locationHint;

  /// Mismo hueco que locationHint, pero cuando el permiso está denegado. Se muestra en rojo.
  ///
  /// In es, this message translates to:
  /// **'Sin ubicación no puedes ver a nadie. Actívala en los ajustes del navegador.'**
  String get locationDenied;

  /// Título de la pantalla que pide el permiso de avisos.
  ///
  /// In es, this message translates to:
  /// **'Entérate al momento'**
  String get notifPrimingTitle;

  /// Explicación del permiso de notificaciones: promete que no habrá spam. Enumera los cuatro casos que avisan.
  ///
  /// In es, this message translates to:
  /// **'Te avisamos solo cuando alguien te da un corazón, te manda una solicitud de mood, la acepta o te escribe. Nada más.'**
  String get notifPrimingBody;

  /// Botón que activa las notificaciones.
  ///
  /// In es, this message translates to:
  /// **'Activar avisos'**
  String get notifPrimingAllow;

  /// Salida sin activar avisos. Tono relajado, nada de 'Ahora no'.
  ///
  /// In es, this message translates to:
  /// **'Prefiero mirarlo yo'**
  String get notifPrimingSkip;

  /// Saludo de Home con el nombre de pila.
  ///
  /// In es, this message translates to:
  /// **'Hola, {name}'**
  String homeGreeting(String name);

  /// Titular de Home, encima de la rejilla de moods.
  ///
  /// In es, this message translates to:
  /// **'¿Cuál es tu mood?'**
  String get homeQuestion;

  /// Subtítulo de Home.
  ///
  /// In es, this message translates to:
  /// **'Elige tu mood'**
  String get homeChooseState;

  /// Coletilla al lado de 'Elige tu estado': hasta qué hora dura el mood. OJO: empieza con el punto medio, hay que conservarlo. {time} es una hora tipo 6:00.
  ///
  /// In es, this message translates to:
  /// **'· hasta las {time}'**
  String homeMoodUntil(String time);

  /// Pista del buscador de Home. Abre el catálogo de estados.
  ///
  /// In es, this message translates to:
  /// **'Buscar moods'**
  String get homeSearchMoods;

  /// Encabezado de la fila de etiquetas secundarias. Se pinta en mayúsculas por estilo, no hace falta escribirlo así.
  ///
  /// In es, this message translates to:
  /// **'Más moods'**
  String get homeMoreMoods;

  /// Pastilla de puntos suspendidos para abrir el catálogo entero de estados.
  ///
  /// In es, this message translates to:
  /// **'+ Otro'**
  String get homeMoodOther;

  /// Encabezado del bloque de contadores de Home.
  ///
  /// In es, this message translates to:
  /// **'Cerca de ti'**
  String get homeNearYou;

  /// Aviso de Home cuando tienes el mood 'No molestar'. Debe usar exactamente la misma palabra que moodNoMolestar.
  ///
  /// In es, this message translates to:
  /// **'No apareces para los demás mientras estés en No molestar.'**
  String get homeDndNotice;

  /// Etiqueta del contador de Home: cuánta gente hay en el radio. Va debajo del número, siempre en plural.
  ///
  /// In es, this message translates to:
  /// **'personas'**
  String get homeStatPeople;

  /// Etiqueta del contador de Home: cuántos están en tu mismo mood.
  ///
  /// In es, this message translates to:
  /// **'con tu mood'**
  String get homeStatSameMood;

  /// Etiqueta del contador de Home: cuántos cumplen años.
  ///
  /// In es, this message translates to:
  /// **'cumpleaños'**
  String get homeStatBirthdays;

  /// Etiqueta del contador de Home: cuántos están en mood After.
  ///
  /// In es, this message translates to:
  /// **'afters'**
  String get homeStatAfters;

  /// Píldora rosa de Home cuando todavía no has elegido mood hoy (S13). {day} es el día de la semana ya traducido y {time} es la hora del amanecer (06:00), que es hasta cuándo se puede elegir el mood del día. NO es la caducidad de un mood ya puesto.
  ///
  /// In es, this message translates to:
  /// **'{day} · aún sin mood · tienes hasta las {time} para elegirlo'**
  String homePillNoMood(String day, String time);

  /// Titular de Home sin mood de hoy (S13).
  ///
  /// In es, this message translates to:
  /// **'Empieza el día con tu mood'**
  String get homeNoMoodTitle;

  /// Cuerpo de Home sin mood: el mood caduca cada noche y hay que volver a ponerlo.
  ///
  /// In es, this message translates to:
  /// **'Cada día empiezas de cero. Elige cómo estás hoy y vuelves a aparecer para quien tenga tu mismo plan.'**
  String get homeNoMoodBody;

  /// Fila con candado de Home sin mood: dice cuánta gente hay pero no quién. El caso 0 es 'no lo sabemos' (el servidor niega la lista sin mood), no 'no hay nadie'.
  ///
  /// In es, this message translates to:
  /// **'{count, plural, =0{Hay gente a menos de 500 m} =1{1 persona a menos de 500 m} other{{count} personas a menos de 500 m}}'**
  String homeLockedTitle(int count);

  /// Cuerpo de la fila con candado: la reciprocidad es obligatoria.
  ///
  /// In es, this message translates to:
  /// **'Elige tu mood para verlas. Mientras no lo tengas, tú tampoco apareces.'**
  String get homeLockedBody;

  /// Fila con candado de Home: solicitudes de mood que han llegado y esperan a que elijas mood. No se dice de quién son.
  ///
  /// In es, this message translates to:
  /// **'{count, plural, =1{Y 1 solicitud de mood esperando a que elijas} other{Y {count} solicitudes de mood esperando a que elijas}}'**
  String homeLockedWaiting(int count);

  /// Tarjeta de 'Cerca de ti' en Home cuando falta la ubicación: sin ella los contadores serían cuatro ceros sin explicación.
  ///
  /// In es, this message translates to:
  /// **'Falta tu ubicación'**
  String get homeNoLocationTitle;

  /// Cuerpo de esa tarjeta: qué falta y dónde se arregla.
  ///
  /// In es, this message translates to:
  /// **'Sin ella no podemos decirte quién hay a menos de 500 m.'**
  String get homeNoLocationBody;

  /// Título de la hoja con el catálogo de estados (las frases cortas que matizan el mood).
  ///
  /// In es, this message translates to:
  /// **'Moods'**
  String get estadosSheetTitle;

  /// Cuántos moods ha encontrado la búsqueda. Sólo sale cuando se está buscando o filtrando: con la lista entera decía "1439 de 1439", que no le dice nada a nadie.
  ///
  /// In es, this message translates to:
  /// **'{shown} resultados'**
  String estadosSheetCount(int shown);

  /// Pista del buscador de la hoja de estados cuando se abre desde la fila de 'Más moods'.
  ///
  /// In es, this message translates to:
  /// **'Buscar mood'**
  String get estadosSearchHint;

  /// La búsqueda de estados no encontró nada.
  ///
  /// In es, this message translates to:
  /// **'Sin resultados'**
  String get estadosEmptyTitle;

  /// Cuerpo del estado vacío de la búsqueda de estados.
  ///
  /// In es, this message translates to:
  /// **'Prueba con otra palabra.'**
  String get estadosEmptyBody;

  /// Título del centro de notificaciones.
  ///
  /// In es, this message translates to:
  /// **'Avisos'**
  String get notificationsTitle;

  /// Acción del header: marcar todos los avisos como leídos.
  ///
  /// In es, this message translates to:
  /// **'Marcar leídos'**
  String get notificationsMarkRead;

  /// Estado vacío del centro de notificaciones.
  ///
  /// In es, this message translates to:
  /// **'Sin avisos todavía'**
  String get notificationsEmptyTitle;

  /// Cuerpo del estado vacío de avisos.
  ///
  /// In es, this message translates to:
  /// **'Aquí verás quién te da un corazón y quién te envía una solicitud de mood.'**
  String get notificationsEmptyBody;

  /// Separador de los avisos de las últimas 12 h.
  ///
  /// In es, this message translates to:
  /// **'Hoy'**
  String get notificationsToday;

  /// Separador de los avisos más antiguos.
  ///
  /// In es, this message translates to:
  /// **'Ayer'**
  String get notificationsEarlier;

  /// Botón de la fila de aviso para abrir la solicitud de mood entrante.
  ///
  /// In es, this message translates to:
  /// **'Ver'**
  String get notificationsView;

  /// Título de la pantalla Cerca.
  ///
  /// In es, this message translates to:
  /// **'Cerca de ti'**
  String get nearbyTitle;

  /// Pestaña de Cerca: la gente en lista.
  ///
  /// In es, this message translates to:
  /// **'Lista'**
  String get nearbyTabList;

  /// Pestaña de Cerca: la gente colocada en círculos por distancia.
  ///
  /// In es, this message translates to:
  /// **'Radar'**
  String get nearbyTabRadar;

  /// Mientras la lista carga.
  ///
  /// In es, this message translates to:
  /// **'Buscando…'**
  String get nearbySearching;

  /// Resumen de cuánta gente hay dentro del radio elegido.
  ///
  /// In es, this message translates to:
  /// **'{count, plural, =0{Nadie a menos de {meters} m} =1{1 persona a menos de {meters} m} other{{count} personas a menos de {meters} m}}'**
  String nearbyCount(int count, int meters);

  /// Coletilla que se pega detrás de nearbyCount. OJO: empieza con espacio + punto medio, hay que conservarlos.
  ///
  /// In es, this message translates to:
  /// **'{count, plural, =1{ · 1 por Bluetooth} other{ · {count} por Bluetooth}}'**
  String nearbyViaBleSuffix(int count);

  /// Aviso cuando no hay GPS y se cae al punto fijo de la beta.
  ///
  /// In es, this message translates to:
  /// **'Ubicación de referencia de la beta (Barcelona): el navegador no pudo darnos la tuya.'**
  String get nearbyDemoLocation;

  /// Estado vacío de Cerca sin filtros puestos.
  ///
  /// In es, this message translates to:
  /// **'Aún no hay nadie cerca'**
  String get nearbyEmptyTitle;

  /// Estado vacío de Cerca cuando la lista está vacía porque no tienes mood, no porque no haya nadie.
  ///
  /// In es, this message translates to:
  /// **'Sin mood no ves a nadie'**
  String get nearbyNoMoodTitle;

  /// Botón de ese estado vacío: abre la hoja para elegir mood sin salir de Cerca.
  ///
  /// In es, this message translates to:
  /// **'Elegir mi mood'**
  String get nearbyNoMoodCta;

  /// Cuerpo del estado vacío: la app es para cuando estás en la calle.
  ///
  /// In es, this message translates to:
  /// **'Vuelve cuando salgas'**
  String get nearbyEmptyBody;

  /// Botón del estado vacío: invitar gente.
  ///
  /// In es, this message translates to:
  /// **'Compartir moodi'**
  String get nearbyEmptyCta;

  /// Estado vacío de Cerca cuando hay filtros puestos: el problema es el filtro, no la gente.
  ///
  /// In es, this message translates to:
  /// **'Nadie encaja con el filtro'**
  String get nearbyEmptyFilteredTitle;

  /// Cuerpo del estado vacío con filtros.
  ///
  /// In es, this message translates to:
  /// **'Prueba a ampliarlo'**
  String get nearbyEmptyFilteredBody;

  /// Etiqueta de accesibilidad del botón de enviar la solicitud de mood en la fila de Cerca.
  ///
  /// In es, this message translates to:
  /// **'Enviar solicitud de mood a {name}'**
  String nearbyA11ySendRequest(String name);

  /// Etiqueta de accesibilidad del mismo botón cuando la solicitud ya está mandada: sigue pulsándose para ver en qué punto está.
  ///
  /// In es, this message translates to:
  /// **'Solicitud de mood enviada a {name}. Ver estado'**
  String nearbyA11yRequestSent(String name);

  /// Etiqueta de accesibilidad del corazón de la fila de Cerca.
  ///
  /// In es, this message translates to:
  /// **'Dar un corazón a {name}'**
  String nearbyA11yHeartGive(String name);

  /// Etiqueta de accesibilidad del corazón ya dado, que se puede retirar.
  ///
  /// In es, this message translates to:
  /// **'Quitar el corazón a {name}'**
  String nearbyA11yHeartRemove(String name);

  /// Punto central del radar: eres tú. Muy corto, cabe en un círculo pequeño. También es el nombre de autor de tu propia historia recién publicada.
  ///
  /// In es, this message translates to:
  /// **'Tú'**
  String get radarYou;

  /// Conmutador del radar: tu radio de 500 m, la vista con nombres y fotos.
  ///
  /// In es, this message translates to:
  /// **'Cerca'**
  String get radarScopeNear;

  /// Conmutador del radar: la vista amplia (2 km) y ANÓNIMA. No dice 'lejos' porque no es una distancia, es otro modo de mirar.
  ///
  /// In es, this message translates to:
  /// **'Alrededor'**
  String get radarScopeFar;

  /// Nota fija bajo la vista amplia. Va siempre, también sin datos: es lo que evita leer el dibujo como un mapa.
  ///
  /// In es, this message translates to:
  /// **'Más allá de tus 500 m solo se ve el ambiente: cuánta gente hay por zonas y con qué mood. Sin nombres, sin fotos y sin poder escribir.'**
  String get radarFarNote;

  /// Vacío de la vista amplia. No se dice 'no hay nadie' sino que no se puede contar: una zona con una o dos personas se calla a propósito.
  ///
  /// In es, this message translates to:
  /// **'Por aquí no hay bastante gente como para contar nada sin señalar a nadie.'**
  String get radarFarEmpty;

  /// Recuento de una zona de la vista amplia, SIEMPRE a la baja (3+, 6+, 15+). Nunca el número exacto.
  ///
  /// In es, this message translates to:
  /// **'{count}+'**
  String radarFarCount(int count);

  /// Etiqueta de un anillo de la vista amplia cuando va agregado y sin dirección.
  ///
  /// In es, this message translates to:
  /// **'Hasta {meters} m'**
  String radarFarRing(int meters);

  /// Conmutador de Cerca: la vista de MAPA. Sustituye a la pestaña Radar y a la vista Alrededor, que eran dos dibujos del mismo sitio.
  ///
  /// In es, this message translates to:
  /// **'Mapa'**
  String get nearbyTabMap;

  /// Inicial del norte en la brújula del mapa. Una sola letra.
  ///
  /// In es, this message translates to:
  /// **'N'**
  String get mapNorth;

  /// Rótulo de un anillo del mapa en kilómetros.
  ///
  /// In es, this message translates to:
  /// **'{km} km'**
  String mapRingKm(int km);

  /// Leyenda del mapa: lo que hay dentro de tu radio se puede tocar y abre la ficha.
  ///
  /// In es, this message translates to:
  /// **'Cerca · se abre su ficha'**
  String get mapLegendNear;

  /// Leyenda del mapa: fuera del radio solo hay zonas anónimas.
  ///
  /// In es, this message translates to:
  /// **'Lejos · solo el ambiente'**
  String get mapLegendFar;

  /// Aviso al tocar una zona lejana. Explica por qué no se abre SIN dar ningún dato de quien está dentro.
  ///
  /// In es, this message translates to:
  /// **'Ahí no hay ficha que abrir: fuera de tus 500 m solo se ve el ambiente, sin nombres ni distancias.'**
  String get mapFarTapNote;

  /// Nota fija bajo el mapa. El mapa YA es real (OpenStreetMap): lo que dice es que la posición de fuera del radio va redondeada a una celda de 250 m. Sustituye a mapSchematicNote, que decía que el plano era un esquema.
  ///
  /// In es, this message translates to:
  /// **'Fuera de tus 500 m la posición es aproximada: se redondea a una zona de 250 m, nunca el punto exacto de nadie.'**
  String get mapCoarseNote;

  /// Botón del mapa que devuelve la vista a tu posición después de haber paseado por la ciudad.
  ///
  /// In es, this message translates to:
  /// **'Volver a mi posición'**
  String get mapRecenter;

  /// Botón del mapa: acercar.
  ///
  /// In es, this message translates to:
  /// **'Acercar'**
  String get mapZoomIn;

  /// Botón del mapa: alejar.
  ///
  /// In es, this message translates to:
  /// **'Alejar'**
  String get mapZoomOut;

  /// Accesibilidad: el punto que te marca a ti en el mapa.
  ///
  /// In es, this message translates to:
  /// **'Tú, aquí'**
  String get mapA11yYou;

  /// Accesibilidad de un punto de ambiente (fuera de tu radio). Dice cuánta gente hay en esa celda de 250 m y que SÍ se puede tocar para ver sus moods; nunca un nombre. Decía "no se puede abrir" y era falso: el punto se anuncia como botón y abre su popover.
  ///
  /// In es, this message translates to:
  /// **'{count, plural, =1{Alguien por esta zona. Sin identidad: tócalo para ver su mood.} other{{count} personas por esta zona. Sin identidad: tócalo para ver sus moods.}}'**
  String mapA11yAmbiente(int count);

  /// Etiqueta de accesibilidad del mapa entero.
  ///
  /// In es, this message translates to:
  /// **'Mapa de la zona'**
  String get mapA11yMap;

  /// Accesibilidad: abrir la ficha de una persona desde el mapa.
  ///
  /// In es, this message translates to:
  /// **'Ver la ficha de {name}'**
  String mapA11yPerson(String name);

  /// Accesibilidad de una zona lejana del mapa. Dice el recuento a la baja y que SÍ se puede tocar; nunca un nombre. Mismo arreglo que mapA11yAmbiente: decía que no se abría y sí se abre.
  ///
  /// In es, this message translates to:
  /// **'{count, plural, =1{Zona con 1 persona o más. Sin identidad: tócala para ver su mood.} other{Zona con {count} personas o más. Sin identidad: tócala para ver sus moods.}}'**
  String mapA11yZone(int count);

  /// Título de la hoja de filtros y etiqueta de accesibilidad del botón.
  ///
  /// In es, this message translates to:
  /// **'Filtrar'**
  String get filterTitle;

  /// Título de la hoja de filtros cuando hay criterios puestos.
  ///
  /// In es, this message translates to:
  /// **'Filtrar · {count}'**
  String filterTitleWithCount(int count);

  /// Etiqueta de accesibilidad del botón de filtrar cuando hay filtros puestos.
  ///
  /// In es, this message translates to:
  /// **'{count, plural, =1{Filtrar · 1 activo} other{Filtrar · {count} activos}}'**
  String filterA11yWithCount(int count);

  /// Acción de la hoja: devolver el borrador de filtros a su estado inicial.
  ///
  /// In es, this message translates to:
  /// **'Restablecer'**
  String get filterReset;

  /// Acción de la pantalla Cerca: aplicar el filtro vacío de golpe.
  ///
  /// In es, this message translates to:
  /// **'Quitar filtros'**
  String get filterClear;

  /// Cuántos criterios de filtro hay puestos, encima de la lista.
  ///
  /// In es, this message translates to:
  /// **'{count, plural, =1{1 filtro activo} other{{count} filtros activos}}'**
  String filterActiveCount(int count);

  /// Encabezado del bloque de moods de la hoja de filtros.
  ///
  /// In es, this message translates to:
  /// **'Mood'**
  String get filterSectionMood;

  /// Encabezado del bloque de distancia de la hoja de filtros.
  ///
  /// In es, this message translates to:
  /// **'Distancia'**
  String get filterSectionDistance;

  /// Aclaración bajo los tramos de distancia: la app enseña tramos (50/200/500 m), nunca la distancia exacta.
  ///
  /// In es, this message translates to:
  /// **'moodi nunca dice a cuántos metros exactos está nadie: solo el tramo.'**
  String get filterDistanceNote;

  /// Encabezado del bloque de edad de la hoja de filtros.
  ///
  /// In es, this message translates to:
  /// **'Edad'**
  String get filterSectionAge;

  /// Encabezado del bloque de actividad reciente de la hoja de filtros.
  ///
  /// In es, this message translates to:
  /// **'Actividad'**
  String get filterSectionActivity;

  /// Pastilla de 'cualquier mood', en la hoja de filtros y en la de estados.
  ///
  /// In es, this message translates to:
  /// **'Todos'**
  String get filterAll;

  /// Interruptor: enseñar solo a quien esté en el mismo mood que yo.
  ///
  /// In es, this message translates to:
  /// **'Solo con mi mismo mood'**
  String get filterSameMood;

  /// Interruptor: descartar a quien no tenga ningún mood puesto ahora.
  ///
  /// In es, this message translates to:
  /// **'Solo con mood puesto'**
  String get filterOnlyWithMood;

  /// Aclaración del interruptor 'Solo con mood puesto'. El mood caduca a las 8 h o al amanecer.
  ///
  /// In es, this message translates to:
  /// **'Esconde a quien no haya elegido mood o se le haya caducado'**
  String get filterOnlyWithMoodSubtitle;

  /// Tope de edad abierto: a partir de esa edad ya no corta.
  ///
  /// In es, this message translates to:
  /// **'{age}+'**
  String filterAgeOpen(int age);

  /// Extremo inferior del filtro de edad: no hay edad mínima. Se escribe así en vez de '0', que en un selector se lee como un error.
  ///
  /// In es, this message translates to:
  /// **'Sin mínimo'**
  String get filterAgeNoMin;

  /// Rango de edad elegido, al lado del encabezado 'Edad'. Los dos extremos vienen ya escritos: un número, el tope abierto ('60+') o 'Sin mínimo'.
  ///
  /// In es, this message translates to:
  /// **'{min} – {max}'**
  String filterAgeRange(String min, String max);

  /// Botón que aplica los filtros, con el recuento en vivo de a cuánta gente dejaría. El caso 0 tiene texto propio (filterShowNone).
  ///
  /// In es, this message translates to:
  /// **'{count, plural, =1{Ver 1 persona} other{Ver {count} personas}}'**
  String filterShow(int count);

  /// El mismo botón cuando el borrador de filtros no deja a nadie.
  ///
  /// In es, this message translates to:
  /// **'Nadie encaja'**
  String get filterShowNone;

  /// Ventana de actividad: sin corte.
  ///
  /// In es, this message translates to:
  /// **'Cualquiera'**
  String get activityWindowAny;

  /// Ventana de actividad: últimos 15 minutos.
  ///
  /// In es, this message translates to:
  /// **'Ahora mismo'**
  String get activityWindowNow;

  /// Ventana de actividad: última hora.
  ///
  /// In es, this message translates to:
  /// **'Última hora'**
  String get activityWindowHour;

  /// Ventana de actividad: desde medianoche.
  ///
  /// In es, this message translates to:
  /// **'Hoy'**
  String get activityWindowToday;

  /// Nombre y edad juntos en la ficha de persona y en el perfil propio.
  ///
  /// In es, this message translates to:
  /// **'{name}, {age}'**
  String personNameAge(String name, int age);

  /// La edad sola, en la tarjeta de datos de la ficha y bajo el nombre del perfil propio.
  ///
  /// In es, this message translates to:
  /// **'{age} años'**
  String personAgeYears(int age);

  /// Edad y ciudad en el perfil propio, cuando la ciudad no está vacía.
  ///
  /// In es, this message translates to:
  /// **'{age} años · {city}'**
  String personAgeCity(int age, String city);

  /// Etiqueta de la tarjeta de ciudad en la ficha de persona.
  ///
  /// In es, this message translates to:
  /// **'Ciudad'**
  String get personCityLabel;

  /// Pie de la ficha cuando la solicitud de mood ya está aceptada.
  ///
  /// In es, this message translates to:
  /// **'Ya podéis hablar.'**
  String get personCanTalk;

  /// Pie de la ficha antes de la mutualidad. La regla es dura: sin aceptación no hay chat.
  ///
  /// In es, this message translates to:
  /// **'Solo podréis escribiros si los dos aceptáis.'**
  String get personMutualNotice;

  /// Pie de la ficha cuando ya mandaste la solicitud y esperas respuesta.
  ///
  /// In es, this message translates to:
  /// **'Solicitud enviada. Se abrirá la conversación en cuanto la acepte.'**
  String get personRequestPending;

  /// Botón principal de la ficha de persona.
  ///
  /// In es, this message translates to:
  /// **'Enviar solicitud de mood'**
  String get personSendRequest;

  /// Etiqueta gris que sustituye al botón cuando la solicitud ya está mandada. Es información, no una acción.
  ///
  /// In es, this message translates to:
  /// **'Solicitud enviada'**
  String get personRequestSentPill;

  /// Encabezado de las historias vivas en la ficha de OTRA persona. En el perfil propio es 'Tus fotos de hoy'.
  ///
  /// In es, this message translates to:
  /// **'Sus fotos de hoy'**
  String get personPhotosToday;

  /// Etiqueta de accesibilidad de lo que abre el visor de historias en la ficha de otra persona: el avatar de doble anillo, los círculos de destacadas y sus fotos de hoy.
  ///
  /// In es, this message translates to:
  /// **'Ver las historias de {name}'**
  String personA11yOpenStories(String name);

  /// Etiqueta de accesibilidad del botón cuadrado del corazón en la ficha de persona.
  ///
  /// In es, this message translates to:
  /// **'Dar un corazón'**
  String get personHeartGive;

  /// Igual que personHeartGive cuando el corazón ya está dado.
  ///
  /// In es, this message translates to:
  /// **'Quitar el corazón'**
  String get personHeartRemove;

  /// Título de la hoja que explica en qué punto está una solicitud ya enviada.
  ///
  /// In es, this message translates to:
  /// **'Solicitud de mood enviada'**
  String get requestSheetTitle;

  /// Cuerpo de la hoja de solicitud enviada.
  ///
  /// In es, this message translates to:
  /// **'Esperando a que {name} la acepte. Podréis escribiros en cuanto lo haga.'**
  String requestSheetBody(String name);

  /// Botón que cancela una solicitud de mood ya enviada.
  ///
  /// In es, this message translates to:
  /// **'Retirar solicitud'**
  String get requestWithdraw;

  /// Tranquiliza al usuario: retirar es silencioso, igual que ignorar.
  ///
  /// In es, this message translates to:
  /// **'Si la retiras, {name} no se entera.'**
  String requestWithdrawNote(String name);

  /// Título de la hoja para mandar la solicitud de mood con un mensaje opcional.
  ///
  /// In es, this message translates to:
  /// **'Enviar mood a {name}'**
  String requestMessageTitle(String name);

  /// Explica que el campo de mensaje de la solicitud es opcional.
  ///
  /// In es, this message translates to:
  /// **'Puedes añadir un mensaje corto, si quieres. Es opcional.'**
  String get requestMessageBody;

  /// Hint del campo de mensaje opcional de la solicitud de mood.
  ///
  /// In es, this message translates to:
  /// **'Escribe algo (opcional)'**
  String get requestMessageHint;

  /// Hoja que salta cuando alguien te manda su solicitud de mood.
  ///
  /// In es, this message translates to:
  /// **'{name} te ha enviado una solicitud de mood'**
  String incomingTitle(String name);

  /// Tranquiliza al usuario: ignorar es silencioso.
  ///
  /// In es, this message translates to:
  /// **'Si ignoras, {name} no se entera.'**
  String incomingIgnoreNote(String name);

  /// Pantalla de celebración. Prohibido usar la palabra 'match'.
  ///
  /// In es, this message translates to:
  /// **'Solicitud aceptada'**
  String get acceptedTitle;

  /// Fila de la hoja de moderación: dejar de recibir avisos de esa persona.
  ///
  /// In es, this message translates to:
  /// **'Silenciar avisos'**
  String get blockSheetMute;

  /// Fila de la hoja de moderación: denunciar el perfil.
  ///
  /// In es, this message translates to:
  /// **'Reportar perfil'**
  String get blockSheetReport;

  /// Fila de la hoja de moderación: bloquear. Se pinta en rojo.
  ///
  /// In es, this message translates to:
  /// **'Bloquear a {name}'**
  String blockSheetBlock(String name);

  /// Explica las consecuencias del bloqueo antes de hacerlo.
  ///
  /// In es, this message translates to:
  /// **'Si la bloqueas dejaréis de veros en Cerca y se borrará vuestra conversación. No se le avisa.'**
  String get blockSheetNotice;

  /// Título de la lista de conversaciones.
  ///
  /// In es, this message translates to:
  /// **'Chats'**
  String get chatsTitle;

  /// Estado vacío de Chats. El salto de línea es intencionado: parte la frase en dos renglones.
  ///
  /// In es, this message translates to:
  /// **'Cuando haya conversación,\naquí empieza.'**
  String get chatsEmptyTitle;

  /// Cuerpo del estado vacío de Chats.
  ///
  /// In es, this message translates to:
  /// **'Envía tu mood a alguien que esté cerca y espera a que lo acepte.'**
  String get chatsEmptyBody;

  /// Botón del estado vacío de Chats: lleva a Cerca.
  ///
  /// In es, this message translates to:
  /// **'Descubrir gente'**
  String get chatsEmptyCta;

  /// Vista previa cuando el último mensaje es tuyo.
  ///
  /// In es, this message translates to:
  /// **'Tú: {message}'**
  String chatPreviewMine(String message);

  /// Pastilla de conversación recién abierta. Se pinta en mayúsculas.
  ///
  /// In es, this message translates to:
  /// **'NUEVO'**
  String get chatNewBadge;

  /// Cartelito del principio de la conversación.
  ///
  /// In es, this message translates to:
  /// **'{name} ha aceptado tu mood. Ya podéis hablar.'**
  String conversationOpened(String name);

  /// Cartelito del principio de una conversación nacida de SOLICITUD, del lado de quien ACEPTÓ. La de siempre (conversationOpened) dice que ha aceptado el otro, y a este le mentiría: el que aceptó fue él.
  ///
  /// In es, this message translates to:
  /// **'Has aceptado el mood de {name}. Ya podéis hablar.'**
  String conversationOpenedByMe(String name);

  /// Cartelito del principio de una conversación DIRECTA, del lado de quien la abrió: la ve quien sigue al otro y por eso ha podido escribir sin pedir permiso.
  ///
  /// In es, this message translates to:
  /// **'Sigues a {name}: podéis hablar sin solicitud.'**
  String conversationOpenedDirectMine(String name);

  /// Cartelito del principio de una conversación DIRECTA, del lado de quien la recibe: no ha aceptado nada ni ha pedido nada, así que explica por qué le aparece esta conversación.
  ///
  /// In es, this message translates to:
  /// **'{name} te sigue y te ha escrito.'**
  String conversationOpenedDirectTheirs(String name);

  /// Aviso cuando el botón de escribir a alguien a quien sigues no consigue abrir el chat.
  ///
  /// In es, this message translates to:
  /// **'No se pudo abrir la conversación. Inténtalo otra vez.'**
  String get toastChatOpenError;

  /// Subtítulo de la cabecera de la conversación. {mood} es la etiqueta del mood o 'Sin mood'.
  ///
  /// In es, this message translates to:
  /// **'{mood} · En línea'**
  String conversationStatus(String mood);

  /// Pista del campo de escribir.
  ///
  /// In es, this message translates to:
  /// **'Envía un mensaje…'**
  String get conversationInputHint;

  /// Pista del buscador de la lista de conversaciones.
  ///
  /// In es, this message translates to:
  /// **'Buscar en tus chats'**
  String get chatsSearchHint;

  /// Estado vacío del buscador de conversaciones.
  ///
  /// In es, this message translates to:
  /// **'Sin resultados'**
  String get chatsSearchEmptyTitle;

  /// Cuerpo del estado vacío del buscador de conversaciones.
  ///
  /// In es, this message translates to:
  /// **'No hay ninguna conversación que se llame así.'**
  String get chatsSearchEmptyBody;

  /// Vista previa de un chat temporal sin mensajes: en temporal el servidor no guarda el texto. Empieza con el nombre del modo y el punto medio.
  ///
  /// In es, this message translates to:
  /// **'Modo temporal · no queda nada guardado'**
  String get chatPreviewTemporalEmpty;

  /// Vista previa de un chat temporal cuando el último mensaje es tuyo. Nunca se enseña el contenido.
  ///
  /// In es, this message translates to:
  /// **'Tú: mensaje temporal'**
  String get chatPreviewTemporalMine;

  /// Vista previa de un chat temporal cuando el último mensaje es del otro.
  ///
  /// In es, this message translates to:
  /// **'Mensaje temporal'**
  String get chatPreviewTemporal;

  /// Pastilla negra de la lista de chats: esa conversación está en modo temporal. Se pinta en mayúsculas y va muy justa de sitio.
  ///
  /// In es, this message translates to:
  /// **'TEMPORAL'**
  String get chatTemporalBadge;

  /// Subtítulo de la cabecera de la conversación en modo temporal; sustituye a conversationStatus. Se trunca si es largo.
  ///
  /// In es, this message translates to:
  /// **'Modo temporal · desaparece al leerse'**
  String get conversationHeaderTemporal;

  /// Pista del campo de escribir cuando la conversación está en modo temporal.
  ///
  /// In es, this message translates to:
  /// **'Mensaje temporal…'**
  String get conversationInputHintTemporal;

  /// Pista del gesto encima del campo de escribir, en modo fijo. El gesto es SIEMPRE hacia arriba: no cambiar la dirección al traducir.
  ///
  /// In es, this message translates to:
  /// **'Desliza hacia arriba para el modo temporal'**
  String get conversationHintToTemporal;

  /// Pista del gesto en modo temporal. Se sale del modo con el MISMO gesto hacia arriba con el que se entra: no cambiar la dirección al traducir.
  ///
  /// In es, this message translates to:
  /// **'Desliza hacia arriba para volver al modo fijo'**
  String get conversationHintToFixed;

  /// Etiqueta de accesibilidad del avatar y el nombre de la cabecera de la conversación: abren la ficha de esa persona.
  ///
  /// In es, this message translates to:
  /// **'Ver el perfil de {name}'**
  String conversationOpenProfile(String name);

  /// Botón de la cámara del compositor (etiqueta de accesibilidad) y título de la hoja que pregunta de dónde sale la foto.
  ///
  /// In es, this message translates to:
  /// **'Enviar una foto'**
  String get conversationSendPhoto;

  /// Etiqueta de accesibilidad del botón de llamada de voz en la cabecera de la conversación.
  ///
  /// In es, this message translates to:
  /// **'Llamada de voz'**
  String get conversationCallVoice;

  /// Etiqueta de accesibilidad del botón de videollamada en la cabecera de la conversación.
  ///
  /// In es, this message translates to:
  /// **'Videollamada'**
  String get conversationCallVideo;

  /// Etiqueta de accesibilidad del botón de cámara del compositor del chat (círculo de color); abre la cámara propia directamente.
  ///
  /// In es, this message translates to:
  /// **'Abrir la cámara'**
  String get conversationOpenCamera;

  /// Etiqueta de accesibilidad del icono de galería del compositor del chat.
  ///
  /// In es, this message translates to:
  /// **'Elegir de la galería'**
  String get conversationOpenGallery;

  /// Etiqueta de accesibilidad del icono de micrófono del compositor del chat.
  ///
  /// In es, this message translates to:
  /// **'Nota de voz'**
  String get conversationVoiceNote;

  /// Etiqueta de accesibilidad del icono de stickers del compositor y título de su hoja.
  ///
  /// In es, this message translates to:
  /// **'Stickers'**
  String get conversationStickers;

  /// Pista del micro del compositor: un toque empieza a grabar y sigue solo.
  ///
  /// In es, this message translates to:
  /// **'Toca para grabar; la flecha envía'**
  String get chatVoiceTapHint;

  /// Aviso de la barra de grabar en manos libres: la flecha envía.
  ///
  /// In es, this message translates to:
  /// **'La flecha envía'**
  String get chatVoiceTapToSend;

  /// Etiqueta de la papelera de la barra de grabar: tira la nota.
  ///
  /// In es, this message translates to:
  /// **'Descartar la nota de voz'**
  String get chatVoiceCancel;

  /// Etiqueta de accesibilidad del botón de enviar del compositor del chat.
  ///
  /// In es, this message translates to:
  /// **'Enviar'**
  String get conversationSend;

  /// Etiqueta del mismo botón mientras se está grabando una nota de voz: enviarla.
  ///
  /// In es, this message translates to:
  /// **'Enviar la nota de voz'**
  String get chatVoiceSend;

  /// Aviso de la barra de grabar: arrastrar a la izquierda cancela.
  ///
  /// In es, this message translates to:
  /// **'Desliza para cancelar'**
  String get chatVoiceSlideCancel;

  /// Aviso de la barra de grabar cuando ya se ha arrastrado lo suficiente para cancelar.
  ///
  /// In es, this message translates to:
  /// **'Suelta para cancelar'**
  String get chatVoiceCancelRelease;

  /// Aviso al cancelar una nota de voz.
  ///
  /// In es, this message translates to:
  /// **'Nota de voz cancelada'**
  String get chatVoiceCancelled;

  /// Aviso al soltar el micro antes de grabar nada.
  ///
  /// In es, this message translates to:
  /// **'Demasiado corta: grábala un poco más'**
  String get chatVoiceTooShort;

  /// Aviso al llegar al tope de dos minutos de una nota de voz.
  ///
  /// In es, this message translates to:
  /// **'Dos minutos es el máximo: se envía lo grabado'**
  String get chatVoiceMaxReached;

  /// Aviso cuando se deniega el permiso del micrófono.
  ///
  /// In es, this message translates to:
  /// **'moodi necesita permiso del micrófono para grabar'**
  String get chatVoiceNoPermission;

  /// Aviso de error al grabar una nota de voz.
  ///
  /// In es, this message translates to:
  /// **'No se pudo grabar la nota de voz'**
  String get chatVoiceRecordError;

  /// Aviso de error al enviar una nota de voz.
  ///
  /// In es, this message translates to:
  /// **'No se pudo enviar la nota de voz'**
  String get chatVoiceSendError;

  /// Aviso de error al reproducir una nota de voz.
  ///
  /// In es, this message translates to:
  /// **'No se pudo reproducir la nota de voz'**
  String get chatVoicePlayError;

  /// Etiqueta de accesibilidad del botón de reproducir de una nota de voz.
  ///
  /// In es, this message translates to:
  /// **'Reproducir la nota de voz'**
  String get chatVoicePlay;

  /// Etiqueta de accesibilidad del botón de pausar de una nota de voz.
  ///
  /// In es, this message translates to:
  /// **'Pausar la nota de voz'**
  String get chatVoicePause;

  /// Título de la hoja de stickers del chat (los 6 moods de moodi).
  ///
  /// In es, this message translates to:
  /// **'Elige un sticker'**
  String get chatStickersTitle;

  /// Etiqueta de accesibilidad del botón de reproducir de una burbuja de contenido compartido en el chat.
  ///
  /// In es, this message translates to:
  /// **'Reproducir'**
  String get chatSharedPlay;

  /// Etiqueta de accesibilidad del icono de reenviar de una burbuja de contenido compartido en el chat.
  ///
  /// In es, this message translates to:
  /// **'Reenviar'**
  String get chatSharedForward;

  /// Estado de la pantalla de llamada mientras conecta (o mientras se piden permisos de cámara/micrófono).
  ///
  /// In es, this message translates to:
  /// **'Contactando…'**
  String get callConnecting;

  /// Etiqueta de accesibilidad del botón de minimizar de la pantalla de llamada.
  ///
  /// In es, this message translates to:
  /// **'Minimizar la llamada'**
  String get callMinimize;

  /// Etiqueta de accesibilidad del botón de más opciones de la pantalla de llamada, y título de su hoja.
  ///
  /// In es, this message translates to:
  /// **'Más opciones'**
  String get callMore;

  /// Opción de la hoja de más opciones de la llamada: alterna entre cámara frontal y trasera.
  ///
  /// In es, this message translates to:
  /// **'Cambiar de cámara'**
  String get callSwitchCamera;

  /// Etiqueta de accesibilidad del control de cámara de la pantalla de llamada.
  ///
  /// In es, this message translates to:
  /// **'Cámara'**
  String get callToggleCamera;

  /// Etiqueta de accesibilidad del control de micrófono de la pantalla de llamada.
  ///
  /// In es, this message translates to:
  /// **'Micrófono'**
  String get callToggleMic;

  /// Etiqueta de accesibilidad del control de altavoz de la pantalla de llamada.
  ///
  /// In es, this message translates to:
  /// **'Altavoz'**
  String get callToggleSpeaker;

  /// Etiqueta de accesibilidad del botón rojo de colgar de la pantalla de llamada.
  ///
  /// In es, this message translates to:
  /// **'Colgar'**
  String get callHangup;

  /// Aviso en la pantalla de llamada cuando el navegador o el sistema deniega cámara/micrófono.
  ///
  /// In es, this message translates to:
  /// **'No se pudo acceder a la cámara o al micrófono'**
  String get callPermissionDenied;

  /// Aviso flotante al entrar en el modo temporal de la conversación.
  ///
  /// In es, this message translates to:
  /// **'Modo temporal'**
  String get toastChatModeTemporal;

  /// Aviso flotante al volver al modo fijo de la conversación.
  ///
  /// In es, this message translates to:
  /// **'Modo fijo'**
  String get toastChatModeFixed;

  /// Aviso flotante si falla el cambio de modo de la conversación.
  ///
  /// In es, this message translates to:
  /// **'No se pudo cambiar el modo.'**
  String get toastChatModeError;

  /// Aviso flotante si desde la conversación no se puede abrir la ficha de la otra persona (cuenta borrada o sin red).
  ///
  /// In es, this message translates to:
  /// **'No se pudo abrir su perfil.'**
  String get toastProfileOpenError;

  /// Segunda opción de la hoja de enviar foto, y cabecera del visor de esa foto. Es el nombre de la función; conviene el mismo que usan las demás apps en ese idioma.
  ///
  /// In es, this message translates to:
  /// **'Ver una vez'**
  String get chatPhotoOnceTitle;

  /// Cabecera del visor a pantalla completa de una foto normal del chat.
  ///
  /// In es, this message translates to:
  /// **'Foto'**
  String get chatPhotoViewerTitle;

  /// Estado de una foto normal del chat antes de haberla mirado: no se ve como miniatura, hay que tocarla.
  ///
  /// In es, this message translates to:
  /// **'Toca para ver la foto'**
  String get chatPhotoTapToView;

  /// Texto de la burbuja de un vídeo del chat, antes de abrirlo.
  ///
  /// In es, this message translates to:
  /// **'Toca para ver el vídeo'**
  String get chatVideoTapToPlay;

  /// Aviso al intentar mandar por el chat un vídeo recién grabado, que todavía no llega con portada.
  ///
  /// In es, this message translates to:
  /// **'Por el chat todavía no se puede mandar vídeo'**
  String get chatVideoNotYet;

  /// Título del visor a pantalla completa de un vídeo del chat.
  ///
  /// In es, this message translates to:
  /// **'Vídeo'**
  String get chatVideoViewerTitle;

  /// Etiqueta del botón de cerrar el editor de envío del chat.
  ///
  /// In es, this message translates to:
  /// **'Cerrar'**
  String get editorClose;

  /// Botón "Aa" del editor: añade un texto sobre la foto.
  ///
  /// In es, this message translates to:
  /// **'Añadir texto'**
  String get editorText;

  /// Botón del editor: añade una pegatina de mood sobre la foto.
  ///
  /// In es, this message translates to:
  /// **'Añadir sticker'**
  String get editorSticker;

  /// Botón del editor: pincel para dibujar a mano alzada.
  ///
  /// In es, this message translates to:
  /// **'Dibujar'**
  String get editorDraw;

  /// Botón del editor: guarda la foto en el dispositivo.
  ///
  /// In es, this message translates to:
  /// **'Guardar en el dispositivo'**
  String get editorSave;

  /// Botón del editor: deshace lo último que se añadió.
  ///
  /// In es, this message translates to:
  /// **'Deshacer'**
  String get editorUndo;

  /// Aviso al descargar la foto desde el editor en la web.
  ///
  /// In es, this message translates to:
  /// **'Descargada'**
  String get editorSaved;

  /// Aviso al guardar la foto desde el editor en el móvil.
  ///
  /// In es, this message translates to:
  /// **'Guardada en la carpeta de moodi'**
  String get editorSavedApp;

  /// Aviso de error al guardar la foto desde el editor.
  ///
  /// In es, this message translates to:
  /// **'No se pudo guardar'**
  String get editorSaveError;

  /// Píldora del editor, encendida: quien la recibe puede volver a verla.
  ///
  /// In es, this message translates to:
  /// **'Permitir ver de nuevo'**
  String get editorAllowReplay;

  /// Píldora del editor, apagada: la foto se ve una sola vez.
  ///
  /// In es, this message translates to:
  /// **'Se ve una sola vez'**
  String get editorOnceOnly;

  /// Estado del reloj de la barra de enviar foto cuando esta DESMARCADO: la foto no se borra al abrirla. Es el contrario de editorOnceOnly.
  ///
  /// In es, this message translates to:
  /// **'Se queda en el chat'**
  String get editorStaysInChat;

  /// Botón de enviar del editor.
  ///
  /// In es, this message translates to:
  /// **'Enviar'**
  String get editorSend;

  /// Título de la hoja de escribir un texto sobre la foto.
  ///
  /// In es, this message translates to:
  /// **'Escribe algo'**
  String get editorTextTitle;

  /// Marcador del campo de texto del editor.
  ///
  /// In es, this message translates to:
  /// **'Tu texto'**
  String get editorTextHint;

  /// Botón de añadir el texto escrito a la foto.
  ///
  /// In es, this message translates to:
  /// **'Añadir'**
  String get editorTextAdd;

  /// Aviso al intentar dibujar sobre un vídeo, que no se puede.
  ///
  /// In es, this message translates to:
  /// **'Sobre un vídeo todavía no se puede escribir ni dibujar'**
  String get editorNoVideoTools;

  /// Boton para volver a abrir una foto normal del chat que ya se vio una vez. Se puede tocar las veces que haga falta.
  ///
  /// In es, this message translates to:
  /// **'Ver de nuevo'**
  String get chatPhotoViewAgain;

  /// Título de la hoja que confirma abrir una foto de ver una vez.
  ///
  /// In es, this message translates to:
  /// **'Abrir la foto'**
  String get chatPhotoOpenTitle;

  /// Cuerpo de la hoja de confirmación. {name} es el nombre de quien la mandó.
  ///
  /// In es, this message translates to:
  /// **'Solo se puede abrir una vez. Al cerrarla desaparece para los dos, y {name} no la puede volver a enviar.'**
  String chatPhotoOpenBody(String name);

  /// Botón que abre de verdad la foto de ver una vez. Es un viaje de ida.
  ///
  /// In es, this message translates to:
  /// **'Abrir una vez'**
  String get chatPhotoOpenConfirm;

  /// Botón para cerrar la confirmación sin gastar la única vez que hay.
  ///
  /// In es, this message translates to:
  /// **'Ahora no'**
  String get chatPhotoOpenLater;

  /// Pie del visor mientras se mira una foto de ver una vez.
  ///
  /// In es, this message translates to:
  /// **'Al cerrar, esta foto desaparece.'**
  String get chatPhotoOnceViewerNote;

  /// Título del sobre cerrado que ocupa el sitio de la foto en el hilo.
  ///
  /// In es, this message translates to:
  /// **'Foto de ver una vez'**
  String get chatPhotoOnceLabel;

  /// Estado del sobre para quien la mandó, una vez abierta. {time} es una hora tipo 23:14.
  ///
  /// In es, this message translates to:
  /// **'Abierta a las {time}'**
  String chatPhotoOnceOpenedAt(String time);

  /// Estado del sobre para quien la recibió y ya la abrió.
  ///
  /// In es, this message translates to:
  /// **'Abierta. Ya no está.'**
  String get chatPhotoOnceOpenedGone;

  /// Estado del sobre cuando pasaron las 24 h y nadie la abrió.
  ///
  /// In es, this message translates to:
  /// **'Caducada sin abrir'**
  String get chatPhotoOnceExpired;

  /// Estado del sobre para quien la mandó mientras el otro no la abre.
  ///
  /// In es, this message translates to:
  /// **'Sin abrir'**
  String get chatPhotoOnceUnopened;

  /// Estado del sobre para quien la recibe y todavía puede abrirla.
  ///
  /// In es, this message translates to:
  /// **'Se abre una vez y desaparece'**
  String get chatPhotoOnceTapToOpen;

  /// Lo que dice el reloj de la foto de ver una vez a un lector de pantalla. En la pastilla se ve "10s", que es lo que cabe; hablado hay que decirlo con palabras.
  ///
  /// In es, this message translates to:
  /// **'Quedan {n} segundos'**
  String chatPhotoOnceSecondsLeft(int n);

  /// Nombre del filtro sin efecto, en el carrusel de la camara propia (S70).
  ///
  /// In es, this message translates to:
  /// **'Normal'**
  String get filterNormal;

  /// Filtro de imagen: escala de grises.
  ///
  /// In es, this message translates to:
  /// **'Blanco y negro'**
  String get filterByn;

  /// Filtro de imagen: contraste elevado.
  ///
  /// In es, this message translates to:
  /// **'Alto contraste'**
  String get filterContraste;

  /// Filtro de imagen: aire de foto de carrete antigua.
  ///
  /// In es, this message translates to:
  /// **'Vintage'**
  String get filterVintage;

  /// Filtro de imagen: tono sepia.
  ///
  /// In es, this message translates to:
  /// **'Sepia'**
  String get filterSepia;

  /// Filtro de imagen: tonos calidos (rojo/amarillo).
  ///
  /// In es, this message translates to:
  /// **'Calido'**
  String get filterCalido;

  /// Filtro de imagen: tonos frios (azul).
  ///
  /// In es, this message translates to:
  /// **'Frio'**
  String get filterFrio;

  /// Filtro de imagen: color mas intenso.
  ///
  /// In es, this message translates to:
  /// **'Saturado'**
  String get filterSaturado;

  /// Filtro de imagen: bordes oscurecidos.
  ///
  /// In es, this message translates to:
  /// **'Vineta'**
  String get filterVinieta;

  /// Filtro de realidad aumentada: orejas de gato sobre la cara detectada.
  ///
  /// In es, this message translates to:
  /// **'Orejas'**
  String get filterOrejas;

  /// Filtro de realidad aumentada: corazones sobre los ojos.
  ///
  /// In es, this message translates to:
  /// **'Corazones'**
  String get filterCorazones;

  /// Filtro de realidad aumentada: gafas de sol dibujadas sobre los ojos.
  ///
  /// In es, this message translates to:
  /// **'Gafas de sol'**
  String get filterGafas;

  /// Filtro de realidad aumentada: diadema de florecillas sobre la frente.
  ///
  /// In es, this message translates to:
  /// **'Flores'**
  String get filterFlores;

  /// Filtro de realidad aumentada: corona dorada sobre la cabeza.
  ///
  /// In es, this message translates to:
  /// **'Corona'**
  String get filterCorona;

  /// Filtro de estilo: contraste y color muy subidos, vineta y grano; la foto entera cambia de aspecto.
  ///
  /// In es, this message translates to:
  /// **'Comic'**
  String get filterComic;

  /// Filtro de estilo: duotono violeta y cian con halo de luz.
  ///
  /// In es, this message translates to:
  /// **'Neon'**
  String get filterNeon;

  /// Filtro de estilo: pastel suave con halo y grano.
  ///
  /// In es, this message translates to:
  /// **'Sueno'**
  String get filterSueno;

  /// Filtro de realidad aumentada: aro de angel flotando sobre la cabeza.
  ///
  /// In es, this message translates to:
  /// **'Aureola'**
  String get filterAureola;

  /// Aviso al terminar de grabar cuando el micrófono no dejó entrar.
  ///
  /// In es, this message translates to:
  /// **'El vídeo sale sin sonido: no se pudo usar el micrófono.'**
  String get cameraNoMic;

  /// Filtro de realidad aumentada: chistera apoyada en lo alto de la cabeza.
  ///
  /// In es, this message translates to:
  /// **'Chistera'**
  String get filterSombrero;

  /// Filtro de realidad aumentada: auriculares de diadema sobre las orejas.
  ///
  /// In es, this message translates to:
  /// **'Cascos'**
  String get filterAuriculares;

  /// Filtro de realidad aumentada: orejas caidas, nariz y lengua de perro.
  ///
  /// In es, this message translates to:
  /// **'Perrito'**
  String get filterPerro;

  /// Título de la galería que abre la burbuja del + al final del carrusel de filtros.
  ///
  /// In es, this message translates to:
  /// **'Más filtros'**
  String get filterGalleryTitle;

  /// No description provided for @filterGallerySubtitle.
  ///
  /// In es, this message translates to:
  /// **'Enciende los que quieras ver en el carrusel.'**
  String get filterGallerySubtitle;

  /// No description provided for @filterGalleryServer.
  ///
  /// In es, this message translates to:
  /// **'Se bajan del servidor (todavía no)'**
  String get filterGalleryServer;

  /// Aviso flotante cuando un filtro de realidad aumentada no puede aplicarse (web, o no se detecto ninguna cara) y la foto sale sin tocar.
  ///
  /// In es, this message translates to:
  /// **'Este filtro no esta disponible aqui: se manda la foto sin efecto.'**
  String get cameraFilterUnavailable;

  /// Aviso flotante si falla el envío de una foto por el chat.
  ///
  /// In es, this message translates to:
  /// **'No se pudo enviar la foto.'**
  String get toastPhotoSendError;

  /// Aviso flotante si falla la apertura de una foto de ver una vez.
  ///
  /// In es, this message translates to:
  /// **'No se pudo abrir la foto.'**
  String get toastPhotoOpenError;

  /// Cabecera de la pantalla de la cámara (S70).
  ///
  /// In es, this message translates to:
  /// **'Nueva foto'**
  String get cameraTitle;

  /// Mientras arranca el visor de la cámara.
  ///
  /// In es, this message translates to:
  /// **'Abriendo la cámara…'**
  String get cameraOpening;

  /// Por qué no hay visor en la web servida por HTTP. Misma limitación que la geolocalización.
  ///
  /// In es, this message translates to:
  /// **'El navegador sólo da la cámara por HTTPS.'**
  String get cameraNoHttps;

  /// Por qué no hay visor cuando el aparato no tiene cámara.
  ///
  /// In es, this message translates to:
  /// **'Aquí no hay cámara disponible.'**
  String get cameraUnavailable;

  /// Por qué no hay visor cuando el permiso de cámara está denegado.
  ///
  /// In es, this message translates to:
  /// **'El navegador tiene bloqueada la cámara. Permítela en el candado de la barra de direcciones.'**
  String get cameraBlocked;

  /// Por qué no hay visor cuando el aparato está cogido por otra aplicación o pestaña.
  ///
  /// In es, this message translates to:
  /// **'La cámara no arranca: puede que la esté usando otro programa o que el sistema la tenga bloqueada.'**
  String get cameraBusy;

  /// Aviso flotante al intentar encender el flash donde no lo hay.
  ///
  /// In es, this message translates to:
  /// **'Esta cámara no tiene flash.'**
  String get cameraNoFlash;

  /// Pastilla del conmutador de la cámara: hacer la foto en el momento.
  ///
  /// In es, this message translates to:
  /// **'Ahora'**
  String get cameraNow;

  /// Pastilla del conmutador de la cámara: coger una foto ya hecha.
  ///
  /// In es, this message translates to:
  /// **'Galería'**
  String get cameraGallery;

  /// Titular de S71: la rejilla de moods es obligatoria.
  ///
  /// In es, this message translates to:
  /// **'¿Con qué mood?'**
  String get publishQuestion;

  /// Botón que abre el menú de compartir del sistema con la tarjeta.
  ///
  /// In es, this message translates to:
  /// **'Compartir'**
  String get shareTitle;

  /// Cabecera de S73, la pantalla que cierra el flujo de la foto.
  ///
  /// In es, this message translates to:
  /// **'Publicada'**
  String get sharePublishedTitle;

  /// Reclamo de la tarjeta que se comparte en redes.
  ///
  /// In es, this message translates to:
  /// **'¡Encuéntrame en moodi!'**
  String get shareCardFindMe;

  /// Pastilla de la tarjeta: la foto caduca en 24 horas.
  ///
  /// In es, this message translates to:
  /// **'24 h'**
  String get shareCard24h;

  /// Aviso cuando no se puede publicar directamente y la imagen acaba en Descargas.
  ///
  /// In es, this message translates to:
  /// **'Imagen descargada: súbela tú a tu historia'**
  String get shareDownloaded;

  /// Aviso cuando la app de destino no está instalada. {app} es una marca (Instagram, WhatsApp) o shareSomeApp.
  ///
  /// In es, this message translates to:
  /// **'No tienes {app} en este móvil'**
  String shareNoApp(String app);

  /// Relleno de shareNoApp cuando no sabemos qué app era. Va dentro de la frase, en minúscula.
  ///
  /// In es, this message translates to:
  /// **'esa app'**
  String get shareSomeApp;

  /// Aviso flotante si falla el compartir.
  ///
  /// In es, this message translates to:
  /// **'No se pudo compartir la tarjeta.'**
  String get shareError;

  /// Título de la pantalla de perfil propio.
  ///
  /// In es, this message translates to:
  /// **'Mi perfil'**
  String get profileTitle;

  /// Pastilla del perfil propio cuando no hay mood activo; lleva a Home.
  ///
  /// In es, this message translates to:
  /// **'Elige tu mood'**
  String get profileChooseMood;

  /// Título de la pantalla de editar perfil y fila de Ajustes que lleva a ella.
  ///
  /// In es, this message translates to:
  /// **'Editar perfil'**
  String get editProfileTitle;

  /// Etiqueta del campo de nombre al editar.
  ///
  /// In es, this message translates to:
  /// **'Nombre'**
  String get fieldName;

  /// Etiqueta del campo de descripción al editar.
  ///
  /// In es, this message translates to:
  /// **'Descripción'**
  String get fieldBio;

  /// Etiqueta del campo de edad al editar y de la tarjeta de edad de la ficha. El campo está bloqueado: la fecha de nacimiento no se cambia.
  ///
  /// In es, this message translates to:
  /// **'Edad'**
  String get fieldAge;

  /// Valor del campo de edad: los años y la fecha de nacimiento ya formateada.
  ///
  /// In es, this message translates to:
  /// **'{age} años · {date}'**
  String editProfileAgeValue(int age, String date);

  /// Aviso flotante tras guardar el perfil.
  ///
  /// In es, this message translates to:
  /// **'Perfil actualizado'**
  String get toastProfileUpdated;

  /// Fila de la hoja que pregunta de dónde sale la foto.
  ///
  /// In es, this message translates to:
  /// **'Hacer una foto'**
  String get photoSourceCamera;

  /// Fila de la hoja que pregunta de dónde sale la foto.
  ///
  /// In es, this message translates to:
  /// **'Elegir de la galería'**
  String get photoSourceGallery;

  /// Encabezado de la fila de historias que se quedan en el perfil al caducar.
  ///
  /// In es, this message translates to:
  /// **'Historias destacadas'**
  String get sectionHighlights;

  /// Encabezado de las historias vivas en el perfil propio.
  ///
  /// In es, this message translates to:
  /// **'Tus fotos de hoy'**
  String get sectionPhotosToday;

  /// Nota a la derecha del encabezado de las fotos de hoy.
  ///
  /// In es, this message translates to:
  /// **'Duran 24 h'**
  String get photosTodayNote;

  /// Círculo discontinuo para subir una historia nueva. Muy corto: va debajo de un círculo pequeño.
  ///
  /// In es, this message translates to:
  /// **'Nueva'**
  String get storyNew;

  /// Pie del círculo de una historia caducada que se queda en el perfil.
  ///
  /// In es, this message translates to:
  /// **'Destacada'**
  String get storyHighlighted;

  /// Hueco discontinuo de la rejilla de fotos de hoy.
  ///
  /// In es, this message translates to:
  /// **'Subir'**
  String get gridUpload;

  /// Lo que le queda a una historia, en minutos. Va en una pastilla pequeña: cuanto más corto, mejor.
  ///
  /// In es, this message translates to:
  /// **'{minutes} min'**
  String timeLeftMinutes(int minutes);

  /// Lo que le queda a una historia, en horas.
  ///
  /// In es, this message translates to:
  /// **'{hours} h'**
  String timeLeftHours(int hours);

  /// Cabecera del visor con una historia todavía viva. {left} es lo que le queda ('3 h').
  ///
  /// In es, this message translates to:
  /// **'Historia · {left}'**
  String viewerStoryLive(String left);

  /// Cabecera del visor con una historia caducada que sigue en el perfil.
  ///
  /// In es, this message translates to:
  /// **'Historia destacada'**
  String get viewerStoryHighlighted;

  /// Cabecera del visor con una foto de la galería permanente.
  ///
  /// In es, this message translates to:
  /// **'Foto de perfil'**
  String get viewerProfilePhoto;

  /// Cuando la imagen no carga dentro del visor.
  ///
  /// In es, this message translates to:
  /// **'No se pudo cargar la foto'**
  String get viewerLoadError;

  /// Botón del visor: que la historia se vaya al caducar.
  ///
  /// In es, this message translates to:
  /// **'Quitar de destacadas'**
  String get storyUnhighlight;

  /// Botón del visor: que la historia se quede en el perfil al caducar.
  ///
  /// In es, this message translates to:
  /// **'Destacar en mi perfil'**
  String get storyHighlight;

  /// Aviso flotante al quitar una historia de destacadas.
  ///
  /// In es, this message translates to:
  /// **'Al caducar se irá a tu archivo'**
  String get toastStoryWillExpire;

  /// Aviso flotante al destacar una historia.
  ///
  /// In es, this message translates to:
  /// **'Se quedará en tu perfil como destacada'**
  String get toastStoryKept;

  /// Overline de la hoja que sale al mantener pulsada una historia en el perfil propio.
  ///
  /// In es, this message translates to:
  /// **'Historia'**
  String get storyMenuTitle;

  /// Subtítulo de la fila 'Quitar de destacadas' cuando la historia ya caducó.
  ///
  /// In es, this message translates to:
  /// **'Ya caducó: se borrará para siempre'**
  String get storyUnhighlightExpiredHint;

  /// Toast al tocar un destacado agrupado cuyas fotos ya no existen.
  ///
  /// In es, this message translates to:
  /// **'Este destacado se ha quedado sin historias.'**
  String get highlightEmptyHint;

  /// Título de la hoja para renombrar un destacado, elegir sus historias o borrarlo.
  ///
  /// In es, this message translates to:
  /// **'Editar destacado'**
  String get highlightEditTitle;

  /// Título centrado de la cabecera de EditarDestacadoScreen (pantalla completa).
  ///
  /// In es, this message translates to:
  /// **'Editar'**
  String get highlightEditScreenTitle;

  /// Pestaña de EditarDestacadoScreen con las historias que ya lleva el destacado.
  ///
  /// In es, this message translates to:
  /// **'Seleccionado'**
  String get highlightTabSelected;

  /// Pestaña de EditarDestacadoScreen con el resto de historias destacadas del usuario, para añadir.
  ///
  /// In es, this message translates to:
  /// **'Historias'**
  String get highlightTabStories;

  /// Hint del campo de nombre de un destacado.
  ///
  /// In es, this message translates to:
  /// **'Nombre del destacado'**
  String get highlightNameHint;

  /// Overline de la rejilla de historias que se pueden meter en el destacado.
  ///
  /// In es, this message translates to:
  /// **'Elige las historias'**
  String get highlightChooseLabel;

  /// La rejilla de elegir historias de un destacado, sin nada que elegir.
  ///
  /// In es, this message translates to:
  /// **'Todavía no tienes historias destacadas para agrupar.'**
  String get highlightNoStories;

  /// Menú del destacado (pulsación larga en el perfil): borra la CARPETA, no las fotos. El rótulo lo dice en voz alta porque el anterior ("Eliminar historia destacada") hacía pensar que se perdía la historia y la gente no se atrevía a tocarlo.
  ///
  /// In es, this message translates to:
  /// **'Eliminar el destacado (las historias se quedan)'**
  String get highlightDelete;

  /// Menú del destacado: lo quita de la fila del perfil sin borrar nada (se guarda con su nombre y sus historias). Opera sobre la carpeta entera, no sobre una historia.
  ///
  /// In es, this message translates to:
  /// **'Archivar el destacado (se quita del perfil)'**
  String get highlightArchive;

  /// Opción del menú de un destacado y título de la hoja para elegir a qué chat de moodi mandarlo.
  ///
  /// In es, this message translates to:
  /// **'Enviar a...'**
  String get highlightSendTo;

  /// Aviso al tocar Enviar a... sin ningún chat abierto.
  ///
  /// In es, this message translates to:
  /// **'Todavía no tienes ningún chat ni grupo abierto'**
  String get highlightSendToEmpty;

  /// Mensaje que se manda a un chat o a un grupo al enviar un destacado. Sin enlace: moodi no tiene páginas web.
  ///
  /// In es, this message translates to:
  /// **'Mira mi destacado \"{nombre}\" en mi perfil'**
  String highlightSendMessage(String nombre);

  /// Enlace dentro de Editar destacado para elegir qué foto hace de portada del círculo.
  ///
  /// In es, this message translates to:
  /// **'Editar portada'**
  String get highlightEditCover;

  /// Botón para guardar y cerrar la hoja de editar un destacado.
  ///
  /// In es, this message translates to:
  /// **'Listo'**
  String get highlightDoneButton;

  /// Confirmación al archivar un destacado.
  ///
  /// In es, this message translates to:
  /// **'Destacado archivado'**
  String get toastHighlightArchived;

  /// Confirmación al mandar un destacado por chat.
  ///
  /// In es, this message translates to:
  /// **'Enviado'**
  String get toastHighlightSent;

  /// Aviso flotante al copiar el enlace al portapapeles.
  ///
  /// In es, this message translates to:
  /// **'Enlace copiado'**
  String get toastLinkCopied;

  /// Título de la hoja para elegir a qué destacado agrupado se añade una historia, y fila del menú de una historia que abre esa hoja.
  ///
  /// In es, this message translates to:
  /// **'Añadir a un destacado'**
  String get highlightAddTitle;

  /// Opción para crear un destacado nuevo desde la hoja de 'Añadir a un destacado'.
  ///
  /// In es, this message translates to:
  /// **'Crear destacado nuevo'**
  String get highlightNewOne;

  /// Título de la hoja para ponerle nombre a un destacado nuevo.
  ///
  /// In es, this message translates to:
  /// **'Nuevo destacado'**
  String get highlightNewTitle;

  /// Toast al crear o editar un destacado con éxito.
  ///
  /// In es, this message translates to:
  /// **'Destacado guardado.'**
  String get toastHighlightSaved;

  /// Toast al borrar un destacado agrupado (las historias siguen en el perfil).
  ///
  /// In es, this message translates to:
  /// **'Destacado borrado'**
  String get toastHighlightDeleted;

  /// Toast de error al crear, editar o borrar un destacado.
  ///
  /// In es, this message translates to:
  /// **'No se pudo guardar el destacado.'**
  String get toastHighlightError;

  /// Toast al intentar añadir una historia a un destacado que ya la tiene.
  ///
  /// In es, this message translates to:
  /// **'Esa historia ya está en ese destacado.'**
  String get toastHighlightAlready;

  /// Título de la hoja que pregunta, al publicar una historia, si se le quiere añadir música de fondo.
  ///
  /// In es, this message translates to:
  /// **'¿Le pones música?'**
  String get musicAskTitle;

  /// Cuerpo de la hoja que pregunta si se añade música a la historia.
  ///
  /// In es, this message translates to:
  /// **'Música libre de derechos, de la biblioteca de Pixabay. Es opcional.'**
  String get musicAskBody;

  /// Botón que abre el buscador de música de Pixabay.
  ///
  /// In es, this message translates to:
  /// **'Buscar canción'**
  String get musicAskYes;

  /// Botón para seguir publicando la historia sin música.
  ///
  /// In es, this message translates to:
  /// **'Publicar sin música'**
  String get musicAskNo;

  /// Título del buscador de canciones de Pixabay Music.
  ///
  /// In es, this message translates to:
  /// **'Música para tu historia'**
  String get musicPickerTitle;

  /// Hint del campo de búsqueda del buscador de música.
  ///
  /// In es, this message translates to:
  /// **'Busca una canción'**
  String get musicSearchHint;

  /// El buscador de música, sin resultados para lo que se ha escrito.
  ///
  /// In es, this message translates to:
  /// **'Sin resultados. Prueba con otra palabra.'**
  String get musicSearchEmpty;

  /// Error de red o de la API al buscar canciones en Pixabay.
  ///
  /// In es, this message translates to:
  /// **'No se pudo buscar música ahora mismo.'**
  String get musicSearchError;

  /// Aviso cuando no hay PIXABAY_API_KEY configurada al compilar la app.
  ///
  /// In es, this message translates to:
  /// **'La música todavía no está disponible: falta configurar la clave de Pixabay.'**
  String get musicNotConfigured;

  /// Etiqueta del deslizador de segundo de inicio del fragmento de música.
  ///
  /// In es, this message translates to:
  /// **'Empieza en'**
  String get musicTrimStart;

  /// Etiqueta del deslizador de duración del fragmento de música (15-30 s).
  ///
  /// In es, this message translates to:
  /// **'Dura'**
  String get musicTrimLength;

  /// Botón para previsualizar el fragmento de música elegido.
  ///
  /// In es, this message translates to:
  /// **'Escuchar el fragmento'**
  String get musicPlayPreview;

  /// Botón para parar la vista previa de música que está sonando.
  ///
  /// In es, this message translates to:
  /// **'Parar'**
  String get musicStopPreview;

  /// Error al intentar escuchar la vista previa de una canción de Pixabay.
  ///
  /// In es, this message translates to:
  /// **'No se pudo reproducir esa canción.'**
  String get musicPreviewError;

  /// Botón que confirma el fragmento de música elegido y lo adjunta a la historia.
  ///
  /// In es, this message translates to:
  /// **'Añadir a la historia'**
  String get musicAttach;

  /// Botón para volver al buscador desde la pantalla de recorte.
  ///
  /// In es, this message translates to:
  /// **'Cambiar de canción'**
  String get musicChangeSong;

  /// Título de la hoja de confirmación al quitar de destacadas una historia ya caducada.
  ///
  /// In es, this message translates to:
  /// **'¿Quitarla de destacadas?'**
  String get storyRemoveForeverTitle;

  /// Cuerpo de esa hoja: explica que quitar la destacada de una caducada es borrarla.
  ///
  /// In es, this message translates to:
  /// **'Esta historia ya caducó: lo único que la mantiene en tu perfil es estar destacada. Si la quitas, se borra para siempre y no se puede recuperar.'**
  String get storyRemoveForeverBody;

  /// Botón rojo que confirma quitar de destacadas una historia caducada, o sea borrarla.
  ///
  /// In es, this message translates to:
  /// **'Quitar y borrar'**
  String get storyRemoveForeverConfirm;

  /// Aviso flotante tras quitar de destacadas una historia ya caducada.
  ///
  /// In es, this message translates to:
  /// **'Historia borrada para siempre'**
  String get toastStoryRemovedForever;

  /// Aviso flotante si falla destacar o quitar de destacadas.
  ///
  /// In es, this message translates to:
  /// **'No se pudo cambiar. Reintenta.'**
  String get toastStoryHighlightError;

  /// Botón del visor: que esa foto de galería sea el avatar.
  ///
  /// In es, this message translates to:
  /// **'Hacer foto principal'**
  String get makeMainPhoto;

  /// Aviso flotante al cambiar la foto principal.
  ///
  /// In es, this message translates to:
  /// **'Ya es tu foto principal'**
  String get toastMainPhoto;

  /// Aviso flotante al borrar una foto.
  ///
  /// In es, this message translates to:
  /// **'Foto eliminada'**
  String get toastPhotoDeleted;

  /// Aviso flotante si falla el borrado de la foto.
  ///
  /// In es, this message translates to:
  /// **'No se pudo eliminar.'**
  String get toastPhotoDeleteError;

  /// Aviso flotante mientras se sube la foto.
  ///
  /// In es, this message translates to:
  /// **'Subiendo la foto…'**
  String get toastUploadingPhoto;

  /// Aviso flotante tras publicar una historia desde el perfil. A las 24 h la historia no desaparece: pasa al archivo, y el aviso lo dice.
  ///
  /// In es, this message translates to:
  /// **'Historia publicada · a las 24 h pasa al archivo'**
  String get toastStoryPublished;

  /// Aviso flotante tras subir una foto de galería.
  ///
  /// In es, this message translates to:
  /// **'Foto añadida'**
  String get toastPhotoAdded;

  /// Aviso flotante si falla la subida.
  ///
  /// In es, this message translates to:
  /// **'No se pudo subir la foto.'**
  String get toastPhotoUploadError;

  /// Aviso flotante si el selector de fotos no arranca (web sin cámara o sin permiso).
  ///
  /// In es, this message translates to:
  /// **'No se pudo abrir la cámara.'**
  String get toastCameraOpenError;

  /// Aviso flotante si el disparador falla.
  ///
  /// In es, this message translates to:
  /// **'No se pudo hacer la foto.'**
  String get toastPhotoTakeError;

  /// Aviso flotante si no se puede abrir la galería.
  ///
  /// In es, this message translates to:
  /// **'No se pudo abrir la galería.'**
  String get toastGalleryError;

  /// Aviso flotante si falla la publicación de la historia.
  ///
  /// In es, this message translates to:
  /// **'No se pudo publicar la foto.'**
  String get toastPublishError;

  /// Error de subida: no hay sesión.
  ///
  /// In es, this message translates to:
  /// **'Necesitas iniciar sesión.'**
  String get photoErrorSignIn;

  /// Error de subida: el tipo de fichero no vale. Las siglas no se traducen.
  ///
  /// In es, this message translates to:
  /// **'Ese fichero no es una foto (JPG, PNG o WebP).'**
  String get photoErrorType;

  /// Error de subida: la foto pasa del tope de 8 MB que exigen las reglas de Storage.
  ///
  /// In es, this message translates to:
  /// **'La foto pesa demasiado (máximo 8 MB).'**
  String get photoErrorSize;

  /// Error al enviar una foto de "ver una vez" por el chat: esas van dentro de una callable y el tope es más bajo (4 MB).
  ///
  /// In es, this message translates to:
  /// **'La foto pesa demasiado para enviarla de ver una vez.'**
  String get photoErrorOneTimeSize;

  /// Error de subida: el servidor devolvió 403.
  ///
  /// In es, this message translates to:
  /// **'No tienes permiso para subir esa foto.'**
  String get photoErrorPermission;

  /// Pie del visor de historias cuando la historia es tuya: ni corazón ni respuesta.
  ///
  /// In es, this message translates to:
  /// **'Tu historia'**
  String get storyMine;

  /// Igual que storyMine con lo que le queda de vida. {left} viene ya escrito (storyLeftMinutes/Hours/storyExpired).
  ///
  /// In es, this message translates to:
  /// **'Tu historia · {left}'**
  String storyMineLeft(String left);

  /// Pista junto a la flecha hacia arriba en tu propia historia: deslizar enseña quién la ha visto.
  ///
  /// In es, this message translates to:
  /// **'Visto por'**
  String get storyViewersHint;

  /// Título de la hoja con la lista de quién ha visto tu historia.
  ///
  /// In es, this message translates to:
  /// **'Visto por'**
  String get storyViewersTitle;

  /// La hoja de vistas de tu historia, sin nadie todavía.
  ///
  /// In es, this message translates to:
  /// **'Todavía no la ha visto nadie.'**
  String get storyViewersEmpty;

  /// Sección del panel de estadísticas con quién le ha dado me gusta a tu historia.
  ///
  /// In es, this message translates to:
  /// **'Me gusta'**
  String get storyLikesTitle;

  /// La sección de me gusta de tu historia, sin nadie todavía.
  ///
  /// In es, this message translates to:
  /// **'Todavía no le ha dado me gusta nadie.'**
  String get storyLikesEmpty;

  /// Panel de estadisticas: la lista de vistas o me gusta ha fallado al cargar.
  ///
  /// In es, this message translates to:
  /// **'No se ha podido cargar. Inténtalo más tarde.'**
  String get storyStatsError;

  /// Panel de estadisticas: la lista no ha llegado en 8 s; se deja de girar el cargador.
  ///
  /// In es, this message translates to:
  /// **'No ha llegado la lista. Comprueba la conexión.'**
  String get storyStatsNoAnswer;

  /// Accesibilidad del corazón del visor que da me gusta a la historia (no al perfil).
  ///
  /// In es, this message translates to:
  /// **'Me gusta esta historia'**
  String get storyLikeGive;

  /// Accesibilidad del corazón del visor cuando ya le has dado me gusta a la historia.
  ///
  /// In es, this message translates to:
  /// **'Quitar el me gusta de esta historia'**
  String get storyLikeRemove;

  /// Accesibilidad del icono de ajustes del panel de estadísticas de tu historia.
  ///
  /// In es, this message translates to:
  /// **'Ajustes de la historia'**
  String get storyStatsSettings;

  /// Accesibilidad de la flecha de reenviar de una fila del panel de estadísticas.
  ///
  /// In es, this message translates to:
  /// **'Reenviar'**
  String get storyStatsForward;

  /// Aviso flotante de lo que el panel de estadísticas todavía no hace (ajustes, reenviar).
  ///
  /// In es, this message translates to:
  /// **'Disponible próximamente'**
  String get storyStatsSoon;

  /// Título de la confirmación de borrado desde el panel de estadísticas.
  ///
  /// In es, this message translates to:
  /// **'¿Borrar esta historia?'**
  String get storyStatsDeleteTitle;

  /// Cuerpo de la confirmación de borrado de una historia desde el panel de estadísticas.
  ///
  /// In es, this message translates to:
  /// **'Se borra para siempre: desaparece de tu perfil y de quien todavía no la haya visto.'**
  String get storyStatsDeleteBody;

  /// Lo que le queda a una historia cuando ya no le queda nada. Va detrás de 'Tu historia · ', en minúscula.
  ///
  /// In es, this message translates to:
  /// **'caducada'**
  String get storyExpired;

  /// Lo que le queda a tu historia, en minutos. Va detrás de 'Tu historia · ', en minúscula.
  ///
  /// In es, this message translates to:
  /// **'quedan {minutes} min'**
  String storyLeftMinutes(int minutes);

  /// Lo que le queda a tu historia, en horas. Va detrás de 'Tu historia · ', en minúscula.
  ///
  /// In es, this message translates to:
  /// **'quedan {hours} h'**
  String storyLeftHours(int hours);

  /// Pista de la barra de respuesta del visor de historias.
  ///
  /// In es, this message translates to:
  /// **'Responder a {name}…'**
  String storyReplyHint(String name);

  /// Aviso al responder a una historia de alguien con quien no hay conversación abierta.
  ///
  /// In es, this message translates to:
  /// **'Para escribirle, primero tenéis que conectar.'**
  String get storyReplyNeedsMood;

  /// Fila del menú ⋯ del visor de historias: denunciar la foto que se está viendo.
  ///
  /// In es, this message translates to:
  /// **'Denunciar esta historia'**
  String get storyMenuReport;

  /// Fila del menú ⋯ del visor de historias que lleva a la hoja de silenciar, reportar y bloquear el perfil.
  ///
  /// In es, this message translates to:
  /// **'Más opciones del perfil'**
  String get storyMenuProfileOptions;

  /// Etiqueta accesible del avatar y el nombre en la cabecera del visor de historias: abre la ficha.
  ///
  /// In es, this message translates to:
  /// **'Ver el perfil de {name}'**
  String storyOpenProfile(String name);

  /// Etiqueta de accesibilidad del boton ⋯ del visor de historias.
  ///
  /// In es, this message translates to:
  /// **'Más opciones de la historia'**
  String get storyA11yMenu;

  /// Etiqueta de accesibilidad de la X del visor de historias.
  ///
  /// In es, this message translates to:
  /// **'Cerrar la historia'**
  String get storyA11yClose;

  /// Aviso flotante tras responder a una historia.
  ///
  /// In es, this message translates to:
  /// **'Respuesta enviada'**
  String get toastReplySent;

  /// Aviso flotante si falla la respuesta a una historia.
  ///
  /// In es, this message translates to:
  /// **'No se pudo enviar la respuesta.'**
  String get toastReplyError;

  /// Cuándo se publicó algo, hace menos de un minuto. Va dentro de una línea de datos, en minúscula.
  ///
  /// In es, this message translates to:
  /// **'ahora mismo'**
  String get agoNow;

  /// Cuándo se publicó algo, en minutos. En minúscula.
  ///
  /// In es, this message translates to:
  /// **'hace {minutes} min'**
  String agoMinutes(int minutes);

  /// Cuándo se publicó algo, en horas. En minúscula.
  ///
  /// In es, this message translates to:
  /// **'hace {hours} h'**
  String agoHours(int hours);

  /// Título de la bandeja de corazones (S12). Es ANÓNIMA: aquí nunca sale un nombre.
  ///
  /// In es, this message translates to:
  /// **'Corazones'**
  String get heartsTitle;

  /// Etiqueta bajo el número grande de la cabecera rosa. Siempre en plural, va debajo de la cifra.
  ///
  /// In es, this message translates to:
  /// **'corazones hoy'**
  String get heartsToday;

  /// Etiqueta bajo el número pequeño de la cabecera rosa: corazones recibidos en total.
  ///
  /// In es, this message translates to:
  /// **'totales'**
  String get heartsTotal;

  /// Estado vacío de la bandeja de corazones.
  ///
  /// In es, this message translates to:
  /// **'Aún no tienes corazones'**
  String get heartsEmptyTitle;

  /// Vacío de la pantalla de corazones. Decía "Sin nombre: sólo el corazón" y era MENTIRA desde que el dueño pidió ver quién los da: los nuevos llevan nombre. De los antiguos no dice nada a propósito —en el vacío no hay ninguno— y su caso lo cuenta heartsLegacyRow.
  ///
  /// In es, this message translates to:
  /// **'Aparecen cuando alguien te lo envía, con su nombre.'**
  String get heartsEmptyBody;

  /// Un corazón de los ANTIGUOS, sin nombre porque se dio cuando la app prometía anonimato. Antes decía "Alguien te ha enviado un corazón", que hoy se lee como que ninguno tiene nombre.
  ///
  /// In es, this message translates to:
  /// **'Un corazón de antes, sin nombre'**
  String get heartsAnonRow;

  /// Fila resumen de un día pasado: cuántos corazones cayeron.
  ///
  /// In es, this message translates to:
  /// **'{count, plural, =1{1 corazón} other{{count} corazones}}'**
  String heartsCountRow(int count);

  /// Fila que agrupa los corazones de hoy que no caben sueltos.
  ///
  /// In es, this message translates to:
  /// **'{count, plural, =1{1 corazón más} other{{count} corazones más}}'**
  String heartsMoreRow(int count);

  /// Resumen de un día en el que todos los corazones cayeron de noche. {day} es el día de la semana ya traducido.
  ///
  /// In es, this message translates to:
  /// **'{day} por la noche'**
  String heartsNightSummary(String day);

  /// Franja horaria de un grupo de corazones. {from} y {to} son horas tipo 23:15.
  ///
  /// In es, this message translates to:
  /// **'entre las {from} y las {to}'**
  String heartsBetween(String from, String to);

  /// Encabezado de un día pasado de la bandeja. Se pinta en MAYÚSCULAS, así que la caja de {day} y {month} da igual.
  ///
  /// In es, this message translates to:
  /// **'{day} {dayNumber} de {month}'**
  String heartsDayHeading(String day, int dayNumber, String month);

  /// Aviso flotante al dar un corazón desde Cerca o desde la ficha.
  ///
  /// In es, this message translates to:
  /// **'¡Corazón enviado!'**
  String get toastHeartSent;

  /// Igual pero desde el visor de historias, donde el tono es más sobrio y no lleva exclamación.
  ///
  /// In es, this message translates to:
  /// **'Corazón enviado'**
  String get toastHeartSentPlain;

  /// Aviso flotante al quitar un corazón.
  ///
  /// In es, this message translates to:
  /// **'Corazón retirado'**
  String get toastHeartRemoved;

  /// Aviso flotante si falla dar o quitar el corazón.
  ///
  /// In es, this message translates to:
  /// **'No se pudo actualizar el corazón.'**
  String get toastHeartError;

  /// Título de la pantalla de ajustes.
  ///
  /// In es, this message translates to:
  /// **'Ajustes'**
  String get settingsTitle;

  /// Encabezado del bloque de cuenta en Ajustes.
  ///
  /// In es, this message translates to:
  /// **'Cuenta'**
  String get settingsSectionAccount;

  /// Encabezado del bloque de privacidad en Ajustes.
  ///
  /// In es, this message translates to:
  /// **'Privacidad'**
  String get settingsSectionPrivacy;

  /// Encabezado del bloque legal y de ayuda en Ajustes.
  ///
  /// In es, this message translates to:
  /// **'Sobre moodi'**
  String get settingsSectionAbout;

  /// Fila y título de las preferencias de avisos.
  ///
  /// In es, this message translates to:
  /// **'Notificaciones'**
  String get settingsNotifications;

  /// Fila y título de la lista de bloqueados.
  ///
  /// In es, this message translates to:
  /// **'Usuarios bloqueados'**
  String get settingsBlockedUsers;

  /// Interruptor de visibilidad. Ojo: está invertido respecto al dato (visibility).
  ///
  /// In es, this message translates to:
  /// **'Ocultar mi perfil'**
  String get settingsHideProfile;

  /// Aclaración del interruptor de visibilidad: es recíproco.
  ///
  /// In es, this message translates to:
  /// **'Nadie te ve en Cerca y tú tampoco ves a nadie.'**
  String get settingsHideProfileSubtitle;

  /// Ya no es un interruptor: ubicación siempre activa, imprescindible para Cerca.
  ///
  /// In es, this message translates to:
  /// **'Compartir ubicación'**
  String get settingsShareLocation;

  /// Aclara por qué ya no se puede desactivar la ubicación.
  ///
  /// In es, this message translates to:
  /// **'Imprescindible para que Cerca funcione. Siempre activo.'**
  String get settingsShareLocationSubtitle;

  /// Ya no es un interruptor: detección por Bluetooth siempre activa.
  ///
  /// In es, this message translates to:
  /// **'Detectar por Bluetooth'**
  String get settingsBluetooth;

  /// Por qué merece la pena el Bluetooth y por qué ya no se puede apagar.
  ///
  /// In es, this message translates to:
  /// **'Dentro de un local el GPS falla. El Bluetooth ve quién está contigo de verdad. Siempre activo.'**
  String get settingsBluetoothSubtitle;

  /// Fila de Ajustes para cambiar el idioma de la app.
  ///
  /// In es, this message translates to:
  /// **'Idioma'**
  String get settingsLanguage;

  /// Opción por defecto del selector de idioma: seguir el idioma del sistema.
  ///
  /// In es, this message translates to:
  /// **'El del teléfono'**
  String get settingsLanguageSystem;

  /// Fila de Ajustes para pedir ayuda.
  ///
  /// In es, this message translates to:
  /// **'Ayuda y contacto'**
  String get settingsHelp;

  /// Fila de Ajustes para salir de la cuenta.
  ///
  /// In es, this message translates to:
  /// **'Cerrar sesión'**
  String get settingsSignOut;

  /// Fila de Ajustes que lleva al borrado de cuenta. Se pinta en rojo.
  ///
  /// In es, this message translates to:
  /// **'Eliminar cuenta'**
  String get settingsDeleteAccount;

  /// Pie de Ajustes con la versión. 'moodi' no se traduce.
  ///
  /// In es, this message translates to:
  /// **'moodi {version}'**
  String settingsVersion(String version);

  /// Encabezado del bloque de disparadores de aviso.
  ///
  /// In es, this message translates to:
  /// **'Avisarme cuando'**
  String get notifPrefsWhen;

  /// Interruptor de aviso por solicitud de mood entrante.
  ///
  /// In es, this message translates to:
  /// **'Alguien me envía una solicitud de mood'**
  String get notifPrefsIncoming;

  /// Interruptor de aviso cuando aceptan tu solicitud.
  ///
  /// In es, this message translates to:
  /// **'Aceptan mi solicitud de mood'**
  String get notifPrefsAccepted;

  /// Interruptor de aviso por mensaje nuevo.
  ///
  /// In es, this message translates to:
  /// **'Recibo un mensaje'**
  String get notifPrefsMessage;

  /// Interruptor de aviso antes de que caduque tu mood (8 h o al amanecer).
  ///
  /// In es, this message translates to:
  /// **'Mi mood está a punto de caducar'**
  String get notifPrefsExpiring;

  /// Encabezado del bloque de sonido y vibración.
  ///
  /// In es, this message translates to:
  /// **'Cómo'**
  String get notifPrefsHow;

  /// Interruptor de sonido.
  ///
  /// In es, this message translates to:
  /// **'Sonido'**
  String get notifPrefsSound;

  /// Interruptor de vibración.
  ///
  /// In es, this message translates to:
  /// **'Vibración'**
  String get notifPrefsVibration;

  /// Encabezado del bloque de franjas horarias.
  ///
  /// In es, this message translates to:
  /// **'Horario'**
  String get notifPrefsSchedule;

  /// Interruptor para callar los avisos en horario laboral.
  ///
  /// In es, this message translates to:
  /// **'No molestar de día'**
  String get notifPrefsDndDay;

  /// Franja concreta del 'No molestar de día'.
  ///
  /// In es, this message translates to:
  /// **'Sin avisos entre las 09:00 y las 19:00.'**
  String get notifPrefsDndDaySubtitle;

  /// Explicación en la cabecera de la lista de bloqueados.
  ///
  /// In es, this message translates to:
  /// **'No os veis en Cerca ni podéis escribiros. No saben que los has bloqueado.'**
  String get blockedNotice;

  /// Estado vacío de la lista de bloqueados.
  ///
  /// In es, this message translates to:
  /// **'No has bloqueado a nadie'**
  String get blockedEmptyTitle;

  /// Cuerpo del estado vacío de bloqueados.
  ///
  /// In es, this message translates to:
  /// **'Aquí aparecerá quien bloquees.'**
  String get blockedEmptyBody;

  /// Botón de cada fila de la lista de bloqueados.
  ///
  /// In es, this message translates to:
  /// **'Desbloquear'**
  String get blockedUnblock;

  /// Palabra que hay que teclear para poder borrar la cuenta. Se compara con lo que escribe el usuario en MAYÚSCULAS, así que la traducción tiene que ir en mayúsculas y sin acentos raros ni espacios.
  ///
  /// In es, this message translates to:
  /// **'ELIMINAR'**
  String get deleteConfirmWord;

  /// Titular de la pantalla de borrado.
  ///
  /// In es, this message translates to:
  /// **'¿Seguro que quieres eliminar tu cuenta?'**
  String get deleteTitle;

  /// Subtítulo del borrado: el borrado es real, no una baja lógica.
  ///
  /// In es, this message translates to:
  /// **'Esto no se puede deshacer.'**
  String get deleteSubtitle;

  /// Consecuencia 1 del borrado.
  ///
  /// In es, this message translates to:
  /// **'Se borran tu perfil, tu foto y tus moods.'**
  String get deleteBulletProfile;

  /// Consecuencia 2 del borrado.
  ///
  /// In es, this message translates to:
  /// **'Se eliminan todas tus conversaciones.'**
  String get deleteBulletChats;

  /// Consecuencia 3 del borrado.
  ///
  /// In es, this message translates to:
  /// **'Nadie podrá volver a encontrarte con este perfil.'**
  String get deleteBulletFindable;

  /// Instrucción encima del campo. {word} es deleteConfirmWord ya traducida.
  ///
  /// In es, this message translates to:
  /// **'Escribe {word} para confirmar'**
  String deletePrompt(String word);

  /// Pista del campo de confirmación. NO puede ser la palabra pedida: parecería que ya está escrita.
  ///
  /// In es, this message translates to:
  /// **'Escríbelo aquí'**
  String get deleteInputHint;

  /// Aviso bajo el campo cuando la palabra es correcta.
  ///
  /// In es, this message translates to:
  /// **'Listo. El botón de abajo ya está activo.'**
  String get deleteReady;

  /// Aviso bajo el campo mientras la palabra no coincide.
  ///
  /// In es, this message translates to:
  /// **'El botón se activa al escribir la palabra.'**
  String get deleteNotReady;

  /// Botón rojo que borra la cuenta de verdad.
  ///
  /// In es, this message translates to:
  /// **'Eliminar mi cuenta'**
  String get deleteButton;

  /// Título de la pantalla de términos y fila de Ajustes.
  ///
  /// In es, this message translates to:
  /// **'Términos y condiciones'**
  String get legalTermsTitle;

  /// Título de la pantalla de privacidad y fila de Ajustes.
  ///
  /// In es, this message translates to:
  /// **'Política de privacidad'**
  String get legalPrivacyTitle;

  /// Fecha de la última revisión de los textos legales. {date} llega ya escrita desde legal_fuente.py.
  ///
  /// In es, this message translates to:
  /// **'Última actualización: {date}'**
  String legalLastUpdated(String date);

  /// Aviso flotante al poner un mood.
  ///
  /// In es, this message translates to:
  /// **'Mood actualizado'**
  String get toastMoodUpdated;

  /// Aviso flotante al quitarte el mood.
  ///
  /// In es, this message translates to:
  /// **'Mood desactivado'**
  String get toastMoodCleared;

  /// Aviso flotante si falla el guardado del mood.
  ///
  /// In es, this message translates to:
  /// **'No se pudo guardar el mood.'**
  String get toastMoodSaveError;

  /// Aviso flotante al elegir una frase del catálogo de estados.
  ///
  /// In es, this message translates to:
  /// **'Mood actualizado'**
  String get toastEstadoUpdated;

  /// Aviso flotante si falla el guardado del estado.
  ///
  /// In es, this message translates to:
  /// **'No se pudo guardar el mood.'**
  String get toastEstadoSaveError;

  /// Aviso flotante si falla el quitar el estado.
  ///
  /// In es, this message translates to:
  /// **'No se pudo quitar el mood.'**
  String get toastEstadoRemoveError;

  /// Aviso flotante al enviar la solicitud de mood a alguien.
  ///
  /// In es, this message translates to:
  /// **'Solicitud de mood enviada'**
  String get toastRequestSent;

  /// Aviso flotante si falla el envío de la solicitud.
  ///
  /// In es, this message translates to:
  /// **'No se pudo enviar la solicitud.'**
  String get toastRequestError;

  /// Aviso flotante al retirar una solicitud de mood.
  ///
  /// In es, this message translates to:
  /// **'Solicitud retirada'**
  String get toastRequestWithdrawn;

  /// Aviso flotante si falla la retirada de la solicitud.
  ///
  /// In es, this message translates to:
  /// **'No se pudo retirar. Reintenta.'**
  String get toastRequestWithdrawError;

  /// Aviso flotante si falla el envío de un mensaje. El texto se devuelve al campo.
  ///
  /// In es, this message translates to:
  /// **'No se pudo enviar. Reintenta.'**
  String get toastMessageSendError;

  /// Aviso flotante al silenciar a alguien.
  ///
  /// In es, this message translates to:
  /// **'Avisos silenciados'**
  String get toastMuted;

  /// Aviso flotante tras reportar un perfil.
  ///
  /// In es, this message translates to:
  /// **'Gracias. Lo revisaremos.'**
  String get toastReportThanks;

  /// Aviso flotante si falla el reporte.
  ///
  /// In es, this message translates to:
  /// **'No se pudo reportar. Reintenta.'**
  String get toastReportError;

  /// Aviso flotante tras bloquear.
  ///
  /// In es, this message translates to:
  /// **'Has bloqueado a {name}'**
  String toastBlocked(String name);

  /// Aviso flotante si falla el bloqueo.
  ///
  /// In es, this message translates to:
  /// **'No se pudo bloquear. Reintenta.'**
  String get toastBlockError;

  /// Aviso flotante si falla el desbloqueo.
  ///
  /// In es, this message translates to:
  /// **'No se pudo desbloquear.'**
  String get toastUnblockError;

  /// Aviso flotante si falla el borrado de cuenta.
  ///
  /// In es, this message translates to:
  /// **'No se pudo eliminar. Reintenta.'**
  String get toastDeleteError;

  /// Aviso flotante de la fila de ayuda: de momento no hay formulario dentro de la app.
  ///
  /// In es, this message translates to:
  /// **'Escríbenos desde la web'**
  String get toastHelp;

  /// Cabecera de la sección de moods destacados de Home.
  ///
  /// In es, this message translates to:
  /// **'Moods destacados'**
  String get homeFeaturedMoods;

  /// Nota de la cabecera cuando los destacados salen de la gente que hay cerca ahora mismo.
  ///
  /// In es, this message translates to:
  /// **'Lo que se lleva cerca de ti'**
  String get homeFeaturedLive;

  /// Nota de la cabecera cuando no hay datos alrededor y se enseña la selección fija.
  ///
  /// In es, this message translates to:
  /// **'Para empezar'**
  String get homeFeaturedFallback;

  /// Cuánta gente de cerca lleva ese estado ahora mismo. Sólo se enseña a partir de dos.
  ///
  /// In es, this message translates to:
  /// **'{count} ahora'**
  String homeFeaturedCount(int count);

  /// Cabecera de la tira de historias de Home.
  ///
  /// In es, this message translates to:
  /// **'Historias cerca de ti'**
  String get homeStoriesNear;

  /// Línea bajo la tira de historias cuando no hay ninguna.
  ///
  /// In es, this message translates to:
  /// **'Nadie de aquí cerca ha publicado nada todavía.'**
  String get homeStoriesEmpty;

  /// Etiqueta de accesibilidad del primer círculo de la tira.
  ///
  /// In es, this message translates to:
  /// **'Publicar una historia'**
  String get homeStoriesA11yAdd;

  /// Etiqueta de accesibilidad del círculo de una historia de ver una vez.
  ///
  /// In es, this message translates to:
  /// **'Historia de ver una vez de {name}'**
  String storyOnceA11y(String name);

  /// Pie del círculo de una historia de ver una vez ya abierta. Muy corto: va bajo un círculo.
  ///
  /// In es, this message translates to:
  /// **'Vista'**
  String get storyOnceSeen;

  /// Título de la hoja que avisa antes de abrir una historia de ver una vez.
  ///
  /// In es, this message translates to:
  /// **'Se ve una vez'**
  String get storyOnceOpenTitle;

  /// Cuerpo de esa hoja.
  ///
  /// In es, this message translates to:
  /// **'Es la historia de {name} y sólo se ve una vez: al abrirla, se gasta.'**
  String storyOnceOpenBody(String name);

  /// Botón que confirma abrir una historia de ver una vez.
  ///
  /// In es, this message translates to:
  /// **'Verla ahora'**
  String get storyOnceOpenConfirm;

  /// Aviso flotante al tocar una historia de ver una vez que ya se abrió.
  ///
  /// In es, this message translates to:
  /// **'Esa historia ya la has visto'**
  String get storyOnceAlreadySeen;

  /// Aviso flotante si falla abrir una historia de ver una vez.
  ///
  /// In es, this message translates to:
  /// **'No se pudo abrir. Puede que ya no esté.'**
  String get storyOnceOpenError;

  /// Título de la hoja que elige qué clase de historia se publica.
  ///
  /// In es, this message translates to:
  /// **'Publicar historia'**
  String get storyPublishTitle;

  /// Primera opción de esa hoja.
  ///
  /// In es, this message translates to:
  /// **'Historia normal'**
  String get storyPublishNormal;

  /// Subtítulo de la opción de historia normal.
  ///
  /// In es, this message translates to:
  /// **'Dura 24 h y se puede ver las veces que quieran.'**
  String get storyPublishNormalBody;

  /// Segunda opción de esa hoja.
  ///
  /// In es, this message translates to:
  /// **'De ver una vez'**
  String get storyPublishOnce;

  /// Subtítulo de la opción de ver una vez.
  ///
  /// In es, this message translates to:
  /// **'Cada persona la abre una vez y desaparece.'**
  String get storyPublishOnceBody;

  /// Aviso flotante tras publicar una historia de ver una vez.
  ///
  /// In es, this message translates to:
  /// **'Historia de ver una vez publicada'**
  String get toastStoryOncePublished;

  /// Título de la hoja de crear un mood propio.
  ///
  /// In es, this message translates to:
  /// **'Crea tu mood'**
  String get createMoodTitle;

  /// Subtítulo de la hoja de crear un mood propio: sólo la bola y la frase.
  ///
  /// In es, this message translates to:
  /// **'Hazte tu bola a medida y ponle tu frase. Lo verá quien te tenga cerca, tal y como lo escribas.'**
  String get createMoodBody;

  /// Overline de la vista previa del mood propio.
  ///
  /// In es, this message translates to:
  /// **'Así se verá'**
  String get createMoodPreview;

  /// Overline del campo del emoji.
  ///
  /// In es, this message translates to:
  /// **'Emoji'**
  String get createMoodEmojiLabel;

  /// Ayuda del campo del emoji: el teclado del sistema ya trae su propio selector.
  ///
  /// In es, this message translates to:
  /// **'Toca uno de abajo o escribe el tuyo con el teclado.'**
  String get createMoodEmojiHint;

  /// Error del campo del emoji.
  ///
  /// In es, this message translates to:
  /// **'Tiene que ser un emoji, y sólo uno.'**
  String get createMoodEmojiError;

  /// Overline del campo de la frase del mood propio.
  ///
  /// In es, this message translates to:
  /// **'Tu mood'**
  String get createMoodTextLabel;

  /// Pista del campo de la frase del mood propio.
  ///
  /// In es, this message translates to:
  /// **'Cómo estás hoy'**
  String get createMoodTextHint;

  /// Cuántos caracteres quedan del tope del mood propio.
  ///
  /// In es, this message translates to:
  /// **'Quedan {count} caracteres'**
  String createMoodTextCount(int count);

  /// Overline del selector de familia del mood propio.
  ///
  /// In es, this message translates to:
  /// **'De qué mood cuelga'**
  String get createMoodFamilyLabel;

  /// Ayuda del selector de familia: por qué hay que elegir uno de los seis.
  ///
  /// In es, this message translates to:
  /// **'Un mood inventado no tiene color propio: hereda el del mood que elijas, y es el que decide quién te encuentra al filtrar.'**
  String get createMoodFamilyHelp;

  /// Botón que guarda el mood propio.
  ///
  /// In es, this message translates to:
  /// **'Usar este mood'**
  String get createMoodSave;

  /// Por qué «Usar este mood» está apagado cuando no hay frase escrita
  ///
  /// In es, this message translates to:
  /// **'Escribe tu frase para poder usarlo.'**
  String get createMoodNeedsText;

  /// Fila de la hoja de estados que ofrece inventarse el mood escrito en el buscador.
  ///
  /// In es, this message translates to:
  /// **'Crear «{texto}»'**
  String estadosCreateOwn(String texto);

  /// Aviso flotante tras guardar un mood propio.
  ///
  /// In es, this message translates to:
  /// **'Tu mood ya está puesto'**
  String get toastMoodPropioSet;

  /// Aviso flotante si falla guardar un mood propio.
  ///
  /// In es, this message translates to:
  /// **'No se pudo guardar tu mood. Reintenta.'**
  String get toastMoodPropioError;

  /// Lectura en voz alta del número que sale en cada pastilla de mood.
  ///
  /// In es, this message translates to:
  /// **'{count, plural, =1{1 persona con este mood} other{{count} personas con este mood}}'**
  String moodPeopleCount(int count);

  /// Etiqueta corta de 'Quiero conocer gente' para las pastillas en fila.
  ///
  /// In es, this message translates to:
  /// **'Conocer'**
  String get moodShortConocerGente;

  /// Pie de la sección de moods destacados de la Home.
  ///
  /// In es, this message translates to:
  /// **'los más usados'**
  String get homeFeaturedUsed;

  /// Título de la tira de gente cercana en la Home.
  ///
  /// In es, this message translates to:
  /// **'Moods de la zona'**
  String get homeZoneMoods;

  /// Titulo de la pantalla del archivo privado de historias y de su entrada en Ajustes.
  ///
  /// In es, this message translates to:
  /// **'Archivo de historias'**
  String get archiveTitle;

  /// Pestana del archivo: todas las historias pasadas, de la mas reciente a la mas antigua.
  ///
  /// In es, this message translates to:
  /// **'Archivo'**
  String get archiveTabArchive;

  /// Pestana del archivo: las historias ordenadas por los me gusta que recibieron.
  ///
  /// In es, this message translates to:
  /// **'Me gusta'**
  String get archiveTabLikes;

  /// Pestana del archivo: las historias por meses.
  ///
  /// In es, this message translates to:
  /// **'Calendario'**
  String get archiveTabCalendar;

  /// Pestana del archivo: donde se publicaron las historias.
  ///
  /// In es, this message translates to:
  /// **'Ubicación'**
  String get archiveTabLocation;

  /// Estado vacio del archivo: todavia no hay ninguna historia pasada.
  ///
  /// In es, this message translates to:
  /// **'Aquí aparecerán tus historias cuando caduquen.'**
  String get archiveEmpty;

  /// Explica POR QUE el archivo puede estar vacio, para que no parezca un fallo.
  ///
  /// In es, this message translates to:
  /// **'No hace falta marcar nada: al caducar, todas tus historias se guardan aquí.'**
  String get archiveEmptyNote;

  /// Estado vacio de la pestana Me gusta cuando el dato aun no existe.
  ///
  /// In es, this message translates to:
  /// **'Todavía no guardamos los «me gusta» de tus historias.'**
  String get archiveLikesEmpty;

  /// Nota de la pestana Me gusta cuando el dato aun no existe.
  ///
  /// In es, this message translates to:
  /// **'En cuanto empecemos a contarlos, verás aquí tus historias con más me gusta.'**
  String get archiveLikesEmptyNote;

  /// Estado vacio de la pestana Me gusta cuando el dato SI existe pero esta a cero.
  ///
  /// In es, this message translates to:
  /// **'Ninguna de tus historias pasadas tiene «me gusta» todavía.'**
  String get archiveLikesNone;

  /// Estado vacio de la pestana Ubicacion: moodi no guarda donde se publico cada historia.
  ///
  /// In es, this message translates to:
  /// **'Todavía no guardamos la ubicación de tus historias.'**
  String get archiveLocationEmpty;

  /// Explica que la ausencia de mapa es a proposito y no un fallo.
  ///
  /// In es, this message translates to:
  /// **'Al publicar una historia solo se guarda la foto, la fecha y el mood: nunca dónde estabas.'**
  String get archiveLocationNote;

  /// Pie de la pantalla del archivo. Vale para las cuatro pestanas.
  ///
  /// In es, this message translates to:
  /// **'Solo tú puedes ver tu archivo. Tus historias caducadas se guardan aquí de forma privada.'**
  String get archivePrivacy;

  /// Pastilla de mes del calendario del archivo ('agosto de 2026').
  ///
  /// In es, this message translates to:
  /// **'{month} de {year}'**
  String archiveMonthYear(String month, int year);

  /// Fecha sobre la miniatura del archivo. Los tres trozos llegan ya con dos digitos.
  ///
  /// In es, this message translates to:
  /// **'{day}/{month}/{year}'**
  String archiveDateShort(String day, String month, String year);

  /// Dia sobre la miniatura del calendario del archivo ('lun 14'); el mes ya lo dice la pastilla.
  ///
  /// In es, this message translates to:
  /// **'{weekday} {day}'**
  String archiveDayShort(String weekday, String day);

  /// Pestaña del constructor de emoji: la forma de la cara.
  ///
  /// In es, this message translates to:
  /// **'Cara'**
  String get emojiTabFace;

  /// Pestaña del creador de la bola: el color de la bola.
  ///
  /// In es, this message translates to:
  /// **'Color'**
  String get emojiTabSkin;

  /// Pestaña del constructor de emoji: los ojos.
  ///
  /// In es, this message translates to:
  /// **'Ojos'**
  String get emojiTabEyes;

  /// Pestaña del constructor de emoji: la boca.
  ///
  /// In es, this message translates to:
  /// **'Boca'**
  String get emojiTabMouth;

  /// Pestaña del constructor de emoji: el degradado de detrás.
  ///
  /// In es, this message translates to:
  /// **'Fondo'**
  String get emojiTabBackground;

  /// Pestaña del constructor de emoji: gafas, corona, chispas...
  ///
  /// In es, this message translates to:
  /// **'Añadidos'**
  String get emojiTabExtras;

  /// Grupo del catálogo 3D: caras y emoticonos.
  ///
  /// In es, this message translates to:
  /// **'Caras'**
  String get emoji3dTabCaras;

  /// Grupo del catálogo 3D: corazones.
  ///
  /// In es, this message translates to:
  /// **'Corazones'**
  String get emoji3dTabCorazones;

  /// Grupo del catálogo 3D: manos, cuerpo y gente.
  ///
  /// In es, this message translates to:
  /// **'Gestos'**
  String get emoji3dTabGestos;

  /// Grupo del catálogo 3D: animales y bichos.
  ///
  /// In es, this message translates to:
  /// **'Animales'**
  String get emoji3dTabAnimales;

  /// Grupo del catálogo 3D: comida y bebida.
  ///
  /// In es, this message translates to:
  /// **'Comida'**
  String get emoji3dTabComida;

  /// Grupo del catálogo 3D: fiesta, música, juego y deporte.
  ///
  /// In es, this message translates to:
  /// **'Fiesta'**
  String get emoji3dTabFiesta;

  /// Grupo del catálogo 3D: naturaleza, tiempo, viajes y objetos.
  ///
  /// In es, this message translates to:
  /// **'Cosas'**
  String get emoji3dTabCosas;

  /// Pestaña del selector: el creador de la bola por piezas.
  ///
  /// In es, this message translates to:
  /// **'Bola'**
  String get emoji3dTabBola;

  /// Botón que compone un emoji al azar.
  ///
  /// In es, this message translates to:
  /// **'Sorpréndeme'**
  String get emojiRandom;

  /// Tope de añadidos del emoji.
  ///
  /// In es, this message translates to:
  /// **'Hasta {count} a la vez.'**
  String emojiExtrasHint(int count);

  /// Cabecera de la tira de moods propios guardados.
  ///
  /// In es, this message translates to:
  /// **'Mis moods'**
  String get misMoodsTitle;

  /// Cuántos moods guardados hay, de cuántos caben.
  ///
  /// In es, this message translates to:
  /// **'{count} de {max}'**
  String misMoodsCount(int count, int max);

  /// Aviso, antes de guardar, de que el mood creado queda en el cajón.
  ///
  /// In es, this message translates to:
  /// **'Se guardará en Mis moods para volver a ponértelo otro día.'**
  String get misMoodsSaveHint;

  /// Aviso de cajón lleno de moods propios.
  ///
  /// In es, this message translates to:
  /// **'Ya tienes {count} moods guardados: borra alguno para guardar este.'**
  String misMoodsFull(int count);

  /// Acción de borrar un mood guardado.
  ///
  /// In es, this message translates to:
  /// **'Borrar'**
  String get misMoodsDelete;

  /// Título de la confirmación de borrado de un mood guardado.
  ///
  /// In es, this message translates to:
  /// **'¿Borrar este mood?'**
  String get misMoodsDeleteTitle;

  /// Cuerpo de la confirmación de borrado de un mood guardado.
  ///
  /// In es, this message translates to:
  /// **'«{texto}» desaparecerá de Mis moods. El que lleves puesto ahora no cambia.'**
  String misMoodsDeleteBody(String texto);

  /// Aviso de que el mood guardado se ha borrado.
  ///
  /// In es, this message translates to:
  /// **'Mood borrado'**
  String get toastMiMoodDeleted;

  /// Aviso de que el cajón de moods no se pudo tocar.
  ///
  /// In es, this message translates to:
  /// **'No se pudo guardar en Mis moods. Reintenta.'**
  String get toastMiMoodError;

  /// Etiqueta accesible de la flecha de volver.
  ///
  /// In es, this message translates to:
  /// **'Volver'**
  String get commonBack;

  /// Botón de confirmar en hojas que añaden algo.
  ///
  /// In es, this message translates to:
  /// **'Añadir'**
  String get commonAdd;

  /// No description provided for @storyEditorText.
  ///
  /// In es, this message translates to:
  /// **'Texto'**
  String get storyEditorText;

  /// No description provided for @storyEditorSticker.
  ///
  /// In es, this message translates to:
  /// **'Stickers'**
  String get storyEditorSticker;

  /// No description provided for @storyEditorMusic.
  ///
  /// In es, this message translates to:
  /// **'Música'**
  String get storyEditorMusic;

  /// No description provided for @storyEditorDraw.
  ///
  /// In es, this message translates to:
  /// **'Dibujar'**
  String get storyEditorDraw;

  /// No description provided for @storyEditorVeil.
  ///
  /// In es, this message translates to:
  /// **'Velo'**
  String get storyEditorVeil;

  /// No description provided for @storyEditorDone.
  ///
  /// In es, this message translates to:
  /// **'Listo'**
  String get storyEditorDone;

  /// Marcador del campo de descripción del editor de historia.
  ///
  /// In es, this message translates to:
  /// **'Añade una descripción...'**
  String get storyEditorCaption;

  /// No description provided for @storyEditorSend.
  ///
  /// In es, this message translates to:
  /// **'Compartir'**
  String get storyEditorSend;

  /// No description provided for @storyEditorAudience.
  ///
  /// In es, this message translates to:
  /// **'Tu historia'**
  String get storyEditorAudience;

  /// Aviso cuando no se puede aplanar la foto con sus adornos.
  ///
  /// In es, this message translates to:
  /// **'No se pudieron pegar los adornos: se publica la foto tal cual.'**
  String get storyEditorFlattenError;

  /// No description provided for @storyLocationHint.
  ///
  /// In es, this message translates to:
  /// **'¿Dónde estás?'**
  String get storyLocationHint;

  /// No description provided for @storyTextHint.
  ///
  /// In es, this message translates to:
  /// **'Escribe algo'**
  String get storyTextHint;

  /// No description provided for @storyTextSize.
  ///
  /// In es, this message translates to:
  /// **'Tamaño de letra'**
  String get storyTextSize;

  /// No description provided for @storyTextColor.
  ///
  /// In es, this message translates to:
  /// **'Color'**
  String get storyTextColor;

  /// No description provided for @storyTextAlign.
  ///
  /// In es, this message translates to:
  /// **'Alineación'**
  String get storyTextAlign;

  /// No description provided for @storyTextHighlight.
  ///
  /// In es, this message translates to:
  /// **'Resaltado'**
  String get storyTextHighlight;

  /// No description provided for @storyTextEffects.
  ///
  /// In es, this message translates to:
  /// **'Efectos'**
  String get storyTextEffects;

  /// No description provided for @storyTextEffectNone.
  ///
  /// In es, this message translates to:
  /// **'Normal'**
  String get storyTextEffectNone;

  /// No description provided for @storyTextEffectShadow.
  ///
  /// In es, this message translates to:
  /// **'Sombra'**
  String get storyTextEffectShadow;

  /// No description provided for @storyTextEffectNeon.
  ///
  /// In es, this message translates to:
  /// **'Neón'**
  String get storyTextEffectNeon;

  /// No description provided for @storyTextEffectOutline.
  ///
  /// In es, this message translates to:
  /// **'Contorno'**
  String get storyTextEffectOutline;

  /// No description provided for @storyTextMention.
  ///
  /// In es, this message translates to:
  /// **'Mencionar'**
  String get storyTextMention;

  /// No description provided for @storyTextLocation.
  ///
  /// In es, this message translates to:
  /// **'Ubicación'**
  String get storyTextLocation;

  /// No description provided for @musicTabForYou.
  ///
  /// In es, this message translates to:
  /// **'Para ti'**
  String get musicTabForYou;

  /// No description provided for @musicTabTrending.
  ///
  /// In es, this message translates to:
  /// **'Del momento'**
  String get musicTabTrending;

  /// No description provided for @musicTabSaved.
  ///
  /// In es, this message translates to:
  /// **'Guardadas'**
  String get musicTabSaved;

  /// No description provided for @musicTabMoodi.
  ///
  /// In es, this message translates to:
  /// **'De moodi'**
  String get musicTabMoodi;

  /// No description provided for @musicSave.
  ///
  /// In es, this message translates to:
  /// **'Guardar canción'**
  String get musicSave;

  /// No description provided for @musicUnsave.
  ///
  /// In es, this message translates to:
  /// **'Quitar de guardadas'**
  String get musicUnsave;

  /// No description provided for @musicSavedEmpty.
  ///
  /// In es, this message translates to:
  /// **'Aún no has guardado ninguna canción. Toca el marcador de una para guardarla.'**
  String get musicSavedEmpty;

  /// No description provided for @musicStickerNone.
  ///
  /// In es, this message translates to:
  /// **'Sin sticker'**
  String get musicStickerNone;

  /// No description provided for @musicStickerNoneHint.
  ///
  /// In es, this message translates to:
  /// **'Suena, pero no se ve'**
  String get musicStickerNoneHint;

  /// No description provided for @musicStickerVinyl.
  ///
  /// In es, this message translates to:
  /// **'Vinilo'**
  String get musicStickerVinyl;

  /// No description provided for @musicStickerCover.
  ///
  /// In es, this message translates to:
  /// **'Portada'**
  String get musicStickerCover;

  /// No description provided for @musicStickerCard.
  ///
  /// In es, this message translates to:
  /// **'Tarjeta'**
  String get musicStickerCard;

  /// No description provided for @musicStickerLyrics.
  ///
  /// In es, this message translates to:
  /// **'Solo música'**
  String get musicStickerLyrics;

  /// No description provided for @musicNone.
  ///
  /// In es, this message translates to:
  /// **'Sin música'**
  String get musicNone;

  /// No description provided for @musicRestore.
  ///
  /// In es, this message translates to:
  /// **'Poner música'**
  String get musicRestore;

  /// Etiqueta accesible del botón redondo de duración del fragmento.
  ///
  /// In es, this message translates to:
  /// **'{n} segundos'**
  String musicFragmentSeconds(int n);

  /// Pie de la onda de audio: qué trozo de la canción está elegido.
  ///
  /// In es, this message translates to:
  /// **'Del segundo {desde} al {hasta}'**
  String musicTrimHint(int desde, int hasta);

  /// Pie de la lista cuando el catálogo de música no responde.
  ///
  /// In es, this message translates to:
  /// **'El catálogo no responde: estas son las canciones de moodi.'**
  String get musicCatalogOffline;

  /// Pie de la lista cuando se enseñan resultados guardados en el aparato.
  ///
  /// In es, this message translates to:
  /// **'Sin conexión con el catálogo: se enseña lo último que se buscó.'**
  String get musicCatalogCached;

  /// Texto de la sección de destacadas del perfil propio cuando todavía no hay ninguna.
  ///
  /// In es, this message translates to:
  /// **'Aquí se quedan las historias que destaques: siguen en tu perfil aunque caduquen.'**
  String get highlightsEmpty;

  /// Título del primer paso de crear un destacado (elegir historias).
  ///
  /// In es, this message translates to:
  /// **'Añadir al contenido'**
  String get highlightNewScreenTitle;

  /// Acción de la derecha en la cabecera del primer paso de crear un destacado.
  ///
  /// In es, this message translates to:
  /// **'Siguiente'**
  String get highlightNextButton;

  /// Estado vacío al elegir historias para un destacado: no hay ninguna publicada.
  ///
  /// In es, this message translates to:
  /// **'Todavía no has publicado ninguna historia.'**
  String get highlightNoPastStories;

  /// Botón para publicar una historia desde el estado vacío de crear un destacado.
  ///
  /// In es, this message translates to:
  /// **'Publicar una historia'**
  String get highlightPublishStory;

  /// Boton para empezar a seguir a alguien desde su ficha.
  ///
  /// In es, this message translates to:
  /// **'Seguir'**
  String get profileFollow;

  /// Boton para dejar de seguir, cuando ya le sigues.
  ///
  /// In es, this message translates to:
  /// **'Dejar de seguir'**
  String get profileUnfollow;

  /// Boton cuando la solicitud esta enviada y sin contestar (perfil privado).
  ///
  /// In es, this message translates to:
  /// **'Solicitado'**
  String get profileFollowRequested;

  /// Aviso en la ficha de un perfil privado al que no sigues: por eso no se ve su contenido.
  ///
  /// In es, this message translates to:
  /// **'Perfil privado. Sigue a esta persona para ver lo que publica.'**
  String get profilePrivateLocked;

  /// Interruptor de Ajustes para poner el perfil privado.
  ///
  /// In es, this message translates to:
  /// **'Perfil privado'**
  String get settingsPrivateProfile;

  /// Que hace exactamente el perfil privado y que se sigue viendo.
  ///
  /// In es, this message translates to:
  /// **'Solo quien te siga verá tus historias, tus destacados y tus fotos. Tu nombre, tu foto y tu mood se siguen viendo, y sigues apareciendo en Cerca.'**
  String get settingsPrivateProfileSubtitle;

  /// Fila de Ajustes que lleva a las solicitudes para seguirte.
  ///
  /// In es, this message translates to:
  /// **'Solicitudes para seguirte'**
  String get settingsFollowRequests;

  /// Titulo de la pantalla de solicitudes para seguirte.
  ///
  /// In es, this message translates to:
  /// **'Solicitudes para seguirte'**
  String get followRequestsTitle;

  /// Cuando no hay ninguna solicitud para seguirte.
  ///
  /// In es, this message translates to:
  /// **'No hay ninguna solicitud pendiente.'**
  String get followRequestsEmpty;

  /// Boton para aceptar a quien pide seguirte.
  ///
  /// In es, this message translates to:
  /// **'Aceptar'**
  String get followRequestAccept;

  /// Boton para rechazar a quien pide seguirte.
  ///
  /// In es, this message translates to:
  /// **'Rechazar'**
  String get followRequestReject;

  /// Aviso tras pedir seguir a un perfil privado.
  ///
  /// In es, this message translates to:
  /// **'Solicitud enviada. Te avisaremos cuando conteste.'**
  String get toastFollowRequestSent;

  /// Aviso cuando seguir o dejar de seguir no sale bien.
  ///
  /// In es, this message translates to:
  /// **'No se ha podido hacer. Inténtalo otra vez.'**
  String get toastFollowError;

  /// Interruptor de Ajustes que limita quien te puede mandar una solicitud de mood.
  ///
  /// In es, this message translates to:
  /// **'Solo me escribe quien me sigue'**
  String get settingsChatFollowersOnly;

  /// Que hace exactamente el interruptor de quien te puede escribir.
  ///
  /// In es, this message translates to:
  /// **'Quien te siga podrá escribirte directamente, lo tengas puesto o no. Con esto puesto, los demás no podrán ni mandarte una solicitud de mood; la excepción son las personas a las que sigues tú, porque seguir a alguien ya es decir que te interesa.'**
  String get settingsChatFollowersOnlySubtitle;

  /// Aviso en la ficha de alguien que solo recibe solicitudes de quien le sigue.
  ///
  /// In es, this message translates to:
  /// **'Esta persona solo recibe mensajes de quien la sigue. Síguela y podrás escribirle directamente.'**
  String get profileChatClosed;

  /// Pie de la ficha de alguien a quien sigues: se le escribe sin solicitud.
  ///
  /// In es, this message translates to:
  /// **'La sigues, así que puedes escribirle directamente.'**
  String get personDirectNotice;

  /// Título de la hoja para elegir qué historia hace de fondo de la portada.
  ///
  /// In es, this message translates to:
  /// **'Foto de la portada'**
  String get coverPhotoTitle;

  /// Título de la hoja que pregunta de dónde sale la foto que se pega encima.
  ///
  /// In es, this message translates to:
  /// **'Añadir encima'**
  String get coverAddOnTop;

  /// Botón de la fila del editor de portada que pega una foto encima. Corto a propósito: la fila tiene cinco botones.
  ///
  /// In es, this message translates to:
  /// **'Añadir'**
  String get coverAddButton;

  /// Pie del cuadro del editor de portada: cómo se encuadra y qué parte se guarda.
  ///
  /// In es, this message translates to:
  /// **'Arrastra para mover y acerca o gira con la rueda o los botones. Lo de dentro del recuadro es lo que se verá.'**
  String get coverHint;

  /// Chip que selecciona la capa del fondo en el editor de portada.
  ///
  /// In es, this message translates to:
  /// **'Fondo'**
  String get coverLayerBackground;

  /// Chip de cada foto pegada encima, numerada desde 1.
  ///
  /// In es, this message translates to:
  /// **'Encima {n}'**
  String coverLayerOnTop(int n);

  /// Botón que gira 90 grados la capa activa.
  ///
  /// In es, this message translates to:
  /// **'Girar'**
  String get coverRotate;

  /// Botón que vuelve a encuadrar la capa activa en el centro.
  ///
  /// In es, this message translates to:
  /// **'Centrar'**
  String get coverCenter;

  /// Botón que cambia qué historia hace de fondo.
  ///
  /// In es, this message translates to:
  /// **'Cambiar'**
  String get coverChange;

  /// Botón que quita la foto pegada encima.
  ///
  /// In es, this message translates to:
  /// **'Quitar'**
  String get coverRemove;

  /// Vista previa de la lista de chats cuando el último mensaje es una foto.
  ///
  /// In es, this message translates to:
  /// **'Foto'**
  String get chatPreviewPhoto;

  /// Aviso del hilo cuando alguien activa el modo temporal.
  ///
  /// In es, this message translates to:
  /// **'{name} ha activado el modo temporal. Lo que escribáis desaparece en cuanto la otra persona lo lee.'**
  String conversationModeTemporalNotice(String name);

  /// Aviso del hilo cuando alguien vuelve al modo fijo.
  ///
  /// In es, this message translates to:
  /// **'{name} ha vuelto al modo fijo. Los mensajes nuevos se quedan en la conversación.'**
  String conversationModeFixedNotice(String name);

  /// Nombre de reserva en un aviso cuando no consta quién lo provocó.
  ///
  /// In es, this message translates to:
  /// **'Alguien'**
  String get notifSomeone;

  /// Aviso: alguien que te sigue ha abierto una conversación contigo.
  ///
  /// In es, this message translates to:
  /// **'{name} ha abierto una conversación contigo'**
  String notifChatOpened(String name);

  /// Aviso: te han enviado una solicitud de mood.
  ///
  /// In es, this message translates to:
  /// **'{name} te ha enviado una solicitud de mood'**
  String notifMoodRequest(String name);

  /// Aviso: han aceptado tu solicitud de mood.
  ///
  /// In es, this message translates to:
  /// **'{name} ha aceptado tu solicitud de mood'**
  String notifMoodAccepted(String name);

  /// Aviso: has aceptado tú la solicitud de mood de alguien.
  ///
  /// In es, this message translates to:
  /// **'Has aceptado la solicitud de mood de {name}'**
  String notifMoodAcceptedByMe(String name);

  /// Aviso: te han enviado una foto de ver una vez.
  ///
  /// In es, this message translates to:
  /// **'{name} te ha enviado una foto de ver una vez'**
  String notifMessageOnce(String name);

  /// Aviso: te han enviado un mensaje temporal (sin texto dentro).
  ///
  /// In es, this message translates to:
  /// **'{name} te ha enviado un mensaje temporal'**
  String notifMessageTemporal(String name);

  /// Aviso: te han enviado una nota de voz.
  ///
  /// In es, this message translates to:
  /// **'{name} te ha enviado una nota de voz'**
  String notifMessageVoice(String name);

  /// Aviso: te han enviado una foto.
  ///
  /// In es, this message translates to:
  /// **'{name} te ha enviado una foto'**
  String notifMessagePhoto(String name);

  /// Aviso: mensaje de texto, con un extracto.
  ///
  /// In es, this message translates to:
  /// **'{name}: {text}'**
  String notifMessageText(String name, String text);

  /// Aviso: tu mood ha caducado.
  ///
  /// In es, this message translates to:
  /// **'Tu mood {mood} ha caducado'**
  String notifMoodExpired(String mood);

  /// Contador del perfil: cuánta gente te sigue. Toca y se abre la lista.
  ///
  /// In es, this message translates to:
  /// **'Seguidores'**
  String get profileFollowers;

  /// Contador del perfil: a cuánta gente sigues. Toca y se abre la lista.
  ///
  /// In es, this message translates to:
  /// **'Seguidos'**
  String get profileFollowing;

  /// Contador del perfil: cuántos "me gusta" han recibido tus historias en total.
  ///
  /// In es, this message translates to:
  /// **'Me gusta'**
  String get profileLikes;

  /// Título de la pantalla con las dos pestañas de seguidores y seguidos.
  ///
  /// In es, this message translates to:
  /// **'Seguidores y seguidos'**
  String get followsTitle;

  /// Marca de agua del buscador de las listas de seguidores y seguidos.
  ///
  /// In es, this message translates to:
  /// **'Buscar por nombre'**
  String get followsSearchHint;

  /// Lista de seguidores vacía.
  ///
  /// In es, this message translates to:
  /// **'Todavía no te sigue nadie.'**
  String get followsFollowersEmpty;

  /// Lista de seguidos vacía.
  ///
  /// In es, this message translates to:
  /// **'Todavía no sigues a nadie.'**
  String get followsFollowingEmpty;

  /// El buscador no encontró a nadie con ese nombre.
  ///
  /// In es, this message translates to:
  /// **'Nadie con ese nombre.'**
  String get followsNoResults;

  /// Marca en un seguidor al que tú no sigues de vuelta.
  ///
  /// In es, this message translates to:
  /// **'No le sigues'**
  String get followsNotFollowingBack;

  /// Filtro de la pestaña Seguidores: dejar sólo a quien no sigues de vuelta.
  ///
  /// In es, this message translates to:
  /// **'Solo los que no sigues'**
  String get followsOnlyNotFollowingBack;

  /// Título de la pantalla "Descubre personas", a la que se llega desde la fila de solicitudes de Avisos.
  ///
  /// In es, this message translates to:
  /// **'Descubre personas'**
  String get discoverTitle;

  /// Rótulo de la sección de solicitudes de seguimiento dentro de Descubre personas.
  ///
  /// In es, this message translates to:
  /// **'Solicitudes de seguimiento'**
  String get discoverRequestsSection;

  /// Enlace a la derecha del rótulo, para ver TODAS las solicitudes y no sólo las primeras.
  ///
  /// In es, this message translates to:
  /// **'Ver todo'**
  String get discoverSeeAll;

  /// Aceptar una solicitud de seguimiento. Botón principal de la fila.
  ///
  /// In es, this message translates to:
  /// **'Confirmar'**
  String get discoverConfirm;

  /// Rechazar una solicitud de seguimiento. No borra a nadie: descarta la petición.
  ///
  /// In es, this message translates to:
  /// **'Eliminar'**
  String get discoverDelete;

  /// Vacío de la sección de solicitudes.
  ///
  /// In es, this message translates to:
  /// **'No tienes ninguna solicitud pendiente.'**
  String get discoverNoRequests;

  /// Rótulo de la sección de personas sugeridas.
  ///
  /// In es, this message translates to:
  /// **'Sugerencias para ti'**
  String get discoverSuggestionsSection;

  /// Vacío de las sugerencias. Dice qué hacer para que aparezcan, no sólo que no hay.
  ///
  /// In es, this message translates to:
  /// **'Todavía no hay a quién sugerirte. Sal con tu mood puesto y vuelve por aquí.'**
  String get discoverNoSuggestions;

  /// Quitar una sugerencia de la lista. No bloquea ni avisa a nadie.
  ///
  /// In es, this message translates to:
  /// **'Descartar'**
  String get discoverDismiss;

  /// Por qué se sugiere a alguien: ya te sigue.
  ///
  /// In es, this message translates to:
  /// **'Te sigue'**
  String get discoverReasonFollowsYou;

  /// Por qué se sugiere a alguien: le diste un corazón.
  ///
  /// In es, this message translates to:
  /// **'Le diste un corazón'**
  String get discoverReasonHeart;

  /// Por qué se sugiere a alguien: está cerca y con tu mismo mood.
  ///
  /// In es, this message translates to:
  /// **'Cerca de ti y con tu mismo mood'**
  String get discoverReasonSameMoodNearby;

  /// Por qué se sugiere a alguien: os habéis cruzado cerca.
  ///
  /// In es, this message translates to:
  /// **'Has coincidido cerca'**
  String get discoverReasonNearby;

  /// Pastilla en la ficha sugerida: está cerca ahora mismo.
  ///
  /// In es, this message translates to:
  /// **'Cerca de ti ahora'**
  String get discoverNearbyNow;

  /// Pastilla en la ficha sugerida: lleva tu mismo mood.
  ///
  /// In es, this message translates to:
  /// **'Con tu mismo mood'**
  String get discoverSameMoodNow;

  /// Cuándo pidió seguirte. {cuando} llega ya formateado ("hace 3 h", "hace 2 d") y va DENTRO de la frase, no concatenado: en francés e italiano el orden no es el del castellano.
  ///
  /// In es, this message translates to:
  /// **'te lo pidió {cuando}'**
  String discoverRequestedAgo(String cuando);

  /// Aviso cuando falla aceptar o rechazar una solicitud.
  ///
  /// In es, this message translates to:
  /// **'No se ha podido, inténtalo otra vez.'**
  String get discoverFollowRequestError;

  /// Aviso cuando falla descartar una sugerencia.
  ///
  /// In es, this message translates to:
  /// **'No se ha podido descartar.'**
  String get discoverDismissError;

  /// Cuándo pasó algo, en días. En minúscula, igual que agoMinutes y agoHours. Faltaba: sin esto, lo de hace tres semanas salía como "hace 504 h".
  ///
  /// In es, this message translates to:
  /// **'hace {days} d'**
  String agoDays(int days);

  /// Cuándo pasó algo, en semanas. Entra a partir del mes, para no decir "hace 34 días".
  ///
  /// In es, this message translates to:
  /// **'hace {weeks} sem'**
  String agoWeeks(int weeks);

  /// Separador de la lista de avisos: entre hace dos días y una semana.
  ///
  /// In es, this message translates to:
  /// **'Últimos 7 días'**
  String get notificationsLast7Days;

  /// Separador de la lista de avisos: entre una semana y un mes.
  ///
  /// In es, this message translates to:
  /// **'Últimos 30 días'**
  String get notificationsLast30Days;

  /// Separador de la lista de avisos: más de un mes.
  ///
  /// In es, this message translates to:
  /// **'Más antiguos'**
  String get notificationsOlder;

  /// Resumen bajo la fila de solicitudes de Avisos. {name} es quien la pidió más recientemente y {count} cuántas OTRAS hay (por eso el caso =0 es sólo el nombre).
  ///
  /// In es, this message translates to:
  /// **'{count, plural, =0{{name}} =1{{name} y 1 persona más} other{{name} y {count} personas más}}'**
  String notificationsFollowRequestsSummary(String name, int count);

  /// Lo mismo que notificationsFollowRequestsSummary pero sin nombre, mientras la ficha de la primera persona aún no ha llegado. Nunca se enseña un uid.
  ///
  /// In es, this message translates to:
  /// **'{count, plural, =1{1 persona quiere seguirte} other{{count} personas quieren seguirte}}'**
  String notificationsFollowRequestsCount(int count);

  /// Título de la pantalla de franja de edad (Ajustes). Ojo: NO recorta a quién ves tú, recorta a quién le SALES. Es un ajuste de privacidad.
  ///
  /// In es, this message translates to:
  /// **'A qué edades sales'**
  String get settingsAgeRange;

  /// Explicación bajo el título. Dice las dos mitades a propósito: a quién le sales Y que no cambia a quién ves, porque leerlo al revés es lo natural.
  ///
  /// In es, this message translates to:
  /// **'Sólo te verá en Cerca quien tenga una edad dentro de esta franja. No cambia a quién ves tú.'**
  String get settingsAgeRangeHelp;

  /// Resumen cuando la franja está abierta de par en par (18 a 120), que es como viene de serie.
  ///
  /// In es, this message translates to:
  /// **'Sin filtrar: te ve todo el mundo'**
  String get settingsAgeRangeAll;

  /// Resumen de la franja elegida. Frase entera con {from} y {to} DENTRO, no tres cadenas pegadas: en francés e italiano las preposiciones no son las del castellano.
  ///
  /// In es, this message translates to:
  /// **'Desde {from} hasta {to}'**
  String settingsAgeRangeSpan(int from, int to);

  /// Igual que settingsAgeRangeSpan cuando el tope está arriba del todo: a partir de 80 lo que se quiere decir es "y más", no una edad exacta.
  ///
  /// In es, this message translates to:
  /// **'Desde {from} hasta {to} y más'**
  String settingsAgeRangeSpanUp(int from, int to);

  /// El resumen corto, en grande, cuando el tope está arriba del todo. Sin el "y más" se leería como si a los 81 dejaras de salir.
  ///
  /// In es, this message translates to:
  /// **'{from} – {to} y más'**
  String settingsAgeRangeShortUp(int from, int to);

  /// Por qué el control de un adulto no baja de 18: por debajo está el espacio de los menores (14-17), que no se cruza con el de los adultos.
  ///
  /// In es, this message translates to:
  /// **'Menos de 18 no: quienes tienen de 14 a 17 años están en un espacio aparte y no se cruzan con los adultos.'**
  String get settingsAgeRangeMinNote;

  /// Lo que ve un menor (14-17) en «A qué edades sales»: su franja es fija y no hay control que mover.
  ///
  /// In es, this message translates to:
  /// **'Como tienes menos de 18, estás en el espacio de 14 a 17 años: sólo te ve gente de esa edad y sólo ves a gente de esa edad. No se puede cambiar. Al cumplir 18 pasarás al de los adultos.'**
  String get settingsAgeRangeMinorFixed;

  /// Cuando un menor (14-17) intenta ponerse un mood de fiesta/after o escribe un texto con alcohol (mood propio, frase de historia, nombre de grupo).
  ///
  /// In es, this message translates to:
  /// **'En el espacio de 14 a 17 años no se pueden poner moods de fiesta ni textos que hablen de alcohol.'**
  String get moodSoloAdultos;

  /// Alta: la fecha de nacimiento es de alguien con menos de 14 años. Sale debajo del campo y como error del calendario al teclearla.
  ///
  /// In es, this message translates to:
  /// **'Para usar moodi tienes que tener al menos 14 años.'**
  String get profileUnder14;

  /// Alta: aviso debajo de la fecha cuando es de alguien de 14 a 17 años. Explica el espacio aparte, el perfil privado de serie y recomienda supervisión parental.
  ///
  /// In es, this message translates to:
  /// **'Como tienes menos de 18, entrarás en el espacio de 14 a 17 años, separado del de los adultos, y con el perfil privado de serie. Te recomendamos hablarlo con tu madre, padre o tutor.'**
  String get profileMinorNotice;

  /// Aviso corto de que algo se ha guardado bien. Genérico: sirve en cualquier pantalla de ajustes.
  ///
  /// In es, this message translates to:
  /// **'Guardado.'**
  String get toastSaved;

  /// Aviso corto de que no se ha podido guardar. Genérico.
  ///
  /// In es, this message translates to:
  /// **'No se ha podido guardar.'**
  String get toastSaveError;

  /// Segunda mitad de esa línea, tras el punto medio: hasta qué hora dura el mood de hoy. {time} ya viene con los dos dígitos ("09:05").
  ///
  /// In es, this message translates to:
  /// **'activo hasta las {time}'**
  String homeMoodActiveUntil(String time);

  /// Píldora de la tarjeta grande que abre la hoja para cambiar de mood. La flecha la pinta la pantalla, no va en el texto.
  ///
  /// In es, this message translates to:
  /// **'Cambiar mood'**
  String get homeChangeMood;

  /// Título de la pantalla a la que se llega desde "Cambiar mood" y desde la flecha de "Mis moods".
  ///
  /// In es, this message translates to:
  /// **'Elige tu mood'**
  String get chooseMoodTitle;

  /// Bajo el título. {count} es cuántos estados tiene el catálogo de verdad, no un número escrito a mano.
  ///
  /// In es, this message translates to:
  /// **'{count} moods · o crea el tuyo'**
  String chooseMoodSubtitle(int count);

  /// Tarjeta de degradado que abre el constructor de moods propios.
  ///
  /// In es, this message translates to:
  /// **'Crear tu mood'**
  String get chooseMoodCreateTitle;

  /// Segunda línea de esa tarjeta: dice qué se va a poder hacer dentro.
  ///
  /// In es, this message translates to:
  /// **'Ponle nombre, emoji y color'**
  String get chooseMoodCreateBody;

  /// Bajo el nombre de cada mood de la lista. Cuenta gente de tu alrededor que lo lleva puesto AHORA.
  ///
  /// In es, this message translates to:
  /// **'{count, plural, =0{Nadie cerca todavía} =1{1 persona cerca} other{{count} personas cerca}}'**
  String chooseMoodPeopleNearby(int count);

  /// Botón fijo de abajo. {name} es el mood elegido, con sus comillas: guardar sin decir el qué no dice nada.
  ///
  /// In es, this message translates to:
  /// **'Guardar «{name}»'**
  String chooseMoodSave(String name);

  /// Rótulo de la lista cuando estás buscando, en lugar de "Moods más usados".
  ///
  /// In es, this message translates to:
  /// **'Resultados'**
  String get chooseMoodResults;

  /// Cuando la búsqueda no encuentra nada. Dice la salida (crearlo), que es lo que se quiere hacer justo entonces.
  ///
  /// In es, this message translates to:
  /// **'Nada con ese nombre. Puedes crearlo tú.'**
  String get chooseMoodNoResults;

  /// Cuántos mensajes seguidos de la misma conversación resume una fila de Avisos. Se pinta como número en una pastilla; el texto entero es lo que lee un lector de pantalla.
  ///
  /// In es, this message translates to:
  /// **'{count, plural, =1{1 mensaje} other{{count} mensajes}}'**
  String notificationsMessageCount(int count);

  /// Pista del buscador de Home. Home busca PERSONAS; el catálogo de moods se busca en la pantalla de elegir mood, que es otra.
  ///
  /// In es, this message translates to:
  /// **'Buscar personas'**
  String get homeSearchPeople;

  /// Bajo el buscador de personas. Dice el alcance real y no lo promete todo: sólo se puede buscar entre quien ya se puede ver.
  ///
  /// In es, this message translates to:
  /// **'Entre la gente que tienes cerca ahora'**
  String get searchPeopleScope;

  /// Cuando la búsqueda de personas no encuentra a nadie.
  ///
  /// In es, this message translates to:
  /// **'Nadie con ese nombre por aquí.'**
  String get searchPeopleEmpty;

  /// Antes de escribir nada, en la hoja de buscar personas.
  ///
  /// In es, this message translates to:
  /// **'Escribe un nombre para buscar.'**
  String get searchPeopleHint;

  /// Cuántos avisos iguales resume una fila que NO es de mensajes (cuatro "X ha aceptado tu solicitud", por ejemplo). Para los de mensaje está notificationsMessageCount, que cuenta mensajes y no avisos.
  ///
  /// In es, this message translates to:
  /// **'{count, plural, =1{1 aviso} other{{count} avisos}}'**
  String notificationsGroupCount(int count);

  /// Estado vacío al final de la ficha de otra persona, cuando no tiene ni destacadas ni historias de hoy. Sin él quedaban ~450 px de blanco en la pantalla a la que llevan el mapa, la lista y la Home. En tercera persona y sin reproche: describe a esa persona, no le habla, y "todavía" deja claro que es un momento, no un rasgo.
  ///
  /// In es, this message translates to:
  /// **'Todavía no ha publicado nada'**
  String get personNoContentTitle;

  /// Bajo el disparador de la cámara: recuerda que no hace falta hacer la foto ahora. Hasta que existió esta clave no se pintaba ninguna frase ahí.
  ///
  /// In es, this message translates to:
  /// **'Puedes elegir una foto que ya tengas.'**
  String get cameraPickInstead;

  /// El buscador global tiene un freno en el servidor (40 búsquedas por minuto). Antes esto se leía con el error genérico, que no explica nada y parece una avería: dice que es un freno y que se pasa solo.
  ///
  /// In es, this message translates to:
  /// **'Demasiadas búsquedas seguidas. Espera un momento.'**
  String get searchPeopleTooMany;

  /// Primera pestaña del selector de música: el catálogo entero, sin filtrar por género.
  ///
  /// In es, this message translates to:
  /// **'Todas'**
  String get musicTabAll;

  /// Genero del catalogo de musica. Sustituye a musicGenreChill en los chips: 'Chill' ya es el nombre de un MOMENTO (la fila de pestanas de arriba) y tenerlo dos veces en la misma pantalla significando cosas distintas confunde. Lo-fi es ademas lo que esas pistas son.
  ///
  /// In es, this message translates to:
  /// **'Lo-fi'**
  String get musicGenreLofi;

  /// Genero del catalogo de musica. Sustituye a musicGenreParty en los chips, por lo mismo que musicGenreLofi: 'Fiesta' ya es un MOMENTO.
  ///
  /// In es, this message translates to:
  /// **'Dance'**
  String get musicGenreDance;

  /// Género del catálogo de música. Los doce géneros son las pestañas del selector.
  ///
  /// In es, this message translates to:
  /// **'Chill'**
  String get musicGenreChill;

  /// Género del catálogo de música.
  ///
  /// In es, this message translates to:
  /// **'Ambiente'**
  String get musicGenreAmbient;

  /// Género del catálogo de música.
  ///
  /// In es, this message translates to:
  /// **'Piano'**
  String get musicGenrePiano;

  /// Género del catálogo de música.
  ///
  /// In es, this message translates to:
  /// **'Clásica'**
  String get musicGenreClassical;

  /// Género del catálogo de música.
  ///
  /// In es, this message translates to:
  /// **'Electrónica'**
  String get musicGenreElectronic;

  /// Género del catálogo de música.
  ///
  /// In es, this message translates to:
  /// **'Jazz'**
  String get musicGenreJazz;

  /// Género del catálogo de música.
  ///
  /// In es, this message translates to:
  /// **'Rock'**
  String get musicGenreRock;

  /// Género del catálogo de música.
  ///
  /// In es, this message translates to:
  /// **'Urbano'**
  String get musicGenreUrban;

  /// Género del catálogo de música.
  ///
  /// In es, this message translates to:
  /// **'Fiesta'**
  String get musicGenreParty;

  /// Género del catálogo de música: banda sonora, música de película.
  ///
  /// In es, this message translates to:
  /// **'Cine'**
  String get musicGenreCinematic;

  /// Género del catálogo de música.
  ///
  /// In es, this message translates to:
  /// **'Acústica'**
  String get musicGenreAcoustic;

  /// Género del catálogo de música: músicas del mundo.
  ///
  /// In es, this message translates to:
  /// **'Mundo'**
  String get musicGenreWorld;

  /// Ánimo de una pista. El ánimo NO es pestaña: es atajo de búsqueda, porque sólo lo trae una de las dos fuentes del catálogo.
  ///
  /// In es, this message translates to:
  /// **'Tranquilo'**
  String get musicMoodCalm;

  /// Ánimo de una pista (atajo de búsqueda, no pestaña).
  ///
  /// In es, this message translates to:
  /// **'Alegre'**
  String get musicMoodHappy;

  /// Ánimo de una pista (atajo de búsqueda, no pestaña): con marcha, para bailar.
  ///
  /// In es, this message translates to:
  /// **'Marchoso'**
  String get musicMoodGroovy;

  /// Ánimo de una pista (atajo de búsqueda, no pestaña).
  ///
  /// In es, this message translates to:
  /// **'Intenso'**
  String get musicMoodIntense;

  /// Ánimo de una pista (atajo de búsqueda, no pestaña).
  ///
  /// In es, this message translates to:
  /// **'Oscuro'**
  String get musicMoodDark;

  /// Ánimo de una pista (atajo de búsqueda, no pestaña).
  ///
  /// In es, this message translates to:
  /// **'Misterioso'**
  String get musicMoodMysterious;

  /// Acción para editar una historia destacada del perfil.
  ///
  /// In es, this message translates to:
  /// **'Editar esta destacada'**
  String get highlightEditAction;

  /// Fila de un corazón recibido, con el nombre de quien lo dio. Los corazones dejaron de ser anónimos por encargo del dueño.
  ///
  /// In es, this message translates to:
  /// **'{name} te ha dado un corazón'**
  String heartsFromRow(String name);

  /// Los corazones ANTIGUOS, juntos en una línea contada. Se dieron cuando la app prometía anonimato y por eso siguen sin nombre: la promesa con la que se dieron se respeta. Sólo cuenta los viejos; los nuevos van uno a uno con heartsFromRow.
  ///
  /// In es, this message translates to:
  /// **'{count, plural, =1{1 de antes, sin nombre} other{{count} de antes, sin nombre}}'**
  String heartsLegacyRow(int count);

  /// Rótulo del campo del identificador único (la arroba).
  ///
  /// In es, this message translates to:
  /// **'Tu identificador'**
  String get arrobaLabel;

  /// Texto de ejemplo dentro del campo de la arroba. Va sin la @: la pinta la pantalla.
  ///
  /// In es, this message translates to:
  /// **'tunombre'**
  String get arrobaHint;

  /// Línea de ayuda bajo el campo: para qué sirve la arroba y qué caracteres admite.
  ///
  /// In es, this message translates to:
  /// **'Es único en moodi y sirve para que te encuentren sin confusiones. Letras, números, punto y guion bajo.'**
  String get arrobaAyuda;

  /// La arroba escrita está libre.
  ///
  /// In es, this message translates to:
  /// **'Libre. Es como te encontrarán, y no se repite.'**
  String get arrobaLibre;

  /// La arroba escrita ya la tiene otra persona.
  ///
  /// In es, this message translates to:
  /// **'Ya lo tiene otra persona'**
  String get arrobaCogida;

  /// Mientras se pregunta al servidor si la arroba está libre.
  ///
  /// In es, this message translates to:
  /// **'Comprobando…'**
  String get arrobaComprobando;

  /// Rechazo: la arroba es más corta que el mínimo. El número va como argumento y no escrito en el texto, para que no se quede viejo si cambia kArrobaMin.
  ///
  /// In es, this message translates to:
  /// **'Al menos {min} caracteres'**
  String arrobaFalloCorta(int min);

  /// Rechazo: la arroba pasa del máximo. El número va como argumento (kArrobaMax).
  ///
  /// In es, this message translates to:
  /// **'Como mucho {max} caracteres'**
  String arrobaFalloLarga(int max);

  /// Rechazo: lleva un carácter que no se admite.
  ///
  /// In es, this message translates to:
  /// **'Solo letras sin tilde, números, punto y guion bajo'**
  String get arrobaFalloCaracter;

  /// Rechazo: no empieza por letra.
  ///
  /// In es, this message translates to:
  /// **'Tiene que empezar por una letra'**
  String get arrobaFalloEmpiezaMal;

  /// Rechazo: termina en punto o en guion bajo.
  ///
  /// In es, this message translates to:
  /// **'No puede terminar en punto ni en guion bajo'**
  String get arrobaFalloTerminaMal;

  /// Rechazo: dos puntos o dos guiones bajos seguidos.
  ///
  /// In es, this message translates to:
  /// **'Sin dos puntos ni dos guiones seguidos'**
  String get arrobaFalloDobleSeparador;

  /// Rechazo: es una de las arrobas que se guarda la app.
  ///
  /// In es, this message translates to:
  /// **'Ese identificador está reservado'**
  String get arrobaFalloReservada;

  /// No se pudo comprobar la arroba porque falló la red.
  ///
  /// In es, this message translates to:
  /// **'No se ha podido comprobar. Inténtalo otra vez.'**
  String get arrobaErrorRed;

  /// Cuánto falta para poder volver a cambiar la arroba. Se cambia de tarde en tarde a propósito: la arroba es como te encuentra la gente.
  ///
  /// In es, this message translates to:
  /// **'Podrás cambiarlo dentro de {dias} días.'**
  String arrobaEspera(int dias);

  /// La arroba escrita es la que ya tienes puesta: ni libre ni cogida.
  ///
  /// In es, this message translates to:
  /// **'Este ya es el tuyo'**
  String get arrobaTuya;

  /// Enlace de la cabecera de Chat que lleva a las solicitudes. Es un enlace, no una fila ni una chapa con el número: el punto rosa de al lado ya dice que hay alguna.
  ///
  /// In es, this message translates to:
  /// **'Solicitudes'**
  String get chatRequestsLink;

  /// Título de la pantalla de solicitudes de chat.
  ///
  /// In es, this message translates to:
  /// **'Solicitudes de chat'**
  String get chatRequestsTitle;

  /// Vacío de la pantalla de solicitudes de chat: titular.
  ///
  /// In es, this message translates to:
  /// **'Aún no hay solicitudes de chat'**
  String get chatRequestsEmptyTitle;

  /// Vacío de la pantalla de solicitudes de chat. No se limita a decir que no hay ninguna: dice qué controla quien mira, que es a quién deja mandárselas (Ajustes).
  ///
  /// In es, this message translates to:
  /// **'Cuando alguien quiera hablar contigo, su solicitud aparecerá aquí. En Ajustes puedes elegir quién puede mandártelas.'**
  String get chatRequestsEmptyBody;

  /// Aviso sobre el visor mientras se graba vídeo CON sonido. Que se esté grabando audio se dice siempre, no se da por supuesto.
  ///
  /// In es, this message translates to:
  /// **'Grabando sonido'**
  String get cameraRecordingSound;

  /// El botón del flash de la cámara. Existe para que el botón tenga NOMBRE: hasta ahora era un icono sin etiqueta, o sea invisible para un lector de pantalla.
  ///
  /// In es, this message translates to:
  /// **'Flash'**
  String get cameraFlash;

  /// Al guardar un mood con un taco o un insulto. Dice POR QUÉ (lo lee gente que no te conoce) en vez de sólo prohibir: un mood propio se publica y lo ve cualquiera.
  ///
  /// In es, this message translates to:
  /// **'Ese mood no se puede publicar. Escríbelo de otra forma: lo va a leer gente que no te conoce.'**
  String get moderacionBloqueo;

  /// Al guardar odio, una amenaza o contenido sexual con menores. Aquí no se explica ni se invita a reescribirlo.
  ///
  /// In es, this message translates to:
  /// **'Ese mood va contra las normas de moodi y no se puede publicar.'**
  String get moderacionGrave;

  /// Debajo del campo MIENTRAS se escribe. En voz baja a propósito: todavía no ha pulsado nada y puede estar a media palabra.
  ///
  /// In es, this message translates to:
  /// **'Así no vas a poder publicarlo.'**
  String get moderacionEscribiendo;

  /// Cuando el mood lo ha retirado el SERVIDOR (se coló por otro camino) y se vuelve a entrar en la app.
  ///
  /// In es, this message translates to:
  /// **'Hemos retirado tu mood porque no cumplía las normas. Puedes ponerte otro cuando quieras.'**
  String get moderacionRetirado;

  /// Pestana del constructor de emoji: la SILUETA del mood (redonda, corazon, llama). Estaba en un mapa provisional dentro de crear_emoji.dart.
  ///
  /// In es, this message translates to:
  /// **'Forma'**
  String get emojiTabShape;

  /// Rotulo de la vista previa del emoji recien construido, tal como se vera de bola en el mapa.
  ///
  /// In es, this message translates to:
  /// **'Así se ve en el mapa'**
  String get emojiPreviewMap;

  /// El servidor ha VACIADO el nombre por incumplir las normas. Se lee en el alta, a donde vuelve sola la app: sin nombre AppUser.isComplete es false y main.dart planta CreateProfileScreen.
  ///
  /// In es, this message translates to:
  /// **'Hemos retirado tu nombre porque no cumplía las normas. Elige otro para seguir.'**
  String get moderacionNombreRetirado;

  /// El mood lo han retirado TRES DENUNCIAS y no el filtro. Es otra frase a proposito: no ha saltado ninguna regla suya, ha saltado gente.
  ///
  /// In es, this message translates to:
  /// **'Varias personas han denunciado tu mood y lo hemos retirado. Si crees que es un error, puedes reclamarlo.'**
  String get moderacionRetiradoDenuncia;

  /// Boton para reclamar un mood retirado por denuncias.
  ///
  /// In es, this message translates to:
  /// **'Reclamar'**
  String get moderacionReclamar;

  /// Reclamacion aceptada: se devuelve el mood y queda blindado unos dias contra nuevas denuncias. Los dias van como argumento, no escritos en el texto.
  ///
  /// In es, this message translates to:
  /// **'Te hemos devuelto tu mood. Nadie podrá volver a denunciarlo en {dias} días.'**
  String moderacionReclamaOk(int dias);

  /// Reclamacion que no procede: el filtro ya habia dicho que no, asi que devolver el mood no serviria de nada.
  ///
  /// In es, this message translates to:
  /// **'Ese mood no se puede publicar de todas formas.'**
  String get moderacionReclamaNo;

  /// Boton para denunciar el mood de otra persona.
  ///
  /// In es, this message translates to:
  /// **'Denunciar este mood'**
  String get moderacionDenunciarMood;

  /// Acuse de recibo tras denunciar. Corto y sin prometer un plazo ni un resultado que no vaya a cumplirse.
  ///
  /// In es, this message translates to:
  /// **'Gracias. Lo miraremos.'**
  String get moderacionDenunciaEnviada;

  /// La salida de la puerta del identificador: se entra en la app sin elegir arroba y se decide despues. Sin esto la puerta encerraba a quien no se decidia.
  ///
  /// In es, this message translates to:
  /// **'Más tarde'**
  String get arrobaMasTarde;

  /// Aviso: alguien te ha etiquetado en su historia. El servidor sella el codigo etiquetaRecibida y el nombre; la frase se monta aqui, en el idioma de quien la lee.
  ///
  /// In es, this message translates to:
  /// **'{name} te ha etiquetado en su historia'**
  String notifTagged(String name);

  /// Pestana de MOMENTO del selector de musica. Ojo: hay un genero que tambien se llama Fiesta (musicGenreParty) y son cosas distintas, ver docs.
  ///
  /// In es, this message translates to:
  /// **'Fiesta'**
  String get musicMomentParty;

  /// Pestana de MOMENTO. Coincide en palabra con el genero musicGenreChill y no es lo mismo.
  ///
  /// In es, this message translates to:
  /// **'Chill'**
  String get musicMomentChill;

  /// Pestana de MOMENTO: musica de verano.
  ///
  /// In es, this message translates to:
  /// **'Verano'**
  String get musicMomentSummer;

  /// Pestana de MOMENTO: musica melancolica.
  ///
  /// In es, this message translates to:
  /// **'Melancolía'**
  String get musicMomentMelancholy;

  /// Pestana de MOMENTO: musica con energia.
  ///
  /// In es, this message translates to:
  /// **'Energía'**
  String get musicMomentEnergy;

  /// Pestana de MOMENTO: musica de pelicula. Coincide con el genero musicGenreCinematic y tampoco es lo mismo.
  ///
  /// In es, this message translates to:
  /// **'De peli'**
  String get musicMomentCinema;

  /// Boton del editor de historia que abre la hoja de etiquetar.
  ///
  /// In es, this message translates to:
  /// **'Etiquetar'**
  String get storyTagPeople;

  /// Titulo de la hoja de etiquetar.
  ///
  /// In es, this message translates to:
  /// **'Etiquetar a alguien'**
  String get storyTagTitle;

  /// Marcador del buscador de la hoja de etiquetar.
  ///
  /// In es, this message translates to:
  /// **'Buscar'**
  String get storyTagSearch;

  /// Vacio de la hoja de etiquetar: no hay ningun seguimiento mutuo todavia.
  ///
  /// In es, this message translates to:
  /// **'Todavía no sigues a nadie que te siga.'**
  String get storyTagNobody;

  /// La busqueda de la hoja de etiquetar no encuentra a nadie.
  ///
  /// In es, this message translates to:
  /// **'Nadie con ese nombre.'**
  String get storyTagNoMatch;

  /// No se pudo cargar la lista de gente a la que etiquetar.
  ///
  /// In es, this message translates to:
  /// **'No se pudo cargar la lista.'**
  String get storyTagLoadError;

  /// Se ha llegado al tope de personas etiquetadas. El numero va como ARGUMENTO (Repo.kTopeEtiquetas) y no escrito en el texto: escrito, el dia que cambie el tope quedan cinco mentiras.
  ///
  /// In es, this message translates to:
  /// **'Como mucho {max} personas.'**
  String storyTagFull(int max);

  /// Pie del visor con UNA persona etiquetada. La frase entera en una clave y el nombre dentro: antes eran dos trozos sueltos ('con' + nombre + 'y' + n + 'mas') pegados en el cliente, y eso obliga a que las cinco lenguas ordenen igual.
  ///
  /// In es, this message translates to:
  /// **'con {name}'**
  String storyTagWithOne(String name);

  /// Pie del visor con VARIAS personas etiquetadas: la primera por su nombre y el resto contado.
  ///
  /// In es, this message translates to:
  /// **'con {name} y {count} más'**
  String storyTagWithMore(String name, int count);

  /// LA SALIDA DE EMERGENCIA de una etiqueta. En primera persona y con el verbo delante: es una accion sobre uno mismo, no una gestion.
  ///
  /// In es, this message translates to:
  /// **'Quitarme de esta historia'**
  String get storyTagRemoveMe;

  /// Acuse tras quitarse de una historia.
  ///
  /// In es, this message translates to:
  /// **'Ya no sales en esta historia'**
  String get storyTagRemovedMe;

  /// Boton de la hoja del aviso de etiqueta: abrir la historia.
  ///
  /// In es, this message translates to:
  /// **'Ver la historia'**
  String get storyTagOpenStory;

  /// Pie del selector de musica: cuanto hay y con que licencia. Los dos numeros van como argumento; escritos se quedarian viejos a la primera tanda de pistas. Sustituye a musicCatalogFooter, que solo llevaba uno y no llego a usarse nunca.
  ///
  /// In es, this message translates to:
  /// **'{tracks} pistas de {artists} artistas · dominio público y CC-BY, uso comercial permitido'**
  String musicCatalogCredit(int tracks, int artists);

  /// Entrada del menu del visor que abre el credito de la musica. Se cita al autor DESDE DONDE SUENA porque media licencia CC-BY se cumple citandolo, y citarlo solo en un documento del repositorio no vale de nada.
  ///
  /// In es, this message translates to:
  /// **'Música: {title}'**
  String storyMusicMenuItem(String title);

  /// Titulo de la hoja con el credito de la musica de una historia.
  ///
  /// In es, this message translates to:
  /// **'Música de esta historia'**
  String get storyMusicTitle;

  /// Rotulo sobre la lista de Elegir mood. Sustituye a chooseMoodTopUsed ('Moods mas usados'): la lista es el CATALOGO ENTERO -1.540 frases- y llamarla 'los mas usados' prometia un recorte que no existe y un dato por frase que hoy tampoco. Va ordenada por uso de FAMILIA, pero eso es el orden, no un filtro.
  ///
  /// In es, this message translates to:
  /// **'Todos los moods'**
  String get chooseMoodAllMoods;

  /// Encabezado corto de la fila de destacadas, el de la maqueta. Se usa en el perfil propio Y en la ficha ajena: son la misma fila y no pueden llamarse distinto. No sustituye a sectionHighlights ('Historias destacadas'), que sigue rotulando el selector del editor de portadas, donde hace falta decir que son historias.
  ///
  /// In es, this message translates to:
  /// **'Destacadas'**
  String get sectionHighlightsShort;

  /// Boton del editor de historia que apaga el sonido del video. Antes la unica forma de callar un video era ponerle musica, o sea publicar con una cancion que no habias pedido.
  ///
  /// In es, this message translates to:
  /// **'Silenciar el sonido'**
  String get storyEditorMute;

  /// El mismo boton cuando el video ya esta silenciado: devuelve el sonido del sitio.
  ///
  /// In es, this message translates to:
  /// **'Devolver el sonido'**
  String get storyEditorUnmute;

  /// Aviso al poner musica sobre un video: la cancion apaga el sonido original. Antes se hacia en silencio y la voz de quien salia desaparecia sin avisar.
  ///
  /// In es, this message translates to:
  /// **'Con música, el sonido del vídeo se apaga'**
  String get storyEditorMusicMutes;

  /// Accion de la pastilla del mood en el perfil propio. Edita EL MOOD, no el perfil.
  ///
  /// In es, this message translates to:
  /// **'EDITAR'**
  String get profileEditAction;

  /// Rotulo del lapiz de la cabecera del perfil. Abre la hoja del fondo (color o foto).
  ///
  /// In es, this message translates to:
  /// **'Cambiar tu fondo'**
  String get profileBackgroundEdit;

  /// Titulo de la hoja que deja elegir entre un color y una foto de fondo.
  ///
  /// In es, this message translates to:
  /// **'El fondo de tu perfil'**
  String get profileBackgroundTitle;

  /// Fila de la hoja del fondo que abre la paleta de siempre.
  ///
  /// In es, this message translates to:
  /// **'Elegir un color'**
  String get profileBackgroundColor;

  /// Fila de la hoja del fondo cuando todavia no hay foto.
  ///
  /// In es, this message translates to:
  /// **'Poner una foto'**
  String get profileBackgroundPhoto;

  /// La misma fila cuando ya hay una foto puesta.
  ///
  /// In es, this message translates to:
  /// **'Cambiar la foto'**
  String get profileBackgroundPhotoChange;

  /// Solo sale si hay foto. Al quitarla vuelve el color elegido, que siempre existe.
  ///
  /// In es, this message translates to:
  /// **'Quitar la foto'**
  String get profileBackgroundPhotoRemove;

  /// Aviso mientras sube la foto de fondo.
  ///
  /// In es, this message translates to:
  /// **'Subiendo la foto…'**
  String get profileBackgroundUploading;

  /// Titulo del editor de encuadre del fondo.
  ///
  /// In es, this message translates to:
  /// **'Encuadra tu foto'**
  String get profileFondoFrame;

  /// Pista del editor de encuadre. Nombra el raton y la barra a proposito: en escritorio no hay pellizco de dos dedos.
  ///
  /// In es, this message translates to:
  /// **'Arrastra la foto para colocarla y usa la barra para acercarla'**
  String get profileFondoHint;

  /// Devuelve la foto de fondo al centro y sin acercar.
  ///
  /// In es, this message translates to:
  /// **'Centrar'**
  String get profileFondoReset;

  /// Rotulo del boton de camara sobre el avatar del perfil.
  ///
  /// In es, this message translates to:
  /// **'Cambiar tu foto'**
  String get profilePhotoChange;

  /// Invitacion del perfil propio cuando todavia no hay ninguna historia.
  ///
  /// In es, this message translates to:
  /// **'Publica tu primera historia'**
  String get profileEmptyStoriesCta;

  /// Lo que pasa al denunciar un mood. Tiene que decir la VERDAD y nada mas: si promete mas de lo que hace, la gente denunciara esperando otra cosa.
  ///
  /// In es, this message translates to:
  /// **'Si tres personas distintas lo denuncian, se le retira el mood y nada más: no se le bloquea ni se le expulsa, y podrá reclamarlo si fue un error.'**
  String get moderacionDenunciaQuePasa;

  /// Boton que confirma la denuncia, detras de la explicacion.
  ///
  /// In es, this message translates to:
  /// **'Denunciar el mood'**
  String get moderacionDenunciaConfirmar;

  /// Aviso: te han invitado a un grupo. {nombre} es el del GRUPO y {quien} la persona.
  ///
  /// In es, this message translates to:
  /// **'{quien} te ha invitado a {nombre}'**
  String notifGrupoInvitacion(String quien, String nombre);

  /// Aviso: alguien ha escrito en un grupo. Se agrupa uno por grupo; si hay mas de uno se le pega detras notifGrupoMensajeMas.
  ///
  /// In es, this message translates to:
  /// **'{quien} en {nombre}: {extracto}'**
  String notifGrupoMensaje(String quien, String nombre, String extracto);

  /// La coleta del aviso de grupo cuando hay mas de un mensaje sin leer. Aqui el numero SI dice algo: son mensajes que quedan por leer.
  ///
  /// In es, this message translates to:
  /// **'y {n} más'**
  String notifGrupoMensajeMas(int n);

  /// Aviso: alguien ha entrado en tu grupo. Solo le llega a quien manda. Trae un contador que NO se pinta: 'Ana se ha unido, y 3 mas' no quiere decir nada, es un hecho y no una cuenta de cosas por leer.
  ///
  /// In es, this message translates to:
  /// **'{quien} se ha unido a {nombre}'**
  String notifGrupoUnido(String quien, String nombre);

  /// Aviso: te han echado de un grupo. NO dice quien lo hizo, y es a proposito: dentro del grupo el rastro si lleva nombre -a la vista de todos, que es lo que hace que echar tenga coste social- pero quien ya esta fuera no puede hacer nada con ese dato.
  ///
  /// In es, this message translates to:
  /// **'Ya no estás en {nombre}'**
  String notifGrupoExpulsado(String nombre);

  /// Aviso: te han nombrado administrador de un grupo.
  ///
  /// In es, this message translates to:
  /// **'Ahora administras {nombre}'**
  String notifGrupoAdmin(String nombre);

  /// Aviso: heredas el grupo porque se fue quien lo creo. Distinto de notifGrupoAdmin aunque se parezcan: aqui NO te ha nombrado nadie, y conviene que se note porque heredar una responsabilidad sin enterarte es injusto.
  ///
  /// In es, this message translates to:
  /// **'{nombre} es tuyo: se fue quien lo creó'**
  String notifGrupoMando(String nombre);

  /// Fila de Ajustes > Cuenta que abre el resumen del mes. Va al lado del archivo de historias y no en Privacidad: es tu material guardado, no un ajuste de quien ve que. El texto sale de RT.tituloCorto en core/resumen_textos.dart, que es el fichero puente.
  ///
  /// In es, this message translates to:
  /// **'Tu mes'**
  String get resumenMesTitle;

  /// Rotulo del boton apagado de una fila de Cerca cuando esa persona solo acepta solicitudes de quien la sigue. Lleva a su ficha, que es donde esta Seguir: en la lista no va, porque seguir es una decision sobre el perfil.
  ///
  /// In es, this message translates to:
  /// **'Abre el perfil de {name} para poder escribirle'**
  String nearbyA11yOpenProfileToFollow(String name);

  /// Aviso cuando el aparato no ofrece ninguna forma de compartir la tarjeta.
  ///
  /// In es, this message translates to:
  /// **'Aquí no se puede compartir la tarjeta'**
  String get shareNoWay;

  /// Resumen del mes · rotulo pequeno de la portada, encima del nombre del mes.
  ///
  /// In es, this message translates to:
  /// **'Tu mes'**
  String get resumenTituloCorto;

  /// Resumen del mes · portada. {mes} es el nombre del mes ya traducido ("agosto"). En posesivo a proposito: un mes es un calendario, "tu agosto" es algo que le paso a alguien.
  ///
  /// In es, this message translates to:
  /// **'Tu {mes}'**
  String resumenTuMes(String mes);

  /// Resumen del mes · pie de la portada.
  ///
  /// In es, this message translates to:
  /// **'Así fue'**
  String get resumenPortadaPie;

  /// Resumen del mes · tarjeta de la hora. Debajo va la hora, redondeada a la media hora.
  ///
  /// In es, this message translates to:
  /// **'Tus noches empiezan a las'**
  String get resumenHoraTitulo;

  /// Resumen del mes · tarjeta de la frase mas repetida.
  ///
  /// In es, this message translates to:
  /// **'Lo que más escribiste'**
  String get resumenFraseTitulo;

  /// Resumen del mes · cuantas noches se repitio esa frase. {n} es el numero de noches.
  ///
  /// In es, this message translates to:
  /// **'{n, plural, one{Una noche} other{{n} noches}}'**
  String resumenFraseVeces(int n);

  /// Resumen del mes · tarjeta de la noche mas movida.
  ///
  /// In es, this message translates to:
  /// **'Tu noche más larga'**
  String get resumenNocheTitulo;

  /// Resumen del mes · cuantas cosas (moods + historias) hubo esa noche. {n} es el total.
  ///
  /// In es, this message translates to:
  /// **'{n} cosas en una sola noche'**
  String resumenNocheCosas(int n);

  /// Resumen del mes · tarjeta de corazones recibidos.
  ///
  /// In es, this message translates to:
  /// **'Corazones que te dieron'**
  String get resumenCorazonesTitulo;

  /// Resumen del mes · pie de la tarjeta de corazones. Los corazones son anonimos y esto lo recuerda.
  ///
  /// In es, this message translates to:
  /// **'Y sigues sin saber de quién'**
  String get resumenCorazonesPie;

  /// Resumen del mes · tarjeta final, el mood que mas se repitio.
  ///
  /// In es, this message translates to:
  /// **'Tu mood del mes'**
  String get resumenMoodTitulo;

  /// Resumen del mes · cuantas veces se puso ese mood. {n} es el numero.
  ///
  /// In es, this message translates to:
  /// **'{n} veces'**
  String resumenMoodVeces(int n);

  /// Resumen del mes · cuando no se llega al umbral y no hay resumen que ensenar.
  ///
  /// In es, this message translates to:
  /// **'Este mes no hay resumen'**
  String get resumenSinTitulo;

  /// Resumen del mes · pie de "no hay resumen". Sin cifras ni cuanto ha faltado: eso seria un reproche.
  ///
  /// In es, this message translates to:
  /// **'Sal, y el que viene sí.'**
  String get resumenSinPie;

  /// Resumen del mes · boton de compartir la tarjeta.
  ///
  /// In es, this message translates to:
  /// **'Compartir'**
  String get resumenCompartir;

  /// Resumen del mes · boton para cambiar la cancion de fondo.
  ///
  /// In es, this message translates to:
  /// **'Otra canción'**
  String get resumenCambiarMusica;

  /// Resumen del mes · mientras se montan las tarjetas.
  ///
  /// In es, this message translates to:
  /// **'Montando tu mes…'**
  String get resumenCargando;

  /// Título del paso 1 del alta: confirmar la dirección de correo.
  ///
  /// In es, this message translates to:
  /// **'Confirma tu correo'**
  String get signupEmailTitle;

  /// Bajo el título del paso 1: qué pasa al abrir el enlace y por qué hace falta.
  ///
  /// In es, this message translates to:
  /// **'Ábrelo y entras solo, sin volver aquí. Sin confirmarlo no podríamos devolverte la cuenta si pierdes la contraseña.'**
  String get signupEmailBody;

  /// Rótulo pequeño de la tarjeta del paso 1, encima de la dirección.
  ///
  /// In es, this message translates to:
  /// **'Te hemos mandado el enlace a'**
  String get signupEmailSentTo;

  /// Bajo la dirección, en el paso 1. [[cambiar]] es el enlace para corregir la dirección.
  ///
  /// In es, this message translates to:
  /// **'Si está mal escrito, [[cambiar]]. Mira también en spam.'**
  String get signupEmailWrong;

  /// El enlace de dentro de signupEmailWrong: corregir la dirección.
  ///
  /// In es, this message translates to:
  /// **'cámbialo'**
  String get signupEmailChangeLink;

  /// Botón en reposo del paso 1: la pantalla está esperando a que se abra el enlace.
  ///
  /// In es, this message translates to:
  /// **'Esperando a que abras el enlace…'**
  String get signupEmailWaiting;

  /// Pregunta de la última línea del paso 1, antes del enlace de reenviar.
  ///
  /// In es, this message translates to:
  /// **'¿No te ha llegado?'**
  String get signupEmailNotArrived;

  /// Enlace para volver a mandar el correo de confirmación.
  ///
  /// In es, this message translates to:
  /// **'Reenviar'**
  String get signupEmailResend;

  /// Aviso tras reenviar el correo de confirmación.
  ///
  /// In es, this message translates to:
  /// **'Te lo hemos vuelto a mandar. Mira también en spam.'**
  String get signupEmailResent;

  /// En la fila verde del paso 2: la dirección ya está confirmada.
  ///
  /// In es, this message translates to:
  /// **'Confirmado'**
  String get signupEmailConfirmed;

  /// Contador de pasos del alta, arriba a la derecha.
  ///
  /// In es, this message translates to:
  /// **'{paso} de {total}'**
  String signupStepOf(int paso, int total);

  /// Título del paso 2 del alta.
  ///
  /// In es, this message translates to:
  /// **'¿Quién eres?'**
  String get signupWhoTitle;

  /// Bajo el título del paso 2: por qué se pide tan poco.
  ///
  /// In es, this message translates to:
  /// **'Lo justo para existir en moodi. La foto y lo que quieras contar se ponen dentro.'**
  String get signupWhoSubtitle;

  /// Título del aviso al tocar «cámbialo» en el paso 1.
  ///
  /// In es, this message translates to:
  /// **'Cambiar la dirección'**
  String get signupChangeEmailTitle;

  /// Cuerpo del aviso de cambiar la dirección: se rehace el alta desde el principio.
  ///
  /// In es, this message translates to:
  /// **'Volvemos a empezar: esta cuenta aún no está confirmada, así que no hay nada que perder. Tendrás que escribir el correo bueno y elegir la contraseña otra vez.'**
  String get signupChangeEmailBody;

  /// Botón que confirma rehacer el alta con otra dirección.
  ///
  /// In es, this message translates to:
  /// **'Empezar de nuevo'**
  String get signupChangeEmailCta;

  /// Si no se pudo deshacer la cuenta sin confirmar: la salida es la flecha de arriba.
  ///
  /// In es, this message translates to:
  /// **'No se ha podido. Sal con la flecha de arriba y crea la cuenta con el correo bueno.'**
  String get signupChangeEmailFailed;

  /// Cabecera de la pantalla de comentarios dentro de la app (ajustes > Ayuda y contacto).
  ///
  /// In es, this message translates to:
  /// **'Enviar comentarios'**
  String get feedbackTitle;

  /// Explicación bajo el título de la pantalla de comentarios.
  ///
  /// In es, this message translates to:
  /// **'Cuéntanos qué mejorarías o qué no funciona. Lo leemos nosotros, sin salir de la app.'**
  String get feedbackSubtitle;

  /// Pista del campo de texto de comentarios.
  ///
  /// In es, this message translates to:
  /// **'Escribe aquí tus comentarios…'**
  String get feedbackHint;

  /// Botón que envía los comentarios.
  ///
  /// In es, this message translates to:
  /// **'Enviar'**
  String get feedbackSend;

  /// Aviso flotante tras enviar comentarios.
  ///
  /// In es, this message translates to:
  /// **'Gracias por tus comentarios.'**
  String get toastFeedbackThanks;

  /// Aviso flotante si falla el envío de comentarios.
  ///
  /// In es, this message translates to:
  /// **'No se pudo enviar. Reintenta.'**
  String get toastFeedbackError;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['ca', 'en', 'es', 'fr', 'it'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'ca':
      return AppLocalizationsCa();
    case 'en':
      return AppLocalizationsEn();
    case 'es':
      return AppLocalizationsEs();
    case 'fr':
      return AppLocalizationsFr();
    case 'it':
      return AppLocalizationsIt();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
