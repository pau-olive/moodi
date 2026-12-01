// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Catalan Valencian (`ca`).
class AppLocalizationsCa extends AppLocalizations {
  AppLocalizationsCa([String locale = 'ca']) : super(locale);

  @override
  String get appTitle => 'moodi';

  @override
  String splashError(String error) {
    return 'No s\'ha pogut iniciar.\n$error';
  }

  @override
  String get commonCancel => 'Cancel·la';

  @override
  String get commonAccept => 'Accepta';

  @override
  String get commonIgnore => 'Ignora';

  @override
  String get commonSave => 'Desa els canvis';

  @override
  String get commonSendMessage => 'Envia un missatge';

  @override
  String get commonDelete => 'Elimina';

  @override
  String get commonClose => 'Tanca';

  @override
  String commonMeters(int meters) {
    return '$meters m';
  }

  @override
  String get navHome => 'Home';

  @override
  String get navNearby => 'A prop';

  @override
  String get navChats => 'Xat';

  @override
  String get navProfile => 'Perfil';

  @override
  String get weekdayMonday => 'Dilluns';

  @override
  String get weekdayTuesday => 'Dimarts';

  @override
  String get weekdayWednesday => 'Dimecres';

  @override
  String get weekdayThursday => 'Dijous';

  @override
  String get weekdayFriday => 'Divendres';

  @override
  String get weekdaySaturday => 'Dissabte';

  @override
  String get weekdaySunday => 'Diumenge';

  @override
  String get monthJanuary => 'gener';

  @override
  String get monthFebruary => 'febrer';

  @override
  String get monthMarch => 'març';

  @override
  String get monthApril => 'abril';

  @override
  String get monthMay => 'maig';

  @override
  String get monthJune => 'juny';

  @override
  String get monthJuly => 'juliol';

  @override
  String get monthAugust => 'agost';

  @override
  String get monthSeptember => 'setembre';

  @override
  String get monthOctober => 'octubre';

  @override
  String get monthNovember => 'novembre';

  @override
  String get monthDecember => 'desembre';

  @override
  String get moodConocerGente => 'Vull conèixer gent';

  @override
  String get moodFiesta => 'Festa';

  @override
  String get moodBuenRollo => 'Bon rotllo';

  @override
  String get moodAfter => 'After';

  @override
  String get moodRelax => 'Relax';

  @override
  String get moodNoMolestar => 'No molestis';

  @override
  String get moodNone => 'Sense mood';

  @override
  String get extraMoodConAmigos => 'Amb els meus amics';

  @override
  String get extraMoodCumple => 'Aniversari';

  @override
  String get extraMoodSoloMirando => 'Només mirant';

  @override
  String get extraMoodMeVoy => 'Marxo aviat';

  @override
  String get extraMoodFotos => 'Fent fotos';

  @override
  String distanceBucketShort(int meters) {
    return 'a $meters m';
  }

  @override
  String distanceBucketLong(int meters) {
    return 'A menys de $meters m';
  }

  @override
  String get distanceHereShort => 'aquí';

  @override
  String get distanceHereLong => 'Aquí mateix';

  @override
  String get activityNow => 'Activa ara';

  @override
  String get activityWhileAgo => 'Activa fa una estona';

  @override
  String activityMinutesAgo(int minutes) {
    String _temp0 = intl.Intl.pluralLogic(
      minutes,
      locale: localeName,
      other: 'Activa fa $minutes min',
      one: 'Activa fa 1 min',
    );
    return '$_temp0';
  }

  @override
  String activityHoursAgo(int hours) {
    String _temp0 = intl.Intl.pluralLogic(
      hours,
      locale: localeName,
      other: 'Activa fa $hours h',
      one: 'Activa fa 1 h',
    );
    return '$_temp0';
  }

  @override
  String get welcomeTagline => 'Descobreix qui està en el teu mateix mood.';

  @override
  String get welcomeContinueApple => 'Continua amb Apple';

  @override
  String get welcomeContinueGoogle => 'Continua amb Google';

  @override
  String get welcomeSignInError => 'No s\'ha pogut iniciar la sessió.';

  @override
  String get welcomeLegalNotice =>
      'En continuar acceptes els [[terms]] i la [[privacy]].';

  @override
  String get legalTermsLink => 'Termes';

  @override
  String get legalPrivacyLink => 'Política de privacitat';

  @override
  String get profileCreateTitle => 'Crea el teu perfil';

  @override
  String get profileCreateSubtitle => 'Ràpid. En 30 segons ja hi ets.';

  @override
  String get profilePhotoPlaceholder => 'foto';

  @override
  String get profileNameHint => 'El teu nom';

  @override
  String get profileBirthDateHint => 'Data de naixement';

  @override
  String get profileBirthDateHelp => 'Data de naixement';

  @override
  String get profileBioHint => 'La teva descripció';

  @override
  String get profileBioHelp => 'Això sí que ho veu la gent que et trobi.';

  @override
  String get profileConsentNotice => 'Accepto els [[terms]] i la [[privacy]].';

  @override
  String get profileCreateSubmit => 'Entra';

  @override
  String get profileCreateError => 'No s\'ha pogut crear el perfil.';

  @override
  String get profileSwitchAccount => 'Entra amb un altre compte';

  @override
  String profileMissing(String campos) {
    return 'Et falta: $campos';
  }

  @override
  String get profileConsentShort => 'acceptar els Termes';

  @override
  String get profilePhoneHint => 'El teu telèfon (opcional)';

  @override
  String get profilePhoneHelp =>
      'Ens serveix per avisar-te si hi ha cap problema amb el teu compte. No surt al teu perfil i no el veu ningú més.';

  @override
  String get profilePhoneInvalid =>
      'Aquest número no encaixa amb el país triat.';

  @override
  String get profileNameFromProvider =>
      'L\'hem agafat del teu compte. Canvia\'l si vols.';

  @override
  String profileSignedInAs(String email) {
    return 'Entres amb $email';
  }

  @override
  String get phoneCountryTitle => 'Prefix de país';

  @override
  String get phoneCountrySearch => 'Cerca un país o un prefix';

  @override
  String get locationTitle => 'Troba gent a prop';

  @override
  String get locationBody =>
      'Fem servir la teva ubicació només per ordenar qui tens a prop. Mai ensenyem la teva posició exacta a ningú.';

  @override
  String get locationAllow => 'Permet la ubicació';

  @override
  String get locationHint =>
      'Sense ubicació activada no veus ningú ni surts per als altres.';

  @override
  String get locationDenied =>
      'Sense ubicació no pots veure ningú. Activa-la a la configuració del navegador.';

  @override
  String get notifPrimingTitle => 'Assabenta-te\'n a l\'instant';

  @override
  String get notifPrimingBody =>
      'T\'avisem només quan algú et dona un cor, t\'envia una sol·licitud de mood, l\'accepta o t\'escriu. Res més.';

  @override
  String get notifPrimingAllow => 'Activa els avisos';

  @override
  String get notifPrimingSkip => 'Ja ho miraré jo';

  @override
  String homeGreeting(String name) {
    return 'Hola, $name';
  }

  @override
  String get homeQuestion => 'Quin és el teu mood?';

  @override
  String get homeChooseState => 'Tria el teu mood';

  @override
  String homeMoodUntil(String time) {
    return '· fins a les $time';
  }

  @override
  String get homeSearchMoods => 'Cerca moods';

  @override
  String get homeMoreMoods => 'Més moods';

  @override
  String get homeMoodOther => '+ Altre';

  @override
  String get homeNearYou => 'A prop teu';

  @override
  String get homeDndNotice =>
      'No surts per als altres mentre estiguis a No molestar.';

  @override
  String get homeStatPeople => 'persones';

  @override
  String get homeStatSameMood => 'amb el teu mood';

  @override
  String get homeStatBirthdays => 'aniversaris';

  @override
  String get homeStatAfters => 'afters';

  @override
  String homePillNoMood(String day, String time) {
    return '$day · encara sense mood · tens fins a les $time per triar-lo';
  }

  @override
  String get homeNoMoodTitle => 'Comença el dia amb el teu mood';

  @override
  String get homeNoMoodBody =>
      'Cada dia comences de zero. Tria com estàs avui i tornes a sortir per a qui tingui el teu mateix pla.';

  @override
  String homeLockedTitle(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count persones a menys de 500 m',
      one: '1 persona a menys de 500 m',
      zero: 'Hi ha gent a menys de 500 m',
    );
    return '$_temp0';
  }

  @override
  String get homeLockedBody =>
      'Tria el teu mood per veure-les. Mentre no en tinguis, tu tampoc no surts.';

  @override
  String homeLockedWaiting(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'I $count sol·licituds de mood esperant que triïs',
      one: 'I 1 sol·licitud de mood esperant que triïs',
    );
    return '$_temp0';
  }

  @override
  String get homeNoLocationTitle => 'Falta la teva ubicació';

  @override
  String get homeNoLocationBody =>
      'Sense ella no et podem dir qui hi ha a menys de 500 m.';

  @override
  String get estadosSheetTitle => 'Moods';

  @override
  String estadosSheetCount(int shown) {
    return '$shown resultats';
  }

  @override
  String get estadosSearchHint => 'Cerca un mood';

  @override
  String get estadosEmptyTitle => 'Cap resultat';

  @override
  String get estadosEmptyBody => 'Prova amb una altra paraula.';

  @override
  String get notificationsTitle => 'Avisos';

  @override
  String get notificationsMarkRead => 'Marca\'ls llegits';

  @override
  String get notificationsEmptyTitle => 'Encara no hi ha avisos';

  @override
  String get notificationsEmptyBody =>
      'Aquí veuràs qui et dona un cor i qui t\'envia una sol·licitud de mood.';

  @override
  String get notificationsToday => 'Avui';

  @override
  String get notificationsEarlier => 'Ahir';

  @override
  String get notificationsView => 'Mira';

  @override
  String get nearbyTitle => 'A prop teu';

  @override
  String get nearbyTabList => 'Llista';

  @override
  String get nearbyTabRadar => 'Radar';

  @override
  String get nearbySearching => 'Cercant…';

  @override
  String nearbyCount(int count, int meters) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count persones a menys de $meters m',
      one: '1 persona a menys de $meters m',
      zero: 'Ningú a menys de $meters m',
    );
    return '$_temp0';
  }

  @override
  String nearbyViaBleSuffix(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: ' · $count per Bluetooth',
      one: ' · 1 per Bluetooth',
    );
    return '$_temp0';
  }

  @override
  String get nearbyDemoLocation =>
      'Ubicació de referència de la beta (Barcelona): el navegador no ens ha pogut donar la teva.';

  @override
  String get nearbyEmptyTitle => 'Encara no hi ha ningú a prop';

  @override
  String get nearbyNoMoodTitle => 'Sense mood no veus ningú';

  @override
  String get nearbyNoMoodCta => 'Triar el meu mood';

  @override
  String get nearbyEmptyBody => 'Torna quan surtis';

  @override
  String get nearbyEmptyCta => 'Comparteix moodi';

  @override
  String get nearbyEmptyFilteredTitle => 'Ningú encaixa amb el filtre';

  @override
  String get nearbyEmptyFilteredBody => 'Prova d\'ampliar-lo';

  @override
  String nearbyA11ySendRequest(String name) {
    return 'Envia una sol·licitud de mood a $name';
  }

  @override
  String nearbyA11yRequestSent(String name) {
    return 'Sol·licitud de mood enviada a $name. Mira\'n l\'estat';
  }

  @override
  String nearbyA11yHeartGive(String name) {
    return 'Dona un cor a $name';
  }

  @override
  String nearbyA11yHeartRemove(String name) {
    return 'Retira el cor a $name';
  }

  @override
  String get radarYou => 'Tu';

  @override
  String get radarScopeNear => 'A prop';

  @override
  String get radarScopeFar => 'Al voltant';

  @override
  String get radarFarNote =>
      'Més enllà dels teus 500 m només es veu l\'ambient: quanta gent hi ha per zones i amb quin mood. Sense noms, sense fotos i sense poder escriure.';

  @override
  String get radarFarEmpty =>
      'Per aquí no hi ha prou gent per explicar res sense assenyalar ningú.';

  @override
  String radarFarCount(int count) {
    return '$count+';
  }

  @override
  String radarFarRing(int meters) {
    return 'Fins a $meters m';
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
  String get mapLegendNear => 'A prop · s\'obre la fitxa';

  @override
  String get mapLegendFar => 'Lluny · només l\'ambient';

  @override
  String get mapFarTapNote =>
      'Allà no hi ha cap fitxa per obrir: més enllà dels teus 500 m només es veu l\'ambient, sense noms ni distàncies.';

  @override
  String get mapCoarseNote =>
      'Fora dels teus 500 m la posició és aproximada: s\'arrodoneix a una zona de 250 m, mai el punt exacte de ningú.';

  @override
  String get mapRecenter => 'Tornar a la meva posició';

  @override
  String get mapZoomIn => 'Apropar';

  @override
  String get mapZoomOut => 'Allunyar';

  @override
  String get mapA11yYou => 'Tu, aquí';

  @override
  String mapA11yAmbiente(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count persones per aquesta zona. Sense identitat: toca-ho per veure els seus moods.',
      one:
          'Algú per aquesta zona. Sense identitat: toca-ho per veure el seu mood.',
    );
    return '$_temp0';
  }

  @override
  String get mapA11yMap => 'Mapa de la zona';

  @override
  String mapA11yPerson(String name) {
    return 'Veure la fitxa de $name';
  }

  @override
  String mapA11yZone(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Zona amb $count persones o més. Sense identitat: toca-la per veure els seus moods.',
      one:
          'Zona amb 1 persona o més. Sense identitat: toca-la per veure el seu mood.',
    );
    return '$_temp0';
  }

  @override
  String get filterTitle => 'Filtra';

  @override
  String filterTitleWithCount(int count) {
    return 'Filtra · $count';
  }

  @override
  String filterA11yWithCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Filtra · $count actius',
      one: 'Filtra · 1 actiu',
    );
    return '$_temp0';
  }

  @override
  String get filterReset => 'Restableix';

  @override
  String get filterClear => 'Treu els filtres';

  @override
  String filterActiveCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count filtres actius',
      one: '1 filtre actiu',
    );
    return '$_temp0';
  }

  @override
  String get filterSectionMood => 'Mood';

  @override
  String get filterSectionDistance => 'Distància';

  @override
  String get filterDistanceNote =>
      'moodi no diu mai a quants metres exactes és ningú: només el tram.';

  @override
  String get filterSectionAge => 'Edat';

  @override
  String get filterSectionActivity => 'Activitat';

  @override
  String get filterAll => 'Tots';

  @override
  String get filterSameMood => 'Només amb el meu mateix mood';

  @override
  String get filterOnlyWithMood => 'Només amb mood posat';

  @override
  String get filterOnlyWithMoodSubtitle =>
      'Amaga qui no hagi triat mood o li hagi caducat';

  @override
  String filterAgeOpen(int age) {
    return '$age+';
  }

  @override
  String get filterAgeNoMin => 'Sense mínim';

  @override
  String filterAgeRange(String min, String max) {
    return '$min – $max';
  }

  @override
  String filterShow(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Mostra $count persones',
      one: 'Mostra 1 persona',
    );
    return '$_temp0';
  }

  @override
  String get filterShowNone => 'Ningú encaixa';

  @override
  String get activityWindowAny => 'Qualsevol';

  @override
  String get activityWindowNow => 'Ara mateix';

  @override
  String get activityWindowHour => 'Última hora';

  @override
  String get activityWindowToday => 'Avui';

  @override
  String personNameAge(String name, int age) {
    return '$name, $age';
  }

  @override
  String personAgeYears(int age) {
    return '$age anys';
  }

  @override
  String personAgeCity(int age, String city) {
    return '$age anys · $city';
  }

  @override
  String get personCityLabel => 'Ciutat';

  @override
  String get personCanTalk => 'Ja podeu parlar.';

  @override
  String get personMutualNotice =>
      'Només us podreu escriure si tots dos accepteu.';

  @override
  String get personRequestPending =>
      'Sol·licitud enviada. La conversa s\'obrirà quan l\'accepti.';

  @override
  String get personSendRequest => 'Envia una sol·licitud de mood';

  @override
  String get personRequestSentPill => 'Sol·licitud enviada';

  @override
  String get personPhotosToday => 'Les seves fotos d\'avui';

  @override
  String personA11yOpenStories(String name) {
    return 'Veure les històries de $name';
  }

  @override
  String get personHeartGive => 'Dona un cor';

  @override
  String get personHeartRemove => 'Retira el cor';

  @override
  String get requestSheetTitle => 'Sol·licitud de mood enviada';

  @override
  String requestSheetBody(String name) {
    return 'Esperant que $name l\'accepti. Us podreu escriure tan bon punt ho faci.';
  }

  @override
  String get requestWithdraw => 'Retira la sol·licitud';

  @override
  String requestWithdrawNote(String name) {
    return 'Si la retires, $name no se n\'assabenta.';
  }

  @override
  String requestMessageTitle(String name) {
    return 'Envia un mood a $name';
  }

  @override
  String get requestMessageBody =>
      'Hi pots afegir un missatge curt, si vols. És opcional.';

  @override
  String get requestMessageHint => 'Escriu alguna cosa (opcional)';

  @override
  String incomingTitle(String name) {
    return '$name t\'ha enviat una sol·licitud de mood';
  }

  @override
  String incomingIgnoreNote(String name) {
    return 'Si l\'ignores, $name no se n\'assabenta.';
  }

  @override
  String get acceptedTitle => 'Sol·licitud acceptada';

  @override
  String get blockSheetMute => 'Silencia els avisos';

  @override
  String get blockSheetReport => 'Denuncia el perfil';

  @override
  String blockSheetBlock(String name) {
    return 'Bloqueja $name';
  }

  @override
  String get blockSheetNotice =>
      'Si la bloqueges deixareu de veure-us a A prop i s\'esborrarà la vostra conversa. No se l\'avisa.';

  @override
  String get chatsTitle => 'Xats';

  @override
  String get chatsEmptyTitle => 'Quan hi hagi conversa,\naquí comença.';

  @override
  String get chatsEmptyBody =>
      'Envia el teu mood a algú que tinguis a prop i espera que l\'accepti.';

  @override
  String get chatsEmptyCta => 'Descobreix gent';

  @override
  String chatPreviewMine(String message) {
    return 'Tu: $message';
  }

  @override
  String get chatNewBadge => 'NOU';

  @override
  String conversationOpened(String name) {
    return '$name ha acceptat el teu mood. Ja podeu parlar.';
  }

  @override
  String conversationOpenedByMe(String name) {
    return 'Has acceptat el mood de $name. Ja podeu parlar.';
  }

  @override
  String conversationOpenedDirectMine(String name) {
    return 'Segueixes $name: podeu parlar sense sol·licitud.';
  }

  @override
  String conversationOpenedDirectTheirs(String name) {
    return '$name et segueix i t\'ha escrit.';
  }

  @override
  String get toastChatOpenError =>
      'No s\'ha pogut obrir la conversa. Torna-ho a provar.';

  @override
  String conversationStatus(String mood) {
    return '$mood · En línia';
  }

  @override
  String get conversationInputHint => 'Envia un missatge…';

  @override
  String get chatsSearchHint => 'Cerca als teus xats';

  @override
  String get chatsSearchEmptyTitle => 'Sense resultats';

  @override
  String get chatsSearchEmptyBody => 'No hi ha cap conversa que es digui així.';

  @override
  String get chatPreviewTemporalEmpty => 'Mode temporal · no queda res desat';

  @override
  String get chatPreviewTemporalMine => 'Tu: missatge temporal';

  @override
  String get chatPreviewTemporal => 'Missatge temporal';

  @override
  String get chatTemporalBadge => 'TEMPORAL';

  @override
  String get conversationHeaderTemporal =>
      'Mode temporal · desapareix en llegir-se';

  @override
  String get conversationInputHintTemporal => 'Missatge temporal…';

  @override
  String get conversationHintToTemporal =>
      'Llisca cap amunt per al mode temporal';

  @override
  String get conversationHintToFixed =>
      'Llisca cap amunt per tornar al mode fix';

  @override
  String conversationOpenProfile(String name) {
    return 'Veure el perfil de $name';
  }

  @override
  String get conversationSendPhoto => 'Envia una foto';

  @override
  String get conversationCallVoice => 'Trucada de veu';

  @override
  String get conversationCallVideo => 'Videotrucada';

  @override
  String get conversationOpenCamera => 'Obrir la càmera';

  @override
  String get conversationOpenGallery => 'Triar de la galeria';

  @override
  String get conversationVoiceNote => 'Nota de veu';

  @override
  String get conversationStickers => 'Stickers';

  @override
  String get chatVoiceTapHint => 'Toca per gravar; la fletxa envia';

  @override
  String get chatVoiceTapToSend => 'La fletxa envia';

  @override
  String get chatVoiceCancel => 'Descarta la nota de veu';

  @override
  String get conversationSend => 'Envia';

  @override
  String get chatVoiceSend => 'Envia la nota de veu';

  @override
  String get chatVoiceSlideCancel => 'Llisca per cancel·lar';

  @override
  String get chatVoiceCancelRelease => 'Deixa anar per cancel·lar';

  @override
  String get chatVoiceCancelled => 'Nota de veu cancel·lada';

  @override
  String get chatVoiceTooShort => 'Massa curta: grava-la una mica més';

  @override
  String get chatVoiceMaxReached =>
      'Dos minuts és el màxim: s\'envia el que has gravat';

  @override
  String get chatVoiceNoPermission =>
      'moodi necessita permís del micròfon per gravar';

  @override
  String get chatVoiceRecordError => 'No s\'ha pogut gravar la nota de veu';

  @override
  String get chatVoiceSendError => 'No s\'ha pogut enviar la nota de veu';

  @override
  String get chatVoicePlayError => 'No s\'ha pogut reproduir la nota de veu';

  @override
  String get chatVoicePlay => 'Reprodueix la nota de veu';

  @override
  String get chatVoicePause => 'Pausa la nota de veu';

  @override
  String get chatStickersTitle => 'Tria un sticker';

  @override
  String get chatSharedPlay => 'Reprodueix';

  @override
  String get chatSharedForward => 'Reenvia';

  @override
  String get callConnecting => 'Trucant…';

  @override
  String get callMinimize => 'Minimitza la trucada';

  @override
  String get callMore => 'Més opcions';

  @override
  String get callSwitchCamera => 'Canvia de càmera';

  @override
  String get callToggleCamera => 'Càmera';

  @override
  String get callToggleMic => 'Micròfon';

  @override
  String get callToggleSpeaker => 'Altaveu';

  @override
  String get callHangup => 'Penja';

  @override
  String get callPermissionDenied =>
      'No s\'ha pogut accedir a la càmera ni al micròfon';

  @override
  String get toastChatModeTemporal => 'Mode temporal';

  @override
  String get toastChatModeFixed => 'Mode fix';

  @override
  String get toastChatModeError => 'No s\'ha pogut canviar el mode.';

  @override
  String get toastProfileOpenError => 'No s\'ha pogut obrir el seu perfil.';

  @override
  String get chatPhotoOnceTitle => 'Veure-la un cop';

  @override
  String get chatPhotoViewerTitle => 'Foto';

  @override
  String get chatPhotoTapToView => 'Toca per veure la foto';

  @override
  String get chatVideoTapToPlay => 'Toca per veure el vídeo';

  @override
  String get chatVideoNotYet => 'Pel xat encara no es pot enviar vídeo';

  @override
  String get chatVideoViewerTitle => 'Vídeo';

  @override
  String get editorClose => 'Tanca';

  @override
  String get editorText => 'Afegeix text';

  @override
  String get editorSticker => 'Afegeix sticker';

  @override
  String get editorDraw => 'Dibuixa';

  @override
  String get editorSave => 'Desa al dispositiu';

  @override
  String get editorUndo => 'Desfés';

  @override
  String get editorSaved => 'Descarregada';

  @override
  String get editorSavedApp => 'Desada a la carpeta de moodi';

  @override
  String get editorSaveError => 'No s\'ha pogut desar';

  @override
  String get editorAllowReplay => 'Permet veure-la de nou';

  @override
  String get editorOnceOnly => 'Es veu un sol cop';

  @override
  String get editorStaysInChat => 'Es queda al xat';

  @override
  String get editorSend => 'Envia';

  @override
  String get editorTextTitle => 'Escriu alguna cosa';

  @override
  String get editorTextHint => 'El teu text';

  @override
  String get editorTextAdd => 'Afegeix';

  @override
  String get editorNoVideoTools =>
      'En un vídeo encara no es pot escriure ni dibuixar';

  @override
  String get chatPhotoViewAgain => 'Torna a veure-la';

  @override
  String get chatPhotoOpenTitle => 'Obrir la foto';

  @override
  String chatPhotoOpenBody(String name) {
    return 'Només es pot obrir un cop. En tancar-la desapareix per a tots dos, i $name no la pot tornar a enviar.';
  }

  @override
  String get chatPhotoOpenConfirm => 'Obre-la un cop';

  @override
  String get chatPhotoOpenLater => 'Ara no';

  @override
  String get chatPhotoOnceViewerNote =>
      'En tancar-la, aquesta foto desapareix.';

  @override
  String get chatPhotoOnceLabel => 'Foto per veure un cop';

  @override
  String chatPhotoOnceOpenedAt(String time) {
    return 'Oberta a les $time';
  }

  @override
  String get chatPhotoOnceOpenedGone => 'Oberta. Ja no hi és.';

  @override
  String get chatPhotoOnceExpired => 'Caducada sense obrir';

  @override
  String get chatPhotoOnceUnopened => 'Sense obrir';

  @override
  String get chatPhotoOnceTapToOpen => 'S\'obre un cop i desapareix';

  @override
  String chatPhotoOnceSecondsLeft(int n) {
    return 'Queden $n segons';
  }

  @override
  String get filterNormal => 'Normal';

  @override
  String get filterByn => 'Blanc i negre';

  @override
  String get filterContraste => 'Alt contrast';

  @override
  String get filterVintage => 'Vintage';

  @override
  String get filterSepia => 'Sepia';

  @override
  String get filterCalido => 'Calid';

  @override
  String get filterFrio => 'Fred';

  @override
  String get filterSaturado => 'Saturat';

  @override
  String get filterVinieta => 'Vinyeta';

  @override
  String get filterOrejas => 'Orelles';

  @override
  String get filterCorazones => 'Cors';

  @override
  String get filterGafas => 'Ulleres de sol';

  @override
  String get filterFlores => 'Flors';

  @override
  String get filterCorona => 'Corona';

  @override
  String get filterComic => 'Comic';

  @override
  String get filterNeon => 'Neo';

  @override
  String get filterSueno => 'Somni';

  @override
  String get filterAureola => 'Aurèola';

  @override
  String get cameraNoMic =>
      'El vídeo surt sense so: no es va poder fer servir el micròfon.';

  @override
  String get filterSombrero => 'Barret de copa';

  @override
  String get filterAuriculares => 'Auriculars';

  @override
  String get filterPerro => 'Gosset';

  @override
  String get filterGalleryTitle => 'Més filtres';

  @override
  String get filterGallerySubtitle =>
      'Encén els que vulguis veure al carrusel.';

  @override
  String get filterGalleryServer => 'Es baixen del servidor (encara no)';

  @override
  String get cameraFilterUnavailable =>
      'Aquest filtre no esta disponible aqui: s\'envia la foto sense efecte.';

  @override
  String get toastPhotoSendError => 'No s\'ha pogut enviar la foto.';

  @override
  String get toastPhotoOpenError => 'No s\'ha pogut obrir la foto.';

  @override
  String get cameraTitle => 'Foto nova';

  @override
  String get cameraOpening => 'Obrint la càmera…';

  @override
  String get cameraNoHttps => 'El navegador només dona la càmera per HTTPS.';

  @override
  String get cameraUnavailable => 'Aquí no hi ha cap càmera disponible.';

  @override
  String get cameraBlocked =>
      'El navegador té blocada la càmera. Permet-la al cadenat de la barra d’adreces.';

  @override
  String get cameraBusy =>
      'La càmera no arrenca: pot ser que la faci servir un altre programa o que el sistema la tingui blocada.';

  @override
  String get cameraNoFlash => 'Aquesta càmera no té flaix.';

  @override
  String get cameraNow => 'Ara';

  @override
  String get cameraGallery => 'Galeria';

  @override
  String get publishQuestion => 'Amb quin mood?';

  @override
  String get shareTitle => 'Comparteix';

  @override
  String get sharePublishedTitle => 'Publicada';

  @override
  String get shareCardFindMe => 'Troba\'m a moodi!';

  @override
  String get shareCard24h => '24 h';

  @override
  String get shareDownloaded =>
      'Imatge descarregada: puja-la tu a la teva història';

  @override
  String shareNoApp(String app) {
    return 'No tens $app en aquest mòbil';
  }

  @override
  String get shareSomeApp => 'aquesta app';

  @override
  String get shareError => 'No s\'ha pogut compartir la targeta.';

  @override
  String get profileTitle => 'El meu perfil';

  @override
  String get profileChooseMood => 'Tria el teu mood';

  @override
  String get editProfileTitle => 'Edita el perfil';

  @override
  String get fieldName => 'Nom';

  @override
  String get fieldBio => 'Descripció';

  @override
  String get fieldAge => 'Edat';

  @override
  String editProfileAgeValue(int age, String date) {
    return '$age anys · $date';
  }

  @override
  String get toastProfileUpdated => 'Perfil actualitzat';

  @override
  String get photoSourceCamera => 'Fes una foto';

  @override
  String get photoSourceGallery => 'Tria de la galeria';

  @override
  String get sectionHighlights => 'Històries destacades';

  @override
  String get sectionPhotosToday => 'Les teves fotos d\'avui';

  @override
  String get photosTodayNote => 'Duren 24 h';

  @override
  String get storyNew => 'Nova';

  @override
  String get storyHighlighted => 'Destacada';

  @override
  String get gridUpload => 'Puja';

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
    return 'Història · $left';
  }

  @override
  String get viewerStoryHighlighted => 'Història destacada';

  @override
  String get viewerProfilePhoto => 'Foto de perfil';

  @override
  String get viewerLoadError => 'No s\'ha pogut carregar la foto';

  @override
  String get storyUnhighlight => 'Treu de destacades';

  @override
  String get storyHighlight => 'Destaca-la al meu perfil';

  @override
  String get toastStoryWillExpire => 'En caducar anirà al teu arxiu';

  @override
  String get toastStoryKept => 'Es quedarà al teu perfil com a destacada';

  @override
  String get storyMenuTitle => 'Història';

  @override
  String get storyUnhighlightExpiredHint =>
      'Ja ha caducat: s\'esborrarà per sempre';

  @override
  String get highlightEmptyHint =>
      'Aquest destacat s\'ha quedat sense històries.';

  @override
  String get highlightEditTitle => 'Edita el destacat';

  @override
  String get highlightEditScreenTitle => 'Edita';

  @override
  String get highlightTabSelected => 'Seleccionat';

  @override
  String get highlightTabStories => 'Històries';

  @override
  String get highlightNameHint => 'Nom del destacat';

  @override
  String get highlightChooseLabel => 'Tria les històries';

  @override
  String get highlightNoStories =>
      'Encara no tens històries destacades per agrupar.';

  @override
  String get highlightDelete => 'Elimina el destacat (les històries es queden)';

  @override
  String get highlightArchive => 'Arxiva el destacat (es treu del perfil)';

  @override
  String get highlightSendTo => 'Envia a...';

  @override
  String get highlightSendToEmpty => 'Encara no tens cap xat ni grup obert';

  @override
  String highlightSendMessage(String nombre) {
    return 'Mira el meu destacat «$nombre» al meu perfil';
  }

  @override
  String get highlightEditCover => 'Edita la portada';

  @override
  String get highlightDoneButton => 'Fet';

  @override
  String get toastHighlightArchived => 'Destacat arxivat';

  @override
  String get toastHighlightSent => 'Enviat';

  @override
  String get toastLinkCopied => 'Enllaç copiat';

  @override
  String get highlightAddTitle => 'Afegeix a un destacat';

  @override
  String get highlightNewOne => 'Crea un destacat nou';

  @override
  String get highlightNewTitle => 'Destacat nou';

  @override
  String get toastHighlightSaved => 'Destacat desat.';

  @override
  String get toastHighlightDeleted => 'Destacat esborrat';

  @override
  String get toastHighlightError => 'No s\'ha pogut desar el destacat.';

  @override
  String get toastHighlightAlready =>
      'Aquesta història ja és en aquest destacat.';

  @override
  String get musicAskTitle => 'Hi poses música?';

  @override
  String get musicAskBody =>
      'Música lliure de drets, de la biblioteca de Pixabay. És opcional.';

  @override
  String get musicAskYes => 'Busca una cançó';

  @override
  String get musicAskNo => 'Publica sense música';

  @override
  String get musicPickerTitle => 'Música per a la teva història';

  @override
  String get musicSearchHint => 'Busca una cançó';

  @override
  String get musicSearchEmpty => 'Cap resultat. Prova amb una altra paraula.';

  @override
  String get musicSearchError => 'Ara mateix no s\'ha pogut buscar música.';

  @override
  String get musicNotConfigured =>
      'La música encara no està disponible: falta configurar la clau de Pixabay.';

  @override
  String get musicTrimStart => 'Comença a';

  @override
  String get musicTrimLength => 'Dura';

  @override
  String get musicPlayPreview => 'Escolta el fragment';

  @override
  String get musicStopPreview => 'Atura';

  @override
  String get musicPreviewError => 'No s\'ha pogut reproduir aquesta cançó.';

  @override
  String get musicAttach => 'Afegeix a la història';

  @override
  String get musicChangeSong => 'Canvia de cançó';

  @override
  String get storyRemoveForeverTitle => 'Treure-la de destacades?';

  @override
  String get storyRemoveForeverBody =>
      'Aquesta història ja ha caducat: l\'única cosa que la manté al teu perfil és ser destacada. Si la treus, s\'esborra per sempre i no es pot recuperar.';

  @override
  String get storyRemoveForeverConfirm => 'Treure i esborrar';

  @override
  String get toastStoryRemovedForever => 'Història esborrada per sempre';

  @override
  String get toastStoryHighlightError =>
      'No s\'ha pogut canviar. Torna-ho a provar.';

  @override
  String get makeMainPhoto => 'Fes-la foto principal';

  @override
  String get toastMainPhoto => 'Ja és la teva foto principal';

  @override
  String get toastPhotoDeleted => 'Foto eliminada';

  @override
  String get toastPhotoDeleteError => 'No s\'ha pogut eliminar.';

  @override
  String get toastUploadingPhoto => 'Pujant la foto…';

  @override
  String get toastStoryPublished =>
      'Història publicada · a les 24 h passa a l\'arxiu';

  @override
  String get toastPhotoAdded => 'Foto afegida';

  @override
  String get toastPhotoUploadError => 'No s\'ha pogut pujar la foto.';

  @override
  String get toastCameraOpenError => 'No s\'ha pogut obrir la càmera.';

  @override
  String get toastPhotoTakeError => 'No s\'ha pogut fer la foto.';

  @override
  String get toastGalleryError => 'No s\'ha pogut obrir la galeria.';

  @override
  String get toastPublishError => 'No s\'ha pogut publicar la foto.';

  @override
  String get photoErrorSignIn => 'Has d\'iniciar la sessió.';

  @override
  String get photoErrorType =>
      'Aquest fitxer no és una foto (JPG, PNG o WebP).';

  @override
  String get photoErrorSize => 'La foto pesa massa (màxim 8 MB).';

  @override
  String get photoErrorOneTimeSize =>
      'La foto pesa massa per enviar-la com a veure una vegada.';

  @override
  String get photoErrorPermission => 'No tens permís per pujar aquesta foto.';

  @override
  String get storyMine => 'La teva història';

  @override
  String storyMineLeft(String left) {
    return 'La teva història · $left';
  }

  @override
  String get storyViewersHint => 'Vist per';

  @override
  String get storyViewersTitle => 'Vist per';

  @override
  String get storyViewersEmpty => 'Encara no l\'ha vist ningú.';

  @override
  String get storyLikesTitle => 'M\'agrada';

  @override
  String get storyLikesEmpty => 'Encara no li ha donat m\'agrada ningú.';

  @override
  String get storyStatsError =>
      'No s’ha pogut carregar. Torna-ho a provar més tard.';

  @override
  String get storyStatsNoAnswer =>
      'No ha arribat la llista. Comprova la connexió.';

  @override
  String get storyLikeGive => 'M\'agrada aquesta història';

  @override
  String get storyLikeRemove => 'Treu el m\'agrada d\'aquesta història';

  @override
  String get storyStatsSettings => 'Ajustos de la història';

  @override
  String get storyStatsForward => 'Reenvia';

  @override
  String get storyStatsSoon => 'Disponible aviat';

  @override
  String get storyStatsDeleteTitle => 'Vols esborrar aquesta història?';

  @override
  String get storyStatsDeleteBody =>
      'S\'esborra per sempre: desapareix del teu perfil i de qui encara no l\'hagi vista.';

  @override
  String get storyExpired => 'caducada';

  @override
  String storyLeftMinutes(int minutes) {
    return 'queden $minutes min';
  }

  @override
  String storyLeftHours(int hours) {
    return 'queden $hours h';
  }

  @override
  String storyReplyHint(String name) {
    return 'Respon a $name…';
  }

  @override
  String get storyReplyNeedsMood =>
      'Per escriure-li, primer us heu de connectar.';

  @override
  String get storyMenuReport => 'Denuncia aquesta història';

  @override
  String get storyMenuProfileOptions => 'Més opcions del perfil';

  @override
  String storyOpenProfile(String name) {
    return 'Veure el perfil de $name';
  }

  @override
  String get storyA11yMenu => 'Més opcions de la història';

  @override
  String get storyA11yClose => 'Tanca la història';

  @override
  String get toastReplySent => 'Resposta enviada';

  @override
  String get toastReplyError => 'No s\'ha pogut enviar la resposta.';

  @override
  String get agoNow => 'ara mateix';

  @override
  String agoMinutes(int minutes) {
    return 'fa $minutes min';
  }

  @override
  String agoHours(int hours) {
    return 'fa $hours h';
  }

  @override
  String get heartsTitle => 'Cors';

  @override
  String get heartsToday => 'cors avui';

  @override
  String get heartsTotal => 'totals';

  @override
  String get heartsEmptyTitle => 'Encara no tens cors';

  @override
  String get heartsEmptyBody =>
      'Apareixen quan algú te\'n envia un, amb el seu nom.';

  @override
  String get heartsAnonRow => 'Un cor d\'abans, sense nom';

  @override
  String heartsCountRow(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count cors',
      one: '1 cor',
    );
    return '$_temp0';
  }

  @override
  String heartsMoreRow(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count cors més',
      one: '1 cor més',
    );
    return '$_temp0';
  }

  @override
  String heartsNightSummary(String day) {
    return '$day a la nit';
  }

  @override
  String heartsBetween(String from, String to) {
    return 'entre les $from i les $to';
  }

  @override
  String heartsDayHeading(String day, int dayNumber, String month) {
    return '$day $dayNumber de $month';
  }

  @override
  String get toastHeartSent => 'Cor enviat!';

  @override
  String get toastHeartSentPlain => 'Cor enviat';

  @override
  String get toastHeartRemoved => 'Cor retirat';

  @override
  String get toastHeartError => 'No s\'ha pogut actualitzar el cor.';

  @override
  String get settingsTitle => 'Configuració';

  @override
  String get settingsSectionAccount => 'Compte';

  @override
  String get settingsSectionPrivacy => 'Privacitat';

  @override
  String get settingsSectionAbout => 'Sobre moodi';

  @override
  String get settingsNotifications => 'Notificacions';

  @override
  String get settingsBlockedUsers => 'Usuaris bloquejats';

  @override
  String get settingsHideProfile => 'Amaga el meu perfil';

  @override
  String get settingsHideProfileSubtitle =>
      'Ningú et veu a A prop i tu tampoc no veus ningú.';

  @override
  String get settingsShareLocation => 'Comparteix la ubicació';

  @override
  String get settingsShareLocationSubtitle =>
      'Imprescindible perquè A prop funcioni. Sempre activat.';

  @override
  String get settingsBluetooth => 'Detecta per Bluetooth';

  @override
  String get settingsBluetoothSubtitle =>
      'Dins d\'un local el GPS falla. El Bluetooth veu qui és amb tu de veritat. Sempre activat.';

  @override
  String get settingsLanguage => 'Idioma';

  @override
  String get settingsLanguageSystem => 'El del telèfon';

  @override
  String get settingsHelp => 'Ajuda i contacte';

  @override
  String get settingsSignOut => 'Tanca la sessió';

  @override
  String get settingsDeleteAccount => 'Elimina el compte';

  @override
  String settingsVersion(String version) {
    return 'moodi $version';
  }

  @override
  String get notifPrefsWhen => 'Avisa\'m quan';

  @override
  String get notifPrefsIncoming => 'Algú m\'envia una sol·licitud de mood';

  @override
  String get notifPrefsAccepted => 'Accepten la meva sol·licitud de mood';

  @override
  String get notifPrefsMessage => 'Rebo un missatge';

  @override
  String get notifPrefsExpiring => 'El meu mood està a punt de caducar';

  @override
  String get notifPrefsHow => 'Com';

  @override
  String get notifPrefsSound => 'So';

  @override
  String get notifPrefsVibration => 'Vibració';

  @override
  String get notifPrefsSchedule => 'Horari';

  @override
  String get notifPrefsDndDay => 'No molestar de dia';

  @override
  String get notifPrefsDndDaySubtitle =>
      'Sense avisos entre les 09:00 i les 19:00.';

  @override
  String get blockedNotice =>
      'No us veieu a A prop ni us podeu escriure. No saben que els has bloquejat.';

  @override
  String get blockedEmptyTitle => 'No has bloquejat ningú';

  @override
  String get blockedEmptyBody => 'Aquí apareixerà qui bloquegis.';

  @override
  String get blockedUnblock => 'Desbloqueja';

  @override
  String get deleteConfirmWord => 'ELIMINA';

  @override
  String get deleteTitle => 'Segur que vols eliminar el teu compte?';

  @override
  String get deleteSubtitle => 'Això no es pot desfer.';

  @override
  String get deleteBulletProfile =>
      'S\'esborren el teu perfil, la teva foto i els teus moods.';

  @override
  String get deleteBulletChats => 'S\'eliminen totes les teves converses.';

  @override
  String get deleteBulletFindable =>
      'Ningú no et podrà tornar a trobar amb aquest perfil.';

  @override
  String deletePrompt(String word) {
    return 'Escriu $word per confirmar';
  }

  @override
  String get deleteInputHint => 'Escriu-ho aquí';

  @override
  String get deleteReady => 'Fet. El botó de sota ja està actiu.';

  @override
  String get deleteNotReady => 'El botó s\'activa quan escrius la paraula.';

  @override
  String get deleteButton => 'Elimina el meu compte';

  @override
  String get legalTermsTitle => 'Termes i condicions';

  @override
  String get legalPrivacyTitle => 'Política de privacitat';

  @override
  String legalLastUpdated(String date) {
    return 'Última actualització: $date';
  }

  @override
  String get toastMoodUpdated => 'Mood actualitzat';

  @override
  String get toastMoodCleared => 'Mood desactivat';

  @override
  String get toastMoodSaveError => 'No s\'ha pogut desar el mood.';

  @override
  String get toastEstadoUpdated => 'Mood actualitzat';

  @override
  String get toastEstadoSaveError => 'No s’ha pogut desar el mood.';

  @override
  String get toastEstadoRemoveError => 'No s’ha pogut treure el mood.';

  @override
  String get toastRequestSent => 'Sol·licitud de mood enviada';

  @override
  String get toastRequestError => 'No s\'ha pogut enviar la sol·licitud.';

  @override
  String get toastRequestWithdrawn => 'Sol·licitud retirada';

  @override
  String get toastRequestWithdrawError =>
      'No s\'ha pogut retirar. Torna-ho a provar.';

  @override
  String get toastMessageSendError =>
      'No s\'ha pogut enviar. Torna-ho a provar.';

  @override
  String get toastMuted => 'Avisos silenciats';

  @override
  String get toastReportThanks => 'Gràcies. Ho revisarem.';

  @override
  String get toastReportError => 'No s\'ha pogut denunciar. Torna-ho a provar.';

  @override
  String toastBlocked(String name) {
    return 'Has bloquejat $name';
  }

  @override
  String get toastBlockError => 'No s\'ha pogut bloquejar. Torna-ho a provar.';

  @override
  String get toastUnblockError => 'No s\'ha pogut desbloquejar.';

  @override
  String get toastDeleteError => 'No s\'ha pogut eliminar. Torna-ho a provar.';

  @override
  String get toastHelp => 'Escriu-nos des del web';

  @override
  String get homeFeaturedMoods => 'Moods destacats';

  @override
  String get homeFeaturedLive => 'El que es porta a prop teu';

  @override
  String get homeFeaturedFallback => 'Per començar';

  @override
  String homeFeaturedCount(int count) {
    return '$count ara';
  }

  @override
  String get homeStoriesNear => 'Històries a prop teu';

  @override
  String get homeStoriesEmpty =>
      'Encara no ha publicat res ningú d\'aquí a prop.';

  @override
  String get homeStoriesA11yAdd => 'Publicar una història';

  @override
  String storyOnceA11y(String name) {
    return 'Història de veure un cop de $name';
  }

  @override
  String get storyOnceSeen => 'Vista';

  @override
  String get storyOnceOpenTitle => 'Es veu un cop';

  @override
  String storyOnceOpenBody(String name) {
    return 'És la història de $name i només es veu un cop: en obrir-la, es gasta.';
  }

  @override
  String get storyOnceOpenConfirm => 'Veure-la ara';

  @override
  String get storyOnceAlreadySeen => 'Aquesta història ja l\'has vista';

  @override
  String get storyOnceOpenError => 'No s\'ha pogut obrir. Potser ja no hi és.';

  @override
  String get storyPublishTitle => 'Publicar història';

  @override
  String get storyPublishNormal => 'Història normal';

  @override
  String get storyPublishNormalBody =>
      'Dura 24 h i es pot veure les vegades que vulguin.';

  @override
  String get storyPublishOnce => 'De veure un cop';

  @override
  String get storyPublishOnceBody =>
      'Cada persona l\'obre un cop i desapareix.';

  @override
  String get toastStoryOncePublished => 'Història de veure un cop publicada';

  @override
  String get createMoodTitle => 'Crea el teu mood';

  @override
  String get createMoodBody =>
      'Fes-te la teva bola a mida i posa-hi la teva frase. Ho veurà qui et tingui a prop, tal com ho escriguis.';

  @override
  String get createMoodPreview => 'Així es veurà';

  @override
  String get createMoodEmojiLabel => 'Emoji';

  @override
  String get createMoodEmojiHint =>
      'Toca\'n un de sota o escriu el teu amb el teclat.';

  @override
  String get createMoodEmojiError => 'Ha de ser un emoji, i només un.';

  @override
  String get createMoodTextLabel => 'El teu mood';

  @override
  String get createMoodTextHint => 'Com estàs avui';

  @override
  String createMoodTextCount(int count) {
    return 'Queden $count caràcters';
  }

  @override
  String get createMoodFamilyLabel => 'De quin mood penja';

  @override
  String get createMoodFamilyHelp =>
      'Un mood inventat no té color propi: hereta el del mood que triïs, i és el que decideix qui et troba quan filtra.';

  @override
  String get createMoodSave => 'Fer servir aquest mood';

  @override
  String get createMoodNeedsText =>
      'Escriu la teva frase per poder fer-lo servir.';

  @override
  String estadosCreateOwn(String texto) {
    return 'Crear «$texto»';
  }

  @override
  String get toastMoodPropioSet => 'El teu mood ja està posat';

  @override
  String get toastMoodPropioError =>
      'No s\'ha pogut desar el teu mood. Reintenta-ho.';

  @override
  String moodPeopleCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count persones amb aquest mood',
      one: '1 persona amb aquest mood',
    );
    return '$_temp0';
  }

  @override
  String get moodShortConocerGente => 'Conèixer';

  @override
  String get homeFeaturedUsed => 'els més usats';

  @override
  String get homeZoneMoods => 'Moods de la zona';

  @override
  String get archiveTitle => 'Arxiu d\'històries';

  @override
  String get archiveTabArchive => 'Arxiu';

  @override
  String get archiveTabLikes => 'M\'agrada';

  @override
  String get archiveTabCalendar => 'Calendari';

  @override
  String get archiveTabLocation => 'Ubicació';

  @override
  String get archiveEmpty =>
      'Aquí apareixeran les teves històries quan caduquin.';

  @override
  String get archiveEmptyNote =>
      'No cal marcar res: en caducar, totes les teves històries es guarden aquí.';

  @override
  String get archiveLikesEmpty =>
      'Encara no guardem els «m\'agrada» de les teves històries.';

  @override
  String get archiveLikesEmptyNote =>
      'Tan bon punt els comencem a comptar, aquí veuràs les històries amb més m\'agrada.';

  @override
  String get archiveLikesNone =>
      'Cap de les teves històries passades no té «m\'agrada» encara.';

  @override
  String get archiveLocationEmpty =>
      'Encara no guardem la ubicació de les teves històries.';

  @override
  String get archiveLocationNote =>
      'En publicar una història només es guarda la foto, la data i el mood: mai on eres.';

  @override
  String get archivePrivacy =>
      'Només tu pots veure el teu arxiu. Les teves històries caducades es guarden aquí de manera privada.';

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
  String get emojiTabEyes => 'Ulls';

  @override
  String get emojiTabMouth => 'Boca';

  @override
  String get emojiTabBackground => 'Fons';

  @override
  String get emojiTabExtras => 'Afegits';

  @override
  String get emoji3dTabCaras => 'Cares';

  @override
  String get emoji3dTabCorazones => 'Cors';

  @override
  String get emoji3dTabGestos => 'Gestos';

  @override
  String get emoji3dTabAnimales => 'Animals';

  @override
  String get emoji3dTabComida => 'Menjar';

  @override
  String get emoji3dTabFiesta => 'Festa';

  @override
  String get emoji3dTabCosas => 'Coses';

  @override
  String get emoji3dTabBola => 'Bola';

  @override
  String get emojiRandom => 'Sorprèn-me';

  @override
  String emojiExtrasHint(int count) {
    return 'Fins a $count alhora.';
  }

  @override
  String get misMoodsTitle => 'Els meus moods';

  @override
  String misMoodsCount(int count, int max) {
    return '$count de $max';
  }

  @override
  String get misMoodsSaveHint =>
      'Es desarà a Els meus moods per tornar-te’l a posar un altre dia.';

  @override
  String misMoodsFull(int count) {
    return 'Ja tens $count moods desats: esborra’n algun per desar aquest.';
  }

  @override
  String get misMoodsDelete => 'Esborrar';

  @override
  String get misMoodsDeleteTitle => 'Vols esborrar aquest mood?';

  @override
  String misMoodsDeleteBody(String texto) {
    return '«$texto» desapareixerà d’Els meus moods. El que portes posat ara no canvia.';
  }

  @override
  String get toastMiMoodDeleted => 'Mood esborrat';

  @override
  String get toastMiMoodError =>
      'No s’ha pogut desar a Els meus moods. Torna-ho a provar.';

  @override
  String get commonBack => 'Tornar';

  @override
  String get commonAdd => 'Afegir';

  @override
  String get storyEditorText => 'Text';

  @override
  String get storyEditorSticker => 'Stickers';

  @override
  String get storyEditorMusic => 'Música';

  @override
  String get storyEditorDraw => 'Dibuixar';

  @override
  String get storyEditorVeil => 'Vel';

  @override
  String get storyEditorDone => 'Fet';

  @override
  String get storyEditorCaption => 'Afegeix una descripció...';

  @override
  String get storyEditorSend => 'Comparteix';

  @override
  String get storyEditorAudience => 'La teva història';

  @override
  String get storyEditorFlattenError =>
      'No s\'han pogut enganxar els adornaments: es publica la foto tal com és.';

  @override
  String get storyLocationHint => 'On ets?';

  @override
  String get storyTextHint => 'Escriu alguna cosa';

  @override
  String get storyTextSize => 'Mida de lletra';

  @override
  String get storyTextColor => 'Color';

  @override
  String get storyTextAlign => 'Alineació';

  @override
  String get storyTextHighlight => 'Ressaltat';

  @override
  String get storyTextEffects => 'Efectes';

  @override
  String get storyTextEffectNone => 'Normal';

  @override
  String get storyTextEffectShadow => 'Ombra';

  @override
  String get storyTextEffectNeon => 'Neó';

  @override
  String get storyTextEffectOutline => 'Contorn';

  @override
  String get storyTextMention => 'Mencionar';

  @override
  String get storyTextLocation => 'Ubicació';

  @override
  String get musicTabForYou => 'Per a tu';

  @override
  String get musicTabTrending => 'Del moment';

  @override
  String get musicTabSaved => 'Desades';

  @override
  String get musicTabMoodi => 'De moodi';

  @override
  String get musicSave => 'Desa la cançó';

  @override
  String get musicUnsave => 'Treu de desades';

  @override
  String get musicSavedEmpty =>
      'Encara no has desat cap cançó. Toca el marcador per desar-ne una.';

  @override
  String get musicStickerNone => 'Sense sticker';

  @override
  String get musicStickerNoneHint => 'Sona, però no es veu';

  @override
  String get musicStickerVinyl => 'Vinil';

  @override
  String get musicStickerCover => 'Portada';

  @override
  String get musicStickerCard => 'Targeta';

  @override
  String get musicStickerLyrics => 'Només música';

  @override
  String get musicNone => 'Sense música';

  @override
  String get musicRestore => 'Posa música';

  @override
  String musicFragmentSeconds(int n) {
    return '$n segons';
  }

  @override
  String musicTrimHint(int desde, int hasta) {
    return 'Del segon $desde al $hasta';
  }

  @override
  String get musicCatalogOffline =>
      'El catàleg no respon: aquestes són les cançons de moodi.';

  @override
  String get musicCatalogCached =>
      'Sense connexió amb el catàleg: es mostra el darrer resultat desat.';

  @override
  String get highlightsEmpty =>
      'Aquí es queden les històries que destaquis: continuen al teu perfil encara que caduquin.';

  @override
  String get highlightNewScreenTitle => 'Afegir al contingut';

  @override
  String get highlightNextButton => 'Següent';

  @override
  String get highlightNoPastStories => 'Encara no has publicat cap història.';

  @override
  String get highlightPublishStory => 'Publicar una història';

  @override
  String get profileFollow => 'Segueix';

  @override
  String get profileUnfollow => 'Deixa de seguir';

  @override
  String get profileFollowRequested => 'Sol·licitat';

  @override
  String get profilePrivateLocked =>
      'Perfil privat. Segueix aquesta persona per veure el que publica.';

  @override
  String get settingsPrivateProfile => 'Perfil privat';

  @override
  String get settingsPrivateProfileSubtitle =>
      'Només qui et segueixi veurà les teves històries, els teus destacats i les teves fotos. El teu nom, la teva foto i el teu mood es continuen veient, i continues apareixent a A prop.';

  @override
  String get settingsFollowRequests => 'Sol·licituds per seguir-te';

  @override
  String get followRequestsTitle => 'Sol·licituds per seguir-te';

  @override
  String get followRequestsEmpty => 'No hi ha cap sol·licitud pendent.';

  @override
  String get followRequestAccept => 'Accepta';

  @override
  String get followRequestReject => 'Rebutja';

  @override
  String get toastFollowRequestSent =>
      'Sol·licitud enviada. T’avisarem quan contesti.';

  @override
  String get toastFollowError => 'No s’ha pogut fer. Torna-ho a provar.';

  @override
  String get settingsChatFollowersOnly => 'Només m’escriu qui em segueix';

  @override
  String get settingsChatFollowersOnlySubtitle =>
      'Qui et segueixi et podrà escriure directament, ho tinguis posat o no. Amb això posat, la resta no et podrà ni enviar una sol·licitud de mood; l’excepció són les persones que segueixes tu, perquè seguir algú ja és dir que t’interessa.';

  @override
  String get profileChatClosed =>
      'Aquesta persona només rep missatges de qui la segueix. Segueix-la i li podràs escriure directament.';

  @override
  String get personDirectNotice =>
      'La segueixes, així que li pots escriure directament.';

  @override
  String get coverPhotoTitle => 'Foto de la portada';

  @override
  String get coverAddOnTop => 'Afegir a sobre';

  @override
  String get coverAddButton => 'Afegir';

  @override
  String get coverHint =>
      'Arrossega per moure i apropa o gira amb la roda o els botons. El que hi ha dins del requadre és el que es veurà.';

  @override
  String get coverLayerBackground => 'Fons';

  @override
  String coverLayerOnTop(int n) {
    return 'A sobre $n';
  }

  @override
  String get coverRotate => 'Girar';

  @override
  String get coverCenter => 'Centrar';

  @override
  String get coverChange => 'Canviar';

  @override
  String get coverRemove => 'Treure';

  @override
  String get chatPreviewPhoto => 'Foto';

  @override
  String conversationModeTemporalNotice(String name) {
    return '$name ha activat el mode temporal. El que escriviu desapareix així que l\'altra persona ho llegeix.';
  }

  @override
  String conversationModeFixedNotice(String name) {
    return '$name ha tornat al mode fix. Els missatges nous es queden a la conversa.';
  }

  @override
  String get notifSomeone => 'Algú';

  @override
  String notifChatOpened(String name) {
    return '$name ha obert una conversa amb tu';
  }

  @override
  String notifMoodRequest(String name) {
    return '$name t\'ha enviat una sol·licitud de mood';
  }

  @override
  String notifMoodAccepted(String name) {
    return '$name ha acceptat la teva sol·licitud de mood';
  }

  @override
  String notifMoodAcceptedByMe(String name) {
    return 'Has acceptat la sol·licitud de mood de $name';
  }

  @override
  String notifMessageOnce(String name) {
    return '$name t\'ha enviat una foto per veure un cop';
  }

  @override
  String notifMessageTemporal(String name) {
    return '$name t\'ha enviat un missatge temporal';
  }

  @override
  String notifMessageVoice(String name) {
    return '$name t\'ha enviat una nota de veu';
  }

  @override
  String notifMessagePhoto(String name) {
    return '$name t\'ha enviat una foto';
  }

  @override
  String notifMessageText(String name, String text) {
    return '$name: $text';
  }

  @override
  String notifMoodExpired(String mood) {
    return 'El teu mood $mood ha caducat';
  }

  @override
  String get profileFollowers => 'Seguidors';

  @override
  String get profileFollowing => 'Seguits';

  @override
  String get profileLikes => 'M\'agrada';

  @override
  String get followsTitle => 'Seguidors i seguits';

  @override
  String get followsSearchHint => 'Cerca per nom';

  @override
  String get followsFollowersEmpty => 'Encara no et segueix ningú.';

  @override
  String get followsFollowingEmpty => 'Encara no segueixes ningú.';

  @override
  String get followsNoResults => 'Ningú amb aquest nom.';

  @override
  String get followsNotFollowingBack => 'No el segueixes';

  @override
  String get followsOnlyNotFollowingBack => 'Només els que no segueixes';

  @override
  String get discoverTitle => 'Descobreix persones';

  @override
  String get discoverRequestsSection => 'Sol·licituds de seguiment';

  @override
  String get discoverSeeAll => 'Ho vull veure tot';

  @override
  String get discoverConfirm => 'Confirma';

  @override
  String get discoverDelete => 'Elimina';

  @override
  String get discoverNoRequests => 'No tens cap sol·licitud pendent.';

  @override
  String get discoverSuggestionsSection => 'Suggeriments per a tu';

  @override
  String get discoverNoSuggestions =>
      'Encara no hi ha ningú per suggerir-te. Surt amb el teu mood posat i torna.';

  @override
  String get discoverDismiss => 'Descarta';

  @override
  String get discoverReasonFollowsYou => 'Et segueix';

  @override
  String get discoverReasonHeart => 'Li vas donar un cor';

  @override
  String get discoverReasonSameMoodNearby =>
      'A prop teu i amb el teu mateix mood';

  @override
  String get discoverReasonNearby => 'Us heu creuat a prop';

  @override
  String get discoverNearbyNow => 'A prop teu ara';

  @override
  String get discoverSameMoodNow => 'Amb el teu mateix mood';

  @override
  String discoverRequestedAgo(String cuando) {
    return 't’ho va demanar $cuando';
  }

  @override
  String get discoverFollowRequestError => 'No s’ha pogut, torna-ho a provar.';

  @override
  String get discoverDismissError => 'No s’ha pogut descartar.';

  @override
  String agoDays(int days) {
    return 'fa $days d';
  }

  @override
  String agoWeeks(int weeks) {
    return 'fa $weeks set';
  }

  @override
  String get notificationsLast7Days => 'Últims 7 dies';

  @override
  String get notificationsLast30Days => 'Últims 30 dies';

  @override
  String get notificationsOlder => 'Més antics';

  @override
  String notificationsFollowRequestsSummary(String name, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$name i $count persones més',
      one: '$name i 1 persona més',
      zero: '$name',
    );
    return '$_temp0';
  }

  @override
  String notificationsFollowRequestsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count persones volen seguir-te',
      one: '1 persona vol seguir-te',
    );
    return '$_temp0';
  }

  @override
  String get settingsAgeRange => 'A quines edats surts';

  @override
  String get settingsAgeRangeHelp =>
      'Només et veurà a A prop qui tingui una edat dins d’aquesta franja. No canvia qui veus tu.';

  @override
  String get settingsAgeRangeAll => 'Sense filtrar: et veu tothom';

  @override
  String settingsAgeRangeSpan(int from, int to) {
    return 'Des de $from fins a $to';
  }

  @override
  String settingsAgeRangeSpanUp(int from, int to) {
    return 'Des de $from fins a $to i més';
  }

  @override
  String settingsAgeRangeShortUp(int from, int to) {
    return '$from – $to i més';
  }

  @override
  String get settingsAgeRangeMinNote =>
      'Menys de 18 no: qui té de 14 a 17 anys és en un espai a part i no es creua amb els adults.';

  @override
  String get settingsAgeRangeMinorFixed =>
      'Com que tens menys de 18 anys, ets a l’espai de 14 a 17 anys: només et veu gent d’aquesta edat i només veus gent d’aquesta edat. No es pot canviar. En fer 18 anys passaràs al dels adults.';

  @override
  String get moodSoloAdultos =>
      'A l’espai de 14 a 17 anys no es poden posar moods de festa ni textos que parlin d’alcohol.';

  @override
  String get profileUnder14 =>
      'Per fer servir moodi has de tenir com a mínim 14 anys.';

  @override
  String get profileMinorNotice =>
      'Com que tens menys de 18 anys, entraràs a l’espai de 14 a 17 anys, separat del dels adults, i amb el perfil privat per defecte. Et recomanem parlar-ne amb la teva mare, pare o tutor.';

  @override
  String get toastSaved => 'Desat.';

  @override
  String get toastSaveError => 'No s’ha pogut desar.';

  @override
  String homeMoodActiveUntil(String time) {
    return 'actiu fins a les $time';
  }

  @override
  String get homeChangeMood => 'Canviar mood';

  @override
  String get chooseMoodTitle => 'Tria el teu mood';

  @override
  String chooseMoodSubtitle(int count) {
    return '$count moods · o crea el teu';
  }

  @override
  String get chooseMoodCreateTitle => 'Crea el teu mood';

  @override
  String get chooseMoodCreateBody => 'Posa-li nom, emoji i color';

  @override
  String chooseMoodPeopleNearby(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count persones a prop',
      one: '1 persona a prop',
      zero: 'Encara ningú a prop',
    );
    return '$_temp0';
  }

  @override
  String chooseMoodSave(String name) {
    return 'Desa «$name»';
  }

  @override
  String get chooseMoodResults => 'Resultats';

  @override
  String get chooseMoodNoResults => 'Res amb aquest nom. El pots crear tu.';

  @override
  String notificationsMessageCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count missatges',
      one: '1 missatge',
    );
    return '$_temp0';
  }

  @override
  String get homeSearchPeople => 'Cerca persones';

  @override
  String get searchPeopleScope => 'Entre la gent que tens a prop ara';

  @override
  String get searchPeopleEmpty => 'Ningú amb aquest nom per aquí.';

  @override
  String get searchPeopleHint => 'Escriu un nom per cercar.';

  @override
  String notificationsGroupCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count avisos',
      one: '1 avís',
    );
    return '$_temp0';
  }

  @override
  String get personNoContentTitle => 'Encara no ha publicat res';

  @override
  String get cameraPickInstead => 'Pots triar una foto que ja tinguis.';

  @override
  String get searchPeopleTooMany => 'Massa cerques seguides. Espera un moment.';

  @override
  String get musicTabAll => 'Totes';

  @override
  String get musicGenreLofi => 'Lo-fi';

  @override
  String get musicGenreDance => 'Dance';

  @override
  String get musicGenreChill => 'Chill';

  @override
  String get musicGenreAmbient => 'Ambient';

  @override
  String get musicGenrePiano => 'Piano';

  @override
  String get musicGenreClassical => 'Clàssica';

  @override
  String get musicGenreElectronic => 'Electrònica';

  @override
  String get musicGenreJazz => 'Jazz';

  @override
  String get musicGenreRock => 'Rock';

  @override
  String get musicGenreUrban => 'Urbà';

  @override
  String get musicGenreParty => 'Festa';

  @override
  String get musicGenreCinematic => 'Cinema';

  @override
  String get musicGenreAcoustic => 'Acústica';

  @override
  String get musicGenreWorld => 'Món';

  @override
  String get musicMoodCalm => 'Tranquil';

  @override
  String get musicMoodHappy => 'Alegre';

  @override
  String get musicMoodGroovy => 'Marxós';

  @override
  String get musicMoodIntense => 'Intens';

  @override
  String get musicMoodDark => 'Fosc';

  @override
  String get musicMoodMysterious => 'Misteriós';

  @override
  String get highlightEditAction => 'Edita aquesta destacada';

  @override
  String heartsFromRow(String name) {
    return '$name t\'ha donat un cor';
  }

  @override
  String heartsLegacyRow(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count d\'abans, sense nom',
      one: '1 d\'abans, sense nom',
    );
    return '$_temp0';
  }

  @override
  String get arrobaLabel => 'El teu identificador';

  @override
  String get arrobaHint => 'elteunom';

  @override
  String get arrobaAyuda =>
      'És únic a moodi i serveix perquè et trobin sense confusions. Lletres, números, punt i guió baix.';

  @override
  String get arrobaLibre => 'Lliure. És com et trobaran, i no es repeteix.';

  @override
  String get arrobaCogida => 'Ja el té una altra persona';

  @override
  String get arrobaComprobando => 'Comprovant…';

  @override
  String arrobaFalloCorta(int min) {
    return 'Com a mínim $min caràcters';
  }

  @override
  String arrobaFalloLarga(int max) {
    return 'Com a màxim $max caràcters';
  }

  @override
  String get arrobaFalloCaracter =>
      'Només lletres sense accent, números, punt i guió baix';

  @override
  String get arrobaFalloEmpiezaMal => 'Ha de començar per una lletra';

  @override
  String get arrobaFalloTerminaMal => 'No pot acabar en punt ni en guió baix';

  @override
  String get arrobaFalloDobleSeparador =>
      'Sense dos punts ni dos guions seguits';

  @override
  String get arrobaFalloReservada => 'Aquest identificador està reservat';

  @override
  String get arrobaErrorRed => 'No s\'ha pogut comprovar. Torna-ho a provar.';

  @override
  String arrobaEspera(int dias) {
    return 'El podràs canviar d\'aquí a $dias dies.';
  }

  @override
  String get arrobaTuya => 'Aquest ja és el teu';

  @override
  String get chatRequestsLink => 'Sol·licituds';

  @override
  String get chatRequestsTitle => 'Sol·licituds de xat';

  @override
  String get chatRequestsEmptyTitle => 'Encara no hi ha sol·licituds de xat';

  @override
  String get chatRequestsEmptyBody =>
      'Quan algú vulgui parlar amb tu, la seva sol·licitud apareixerà aquí. A Configuració pots triar qui te les pot enviar.';

  @override
  String get cameraRecordingSound => 'Gravant so';

  @override
  String get cameraFlash => 'Flaix';

  @override
  String get moderacionBloqueo =>
      'Aquest mood no es pot publicar. Escriu-lo d\'una altra manera: el llegirà gent que no et coneix.';

  @override
  String get moderacionGrave =>
      'Aquest mood va contra les normes de moodi i no es pot publicar.';

  @override
  String get moderacionEscribiendo => 'Així no el podràs publicar.';

  @override
  String get moderacionRetirado =>
      'Hem retirat el teu mood perquè no complia les normes. En pots posar un altre quan vulguis.';

  @override
  String get emojiTabShape => 'Forma';

  @override
  String get emojiPreviewMap => 'Així es veu al mapa';

  @override
  String get moderacionNombreRetirado =>
      'Hem retirat el teu nom perquè no complia les normes. Tria\'n un altre per continuar.';

  @override
  String get moderacionRetiradoDenuncia =>
      'Diverses persones han denunciat el teu mood i l\'hem retirat. Si creus que és un error, pots reclamar-ho.';

  @override
  String get moderacionReclamar => 'Reclamar';

  @override
  String moderacionReclamaOk(int dias) {
    return 'T\'hem tornat el teu mood. Ningú no el podrà tornar a denunciar en $dias dies.';
  }

  @override
  String get moderacionReclamaNo => 'Aquest mood no es pot publicar igualment.';

  @override
  String get moderacionDenunciarMood => 'Denunciar aquest mood';

  @override
  String get moderacionDenunciaEnviada => 'Gràcies. Ho mirarem.';

  @override
  String get arrobaMasTarde => 'Més tard';

  @override
  String notifTagged(String name) {
    return '$name t’ha etiquetat a la seva història';
  }

  @override
  String get musicMomentParty => 'Festa';

  @override
  String get musicMomentChill => 'Chill';

  @override
  String get musicMomentSummer => 'Estiu';

  @override
  String get musicMomentMelancholy => 'Malenconia';

  @override
  String get musicMomentEnergy => 'Energia';

  @override
  String get musicMomentCinema => 'De pel·li';

  @override
  String get storyTagPeople => 'Etiquetar';

  @override
  String get storyTagTitle => 'Etiquetar algú';

  @override
  String get storyTagSearch => 'Cercar';

  @override
  String get storyTagNobody => 'Encara no segueixes ningú que et segueixi.';

  @override
  String get storyTagNoMatch => 'Ningú amb aquest nom.';

  @override
  String get storyTagLoadError => 'No s’ha pogut carregar la llista.';

  @override
  String storyTagFull(int max) {
    return 'Com a màxim $max persones.';
  }

  @override
  String storyTagWithOne(String name) {
    return 'amb $name';
  }

  @override
  String storyTagWithMore(String name, int count) {
    return 'amb $name i $count més';
  }

  @override
  String get storyTagRemoveMe => 'Treure’m d’aquesta història';

  @override
  String get storyTagRemovedMe => 'Ja no surts en aquesta història';

  @override
  String get storyTagOpenStory => 'Veure la història';

  @override
  String musicCatalogCredit(int tracks, int artists) {
    return '$tracks pistes de $artists artistes · domini públic i CC-BY, ús comercial permès';
  }

  @override
  String storyMusicMenuItem(String title) {
    return 'Música: $title';
  }

  @override
  String get storyMusicTitle => 'Música d’aquesta història';

  @override
  String get chooseMoodAllMoods => 'Tots els moods';

  @override
  String get sectionHighlightsShort => 'Destacades';

  @override
  String get storyEditorMute => 'Silenciar el so';

  @override
  String get storyEditorUnmute => 'Tornar el so';

  @override
  String get storyEditorMusicMutes => 'Amb música, el so del vídeo s\'apaga';

  @override
  String get profileEditAction => 'EDITA';

  @override
  String get profileBackgroundEdit => 'Canviar el teu fons';

  @override
  String get profileBackgroundTitle => 'El fons del teu perfil';

  @override
  String get profileBackgroundColor => 'Triar un color';

  @override
  String get profileBackgroundPhoto => 'Posar una foto';

  @override
  String get profileBackgroundPhotoChange => 'Canviar la foto';

  @override
  String get profileBackgroundPhotoRemove => 'Treure la foto';

  @override
  String get profileBackgroundUploading => 'Pujant la foto…';

  @override
  String get profileFondoFrame => 'Enquadra la teva foto';

  @override
  String get profileFondoHint =>
      'Arrossega la foto per col·locar-la i fes servir la barra per apropar-la';

  @override
  String get profileFondoReset => 'Centrar';

  @override
  String get profilePhotoChange => 'Canviar la teva foto';

  @override
  String get profileEmptyStoriesCta => 'Publica la teva primera historia';

  @override
  String get moderacionDenunciaQuePasa =>
      'Si tres persones diferents el denuncien, se li retira el mood i res més: no se\'l bloqueja ni se l\'expulsa, i podrà reclamar-ho si va ser un error.';

  @override
  String get moderacionDenunciaConfirmar => 'Denunciar el mood';

  @override
  String notifGrupoInvitacion(String quien, String nombre) {
    return '$quien t\'ha convidat a $nombre';
  }

  @override
  String notifGrupoMensaje(String quien, String nombre, String extracto) {
    return '$quien a $nombre: $extracto';
  }

  @override
  String notifGrupoMensajeMas(int n) {
    return 'i $n més';
  }

  @override
  String notifGrupoUnido(String quien, String nombre) {
    return '$quien s\'ha unit a $nombre';
  }

  @override
  String notifGrupoExpulsado(String nombre) {
    return 'Ja no ets a $nombre';
  }

  @override
  String notifGrupoAdmin(String nombre) {
    return 'Ara administres $nombre';
  }

  @override
  String notifGrupoMando(String nombre) {
    return '$nombre és teu: qui el va crear ha marxat';
  }

  @override
  String get resumenMesTitle => 'El teu mes';

  @override
  String nearbyA11yOpenProfileToFollow(String name) {
    return 'Obre el perfil de $name per poder escriure-li';
  }

  @override
  String get shareNoWay => 'Aquí no es pot compartir la targeta';

  @override
  String get resumenTituloCorto => 'El teu mes';

  @override
  String resumenTuMes(String mes) {
    return 'El teu $mes';
  }

  @override
  String get resumenPortadaPie => 'Així va anar';

  @override
  String get resumenHoraTitulo => 'Les teves nits comencen a les';

  @override
  String get resumenFraseTitulo => 'El que més vas escriure';

  @override
  String resumenFraseVeces(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n nits',
      one: 'Una nit',
    );
    return '$_temp0';
  }

  @override
  String get resumenNocheTitulo => 'La teva nit més llarga';

  @override
  String resumenNocheCosas(int n) {
    return '$n coses en una sola nit';
  }

  @override
  String get resumenCorazonesTitulo => 'Cors que et van donar';

  @override
  String get resumenCorazonesPie => 'I encara no saps de qui';

  @override
  String get resumenMoodTitulo => 'El teu mood del mes';

  @override
  String resumenMoodVeces(int n) {
    return '$n vegades';
  }

  @override
  String get resumenSinTitulo => 'Aquest mes no hi ha resum';

  @override
  String get resumenSinPie => 'Surt, i el que ve sí.';

  @override
  String get resumenCompartir => 'Compartir';

  @override
  String get resumenCambiarMusica => 'Una altra cançó';

  @override
  String get resumenCargando => 'Muntant el teu mes…';

  @override
  String get signupEmailTitle => 'Confirma el teu correu';

  @override
  String get signupEmailBody =>
      'Obre\'l i entres tot sol, sense tornar aquí. Sense confirmar-lo no et podríem tornar el compte si perds la contrasenya.';

  @override
  String get signupEmailSentTo => 'T\'hem enviat l\'enllaç a';

  @override
  String get signupEmailWrong =>
      'Si està mal escrit, [[cambiar]]. Mira també a la brossa.';

  @override
  String get signupEmailChangeLink => 'canvia\'l';

  @override
  String get signupEmailWaiting => 'Esperant que obris l\'enllaç…';

  @override
  String get signupEmailNotArrived => 'No t\'ha arribat?';

  @override
  String get signupEmailResend => 'Torna\'l a enviar';

  @override
  String get signupEmailResent =>
      'Te l\'hem tornat a enviar. Mira també a la brossa.';

  @override
  String get signupEmailConfirmed => 'Confirmat';

  @override
  String signupStepOf(int paso, int total) {
    return '$paso de $total';
  }

  @override
  String get signupWhoTitle => 'Qui ets?';

  @override
  String get signupWhoSubtitle =>
      'El just per existir a moodi. La foto i el que vulguis explicar es posen a dins.';

  @override
  String get signupChangeEmailTitle => 'Canviar l\'adreça';

  @override
  String get signupChangeEmailBody =>
      'Tornem a començar: aquest compte encara no està confirmat, així que no hi ha res a perdre. Hauràs d\'escriure el correu bo i triar la contrasenya un altre cop.';

  @override
  String get signupChangeEmailCta => 'Començar de nou';

  @override
  String get signupChangeEmailFailed =>
      'No s\'ha pogut. Surt amb la fletxa de dalt i crea el compte amb el correu bo.';

  @override
  String get feedbackTitle => 'Envia comentaris';

  @override
  String get feedbackSubtitle =>
      'Explica\'ns què milloraries o què no funciona. Ho llegim nosaltres, sense sortir de l\'app.';

  @override
  String get feedbackHint => 'Escriu aquí els teus comentaris…';

  @override
  String get feedbackSend => 'Envia';

  @override
  String get toastFeedbackThanks => 'Gràcies pels teus comentaris.';

  @override
  String get toastFeedbackError => 'No s\'ha pogut enviar. Torna-ho a provar.';
}
