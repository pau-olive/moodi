// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Spanish Castilian (`es`).
class AppLocalizationsEs extends AppLocalizations {
  AppLocalizationsEs([String locale = 'es']) : super(locale);

  @override
  String get appTitle => 'moodi';

  @override
  String splashError(String error) {
    return 'No se pudo iniciar.\n$error';
  }

  @override
  String get commonCancel => 'Cancelar';

  @override
  String get commonAccept => 'Aceptar';

  @override
  String get commonIgnore => 'Ignorar';

  @override
  String get commonSave => 'Guardar cambios';

  @override
  String get commonSendMessage => 'Enviar mensaje';

  @override
  String get commonDelete => 'Eliminar';

  @override
  String get commonClose => 'Cerrar';

  @override
  String commonMeters(int meters) {
    return '$meters m';
  }

  @override
  String get navHome => 'Home';

  @override
  String get navNearby => 'Cerca';

  @override
  String get navChats => 'Chat';

  @override
  String get navProfile => 'Perfil';

  @override
  String get weekdayMonday => 'Lunes';

  @override
  String get weekdayTuesday => 'Martes';

  @override
  String get weekdayWednesday => 'Miércoles';

  @override
  String get weekdayThursday => 'Jueves';

  @override
  String get weekdayFriday => 'Viernes';

  @override
  String get weekdaySaturday => 'Sábado';

  @override
  String get weekdaySunday => 'Domingo';

  @override
  String get monthJanuary => 'enero';

  @override
  String get monthFebruary => 'febrero';

  @override
  String get monthMarch => 'marzo';

  @override
  String get monthApril => 'abril';

  @override
  String get monthMay => 'mayo';

  @override
  String get monthJune => 'junio';

  @override
  String get monthJuly => 'julio';

  @override
  String get monthAugust => 'agosto';

  @override
  String get monthSeptember => 'septiembre';

  @override
  String get monthOctober => 'octubre';

  @override
  String get monthNovember => 'noviembre';

  @override
  String get monthDecember => 'diciembre';

  @override
  String get moodConocerGente => 'Quiero conocer gente';

  @override
  String get moodFiesta => 'Fiesta';

  @override
  String get moodBuenRollo => 'Buen rollo';

  @override
  String get moodAfter => 'After';

  @override
  String get moodRelax => 'Relax';

  @override
  String get moodNoMolestar => 'No molestar';

  @override
  String get moodNone => 'Sin mood';

  @override
  String get extraMoodConAmigos => 'Con mis amigos';

  @override
  String get extraMoodCumple => 'Cumpleaños';

  @override
  String get extraMoodSoloMirando => 'Solo mirando';

  @override
  String get extraMoodMeVoy => 'Me voy en breve';

  @override
  String get extraMoodFotos => 'Haciendo fotos';

  @override
  String distanceBucketShort(int meters) {
    return 'a $meters m';
  }

  @override
  String distanceBucketLong(int meters) {
    return 'A menos de $meters m';
  }

  @override
  String get distanceHereShort => 'aquí';

  @override
  String get distanceHereLong => 'Aquí mismo';

  @override
  String get activityNow => 'Activa ahora';

  @override
  String get activityWhileAgo => 'Activa hace un rato';

  @override
  String activityMinutesAgo(int minutes) {
    String _temp0 = intl.Intl.pluralLogic(
      minutes,
      locale: localeName,
      other: 'Activa hace $minutes min',
      one: 'Activa hace 1 min',
    );
    return '$_temp0';
  }

  @override
  String activityHoursAgo(int hours) {
    String _temp0 = intl.Intl.pluralLogic(
      hours,
      locale: localeName,
      other: 'Activa hace $hours h',
      one: 'Activa hace 1 h',
    );
    return '$_temp0';
  }

  @override
  String get welcomeTagline => 'Descubre quién está en tu mismo mood.';

  @override
  String get welcomeContinueApple => 'Continuar con Apple';

  @override
  String get welcomeContinueGoogle => 'Continuar con Google';

  @override
  String get welcomeSignInError => 'No se pudo iniciar sesión.';

  @override
  String get welcomeLegalNotice =>
      'Al continuar aceptas los [[terms]] y la [[privacy]].';

  @override
  String get legalTermsLink => 'Términos';

  @override
  String get legalPrivacyLink => 'Política de privacidad';

  @override
  String get profileCreateTitle => 'Crea tu perfil';

  @override
  String get profileCreateSubtitle => 'Rápido. En 30 segundos estás dentro.';

  @override
  String get profilePhotoPlaceholder => 'foto';

  @override
  String get profileNameHint => 'Tu nombre';

  @override
  String get profileBirthDateHint => 'Fecha de nacimiento';

  @override
  String get profileBirthDateHelp => 'Fecha de nacimiento';

  @override
  String get profileBioHint => 'Tu descripción';

  @override
  String get profileBioHelp => 'Esto sí lo ve la gente que te encuentre.';

  @override
  String get profileConsentNotice => 'Acepto los [[terms]] y la [[privacy]].';

  @override
  String get profileCreateSubmit => 'Entrar';

  @override
  String get profileCreateError => 'No se pudo crear el perfil.';

  @override
  String get profileSwitchAccount => 'Entrar con otra cuenta';

  @override
  String profileMissing(String campos) {
    return 'Te falta: $campos';
  }

  @override
  String get profileConsentShort => 'aceptar los Términos';

  @override
  String get profilePhoneHint => 'Tu teléfono (opcional)';

  @override
  String get profilePhoneHelp =>
      'Nos sirve para avisarte si hay un problema con tu cuenta. No sale en tu perfil y no lo ve nadie más.';

  @override
  String get profilePhoneInvalid => 'Ese número no encaja con el país elegido.';

  @override
  String get profileNameFromProvider =>
      'Lo hemos traído de tu cuenta. Cámbialo si quieres.';

  @override
  String profileSignedInAs(String email) {
    return 'Entras con $email';
  }

  @override
  String get phoneCountryTitle => 'Prefijo de país';

  @override
  String get phoneCountrySearch => 'Busca un país o un prefijo';

  @override
  String get locationTitle => 'Encuentra gente cerca';

  @override
  String get locationBody =>
      'Usamos tu ubicación solo para ordenar quién está cerca. Nunca mostramos tu posición exacta a nadie.';

  @override
  String get locationAllow => 'Permitir ubicación';

  @override
  String get locationHint =>
      'Sin ubicación activada no ves a nadie ni apareces para los demás.';

  @override
  String get locationDenied =>
      'Sin ubicación no puedes ver a nadie. Actívala en los ajustes del navegador.';

  @override
  String get notifPrimingTitle => 'Entérate al momento';

  @override
  String get notifPrimingBody =>
      'Te avisamos solo cuando alguien te da un corazón, te manda una solicitud de mood, la acepta o te escribe. Nada más.';

  @override
  String get notifPrimingAllow => 'Activar avisos';

  @override
  String get notifPrimingSkip => 'Prefiero mirarlo yo';

  @override
  String homeGreeting(String name) {
    return 'Hola, $name';
  }

  @override
  String get homeQuestion => '¿Cuál es tu mood?';

  @override
  String get homeChooseState => 'Elige tu mood';

  @override
  String homeMoodUntil(String time) {
    return '· hasta las $time';
  }

  @override
  String get homeSearchMoods => 'Buscar moods';

  @override
  String get homeMoreMoods => 'Más moods';

  @override
  String get homeMoodOther => '+ Otro';

  @override
  String get homeNearYou => 'Cerca de ti';

  @override
  String get homeDndNotice =>
      'No apareces para los demás mientras estés en No molestar.';

  @override
  String get homeStatPeople => 'personas';

  @override
  String get homeStatSameMood => 'con tu mood';

  @override
  String get homeStatBirthdays => 'cumpleaños';

  @override
  String get homeStatAfters => 'afters';

  @override
  String homePillNoMood(String day, String time) {
    return '$day · aún sin mood · tienes hasta las $time para elegirlo';
  }

  @override
  String get homeNoMoodTitle => 'Empieza el día con tu mood';

  @override
  String get homeNoMoodBody =>
      'Cada día empiezas de cero. Elige cómo estás hoy y vuelves a aparecer para quien tenga tu mismo plan.';

  @override
  String homeLockedTitle(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count personas a menos de 500 m',
      one: '1 persona a menos de 500 m',
      zero: 'Hay gente a menos de 500 m',
    );
    return '$_temp0';
  }

  @override
  String get homeLockedBody =>
      'Elige tu mood para verlas. Mientras no lo tengas, tú tampoco apareces.';

  @override
  String homeLockedWaiting(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Y $count solicitudes de mood esperando a que elijas',
      one: 'Y 1 solicitud de mood esperando a que elijas',
    );
    return '$_temp0';
  }

  @override
  String get homeNoLocationTitle => 'Falta tu ubicación';

  @override
  String get homeNoLocationBody =>
      'Sin ella no podemos decirte quién hay a menos de 500 m.';

  @override
  String get estadosSheetTitle => 'Moods';

  @override
  String estadosSheetCount(int shown) {
    return '$shown resultados';
  }

  @override
  String get estadosSearchHint => 'Buscar mood';

  @override
  String get estadosEmptyTitle => 'Sin resultados';

  @override
  String get estadosEmptyBody => 'Prueba con otra palabra.';

  @override
  String get notificationsTitle => 'Avisos';

  @override
  String get notificationsMarkRead => 'Marcar leídos';

  @override
  String get notificationsEmptyTitle => 'Sin avisos todavía';

  @override
  String get notificationsEmptyBody =>
      'Aquí verás quién te da un corazón y quién te envía una solicitud de mood.';

  @override
  String get notificationsToday => 'Hoy';

  @override
  String get notificationsEarlier => 'Ayer';

  @override
  String get notificationsView => 'Ver';

  @override
  String get nearbyTitle => 'Cerca de ti';

  @override
  String get nearbyTabList => 'Lista';

  @override
  String get nearbyTabRadar => 'Radar';

  @override
  String get nearbySearching => 'Buscando…';

  @override
  String nearbyCount(int count, int meters) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count personas a menos de $meters m',
      one: '1 persona a menos de $meters m',
      zero: 'Nadie a menos de $meters m',
    );
    return '$_temp0';
  }

  @override
  String nearbyViaBleSuffix(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: ' · $count por Bluetooth',
      one: ' · 1 por Bluetooth',
    );
    return '$_temp0';
  }

  @override
  String get nearbyDemoLocation =>
      'Ubicación de referencia de la beta (Barcelona): el navegador no pudo darnos la tuya.';

  @override
  String get nearbyEmptyTitle => 'Aún no hay nadie cerca';

  @override
  String get nearbyNoMoodTitle => 'Sin mood no ves a nadie';

  @override
  String get nearbyNoMoodCta => 'Elegir mi mood';

  @override
  String get nearbyEmptyBody => 'Vuelve cuando salgas';

  @override
  String get nearbyEmptyCta => 'Compartir moodi';

  @override
  String get nearbyEmptyFilteredTitle => 'Nadie encaja con el filtro';

  @override
  String get nearbyEmptyFilteredBody => 'Prueba a ampliarlo';

  @override
  String nearbyA11ySendRequest(String name) {
    return 'Enviar solicitud de mood a $name';
  }

  @override
  String nearbyA11yRequestSent(String name) {
    return 'Solicitud de mood enviada a $name. Ver estado';
  }

  @override
  String nearbyA11yHeartGive(String name) {
    return 'Dar un corazón a $name';
  }

  @override
  String nearbyA11yHeartRemove(String name) {
    return 'Quitar el corazón a $name';
  }

  @override
  String get radarYou => 'Tú';

  @override
  String get radarScopeNear => 'Cerca';

  @override
  String get radarScopeFar => 'Alrededor';

  @override
  String get radarFarNote =>
      'Más allá de tus 500 m solo se ve el ambiente: cuánta gente hay por zonas y con qué mood. Sin nombres, sin fotos y sin poder escribir.';

  @override
  String get radarFarEmpty =>
      'Por aquí no hay bastante gente como para contar nada sin señalar a nadie.';

  @override
  String radarFarCount(int count) {
    return '$count+';
  }

  @override
  String radarFarRing(int meters) {
    return 'Hasta $meters m';
  }

  @override
  String get nearbyTabMap => 'Mapa';

  @override
  String get mapNorth => 'N';

  @override
  String mapRingKm(int km) {
    return '$km km';
  }

  @override
  String get mapLegendNear => 'Cerca · se abre su ficha';

  @override
  String get mapLegendFar => 'Lejos · solo el ambiente';

  @override
  String get mapFarTapNote =>
      'Ahí no hay ficha que abrir: fuera de tus 500 m solo se ve el ambiente, sin nombres ni distancias.';

  @override
  String get mapCoarseNote =>
      'Fuera de tus 500 m la posición es aproximada: se redondea a una zona de 250 m, nunca el punto exacto de nadie.';

  @override
  String get mapRecenter => 'Volver a mi posición';

  @override
  String get mapZoomIn => 'Acercar';

  @override
  String get mapZoomOut => 'Alejar';

  @override
  String get mapA11yYou => 'Tú, aquí';

  @override
  String mapA11yAmbiente(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count personas por esta zona. Sin identidad: tócalo para ver sus moods.',
      one: 'Alguien por esta zona. Sin identidad: tócalo para ver su mood.',
    );
    return '$_temp0';
  }

  @override
  String get mapA11yMap => 'Mapa de la zona';

  @override
  String mapA11yPerson(String name) {
    return 'Ver la ficha de $name';
  }

  @override
  String mapA11yZone(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Zona con $count personas o más. Sin identidad: tócala para ver sus moods.',
      one: 'Zona con 1 persona o más. Sin identidad: tócala para ver su mood.',
    );
    return '$_temp0';
  }

  @override
  String get filterTitle => 'Filtrar';

  @override
  String filterTitleWithCount(int count) {
    return 'Filtrar · $count';
  }

  @override
  String filterA11yWithCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Filtrar · $count activos',
      one: 'Filtrar · 1 activo',
    );
    return '$_temp0';
  }

  @override
  String get filterReset => 'Restablecer';

  @override
  String get filterClear => 'Quitar filtros';

  @override
  String filterActiveCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count filtros activos',
      one: '1 filtro activo',
    );
    return '$_temp0';
  }

  @override
  String get filterSectionMood => 'Mood';

  @override
  String get filterSectionDistance => 'Distancia';

  @override
  String get filterDistanceNote =>
      'moodi nunca dice a cuántos metros exactos está nadie: solo el tramo.';

  @override
  String get filterSectionAge => 'Edad';

  @override
  String get filterSectionActivity => 'Actividad';

  @override
  String get filterAll => 'Todos';

  @override
  String get filterSameMood => 'Solo con mi mismo mood';

  @override
  String get filterOnlyWithMood => 'Solo con mood puesto';

  @override
  String get filterOnlyWithMoodSubtitle =>
      'Esconde a quien no haya elegido mood o se le haya caducado';

  @override
  String filterAgeOpen(int age) {
    return '$age+';
  }

  @override
  String get filterAgeNoMin => 'Sin mínimo';

  @override
  String filterAgeRange(String min, String max) {
    return '$min – $max';
  }

  @override
  String filterShow(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Ver $count personas',
      one: 'Ver 1 persona',
    );
    return '$_temp0';
  }

  @override
  String get filterShowNone => 'Nadie encaja';

  @override
  String get activityWindowAny => 'Cualquiera';

  @override
  String get activityWindowNow => 'Ahora mismo';

  @override
  String get activityWindowHour => 'Última hora';

  @override
  String get activityWindowToday => 'Hoy';

  @override
  String personNameAge(String name, int age) {
    return '$name, $age';
  }

  @override
  String personAgeYears(int age) {
    return '$age años';
  }

  @override
  String personAgeCity(int age, String city) {
    return '$age años · $city';
  }

  @override
  String get personCityLabel => 'Ciudad';

  @override
  String get personCanTalk => 'Ya podéis hablar.';

  @override
  String get personMutualNotice =>
      'Solo podréis escribiros si los dos aceptáis.';

  @override
  String get personRequestPending =>
      'Solicitud enviada. Se abrirá la conversación en cuanto la acepte.';

  @override
  String get personSendRequest => 'Enviar solicitud de mood';

  @override
  String get personRequestSentPill => 'Solicitud enviada';

  @override
  String get personPhotosToday => 'Sus fotos de hoy';

  @override
  String personA11yOpenStories(String name) {
    return 'Ver las historias de $name';
  }

  @override
  String get personHeartGive => 'Dar un corazón';

  @override
  String get personHeartRemove => 'Quitar el corazón';

  @override
  String get requestSheetTitle => 'Solicitud de mood enviada';

  @override
  String requestSheetBody(String name) {
    return 'Esperando a que $name la acepte. Podréis escribiros en cuanto lo haga.';
  }

  @override
  String get requestWithdraw => 'Retirar solicitud';

  @override
  String requestWithdrawNote(String name) {
    return 'Si la retiras, $name no se entera.';
  }

  @override
  String requestMessageTitle(String name) {
    return 'Enviar mood a $name';
  }

  @override
  String get requestMessageBody =>
      'Puedes añadir un mensaje corto, si quieres. Es opcional.';

  @override
  String get requestMessageHint => 'Escribe algo (opcional)';

  @override
  String incomingTitle(String name) {
    return '$name te ha enviado una solicitud de mood';
  }

  @override
  String incomingIgnoreNote(String name) {
    return 'Si ignoras, $name no se entera.';
  }

  @override
  String get acceptedTitle => 'Solicitud aceptada';

  @override
  String get blockSheetMute => 'Silenciar avisos';

  @override
  String get blockSheetReport => 'Reportar perfil';

  @override
  String blockSheetBlock(String name) {
    return 'Bloquear a $name';
  }

  @override
  String get blockSheetNotice =>
      'Si la bloqueas dejaréis de veros en Cerca y se borrará vuestra conversación. No se le avisa.';

  @override
  String get chatsTitle => 'Chats';

  @override
  String get chatsEmptyTitle => 'Cuando haya conversación,\naquí empieza.';

  @override
  String get chatsEmptyBody =>
      'Envía tu mood a alguien que esté cerca y espera a que lo acepte.';

  @override
  String get chatsEmptyCta => 'Descubrir gente';

  @override
  String chatPreviewMine(String message) {
    return 'Tú: $message';
  }

  @override
  String get chatNewBadge => 'NUEVO';

  @override
  String conversationOpened(String name) {
    return '$name ha aceptado tu mood. Ya podéis hablar.';
  }

  @override
  String conversationOpenedByMe(String name) {
    return 'Has aceptado el mood de $name. Ya podéis hablar.';
  }

  @override
  String conversationOpenedDirectMine(String name) {
    return 'Sigues a $name: podéis hablar sin solicitud.';
  }

  @override
  String conversationOpenedDirectTheirs(String name) {
    return '$name te sigue y te ha escrito.';
  }

  @override
  String get toastChatOpenError =>
      'No se pudo abrir la conversación. Inténtalo otra vez.';

  @override
  String conversationStatus(String mood) {
    return '$mood · En línea';
  }

  @override
  String get conversationInputHint => 'Envía un mensaje…';

  @override
  String get chatsSearchHint => 'Buscar en tus chats';

  @override
  String get chatsSearchEmptyTitle => 'Sin resultados';

  @override
  String get chatsSearchEmptyBody =>
      'No hay ninguna conversación que se llame así.';

  @override
  String get chatPreviewTemporalEmpty =>
      'Modo temporal · no queda nada guardado';

  @override
  String get chatPreviewTemporalMine => 'Tú: mensaje temporal';

  @override
  String get chatPreviewTemporal => 'Mensaje temporal';

  @override
  String get chatTemporalBadge => 'TEMPORAL';

  @override
  String get conversationHeaderTemporal =>
      'Modo temporal · desaparece al leerse';

  @override
  String get conversationInputHintTemporal => 'Mensaje temporal…';

  @override
  String get conversationHintToTemporal =>
      'Desliza hacia arriba para el modo temporal';

  @override
  String get conversationHintToFixed =>
      'Desliza hacia arriba para volver al modo fijo';

  @override
  String conversationOpenProfile(String name) {
    return 'Ver el perfil de $name';
  }

  @override
  String get conversationSendPhoto => 'Enviar una foto';

  @override
  String get conversationCallVoice => 'Llamada de voz';

  @override
  String get conversationCallVideo => 'Videollamada';

  @override
  String get conversationOpenCamera => 'Abrir la cámara';

  @override
  String get conversationOpenGallery => 'Elegir de la galería';

  @override
  String get conversationVoiceNote => 'Nota de voz';

  @override
  String get conversationStickers => 'Stickers';

  @override
  String get chatVoiceTapHint => 'Toca para grabar; la flecha envía';

  @override
  String get chatVoiceTapToSend => 'La flecha envía';

  @override
  String get chatVoiceCancel => 'Descartar la nota de voz';

  @override
  String get conversationSend => 'Enviar';

  @override
  String get chatVoiceSend => 'Enviar la nota de voz';

  @override
  String get chatVoiceSlideCancel => 'Desliza para cancelar';

  @override
  String get chatVoiceCancelRelease => 'Suelta para cancelar';

  @override
  String get chatVoiceCancelled => 'Nota de voz cancelada';

  @override
  String get chatVoiceTooShort => 'Demasiado corta: grábala un poco más';

  @override
  String get chatVoiceMaxReached =>
      'Dos minutos es el máximo: se envía lo grabado';

  @override
  String get chatVoiceNoPermission =>
      'moodi necesita permiso del micrófono para grabar';

  @override
  String get chatVoiceRecordError => 'No se pudo grabar la nota de voz';

  @override
  String get chatVoiceSendError => 'No se pudo enviar la nota de voz';

  @override
  String get chatVoicePlayError => 'No se pudo reproducir la nota de voz';

  @override
  String get chatVoicePlay => 'Reproducir la nota de voz';

  @override
  String get chatVoicePause => 'Pausar la nota de voz';

  @override
  String get chatStickersTitle => 'Elige un sticker';

  @override
  String get chatSharedPlay => 'Reproducir';

  @override
  String get chatSharedForward => 'Reenviar';

  @override
  String get callConnecting => 'Contactando…';

  @override
  String get callMinimize => 'Minimizar la llamada';

  @override
  String get callMore => 'Más opciones';

  @override
  String get callSwitchCamera => 'Cambiar de cámara';

  @override
  String get callToggleCamera => 'Cámara';

  @override
  String get callToggleMic => 'Micrófono';

  @override
  String get callToggleSpeaker => 'Altavoz';

  @override
  String get callHangup => 'Colgar';

  @override
  String get callPermissionDenied =>
      'No se pudo acceder a la cámara o al micrófono';

  @override
  String get toastChatModeTemporal => 'Modo temporal';

  @override
  String get toastChatModeFixed => 'Modo fijo';

  @override
  String get toastChatModeError => 'No se pudo cambiar el modo.';

  @override
  String get toastProfileOpenError => 'No se pudo abrir su perfil.';

  @override
  String get chatPhotoOnceTitle => 'Ver una vez';

  @override
  String get chatPhotoViewerTitle => 'Foto';

  @override
  String get chatPhotoTapToView => 'Toca para ver la foto';

  @override
  String get chatVideoTapToPlay => 'Toca para ver el vídeo';

  @override
  String get chatVideoNotYet => 'Por el chat todavía no se puede mandar vídeo';

  @override
  String get chatVideoViewerTitle => 'Vídeo';

  @override
  String get editorClose => 'Cerrar';

  @override
  String get editorText => 'Añadir texto';

  @override
  String get editorSticker => 'Añadir sticker';

  @override
  String get editorDraw => 'Dibujar';

  @override
  String get editorSave => 'Guardar en el dispositivo';

  @override
  String get editorUndo => 'Deshacer';

  @override
  String get editorSaved => 'Descargada';

  @override
  String get editorSavedApp => 'Guardada en la carpeta de moodi';

  @override
  String get editorSaveError => 'No se pudo guardar';

  @override
  String get editorAllowReplay => 'Permitir ver de nuevo';

  @override
  String get editorOnceOnly => 'Se ve una sola vez';

  @override
  String get editorStaysInChat => 'Se queda en el chat';

  @override
  String get editorSend => 'Enviar';

  @override
  String get editorTextTitle => 'Escribe algo';

  @override
  String get editorTextHint => 'Tu texto';

  @override
  String get editorTextAdd => 'Añadir';

  @override
  String get editorNoVideoTools =>
      'Sobre un vídeo todavía no se puede escribir ni dibujar';

  @override
  String get chatPhotoViewAgain => 'Ver de nuevo';

  @override
  String get chatPhotoOpenTitle => 'Abrir la foto';

  @override
  String chatPhotoOpenBody(String name) {
    return 'Solo se puede abrir una vez. Al cerrarla desaparece para los dos, y $name no la puede volver a enviar.';
  }

  @override
  String get chatPhotoOpenConfirm => 'Abrir una vez';

  @override
  String get chatPhotoOpenLater => 'Ahora no';

  @override
  String get chatPhotoOnceViewerNote => 'Al cerrar, esta foto desaparece.';

  @override
  String get chatPhotoOnceLabel => 'Foto de ver una vez';

  @override
  String chatPhotoOnceOpenedAt(String time) {
    return 'Abierta a las $time';
  }

  @override
  String get chatPhotoOnceOpenedGone => 'Abierta. Ya no está.';

  @override
  String get chatPhotoOnceExpired => 'Caducada sin abrir';

  @override
  String get chatPhotoOnceUnopened => 'Sin abrir';

  @override
  String get chatPhotoOnceTapToOpen => 'Se abre una vez y desaparece';

  @override
  String chatPhotoOnceSecondsLeft(int n) {
    return 'Quedan $n segundos';
  }

  @override
  String get filterNormal => 'Normal';

  @override
  String get filterByn => 'Blanco y negro';

  @override
  String get filterContraste => 'Alto contraste';

  @override
  String get filterVintage => 'Vintage';

  @override
  String get filterSepia => 'Sepia';

  @override
  String get filterCalido => 'Calido';

  @override
  String get filterFrio => 'Frio';

  @override
  String get filterSaturado => 'Saturado';

  @override
  String get filterVinieta => 'Vineta';

  @override
  String get filterOrejas => 'Orejas';

  @override
  String get filterCorazones => 'Corazones';

  @override
  String get filterGafas => 'Gafas de sol';

  @override
  String get filterFlores => 'Flores';

  @override
  String get filterCorona => 'Corona';

  @override
  String get filterComic => 'Comic';

  @override
  String get filterNeon => 'Neon';

  @override
  String get filterSueno => 'Sueno';

  @override
  String get filterAureola => 'Aureola';

  @override
  String get cameraNoMic =>
      'El vídeo sale sin sonido: no se pudo usar el micrófono.';

  @override
  String get filterSombrero => 'Chistera';

  @override
  String get filterAuriculares => 'Cascos';

  @override
  String get filterPerro => 'Perrito';

  @override
  String get filterGalleryTitle => 'Más filtros';

  @override
  String get filterGallerySubtitle =>
      'Enciende los que quieras ver en el carrusel.';

  @override
  String get filterGalleryServer => 'Se bajan del servidor (todavía no)';

  @override
  String get cameraFilterUnavailable =>
      'Este filtro no esta disponible aqui: se manda la foto sin efecto.';

  @override
  String get toastPhotoSendError => 'No se pudo enviar la foto.';

  @override
  String get toastPhotoOpenError => 'No se pudo abrir la foto.';

  @override
  String get cameraTitle => 'Nueva foto';

  @override
  String get cameraOpening => 'Abriendo la cámara…';

  @override
  String get cameraNoHttps => 'El navegador sólo da la cámara por HTTPS.';

  @override
  String get cameraUnavailable => 'Aquí no hay cámara disponible.';

  @override
  String get cameraBlocked =>
      'El navegador tiene bloqueada la cámara. Permítela en el candado de la barra de direcciones.';

  @override
  String get cameraBusy =>
      'La cámara no arranca: puede que la esté usando otro programa o que el sistema la tenga bloqueada.';

  @override
  String get cameraNoFlash => 'Esta cámara no tiene flash.';

  @override
  String get cameraNow => 'Ahora';

  @override
  String get cameraGallery => 'Galería';

  @override
  String get publishQuestion => '¿Con qué mood?';

  @override
  String get shareTitle => 'Compartir';

  @override
  String get sharePublishedTitle => 'Publicada';

  @override
  String get shareCardFindMe => '¡Encuéntrame en moodi!';

  @override
  String get shareCard24h => '24 h';

  @override
  String get shareDownloaded => 'Imagen descargada: súbela tú a tu historia';

  @override
  String shareNoApp(String app) {
    return 'No tienes $app en este móvil';
  }

  @override
  String get shareSomeApp => 'esa app';

  @override
  String get shareError => 'No se pudo compartir la tarjeta.';

  @override
  String get profileTitle => 'Mi perfil';

  @override
  String get profileChooseMood => 'Elige tu mood';

  @override
  String get editProfileTitle => 'Editar perfil';

  @override
  String get fieldName => 'Nombre';

  @override
  String get fieldBio => 'Descripción';

  @override
  String get fieldAge => 'Edad';

  @override
  String editProfileAgeValue(int age, String date) {
    return '$age años · $date';
  }

  @override
  String get toastProfileUpdated => 'Perfil actualizado';

  @override
  String get photoSourceCamera => 'Hacer una foto';

  @override
  String get photoSourceGallery => 'Elegir de la galería';

  @override
  String get sectionHighlights => 'Historias destacadas';

  @override
  String get sectionPhotosToday => 'Tus fotos de hoy';

  @override
  String get photosTodayNote => 'Duran 24 h';

  @override
  String get storyNew => 'Nueva';

  @override
  String get storyHighlighted => 'Destacada';

  @override
  String get gridUpload => 'Subir';

  @override
  String timeLeftMinutes(int minutes) {
    return '$minutes min';
  }

  @override
  String timeLeftHours(int hours) {
    return '$hours h';
  }

  @override
  String viewerStoryLive(String left) {
    return 'Historia · $left';
  }

  @override
  String get viewerStoryHighlighted => 'Historia destacada';

  @override
  String get viewerProfilePhoto => 'Foto de perfil';

  @override
  String get viewerLoadError => 'No se pudo cargar la foto';

  @override
  String get storyUnhighlight => 'Quitar de destacadas';

  @override
  String get storyHighlight => 'Destacar en mi perfil';

  @override
  String get toastStoryWillExpire => 'Al caducar se irá a tu archivo';

  @override
  String get toastStoryKept => 'Se quedará en tu perfil como destacada';

  @override
  String get storyMenuTitle => 'Historia';

  @override
  String get storyUnhighlightExpiredHint =>
      'Ya caducó: se borrará para siempre';

  @override
  String get highlightEmptyHint =>
      'Este destacado se ha quedado sin historias.';

  @override
  String get highlightEditTitle => 'Editar destacado';

  @override
  String get highlightEditScreenTitle => 'Editar';

  @override
  String get highlightTabSelected => 'Seleccionado';

  @override
  String get highlightTabStories => 'Historias';

  @override
  String get highlightNameHint => 'Nombre del destacado';

  @override
  String get highlightChooseLabel => 'Elige las historias';

  @override
  String get highlightNoStories =>
      'Todavía no tienes historias destacadas para agrupar.';

  @override
  String get highlightDelete =>
      'Eliminar el destacado (las historias se quedan)';

  @override
  String get highlightArchive => 'Archivar el destacado (se quita del perfil)';

  @override
  String get highlightSendTo => 'Enviar a...';

  @override
  String get highlightSendToEmpty =>
      'Todavía no tienes ningún chat ni grupo abierto';

  @override
  String highlightSendMessage(String nombre) {
    return 'Mira mi destacado \"$nombre\" en mi perfil';
  }

  @override
  String get highlightEditCover => 'Editar portada';

  @override
  String get highlightDoneButton => 'Listo';

  @override
  String get toastHighlightArchived => 'Destacado archivado';

  @override
  String get toastHighlightSent => 'Enviado';

  @override
  String get toastLinkCopied => 'Enlace copiado';

  @override
  String get highlightAddTitle => 'Añadir a un destacado';

  @override
  String get highlightNewOne => 'Crear destacado nuevo';

  @override
  String get highlightNewTitle => 'Nuevo destacado';

  @override
  String get toastHighlightSaved => 'Destacado guardado.';

  @override
  String get toastHighlightDeleted => 'Destacado borrado';

  @override
  String get toastHighlightError => 'No se pudo guardar el destacado.';

  @override
  String get toastHighlightAlready => 'Esa historia ya está en ese destacado.';

  @override
  String get musicAskTitle => '¿Le pones música?';

  @override
  String get musicAskBody =>
      'Música libre de derechos, de la biblioteca de Pixabay. Es opcional.';

  @override
  String get musicAskYes => 'Buscar canción';

  @override
  String get musicAskNo => 'Publicar sin música';

  @override
  String get musicPickerTitle => 'Música para tu historia';

  @override
  String get musicSearchHint => 'Busca una canción';

  @override
  String get musicSearchEmpty => 'Sin resultados. Prueba con otra palabra.';

  @override
  String get musicSearchError => 'No se pudo buscar música ahora mismo.';

  @override
  String get musicNotConfigured =>
      'La música todavía no está disponible: falta configurar la clave de Pixabay.';

  @override
  String get musicTrimStart => 'Empieza en';

  @override
  String get musicTrimLength => 'Dura';

  @override
  String get musicPlayPreview => 'Escuchar el fragmento';

  @override
  String get musicStopPreview => 'Parar';

  @override
  String get musicPreviewError => 'No se pudo reproducir esa canción.';

  @override
  String get musicAttach => 'Añadir a la historia';

  @override
  String get musicChangeSong => 'Cambiar de canción';

  @override
  String get storyRemoveForeverTitle => '¿Quitarla de destacadas?';

  @override
  String get storyRemoveForeverBody =>
      'Esta historia ya caducó: lo único que la mantiene en tu perfil es estar destacada. Si la quitas, se borra para siempre y no se puede recuperar.';

  @override
  String get storyRemoveForeverConfirm => 'Quitar y borrar';

  @override
  String get toastStoryRemovedForever => 'Historia borrada para siempre';

  @override
  String get toastStoryHighlightError => 'No se pudo cambiar. Reintenta.';

  @override
  String get makeMainPhoto => 'Hacer foto principal';

  @override
  String get toastMainPhoto => 'Ya es tu foto principal';

  @override
  String get toastPhotoDeleted => 'Foto eliminada';

  @override
  String get toastPhotoDeleteError => 'No se pudo eliminar.';

  @override
  String get toastUploadingPhoto => 'Subiendo la foto…';

  @override
  String get toastStoryPublished =>
      'Historia publicada · a las 24 h pasa al archivo';

  @override
  String get toastPhotoAdded => 'Foto añadida';

  @override
  String get toastPhotoUploadError => 'No se pudo subir la foto.';

  @override
  String get toastCameraOpenError => 'No se pudo abrir la cámara.';

  @override
  String get toastPhotoTakeError => 'No se pudo hacer la foto.';

  @override
  String get toastGalleryError => 'No se pudo abrir la galería.';

  @override
  String get toastPublishError => 'No se pudo publicar la foto.';

  @override
  String get photoErrorSignIn => 'Necesitas iniciar sesión.';

  @override
  String get photoErrorType => 'Ese fichero no es una foto (JPG, PNG o WebP).';

  @override
  String get photoErrorSize => 'La foto pesa demasiado (máximo 8 MB).';

  @override
  String get photoErrorOneTimeSize =>
      'La foto pesa demasiado para enviarla de ver una vez.';

  @override
  String get photoErrorPermission => 'No tienes permiso para subir esa foto.';

  @override
  String get storyMine => 'Tu historia';

  @override
  String storyMineLeft(String left) {
    return 'Tu historia · $left';
  }

  @override
  String get storyViewersHint => 'Visto por';

  @override
  String get storyViewersTitle => 'Visto por';

  @override
  String get storyViewersEmpty => 'Todavía no la ha visto nadie.';

  @override
  String get storyLikesTitle => 'Me gusta';

  @override
  String get storyLikesEmpty => 'Todavía no le ha dado me gusta nadie.';

  @override
  String get storyStatsError => 'No se ha podido cargar. Inténtalo más tarde.';

  @override
  String get storyStatsNoAnswer =>
      'No ha llegado la lista. Comprueba la conexión.';

  @override
  String get storyLikeGive => 'Me gusta esta historia';

  @override
  String get storyLikeRemove => 'Quitar el me gusta de esta historia';

  @override
  String get storyStatsSettings => 'Ajustes de la historia';

  @override
  String get storyStatsForward => 'Reenviar';

  @override
  String get storyStatsSoon => 'Disponible próximamente';

  @override
  String get storyStatsDeleteTitle => '¿Borrar esta historia?';

  @override
  String get storyStatsDeleteBody =>
      'Se borra para siempre: desaparece de tu perfil y de quien todavía no la haya visto.';

  @override
  String get storyExpired => 'caducada';

  @override
  String storyLeftMinutes(int minutes) {
    return 'quedan $minutes min';
  }

  @override
  String storyLeftHours(int hours) {
    return 'quedan $hours h';
  }

  @override
  String storyReplyHint(String name) {
    return 'Responder a $name…';
  }

  @override
  String get storyReplyNeedsMood =>
      'Para escribirle, primero tenéis que conectar.';

  @override
  String get storyMenuReport => 'Denunciar esta historia';

  @override
  String get storyMenuProfileOptions => 'Más opciones del perfil';

  @override
  String storyOpenProfile(String name) {
    return 'Ver el perfil de $name';
  }

  @override
  String get storyA11yMenu => 'Más opciones de la historia';

  @override
  String get storyA11yClose => 'Cerrar la historia';

  @override
  String get toastReplySent => 'Respuesta enviada';

  @override
  String get toastReplyError => 'No se pudo enviar la respuesta.';

  @override
  String get agoNow => 'ahora mismo';

  @override
  String agoMinutes(int minutes) {
    return 'hace $minutes min';
  }

  @override
  String agoHours(int hours) {
    return 'hace $hours h';
  }

  @override
  String get heartsTitle => 'Corazones';

  @override
  String get heartsToday => 'corazones hoy';

  @override
  String get heartsTotal => 'totales';

  @override
  String get heartsEmptyTitle => 'Aún no tienes corazones';

  @override
  String get heartsEmptyBody =>
      'Aparecen cuando alguien te lo envía, con su nombre.';

  @override
  String get heartsAnonRow => 'Un corazón de antes, sin nombre';

  @override
  String heartsCountRow(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count corazones',
      one: '1 corazón',
    );
    return '$_temp0';
  }

  @override
  String heartsMoreRow(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count corazones más',
      one: '1 corazón más',
    );
    return '$_temp0';
  }

  @override
  String heartsNightSummary(String day) {
    return '$day por la noche';
  }

  @override
  String heartsBetween(String from, String to) {
    return 'entre las $from y las $to';
  }

  @override
  String heartsDayHeading(String day, int dayNumber, String month) {
    return '$day $dayNumber de $month';
  }

  @override
  String get toastHeartSent => '¡Corazón enviado!';

  @override
  String get toastHeartSentPlain => 'Corazón enviado';

  @override
  String get toastHeartRemoved => 'Corazón retirado';

  @override
  String get toastHeartError => 'No se pudo actualizar el corazón.';

  @override
  String get settingsTitle => 'Ajustes';

  @override
  String get settingsSectionAccount => 'Cuenta';

  @override
  String get settingsSectionPrivacy => 'Privacidad';

  @override
  String get settingsSectionAbout => 'Sobre moodi';

  @override
  String get settingsNotifications => 'Notificaciones';

  @override
  String get settingsBlockedUsers => 'Usuarios bloqueados';

  @override
  String get settingsHideProfile => 'Ocultar mi perfil';

  @override
  String get settingsHideProfileSubtitle =>
      'Nadie te ve en Cerca y tú tampoco ves a nadie.';

  @override
  String get settingsShareLocation => 'Compartir ubicación';

  @override
  String get settingsShareLocationSubtitle =>
      'Imprescindible para que Cerca funcione. Siempre activo.';

  @override
  String get settingsBluetooth => 'Detectar por Bluetooth';

  @override
  String get settingsBluetoothSubtitle =>
      'Dentro de un local el GPS falla. El Bluetooth ve quién está contigo de verdad. Siempre activo.';

  @override
  String get settingsLanguage => 'Idioma';

  @override
  String get settingsLanguageSystem => 'El del teléfono';

  @override
  String get settingsHelp => 'Ayuda y contacto';

  @override
  String get settingsSignOut => 'Cerrar sesión';

  @override
  String get settingsDeleteAccount => 'Eliminar cuenta';

  @override
  String settingsVersion(String version) {
    return 'moodi $version';
  }

  @override
  String get notifPrefsWhen => 'Avisarme cuando';

  @override
  String get notifPrefsIncoming => 'Alguien me envía una solicitud de mood';

  @override
  String get notifPrefsAccepted => 'Aceptan mi solicitud de mood';

  @override
  String get notifPrefsMessage => 'Recibo un mensaje';

  @override
  String get notifPrefsExpiring => 'Mi mood está a punto de caducar';

  @override
  String get notifPrefsHow => 'Cómo';

  @override
  String get notifPrefsSound => 'Sonido';

  @override
  String get notifPrefsVibration => 'Vibración';

  @override
  String get notifPrefsSchedule => 'Horario';

  @override
  String get notifPrefsDndDay => 'No molestar de día';

  @override
  String get notifPrefsDndDaySubtitle =>
      'Sin avisos entre las 09:00 y las 19:00.';

  @override
  String get blockedNotice =>
      'No os veis en Cerca ni podéis escribiros. No saben que los has bloqueado.';

  @override
  String get blockedEmptyTitle => 'No has bloqueado a nadie';

  @override
  String get blockedEmptyBody => 'Aquí aparecerá quien bloquees.';

  @override
  String get blockedUnblock => 'Desbloquear';

  @override
  String get deleteConfirmWord => 'ELIMINAR';

  @override
  String get deleteTitle => '¿Seguro que quieres eliminar tu cuenta?';

  @override
  String get deleteSubtitle => 'Esto no se puede deshacer.';

  @override
  String get deleteBulletProfile => 'Se borran tu perfil, tu foto y tus moods.';

  @override
  String get deleteBulletChats => 'Se eliminan todas tus conversaciones.';

  @override
  String get deleteBulletFindable =>
      'Nadie podrá volver a encontrarte con este perfil.';

  @override
  String deletePrompt(String word) {
    return 'Escribe $word para confirmar';
  }

  @override
  String get deleteInputHint => 'Escríbelo aquí';

  @override
  String get deleteReady => 'Listo. El botón de abajo ya está activo.';

  @override
  String get deleteNotReady => 'El botón se activa al escribir la palabra.';

  @override
  String get deleteButton => 'Eliminar mi cuenta';

  @override
  String get legalTermsTitle => 'Términos y condiciones';

  @override
  String get legalPrivacyTitle => 'Política de privacidad';

  @override
  String legalLastUpdated(String date) {
    return 'Última actualización: $date';
  }

  @override
  String get toastMoodUpdated => 'Mood actualizado';

  @override
  String get toastMoodCleared => 'Mood desactivado';

  @override
  String get toastMoodSaveError => 'No se pudo guardar el mood.';

  @override
  String get toastEstadoUpdated => 'Mood actualizado';

  @override
  String get toastEstadoSaveError => 'No se pudo guardar el mood.';

  @override
  String get toastEstadoRemoveError => 'No se pudo quitar el mood.';

  @override
  String get toastRequestSent => 'Solicitud de mood enviada';

  @override
  String get toastRequestError => 'No se pudo enviar la solicitud.';

  @override
  String get toastRequestWithdrawn => 'Solicitud retirada';

  @override
  String get toastRequestWithdrawError => 'No se pudo retirar. Reintenta.';

  @override
  String get toastMessageSendError => 'No se pudo enviar. Reintenta.';

  @override
  String get toastMuted => 'Avisos silenciados';

  @override
  String get toastReportThanks => 'Gracias. Lo revisaremos.';

  @override
  String get toastReportError => 'No se pudo reportar. Reintenta.';

  @override
  String toastBlocked(String name) {
    return 'Has bloqueado a $name';
  }

  @override
  String get toastBlockError => 'No se pudo bloquear. Reintenta.';

  @override
  String get toastUnblockError => 'No se pudo desbloquear.';

  @override
  String get toastDeleteError => 'No se pudo eliminar. Reintenta.';

  @override
  String get toastHelp => 'Escríbenos desde la web';

  @override
  String get homeFeaturedMoods => 'Moods destacados';

  @override
  String get homeFeaturedLive => 'Lo que se lleva cerca de ti';

  @override
  String get homeFeaturedFallback => 'Para empezar';

  @override
  String homeFeaturedCount(int count) {
    return '$count ahora';
  }

  @override
  String get homeStoriesNear => 'Historias cerca de ti';

  @override
  String get homeStoriesEmpty =>
      'Nadie de aquí cerca ha publicado nada todavía.';

  @override
  String get homeStoriesA11yAdd => 'Publicar una historia';

  @override
  String storyOnceA11y(String name) {
    return 'Historia de ver una vez de $name';
  }

  @override
  String get storyOnceSeen => 'Vista';

  @override
  String get storyOnceOpenTitle => 'Se ve una vez';

  @override
  String storyOnceOpenBody(String name) {
    return 'Es la historia de $name y sólo se ve una vez: al abrirla, se gasta.';
  }

  @override
  String get storyOnceOpenConfirm => 'Verla ahora';

  @override
  String get storyOnceAlreadySeen => 'Esa historia ya la has visto';

  @override
  String get storyOnceOpenError => 'No se pudo abrir. Puede que ya no esté.';

  @override
  String get storyPublishTitle => 'Publicar historia';

  @override
  String get storyPublishNormal => 'Historia normal';

  @override
  String get storyPublishNormalBody =>
      'Dura 24 h y se puede ver las veces que quieran.';

  @override
  String get storyPublishOnce => 'De ver una vez';

  @override
  String get storyPublishOnceBody =>
      'Cada persona la abre una vez y desaparece.';

  @override
  String get toastStoryOncePublished => 'Historia de ver una vez publicada';

  @override
  String get createMoodTitle => 'Crea tu mood';

  @override
  String get createMoodBody =>
      'Hazte tu bola a medida y ponle tu frase. Lo verá quien te tenga cerca, tal y como lo escribas.';

  @override
  String get createMoodPreview => 'Así se verá';

  @override
  String get createMoodEmojiLabel => 'Emoji';

  @override
  String get createMoodEmojiHint =>
      'Toca uno de abajo o escribe el tuyo con el teclado.';

  @override
  String get createMoodEmojiError => 'Tiene que ser un emoji, y sólo uno.';

  @override
  String get createMoodTextLabel => 'Tu mood';

  @override
  String get createMoodTextHint => 'Cómo estás hoy';

  @override
  String createMoodTextCount(int count) {
    return 'Quedan $count caracteres';
  }

  @override
  String get createMoodFamilyLabel => 'De qué mood cuelga';

  @override
  String get createMoodFamilyHelp =>
      'Un mood inventado no tiene color propio: hereda el del mood que elijas, y es el que decide quién te encuentra al filtrar.';

  @override
  String get createMoodSave => 'Usar este mood';

  @override
  String get createMoodNeedsText => 'Escribe tu frase para poder usarlo.';

  @override
  String estadosCreateOwn(String texto) {
    return 'Crear «$texto»';
  }

  @override
  String get toastMoodPropioSet => 'Tu mood ya está puesto';

  @override
  String get toastMoodPropioError => 'No se pudo guardar tu mood. Reintenta.';

  @override
  String moodPeopleCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count personas con este mood',
      one: '1 persona con este mood',
    );
    return '$_temp0';
  }

  @override
  String get moodShortConocerGente => 'Conocer';

  @override
  String get homeFeaturedUsed => 'los más usados';

  @override
  String get homeZoneMoods => 'Moods de la zona';

  @override
  String get archiveTitle => 'Archivo de historias';

  @override
  String get archiveTabArchive => 'Archivo';

  @override
  String get archiveTabLikes => 'Me gusta';

  @override
  String get archiveTabCalendar => 'Calendario';

  @override
  String get archiveTabLocation => 'Ubicación';

  @override
  String get archiveEmpty => 'Aquí aparecerán tus historias cuando caduquen.';

  @override
  String get archiveEmptyNote =>
      'No hace falta marcar nada: al caducar, todas tus historias se guardan aquí.';

  @override
  String get archiveLikesEmpty =>
      'Todavía no guardamos los «me gusta» de tus historias.';

  @override
  String get archiveLikesEmptyNote =>
      'En cuanto empecemos a contarlos, verás aquí tus historias con más me gusta.';

  @override
  String get archiveLikesNone =>
      'Ninguna de tus historias pasadas tiene «me gusta» todavía.';

  @override
  String get archiveLocationEmpty =>
      'Todavía no guardamos la ubicación de tus historias.';

  @override
  String get archiveLocationNote =>
      'Al publicar una historia solo se guarda la foto, la fecha y el mood: nunca dónde estabas.';

  @override
  String get archivePrivacy =>
      'Solo tú puedes ver tu archivo. Tus historias caducadas se guardan aquí de forma privada.';

  @override
  String archiveMonthYear(String month, int year) {
    return '$month de $year';
  }

  @override
  String archiveDateShort(String day, String month, String year) {
    return '$day/$month/$year';
  }

  @override
  String archiveDayShort(String weekday, String day) {
    return '$weekday $day';
  }

  @override
  String get emojiTabFace => 'Cara';

  @override
  String get emojiTabSkin => 'Color';

  @override
  String get emojiTabEyes => 'Ojos';

  @override
  String get emojiTabMouth => 'Boca';

  @override
  String get emojiTabBackground => 'Fondo';

  @override
  String get emojiTabExtras => 'Añadidos';

  @override
  String get emoji3dTabCaras => 'Caras';

  @override
  String get emoji3dTabCorazones => 'Corazones';

  @override
  String get emoji3dTabGestos => 'Gestos';

  @override
  String get emoji3dTabAnimales => 'Animales';

  @override
  String get emoji3dTabComida => 'Comida';

  @override
  String get emoji3dTabFiesta => 'Fiesta';

  @override
  String get emoji3dTabCosas => 'Cosas';

  @override
  String get emoji3dTabBola => 'Bola';

  @override
  String get emojiRandom => 'Sorpréndeme';

  @override
  String emojiExtrasHint(int count) {
    return 'Hasta $count a la vez.';
  }

  @override
  String get misMoodsTitle => 'Mis moods';

  @override
  String misMoodsCount(int count, int max) {
    return '$count de $max';
  }

  @override
  String get misMoodsSaveHint =>
      'Se guardará en Mis moods para volver a ponértelo otro día.';

  @override
  String misMoodsFull(int count) {
    return 'Ya tienes $count moods guardados: borra alguno para guardar este.';
  }

  @override
  String get misMoodsDelete => 'Borrar';

  @override
  String get misMoodsDeleteTitle => '¿Borrar este mood?';

  @override
  String misMoodsDeleteBody(String texto) {
    return '«$texto» desaparecerá de Mis moods. El que lleves puesto ahora no cambia.';
  }

  @override
  String get toastMiMoodDeleted => 'Mood borrado';

  @override
  String get toastMiMoodError => 'No se pudo guardar en Mis moods. Reintenta.';

  @override
  String get commonBack => 'Volver';

  @override
  String get commonAdd => 'Añadir';

  @override
  String get storyEditorText => 'Texto';

  @override
  String get storyEditorSticker => 'Stickers';

  @override
  String get storyEditorMusic => 'Música';

  @override
  String get storyEditorDraw => 'Dibujar';

  @override
  String get storyEditorVeil => 'Velo';

  @override
  String get storyEditorDone => 'Listo';

  @override
  String get storyEditorCaption => 'Añade una descripción...';

  @override
  String get storyEditorSend => 'Compartir';

  @override
  String get storyEditorAudience => 'Tu historia';

  @override
  String get storyEditorFlattenError =>
      'No se pudieron pegar los adornos: se publica la foto tal cual.';

  @override
  String get storyLocationHint => '¿Dónde estás?';

  @override
  String get storyTextHint => 'Escribe algo';

  @override
  String get storyTextSize => 'Tamaño de letra';

  @override
  String get storyTextColor => 'Color';

  @override
  String get storyTextAlign => 'Alineación';

  @override
  String get storyTextHighlight => 'Resaltado';

  @override
  String get storyTextEffects => 'Efectos';

  @override
  String get storyTextEffectNone => 'Normal';

  @override
  String get storyTextEffectShadow => 'Sombra';

  @override
  String get storyTextEffectNeon => 'Neón';

  @override
  String get storyTextEffectOutline => 'Contorno';

  @override
  String get storyTextMention => 'Mencionar';

  @override
  String get storyTextLocation => 'Ubicación';

  @override
  String get musicTabForYou => 'Para ti';

  @override
  String get musicTabTrending => 'Del momento';

  @override
  String get musicTabSaved => 'Guardadas';

  @override
  String get musicTabMoodi => 'De moodi';

  @override
  String get musicSave => 'Guardar canción';

  @override
  String get musicUnsave => 'Quitar de guardadas';

  @override
  String get musicSavedEmpty =>
      'Aún no has guardado ninguna canción. Toca el marcador de una para guardarla.';

  @override
  String get musicStickerNone => 'Sin sticker';

  @override
  String get musicStickerNoneHint => 'Suena, pero no se ve';

  @override
  String get musicStickerVinyl => 'Vinilo';

  @override
  String get musicStickerCover => 'Portada';

  @override
  String get musicStickerCard => 'Tarjeta';

  @override
  String get musicStickerLyrics => 'Solo música';

  @override
  String get musicNone => 'Sin música';

  @override
  String get musicRestore => 'Poner música';

  @override
  String musicFragmentSeconds(int n) {
    return '$n segundos';
  }

  @override
  String musicTrimHint(int desde, int hasta) {
    return 'Del segundo $desde al $hasta';
  }

  @override
  String get musicCatalogOffline =>
      'El catálogo no responde: estas son las canciones de moodi.';

  @override
  String get musicCatalogCached =>
      'Sin conexión con el catálogo: se enseña lo último que se buscó.';

  @override
  String get highlightsEmpty =>
      'Aquí se quedan las historias que destaques: siguen en tu perfil aunque caduquen.';

  @override
  String get highlightNewScreenTitle => 'Añadir al contenido';

  @override
  String get highlightNextButton => 'Siguiente';

  @override
  String get highlightNoPastStories =>
      'Todavía no has publicado ninguna historia.';

  @override
  String get highlightPublishStory => 'Publicar una historia';

  @override
  String get profileFollow => 'Seguir';

  @override
  String get profileUnfollow => 'Dejar de seguir';

  @override
  String get profileFollowRequested => 'Solicitado';

  @override
  String get profilePrivateLocked =>
      'Perfil privado. Sigue a esta persona para ver lo que publica.';

  @override
  String get settingsPrivateProfile => 'Perfil privado';

  @override
  String get settingsPrivateProfileSubtitle =>
      'Solo quien te siga verá tus historias, tus destacados y tus fotos. Tu nombre, tu foto y tu mood se siguen viendo, y sigues apareciendo en Cerca.';

  @override
  String get settingsFollowRequests => 'Solicitudes para seguirte';

  @override
  String get followRequestsTitle => 'Solicitudes para seguirte';

  @override
  String get followRequestsEmpty => 'No hay ninguna solicitud pendiente.';

  @override
  String get followRequestAccept => 'Aceptar';

  @override
  String get followRequestReject => 'Rechazar';

  @override
  String get toastFollowRequestSent =>
      'Solicitud enviada. Te avisaremos cuando conteste.';

  @override
  String get toastFollowError => 'No se ha podido hacer. Inténtalo otra vez.';

  @override
  String get settingsChatFollowersOnly => 'Solo me escribe quien me sigue';

  @override
  String get settingsChatFollowersOnlySubtitle =>
      'Quien te siga podrá escribirte directamente, lo tengas puesto o no. Con esto puesto, los demás no podrán ni mandarte una solicitud de mood; la excepción son las personas a las que sigues tú, porque seguir a alguien ya es decir que te interesa.';

  @override
  String get profileChatClosed =>
      'Esta persona solo recibe mensajes de quien la sigue. Síguela y podrás escribirle directamente.';

  @override
  String get personDirectNotice =>
      'La sigues, así que puedes escribirle directamente.';

  @override
  String get coverPhotoTitle => 'Foto de la portada';

  @override
  String get coverAddOnTop => 'Añadir encima';

  @override
  String get coverAddButton => 'Añadir';

  @override
  String get coverHint =>
      'Arrastra para mover y acerca o gira con la rueda o los botones. Lo de dentro del recuadro es lo que se verá.';

  @override
  String get coverLayerBackground => 'Fondo';

  @override
  String coverLayerOnTop(int n) {
    return 'Encima $n';
  }

  @override
  String get coverRotate => 'Girar';

  @override
  String get coverCenter => 'Centrar';

  @override
  String get coverChange => 'Cambiar';

  @override
  String get coverRemove => 'Quitar';

  @override
  String get chatPreviewPhoto => 'Foto';

  @override
  String conversationModeTemporalNotice(String name) {
    return '$name ha activado el modo temporal. Lo que escribáis desaparece en cuanto la otra persona lo lee.';
  }

  @override
  String conversationModeFixedNotice(String name) {
    return '$name ha vuelto al modo fijo. Los mensajes nuevos se quedan en la conversación.';
  }

  @override
  String get notifSomeone => 'Alguien';

  @override
  String notifChatOpened(String name) {
    return '$name ha abierto una conversación contigo';
  }

  @override
  String notifMoodRequest(String name) {
    return '$name te ha enviado una solicitud de mood';
  }

  @override
  String notifMoodAccepted(String name) {
    return '$name ha aceptado tu solicitud de mood';
  }

  @override
  String notifMoodAcceptedByMe(String name) {
    return 'Has aceptado la solicitud de mood de $name';
  }

  @override
  String notifMessageOnce(String name) {
    return '$name te ha enviado una foto de ver una vez';
  }

  @override
  String notifMessageTemporal(String name) {
    return '$name te ha enviado un mensaje temporal';
  }

  @override
  String notifMessageVoice(String name) {
    return '$name te ha enviado una nota de voz';
  }

  @override
  String notifMessagePhoto(String name) {
    return '$name te ha enviado una foto';
  }

  @override
  String notifMessageText(String name, String text) {
    return '$name: $text';
  }

  @override
  String notifMoodExpired(String mood) {
    return 'Tu mood $mood ha caducado';
  }

  @override
  String get profileFollowers => 'Seguidores';

  @override
  String get profileFollowing => 'Seguidos';

  @override
  String get profileLikes => 'Me gusta';

  @override
  String get followsTitle => 'Seguidores y seguidos';

  @override
  String get followsSearchHint => 'Buscar por nombre';

  @override
  String get followsFollowersEmpty => 'Todavía no te sigue nadie.';

  @override
  String get followsFollowingEmpty => 'Todavía no sigues a nadie.';

  @override
  String get followsNoResults => 'Nadie con ese nombre.';

  @override
  String get followsNotFollowingBack => 'No le sigues';

  @override
  String get followsOnlyNotFollowingBack => 'Solo los que no sigues';

  @override
  String get discoverTitle => 'Descubre personas';

  @override
  String get discoverRequestsSection => 'Solicitudes de seguimiento';

  @override
  String get discoverSeeAll => 'Ver todo';

  @override
  String get discoverConfirm => 'Confirmar';

  @override
  String get discoverDelete => 'Eliminar';

  @override
  String get discoverNoRequests => 'No tienes ninguna solicitud pendiente.';

  @override
  String get discoverSuggestionsSection => 'Sugerencias para ti';

  @override
  String get discoverNoSuggestions =>
      'Todavía no hay a quién sugerirte. Sal con tu mood puesto y vuelve por aquí.';

  @override
  String get discoverDismiss => 'Descartar';

  @override
  String get discoverReasonFollowsYou => 'Te sigue';

  @override
  String get discoverReasonHeart => 'Le diste un corazón';

  @override
  String get discoverReasonSameMoodNearby => 'Cerca de ti y con tu mismo mood';

  @override
  String get discoverReasonNearby => 'Has coincidido cerca';

  @override
  String get discoverNearbyNow => 'Cerca de ti ahora';

  @override
  String get discoverSameMoodNow => 'Con tu mismo mood';

  @override
  String discoverRequestedAgo(String cuando) {
    return 'te lo pidió $cuando';
  }

  @override
  String get discoverFollowRequestError =>
      'No se ha podido, inténtalo otra vez.';

  @override
  String get discoverDismissError => 'No se ha podido descartar.';

  @override
  String agoDays(int days) {
    return 'hace $days d';
  }

  @override
  String agoWeeks(int weeks) {
    return 'hace $weeks sem';
  }

  @override
  String get notificationsLast7Days => 'Últimos 7 días';

  @override
  String get notificationsLast30Days => 'Últimos 30 días';

  @override
  String get notificationsOlder => 'Más antiguos';

  @override
  String notificationsFollowRequestsSummary(String name, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$name y $count personas más',
      one: '$name y 1 persona más',
      zero: '$name',
    );
    return '$_temp0';
  }

  @override
  String notificationsFollowRequestsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count personas quieren seguirte',
      one: '1 persona quiere seguirte',
    );
    return '$_temp0';
  }

  @override
  String get settingsAgeRange => 'A qué edades sales';

  @override
  String get settingsAgeRangeHelp =>
      'Sólo te verá en Cerca quien tenga una edad dentro de esta franja. No cambia a quién ves tú.';

  @override
  String get settingsAgeRangeAll => 'Sin filtrar: te ve todo el mundo';

  @override
  String settingsAgeRangeSpan(int from, int to) {
    return 'Desde $from hasta $to';
  }

  @override
  String settingsAgeRangeSpanUp(int from, int to) {
    return 'Desde $from hasta $to y más';
  }

  @override
  String settingsAgeRangeShortUp(int from, int to) {
    return '$from – $to y más';
  }

  @override
  String get settingsAgeRangeMinNote =>
      'Menos de 18 no: quienes tienen de 14 a 17 años están en un espacio aparte y no se cruzan con los adultos.';

  @override
  String get settingsAgeRangeMinorFixed =>
      'Como tienes menos de 18, estás en el espacio de 14 a 17 años: sólo te ve gente de esa edad y sólo ves a gente de esa edad. No se puede cambiar. Al cumplir 18 pasarás al de los adultos.';

  @override
  String get moodSoloAdultos =>
      'En el espacio de 14 a 17 años no se pueden poner moods de fiesta ni textos que hablen de alcohol.';

  @override
  String get profileUnder14 =>
      'Para usar moodi tienes que tener al menos 14 años.';

  @override
  String get profileMinorNotice =>
      'Como tienes menos de 18, entrarás en el espacio de 14 a 17 años, separado del de los adultos, y con el perfil privado de serie. Te recomendamos hablarlo con tu madre, padre o tutor.';

  @override
  String get toastSaved => 'Guardado.';

  @override
  String get toastSaveError => 'No se ha podido guardar.';

  @override
  String homeMoodActiveUntil(String time) {
    return 'activo hasta las $time';
  }

  @override
  String get homeChangeMood => 'Cambiar mood';

  @override
  String get chooseMoodTitle => 'Elige tu mood';

  @override
  String chooseMoodSubtitle(int count) {
    return '$count moods · o crea el tuyo';
  }

  @override
  String get chooseMoodCreateTitle => 'Crear tu mood';

  @override
  String get chooseMoodCreateBody => 'Ponle nombre, emoji y color';

  @override
  String chooseMoodPeopleNearby(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count personas cerca',
      one: '1 persona cerca',
      zero: 'Nadie cerca todavía',
    );
    return '$_temp0';
  }

  @override
  String chooseMoodSave(String name) {
    return 'Guardar «$name»';
  }

  @override
  String get chooseMoodResults => 'Resultados';

  @override
  String get chooseMoodNoResults => 'Nada con ese nombre. Puedes crearlo tú.';

  @override
  String notificationsMessageCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count mensajes',
      one: '1 mensaje',
    );
    return '$_temp0';
  }

  @override
  String get homeSearchPeople => 'Buscar personas';

  @override
  String get searchPeopleScope => 'Entre la gente que tienes cerca ahora';

  @override
  String get searchPeopleEmpty => 'Nadie con ese nombre por aquí.';

  @override
  String get searchPeopleHint => 'Escribe un nombre para buscar.';

  @override
  String notificationsGroupCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count avisos',
      one: '1 aviso',
    );
    return '$_temp0';
  }

  @override
  String get personNoContentTitle => 'Todavía no ha publicado nada';

  @override
  String get cameraPickInstead => 'Puedes elegir una foto que ya tengas.';

  @override
  String get searchPeopleTooMany =>
      'Demasiadas búsquedas seguidas. Espera un momento.';

  @override
  String get musicTabAll => 'Todas';

  @override
  String get musicGenreLofi => 'Lo-fi';

  @override
  String get musicGenreDance => 'Dance';

  @override
  String get musicGenreChill => 'Chill';

  @override
  String get musicGenreAmbient => 'Ambiente';

  @override
  String get musicGenrePiano => 'Piano';

  @override
  String get musicGenreClassical => 'Clásica';

  @override
  String get musicGenreElectronic => 'Electrónica';

  @override
  String get musicGenreJazz => 'Jazz';

  @override
  String get musicGenreRock => 'Rock';

  @override
  String get musicGenreUrban => 'Urbano';

  @override
  String get musicGenreParty => 'Fiesta';

  @override
  String get musicGenreCinematic => 'Cine';

  @override
  String get musicGenreAcoustic => 'Acústica';

  @override
  String get musicGenreWorld => 'Mundo';

  @override
  String get musicMoodCalm => 'Tranquilo';

  @override
  String get musicMoodHappy => 'Alegre';

  @override
  String get musicMoodGroovy => 'Marchoso';

  @override
  String get musicMoodIntense => 'Intenso';

  @override
  String get musicMoodDark => 'Oscuro';

  @override
  String get musicMoodMysterious => 'Misterioso';

  @override
  String get highlightEditAction => 'Editar esta destacada';

  @override
  String heartsFromRow(String name) {
    return '$name te ha dado un corazón';
  }

  @override
  String heartsLegacyRow(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count de antes, sin nombre',
      one: '1 de antes, sin nombre',
    );
    return '$_temp0';
  }

  @override
  String get arrobaLabel => 'Tu identificador';

  @override
  String get arrobaHint => 'tunombre';

  @override
  String get arrobaAyuda =>
      'Es único en moodi y sirve para que te encuentren sin confusiones. Letras, números, punto y guion bajo.';

  @override
  String get arrobaLibre => 'Libre. Es como te encontrarán, y no se repite.';

  @override
  String get arrobaCogida => 'Ya lo tiene otra persona';

  @override
  String get arrobaComprobando => 'Comprobando…';

  @override
  String arrobaFalloCorta(int min) {
    return 'Al menos $min caracteres';
  }

  @override
  String arrobaFalloLarga(int max) {
    return 'Como mucho $max caracteres';
  }

  @override
  String get arrobaFalloCaracter =>
      'Solo letras sin tilde, números, punto y guion bajo';

  @override
  String get arrobaFalloEmpiezaMal => 'Tiene que empezar por una letra';

  @override
  String get arrobaFalloTerminaMal =>
      'No puede terminar en punto ni en guion bajo';

  @override
  String get arrobaFalloDobleSeparador =>
      'Sin dos puntos ni dos guiones seguidos';

  @override
  String get arrobaFalloReservada => 'Ese identificador está reservado';

  @override
  String get arrobaErrorRed => 'No se ha podido comprobar. Inténtalo otra vez.';

  @override
  String arrobaEspera(int dias) {
    return 'Podrás cambiarlo dentro de $dias días.';
  }

  @override
  String get arrobaTuya => 'Este ya es el tuyo';

  @override
  String get chatRequestsLink => 'Solicitudes';

  @override
  String get chatRequestsTitle => 'Solicitudes de chat';

  @override
  String get chatRequestsEmptyTitle => 'Aún no hay solicitudes de chat';

  @override
  String get chatRequestsEmptyBody =>
      'Cuando alguien quiera hablar contigo, su solicitud aparecerá aquí. En Ajustes puedes elegir quién puede mandártelas.';

  @override
  String get cameraRecordingSound => 'Grabando sonido';

  @override
  String get cameraFlash => 'Flash';

  @override
  String get moderacionBloqueo =>
      'Ese mood no se puede publicar. Escríbelo de otra forma: lo va a leer gente que no te conoce.';

  @override
  String get moderacionGrave =>
      'Ese mood va contra las normas de moodi y no se puede publicar.';

  @override
  String get moderacionEscribiendo => 'Así no vas a poder publicarlo.';

  @override
  String get moderacionRetirado =>
      'Hemos retirado tu mood porque no cumplía las normas. Puedes ponerte otro cuando quieras.';

  @override
  String get emojiTabShape => 'Forma';

  @override
  String get emojiPreviewMap => 'Así se ve en el mapa';

  @override
  String get moderacionNombreRetirado =>
      'Hemos retirado tu nombre porque no cumplía las normas. Elige otro para seguir.';

  @override
  String get moderacionRetiradoDenuncia =>
      'Varias personas han denunciado tu mood y lo hemos retirado. Si crees que es un error, puedes reclamarlo.';

  @override
  String get moderacionReclamar => 'Reclamar';

  @override
  String moderacionReclamaOk(int dias) {
    return 'Te hemos devuelto tu mood. Nadie podrá volver a denunciarlo en $dias días.';
  }

  @override
  String get moderacionReclamaNo =>
      'Ese mood no se puede publicar de todas formas.';

  @override
  String get moderacionDenunciarMood => 'Denunciar este mood';

  @override
  String get moderacionDenunciaEnviada => 'Gracias. Lo miraremos.';

  @override
  String get arrobaMasTarde => 'Más tarde';

  @override
  String notifTagged(String name) {
    return '$name te ha etiquetado en su historia';
  }

  @override
  String get musicMomentParty => 'Fiesta';

  @override
  String get musicMomentChill => 'Chill';

  @override
  String get musicMomentSummer => 'Verano';

  @override
  String get musicMomentMelancholy => 'Melancolía';

  @override
  String get musicMomentEnergy => 'Energía';

  @override
  String get musicMomentCinema => 'De peli';

  @override
  String get storyTagPeople => 'Etiquetar';

  @override
  String get storyTagTitle => 'Etiquetar a alguien';

  @override
  String get storyTagSearch => 'Buscar';

  @override
  String get storyTagNobody => 'Todavía no sigues a nadie que te siga.';

  @override
  String get storyTagNoMatch => 'Nadie con ese nombre.';

  @override
  String get storyTagLoadError => 'No se pudo cargar la lista.';

  @override
  String storyTagFull(int max) {
    return 'Como mucho $max personas.';
  }

  @override
  String storyTagWithOne(String name) {
    return 'con $name';
  }

  @override
  String storyTagWithMore(String name, int count) {
    return 'con $name y $count más';
  }

  @override
  String get storyTagRemoveMe => 'Quitarme de esta historia';

  @override
  String get storyTagRemovedMe => 'Ya no sales en esta historia';

  @override
  String get storyTagOpenStory => 'Ver la historia';

  @override
  String musicCatalogCredit(int tracks, int artists) {
    return '$tracks pistas de $artists artistas · dominio público y CC-BY, uso comercial permitido';
  }

  @override
  String storyMusicMenuItem(String title) {
    return 'Música: $title';
  }

  @override
  String get storyMusicTitle => 'Música de esta historia';

  @override
  String get chooseMoodAllMoods => 'Todos los moods';

  @override
  String get sectionHighlightsShort => 'Destacadas';

  @override
  String get storyEditorMute => 'Silenciar el sonido';

  @override
  String get storyEditorUnmute => 'Devolver el sonido';

  @override
  String get storyEditorMusicMutes =>
      'Con música, el sonido del vídeo se apaga';

  @override
  String get profileEditAction => 'EDITAR';

  @override
  String get profileBackgroundEdit => 'Cambiar tu fondo';

  @override
  String get profileBackgroundTitle => 'El fondo de tu perfil';

  @override
  String get profileBackgroundColor => 'Elegir un color';

  @override
  String get profileBackgroundPhoto => 'Poner una foto';

  @override
  String get profileBackgroundPhotoChange => 'Cambiar la foto';

  @override
  String get profileBackgroundPhotoRemove => 'Quitar la foto';

  @override
  String get profileBackgroundUploading => 'Subiendo la foto…';

  @override
  String get profileFondoFrame => 'Encuadra tu foto';

  @override
  String get profileFondoHint =>
      'Arrastra la foto para colocarla y usa la barra para acercarla';

  @override
  String get profileFondoReset => 'Centrar';

  @override
  String get profilePhotoChange => 'Cambiar tu foto';

  @override
  String get profileEmptyStoriesCta => 'Publica tu primera historia';

  @override
  String get moderacionDenunciaQuePasa =>
      'Si tres personas distintas lo denuncian, se le retira el mood y nada más: no se le bloquea ni se le expulsa, y podrá reclamarlo si fue un error.';

  @override
  String get moderacionDenunciaConfirmar => 'Denunciar el mood';

  @override
  String notifGrupoInvitacion(String quien, String nombre) {
    return '$quien te ha invitado a $nombre';
  }

  @override
  String notifGrupoMensaje(String quien, String nombre, String extracto) {
    return '$quien en $nombre: $extracto';
  }

  @override
  String notifGrupoMensajeMas(int n) {
    return 'y $n más';
  }

  @override
  String notifGrupoUnido(String quien, String nombre) {
    return '$quien se ha unido a $nombre';
  }

  @override
  String notifGrupoExpulsado(String nombre) {
    return 'Ya no estás en $nombre';
  }

  @override
  String notifGrupoAdmin(String nombre) {
    return 'Ahora administras $nombre';
  }

  @override
  String notifGrupoMando(String nombre) {
    return '$nombre es tuyo: se fue quien lo creó';
  }

  @override
  String get resumenMesTitle => 'Tu mes';

  @override
  String nearbyA11yOpenProfileToFollow(String name) {
    return 'Abre el perfil de $name para poder escribirle';
  }

  @override
  String get shareNoWay => 'Aquí no se puede compartir la tarjeta';

  @override
  String get resumenTituloCorto => 'Tu mes';

  @override
  String resumenTuMes(String mes) {
    return 'Tu $mes';
  }

  @override
  String get resumenPortadaPie => 'Así fue';

  @override
  String get resumenHoraTitulo => 'Tus noches empiezan a las';

  @override
  String get resumenFraseTitulo => 'Lo que más escribiste';

  @override
  String resumenFraseVeces(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n noches',
      one: 'Una noche',
    );
    return '$_temp0';
  }

  @override
  String get resumenNocheTitulo => 'Tu noche más larga';

  @override
  String resumenNocheCosas(int n) {
    return '$n cosas en una sola noche';
  }

  @override
  String get resumenCorazonesTitulo => 'Corazones que te dieron';

  @override
  String get resumenCorazonesPie => 'Y sigues sin saber de quién';

  @override
  String get resumenMoodTitulo => 'Tu mood del mes';

  @override
  String resumenMoodVeces(int n) {
    return '$n veces';
  }

  @override
  String get resumenSinTitulo => 'Este mes no hay resumen';

  @override
  String get resumenSinPie => 'Sal, y el que viene sí.';

  @override
  String get resumenCompartir => 'Compartir';

  @override
  String get resumenCambiarMusica => 'Otra canción';

  @override
  String get resumenCargando => 'Montando tu mes…';

  @override
  String get signupEmailTitle => 'Confirma tu correo';

  @override
  String get signupEmailBody =>
      'Ábrelo y entras solo, sin volver aquí. Sin confirmarlo no podríamos devolverte la cuenta si pierdes la contraseña.';

  @override
  String get signupEmailSentTo => 'Te hemos mandado el enlace a';

  @override
  String get signupEmailWrong =>
      'Si está mal escrito, [[cambiar]]. Mira también en spam.';

  @override
  String get signupEmailChangeLink => 'cámbialo';

  @override
  String get signupEmailWaiting => 'Esperando a que abras el enlace…';

  @override
  String get signupEmailNotArrived => '¿No te ha llegado?';

  @override
  String get signupEmailResend => 'Reenviar';

  @override
  String get signupEmailResent =>
      'Te lo hemos vuelto a mandar. Mira también en spam.';

  @override
  String get signupEmailConfirmed => 'Confirmado';

  @override
  String signupStepOf(int paso, int total) {
    return '$paso de $total';
  }

  @override
  String get signupWhoTitle => '¿Quién eres?';

  @override
  String get signupWhoSubtitle =>
      'Lo justo para existir en moodi. La foto y lo que quieras contar se ponen dentro.';

  @override
  String get signupChangeEmailTitle => 'Cambiar la dirección';

  @override
  String get signupChangeEmailBody =>
      'Volvemos a empezar: esta cuenta aún no está confirmada, así que no hay nada que perder. Tendrás que escribir el correo bueno y elegir la contraseña otra vez.';

  @override
  String get signupChangeEmailCta => 'Empezar de nuevo';

  @override
  String get signupChangeEmailFailed =>
      'No se ha podido. Sal con la flecha de arriba y crea la cuenta con el correo bueno.';

  @override
  String get feedbackTitle => 'Enviar comentarios';

  @override
  String get feedbackSubtitle =>
      'Cuéntanos qué mejorarías o qué no funciona. Lo leemos nosotros, sin salir de la app.';

  @override
  String get feedbackHint => 'Escribe aquí tus comentarios…';

  @override
  String get feedbackSend => 'Enviar';

  @override
  String get toastFeedbackThanks => 'Gracias por tus comentarios.';

  @override
  String get toastFeedbackError => 'No se pudo enviar. Reintenta.';
}
