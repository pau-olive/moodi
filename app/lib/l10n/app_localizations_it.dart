// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Italian (`it`).
class AppLocalizationsIt extends AppLocalizations {
  AppLocalizationsIt([String locale = 'it']) : super(locale);

  @override
  String get appTitle => 'moodi';

  @override
  String splashError(String error) {
    return 'Non è stato possibile avviare.\n$error';
  }

  @override
  String get commonCancel => 'Annulla';

  @override
  String get commonAccept => 'Accetta';

  @override
  String get commonIgnore => 'Ignora';

  @override
  String get commonSave => 'Salva modifiche';

  @override
  String get commonSendMessage => 'Invia un messaggio';

  @override
  String get commonDelete => 'Elimina';

  @override
  String get commonClose => 'Chiudi';

  @override
  String commonMeters(int meters) {
    return '$meters m';
  }

  @override
  String get navHome => 'Home';

  @override
  String get navNearby => 'Vicino';

  @override
  String get navChats => 'Chat';

  @override
  String get navProfile => 'Profilo';

  @override
  String get weekdayMonday => 'Lunedì';

  @override
  String get weekdayTuesday => 'Martedì';

  @override
  String get weekdayWednesday => 'Mercoledì';

  @override
  String get weekdayThursday => 'Giovedì';

  @override
  String get weekdayFriday => 'Venerdì';

  @override
  String get weekdaySaturday => 'Sabato';

  @override
  String get weekdaySunday => 'Domenica';

  @override
  String get monthJanuary => 'gennaio';

  @override
  String get monthFebruary => 'febbraio';

  @override
  String get monthMarch => 'marzo';

  @override
  String get monthApril => 'aprile';

  @override
  String get monthMay => 'maggio';

  @override
  String get monthJune => 'giugno';

  @override
  String get monthJuly => 'luglio';

  @override
  String get monthAugust => 'agosto';

  @override
  String get monthSeptember => 'settembre';

  @override
  String get monthOctober => 'ottobre';

  @override
  String get monthNovember => 'novembre';

  @override
  String get monthDecember => 'dicembre';

  @override
  String get moodConocerGente => 'Voglio conoscere gente';

  @override
  String get moodFiesta => 'Festa';

  @override
  String get moodBuenRollo => 'Buon umore';

  @override
  String get moodAfter => 'After';

  @override
  String get moodRelax => 'Relax';

  @override
  String get moodNoMolestar => 'Non disturbare';

  @override
  String get moodNone => 'Senza mood';

  @override
  String get extraMoodConAmigos => 'Con i miei amici';

  @override
  String get extraMoodCumple => 'Compleanno';

  @override
  String get extraMoodSoloMirando => 'Solo guardo';

  @override
  String get extraMoodMeVoy => 'Vado via a breve';

  @override
  String get extraMoodFotos => 'Sto facendo foto';

  @override
  String distanceBucketShort(int meters) {
    return 'a $meters m';
  }

  @override
  String distanceBucketLong(int meters) {
    return 'A meno di $meters m';
  }

  @override
  String get distanceHereShort => 'qui';

  @override
  String get distanceHereLong => 'Proprio qui';

  @override
  String get activityNow => 'Attiva adesso';

  @override
  String get activityWhileAgo => 'Attiva poco fa';

  @override
  String activityMinutesAgo(int minutes) {
    String _temp0 = intl.Intl.pluralLogic(
      minutes,
      locale: localeName,
      other: 'Attiva $minutes min fa',
      one: 'Attiva 1 min fa',
    );
    return '$_temp0';
  }

  @override
  String activityHoursAgo(int hours) {
    String _temp0 = intl.Intl.pluralLogic(
      hours,
      locale: localeName,
      other: 'Attiva $hours h fa',
      one: 'Attiva 1 h fa',
    );
    return '$_temp0';
  }

  @override
  String get welcomeTagline => 'Scopri chi è nel tuo stesso mood.';

  @override
  String get welcomeContinueApple => 'Continua con Apple';

  @override
  String get welcomeContinueGoogle => 'Continua con Google';

  @override
  String get welcomeSignInError => 'Accesso non riuscito.';

  @override
  String get welcomeLegalNotice =>
      'Continuando accetti i [[terms]] e la [[privacy]].';

  @override
  String get legalTermsLink => 'Termini';

  @override
  String get legalPrivacyLink => 'Informativa sulla privacy';

  @override
  String get profileCreateTitle => 'Crea il tuo profilo';

  @override
  String get profileCreateSubtitle => 'Veloce. In 30 secondi sei dentro.';

  @override
  String get profilePhotoPlaceholder => 'foto';

  @override
  String get profileNameHint => 'Il tuo nome';

  @override
  String get profileBirthDateHint => 'Data di nascita';

  @override
  String get profileBirthDateHelp => 'Data di nascita';

  @override
  String get profileBioHint => 'La tua descrizione';

  @override
  String get profileBioHelp => 'Questa la vede chi ti trova.';

  @override
  String get profileConsentNotice => 'Accetto i [[terms]] e la [[privacy]].';

  @override
  String get profileCreateSubmit => 'Entra';

  @override
  String get profileCreateError => 'Non è stato possibile creare il profilo.';

  @override
  String get profileSwitchAccount => 'Entra con un altro account';

  @override
  String profileMissing(String campos) {
    return 'Ti manca: $campos';
  }

  @override
  String get profileConsentShort => 'accettare i Termini';

  @override
  String get profilePhoneHint => 'Il tuo telefono (facoltativo)';

  @override
  String get profilePhoneHelp =>
      'Ci serve per avvisarti se c\'è un problema con il tuo account. Non compare nel tuo profilo e non lo vede nessun altro.';

  @override
  String get profilePhoneInvalid =>
      'Questo numero non corrisponde al paese scelto.';

  @override
  String get profileNameFromProvider =>
      'L\'abbiamo preso dal tuo account. Cambialo se vuoi.';

  @override
  String profileSignedInAs(String email) {
    return 'Accedi con $email';
  }

  @override
  String get phoneCountryTitle => 'Prefisso del paese';

  @override
  String get phoneCountrySearch => 'Cerca un paese o un prefisso';

  @override
  String get locationTitle => 'Trova gente vicino a te';

  @override
  String get locationBody =>
      'Usiamo la tua posizione solo per ordinare chi ti sta vicino. Non mostriamo mai a nessuno la tua posizione esatta.';

  @override
  String get locationAllow => 'Consenti la posizione';

  @override
  String get locationHint =>
      'Senza posizione attiva non vedi nessuno e nessuno vede te.';

  @override
  String get locationDenied =>
      'Senza posizione non puoi vedere nessuno. Attivala nelle impostazioni del browser.';

  @override
  String get notifPrimingTitle => 'Scoprilo sul momento';

  @override
  String get notifPrimingBody =>
      'Ti avvisiamo solo quando qualcuno ti dà un cuore, ti manda una richiesta di mood, la accetta o ti scrive. Nient\'altro.';

  @override
  String get notifPrimingAllow => 'Attiva gli avvisi';

  @override
  String get notifPrimingSkip => 'Preferisco guardare io';

  @override
  String homeGreeting(String name) {
    return 'Ciao, $name';
  }

  @override
  String get homeQuestion => 'Qual è il tuo mood?';

  @override
  String get homeChooseState => 'Scegli il tuo mood';

  @override
  String homeMoodUntil(String time) {
    return '· fino alle $time';
  }

  @override
  String get homeSearchMoods => 'Cerca mood';

  @override
  String get homeMoreMoods => 'Altri mood';

  @override
  String get homeMoodOther => '+ Altro';

  @override
  String get homeNearYou => 'Vicino a te';

  @override
  String get homeDndNotice =>
      'Non compari per gli altri finché sei su Non disturbare.';

  @override
  String get homeStatPeople => 'persone';

  @override
  String get homeStatSameMood => 'col tuo mood';

  @override
  String get homeStatBirthdays => 'compleanni';

  @override
  String get homeStatAfters => 'after';

  @override
  String homePillNoMood(String day, String time) {
    return '$day · ancora senza mood · hai tempo fino alle $time per sceglierlo';
  }

  @override
  String get homeNoMoodTitle => 'Inizia la giornata col tuo mood';

  @override
  String get homeNoMoodBody =>
      'Ogni giorno riparti da zero. Scegli come stai oggi e torni a comparire per chi ha il tuo stesso piano.';

  @override
  String homeLockedTitle(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count persone a meno di 500 m',
      one: '1 persona a meno di 500 m',
      zero: 'C\'è gente a meno di 500 m',
    );
    return '$_temp0';
  }

  @override
  String get homeLockedBody =>
      'Scegli il tuo mood per vederle. Finché non ce l\'hai, nemmeno tu compari.';

  @override
  String homeLockedWaiting(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'E $count richieste di mood in attesa che tu scelga',
      one: 'E 1 richiesta di mood in attesa che tu scelga',
    );
    return '$_temp0';
  }

  @override
  String get homeNoLocationTitle => 'Manca la tua posizione';

  @override
  String get homeNoLocationBody =>
      'Senza di essa non possiamo dirti chi c\'è a meno di 500 m.';

  @override
  String get estadosSheetTitle => 'Mood';

  @override
  String estadosSheetCount(int shown) {
    return '$shown risultati';
  }

  @override
  String get estadosSearchHint => 'Cerca un mood';

  @override
  String get estadosEmptyTitle => 'Nessun risultato';

  @override
  String get estadosEmptyBody => 'Prova con un\'altra parola.';

  @override
  String get notificationsTitle => 'Avvisi';

  @override
  String get notificationsMarkRead => 'Segna come letti';

  @override
  String get notificationsEmptyTitle => 'Ancora nessun avviso';

  @override
  String get notificationsEmptyBody =>
      'Qui vedrai chi ti dà un cuore e chi ti manda una richiesta di mood.';

  @override
  String get notificationsToday => 'Oggi';

  @override
  String get notificationsEarlier => 'Ieri';

  @override
  String get notificationsView => 'Vedi';

  @override
  String get nearbyTitle => 'Vicino a te';

  @override
  String get nearbyTabList => 'Lista';

  @override
  String get nearbyTabRadar => 'Radar';

  @override
  String get nearbySearching => 'Sto cercando…';

  @override
  String nearbyCount(int count, int meters) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count persone a meno di $meters m',
      one: '1 persona a meno di $meters m',
      zero: 'Nessuno a meno di $meters m',
    );
    return '$_temp0';
  }

  @override
  String nearbyViaBleSuffix(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: ' · $count via Bluetooth',
      one: ' · 1 via Bluetooth',
    );
    return '$_temp0';
  }

  @override
  String get nearbyDemoLocation =>
      'Posizione di riferimento della beta (Barcellona): il browser non ha potuto darci la tua.';

  @override
  String get nearbyEmptyTitle => 'Ancora nessuno qui vicino';

  @override
  String get nearbyNoMoodTitle => 'Senza mood non vedi nessuno';

  @override
  String get nearbyNoMoodCta => 'Scegli il mio mood';

  @override
  String get nearbyEmptyBody => 'Torna quando esci';

  @override
  String get nearbyEmptyCta => 'Condividi moodi';

  @override
  String get nearbyEmptyFilteredTitle => 'Nessuno rientra nel filtro';

  @override
  String get nearbyEmptyFilteredBody => 'Prova ad allargarlo';

  @override
  String nearbyA11ySendRequest(String name) {
    return 'Invia una richiesta di mood a $name';
  }

  @override
  String nearbyA11yRequestSent(String name) {
    return 'Richiesta di mood inviata a $name. Vedi lo stato';
  }

  @override
  String nearbyA11yHeartGive(String name) {
    return 'Dai un cuore a $name';
  }

  @override
  String nearbyA11yHeartRemove(String name) {
    return 'Togli il cuore a $name';
  }

  @override
  String get radarYou => 'Tu';

  @override
  String get radarScopeNear => 'Vicino';

  @override
  String get radarScopeFar => 'Intorno';

  @override
  String get radarFarNote =>
      'Oltre i tuoi 500 m si vede solo l\'atmosfera: quanta gente c\'è per zone e con che mood. Senza nomi, senza foto e senza poter scrivere.';

  @override
  String get radarFarEmpty =>
      'Qui non c\'è abbastanza gente per mostrare niente senza indicare nessuno.';

  @override
  String radarFarCount(int count) {
    return '$count+';
  }

  @override
  String radarFarRing(int meters) {
    return 'Fino a $meters m';
  }

  @override
  String get nearbyTabMap => 'Mappa';

  @override
  String get mapNorth => 'N';

  @override
  String mapRingKm(int km) {
    return '$km km';
  }

  @override
  String get mapLegendNear => 'Vicino · si apre la scheda';

  @override
  String get mapLegendFar => 'Lontano · solo l\'atmosfera';

  @override
  String get mapFarTapNote =>
      'Lì non c\'è nessuna scheda da aprire: oltre i tuoi 500 m si vede solo l\'atmosfera, senza nomi né distanze.';

  @override
  String get mapCoarseNote =>
      'Oltre i tuoi 500 m la posizione è approssimativa: viene arrotondata a una zona di 250 m, mai il punto esatto di nessuno.';

  @override
  String get mapRecenter => 'Torna alla mia posizione';

  @override
  String get mapZoomIn => 'Ingrandisci';

  @override
  String get mapZoomOut => 'Riduci';

  @override
  String get mapA11yYou => 'Tu, qui';

  @override
  String mapA11yAmbiente(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count persone in questa zona. Senza identità: toccalo per vedere i loro mood.',
      one:
          'Qualcuno in questa zona. Senza identità: toccalo per vedere il suo mood.',
    );
    return '$_temp0';
  }

  @override
  String get mapA11yMap => 'Mappa della zona';

  @override
  String mapA11yPerson(String name) {
    return 'Vedi la scheda di $name';
  }

  @override
  String mapA11yZone(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Zona con $count persone o più. Senza identità: toccala per vedere i loro mood.',
      one:
          'Zona con 1 persona o più. Senza identità: toccala per vedere il suo mood.',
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
      other: 'Filtra · $count attivi',
      one: 'Filtra · 1 attivo',
    );
    return '$_temp0';
  }

  @override
  String get filterReset => 'Reimposta';

  @override
  String get filterClear => 'Togli i filtri';

  @override
  String filterActiveCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count filtri attivi',
      one: '1 filtro attivo',
    );
    return '$_temp0';
  }

  @override
  String get filterSectionMood => 'Mood';

  @override
  String get filterSectionDistance => 'Distanza';

  @override
  String get filterDistanceNote =>
      'moodi non dice mai a quanti metri esatti si trova nessuno: solo la fascia.';

  @override
  String get filterSectionAge => 'Età';

  @override
  String get filterSectionActivity => 'Attività';

  @override
  String get filterAll => 'Tutti';

  @override
  String get filterSameMood => 'Solo col mio stesso mood';

  @override
  String get filterOnlyWithMood => 'Solo con un mood attivo';

  @override
  String get filterOnlyWithMoodSubtitle =>
      'Nasconde chi non ha scelto un mood o a cui è scaduto';

  @override
  String filterAgeOpen(int age) {
    return '$age+';
  }

  @override
  String get filterAgeNoMin => 'Senza minimo';

  @override
  String filterAgeRange(String min, String max) {
    return '$min – $max';
  }

  @override
  String filterShow(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Vedi $count persone',
      one: 'Vedi 1 persona',
    );
    return '$_temp0';
  }

  @override
  String get filterShowNone => 'Nessuno rientra';

  @override
  String get activityWindowAny => 'Qualsiasi';

  @override
  String get activityWindowNow => 'Proprio adesso';

  @override
  String get activityWindowHour => 'Ultima ora';

  @override
  String get activityWindowToday => 'Oggi';

  @override
  String personNameAge(String name, int age) {
    return '$name, $age';
  }

  @override
  String personAgeYears(int age) {
    return '$age anni';
  }

  @override
  String personAgeCity(int age, String city) {
    return '$age anni · $city';
  }

  @override
  String get personCityLabel => 'Città';

  @override
  String get personCanTalk => 'Ora potete parlare.';

  @override
  String get personMutualNotice =>
      'Potrete scrivervi solo se accettate entrambi.';

  @override
  String get personRequestPending =>
      'Richiesta inviata. La conversazione si apre appena la accetta.';

  @override
  String get personSendRequest => 'Invia una richiesta di mood';

  @override
  String get personRequestSentPill => 'Richiesta inviata';

  @override
  String get personPhotosToday => 'Le sue foto di oggi';

  @override
  String personA11yOpenStories(String name) {
    return 'Vedi le storie di $name';
  }

  @override
  String get personHeartGive => 'Dai un cuore';

  @override
  String get personHeartRemove => 'Togli il cuore';

  @override
  String get requestSheetTitle => 'Richiesta di mood inviata';

  @override
  String requestSheetBody(String name) {
    return 'In attesa che $name la accetti. Potrete scrivervi appena lo fa.';
  }

  @override
  String get requestWithdraw => 'Ritira la richiesta';

  @override
  String requestWithdrawNote(String name) {
    return 'Se la ritiri, $name non lo viene a sapere.';
  }

  @override
  String requestMessageTitle(String name) {
    return 'Manda un mood a $name';
  }

  @override
  String get requestMessageBody =>
      'Puoi aggiungere un messaggio breve, se vuoi. È facoltativo.';

  @override
  String get requestMessageHint => 'Scrivi qualcosa (facoltativo)';

  @override
  String incomingTitle(String name) {
    return '$name ti ha inviato una richiesta di mood';
  }

  @override
  String incomingIgnoreNote(String name) {
    return 'Se la ignori, $name non lo viene a sapere.';
  }

  @override
  String get acceptedTitle => 'Richiesta accettata';

  @override
  String get blockSheetMute => 'Silenzia gli avvisi';

  @override
  String get blockSheetReport => 'Segnala il profilo';

  @override
  String blockSheetBlock(String name) {
    return 'Blocca $name';
  }

  @override
  String get blockSheetNotice =>
      'Se la blocchi non vi vedrete più in Vicino e la vostra conversazione verrà cancellata. Non le arriva nessun avviso.';

  @override
  String get chatsTitle => 'Chat';

  @override
  String get chatsEmptyTitle =>
      'Quando ci sarà una conversazione,\nqui è dove inizia.';

  @override
  String get chatsEmptyBody =>
      'Manda il tuo mood a qualcuno qui vicino e aspetta che lo accetti.';

  @override
  String get chatsEmptyCta => 'Scopri gente';

  @override
  String chatPreviewMine(String message) {
    return 'Tu: $message';
  }

  @override
  String get chatNewBadge => 'NUOVO';

  @override
  String conversationOpened(String name) {
    return '$name ha accettato il tuo mood. Ora potete parlare.';
  }

  @override
  String conversationOpenedByMe(String name) {
    return 'Hai accettato il mood di $name. Ora potete parlare.';
  }

  @override
  String conversationOpenedDirectMine(String name) {
    return 'Segui $name: potete parlare senza richiesta.';
  }

  @override
  String conversationOpenedDirectTheirs(String name) {
    return '$name ti segue e ti ha scritto.';
  }

  @override
  String get toastChatOpenError =>
      'Non si è potuta aprire la conversazione. Riprova.';

  @override
  String conversationStatus(String mood) {
    return '$mood · Online';
  }

  @override
  String get conversationInputHint => 'Invia un messaggio…';

  @override
  String get chatsSearchHint => 'Cerca nelle tue chat';

  @override
  String get chatsSearchEmptyTitle => 'Nessun risultato';

  @override
  String get chatsSearchEmptyBody =>
      'Non c\'è nessuna conversazione con quel nome.';

  @override
  String get chatPreviewTemporalEmpty =>
      'Modalità temporanea · non resta niente';

  @override
  String get chatPreviewTemporalMine => 'Tu: messaggio temporaneo';

  @override
  String get chatPreviewTemporal => 'Messaggio temporaneo';

  @override
  String get chatTemporalBadge => 'TEMPORANEA';

  @override
  String get conversationHeaderTemporal =>
      'Modalità temporanea · sparisce alla lettura';

  @override
  String get conversationInputHintTemporal => 'Messaggio temporaneo…';

  @override
  String get conversationHintToTemporal =>
      'Scorri verso l\'alto per la modalità temporanea';

  @override
  String get conversationHintToFixed =>
      'Scorri verso l\'alto per tornare alla modalità fissa';

  @override
  String conversationOpenProfile(String name) {
    return 'Vedi il profilo di $name';
  }

  @override
  String get conversationSendPhoto => 'Invia una foto';

  @override
  String get conversationCallVoice => 'Chiamata vocale';

  @override
  String get conversationCallVideo => 'Videochiamata';

  @override
  String get conversationOpenCamera => 'Apri la fotocamera';

  @override
  String get conversationOpenGallery => 'Scegli dalla galleria';

  @override
  String get conversationVoiceNote => 'Nota vocale';

  @override
  String get conversationStickers => 'Sticker';

  @override
  String get chatVoiceTapHint => 'Tocca per registrare; la freccia invia';

  @override
  String get chatVoiceTapToSend => 'La freccia invia';

  @override
  String get chatVoiceCancel => 'Scarta la nota vocale';

  @override
  String get conversationSend => 'Invia';

  @override
  String get chatVoiceSend => 'Invia la nota vocale';

  @override
  String get chatVoiceSlideCancel => 'Scorri per annullare';

  @override
  String get chatVoiceCancelRelease => 'Rilascia per annullare';

  @override
  String get chatVoiceCancelled => 'Nota vocale annullata';

  @override
  String get chatVoiceTooShort => 'Troppo corta: registra un altro po';

  @override
  String get chatVoiceMaxReached =>
      'Due minuti è il massimo: si invia quanto registrato';

  @override
  String get chatVoiceNoPermission =>
      'moodi ha bisogno del permesso del microfono per registrare';

  @override
  String get chatVoiceRecordError =>
      'Non è stato possibile registrare la nota vocale';

  @override
  String get chatVoiceSendError =>
      'Non è stato possibile inviare la nota vocale';

  @override
  String get chatVoicePlayError =>
      'Non è stato possibile riprodurre la nota vocale';

  @override
  String get chatVoicePlay => 'Riproduci la nota vocale';

  @override
  String get chatVoicePause => 'Metti in pausa la nota vocale';

  @override
  String get chatStickersTitle => 'Scegli uno sticker';

  @override
  String get chatSharedPlay => 'Riproduci';

  @override
  String get chatSharedForward => 'Inoltra';

  @override
  String get callConnecting => 'Chiamata in corso…';

  @override
  String get callMinimize => 'Riduci la chiamata';

  @override
  String get callMore => 'Altre opzioni';

  @override
  String get callSwitchCamera => 'Cambia fotocamera';

  @override
  String get callToggleCamera => 'Fotocamera';

  @override
  String get callToggleMic => 'Microfono';

  @override
  String get callToggleSpeaker => 'Altoparlante';

  @override
  String get callHangup => 'Riaggancia';

  @override
  String get callPermissionDenied =>
      'Impossibile accedere alla fotocamera o al microfono';

  @override
  String get toastChatModeTemporal => 'Modalità temporanea';

  @override
  String get toastChatModeFixed => 'Modalità fissa';

  @override
  String get toastChatModeError => 'Non è stato possibile cambiare modalità.';

  @override
  String get toastProfileOpenError =>
      'Non è stato possibile aprire il suo profilo.';

  @override
  String get chatPhotoOnceTitle => 'Visualizzazione singola';

  @override
  String get chatPhotoViewerTitle => 'Foto';

  @override
  String get chatPhotoTapToView => 'Tocca per vedere la foto';

  @override
  String get chatVideoTapToPlay => 'Tocca per vedere il video';

  @override
  String get chatVideoNotYet => 'In chat non si può ancora inviare un video';

  @override
  String get chatVideoViewerTitle => 'Video';

  @override
  String get editorClose => 'Chiudi';

  @override
  String get editorText => 'Aggiungi testo';

  @override
  String get editorSticker => 'Aggiungi sticker';

  @override
  String get editorDraw => 'Disegna';

  @override
  String get editorSave => 'Salva sul dispositivo';

  @override
  String get editorUndo => 'Annulla';

  @override
  String get editorSaved => 'Scaricata';

  @override
  String get editorSavedApp => 'Salvata nella cartella di moodi';

  @override
  String get editorSaveError => 'Non è stato possibile salvarla';

  @override
  String get editorAllowReplay => 'Permetti di rivederla';

  @override
  String get editorOnceOnly => 'Si vede una volta sola';

  @override
  String get editorStaysInChat => 'Resta nella chat';

  @override
  String get editorSend => 'Invia';

  @override
  String get editorTextTitle => 'Scrivi qualcosa';

  @override
  String get editorTextHint => 'Il tuo testo';

  @override
  String get editorTextAdd => 'Aggiungi';

  @override
  String get editorNoVideoTools =>
      'Su un video non si può ancora scrivere né disegnare';

  @override
  String get chatPhotoViewAgain => 'Rivedi';

  @override
  String get chatPhotoOpenTitle => 'Aprire la foto';

  @override
  String chatPhotoOpenBody(String name) {
    return 'Si può aprire una volta sola. Quando la chiudi sparisce per entrambi, e $name non può rimandarla.';
  }

  @override
  String get chatPhotoOpenConfirm => 'Apri una volta';

  @override
  String get chatPhotoOpenLater => 'Non adesso';

  @override
  String get chatPhotoOnceViewerNote => 'Chiudendola, questa foto sparisce.';

  @override
  String get chatPhotoOnceLabel => 'Foto a visualizzazione singola';

  @override
  String chatPhotoOnceOpenedAt(String time) {
    return 'Aperta alle $time';
  }

  @override
  String get chatPhotoOnceOpenedGone => 'Aperta. Non c\'è più.';

  @override
  String get chatPhotoOnceExpired => 'Scaduta senza aprirla';

  @override
  String get chatPhotoOnceUnopened => 'Non ancora aperta';

  @override
  String get chatPhotoOnceTapToOpen => 'Si apre una volta e sparisce';

  @override
  String chatPhotoOnceSecondsLeft(int n) {
    return 'Restano $n secondi';
  }

  @override
  String get filterNormal => 'Normale';

  @override
  String get filterByn => 'Bianco e nero';

  @override
  String get filterContraste => 'Alto contrasto';

  @override
  String get filterVintage => 'Vintage';

  @override
  String get filterSepia => 'Seppia';

  @override
  String get filterCalido => 'Caldo';

  @override
  String get filterFrio => 'Freddo';

  @override
  String get filterSaturado => 'Saturo';

  @override
  String get filterVinieta => 'Vignetta';

  @override
  String get filterOrejas => 'Orecchie';

  @override
  String get filterCorazones => 'Cuori';

  @override
  String get filterGafas => 'Occhiali da sole';

  @override
  String get filterFlores => 'Fiori';

  @override
  String get filterCorona => 'Corona';

  @override
  String get filterComic => 'Fumetto';

  @override
  String get filterNeon => 'Neon';

  @override
  String get filterSueno => 'Sogno';

  @override
  String get filterAureola => 'Aureola';

  @override
  String get cameraNoMic =>
      'Il video è senza audio: non si è potuto usare il microfono.';

  @override
  String get filterSombrero => 'Cilindro';

  @override
  String get filterAuriculares => 'Cuffie';

  @override
  String get filterPerro => 'Cagnolino';

  @override
  String get filterGalleryTitle => 'Altri filtri';

  @override
  String get filterGallerySubtitle => 'Accendi quelli che vuoi nel carosello.';

  @override
  String get filterGalleryServer => 'Si scaricano dal server (non ancora)';

  @override
  String get cameraFilterUnavailable =>
      'Questo filtro non e disponibile qui: la foto parte senza effetto.';

  @override
  String get toastPhotoSendError => 'Non è stato possibile inviare la foto.';

  @override
  String get toastPhotoOpenError => 'Non è stato possibile aprire la foto.';

  @override
  String get cameraTitle => 'Foto nuova';

  @override
  String get cameraOpening => 'Apro la fotocamera…';

  @override
  String get cameraNoHttps => 'Il browser dà la fotocamera solo in HTTPS.';

  @override
  String get cameraUnavailable =>
      'Qui non c\'è nessuna fotocamera disponibile.';

  @override
  String get cameraBlocked =>
      'Il browser ha bloccato la fotocamera. Consentila dal lucchetto nella barra degli indirizzi.';

  @override
  String get cameraBusy =>
      'La fotocamera non parte: forse la sta usando un altro programma o il sistema la sta bloccando.';

  @override
  String get cameraNoFlash => 'Questa fotocamera non ha il flash.';

  @override
  String get cameraNow => 'Adesso';

  @override
  String get cameraGallery => 'Galleria';

  @override
  String get publishQuestion => 'Con quale mood?';

  @override
  String get shareTitle => 'Condividi';

  @override
  String get sharePublishedTitle => 'Pubblicata';

  @override
  String get shareCardFindMe => 'Trovami su moodi!';

  @override
  String get shareCard24h => '24 h';

  @override
  String get shareDownloaded =>
      'Immagine scaricata: caricala tu nella tua storia';

  @override
  String shareNoApp(String app) {
    return 'Non hai $app su questo telefono';
  }

  @override
  String get shareSomeApp => 'quell\'app';

  @override
  String get shareError => 'Non è stato possibile condividere la card.';

  @override
  String get profileTitle => 'Il mio profilo';

  @override
  String get profileChooseMood => 'Scegli il tuo mood';

  @override
  String get editProfileTitle => 'Modifica profilo';

  @override
  String get fieldName => 'Nome';

  @override
  String get fieldBio => 'Descrizione';

  @override
  String get fieldAge => 'Età';

  @override
  String editProfileAgeValue(int age, String date) {
    return '$age anni · $date';
  }

  @override
  String get toastProfileUpdated => 'Profilo aggiornato';

  @override
  String get photoSourceCamera => 'Scatta una foto';

  @override
  String get photoSourceGallery => 'Scegli dalla galleria';

  @override
  String get sectionHighlights => 'Storie in evidenza';

  @override
  String get sectionPhotosToday => 'Le tue foto di oggi';

  @override
  String get photosTodayNote => 'Durano 24 h';

  @override
  String get storyNew => 'Nuova';

  @override
  String get storyHighlighted => 'In evidenza';

  @override
  String get gridUpload => 'Carica';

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
    return 'Storia · $left';
  }

  @override
  String get viewerStoryHighlighted => 'Storia in evidenza';

  @override
  String get viewerProfilePhoto => 'Foto del profilo';

  @override
  String get viewerLoadError => 'Non è stato possibile caricare la foto';

  @override
  String get storyUnhighlight => 'Togli dalle evidenze';

  @override
  String get storyHighlight => 'Metti in evidenza sul profilo';

  @override
  String get toastStoryWillExpire => 'Quando scade andrà nel tuo archivio';

  @override
  String get toastStoryKept =>
      'Resterà sul tuo profilo come storia in evidenza';

  @override
  String get storyMenuTitle => 'Storia';

  @override
  String get storyUnhighlightExpiredHint =>
      'È già scaduta: verrà eliminata per sempre';

  @override
  String get highlightEmptyHint =>
      'Questa storia in evidenza è rimasta senza storie.';

  @override
  String get highlightEditTitle => 'Modifica la storia in evidenza';

  @override
  String get highlightEditScreenTitle => 'Modifica';

  @override
  String get highlightTabSelected => 'Selezionate';

  @override
  String get highlightTabStories => 'Storie';

  @override
  String get highlightNameHint => 'Nome della storia in evidenza';

  @override
  String get highlightChooseLabel => 'Scegli le storie';

  @override
  String get highlightNoStories =>
      'Non hai ancora storie in evidenza da raggruppare.';

  @override
  String get highlightDelete =>
      'Elimina la storia in evidenza (le tue storie restano)';

  @override
  String get highlightArchive =>
      'Archivia la storia in evidenza (sparisce dal profilo)';

  @override
  String get highlightSendTo => 'Manda a...';

  @override
  String get highlightSendToEmpty =>
      'Non hai ancora nessuna chat né gruppo aperto';

  @override
  String highlightSendMessage(String nombre) {
    return 'Guarda la mia storia in evidenza «$nombre» sul mio profilo';
  }

  @override
  String get highlightEditCover => 'Modifica la copertina';

  @override
  String get highlightDoneButton => 'Fatto';

  @override
  String get toastHighlightArchived => 'Storia in evidenza archiviata';

  @override
  String get toastHighlightSent => 'Inviato';

  @override
  String get toastLinkCopied => 'Link copiato';

  @override
  String get highlightAddTitle => 'Aggiungi a In evidenza';

  @override
  String get highlightNewOne => 'Crea una nuova storia in evidenza';

  @override
  String get highlightNewTitle => 'Nuova storia in evidenza';

  @override
  String get toastHighlightSaved => 'Storia in evidenza salvata.';

  @override
  String get toastHighlightDeleted => 'Storia in evidenza eliminata';

  @override
  String get toastHighlightError =>
      'Non è stato possibile salvare la storia in evidenza.';

  @override
  String get toastHighlightAlready =>
      'Quella storia fa già parte di quella storia in evidenza.';

  @override
  String get musicAskTitle => 'Ci metti la musica?';

  @override
  String get musicAskBody =>
      'Musica libera da diritti, dalla libreria di Pixabay. È facoltativa.';

  @override
  String get musicAskYes => 'Cerca una canzone';

  @override
  String get musicAskNo => 'Pubblica senza musica';

  @override
  String get musicPickerTitle => 'Musica per la tua storia';

  @override
  String get musicSearchHint => 'Cerca una canzone';

  @override
  String get musicSearchEmpty =>
      'Nessun risultato. Prova con un\'altra parola.';

  @override
  String get musicSearchError => 'Non è stato possibile cercare musica adesso.';

  @override
  String get musicNotConfigured =>
      'La musica non è ancora disponibile: manca la chiave di Pixabay.';

  @override
  String get musicTrimStart => 'Inizia a';

  @override
  String get musicTrimLength => 'Dura';

  @override
  String get musicPlayPreview => 'Ascolta il frammento';

  @override
  String get musicStopPreview => 'Ferma';

  @override
  String get musicPreviewError =>
      'Non è stato possibile riprodurre quella canzone.';

  @override
  String get musicAttach => 'Aggiungi alla storia';

  @override
  String get musicChangeSong => 'Cambia canzone';

  @override
  String get storyRemoveForeverTitle => 'Togliere dalle evidenze?';

  @override
  String get storyRemoveForeverBody =>
      'Questa storia è già scaduta: l\'unica cosa che la tiene sul tuo profilo è essere in evidenza. Se la togli, viene eliminata per sempre e non si può recuperare.';

  @override
  String get storyRemoveForeverConfirm => 'Togli ed elimina';

  @override
  String get toastStoryRemovedForever => 'Storia eliminata per sempre';

  @override
  String get toastStoryHighlightError =>
      'Non è stato possibile cambiare. Riprova.';

  @override
  String get makeMainPhoto => 'Rendila foto principale';

  @override
  String get toastMainPhoto => 'Ora è la tua foto principale';

  @override
  String get toastPhotoDeleted => 'Foto eliminata';

  @override
  String get toastPhotoDeleteError => 'Non è stato possibile eliminarla.';

  @override
  String get toastUploadingPhoto => 'Sto caricando la foto…';

  @override
  String get toastStoryPublished =>
      'Storia pubblicata · dopo 24 h passa all\'archivio';

  @override
  String get toastPhotoAdded => 'Foto aggiunta';

  @override
  String get toastPhotoUploadError => 'Non è stato possibile caricare la foto.';

  @override
  String get toastCameraOpenError =>
      'Non è stato possibile aprire la fotocamera.';

  @override
  String get toastPhotoTakeError => 'Non è stato possibile scattare la foto.';

  @override
  String get toastGalleryError => 'Non è stato possibile aprire la galleria.';

  @override
  String get toastPublishError => 'Non è stato possibile pubblicare la foto.';

  @override
  String get photoErrorSignIn => 'Devi accedere.';

  @override
  String get photoErrorType => 'Quel file non è una foto (JPG, PNG o WebP).';

  @override
  String get photoErrorSize => 'La foto pesa troppo (massimo 8 MB).';

  @override
  String get photoErrorOneTimeSize =>
      'La foto pesa troppo per inviarla come visualizza una volta.';

  @override
  String get photoErrorPermission =>
      'Non hai il permesso di caricare quella foto.';

  @override
  String get storyMine => 'La tua storia';

  @override
  String storyMineLeft(String left) {
    return 'La tua storia · $left';
  }

  @override
  String get storyViewersHint => 'Visto da';

  @override
  String get storyViewersTitle => 'Visto da';

  @override
  String get storyViewersEmpty => 'Non l\'ha ancora vista nessuno.';

  @override
  String get storyLikesTitle => 'Mi piace';

  @override
  String get storyLikesEmpty => 'Non le ha ancora messo mi piace nessuno.';

  @override
  String get storyStatsError =>
      'Non è stato possibile caricare. Riprova più tardi.';

  @override
  String get storyStatsNoAnswer =>
      'L\'elenco non è arrivato. Controlla la connessione.';

  @override
  String get storyLikeGive => 'Mi piace questa storia';

  @override
  String get storyLikeRemove => 'Togli il mi piace a questa storia';

  @override
  String get storyStatsSettings => 'Impostazioni della storia';

  @override
  String get storyStatsForward => 'Inoltra';

  @override
  String get storyStatsSoon => 'Disponibile a breve';

  @override
  String get storyStatsDeleteTitle => 'Eliminare questa storia?';

  @override
  String get storyStatsDeleteBody =>
      'Si elimina per sempre: sparisce dal tuo profilo e da chi non l\'ha ancora vista.';

  @override
  String get storyExpired => 'scaduta';

  @override
  String storyLeftMinutes(int minutes) {
    return 'mancano $minutes min';
  }

  @override
  String storyLeftHours(int hours) {
    return 'mancano $hours h';
  }

  @override
  String storyReplyHint(String name) {
    return 'Rispondi a $name…';
  }

  @override
  String get storyReplyNeedsMood => 'Per scriverle, prima dovete connettervi.';

  @override
  String get storyMenuReport => 'Segnala questa storia';

  @override
  String get storyMenuProfileOptions => 'Altre opzioni del profilo';

  @override
  String storyOpenProfile(String name) {
    return 'Vedi il profilo di $name';
  }

  @override
  String get storyA11yMenu => 'Altre opzioni della storia';

  @override
  String get storyA11yClose => 'Chiudi la storia';

  @override
  String get toastReplySent => 'Risposta inviata';

  @override
  String get toastReplyError => 'Non è stato possibile inviare la risposta.';

  @override
  String get agoNow => 'proprio adesso';

  @override
  String agoMinutes(int minutes) {
    return '$minutes min fa';
  }

  @override
  String agoHours(int hours) {
    return '$hours h fa';
  }

  @override
  String get heartsTitle => 'Cuori';

  @override
  String get heartsToday => 'cuori oggi';

  @override
  String get heartsTotal => 'in totale';

  @override
  String get heartsEmptyTitle => 'Ancora nessun cuore';

  @override
  String get heartsEmptyBody =>
      'Compaiono quando qualcuno te ne manda uno, con il suo nome.';

  @override
  String get heartsAnonRow => 'Un cuore di prima, senza nome';

  @override
  String heartsCountRow(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count cuori',
      one: '1 cuore',
    );
    return '$_temp0';
  }

  @override
  String heartsMoreRow(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'altri $count cuori',
      one: '1 cuore in più',
    );
    return '$_temp0';
  }

  @override
  String heartsNightSummary(String day) {
    return '$day sera';
  }

  @override
  String heartsBetween(String from, String to) {
    return 'tra le $from e le $to';
  }

  @override
  String heartsDayHeading(String day, int dayNumber, String month) {
    return '$day $dayNumber $month';
  }

  @override
  String get toastHeartSent => 'Cuore inviato!';

  @override
  String get toastHeartSentPlain => 'Cuore inviato';

  @override
  String get toastHeartRemoved => 'Cuore ritirato';

  @override
  String get toastHeartError => 'Non è stato possibile aggiornare il cuore.';

  @override
  String get settingsTitle => 'Impostazioni';

  @override
  String get settingsSectionAccount => 'Account';

  @override
  String get settingsSectionPrivacy => 'Privacy';

  @override
  String get settingsSectionAbout => 'Su moodi';

  @override
  String get settingsNotifications => 'Notifiche';

  @override
  String get settingsBlockedUsers => 'Utenti bloccati';

  @override
  String get settingsHideProfile => 'Nascondi il mio profilo';

  @override
  String get settingsHideProfileSubtitle =>
      'Nessuno ti vede in Vicino e nemmeno tu vedi nessuno.';

  @override
  String get settingsShareLocation => 'Condividi la posizione';

  @override
  String get settingsShareLocationSubtitle =>
      'Indispensabile per far funzionare Vicino. Sempre attivo.';

  @override
  String get settingsBluetooth => 'Rileva via Bluetooth';

  @override
  String get settingsBluetoothSubtitle =>
      'Dentro un locale il GPS sbaglia. Il Bluetooth vede chi è davvero con te. Sempre attivo.';

  @override
  String get settingsLanguage => 'Lingua';

  @override
  String get settingsLanguageSystem => 'Quella del telefono';

  @override
  String get settingsHelp => 'Aiuto e contatti';

  @override
  String get settingsSignOut => 'Esci';

  @override
  String get settingsDeleteAccount => 'Elimina l\'account';

  @override
  String settingsVersion(String version) {
    return 'moodi $version';
  }

  @override
  String get notifPrefsWhen => 'Avvisami quando';

  @override
  String get notifPrefsIncoming => 'Qualcuno mi manda una richiesta di mood';

  @override
  String get notifPrefsAccepted => 'Accettano la mia richiesta di mood';

  @override
  String get notifPrefsMessage => 'Ricevo un messaggio';

  @override
  String get notifPrefsExpiring => 'Il mio mood sta per scadere';

  @override
  String get notifPrefsHow => 'Come';

  @override
  String get notifPrefsSound => 'Suono';

  @override
  String get notifPrefsVibration => 'Vibrazione';

  @override
  String get notifPrefsSchedule => 'Orario';

  @override
  String get notifPrefsDndDay => 'Non disturbare di giorno';

  @override
  String get notifPrefsDndDaySubtitle =>
      'Nessun avviso tra le 09:00 e le 19:00.';

  @override
  String get blockedNotice =>
      'Non vi vedete in Vicino e non potete scrivervi. Non sanno che li hai bloccati.';

  @override
  String get blockedEmptyTitle => 'Non hai bloccato nessuno';

  @override
  String get blockedEmptyBody => 'Qui comparirà chi blocchi.';

  @override
  String get blockedUnblock => 'Sblocca';

  @override
  String get deleteConfirmWord => 'ELIMINA';

  @override
  String get deleteTitle => 'Sicuro di voler eliminare il tuo account?';

  @override
  String get deleteSubtitle => 'Non si può tornare indietro.';

  @override
  String get deleteBulletProfile =>
      'Vengono cancellati il tuo profilo, la tua foto e i tuoi mood.';

  @override
  String get deleteBulletChats =>
      'Vengono eliminate tutte le tue conversazioni.';

  @override
  String get deleteBulletFindable =>
      'Nessuno potrà più trovarti con questo profilo.';

  @override
  String deletePrompt(String word) {
    return 'Scrivi $word per confermare';
  }

  @override
  String get deleteInputHint => 'Scrivilo qui';

  @override
  String get deleteReady => 'Fatto. Il pulsante qui sotto è attivo.';

  @override
  String get deleteNotReady => 'Il pulsante si attiva quando scrivi la parola.';

  @override
  String get deleteButton => 'Elimina il mio account';

  @override
  String get legalTermsTitle => 'Termini e condizioni';

  @override
  String get legalPrivacyTitle => 'Informativa sulla privacy';

  @override
  String legalLastUpdated(String date) {
    return 'Ultimo aggiornamento: $date';
  }

  @override
  String get toastMoodUpdated => 'Mood aggiornato';

  @override
  String get toastMoodCleared => 'Mood disattivato';

  @override
  String get toastMoodSaveError => 'Non è stato possibile salvare il mood.';

  @override
  String get toastEstadoUpdated => 'Mood aggiornato';

  @override
  String get toastEstadoSaveError => 'Impossibile salvare il mood.';

  @override
  String get toastEstadoRemoveError => 'Impossibile togliere il mood.';

  @override
  String get toastRequestSent => 'Richiesta di mood inviata';

  @override
  String get toastRequestError => 'Non è stato possibile inviare la richiesta.';

  @override
  String get toastRequestWithdrawn => 'Richiesta ritirata';

  @override
  String get toastRequestWithdrawError =>
      'Non è stato possibile ritirarla. Riprova.';

  @override
  String get toastMessageSendError => 'Non è stato possibile inviare. Riprova.';

  @override
  String get toastMuted => 'Avvisi silenziati';

  @override
  String get toastReportThanks => 'Grazie. Daremo un\'occhiata.';

  @override
  String get toastReportError => 'Non è stato possibile segnalare. Riprova.';

  @override
  String toastBlocked(String name) {
    return 'Hai bloccato $name';
  }

  @override
  String get toastBlockError => 'Non è stato possibile bloccare. Riprova.';

  @override
  String get toastUnblockError => 'Non è stato possibile sbloccare.';

  @override
  String get toastDeleteError => 'Non è stato possibile eliminare. Riprova.';

  @override
  String get toastHelp => 'Scrivici dal sito';

  @override
  String get homeFeaturedMoods => 'Mood in evidenza';

  @override
  String get homeFeaturedLive => 'Quello che va vicino a te';

  @override
  String get homeFeaturedFallback => 'Per iniziare';

  @override
  String homeFeaturedCount(int count) {
    return '$count ora';
  }

  @override
  String get homeStoriesNear => 'Storie vicino a te';

  @override
  String get homeStoriesEmpty =>
      'Nessuno qui vicino ha ancora pubblicato niente.';

  @override
  String get homeStoriesA11yAdd => 'Pubblicare una storia';

  @override
  String storyOnceA11y(String name) {
    return 'Storia da vedere una volta di $name';
  }

  @override
  String get storyOnceSeen => 'Vista';

  @override
  String get storyOnceOpenTitle => 'Si vede una volta';

  @override
  String storyOnceOpenBody(String name) {
    return 'È la storia di $name e si vede una volta sola: aprirla la consuma.';
  }

  @override
  String get storyOnceOpenConfirm => 'Guardarla ora';

  @override
  String get storyOnceAlreadySeen => 'Quella storia l\'hai già vista';

  @override
  String get storyOnceOpenError =>
      'Non si è potuta aprire. Forse non c\'è più.';

  @override
  String get storyPublishTitle => 'Pubblicare una storia';

  @override
  String get storyPublishNormal => 'Storia normale';

  @override
  String get storyPublishNormalBody =>
      'Dura 24 h e si può rivedere quante volte vogliono.';

  @override
  String get storyPublishOnce => 'Da vedere una volta';

  @override
  String get storyPublishOnceBody => 'Ognuno la apre una volta e sparisce.';

  @override
  String get toastStoryOncePublished => 'Storia da vedere una volta pubblicata';

  @override
  String get createMoodTitle => 'Crea il tuo mood';

  @override
  String get createMoodBody =>
      'Crea la tua palla su misura e aggiungi la tua frase. Chi ti sta vicino la vedrà come la scrivi.';

  @override
  String get createMoodPreview => 'Come si vedrà';

  @override
  String get createMoodEmojiLabel => 'Emoji';

  @override
  String get createMoodEmojiHint =>
      'Toccane una qui sotto o scrivi la tua con la tastiera.';

  @override
  String get createMoodEmojiError => 'Dev\'essere un\'emoji, e una sola.';

  @override
  String get createMoodTextLabel => 'Il tuo mood';

  @override
  String get createMoodTextHint => 'Come stai oggi';

  @override
  String createMoodTextCount(int count) {
    return 'Restano $count caratteri';
  }

  @override
  String get createMoodFamilyLabel => 'Da quale mood dipende';

  @override
  String get createMoodFamilyHelp =>
      'Un mood inventato non ha un colore proprio: eredita quello che scegli, ed è quello che decide chi ti trova filtrando.';

  @override
  String get createMoodSave => 'Usa questo mood';

  @override
  String get createMoodNeedsText => 'Scrivi la tua frase per poterlo usare.';

  @override
  String estadosCreateOwn(String texto) {
    return 'Crea «$texto»';
  }

  @override
  String get toastMoodPropioSet => 'Il tuo mood è impostato';

  @override
  String get toastMoodPropioError =>
      'Non si è potuto salvare il tuo mood. Riprova.';

  @override
  String moodPeopleCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count persone in questo mood',
      one: '1 persona in questo mood',
    );
    return '$_temp0';
  }

  @override
  String get moodShortConocerGente => 'Conoscere';

  @override
  String get homeFeaturedUsed => 'i più usati';

  @override
  String get homeZoneMoods => 'Moods della zona';

  @override
  String get archiveTitle => 'Archivio delle storie';

  @override
  String get archiveTabArchive => 'Archivio';

  @override
  String get archiveTabLikes => 'Mi piace';

  @override
  String get archiveTabCalendar => 'Calendario';

  @override
  String get archiveTabLocation => 'Posizione';

  @override
  String get archiveEmpty => 'Qui compariranno le tue storie quando scadono.';

  @override
  String get archiveEmptyNote =>
      'Non devi segnare niente: quando scadono, tutte le tue storie si salvano qui.';

  @override
  String get archiveLikesEmpty =>
      'Non salviamo ancora i «mi piace» delle tue storie.';

  @override
  String get archiveLikesEmptyNote =>
      'Appena iniziamo a contarli, qui vedrai le storie con più mi piace.';

  @override
  String get archiveLikesNone =>
      'Nessuna delle tue storie passate ha ancora «mi piace».';

  @override
  String get archiveLocationEmpty =>
      'Non salviamo ancora la posizione delle tue storie.';

  @override
  String get archiveLocationNote =>
      'Quando pubblichi una storia si salva solo la foto, la data e il mood: mai dove eri.';

  @override
  String get archivePrivacy =>
      'Solo tu puoi vedere il tuo archivio. Le tue storie scadute si conservano qui in privato.';

  @override
  String archiveMonthYear(String month, int year) {
    return '$month $year';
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
  String get emojiTabFace => 'Viso';

  @override
  String get emojiTabSkin => 'Colore';

  @override
  String get emojiTabEyes => 'Occhi';

  @override
  String get emojiTabMouth => 'Bocca';

  @override
  String get emojiTabBackground => 'Sfondo';

  @override
  String get emojiTabExtras => 'Aggiunte';

  @override
  String get emoji3dTabCaras => 'Facce';

  @override
  String get emoji3dTabCorazones => 'Cuori';

  @override
  String get emoji3dTabGestos => 'Gesti';

  @override
  String get emoji3dTabAnimales => 'Animali';

  @override
  String get emoji3dTabComida => 'Cibo';

  @override
  String get emoji3dTabFiesta => 'Festa';

  @override
  String get emoji3dTabCosas => 'Cose';

  @override
  String get emoji3dTabBola => 'Palla';

  @override
  String get emojiRandom => 'Sorprendimi';

  @override
  String emojiExtrasHint(int count) {
    return 'Fino a $count alla volta.';
  }

  @override
  String get misMoodsTitle => 'I miei mood';

  @override
  String misMoodsCount(int count, int max) {
    return '$count di $max';
  }

  @override
  String get misMoodsSaveHint =>
      'Verrà salvato in I miei mood per rimetterlo un altro giorno.';

  @override
  String misMoodsFull(int count) {
    return 'Hai già $count mood salvati: cancellane uno per salvare questo.';
  }

  @override
  String get misMoodsDelete => 'Elimina';

  @override
  String get misMoodsDeleteTitle => 'Vuoi eliminare questo mood?';

  @override
  String misMoodsDeleteBody(String texto) {
    return '«$texto» sparirà da I miei mood. Quello che hai adesso non cambia.';
  }

  @override
  String get toastMiMoodDeleted => 'Mood eliminato';

  @override
  String get toastMiMoodError =>
      'Non è stato possibile salvare in I miei mood. Riprova.';

  @override
  String get commonBack => 'Indietro';

  @override
  String get commonAdd => 'Aggiungi';

  @override
  String get storyEditorText => 'Testo';

  @override
  String get storyEditorSticker => 'Sticker';

  @override
  String get storyEditorMusic => 'Musica';

  @override
  String get storyEditorDraw => 'Disegna';

  @override
  String get storyEditorVeil => 'Velo';

  @override
  String get storyEditorDone => 'Fatto';

  @override
  String get storyEditorCaption => 'Aggiungi una descrizione...';

  @override
  String get storyEditorSend => 'Condividi';

  @override
  String get storyEditorAudience => 'La tua storia';

  @override
  String get storyEditorFlattenError =>
      'Non si sono potuti applicare gli elementi: la foto si pubblica così com’è.';

  @override
  String get storyLocationHint => 'Dove sei?';

  @override
  String get storyTextHint => 'Scrivi qualcosa';

  @override
  String get storyTextSize => 'Dimensione del testo';

  @override
  String get storyTextColor => 'Colore';

  @override
  String get storyTextAlign => 'Allineamento';

  @override
  String get storyTextHighlight => 'Evidenziato';

  @override
  String get storyTextEffects => 'Effetti';

  @override
  String get storyTextEffectNone => 'Normale';

  @override
  String get storyTextEffectShadow => 'Ombra';

  @override
  String get storyTextEffectNeon => 'Neon';

  @override
  String get storyTextEffectOutline => 'Contorno';

  @override
  String get storyTextMention => 'Menziona';

  @override
  String get storyTextLocation => 'Posizione';

  @override
  String get musicTabForYou => 'Per te';

  @override
  String get musicTabTrending => 'Del momento';

  @override
  String get musicTabSaved => 'Salvate';

  @override
  String get musicTabMoodi => 'Di moodi';

  @override
  String get musicSave => 'Salva canzone';

  @override
  String get musicUnsave => 'Togli dalle salvate';

  @override
  String get musicSavedEmpty =>
      'Non hai ancora salvato nessuna canzone. Tocca il segnalibro per salvarne una.';

  @override
  String get musicStickerNone => 'Senza sticker';

  @override
  String get musicStickerNoneHint => 'Si sente, ma non si vede';

  @override
  String get musicStickerVinyl => 'Vinile';

  @override
  String get musicStickerCover => 'Copertina';

  @override
  String get musicStickerCard => 'Scheda';

  @override
  String get musicStickerLyrics => 'Solo musica';

  @override
  String get musicNone => 'Senza musica';

  @override
  String get musicRestore => 'Metti musica';

  @override
  String musicFragmentSeconds(int n) {
    return '$n secondi';
  }

  @override
  String musicTrimHint(int desde, int hasta) {
    return 'Dal secondo $desde al $hasta';
  }

  @override
  String get musicCatalogOffline =>
      'Il catalogo non risponde: queste sono le canzoni di moodi.';

  @override
  String get musicCatalogCached =>
      'Nessuna connessione al catalogo: si mostra l’ultimo risultato salvato.';

  @override
  String get highlightsEmpty =>
      'Qui restano le storie che metti in evidenza: rimangono sul tuo profilo anche dopo che scadono.';

  @override
  String get highlightNewScreenTitle => 'Aggiungi al contenuto';

  @override
  String get highlightNextButton => 'Avanti';

  @override
  String get highlightNoPastStories =>
      'Non hai ancora pubblicato nessuna storia.';

  @override
  String get highlightPublishStory => 'Pubblica una storia';

  @override
  String get profileFollow => 'Segui';

  @override
  String get profileUnfollow => 'Smetti di seguire';

  @override
  String get profileFollowRequested => 'Richiesta inviata';

  @override
  String get profilePrivateLocked =>
      'Profilo privato. Segui questa persona per vedere cosa pubblica.';

  @override
  String get settingsPrivateProfile => 'Profilo privato';

  @override
  String get settingsPrivateProfileSubtitle =>
      'Solo chi ti segue vedrà le tue storie, i tuoi in evidenza e le tue foto. Il tuo nome, la tua foto e il tuo mood restano visibili, e continui a comparire in Vicino.';

  @override
  String get settingsFollowRequests => 'Richieste per seguirti';

  @override
  String get followRequestsTitle => 'Richieste per seguirti';

  @override
  String get followRequestsEmpty => 'Nessuna richiesta in sospeso.';

  @override
  String get followRequestAccept => 'Accetta';

  @override
  String get followRequestReject => 'Rifiuta';

  @override
  String get toastFollowRequestSent =>
      'Richiesta inviata. Ti avviseremo quando risponde.';

  @override
  String get toastFollowError => 'Non ha funzionato. Riprova.';

  @override
  String get settingsChatFollowersOnly => 'Mi scrive solo chi mi segue';

  @override
  String get settingsChatFollowersOnlySubtitle =>
      'Chi ti segue potrà scriverti direttamente, che sia attivo o no. Con questo attivo, gli altri non potranno nemmeno inviarti una richiesta di mood; l’eccezione sono le persone che segui tu, perché seguire qualcuno vuol già dire che ti interessa.';

  @override
  String get profileChatClosed =>
      'Questa persona riceve messaggi solo da chi la segue. Seguila e potrai scriverle direttamente.';

  @override
  String get personDirectNotice =>
      'La segui, quindi puoi scriverle direttamente.';

  @override
  String get coverPhotoTitle => 'Foto di copertina';

  @override
  String get coverAddOnTop => 'Aggiungi sopra';

  @override
  String get coverAddButton => 'Aggiungi';

  @override
  String get coverHint =>
      'Trascina per spostare; ingrandisci o ruota con la rotellina o i pulsanti. Quello dentro il riquadro è ciò che si vedrà.';

  @override
  String get coverLayerBackground => 'Sfondo';

  @override
  String coverLayerOnTop(int n) {
    return 'Sopra $n';
  }

  @override
  String get coverRotate => 'Ruota';

  @override
  String get coverCenter => 'Centra';

  @override
  String get coverChange => 'Cambia';

  @override
  String get coverRemove => 'Togli';

  @override
  String get chatPreviewPhoto => 'Foto';

  @override
  String conversationModeTemporalNotice(String name) {
    return '$name ha attivato la modalità temporanea. Quello che scrivete sparisce appena l\'altra persona lo legge.';
  }

  @override
  String conversationModeFixedNotice(String name) {
    return '$name è tornato alla modalità fissa. I nuovi messaggi restano nella conversazione.';
  }

  @override
  String get notifSomeone => 'Qualcuno';

  @override
  String notifChatOpened(String name) {
    return '$name ha aperto una conversazione con te';
  }

  @override
  String notifMoodRequest(String name) {
    return '$name ti ha inviato una richiesta di mood';
  }

  @override
  String notifMoodAccepted(String name) {
    return '$name ha accettato la tua richiesta di mood';
  }

  @override
  String notifMoodAcceptedByMe(String name) {
    return 'Hai accettato la richiesta di mood di $name';
  }

  @override
  String notifMessageOnce(String name) {
    return '$name ti ha inviato una foto a visualizzazione singola';
  }

  @override
  String notifMessageTemporal(String name) {
    return '$name ti ha inviato un messaggio temporaneo';
  }

  @override
  String notifMessageVoice(String name) {
    return '$name ti ha inviato una nota vocale';
  }

  @override
  String notifMessagePhoto(String name) {
    return '$name ti ha inviato una foto';
  }

  @override
  String notifMessageText(String name, String text) {
    return '$name: $text';
  }

  @override
  String notifMoodExpired(String mood) {
    return 'Il tuo mood $mood è scaduto';
  }

  @override
  String get profileFollowers => 'Follower';

  @override
  String get profileFollowing => 'Seguiti';

  @override
  String get profileLikes => 'Mi piace';

  @override
  String get followsTitle => 'Follower e seguiti';

  @override
  String get followsSearchHint => 'Cerca per nome';

  @override
  String get followsFollowersEmpty => 'Non ti segue ancora nessuno.';

  @override
  String get followsFollowingEmpty => 'Non segui ancora nessuno.';

  @override
  String get followsNoResults => 'Nessuno con quel nome.';

  @override
  String get followsNotFollowingBack => 'Non lo segui';

  @override
  String get followsOnlyNotFollowingBack => 'Solo quelli che non segui';

  @override
  String get discoverTitle => 'Scopri persone';

  @override
  String get discoverRequestsSection => 'Richieste di seguirti';

  @override
  String get discoverSeeAll => 'Vedi tutto';

  @override
  String get discoverConfirm => 'Conferma';

  @override
  String get discoverDelete => 'Elimina';

  @override
  String get discoverNoRequests => 'Non hai richieste in sospeso.';

  @override
  String get discoverSuggestionsSection => 'Suggerimenti per te';

  @override
  String get discoverNoSuggestions =>
      'Ancora nessuno da suggerirti. Esci con il tuo mood e torna qui.';

  @override
  String get discoverDismiss => 'Ignora';

  @override
  String get discoverReasonFollowsYou => 'Ti segue';

  @override
  String get discoverReasonHeart => 'Le hai dato un cuore';

  @override
  String get discoverReasonSameMoodNearby =>
      'Vicino a te e con il tuo stesso mood';

  @override
  String get discoverReasonNearby => 'Vi siete incrociati qui vicino';

  @override
  String get discoverNearbyNow => 'Vicino a te ora';

  @override
  String get discoverSameMoodNow => 'Con il tuo stesso mood';

  @override
  String discoverRequestedAgo(String cuando) {
    return 'te l’ha chiesto $cuando';
  }

  @override
  String get discoverFollowRequestError => 'Non ha funzionato, riprova.';

  @override
  String get discoverDismissError => 'Impossibile ignorare.';

  @override
  String agoDays(int days) {
    return '$days g fa';
  }

  @override
  String agoWeeks(int weeks) {
    return '$weeks sett fa';
  }

  @override
  String get notificationsLast7Days => 'Ultimi 7 giorni';

  @override
  String get notificationsLast30Days => 'Ultimi 30 giorni';

  @override
  String get notificationsOlder => 'Meno recenti';

  @override
  String notificationsFollowRequestsSummary(String name, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$name e altre $count persone',
      one: '$name e 1 altra persona',
      zero: '$name',
    );
    return '$_temp0';
  }

  @override
  String notificationsFollowRequestsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count persone vogliono seguirti',
      one: '1 persona vuole seguirti',
    );
    return '$_temp0';
  }

  @override
  String get settingsAgeRange => 'A quali età compari';

  @override
  String get settingsAgeRangeHelp =>
      'Ti vedrà in Vicino solo chi ha un’età compresa in questa fascia. Non cambia chi vedi tu.';

  @override
  String get settingsAgeRangeAll => 'Senza filtro: ti vedono tutti';

  @override
  String settingsAgeRangeSpan(int from, int to) {
    return 'Da $from a $to';
  }

  @override
  String settingsAgeRangeSpanUp(int from, int to) {
    return 'Da $from a $to e oltre';
  }

  @override
  String settingsAgeRangeShortUp(int from, int to) {
    return '$from – $to e oltre';
  }

  @override
  String get settingsAgeRangeMinNote =>
      'Sotto i 18 no: chi ha da 14 a 17 anni è in uno spazio a parte e non incrocia mai gli adulti.';

  @override
  String get settingsAgeRangeMinorFixed =>
      'Dato che hai meno di 18 anni, sei nello spazio dei 14-17 anni: ti vedono solo persone della tua età e vedi solo persone della tua età. Non si può cambiare. A 18 anni passerai a quello degli adulti.';

  @override
  String get moodSoloAdultos =>
      'Nello spazio dei 14-17 anni non si possono mettere mood di festa né testi che parlano di alcol.';

  @override
  String get profileUnder14 => 'Per usare moodi devi avere almeno 14 anni.';

  @override
  String get profileMinorNotice =>
      'Dato che hai meno di 18 anni, entrerai nello spazio dei 14-17 anni, separato da quello degli adulti, con il profilo privato di default. Ti consigliamo di parlarne con tua madre, tuo padre o il tuo tutore.';

  @override
  String get toastSaved => 'Salvato.';

  @override
  String get toastSaveError => 'Impossibile salvare.';

  @override
  String homeMoodActiveUntil(String time) {
    return 'attivo fino alle $time';
  }

  @override
  String get homeChangeMood => 'Cambia mood';

  @override
  String get chooseMoodTitle => 'Scegli il tuo mood';

  @override
  String chooseMoodSubtitle(int count) {
    return '$count mood · o crea il tuo';
  }

  @override
  String get chooseMoodCreateTitle => 'Crea il tuo mood';

  @override
  String get chooseMoodCreateBody => 'Dagli nome, emoji e colore';

  @override
  String chooseMoodPeopleNearby(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count persone qui vicino',
      one: '1 persona qui vicino',
      zero: 'Ancora nessuno qui vicino',
    );
    return '$_temp0';
  }

  @override
  String chooseMoodSave(String name) {
    return 'Salva «$name»';
  }

  @override
  String get chooseMoodResults => 'Risultati';

  @override
  String get chooseMoodNoResults => 'Niente con quel nome. Puoi crearlo tu.';

  @override
  String notificationsMessageCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count messaggi',
      one: '1 messaggio',
    );
    return '$_temp0';
  }

  @override
  String get homeSearchPeople => 'Cerca persone';

  @override
  String get searchPeopleScope => 'Tra le persone che hai vicino adesso';

  @override
  String get searchPeopleEmpty => 'Nessuno con quel nome da queste parti.';

  @override
  String get searchPeopleHint => 'Scrivi un nome per cercare.';

  @override
  String notificationsGroupCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count avvisi',
      one: '1 avviso',
    );
    return '$_temp0';
  }

  @override
  String get personNoContentTitle => 'Non ha ancora pubblicato niente';

  @override
  String get cameraPickInstead => 'Puoi scegliere una foto che hai già.';

  @override
  String get searchPeopleTooMany =>
      'Troppe ricerche di fila. Aspetta un attimo.';

  @override
  String get musicTabAll => 'Tutte';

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
  String get musicGenreClassical => 'Classica';

  @override
  String get musicGenreElectronic => 'Elettronica';

  @override
  String get musicGenreJazz => 'Jazz';

  @override
  String get musicGenreRock => 'Rock';

  @override
  String get musicGenreUrban => 'Urban';

  @override
  String get musicGenreParty => 'Festa';

  @override
  String get musicGenreCinematic => 'Cinema';

  @override
  String get musicGenreAcoustic => 'Acustica';

  @override
  String get musicGenreWorld => 'Mondo';

  @override
  String get musicMoodCalm => 'Tranquillo';

  @override
  String get musicMoodHappy => 'Allegro';

  @override
  String get musicMoodGroovy => 'Ritmato';

  @override
  String get musicMoodIntense => 'Intenso';

  @override
  String get musicMoodDark => 'Cupo';

  @override
  String get musicMoodMysterious => 'Misterioso';

  @override
  String get highlightEditAction => 'Modifica questa in evidenza';

  @override
  String heartsFromRow(String name) {
    return '$name ti ha dato un cuore';
  }

  @override
  String heartsLegacyRow(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count di prima, senza nome',
      one: '1 di prima, senza nome',
    );
    return '$_temp0';
  }

  @override
  String get arrobaLabel => 'Il tuo identificativo';

  @override
  String get arrobaHint => 'iltuonome';

  @override
  String get arrobaAyuda =>
      'È unico su moodi e serve perché ti trovino senza confusione. Lettere, numeri, punto e trattino basso.';

  @override
  String get arrobaLibre =>
      'Libero. È così che ti troveranno, e non si ripete.';

  @override
  String get arrobaCogida => 'Ce l\'ha già un\'altra persona';

  @override
  String get arrobaComprobando => 'Controllo…';

  @override
  String arrobaFalloCorta(int min) {
    return 'Almeno $min caratteri';
  }

  @override
  String arrobaFalloLarga(int max) {
    return 'Al massimo $max caratteri';
  }

  @override
  String get arrobaFalloCaracter =>
      'Solo lettere senza accento, numeri, punto e trattino basso';

  @override
  String get arrobaFalloEmpiezaMal => 'Deve iniziare con una lettera';

  @override
  String get arrobaFalloTerminaMal =>
      'Non può finire con un punto né con un trattino basso';

  @override
  String get arrobaFalloDobleSeparador =>
      'Niente due punti né due trattini di fila';

  @override
  String get arrobaFalloReservada => 'Questo identificativo è riservato';

  @override
  String get arrobaErrorRed => 'Non è stato possibile controllare. Riprova.';

  @override
  String arrobaEspera(int dias) {
    return 'Potrai cambiarlo tra $dias giorni.';
  }

  @override
  String get arrobaTuya => 'Questo è già il tuo';

  @override
  String get chatRequestsLink => 'Richieste';

  @override
  String get chatRequestsTitle => 'Richieste di chat';

  @override
  String get chatRequestsEmptyTitle => 'Ancora nessuna richiesta di chat';

  @override
  String get chatRequestsEmptyBody =>
      'Quando qualcuno vuole parlarti, la sua richiesta compare qui. Nelle Impostazioni puoi scegliere chi te le può mandare.';

  @override
  String get cameraRecordingSound => 'Registrazione audio';

  @override
  String get cameraFlash => 'Flash';

  @override
  String get moderacionBloqueo =>
      'Questo mood non si può pubblicare. Scrivilo in un altro modo: lo leggerà gente che non ti conosce.';

  @override
  String get moderacionGrave =>
      'Questo mood va contro le regole di moodi e non si può pubblicare.';

  @override
  String get moderacionEscribiendo => 'Così non potrai pubblicarlo.';

  @override
  String get moderacionRetirado =>
      'Abbiamo rimosso il tuo mood perché non rispettava le regole. Puoi metterne un altro quando vuoi.';

  @override
  String get emojiTabShape => 'Forma';

  @override
  String get emojiPreviewMap => 'Ecco come si vede sulla mappa';

  @override
  String get moderacionNombreRetirado =>
      'Abbiamo rimosso il tuo nome perché non rispettava le regole. Scegline un altro per continuare.';

  @override
  String get moderacionRetiradoDenuncia =>
      'Diverse persone hanno segnalato il tuo mood e l\'abbiamo rimosso. Se pensi che sia un errore, puoi fare ricorso.';

  @override
  String get moderacionReclamar => 'Fai ricorso';

  @override
  String moderacionReclamaOk(int dias) {
    return 'Ti abbiamo restituito il tuo mood. Nessuno potrà segnalarlo di nuovo per $dias giorni.';
  }

  @override
  String get moderacionReclamaNo =>
      'Questo mood non si può pubblicare comunque.';

  @override
  String get moderacionDenunciarMood => 'Segnala questo mood';

  @override
  String get moderacionDenunciaEnviada => 'Grazie. Ci daremo un\'occhiata.';

  @override
  String get arrobaMasTarde => 'Più tardi';

  @override
  String notifTagged(String name) {
    return '$name ti ha taggato nella sua storia';
  }

  @override
  String get musicMomentParty => 'Festa';

  @override
  String get musicMomentChill => 'Chill';

  @override
  String get musicMomentSummer => 'Estate';

  @override
  String get musicMomentMelancholy => 'Malinconia';

  @override
  String get musicMomentEnergy => 'Energia';

  @override
  String get musicMomentCinema => 'Da film';

  @override
  String get storyTagPeople => 'Tagga';

  @override
  String get storyTagTitle => 'Tagga qualcuno';

  @override
  String get storyTagSearch => 'Cerca';

  @override
  String get storyTagNobody => 'Ancora nessuno che segui ti segue.';

  @override
  String get storyTagNoMatch => 'Nessuno con questo nome.';

  @override
  String get storyTagLoadError => 'Non è stato possibile caricare l’elenco.';

  @override
  String storyTagFull(int max) {
    return 'Al massimo $max persone.';
  }

  @override
  String storyTagWithOne(String name) {
    return 'con $name';
  }

  @override
  String storyTagWithMore(String name, int count) {
    return 'con $name e altri $count';
  }

  @override
  String get storyTagRemoveMe => 'Toglimi da questa storia';

  @override
  String get storyTagRemovedMe => 'Non compari più in questa storia';

  @override
  String get storyTagOpenStory => 'Vedi la storia';

  @override
  String musicCatalogCredit(int tracks, int artists) {
    return '$tracks brani di $artists artisti · dominio pubblico e CC-BY, uso commerciale consentito';
  }

  @override
  String storyMusicMenuItem(String title) {
    return 'Musica: $title';
  }

  @override
  String get storyMusicTitle => 'La musica di questa storia';

  @override
  String get chooseMoodAllMoods => 'Tutti i mood';

  @override
  String get sectionHighlightsShort => 'In evidenza';

  @override
  String get storyEditorMute => 'Disattiva l\'audio';

  @override
  String get storyEditorUnmute => 'Riattiva l\'audio';

  @override
  String get storyEditorMusicMutes =>
      'Con la musica, l\'audio del video si spegne';

  @override
  String get profileEditAction => 'MODIFICA';

  @override
  String get profileBackgroundEdit => 'Cambia il tuo sfondo';

  @override
  String get profileBackgroundTitle => 'Lo sfondo del tuo profilo';

  @override
  String get profileBackgroundColor => 'Scegli un colore';

  @override
  String get profileBackgroundPhoto => 'Metti una foto';

  @override
  String get profileBackgroundPhotoChange => 'Cambia la foto';

  @override
  String get profileBackgroundPhotoRemove => 'Togli la foto';

  @override
  String get profileBackgroundUploading => 'Caricamento della foto…';

  @override
  String get profileFondoFrame => 'Inquadra la tua foto';

  @override
  String get profileFondoHint =>
      'Trascina la foto per posizionarla e usa la barra per avvicinarla';

  @override
  String get profileFondoReset => 'Centra';

  @override
  String get profilePhotoChange => 'Cambia la tua foto';

  @override
  String get profileEmptyStoriesCta => 'Pubblica la tua prima storia';

  @override
  String get moderacionDenunciaQuePasa =>
      'Se tre persone diverse lo segnalano, il suo mood viene rimosso e nient\'altro: non viene bloccata né espulsa, e potrà fare ricorso se è stato un errore.';

  @override
  String get moderacionDenunciaConfirmar => 'Segnala il mood';

  @override
  String notifGrupoInvitacion(String quien, String nombre) {
    return '$quien ti ha invitato a $nombre';
  }

  @override
  String notifGrupoMensaje(String quien, String nombre, String extracto) {
    return '$quien in $nombre: $extracto';
  }

  @override
  String notifGrupoMensajeMas(int n) {
    return 'e altri $n';
  }

  @override
  String notifGrupoUnido(String quien, String nombre) {
    return '$quien è entrato in $nombre';
  }

  @override
  String notifGrupoExpulsado(String nombre) {
    return 'Non sei più in $nombre';
  }

  @override
  String notifGrupoAdmin(String nombre) {
    return 'Ora amministri $nombre';
  }

  @override
  String notifGrupoMando(String nombre) {
    return '$nombre è tuo: chi l\'ha creato se n\'è andato';
  }

  @override
  String get resumenMesTitle => 'Il tuo mese';

  @override
  String nearbyA11yOpenProfileToFollow(String name) {
    return 'Apri il profilo di $name per poterle scrivere';
  }

  @override
  String get shareNoWay => 'Qui non si può condividere la card';

  @override
  String get resumenTituloCorto => 'Il tuo mese';

  @override
  String resumenTuMes(String mes) {
    return 'Il tuo $mes';
  }

  @override
  String get resumenPortadaPie => 'Ecco com\'è andata';

  @override
  String get resumenHoraTitulo => 'Le tue notti iniziano alle';

  @override
  String get resumenFraseTitulo => 'Quello che hai scritto di più';

  @override
  String resumenFraseVeces(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n notti',
      one: 'Una notte',
    );
    return '$_temp0';
  }

  @override
  String get resumenNocheTitulo => 'La tua notte più lunga';

  @override
  String resumenNocheCosas(int n) {
    return '$n cose in una sola notte';
  }

  @override
  String get resumenCorazonesTitulo => 'Cuori ricevuti';

  @override
  String get resumenCorazonesPie => 'E ancora non sai da chi';

  @override
  String get resumenMoodTitulo => 'Il tuo mood del mese';

  @override
  String resumenMoodVeces(int n) {
    return '$n volte';
  }

  @override
  String get resumenSinTitulo => 'Nessun riassunto questo mese';

  @override
  String get resumenSinPie => 'Esci, e il prossimo ci sarà.';

  @override
  String get resumenCompartir => 'Condividi';

  @override
  String get resumenCambiarMusica => 'Un\'altra canzone';

  @override
  String get resumenCargando => 'Stiamo montando il tuo mese…';

  @override
  String get signupEmailTitle => 'Conferma la tua email';

  @override
  String get signupEmailBody =>
      'Aprila ed entri da solo, senza tornare qui. Senza confermarla non potremmo restituirti l\'account se perdi la password.';

  @override
  String get signupEmailSentTo => 'Ti abbiamo mandato il link a';

  @override
  String get signupEmailWrong =>
      'Se è scritta male, [[cambiar]]. Controlla anche lo spam.';

  @override
  String get signupEmailChangeLink => 'cambiala';

  @override
  String get signupEmailWaiting => 'In attesa che apri il link…';

  @override
  String get signupEmailNotArrived => 'Non ti è arrivata?';

  @override
  String get signupEmailResend => 'Rimanda';

  @override
  String get signupEmailResent =>
      'Te l\'abbiamo rimandata. Controlla anche lo spam.';

  @override
  String get signupEmailConfirmed => 'Confermato';

  @override
  String signupStepOf(int paso, int total) {
    return '$paso di $total';
  }

  @override
  String get signupWhoTitle => 'Chi sei?';

  @override
  String get signupWhoSubtitle =>
      'Il minimo per esistere su moodi. La foto e quello che vuoi raccontare si mettono dentro.';

  @override
  String get signupChangeEmailTitle => 'Cambiare l\'indirizzo';

  @override
  String get signupChangeEmailBody =>
      'Ricominciamo: questo account non è ancora confermato, quindi non c\'è niente da perdere. Dovrai scrivere l\'email giusta e scegliere di nuovo la password.';

  @override
  String get signupChangeEmailCta => 'Ricomincia';

  @override
  String get signupChangeEmailFailed =>
      'Non è stato possibile. Esci con la freccia in alto e crea l\'account con l\'email giusta.';

  @override
  String get feedbackTitle => 'Invia un commento';

  @override
  String get feedbackSubtitle =>
      'Dicci cosa miglioreresti o cosa non funziona. Lo leggiamo noi, senza uscire dall\'app.';

  @override
  String get feedbackHint => 'Scrivi qui i tuoi commenti…';

  @override
  String get feedbackSend => 'Invia';

  @override
  String get toastFeedbackThanks => 'Grazie per il tuo commento.';

  @override
  String get toastFeedbackError => 'Non è stato possibile inviare. Riprova.';
}
