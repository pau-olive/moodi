// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for French (`fr`).
class AppLocalizationsFr extends AppLocalizations {
  AppLocalizationsFr([String locale = 'fr']) : super(locale);

  @override
  String get appTitle => 'moodi';

  @override
  String splashError(String error) {
    return 'Impossible de démarrer.\n$error';
  }

  @override
  String get commonCancel => 'Annuler';

  @override
  String get commonAccept => 'Accepter';

  @override
  String get commonIgnore => 'Ignorer';

  @override
  String get commonSave => 'Enregistrer';

  @override
  String get commonSendMessage => 'Envoyer un message';

  @override
  String get commonDelete => 'Supprimer';

  @override
  String get commonClose => 'Fermer';

  @override
  String commonMeters(int meters) {
    return '$meters m';
  }

  @override
  String get navHome => 'Accueil';

  @override
  String get navNearby => 'À côté';

  @override
  String get navChats => 'Chat';

  @override
  String get navProfile => 'Profil';

  @override
  String get weekdayMonday => 'Lundi';

  @override
  String get weekdayTuesday => 'Mardi';

  @override
  String get weekdayWednesday => 'Mercredi';

  @override
  String get weekdayThursday => 'Jeudi';

  @override
  String get weekdayFriday => 'Vendredi';

  @override
  String get weekdaySaturday => 'Samedi';

  @override
  String get weekdaySunday => 'Dimanche';

  @override
  String get monthJanuary => 'janvier';

  @override
  String get monthFebruary => 'février';

  @override
  String get monthMarch => 'mars';

  @override
  String get monthApril => 'avril';

  @override
  String get monthMay => 'mai';

  @override
  String get monthJune => 'juin';

  @override
  String get monthJuly => 'juillet';

  @override
  String get monthAugust => 'août';

  @override
  String get monthSeptember => 'septembre';

  @override
  String get monthOctober => 'octobre';

  @override
  String get monthNovember => 'novembre';

  @override
  String get monthDecember => 'décembre';

  @override
  String get moodConocerGente => 'Envie de rencontrer du monde';

  @override
  String get moodFiesta => 'Fête';

  @override
  String get moodBuenRollo => 'Bonne ambiance';

  @override
  String get moodAfter => 'After';

  @override
  String get moodRelax => 'Tranquille';

  @override
  String get moodNoMolestar => 'Ne pas déranger';

  @override
  String get moodNone => 'Sans mood';

  @override
  String get extraMoodConAmigos => 'Avec mes potes';

  @override
  String get extraMoodCumple => 'Anniversaire';

  @override
  String get extraMoodSoloMirando => 'Je regarde juste';

  @override
  String get extraMoodMeVoy => 'Je pars bientôt';

  @override
  String get extraMoodFotos => 'Je fais des photos';

  @override
  String distanceBucketShort(int meters) {
    return 'à $meters m';
  }

  @override
  String distanceBucketLong(int meters) {
    return 'À moins de $meters m';
  }

  @override
  String get distanceHereShort => 'juste là';

  @override
  String get distanceHereLong => 'Juste là';

  @override
  String get activityNow => 'Active maintenant';

  @override
  String get activityWhileAgo => 'Active il y a un moment';

  @override
  String activityMinutesAgo(int minutes) {
    String _temp0 = intl.Intl.pluralLogic(
      minutes,
      locale: localeName,
      other: 'Active il y a $minutes min',
      one: 'Active il y a 1 min',
      zero: 'Active il y a 0 min',
    );
    return '$_temp0';
  }

  @override
  String activityHoursAgo(int hours) {
    String _temp0 = intl.Intl.pluralLogic(
      hours,
      locale: localeName,
      other: 'Active il y a $hours h',
      one: 'Active il y a 1 h',
      zero: 'Active il y a 0 h',
    );
    return '$_temp0';
  }

  @override
  String get welcomeTagline => 'Découvre qui est dans le même mood que toi.';

  @override
  String get welcomeContinueApple => 'Continuer avec Apple';

  @override
  String get welcomeContinueGoogle => 'Continuer avec Google';

  @override
  String get welcomeSignInError => 'Connexion impossible.';

  @override
  String get welcomeLegalNotice =>
      'En continuant tu acceptes les [[terms]] et la [[privacy]].';

  @override
  String get legalTermsLink => 'Conditions';

  @override
  String get legalPrivacyLink => 'Politique de confidentialité';

  @override
  String get profileCreateTitle => 'Crée ton profil';

  @override
  String get profileCreateSubtitle => 'Rapide. En 30 secondes tu y es.';

  @override
  String get profilePhotoPlaceholder => 'photo';

  @override
  String get profileNameHint => 'Ton prénom';

  @override
  String get profileBirthDateHint => 'Date de naissance';

  @override
  String get profileBirthDateHelp => 'Date de naissance';

  @override
  String get profileBioHint => 'Ta description';

  @override
  String get profileBioHelp => 'Ça, les gens qui te trouvent le voient.';

  @override
  String get profileConsentNotice =>
      'J\'accepte les [[terms]] et la [[privacy]].';

  @override
  String get profileCreateSubmit => 'C\'est parti';

  @override
  String get profileCreateError => 'Impossible de créer le profil.';

  @override
  String get profileSwitchAccount => 'Utiliser un autre compte';

  @override
  String profileMissing(String campos) {
    return 'Il te manque : $campos';
  }

  @override
  String get profileConsentShort => 'accepter les Conditions';

  @override
  String get profilePhoneHint => 'Ton téléphone (facultatif)';

  @override
  String get profilePhoneHelp =>
      'Il nous sert à te prévenir en cas de problème avec ton compte. Il n\'apparaît pas sur ton profil et personne d\'autre ne le voit.';

  @override
  String get profilePhoneInvalid =>
      'Ce numéro ne correspond pas au pays choisi.';

  @override
  String get profileNameFromProvider =>
      'On l\'a récupéré depuis ton compte. Change-le si tu veux.';

  @override
  String profileSignedInAs(String email) {
    return 'Tu es connecté avec $email';
  }

  @override
  String get phoneCountryTitle => 'Indicatif du pays';

  @override
  String get phoneCountrySearch => 'Cherche un pays ou un indicatif';

  @override
  String get locationTitle => 'Trouve du monde à côté';

  @override
  String get locationBody =>
      'On utilise ta position uniquement pour classer qui est à côté. On ne montre jamais ta position exacte à personne.';

  @override
  String get locationAllow => 'Autoriser la position';

  @override
  String get locationHint =>
      'Sans position activée tu ne vois personne et personne ne te voit.';

  @override
  String get locationDenied =>
      'Sans position tu ne peux voir personne. Active-la dans les réglages du navigateur.';

  @override
  String get notifPrimingTitle => 'Sois au courant tout de suite';

  @override
  String get notifPrimingBody =>
      'On te prévient seulement quand quelqu\'un te donne un cœur, t\'envoie une demande de mood, l\'accepte ou t\'écrit. Rien d\'autre.';

  @override
  String get notifPrimingAllow => 'Activer les alertes';

  @override
  String get notifPrimingSkip => 'Je préfère regarder moi-même';

  @override
  String homeGreeting(String name) {
    return 'Salut, $name';
  }

  @override
  String get homeQuestion => 'Quel est ton mood ?';

  @override
  String get homeChooseState => 'Choisis ton mood';

  @override
  String homeMoodUntil(String time) {
    return '· jusqu\'à $time';
  }

  @override
  String get homeSearchMoods => 'Chercher des moods';

  @override
  String get homeMoreMoods => 'Plus de moods';

  @override
  String get homeMoodOther => '+ Autre';

  @override
  String get homeNearYou => 'À côté de toi';

  @override
  String get homeDndNotice =>
      'Tu n\'apparais pour personne tant que tu es en Ne pas déranger.';

  @override
  String get homeStatPeople => 'personnes';

  @override
  String get homeStatSameMood => 'dans ton mood';

  @override
  String get homeStatBirthdays => 'anniversaires';

  @override
  String get homeStatAfters => 'afters';

  @override
  String homePillNoMood(String day, String time) {
    return '$day · pas encore de mood · tu as jusqu\'à $time pour le choisir';
  }

  @override
  String get homeNoMoodTitle => 'Commence la journée avec ton mood';

  @override
  String get homeNoMoodBody =>
      'Chaque jour tu repars de zéro. Choisis comment tu es aujourd\'hui et tu réapparais pour ceux qui ont le même plan.';

  @override
  String homeLockedTitle(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count personnes à moins de 500 m',
      one: '1 personne à moins de 500 m',
      zero: 'Il y a du monde à moins de 500 m',
    );
    return '$_temp0';
  }

  @override
  String get homeLockedBody =>
      'Choisis ton mood pour les voir. Tant que tu n\'en as pas, toi non plus tu n\'apparais pas.';

  @override
  String homeLockedWaiting(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Et $count demandes de mood en attente de ton choix',
      one: 'Et 1 demande de mood en attente de ton choix',
    );
    return '$_temp0';
  }

  @override
  String get homeNoLocationTitle => 'Ta position manque';

  @override
  String get homeNoLocationBody =>
      'Sans elle, impossible de te dire qui est à moins de 500 m.';

  @override
  String get estadosSheetTitle => 'Moods';

  @override
  String estadosSheetCount(int shown) {
    return '$shown résultats';
  }

  @override
  String get estadosSearchHint => 'Chercher un mood';

  @override
  String get estadosEmptyTitle => 'Aucun résultat';

  @override
  String get estadosEmptyBody => 'Essaie un autre mot.';

  @override
  String get notificationsTitle => 'Alertes';

  @override
  String get notificationsMarkRead => 'Tout marquer lu';

  @override
  String get notificationsEmptyTitle => 'Pas encore d\'alertes';

  @override
  String get notificationsEmptyBody =>
      'Ici tu verras qui te donne un cœur et qui t\'envoie une demande de mood.';

  @override
  String get notificationsToday => 'Aujourd\'hui';

  @override
  String get notificationsEarlier => 'Hier';

  @override
  String get notificationsView => 'Voir';

  @override
  String get nearbyTitle => 'À côté de toi';

  @override
  String get nearbyTabList => 'Liste';

  @override
  String get nearbyTabRadar => 'Radar';

  @override
  String get nearbySearching => 'Recherche…';

  @override
  String nearbyCount(int count, int meters) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count personnes à moins de $meters m',
      one: '1 personne à moins de $meters m',
      zero: 'Personne à moins de $meters m',
    );
    return '$_temp0';
  }

  @override
  String nearbyViaBleSuffix(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: ' · $count en Bluetooth',
      one: ' · 1 en Bluetooth',
      zero: ' · 0 en Bluetooth',
    );
    return '$_temp0';
  }

  @override
  String get nearbyDemoLocation =>
      'Position de référence de la bêta (Barcelone) : le navigateur n\'a pas pu nous donner la tienne.';

  @override
  String get nearbyEmptyTitle => 'Personne à côté pour l\'instant';

  @override
  String get nearbyNoMoodTitle => 'Sans mood, personne à voir';

  @override
  String get nearbyNoMoodCta => 'Choisir mon mood';

  @override
  String get nearbyEmptyBody => 'Reviens quand tu sors';

  @override
  String get nearbyEmptyCta => 'Partager moodi';

  @override
  String get nearbyEmptyFilteredTitle => 'Personne ne colle au filtre';

  @override
  String get nearbyEmptyFilteredBody => 'Essaie de l\'élargir';

  @override
  String nearbyA11ySendRequest(String name) {
    return 'Envoyer une demande de mood à $name';
  }

  @override
  String nearbyA11yRequestSent(String name) {
    return 'Demande de mood envoyée à $name. Voir l\'état';
  }

  @override
  String nearbyA11yHeartGive(String name) {
    return 'Donner un cœur à $name';
  }

  @override
  String nearbyA11yHeartRemove(String name) {
    return 'Retirer le cœur à $name';
  }

  @override
  String get radarYou => 'Toi';

  @override
  String get radarScopeNear => 'À côté';

  @override
  String get radarScopeFar => 'Autour';

  @override
  String get radarFarNote =>
      'Au-delà de tes 500 m, tu ne vois que l\'ambiance : combien de personnes il y a par zone et dans quel mood. Sans noms, sans photos et sans pouvoir écrire.';

  @override
  String get radarFarEmpty =>
      'Il n\'y a pas assez de monde par ici pour montrer quoi que ce soit sans désigner quelqu\'un.';

  @override
  String radarFarCount(int count) {
    return '$count+';
  }

  @override
  String radarFarRing(int meters) {
    return 'Jusqu\'à $meters m';
  }

  @override
  String get nearbyTabMap => 'Carte';

  @override
  String get mapNorth => 'N';

  @override
  String mapRingKm(int km) {
    return '$km km';
  }

  @override
  String get mapLegendNear => 'À côté · fiche ouvrable';

  @override
  String get mapLegendFar => 'Loin · juste l\'ambiance';

  @override
  String get mapFarTapNote =>
      'Rien à ouvrir par là : au-delà de tes 500 m, tu ne vois que l\'ambiance, sans noms ni distances.';

  @override
  String get mapCoarseNote =>
      'Au-delà de tes 500 m, la position est approximative : elle est arrondie à une zone de 250 m, jamais le point exact de quelqu\'un.';

  @override
  String get mapRecenter => 'Revenir à ma position';

  @override
  String get mapZoomIn => 'Zoomer';

  @override
  String get mapZoomOut => 'Dézoomer';

  @override
  String get mapA11yYou => 'Toi, ici';

  @override
  String mapA11yAmbiente(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count personnes dans ce coin. Sans identité : touchez pour voir leurs moods.',
      one:
          'Quelqu’un dans ce coin. Sans identité : touchez pour voir son mood.',
    );
    return '$_temp0';
  }

  @override
  String get mapA11yMap => 'Carte du quartier';

  @override
  String mapA11yPerson(String name) {
    return 'Voir la fiche de $name';
  }

  @override
  String mapA11yZone(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Zone avec $count personnes ou plus. Sans identité : touchez pour voir leurs moods.',
      one:
          'Zone avec 1 personne ou plus. Sans identité : touchez pour voir son mood.',
    );
    return '$_temp0';
  }

  @override
  String get filterTitle => 'Filtrer';

  @override
  String filterTitleWithCount(int count) {
    return 'Filtrer · $count';
  }

  @override
  String filterA11yWithCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Filtrer · $count actifs',
      one: 'Filtrer · 1 actif',
    );
    return '$_temp0';
  }

  @override
  String get filterReset => 'Réinitialiser';

  @override
  String get filterClear => 'Enlever les filtres';

  @override
  String filterActiveCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count filtres actifs',
      one: '1 filtre actif',
      zero: '0 filtre actif',
    );
    return '$_temp0';
  }

  @override
  String get filterSectionMood => 'Mood';

  @override
  String get filterSectionDistance => 'Distance';

  @override
  String get filterDistanceNote =>
      'moodi ne donne jamais la distance exacte de personne : seulement la tranche.';

  @override
  String get filterSectionAge => 'Âge';

  @override
  String get filterSectionActivity => 'Activité';

  @override
  String get filterAll => 'Tous';

  @override
  String get filterSameMood => 'Seulement mon même mood';

  @override
  String get filterOnlyWithMood => 'Seulement avec un mood';

  @override
  String get filterOnlyWithMoodSubtitle =>
      'Cache ceux qui n\'ont pas choisi de mood ou dont le mood a expiré';

  @override
  String filterAgeOpen(int age) {
    return '$age+';
  }

  @override
  String get filterAgeNoMin => 'Sans minimum';

  @override
  String filterAgeRange(String min, String max) {
    return '$min – $max';
  }

  @override
  String filterShow(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Voir $count personnes',
      one: 'Voir 1 personne',
      zero: 'Voir 0 personne',
    );
    return '$_temp0';
  }

  @override
  String get filterShowNone => 'Personne ne colle';

  @override
  String get activityWindowAny => 'Peu importe';

  @override
  String get activityWindowNow => 'Là, maintenant';

  @override
  String get activityWindowHour => 'Dernière heure';

  @override
  String get activityWindowToday => 'Aujourd\'hui';

  @override
  String personNameAge(String name, int age) {
    return '$name, $age';
  }

  @override
  String personAgeYears(int age) {
    return '$age ans';
  }

  @override
  String personAgeCity(int age, String city) {
    return '$age ans · $city';
  }

  @override
  String get personCityLabel => 'Ville';

  @override
  String get personCanTalk => 'Vous pouvez discuter.';

  @override
  String get personMutualNotice =>
      'Vous ne pourrez vous écrire que si vous acceptez tous les deux.';

  @override
  String get personRequestPending =>
      'Demande envoyée. La conversation s\'ouvre dès qu\'elle est acceptée.';

  @override
  String get personSendRequest => 'Envoyer une demande de mood';

  @override
  String get personRequestSentPill => 'Demande envoyée';

  @override
  String get personPhotosToday => 'Ses photos du jour';

  @override
  String personA11yOpenStories(String name) {
    return 'Voir les stories de $name';
  }

  @override
  String get personHeartGive => 'Donner un cœur';

  @override
  String get personHeartRemove => 'Retirer le cœur';

  @override
  String get requestSheetTitle => 'Demande de mood envoyée';

  @override
  String requestSheetBody(String name) {
    return 'En attente que $name l\'accepte. Vous pourrez vous écrire dès que ce sera fait.';
  }

  @override
  String get requestWithdraw => 'Retirer la demande';

  @override
  String requestWithdrawNote(String name) {
    return 'Si tu la retires, $name n\'en saura rien.';
  }

  @override
  String requestMessageTitle(String name) {
    return 'Envoyer un mood à $name';
  }

  @override
  String get requestMessageBody =>
      'Tu peux ajouter un petit message, si tu veux. C\'est facultatif.';

  @override
  String get requestMessageHint => 'Écris quelque chose (facultatif)';

  @override
  String incomingTitle(String name) {
    return '$name t\'a envoyé une demande de mood';
  }

  @override
  String incomingIgnoreNote(String name) {
    return 'Si tu ignores, $name n\'en saura rien.';
  }

  @override
  String get acceptedTitle => 'Demande acceptée';

  @override
  String get blockSheetMute => 'Couper les alertes';

  @override
  String get blockSheetReport => 'Signaler le profil';

  @override
  String blockSheetBlock(String name) {
    return 'Bloquer $name';
  }

  @override
  String get blockSheetNotice =>
      'Si tu la bloques vous ne vous verrez plus dans À côté et votre conversation sera supprimée. Elle n\'est pas prévenue.';

  @override
  String get chatsTitle => 'Chats';

  @override
  String get chatsEmptyTitle =>
      'Quand il y aura une conversation,\nelle commencera ici.';

  @override
  String get chatsEmptyBody =>
      'Envoie ton mood à quelqu\'un à côté et attends qu\'il l\'accepte.';

  @override
  String get chatsEmptyCta => 'Découvrir du monde';

  @override
  String chatPreviewMine(String message) {
    return 'Toi : $message';
  }

  @override
  String get chatNewBadge => 'NOUVEAU';

  @override
  String conversationOpened(String name) {
    return '$name a accepté ton mood. Vous pouvez discuter.';
  }

  @override
  String conversationOpenedByMe(String name) {
    return 'Tu as accepté le mood de $name. Vous pouvez discuter.';
  }

  @override
  String conversationOpenedDirectMine(String name) {
    return 'Tu suis $name : vous pouvez discuter sans demande.';
  }

  @override
  String conversationOpenedDirectTheirs(String name) {
    return '$name te suit et t\'a écrit.';
  }

  @override
  String get toastChatOpenError =>
      'Impossible d\'ouvrir la conversation. Réessaie.';

  @override
  String conversationStatus(String mood) {
    return '$mood · En ligne';
  }

  @override
  String get conversationInputHint => 'Envoie un message…';

  @override
  String get chatsSearchHint => 'Cherche dans tes chats';

  @override
  String get chatsSearchEmptyTitle => 'Aucun résultat';

  @override
  String get chatsSearchEmptyBody => 'Aucune conversation ne porte ce nom.';

  @override
  String get chatPreviewTemporalEmpty => 'Mode éphémère · rien n\'est gardé';

  @override
  String get chatPreviewTemporalMine => 'Toi : message éphémère';

  @override
  String get chatPreviewTemporal => 'Message éphémère';

  @override
  String get chatTemporalBadge => 'ÉPHÉMÈRE';

  @override
  String get conversationHeaderTemporal =>
      'Mode éphémère · disparaît une fois lu';

  @override
  String get conversationInputHintTemporal => 'Message éphémère…';

  @override
  String get conversationHintToTemporal =>
      'Fais glisser vers le haut pour le mode éphémère';

  @override
  String get conversationHintToFixed =>
      'Fais glisser vers le haut pour revenir au mode normal';

  @override
  String conversationOpenProfile(String name) {
    return 'Voir le profil de $name';
  }

  @override
  String get conversationSendPhoto => 'Envoyer une photo';

  @override
  String get conversationCallVoice => 'Appel vocal';

  @override
  String get conversationCallVideo => 'Appel vidéo';

  @override
  String get conversationOpenCamera => 'Ouvrir l\'appareil photo';

  @override
  String get conversationOpenGallery => 'Choisir dans la galerie';

  @override
  String get conversationVoiceNote => 'Note vocale';

  @override
  String get conversationStickers => 'Autocollants';

  @override
  String get chatVoiceTapHint => 'Touche pour enregistrer ; la flèche envoie';

  @override
  String get chatVoiceTapToSend => 'La flèche envoie';

  @override
  String get chatVoiceCancel => 'Jeter la note vocale';

  @override
  String get conversationSend => 'Envoyer';

  @override
  String get chatVoiceSend => 'Envoyer la note vocale';

  @override
  String get chatVoiceSlideCancel => 'Glisse pour annuler';

  @override
  String get chatVoiceCancelRelease => 'Relâche pour annuler';

  @override
  String get chatVoiceCancelled => 'Note vocale annulée';

  @override
  String get chatVoiceTooShort => 'Trop courte : enregistre un peu plus';

  @override
  String get chatVoiceMaxReached =>
      'Deux minutes maximum : on envoie ce qui est enregistré';

  @override
  String get chatVoiceNoPermission =>
      'moodi a besoin de l\'accès au micro pour enregistrer';

  @override
  String get chatVoiceRecordError => 'Impossible d\'enregistrer la note vocale';

  @override
  String get chatVoiceSendError => 'Impossible d\'envoyer la note vocale';

  @override
  String get chatVoicePlayError => 'Impossible de lire la note vocale';

  @override
  String get chatVoicePlay => 'Écouter la note vocale';

  @override
  String get chatVoicePause => 'Mettre la note vocale en pause';

  @override
  String get chatStickersTitle => 'Choisis un autocollant';

  @override
  String get chatSharedPlay => 'Lire';

  @override
  String get chatSharedForward => 'Transférer';

  @override
  String get callConnecting => 'Appel en cours…';

  @override
  String get callMinimize => 'Réduire l\'appel';

  @override
  String get callMore => 'Plus d\'options';

  @override
  String get callSwitchCamera => 'Changer de caméra';

  @override
  String get callToggleCamera => 'Caméra';

  @override
  String get callToggleMic => 'Micro';

  @override
  String get callToggleSpeaker => 'Haut-parleur';

  @override
  String get callHangup => 'Raccrocher';

  @override
  String get callPermissionDenied =>
      'Impossible d\'accéder à la caméra ou au micro';

  @override
  String get toastChatModeTemporal => 'Mode éphémère';

  @override
  String get toastChatModeFixed => 'Mode normal';

  @override
  String get toastChatModeError => 'Impossible de changer de mode.';

  @override
  String get toastProfileOpenError => 'Impossible d\'ouvrir son profil.';

  @override
  String get chatPhotoOnceTitle => 'Vue unique';

  @override
  String get chatPhotoViewerTitle => 'Photo';

  @override
  String get chatPhotoTapToView => 'Touchez pour voir la photo';

  @override
  String get chatVideoTapToPlay => 'Touche pour lire la vidéo';

  @override
  String get chatVideoNotYet =>
      'On ne peut pas encore envoyer de vidéo dans le chat';

  @override
  String get chatVideoViewerTitle => 'Vidéo';

  @override
  String get editorClose => 'Fermer';

  @override
  String get editorText => 'Ajouter du texte';

  @override
  String get editorSticker => 'Ajouter un sticker';

  @override
  String get editorDraw => 'Dessiner';

  @override
  String get editorSave => 'Enregistrer sur l\'appareil';

  @override
  String get editorUndo => 'Annuler';

  @override
  String get editorSaved => 'Téléchargée';

  @override
  String get editorSavedApp => 'Enregistrée dans le dossier de moodi';

  @override
  String get editorSaveError => 'Impossible de l\'enregistrer';

  @override
  String get editorAllowReplay => 'Autoriser à revoir';

  @override
  String get editorOnceOnly => 'Vue une seule fois';

  @override
  String get editorStaysInChat => 'Reste dans la conversation';

  @override
  String get editorSend => 'Envoyer';

  @override
  String get editorTextTitle => 'Écris quelque chose';

  @override
  String get editorTextHint => 'Ton texte';

  @override
  String get editorTextAdd => 'Ajouter';

  @override
  String get editorNoVideoTools =>
      'On ne peut pas encore écrire ni dessiner sur une vidéo';

  @override
  String get chatPhotoViewAgain => 'Revoir';

  @override
  String get chatPhotoOpenTitle => 'Ouvrir la photo';

  @override
  String chatPhotoOpenBody(String name) {
    return 'Elle ne s\'ouvre qu\'une seule fois. En la fermant, elle disparaît pour vous deux, et $name ne peut pas la renvoyer.';
  }

  @override
  String get chatPhotoOpenConfirm => 'Ouvrir une fois';

  @override
  String get chatPhotoOpenLater => 'Pas maintenant';

  @override
  String get chatPhotoOnceViewerNote => 'En la fermant, cette photo disparaît.';

  @override
  String get chatPhotoOnceLabel => 'Photo en vue unique';

  @override
  String chatPhotoOnceOpenedAt(String time) {
    return 'Ouverte à $time';
  }

  @override
  String get chatPhotoOnceOpenedGone => 'Ouverte. Elle n\'est plus là.';

  @override
  String get chatPhotoOnceExpired => 'Expirée sans être ouverte';

  @override
  String get chatPhotoOnceUnopened => 'Pas encore ouverte';

  @override
  String get chatPhotoOnceTapToOpen => 'S\'ouvre une fois, puis disparaît';

  @override
  String chatPhotoOnceSecondsLeft(int n) {
    return 'Il reste $n secondes';
  }

  @override
  String get filterNormal => 'Normal';

  @override
  String get filterByn => 'Noir et blanc';

  @override
  String get filterContraste => 'Contraste eleve';

  @override
  String get filterVintage => 'Vintage';

  @override
  String get filterSepia => 'Sepia';

  @override
  String get filterCalido => 'Chaud';

  @override
  String get filterFrio => 'Froid';

  @override
  String get filterSaturado => 'Sature';

  @override
  String get filterVinieta => 'Vignette';

  @override
  String get filterOrejas => 'Oreilles';

  @override
  String get filterCorazones => 'Coeurs';

  @override
  String get filterGafas => 'Lunettes de soleil';

  @override
  String get filterFlores => 'Fleurs';

  @override
  String get filterCorona => 'Couronne';

  @override
  String get filterComic => 'BD';

  @override
  String get filterNeon => 'Néon';

  @override
  String get filterSueno => 'Rêve';

  @override
  String get filterAureola => 'Auréole';

  @override
  String get cameraNoMic =>
      'La vidéo est sans son : le micro n’a pas pu être utilisé.';

  @override
  String get filterSombrero => 'Haut-de-forme';

  @override
  String get filterAuriculares => 'Casque';

  @override
  String get filterPerro => 'Toutou';

  @override
  String get filterGalleryTitle => 'Plus de filtres';

  @override
  String get filterGallerySubtitle =>
      'Active ceux que tu veux dans le carrousel.';

  @override
  String get filterGalleryServer =>
      'Téléchargés depuis le serveur (pas encore)';

  @override
  String get cameraFilterUnavailable =>
      'Ce filtre n\'est pas disponible ici : la photo part sans effet.';

  @override
  String get toastPhotoSendError => 'Impossible d\'envoyer la photo.';

  @override
  String get toastPhotoOpenError => 'Impossible d\'ouvrir la photo.';

  @override
  String get cameraTitle => 'Nouvelle photo';

  @override
  String get cameraOpening => 'Ouverture de l\'appareil photo…';

  @override
  String get cameraNoHttps =>
      'Le navigateur ne donne l\'appareil photo qu\'en HTTPS.';

  @override
  String get cameraUnavailable => 'Aucun appareil photo disponible ici.';

  @override
  String get cameraBlocked =>
      'Le navigateur bloque la caméra. Autorise-la depuis le cadenas de la barre d’adresse.';

  @override
  String get cameraBusy =>
      'La caméra ne démarre pas : un autre programme l\'utilise peut-être, ou le système la bloque.';

  @override
  String get cameraNoFlash => 'Cet appareil photo n\'a pas de flash.';

  @override
  String get cameraNow => 'Maintenant';

  @override
  String get cameraGallery => 'Galerie';

  @override
  String get publishQuestion => 'Avec quel mood ?';

  @override
  String get shareTitle => 'Partager';

  @override
  String get sharePublishedTitle => 'Publiée';

  @override
  String get shareCardFindMe => 'Retrouve-moi sur moodi !';

  @override
  String get shareCard24h => '24 h';

  @override
  String get shareDownloaded =>
      'Image téléchargée : mets-la toi-même dans ta story';

  @override
  String shareNoApp(String app) {
    return 'Tu n\'as pas $app sur ce téléphone';
  }

  @override
  String get shareSomeApp => 'cette appli';

  @override
  String get shareError => 'Impossible de partager la carte.';

  @override
  String get profileTitle => 'Mon profil';

  @override
  String get profileChooseMood => 'Choisis ton mood';

  @override
  String get editProfileTitle => 'Modifier le profil';

  @override
  String get fieldName => 'Prénom';

  @override
  String get fieldBio => 'Description';

  @override
  String get fieldAge => 'Âge';

  @override
  String editProfileAgeValue(int age, String date) {
    return '$age ans · $date';
  }

  @override
  String get toastProfileUpdated => 'Profil mis à jour';

  @override
  String get photoSourceCamera => 'Prendre une photo';

  @override
  String get photoSourceGallery => 'Choisir dans la galerie';

  @override
  String get sectionHighlights => 'Stories à la une';

  @override
  String get sectionPhotosToday => 'Tes photos du jour';

  @override
  String get photosTodayNote => 'Elles durent 24 h';

  @override
  String get storyNew => 'Nouvelle';

  @override
  String get storyHighlighted => 'À la une';

  @override
  String get gridUpload => 'Ajouter';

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
    return 'Story · $left';
  }

  @override
  String get viewerStoryHighlighted => 'Story à la une';

  @override
  String get viewerProfilePhoto => 'Photo de profil';

  @override
  String get viewerLoadError => 'Impossible de charger la photo';

  @override
  String get storyUnhighlight => 'Enlever de la une';

  @override
  String get storyHighlight => 'Mettre à la une sur mon profil';

  @override
  String get toastStoryWillExpire =>
      'À l’expiration, elle ira dans tes archives';

  @override
  String get toastStoryKept => 'Elle restera sur ton profil, à la une';

  @override
  String get storyMenuTitle => 'Story';

  @override
  String get storyUnhighlightExpiredHint =>
      'Déjà expirée : elle sera supprimée pour toujours';

  @override
  String get highlightEmptyHint =>
      'Cette story à la une n\'a plus aucune story.';

  @override
  String get highlightEditTitle => 'Modifier la story à la une';

  @override
  String get highlightEditScreenTitle => 'Modifier';

  @override
  String get highlightTabSelected => 'Sélectionnées';

  @override
  String get highlightTabStories => 'Stories';

  @override
  String get highlightNameHint => 'Nom de la story à la une';

  @override
  String get highlightChooseLabel => 'Choisis les stories';

  @override
  String get highlightNoStories =>
      'Tu n\'as pas encore de stories à la une à regrouper.';

  @override
  String get highlightDelete =>
      'Supprimer la story à la une (tes stories restent)';

  @override
  String get highlightArchive =>
      'Archiver la story à la une (elle quitte ton profil)';

  @override
  String get highlightSendTo => 'Envoyer à...';

  @override
  String get highlightSendToEmpty =>
      'Tu n\'as encore aucun chat ni groupe ouvert';

  @override
  String highlightSendMessage(String nombre) {
    return 'Regarde ma story à la une « $nombre » sur mon profil';
  }

  @override
  String get highlightEditCover => 'Modifier la couverture';

  @override
  String get highlightDoneButton => 'Terminé';

  @override
  String get toastHighlightArchived => 'Story à la une archivée';

  @override
  String get toastHighlightSent => 'Envoyé';

  @override
  String get toastLinkCopied => 'Lien copié';

  @override
  String get highlightAddTitle => 'Ajouter à la une';

  @override
  String get highlightNewOne => 'Créer une story à la une';

  @override
  String get highlightNewTitle => 'Nouvelle story à la une';

  @override
  String get toastHighlightSaved => 'Story à la une enregistrée.';

  @override
  String get toastHighlightDeleted => 'Story à la une supprimée';

  @override
  String get toastHighlightError =>
      'Impossible d\'enregistrer la story à la une.';

  @override
  String get toastHighlightAlready => 'Cette story est déjà à la une.';

  @override
  String get musicAskTitle => 'Tu mets de la musique ?';

  @override
  String get musicAskBody =>
      'Musique libre de droits, de la bibliothèque Pixabay. C\'est facultatif.';

  @override
  String get musicAskYes => 'Chercher un titre';

  @override
  String get musicAskNo => 'Publier sans musique';

  @override
  String get musicPickerTitle => 'Musique pour ta story';

  @override
  String get musicSearchHint => 'Cherche un titre';

  @override
  String get musicSearchEmpty => 'Aucun résultat. Essaie un autre mot.';

  @override
  String get musicSearchError =>
      'Impossible de chercher de la musique pour l\'instant.';

  @override
  String get musicNotConfigured =>
      'La musique n\'est pas encore dispo : il manque la clé Pixabay.';

  @override
  String get musicTrimStart => 'Commence à';

  @override
  String get musicTrimLength => 'Dure';

  @override
  String get musicPlayPreview => 'Écouter l\'extrait';

  @override
  String get musicStopPreview => 'Arrêter';

  @override
  String get musicPreviewError => 'Impossible de lire ce titre.';

  @override
  String get musicAttach => 'Ajouter à la story';

  @override
  String get musicChangeSong => 'Changer de titre';

  @override
  String get storyRemoveForeverTitle => 'Enlever de la une ?';

  @override
  String get storyRemoveForeverBody =>
      'Cette story a déjà expiré : seule sa mise à la une la garde sur ton profil. Si tu l\'enlèves, elle est supprimée pour toujours et ne peut pas être récupérée.';

  @override
  String get storyRemoveForeverConfirm => 'Enlever et supprimer';

  @override
  String get toastStoryRemovedForever => 'Story supprimée pour toujours';

  @override
  String get toastStoryHighlightError => 'Impossible de changer. Réessaie.';

  @override
  String get makeMainPhoto => 'En faire ma photo principale';

  @override
  String get toastMainPhoto => 'C\'est ta photo principale';

  @override
  String get toastPhotoDeleted => 'Photo supprimée';

  @override
  String get toastPhotoDeleteError => 'Suppression impossible.';

  @override
  String get toastUploadingPhoto => 'Envoi de la photo…';

  @override
  String get toastStoryPublished =>
      'Story publiée · au bout de 24 h elle passe aux archives';

  @override
  String get toastPhotoAdded => 'Photo ajoutée';

  @override
  String get toastPhotoUploadError => 'Impossible d\'envoyer la photo.';

  @override
  String get toastCameraOpenError => 'Impossible d\'ouvrir l\'appareil photo.';

  @override
  String get toastPhotoTakeError => 'Impossible de prendre la photo.';

  @override
  String get toastGalleryError => 'Impossible d\'ouvrir la galerie.';

  @override
  String get toastPublishError => 'Impossible de publier la photo.';

  @override
  String get photoErrorSignIn => 'Tu dois te connecter.';

  @override
  String get photoErrorType =>
      'Ce fichier n\'est pas une photo (JPG, PNG ou WebP).';

  @override
  String get photoErrorSize => 'La photo est trop lourde (8 Mo maximum).';

  @override
  String get photoErrorOneTimeSize =>
      'La photo est trop lourde pour l\'envoyer en vue unique.';

  @override
  String get photoErrorPermission =>
      'Tu n\'as pas le droit d\'envoyer cette photo.';

  @override
  String get storyMine => 'Ta story';

  @override
  String storyMineLeft(String left) {
    return 'Ta story · $left';
  }

  @override
  String get storyViewersHint => 'Vu par';

  @override
  String get storyViewersTitle => 'Vu par';

  @override
  String get storyViewersEmpty => 'Personne ne l\'a encore vue.';

  @override
  String get storyLikesTitle => 'J\'aime';

  @override
  String get storyLikesEmpty => 'Personne n\'a encore mis de j\'aime.';

  @override
  String get storyStatsError => 'Chargement impossible. Réessaie plus tard.';

  @override
  String get storyStatsNoAnswer =>
      'La liste n\'est pas arrivée. Vérifie ta connexion.';

  @override
  String get storyLikeGive => 'J\'aime cette story';

  @override
  String get storyLikeRemove => 'Retirer le j\'aime de cette story';

  @override
  String get storyStatsSettings => 'Réglages de la story';

  @override
  String get storyStatsForward => 'Transférer';

  @override
  String get storyStatsSoon => 'Bientôt disponible';

  @override
  String get storyStatsDeleteTitle => 'Supprimer cette story ?';

  @override
  String get storyStatsDeleteBody =>
      'Elle est supprimée pour toujours : elle disparaît de ton profil et pour ceux qui ne l\'ont pas encore vue.';

  @override
  String get storyExpired => 'expirée';

  @override
  String storyLeftMinutes(int minutes) {
    return 'il reste $minutes min';
  }

  @override
  String storyLeftHours(int hours) {
    return 'il reste $hours h';
  }

  @override
  String storyReplyHint(String name) {
    return 'Répondre à $name…';
  }

  @override
  String get storyReplyNeedsMood =>
      'Pour lui écrire, il faut d’abord vous connecter.';

  @override
  String get storyMenuReport => 'Signaler cette story';

  @override
  String get storyMenuProfileOptions => 'Plus d\'options du profil';

  @override
  String storyOpenProfile(String name) {
    return 'Voir le profil de $name';
  }

  @override
  String get storyA11yMenu => 'Plus d\'options de la story';

  @override
  String get storyA11yClose => 'Fermer la story';

  @override
  String get toastReplySent => 'Réponse envoyée';

  @override
  String get toastReplyError => 'Impossible d\'envoyer la réponse.';

  @override
  String get agoNow => 'à l\'instant';

  @override
  String agoMinutes(int minutes) {
    return 'il y a $minutes min';
  }

  @override
  String agoHours(int hours) {
    return 'il y a $hours h';
  }

  @override
  String get heartsTitle => 'Cœurs';

  @override
  String get heartsToday => 'cœurs aujourd\'hui';

  @override
  String get heartsTotal => 'au total';

  @override
  String get heartsEmptyTitle => 'Pas encore de cœurs';

  @override
  String get heartsEmptyBody =>
      'Ils apparaissent quand quelqu\'un t\'en envoie un, avec son nom.';

  @override
  String get heartsAnonRow => 'Un cœur d\'avant, sans nom';

  @override
  String heartsCountRow(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count cœurs',
      one: '1 cœur',
      zero: '0 cœur',
    );
    return '$_temp0';
  }

  @override
  String heartsMoreRow(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count cœurs de plus',
      one: '1 cœur de plus',
      zero: '0 cœur de plus',
    );
    return '$_temp0';
  }

  @override
  String heartsNightSummary(String day) {
    return '$day soir';
  }

  @override
  String heartsBetween(String from, String to) {
    return 'entre $from et $to';
  }

  @override
  String heartsDayHeading(String day, int dayNumber, String month) {
    return '$day $dayNumber $month';
  }

  @override
  String get toastHeartSent => 'Cœur envoyé !';

  @override
  String get toastHeartSentPlain => 'Cœur envoyé';

  @override
  String get toastHeartRemoved => 'Cœur retiré';

  @override
  String get toastHeartError => 'Impossible de mettre à jour le cœur.';

  @override
  String get settingsTitle => 'Réglages';

  @override
  String get settingsSectionAccount => 'Compte';

  @override
  String get settingsSectionPrivacy => 'Confidentialité';

  @override
  String get settingsSectionAbout => 'À propos de moodi';

  @override
  String get settingsNotifications => 'Notifications';

  @override
  String get settingsBlockedUsers => 'Utilisateurs bloqués';

  @override
  String get settingsHideProfile => 'Masquer mon profil';

  @override
  String get settingsHideProfileSubtitle =>
      'Personne ne te voit dans À côté et toi non plus tu ne vois personne.';

  @override
  String get settingsShareLocation => 'Partager ma position';

  @override
  String get settingsShareLocationSubtitle =>
      'Indispensable pour que À côté fonctionne. Toujours activé.';

  @override
  String get settingsBluetooth => 'Détecter en Bluetooth';

  @override
  String get settingsBluetoothSubtitle =>
      'À l\'intérieur le GPS se trompe. Le Bluetooth voit qui est vraiment avec toi. Toujours activé.';

  @override
  String get settingsLanguage => 'Langue';

  @override
  String get settingsLanguageSystem => 'Celle du téléphone';

  @override
  String get settingsHelp => 'Aide et contact';

  @override
  String get settingsSignOut => 'Se déconnecter';

  @override
  String get settingsDeleteAccount => 'Supprimer le compte';

  @override
  String settingsVersion(String version) {
    return 'moodi $version';
  }

  @override
  String get notifPrefsWhen => 'Me prévenir quand';

  @override
  String get notifPrefsIncoming => 'Quelqu\'un m\'envoie une demande de mood';

  @override
  String get notifPrefsAccepted => 'On accepte ma demande de mood';

  @override
  String get notifPrefsMessage => 'Je reçois un message';

  @override
  String get notifPrefsExpiring => 'Mon mood est sur le point d\'expirer';

  @override
  String get notifPrefsHow => 'Comment';

  @override
  String get notifPrefsSound => 'Son';

  @override
  String get notifPrefsVibration => 'Vibration';

  @override
  String get notifPrefsSchedule => 'Horaires';

  @override
  String get notifPrefsDndDay => 'Ne pas déranger en journée';

  @override
  String get notifPrefsDndDaySubtitle => 'Aucune alerte entre 09:00 et 19:00.';

  @override
  String get blockedNotice =>
      'Vous ne vous voyez pas dans À côté et vous ne pouvez pas vous écrire. Ils ne savent pas que tu les as bloqués.';

  @override
  String get blockedEmptyTitle => 'Tu n\'as bloqué personne';

  @override
  String get blockedEmptyBody => 'Ceux que tu bloques apparaîtront ici.';

  @override
  String get blockedUnblock => 'Débloquer';

  @override
  String get deleteConfirmWord => 'SUPPRIMER';

  @override
  String get deleteTitle => 'Sûr de vouloir supprimer ton compte ?';

  @override
  String get deleteSubtitle => 'C\'est irréversible.';

  @override
  String get deleteBulletProfile =>
      'Ton profil, ta photo et tes moods sont supprimés.';

  @override
  String get deleteBulletChats => 'Toutes tes conversations sont supprimées.';

  @override
  String get deleteBulletFindable =>
      'Plus personne ne pourra te retrouver avec ce profil.';

  @override
  String deletePrompt(String word) {
    return 'Écris $word pour confirmer';
  }

  @override
  String get deleteInputHint => 'Écris-le ici';

  @override
  String get deleteReady => 'C\'est bon. Le bouton du bas est actif.';

  @override
  String get deleteNotReady => 'Le bouton s\'active quand tu écris le mot.';

  @override
  String get deleteButton => 'Supprimer mon compte';

  @override
  String get legalTermsTitle => 'Conditions générales';

  @override
  String get legalPrivacyTitle => 'Politique de confidentialité';

  @override
  String legalLastUpdated(String date) {
    return 'Dernière mise à jour : $date';
  }

  @override
  String get toastMoodUpdated => 'Mood mis à jour';

  @override
  String get toastMoodCleared => 'Mood désactivé';

  @override
  String get toastMoodSaveError => 'Impossible d\'enregistrer le mood.';

  @override
  String get toastEstadoUpdated => 'Mood mis à jour';

  @override
  String get toastEstadoSaveError => 'Impossible d’enregistrer le mood.';

  @override
  String get toastEstadoRemoveError => 'Impossible de retirer le mood.';

  @override
  String get toastRequestSent => 'Demande de mood envoyée';

  @override
  String get toastRequestError => 'Impossible d\'envoyer la demande.';

  @override
  String get toastRequestWithdrawn => 'Demande retirée';

  @override
  String get toastRequestWithdrawError => 'Impossible de la retirer. Réessaie.';

  @override
  String get toastMessageSendError => 'Impossible d\'envoyer. Réessaie.';

  @override
  String get toastMuted => 'Alertes coupées';

  @override
  String get toastReportThanks => 'Merci. On va regarder ça.';

  @override
  String get toastReportError => 'Impossible de signaler. Réessaie.';

  @override
  String toastBlocked(String name) {
    return 'Tu as bloqué $name';
  }

  @override
  String get toastBlockError => 'Impossible de bloquer. Réessaie.';

  @override
  String get toastUnblockError => 'Impossible de débloquer.';

  @override
  String get toastDeleteError => 'Impossible de supprimer. Réessaie.';

  @override
  String get toastHelp => 'Écris-nous depuis le site';

  @override
  String get homeFeaturedMoods => 'Moods en vedette';

  @override
  String get homeFeaturedLive => 'Ce qui se porte près de toi';

  @override
  String get homeFeaturedFallback => 'Pour commencer';

  @override
  String homeFeaturedCount(int count) {
    return '$count maintenant';
  }

  @override
  String get homeStoriesNear => 'Stories près de toi';

  @override
  String get homeStoriesEmpty =>
      'Personne près de toi n\'a encore rien publié.';

  @override
  String get homeStoriesA11yAdd => 'Publier une story';

  @override
  String storyOnceA11y(String name) {
    return 'Story à voir une fois de $name';
  }

  @override
  String get storyOnceSeen => 'Vue';

  @override
  String get storyOnceOpenTitle => 'Une seule fois';

  @override
  String storyOnceOpenBody(String name) {
    return 'C\'est la story de $name et elle ne se voit qu\'une fois : l\'ouvrir la consomme.';
  }

  @override
  String get storyOnceOpenConfirm => 'La voir maintenant';

  @override
  String get storyOnceAlreadySeen => 'Tu as déjà vu cette story';

  @override
  String get storyOnceOpenError =>
      'Impossible de l\'ouvrir. Elle n\'est peut-être plus là.';

  @override
  String get storyPublishTitle => 'Publier une story';

  @override
  String get storyPublishNormal => 'Story normale';

  @override
  String get storyPublishNormalBody =>
      'Dure 24 h et peut être revue autant de fois qu\'ils veulent.';

  @override
  String get storyPublishOnce => 'À voir une fois';

  @override
  String get storyPublishOnceBody =>
      'Chacun l\'ouvre une fois, puis elle disparaît.';

  @override
  String get toastStoryOncePublished => 'Story à voir une fois publiée';

  @override
  String get createMoodTitle => 'Crée ton mood';

  @override
  String get createMoodBody =>
      'Compose ta boule sur mesure et ajoute ta phrase. Les gens près de toi la verront telle que tu l\'écris.';

  @override
  String get createMoodPreview => 'Aperçu';

  @override
  String get createMoodEmojiLabel => 'Emoji';

  @override
  String get createMoodEmojiHint =>
      'Touche l\'un de ceux du dessous ou saisis le tien au clavier.';

  @override
  String get createMoodEmojiError => 'Ce doit être un emoji, et un seul.';

  @override
  String get createMoodTextLabel => 'Ton mood';

  @override
  String get createMoodTextHint => 'Comment tu es aujourd\'hui';

  @override
  String createMoodTextCount(int count) {
    return 'Il reste $count caractères';
  }

  @override
  String get createMoodFamilyLabel => 'Mood dont il dépend';

  @override
  String get createMoodFamilyHelp =>
      'Un mood inventé n\'a pas de couleur propre : il hérite de celle que tu choisis, et c\'est elle qui décide qui te trouve en filtrant.';

  @override
  String get createMoodSave => 'Utiliser ce mood';

  @override
  String get createMoodNeedsText => 'Écris ta phrase pour pouvoir l’utiliser.';

  @override
  String estadosCreateOwn(String texto) {
    return 'Créer « $texto »';
  }

  @override
  String get toastMoodPropioSet => 'Ton mood est en place';

  @override
  String get toastMoodPropioError =>
      'Impossible d\'enregistrer ton mood. Réessaie.';

  @override
  String moodPeopleCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count personnes dans ce mood',
      one: '1 personne dans ce mood',
    );
    return '$_temp0';
  }

  @override
  String get moodShortConocerGente => 'Rencontrer';

  @override
  String get homeFeaturedUsed => 'les plus utilisés';

  @override
  String get homeZoneMoods => 'Moods du coin';

  @override
  String get archiveTitle => 'Archives des stories';

  @override
  String get archiveTabArchive => 'Archives';

  @override
  String get archiveTabLikes => 'J\'aime';

  @override
  String get archiveTabCalendar => 'Calendrier';

  @override
  String get archiveTabLocation => 'Lieu';

  @override
  String get archiveEmpty =>
      'Tes stories apparaîtront ici quand elles expirent.';

  @override
  String get archiveEmptyNote =>
      'Pas besoin de marquer quoi que ce soit : à l’expiration, toutes tes stories sont gardées ici.';

  @override
  String get archiveLikesEmpty =>
      'On ne garde pas encore les « j\'aime » de tes stories.';

  @override
  String get archiveLikesEmptyNote =>
      'Dès qu\'on commence à les compter, tu verras ici tes stories avec le plus de j\'aime.';

  @override
  String get archiveLikesNone =>
      'Aucune de tes anciennes stories n\'a encore de « j\'aime ».';

  @override
  String get archiveLocationEmpty =>
      'On ne garde pas encore le lieu de tes stories.';

  @override
  String get archiveLocationNote =>
      'En publiant une story on garde seulement la photo, la date et le mood : jamais où tu étais.';

  @override
  String get archivePrivacy =>
      'Toi seul peux voir tes archives. Tes stories expirées sont gardées ici en privé.';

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
  String get emojiTabFace => 'Visage';

  @override
  String get emojiTabSkin => 'Couleur';

  @override
  String get emojiTabEyes => 'Yeux';

  @override
  String get emojiTabMouth => 'Bouche';

  @override
  String get emojiTabBackground => 'Fond';

  @override
  String get emojiTabExtras => 'Ajouts';

  @override
  String get emoji3dTabCaras => 'Visages';

  @override
  String get emoji3dTabCorazones => 'Cœurs';

  @override
  String get emoji3dTabGestos => 'Gestes';

  @override
  String get emoji3dTabAnimales => 'Animaux';

  @override
  String get emoji3dTabComida => 'Nourriture';

  @override
  String get emoji3dTabFiesta => 'Fête';

  @override
  String get emoji3dTabCosas => 'Choses';

  @override
  String get emoji3dTabBola => 'Boule';

  @override
  String get emojiRandom => 'Surprends-moi';

  @override
  String emojiExtrasHint(int count) {
    return 'Jusqu’à $count à la fois.';
  }

  @override
  String get misMoodsTitle => 'Mes moods';

  @override
  String misMoodsCount(int count, int max) {
    return '$count sur $max';
  }

  @override
  String get misMoodsSaveHint =>
      'Il sera enregistré dans Mes moods pour le remettre un autre jour.';

  @override
  String misMoodsFull(int count) {
    return 'Tu as déjà $count moods enregistrés : supprimes-en un pour enregistrer celui-ci.';
  }

  @override
  String get misMoodsDelete => 'Supprimer';

  @override
  String get misMoodsDeleteTitle => 'Supprimer ce mood ?';

  @override
  String misMoodsDeleteBody(String texto) {
    return '« $texto » disparaîtra de Mes moods. Celui que tu portes maintenant ne change pas.';
  }

  @override
  String get toastMiMoodDeleted => 'Mood supprimé';

  @override
  String get toastMiMoodError =>
      'Impossible d’enregistrer dans Mes moods. Réessaie.';

  @override
  String get commonBack => 'Retour';

  @override
  String get commonAdd => 'Ajouter';

  @override
  String get storyEditorText => 'Texte';

  @override
  String get storyEditorSticker => 'Stickers';

  @override
  String get storyEditorMusic => 'Musique';

  @override
  String get storyEditorDraw => 'Dessiner';

  @override
  String get storyEditorVeil => 'Voile';

  @override
  String get storyEditorDone => 'Terminé';

  @override
  String get storyEditorCaption => 'Ajoute une légende...';

  @override
  String get storyEditorSend => 'Partager';

  @override
  String get storyEditorAudience => 'Ta story';

  @override
  String get storyEditorFlattenError =>
      'Impossible d\'incruster les calques : la photo est publiée telle quelle.';

  @override
  String get storyLocationHint => 'Tu es où ?';

  @override
  String get storyTextHint => 'Écris quelque chose';

  @override
  String get storyTextSize => 'Taille du texte';

  @override
  String get storyTextColor => 'Couleur';

  @override
  String get storyTextAlign => 'Alignement';

  @override
  String get storyTextHighlight => 'Surlignage';

  @override
  String get storyTextEffects => 'Effets';

  @override
  String get storyTextEffectNone => 'Normal';

  @override
  String get storyTextEffectShadow => 'Ombre';

  @override
  String get storyTextEffectNeon => 'Néon';

  @override
  String get storyTextEffectOutline => 'Contour';

  @override
  String get storyTextMention => 'Mentionner';

  @override
  String get storyTextLocation => 'Lieu';

  @override
  String get musicTabForYou => 'Pour toi';

  @override
  String get musicTabTrending => 'Du moment';

  @override
  String get musicTabSaved => 'Enregistrées';

  @override
  String get musicTabMoodi => 'De moodi';

  @override
  String get musicSave => 'Enregistrer';

  @override
  String get musicUnsave => 'Retirer des enregistrées';

  @override
  String get musicSavedEmpty =>
      'Tu n\'as encore enregistré aucun titre. Touche le marque-page pour en garder un.';

  @override
  String get musicStickerNone => 'Sans sticker';

  @override
  String get musicStickerNoneHint => 'Ça joue, mais ça ne se voit pas';

  @override
  String get musicStickerVinyl => 'Vinyle';

  @override
  String get musicStickerCover => 'Pochette';

  @override
  String get musicStickerCard => 'Carte';

  @override
  String get musicStickerLyrics => 'Musique seule';

  @override
  String get musicNone => 'Sans musique';

  @override
  String get musicRestore => 'Mettre de la musique';

  @override
  String musicFragmentSeconds(int n) {
    return '$n secondes';
  }

  @override
  String musicTrimHint(int desde, int hasta) {
    return 'De la seconde $desde à $hasta';
  }

  @override
  String get musicCatalogOffline =>
      'Le catalogue ne répond pas : voici les morceaux de moodi.';

  @override
  String get musicCatalogCached =>
      'Pas de connexion au catalogue : voici les derniers résultats gardés.';

  @override
  String get highlightsEmpty =>
      'Ici restent les stories que tu mets à la une : elles restent sur ton profil même après l’expiration.';

  @override
  String get highlightNewScreenTitle => 'Ajouter au contenu';

  @override
  String get highlightNextButton => 'Suivant';

  @override
  String get highlightNoPastStories => 'Tu n\'as encore publié aucune story.';

  @override
  String get highlightPublishStory => 'Publier une story';

  @override
  String get profileFollow => 'Suivre';

  @override
  String get profileUnfollow => 'Ne plus suivre';

  @override
  String get profileFollowRequested => 'Demande envoyée';

  @override
  String get profilePrivateLocked =>
      'Profil privé. Suivez cette personne pour voir ce qu’elle publie.';

  @override
  String get settingsPrivateProfile => 'Profil privé';

  @override
  String get settingsPrivateProfileSubtitle =>
      'Seules les personnes qui vous suivent verront vos stories, vos moments forts et vos photos. Votre nom, votre photo et votre mood restent visibles, et vous apparaissez toujours dans À proximité.';

  @override
  String get settingsFollowRequests => 'Demandes d’abonnement';

  @override
  String get followRequestsTitle => 'Demandes d’abonnement';

  @override
  String get followRequestsEmpty => 'Aucune demande en attente.';

  @override
  String get followRequestAccept => 'Accepter';

  @override
  String get followRequestReject => 'Refuser';

  @override
  String get toastFollowRequestSent =>
      'Demande envoyée. Nous vous préviendrons de la réponse.';

  @override
  String get toastFollowError => 'Ça n’a pas marché. Réessayez.';

  @override
  String get settingsChatFollowersOnly => 'Seules les personnes qui me suivent';

  @override
  String get settingsChatFollowersOnlySubtitle =>
      'Les personnes qui vous suivent pourront vous écrire directement, que ce soit activé ou non. Activé, les autres ne pourront même pas vous envoyer une demande de mood ; l’exception, ce sont les personnes que vous suivez, car suivre quelqu’un dit déjà que ça vous intéresse.';

  @override
  String get profileChatClosed =>
      'Cette personne ne reçoit de messages que des personnes qui la suivent. Suivez-la et vous pourrez lui écrire directement.';

  @override
  String get personDirectNotice =>
      'Vous la suivez, vous pouvez donc lui écrire directement.';

  @override
  String get coverPhotoTitle => 'Photo de couverture';

  @override
  String get coverAddOnTop => 'Ajouter par-dessus';

  @override
  String get coverAddButton => 'Ajouter';

  @override
  String get coverHint =>
      'Fais glisser pour déplacer ; zoome ou tourne avec la molette ou les boutons. Ce qui est dans le cadre, c’est ce qu’on verra.';

  @override
  String get coverLayerBackground => 'Fond';

  @override
  String coverLayerOnTop(int n) {
    return 'Dessus $n';
  }

  @override
  String get coverRotate => 'Tourner';

  @override
  String get coverCenter => 'Centrer';

  @override
  String get coverChange => 'Changer';

  @override
  String get coverRemove => 'Retirer';

  @override
  String get chatPreviewPhoto => 'Photo';

  @override
  String conversationModeTemporalNotice(String name) {
    return '$name a activé le mode éphémère. Ce que vous écrivez disparaît dès que l\'autre personne le lit.';
  }

  @override
  String conversationModeFixedNotice(String name) {
    return '$name est revenu au mode normal. Les nouveaux messages restent dans la conversation.';
  }

  @override
  String get notifSomeone => 'Quelqu\'un';

  @override
  String notifChatOpened(String name) {
    return '$name a ouvert une conversation avec toi';
  }

  @override
  String notifMoodRequest(String name) {
    return '$name t\'a envoyé une demande de mood';
  }

  @override
  String notifMoodAccepted(String name) {
    return '$name a accepté ta demande de mood';
  }

  @override
  String notifMoodAcceptedByMe(String name) {
    return 'Tu as accepté la demande de mood de $name';
  }

  @override
  String notifMessageOnce(String name) {
    return '$name t\'a envoyé une photo en vue unique';
  }

  @override
  String notifMessageTemporal(String name) {
    return '$name t\'a envoyé un message éphémère';
  }

  @override
  String notifMessageVoice(String name) {
    return '$name t\'a envoyé une note vocale';
  }

  @override
  String notifMessagePhoto(String name) {
    return '$name t\'a envoyé une photo';
  }

  @override
  String notifMessageText(String name, String text) {
    return '$name : $text';
  }

  @override
  String notifMoodExpired(String mood) {
    return 'Ton mood $mood a expiré';
  }

  @override
  String get profileFollowers => 'Abonnés';

  @override
  String get profileFollowing => 'Abonnements';

  @override
  String get profileLikes => 'J\'aime';

  @override
  String get followsTitle => 'Abonnés et abonnements';

  @override
  String get followsSearchHint => 'Rechercher par nom';

  @override
  String get followsFollowersEmpty => 'Personne ne vous suit encore.';

  @override
  String get followsFollowingEmpty => 'Vous ne suivez encore personne.';

  @override
  String get followsNoResults => 'Personne de ce nom.';

  @override
  String get followsNotFollowingBack => 'Vous ne le suivez pas';

  @override
  String get followsOnlyNotFollowingBack =>
      'Seulement ceux que vous ne suivez pas';

  @override
  String get discoverTitle => 'Découvrir des personnes';

  @override
  String get discoverRequestsSection => 'Demandes d’abonnement';

  @override
  String get discoverSeeAll => 'Tout voir';

  @override
  String get discoverConfirm => 'Confirmer';

  @override
  String get discoverDelete => 'Supprimer';

  @override
  String get discoverNoRequests => 'Vous n’avez aucune demande en attente.';

  @override
  String get discoverSuggestionsSection => 'Suggestions pour vous';

  @override
  String get discoverNoSuggestions =>
      'Personne à suggérer pour l’instant. Sortez avec votre mood et revenez.';

  @override
  String get discoverDismiss => 'Ignorer';

  @override
  String get discoverReasonFollowsYou => 'Vous suit';

  @override
  String get discoverReasonHeart => 'Vous lui avez donné un cœur';

  @override
  String get discoverReasonSameMoodNearby =>
      'Près de vous et dans le même mood';

  @override
  String get discoverReasonNearby => 'Vous vous êtes croisés tout près';

  @override
  String get discoverNearbyNow => 'Tout près de vous';

  @override
  String get discoverSameMoodNow => 'Dans le même mood que vous';

  @override
  String discoverRequestedAgo(String cuando) {
    return 'demandé $cuando';
  }

  @override
  String get discoverFollowRequestError => 'Ça n’a pas marché, réessayez.';

  @override
  String get discoverDismissError => 'Impossible d’ignorer.';

  @override
  String agoDays(int days) {
    return 'il y a $days j';
  }

  @override
  String agoWeeks(int weeks) {
    return 'il y a $weeks sem';
  }

  @override
  String get notificationsLast7Days => '7 derniers jours';

  @override
  String get notificationsLast30Days => '30 derniers jours';

  @override
  String get notificationsOlder => 'Plus anciens';

  @override
  String notificationsFollowRequestsSummary(String name, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$name et $count autres personnes',
      one: '$name et 1 autre personne',
      zero: '$name',
    );
    return '$_temp0';
  }

  @override
  String notificationsFollowRequestsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count personnes veulent vous suivre',
      one: '1 personne veut vous suivre',
    );
    return '$_temp0';
  }

  @override
  String get settingsAgeRange => 'À quels âges vous apparaissez';

  @override
  String get settingsAgeRangeHelp =>
      'Seules les personnes dont l’âge est dans cette plage vous verront dans À proximité. Cela ne change pas qui vous voyez.';

  @override
  String get settingsAgeRangeAll => 'Sans filtre : tout le monde vous voit';

  @override
  String settingsAgeRangeSpan(int from, int to) {
    return 'De $from à $to';
  }

  @override
  String settingsAgeRangeSpanUp(int from, int to) {
    return 'De $from à $to et plus';
  }

  @override
  String settingsAgeRangeShortUp(int from, int to) {
    return '$from – $to et plus';
  }

  @override
  String get settingsAgeRangeMinNote =>
      'Pas en dessous de 18 ans : les 14-17 ans sont dans un espace à part et ne croisent jamais les adultes.';

  @override
  String get settingsAgeRangeMinorFixed =>
      'Comme tu as moins de 18 ans, tu es dans l’espace des 14-17 ans : seules les personnes de cet âge te voient, et tu ne vois que des personnes de cet âge. Ce n’est pas modifiable. À 18 ans, tu passeras dans l’espace des adultes.';

  @override
  String get moodSoloAdultos =>
      'Dans l’espace des 14-17 ans, on ne peut pas mettre de moods de fête ni de textes qui parlent d’alcool.';

  @override
  String get profileUnder14 =>
      'Tu dois avoir au moins 14 ans pour utiliser moodi.';

  @override
  String get profileMinorNotice =>
      'Comme tu as moins de 18 ans, tu rejoindras l’espace des 14-17 ans, séparé de celui des adultes, avec un profil privé par défaut. Nous te conseillons d’en parler avec ta mère, ton père ou ton tuteur.';

  @override
  String get toastSaved => 'Enregistré.';

  @override
  String get toastSaveError => 'Impossible d’enregistrer.';

  @override
  String homeMoodActiveUntil(String time) {
    return 'actif jusqu’à $time';
  }

  @override
  String get homeChangeMood => 'Changer de mood';

  @override
  String get chooseMoodTitle => 'Choisissez votre mood';

  @override
  String chooseMoodSubtitle(int count) {
    return '$count moods · ou créez le vôtre';
  }

  @override
  String get chooseMoodCreateTitle => 'Créer votre mood';

  @override
  String get chooseMoodCreateBody =>
      'Donnez-lui un nom, un emoji et une couleur';

  @override
  String chooseMoodPeopleNearby(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count personnes à proximité',
      one: '1 personne à proximité',
      zero: 'Personne à proximité pour l’instant',
    );
    return '$_temp0';
  }

  @override
  String chooseMoodSave(String name) {
    return 'Enregistrer « $name »';
  }

  @override
  String get chooseMoodResults => 'Résultats';

  @override
  String get chooseMoodNoResults => 'Rien à ce nom. Vous pouvez le créer.';

  @override
  String notificationsMessageCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count messages',
      one: '1 message',
    );
    return '$_temp0';
  }

  @override
  String get homeSearchPeople => 'Rechercher des personnes';

  @override
  String get searchPeopleScope =>
      'Parmi les personnes près de vous en ce moment';

  @override
  String get searchPeopleEmpty => 'Personne de ce nom dans les parages.';

  @override
  String get searchPeopleHint => 'Tapez un nom pour chercher.';

  @override
  String notificationsGroupCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count notifications',
      one: '1 notification',
    );
    return '$_temp0';
  }

  @override
  String get personNoContentTitle => 'Rien de publié pour l’instant';

  @override
  String get cameraPickInstead => 'Tu peux choisir une photo que tu as déjà.';

  @override
  String get searchPeopleTooMany => 'Trop de recherches. Attends un instant.';

  @override
  String get musicTabAll => 'Toutes';

  @override
  String get musicGenreLofi => 'Lo-fi';

  @override
  String get musicGenreDance => 'Dance';

  @override
  String get musicGenreChill => 'Chill';

  @override
  String get musicGenreAmbient => 'Ambiance';

  @override
  String get musicGenrePiano => 'Piano';

  @override
  String get musicGenreClassical => 'Classique';

  @override
  String get musicGenreElectronic => 'Électro';

  @override
  String get musicGenreJazz => 'Jazz';

  @override
  String get musicGenreRock => 'Rock';

  @override
  String get musicGenreUrban => 'Urbain';

  @override
  String get musicGenreParty => 'Fête';

  @override
  String get musicGenreCinematic => 'Cinéma';

  @override
  String get musicGenreAcoustic => 'Acoustique';

  @override
  String get musicGenreWorld => 'Monde';

  @override
  String get musicMoodCalm => 'Calme';

  @override
  String get musicMoodHappy => 'Joyeux';

  @override
  String get musicMoodGroovy => 'Groovy';

  @override
  String get musicMoodIntense => 'Intense';

  @override
  String get musicMoodDark => 'Sombre';

  @override
  String get musicMoodMysterious => 'Mystérieux';

  @override
  String get highlightEditAction => 'Modifier cette story à la une';

  @override
  String heartsFromRow(String name) {
    return '$name t\'a donné un cœur';
  }

  @override
  String heartsLegacyRow(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count d\'avant, sans nom',
      one: '1 d\'avant, sans nom',
    );
    return '$_temp0';
  }

  @override
  String get arrobaLabel => 'Ton identifiant';

  @override
  String get arrobaHint => 'tonnom';

  @override
  String get arrobaAyuda =>
      'Il est unique sur moodi et permet qu\'on te trouve sans confusion. Lettres, chiffres, point et tiret bas.';

  @override
  String get arrobaLibre =>
      'Libre. C\'est comme ça qu\'on te trouvera, et il est unique.';

  @override
  String get arrobaCogida => 'Quelqu\'un d\'autre l\'a déjà';

  @override
  String get arrobaComprobando => 'Vérification…';

  @override
  String arrobaFalloCorta(int min) {
    return 'Au moins $min caractères';
  }

  @override
  String arrobaFalloLarga(int max) {
    return 'Au plus $max caractères';
  }

  @override
  String get arrobaFalloCaracter =>
      'Uniquement lettres sans accent, chiffres, point et tiret bas';

  @override
  String get arrobaFalloEmpiezaMal => 'Il doit commencer par une lettre';

  @override
  String get arrobaFalloTerminaMal =>
      'Il ne peut pas finir par un point ni un tiret bas';

  @override
  String get arrobaFalloDobleSeparador =>
      'Pas deux points ni deux tirets de suite';

  @override
  String get arrobaFalloReservada => 'Cet identifiant est réservé';

  @override
  String get arrobaErrorRed => 'Vérification impossible. Réessaie.';

  @override
  String arrobaEspera(int dias) {
    return 'Tu pourras le changer dans $dias jours.';
  }

  @override
  String get arrobaTuya => 'Celui-ci est déjà le tien';

  @override
  String get chatRequestsLink => 'Demandes';

  @override
  String get chatRequestsTitle => 'Demandes de discussion';

  @override
  String get chatRequestsEmptyTitle => 'Pas encore de demandes de discussion';

  @override
  String get chatRequestsEmptyBody =>
      'Quand quelqu\'un veut te parler, sa demande apparaît ici. Dans les Réglages, tu peux choisir qui peut t\'en envoyer.';

  @override
  String get cameraRecordingSound => 'Enregistrement du son';

  @override
  String get cameraFlash => 'Flash';

  @override
  String get moderacionBloqueo =>
      'Ce mood ne peut pas être publié. Formule-le autrement : des gens qui ne te connaissent pas vont le lire.';

  @override
  String get moderacionGrave =>
      'Ce mood enfreint les règles de moodi et ne peut pas être publié.';

  @override
  String get moderacionEscribiendo => 'Comme ça, tu ne pourras pas le publier.';

  @override
  String get moderacionRetirado =>
      'Nous avons retiré ton mood parce qu\'il ne respectait pas les règles. Tu peux en mettre un autre quand tu veux.';

  @override
  String get emojiTabShape => 'Forme';

  @override
  String get emojiPreviewMap => 'Sur la carte, ça donne ça';

  @override
  String get moderacionNombreRetirado =>
      'Nous avons retiré ton nom parce qu\'il ne respectait pas les règles. Choisis-en un autre pour continuer.';

  @override
  String get moderacionRetiradoDenuncia =>
      'Plusieurs personnes ont signalé ton mood, nous l\'avons retiré. Si tu penses que c\'est une erreur, tu peux contester.';

  @override
  String get moderacionReclamar => 'Contester';

  @override
  String moderacionReclamaOk(int dias) {
    return 'Nous t\'avons rendu ton mood. Personne ne pourra le signaler à nouveau pendant $dias jours.';
  }

  @override
  String get moderacionReclamaNo =>
      'Ce mood ne peut pas être publié de toute façon.';

  @override
  String get moderacionDenunciarMood => 'Signaler ce mood';

  @override
  String get moderacionDenunciaEnviada => 'Merci. Nous allons regarder.';

  @override
  String get arrobaMasTarde => 'Plus tard';

  @override
  String notifTagged(String name) {
    return '$name t’a identifié dans sa story';
  }

  @override
  String get musicMomentParty => 'Fête';

  @override
  String get musicMomentChill => 'Chill';

  @override
  String get musicMomentSummer => 'Été';

  @override
  String get musicMomentMelancholy => 'Mélancolie';

  @override
  String get musicMomentEnergy => 'Énergie';

  @override
  String get musicMomentCinema => 'Ambiance ciné';

  @override
  String get storyTagPeople => 'Identifier';

  @override
  String get storyTagTitle => 'Identifier quelqu’un';

  @override
  String get storyTagSearch => 'Rechercher';

  @override
  String get storyTagNobody =>
      'Personne que tu suis ne te suit encore en retour.';

  @override
  String get storyTagNoMatch => 'Personne de ce nom.';

  @override
  String get storyTagLoadError => 'La liste n’a pas pu être chargée.';

  @override
  String storyTagFull(int max) {
    return '$max personnes au maximum.';
  }

  @override
  String storyTagWithOne(String name) {
    return 'avec $name';
  }

  @override
  String storyTagWithMore(String name, int count) {
    return 'avec $name et $count de plus';
  }

  @override
  String get storyTagRemoveMe => 'Me retirer de cette story';

  @override
  String get storyTagRemovedMe => 'Tu n’apparais plus dans cette story';

  @override
  String get storyTagOpenStory => 'Voir la story';

  @override
  String musicCatalogCredit(int tracks, int artists) {
    return '$tracks morceaux de $artists artistes · domaine public et CC-BY, usage commercial autorisé';
  }

  @override
  String storyMusicMenuItem(String title) {
    return 'Musique : $title';
  }

  @override
  String get storyMusicTitle => 'La musique de cette story';

  @override
  String get chooseMoodAllMoods => 'Tous les moods';

  @override
  String get sectionHighlightsShort => 'À la une';

  @override
  String get storyEditorMute => 'Couper le son';

  @override
  String get storyEditorUnmute => 'Rétablir le son';

  @override
  String get storyEditorMusicMutes =>
      'Avec de la musique, le son de la vidéo est coupé';

  @override
  String get profileEditAction => 'MODIFIER';

  @override
  String get profileBackgroundEdit => 'Changer ton fond';

  @override
  String get profileBackgroundTitle => 'Le fond de ton profil';

  @override
  String get profileBackgroundColor => 'Choisir une couleur';

  @override
  String get profileBackgroundPhoto => 'Ajouter une photo';

  @override
  String get profileBackgroundPhotoChange => 'Changer la photo';

  @override
  String get profileBackgroundPhotoRemove => 'Retirer la photo';

  @override
  String get profileBackgroundUploading => 'Envoi de la photo…';

  @override
  String get profileFondoFrame => 'Cadre ta photo';

  @override
  String get profileFondoHint =>
      'Fais glisser la photo pour la placer et utilise la barre pour zoomer';

  @override
  String get profileFondoReset => 'Centrer';

  @override
  String get profilePhotoChange => 'Changer ta photo';

  @override
  String get profileEmptyStoriesCta => 'Publie ta premiere story';

  @override
  String get moderacionDenunciaQuePasa =>
      'Si trois personnes différentes le signalent, son mood est retiré et rien d\'autre : elle n\'est ni bloquée ni exclue, et pourra faire appel si c\'était une erreur.';

  @override
  String get moderacionDenunciaConfirmar => 'Signaler le mood';

  @override
  String notifGrupoInvitacion(String quien, String nombre) {
    return '$quien t\'a invité à $nombre';
  }

  @override
  String notifGrupoMensaje(String quien, String nombre, String extracto) {
    return '$quien dans $nombre : $extracto';
  }

  @override
  String notifGrupoMensajeMas(int n) {
    return 'et $n de plus';
  }

  @override
  String notifGrupoUnido(String quien, String nombre) {
    return '$quien a rejoint $nombre';
  }

  @override
  String notifGrupoExpulsado(String nombre) {
    return 'Tu n\'es plus dans $nombre';
  }

  @override
  String notifGrupoAdmin(String nombre) {
    return 'Tu gères maintenant $nombre';
  }

  @override
  String notifGrupoMando(String nombre) {
    return '$nombre est à toi : son créateur est parti';
  }

  @override
  String get resumenMesTitle => 'Ton mois';

  @override
  String nearbyA11yOpenProfileToFollow(String name) {
    return 'Ouvre le profil de $name pour pouvoir lui écrire';
  }

  @override
  String get shareNoWay => 'Impossible de partager la carte ici';

  @override
  String get resumenTituloCorto => 'Ton mois';

  @override
  String resumenTuMes(String mes) {
    return 'Ton $mes';
  }

  @override
  String get resumenPortadaPie => 'Voilà';

  @override
  String get resumenHoraTitulo => 'Tes soirées commencent à';

  @override
  String get resumenFraseTitulo => 'Ce que tu as le plus écrit';

  @override
  String resumenFraseVeces(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n soirs',
      one: 'Un soir',
    );
    return '$_temp0';
  }

  @override
  String get resumenNocheTitulo => 'Ta plus longue nuit';

  @override
  String resumenNocheCosas(int n) {
    return '$n choses en une seule nuit';
  }

  @override
  String get resumenCorazonesTitulo => 'Cœurs reçus';

  @override
  String get resumenCorazonesPie => 'Et tu ne sais toujours pas de qui';

  @override
  String get resumenMoodTitulo => 'Ton mood du mois';

  @override
  String resumenMoodVeces(int n) {
    return '$n fois';
  }

  @override
  String get resumenSinTitulo => 'Pas de résumé ce mois-ci';

  @override
  String get resumenSinPie => 'Sors, et le mois prochain il y en aura un.';

  @override
  String get resumenCompartir => 'Partager';

  @override
  String get resumenCambiarMusica => 'Une autre chanson';

  @override
  String get resumenCargando => 'On prépare ton mois…';

  @override
  String get signupEmailTitle => 'Confirme ton e-mail';

  @override
  String get signupEmailBody =>
      'Ouvre-le et tu entres directement, sans revenir ici. Sans confirmation, on ne pourrait pas te rendre ton compte si tu perds ton mot de passe.';

  @override
  String get signupEmailSentTo => 'On t\'a envoyé le lien à';

  @override
  String get signupEmailWrong =>
      'S\'il y a une faute, [[cambiar]]. Regarde aussi dans les spams.';

  @override
  String get signupEmailChangeLink => 'change-le';

  @override
  String get signupEmailWaiting => 'En attente que tu ouvres le lien…';

  @override
  String get signupEmailNotArrived => 'Tu ne l\'as pas reçu ?';

  @override
  String get signupEmailResend => 'Renvoyer';

  @override
  String get signupEmailResent =>
      'On te l\'a renvoyé. Regarde aussi dans les spams.';

  @override
  String get signupEmailConfirmed => 'Confirmé';

  @override
  String signupStepOf(int paso, int total) {
    return '$paso sur $total';
  }

  @override
  String get signupWhoTitle => 'Qui es-tu ?';

  @override
  String get signupWhoSubtitle =>
      'Juste ce qu\'il faut pour exister sur moodi. La photo et ce que tu veux raconter, c\'est à l\'intérieur.';

  @override
  String get signupChangeEmailTitle => 'Changer l\'adresse';

  @override
  String get signupChangeEmailBody =>
      'On recommence : ce compte n\'est pas encore confirmé, il n\'y a donc rien à perdre. Tu devras écrire la bonne adresse et choisir à nouveau un mot de passe.';

  @override
  String get signupChangeEmailCta => 'Recommencer';

  @override
  String get signupChangeEmailFailed =>
      'Ça n\'a pas marché. Sors avec la flèche du haut et crée le compte avec la bonne adresse.';

  @override
  String get feedbackTitle => 'Envoyer des commentaires';

  @override
  String get feedbackSubtitle =>
      'Dis-nous ce que tu améliorerais ou ce qui ne marche pas. On te lit nous-mêmes, sans quitter l\'app.';

  @override
  String get feedbackHint => 'Écris tes commentaires ici…';

  @override
  String get feedbackSend => 'Envoyer';

  @override
  String get toastFeedbackThanks => 'Merci pour tes commentaires.';

  @override
  String get toastFeedbackError => 'Impossible d\'envoyer. Réessaie.';
}
