// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'moodi';

  @override
  String splashError(String error) {
    return 'Couldn\'t start.\n$error';
  }

  @override
  String get commonCancel => 'Cancel';

  @override
  String get commonAccept => 'Accept';

  @override
  String get commonIgnore => 'Ignore';

  @override
  String get commonSave => 'Save changes';

  @override
  String get commonSendMessage => 'Send a message';

  @override
  String get commonDelete => 'Delete';

  @override
  String get commonClose => 'Close';

  @override
  String commonMeters(int meters) {
    return '$meters m';
  }

  @override
  String get navHome => 'Home';

  @override
  String get navNearby => 'Nearby';

  @override
  String get navChats => 'Chat';

  @override
  String get navProfile => 'Profile';

  @override
  String get weekdayMonday => 'Monday';

  @override
  String get weekdayTuesday => 'Tuesday';

  @override
  String get weekdayWednesday => 'Wednesday';

  @override
  String get weekdayThursday => 'Thursday';

  @override
  String get weekdayFriday => 'Friday';

  @override
  String get weekdaySaturday => 'Saturday';

  @override
  String get weekdaySunday => 'Sunday';

  @override
  String get monthJanuary => 'January';

  @override
  String get monthFebruary => 'February';

  @override
  String get monthMarch => 'March';

  @override
  String get monthApril => 'April';

  @override
  String get monthMay => 'May';

  @override
  String get monthJune => 'June';

  @override
  String get monthJuly => 'July';

  @override
  String get monthAugust => 'August';

  @override
  String get monthSeptember => 'September';

  @override
  String get monthOctober => 'October';

  @override
  String get monthNovember => 'November';

  @override
  String get monthDecember => 'December';

  @override
  String get moodConocerGente => 'Up for meeting people';

  @override
  String get moodFiesta => 'Party';

  @override
  String get moodBuenRollo => 'Good vibes';

  @override
  String get moodAfter => 'Afters';

  @override
  String get moodRelax => 'Chilling';

  @override
  String get moodNoMolestar => 'Do not disturb';

  @override
  String get moodNone => 'No mood';

  @override
  String get extraMoodConAmigos => 'With my friends';

  @override
  String get extraMoodCumple => 'Birthday';

  @override
  String get extraMoodSoloMirando => 'Just looking';

  @override
  String get extraMoodMeVoy => 'Leaving soon';

  @override
  String get extraMoodFotos => 'Taking photos';

  @override
  String distanceBucketShort(int meters) {
    return '$meters m away';
  }

  @override
  String distanceBucketLong(int meters) {
    return 'Less than $meters m away';
  }

  @override
  String get distanceHereShort => 'right here';

  @override
  String get distanceHereLong => 'Right here';

  @override
  String get activityNow => 'Active now';

  @override
  String get activityWhileAgo => 'Active a while ago';

  @override
  String activityMinutesAgo(int minutes) {
    String _temp0 = intl.Intl.pluralLogic(
      minutes,
      locale: localeName,
      other: 'Active $minutes min ago',
      one: 'Active 1 min ago',
    );
    return '$_temp0';
  }

  @override
  String activityHoursAgo(int hours) {
    String _temp0 = intl.Intl.pluralLogic(
      hours,
      locale: localeName,
      other: 'Active $hours h ago',
      one: 'Active 1 h ago',
    );
    return '$_temp0';
  }

  @override
  String get welcomeTagline => 'Find out who\'s in the same mood as you.';

  @override
  String get welcomeContinueApple => 'Continue with Apple';

  @override
  String get welcomeContinueGoogle => 'Continue with Google';

  @override
  String get welcomeSignInError => 'Couldn\'t sign in.';

  @override
  String get welcomeLegalNotice =>
      'By continuing you accept the [[terms]] and the [[privacy]].';

  @override
  String get legalTermsLink => 'Terms';

  @override
  String get legalPrivacyLink => 'Privacy Policy';

  @override
  String get profileCreateTitle => 'Create your profile';

  @override
  String get profileCreateSubtitle => 'Quick. You\'re in within 30 seconds.';

  @override
  String get profilePhotoPlaceholder => 'photo';

  @override
  String get profileNameHint => 'Your name';

  @override
  String get profileBirthDateHint => 'Date of birth';

  @override
  String get profileBirthDateHelp => 'Date of birth';

  @override
  String get profileBioHint => 'Your bio';

  @override
  String get profileBioHelp => 'This one everyone who finds you will see.';

  @override
  String get profileConsentNotice =>
      'I accept the [[terms]] and the [[privacy]].';

  @override
  String get profileCreateSubmit => 'Let\'s go';

  @override
  String get profileCreateError => 'Couldn\'t create your profile.';

  @override
  String get profileSwitchAccount => 'Use another account';

  @override
  String profileMissing(String campos) {
    return 'Still missing: $campos';
  }

  @override
  String get profileConsentShort => 'accepting the Terms';

  @override
  String get profilePhoneHint => 'Your phone (optional)';

  @override
  String get profilePhoneHelp =>
      'We use it to reach you if something goes wrong with your account. It never shows on your profile and nobody else sees it.';

  @override
  String get profilePhoneInvalid =>
      'That number doesn\'t match the country you picked.';

  @override
  String get profileNameFromProvider =>
      'We took it from your account. Change it if you like.';

  @override
  String profileSignedInAs(String email) {
    return 'Signed in as $email';
  }

  @override
  String get phoneCountryTitle => 'Country code';

  @override
  String get phoneCountrySearch => 'Search a country or code';

  @override
  String get locationTitle => 'Find people nearby';

  @override
  String get locationBody =>
      'We only use your location to sort who\'s close by. We never show anyone your exact position.';

  @override
  String get locationAllow => 'Allow location';

  @override
  String get locationHint =>
      'Without location you can\'t see anyone, and no one sees you.';

  @override
  String get locationDenied =>
      'Without location you can\'t see anyone. Turn it on in your browser settings.';

  @override
  String get notifPrimingTitle => 'Know right away';

  @override
  String get notifPrimingBody =>
      'We\'ll only ping you when someone sends you a heart, sends you a mood request, accepts it or writes to you. Nothing else.';

  @override
  String get notifPrimingAllow => 'Turn on alerts';

  @override
  String get notifPrimingSkip => 'I\'d rather check myself';

  @override
  String homeGreeting(String name) {
    return 'Hi, $name';
  }

  @override
  String get homeQuestion => 'What\'s your mood?';

  @override
  String get homeChooseState => 'Pick your mood';

  @override
  String homeMoodUntil(String time) {
    return '· until $time';
  }

  @override
  String get homeSearchMoods => 'Search moods';

  @override
  String get homeMoreMoods => 'More moods';

  @override
  String get homeMoodOther => '+ Other';

  @override
  String get homeNearYou => 'Near you';

  @override
  String get homeDndNotice =>
      'You don\'t show up for anyone while you\'re on Do not disturb.';

  @override
  String get homeStatPeople => 'people';

  @override
  String get homeStatSameMood => 'in your mood';

  @override
  String get homeStatBirthdays => 'birthdays';

  @override
  String get homeStatAfters => 'afters';

  @override
  String homePillNoMood(String day, String time) {
    return '$day · no mood yet · you have until $time to pick one';
  }

  @override
  String get homeNoMoodTitle => 'Start the day with your mood';

  @override
  String get homeNoMoodBody =>
      'Every day starts from scratch. Pick how you feel today and you\'ll show up again for whoever\'s got the same plan.';

  @override
  String homeLockedTitle(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count people less than 500 m away',
      one: '1 person less than 500 m away',
      zero: 'There are people less than 500 m away',
    );
    return '$_temp0';
  }

  @override
  String get homeLockedBody =>
      'Pick your mood to see them. Until you do, you don\'t show up either.';

  @override
  String homeLockedWaiting(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'And $count mood requests waiting until you pick',
      one: 'And 1 mood request waiting until you pick',
    );
    return '$_temp0';
  }

  @override
  String get homeNoLocationTitle => 'Your location is missing';

  @override
  String get homeNoLocationBody =>
      'Without it we can\'t tell you who is within 500 m.';

  @override
  String get estadosSheetTitle => 'Moods';

  @override
  String estadosSheetCount(int shown) {
    return '$shown results';
  }

  @override
  String get estadosSearchHint => 'Search moods';

  @override
  String get estadosEmptyTitle => 'No results';

  @override
  String get estadosEmptyBody => 'Try another word.';

  @override
  String get notificationsTitle => 'Alerts';

  @override
  String get notificationsMarkRead => 'Mark as read';

  @override
  String get notificationsEmptyTitle => 'No alerts yet';

  @override
  String get notificationsEmptyBody =>
      'Here you\'ll see who gives you a heart and who sends you a mood request.';

  @override
  String get notificationsToday => 'Today';

  @override
  String get notificationsEarlier => 'Yesterday';

  @override
  String get notificationsView => 'View';

  @override
  String get nearbyTitle => 'Near you';

  @override
  String get nearbyTabList => 'List';

  @override
  String get nearbyTabRadar => 'Radar';

  @override
  String get nearbySearching => 'Searching…';

  @override
  String nearbyCount(int count, int meters) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count people less than $meters m away',
      one: '1 person less than $meters m away',
      zero: 'No one less than $meters m away',
    );
    return '$_temp0';
  }

  @override
  String nearbyViaBleSuffix(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: ' · $count over Bluetooth',
      one: ' · 1 over Bluetooth',
    );
    return '$_temp0';
  }

  @override
  String get nearbyDemoLocation =>
      'Beta reference location (Barcelona): your browser couldn\'t give us yours.';

  @override
  String get nearbyEmptyTitle => 'No one around yet';

  @override
  String get nearbyNoMoodTitle => 'No mood, no one to see';

  @override
  String get nearbyNoMoodCta => 'Pick my mood';

  @override
  String get nearbyEmptyBody => 'Come back when you\'re out';

  @override
  String get nearbyEmptyCta => 'Share moodi';

  @override
  String get nearbyEmptyFilteredTitle => 'No one matches the filter';

  @override
  String get nearbyEmptyFilteredBody => 'Try widening it';

  @override
  String nearbyA11ySendRequest(String name) {
    return 'Send a mood request to $name';
  }

  @override
  String nearbyA11yRequestSent(String name) {
    return 'Mood request sent to $name. See status';
  }

  @override
  String nearbyA11yHeartGive(String name) {
    return 'Give $name a heart';
  }

  @override
  String nearbyA11yHeartRemove(String name) {
    return 'Take back $name\'s heart';
  }

  @override
  String get radarYou => 'You';

  @override
  String get radarScopeNear => 'Nearby';

  @override
  String get radarScopeFar => 'Around you';

  @override
  String get radarFarNote =>
      'Beyond your 500 m you only see the vibe: how many people are out there, by area, and in what mood. No names, no photos, no messaging.';

  @override
  String get radarFarEmpty =>
      'There aren\'t enough people around here to show anything without pointing at someone.';

  @override
  String radarFarCount(int count) {
    return '$count+';
  }

  @override
  String radarFarRing(int meters) {
    return 'Up to $meters m';
  }

  @override
  String get nearbyTabMap => 'Map';

  @override
  String get mapNorth => 'N';

  @override
  String mapRingKm(int km) {
    return '$km km';
  }

  @override
  String get mapLegendNear => 'Nearby · you can open it';

  @override
  String get mapLegendFar => 'Far away · vibe only';

  @override
  String get mapFarTapNote =>
      'There\'s nothing to open there: beyond your 500 m you only get the vibe, no names and no distances.';

  @override
  String get mapCoarseNote =>
      'Beyond your 500 m the position is approximate: it is rounded to a 250 m area, never anyone\'s exact spot.';

  @override
  String get mapRecenter => 'Back to my location';

  @override
  String get mapZoomIn => 'Zoom in';

  @override
  String get mapZoomOut => 'Zoom out';

  @override
  String get mapA11yYou => 'You, here';

  @override
  String mapA11yAmbiente(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count people around this area. No identity: tap to see their moods.',
      one: 'Someone around this area. No identity: tap to see their mood.',
    );
    return '$_temp0';
  }

  @override
  String get mapA11yMap => 'Map of the area';

  @override
  String mapA11yPerson(String name) {
    return 'Open $name\'s profile';
  }

  @override
  String mapA11yZone(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Area with $count people or more. No identity: tap to see their moods.',
      one: 'Area with 1 person or more. No identity: tap to see their mood.',
    );
    return '$_temp0';
  }

  @override
  String get filterTitle => 'Filter';

  @override
  String filterTitleWithCount(int count) {
    return 'Filter · $count';
  }

  @override
  String filterA11yWithCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Filter · $count active',
      one: 'Filter · 1 active',
    );
    return '$_temp0';
  }

  @override
  String get filterReset => 'Reset';

  @override
  String get filterClear => 'Clear filters';

  @override
  String filterActiveCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count active filters',
      one: '1 active filter',
    );
    return '$_temp0';
  }

  @override
  String get filterSectionMood => 'Mood';

  @override
  String get filterSectionDistance => 'Distance';

  @override
  String get filterDistanceNote =>
      'moodi never shows anyone\'s exact distance, only the range.';

  @override
  String get filterSectionAge => 'Age';

  @override
  String get filterSectionActivity => 'Activity';

  @override
  String get filterAll => 'All';

  @override
  String get filterSameMood => 'Only my same mood';

  @override
  String get filterOnlyWithMood => 'Only with a mood set';

  @override
  String get filterOnlyWithMoodSubtitle =>
      'Hides anyone who hasn\'t picked a mood or whose mood expired';

  @override
  String filterAgeOpen(int age) {
    return '$age+';
  }

  @override
  String get filterAgeNoMin => 'No minimum';

  @override
  String filterAgeRange(String min, String max) {
    return '$min – $max';
  }

  @override
  String filterShow(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'See $count people',
      one: 'See 1 person',
    );
    return '$_temp0';
  }

  @override
  String get filterShowNone => 'No one matches';

  @override
  String get activityWindowAny => 'Any';

  @override
  String get activityWindowNow => 'Right now';

  @override
  String get activityWindowHour => 'Last hour';

  @override
  String get activityWindowToday => 'Today';

  @override
  String personNameAge(String name, int age) {
    return '$name, $age';
  }

  @override
  String personAgeYears(int age) {
    return '$age years old';
  }

  @override
  String personAgeCity(int age, String city) {
    return '$age years old · $city';
  }

  @override
  String get personCityLabel => 'City';

  @override
  String get personCanTalk => 'You can talk now.';

  @override
  String get personMutualNotice =>
      'You can only write to each other if you both accept.';

  @override
  String get personRequestPending =>
      'Request sent. The chat opens as soon as they accept.';

  @override
  String get personSendRequest => 'Send a mood request';

  @override
  String get personRequestSentPill => 'Request sent';

  @override
  String get personPhotosToday => 'Their photos today';

  @override
  String personA11yOpenStories(String name) {
    return 'View $name\'s stories';
  }

  @override
  String get personHeartGive => 'Give a heart';

  @override
  String get personHeartRemove => 'Take the heart back';

  @override
  String get requestSheetTitle => 'Mood request sent';

  @override
  String requestSheetBody(String name) {
    return 'Waiting for $name to accept. You\'ll be able to write as soon as they do.';
  }

  @override
  String get requestWithdraw => 'Withdraw request';

  @override
  String requestWithdrawNote(String name) {
    return 'If you withdraw it, $name won\'t know.';
  }

  @override
  String requestMessageTitle(String name) {
    return 'Send a mood to $name';
  }

  @override
  String get requestMessageBody =>
      'You can add a short message if you want. It\'s optional.';

  @override
  String get requestMessageHint => 'Write something (optional)';

  @override
  String incomingTitle(String name) {
    return '$name sent you a mood request';
  }

  @override
  String incomingIgnoreNote(String name) {
    return 'If you ignore it, $name won\'t know.';
  }

  @override
  String get acceptedTitle => 'Request accepted';

  @override
  String get blockSheetMute => 'Mute alerts';

  @override
  String get blockSheetReport => 'Report profile';

  @override
  String blockSheetBlock(String name) {
    return 'Block $name';
  }

  @override
  String get blockSheetNotice =>
      'If you block them you\'ll stop seeing each other in Nearby and your chat will be deleted. They won\'t be told.';

  @override
  String get chatsTitle => 'Chats';

  @override
  String get chatsEmptyTitle => 'When there\'s a chat,\nit starts here.';

  @override
  String get chatsEmptyBody =>
      'Send your mood to someone nearby and wait for them to accept.';

  @override
  String get chatsEmptyCta => 'Discover people';

  @override
  String chatPreviewMine(String message) {
    return 'You: $message';
  }

  @override
  String get chatNewBadge => 'NEW';

  @override
  String conversationOpened(String name) {
    return '$name accepted your mood. You can talk now.';
  }

  @override
  String conversationOpenedByMe(String name) {
    return 'You accepted $name\'s mood. You can talk now.';
  }

  @override
  String conversationOpenedDirectMine(String name) {
    return 'You follow $name: you can talk without a request.';
  }

  @override
  String conversationOpenedDirectTheirs(String name) {
    return '$name follows you and has written to you.';
  }

  @override
  String get toastChatOpenError =>
      'Couldn\'t open the conversation. Try again.';

  @override
  String conversationStatus(String mood) {
    return '$mood · Online';
  }

  @override
  String get conversationInputHint => 'Send a message…';

  @override
  String get chatsSearchHint => 'Search your chats';

  @override
  String get chatsSearchEmptyTitle => 'No results';

  @override
  String get chatsSearchEmptyBody => 'No chat goes by that name.';

  @override
  String get chatPreviewTemporalEmpty => 'Temporary mode · nothing is kept';

  @override
  String get chatPreviewTemporalMine => 'You: temporary message';

  @override
  String get chatPreviewTemporal => 'Temporary message';

  @override
  String get chatTemporalBadge => 'TEMPORARY';

  @override
  String get conversationHeaderTemporal =>
      'Temporary mode · disappears once read';

  @override
  String get conversationInputHintTemporal => 'Temporary message…';

  @override
  String get conversationHintToTemporal => 'Swipe up for temporary mode';

  @override
  String get conversationHintToFixed => 'Swipe up to go back to normal mode';

  @override
  String conversationOpenProfile(String name) {
    return 'See $name\'s profile';
  }

  @override
  String get conversationSendPhoto => 'Send a photo';

  @override
  String get conversationCallVoice => 'Voice call';

  @override
  String get conversationCallVideo => 'Video call';

  @override
  String get conversationOpenCamera => 'Open camera';

  @override
  String get conversationOpenGallery => 'Choose from gallery';

  @override
  String get conversationVoiceNote => 'Voice note';

  @override
  String get conversationStickers => 'Stickers';

  @override
  String get chatVoiceTapHint => 'Tap to record; the arrow sends it';

  @override
  String get chatVoiceTapToSend => 'The arrow sends it';

  @override
  String get chatVoiceCancel => 'Discard the voice note';

  @override
  String get conversationSend => 'Send';

  @override
  String get chatVoiceSend => 'Send the voice note';

  @override
  String get chatVoiceSlideCancel => 'Slide to cancel';

  @override
  String get chatVoiceCancelRelease => 'Release to cancel';

  @override
  String get chatVoiceCancelled => 'Voice note cancelled';

  @override
  String get chatVoiceTooShort => 'Too short: record a bit longer';

  @override
  String get chatVoiceMaxReached =>
      'Two minutes is the limit: sending what you recorded';

  @override
  String get chatVoiceNoPermission =>
      'moodi needs microphone permission to record';

  @override
  String get chatVoiceRecordError => 'Couldn\'t record the voice note';

  @override
  String get chatVoiceSendError => 'Couldn\'t send the voice note';

  @override
  String get chatVoicePlayError => 'Couldn\'t play the voice note';

  @override
  String get chatVoicePlay => 'Play the voice note';

  @override
  String get chatVoicePause => 'Pause the voice note';

  @override
  String get chatStickersTitle => 'Choose a sticker';

  @override
  String get chatSharedPlay => 'Play';

  @override
  String get chatSharedForward => 'Forward';

  @override
  String get callConnecting => 'Calling…';

  @override
  String get callMinimize => 'Minimize call';

  @override
  String get callMore => 'More options';

  @override
  String get callSwitchCamera => 'Switch camera';

  @override
  String get callToggleCamera => 'Camera';

  @override
  String get callToggleMic => 'Microphone';

  @override
  String get callToggleSpeaker => 'Speaker';

  @override
  String get callHangup => 'Hang up';

  @override
  String get callPermissionDenied => 'Couldn\'t access camera or microphone';

  @override
  String get toastChatModeTemporal => 'Temporary mode';

  @override
  String get toastChatModeFixed => 'Normal mode';

  @override
  String get toastChatModeError => 'Couldn\'t change the mode.';

  @override
  String get toastProfileOpenError => 'Couldn\'t open their profile.';

  @override
  String get chatPhotoOnceTitle => 'View once';

  @override
  String get chatPhotoViewerTitle => 'Photo';

  @override
  String get chatPhotoTapToView => 'Tap to view the photo';

  @override
  String get chatVideoTapToPlay => 'Tap to play the video';

  @override
  String get chatVideoNotYet => 'You can\'t send video in chat yet';

  @override
  String get chatVideoViewerTitle => 'Video';

  @override
  String get editorClose => 'Close';

  @override
  String get editorText => 'Add text';

  @override
  String get editorSticker => 'Add sticker';

  @override
  String get editorDraw => 'Draw';

  @override
  String get editorSave => 'Save to device';

  @override
  String get editorUndo => 'Undo';

  @override
  String get editorSaved => 'Downloaded';

  @override
  String get editorSavedApp => 'Saved in moodi\'s folder';

  @override
  String get editorSaveError => 'Couldn\'t save it';

  @override
  String get editorAllowReplay => 'Allow replay';

  @override
  String get editorOnceOnly => 'Seen once only';

  @override
  String get editorStaysInChat => 'Stays in the chat';

  @override
  String get editorSend => 'Send';

  @override
  String get editorTextTitle => 'Write something';

  @override
  String get editorTextHint => 'Your text';

  @override
  String get editorTextAdd => 'Add';

  @override
  String get editorNoVideoTools => 'You can\'t write or draw on a video yet';

  @override
  String get chatPhotoViewAgain => 'View again';

  @override
  String get chatPhotoOpenTitle => 'Open the photo';

  @override
  String chatPhotoOpenBody(String name) {
    return 'It can only be opened once. When you close it, it\'s gone for both of you, and $name can\'t send it again.';
  }

  @override
  String get chatPhotoOpenConfirm => 'Open once';

  @override
  String get chatPhotoOpenLater => 'Not now';

  @override
  String get chatPhotoOnceViewerNote =>
      'When you close it, this photo is gone.';

  @override
  String get chatPhotoOnceLabel => 'View once photo';

  @override
  String chatPhotoOnceOpenedAt(String time) {
    return 'Opened at $time';
  }

  @override
  String get chatPhotoOnceOpenedGone => 'Opened. It\'s gone.';

  @override
  String get chatPhotoOnceExpired => 'Expired unopened';

  @override
  String get chatPhotoOnceUnopened => 'Unopened';

  @override
  String get chatPhotoOnceTapToOpen => 'Opens once, then it\'s gone';

  @override
  String chatPhotoOnceSecondsLeft(int n) {
    return '$n seconds left';
  }

  @override
  String get filterNormal => 'Normal';

  @override
  String get filterByn => 'Black & white';

  @override
  String get filterContraste => 'High contrast';

  @override
  String get filterVintage => 'Vintage';

  @override
  String get filterSepia => 'Sepia';

  @override
  String get filterCalido => 'Warm';

  @override
  String get filterFrio => 'Cool';

  @override
  String get filterSaturado => 'Vivid';

  @override
  String get filterVinieta => 'Vignette';

  @override
  String get filterOrejas => 'Ears';

  @override
  String get filterCorazones => 'Hearts';

  @override
  String get filterGafas => 'Sunglasses';

  @override
  String get filterFlores => 'Flowers';

  @override
  String get filterCorona => 'Crown';

  @override
  String get filterComic => 'Comic';

  @override
  String get filterNeon => 'Neon';

  @override
  String get filterSueno => 'Dream';

  @override
  String get filterAureola => 'Halo';

  @override
  String get cameraNoMic =>
      'The video has no sound: the microphone was not available.';

  @override
  String get filterSombrero => 'Top hat';

  @override
  String get filterAuriculares => 'Headphones';

  @override
  String get filterPerro => 'Puppy';

  @override
  String get filterGalleryTitle => 'More filters';

  @override
  String get filterGallerySubtitle =>
      'Turn on the ones you want in the carousel.';

  @override
  String get filterGalleryServer => 'Downloaded from the server (not yet)';

  @override
  String get cameraFilterUnavailable =>
      'This filter isn\'t available here: sending the photo without it.';

  @override
  String get toastPhotoSendError => 'Couldn\'t send the photo.';

  @override
  String get toastPhotoOpenError => 'Couldn\'t open the photo.';

  @override
  String get cameraTitle => 'New photo';

  @override
  String get cameraOpening => 'Opening the camera…';

  @override
  String get cameraNoHttps => 'Browsers only give camera access over HTTPS.';

  @override
  String get cameraUnavailable => 'There\'s no camera available here.';

  @override
  String get cameraBlocked =>
      'The browser has blocked the camera. Allow it from the padlock in the address bar.';

  @override
  String get cameraBusy =>
      'The camera won\'t start: another program may be using it, or the system is blocking it.';

  @override
  String get cameraNoFlash => 'This camera has no flash.';

  @override
  String get cameraNow => 'Now';

  @override
  String get cameraGallery => 'Gallery';

  @override
  String get publishQuestion => 'Which mood?';

  @override
  String get shareTitle => 'Share';

  @override
  String get sharePublishedTitle => 'Published';

  @override
  String get shareCardFindMe => 'Find me on moodi!';

  @override
  String get shareCard24h => '24 h';

  @override
  String get shareDownloaded =>
      'Image downloaded: post it to your story yourself';

  @override
  String shareNoApp(String app) {
    return 'You don\'t have $app on this phone';
  }

  @override
  String get shareSomeApp => 'that app';

  @override
  String get shareError => 'Couldn\'t share the card.';

  @override
  String get profileTitle => 'My profile';

  @override
  String get profileChooseMood => 'Pick your mood';

  @override
  String get editProfileTitle => 'Edit profile';

  @override
  String get fieldName => 'Name';

  @override
  String get fieldBio => 'Bio';

  @override
  String get fieldAge => 'Age';

  @override
  String editProfileAgeValue(int age, String date) {
    return '$age years old · $date';
  }

  @override
  String get toastProfileUpdated => 'Profile updated';

  @override
  String get photoSourceCamera => 'Take a photo';

  @override
  String get photoSourceGallery => 'Pick from the gallery';

  @override
  String get sectionHighlights => 'Highlighted stories';

  @override
  String get sectionPhotosToday => 'Your photos today';

  @override
  String get photosTodayNote => 'They last 24 h';

  @override
  String get storyNew => 'New';

  @override
  String get storyHighlighted => 'Highlighted';

  @override
  String get gridUpload => 'Upload';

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
  String get viewerStoryHighlighted => 'Highlighted story';

  @override
  String get viewerProfilePhoto => 'Profile photo';

  @override
  String get viewerLoadError => 'Couldn\'t load the photo';

  @override
  String get storyUnhighlight => 'Remove from highlights';

  @override
  String get storyHighlight => 'Highlight on my profile';

  @override
  String get toastStoryWillExpire =>
      'When it expires it\'ll go to your archive';

  @override
  String get toastStoryKept => 'It\'ll stay on your profile as a highlight';

  @override
  String get storyMenuTitle => 'Story';

  @override
  String get storyUnhighlightExpiredHint =>
      'It already expired: it will be deleted forever';

  @override
  String get highlightEmptyHint => 'This highlight has no stories left.';

  @override
  String get highlightEditTitle => 'Edit highlight';

  @override
  String get highlightEditScreenTitle => 'Edit';

  @override
  String get highlightTabSelected => 'Selected';

  @override
  String get highlightTabStories => 'Stories';

  @override
  String get highlightNameHint => 'Highlight name';

  @override
  String get highlightChooseLabel => 'Pick the stories';

  @override
  String get highlightNoStories =>
      'You don\'t have any saved stories to group yet.';

  @override
  String get highlightDelete => 'Delete the highlight (your stories stay)';

  @override
  String get highlightArchive =>
      'Archive the highlight (it leaves your profile)';

  @override
  String get highlightSendTo => 'Send to...';

  @override
  String get highlightSendToEmpty =>
      'You don\'t have any chats or groups open yet';

  @override
  String highlightSendMessage(String nombre) {
    return 'Check out my highlight \"$nombre\" on my profile';
  }

  @override
  String get highlightEditCover => 'Edit cover';

  @override
  String get highlightDoneButton => 'Done';

  @override
  String get toastHighlightArchived => 'Highlight archived';

  @override
  String get toastHighlightSent => 'Sent';

  @override
  String get toastLinkCopied => 'Link copied';

  @override
  String get highlightAddTitle => 'Add to a highlight';

  @override
  String get highlightNewOne => 'Create a new highlight';

  @override
  String get highlightNewTitle => 'New highlight';

  @override
  String get toastHighlightSaved => 'Highlight saved.';

  @override
  String get toastHighlightDeleted => 'Highlight deleted';

  @override
  String get toastHighlightError => 'Couldn\'t save the highlight.';

  @override
  String get toastHighlightAlready =>
      'That story is already in that highlight.';

  @override
  String get musicAskTitle => 'Fancy some music?';

  @override
  String get musicAskBody =>
      'Royalty-free music from the Pixabay library. It\'s optional.';

  @override
  String get musicAskYes => 'Find a song';

  @override
  String get musicAskNo => 'Post without music';

  @override
  String get musicPickerTitle => 'Music for your story';

  @override
  String get musicSearchHint => 'Search for a song';

  @override
  String get musicSearchEmpty => 'No results. Try another word.';

  @override
  String get musicSearchError => 'Couldn\'t search for music right now.';

  @override
  String get musicNotConfigured =>
      'Music isn\'t available yet: the Pixabay key is missing.';

  @override
  String get musicTrimStart => 'Starts at';

  @override
  String get musicTrimLength => 'Lasts';

  @override
  String get musicPlayPreview => 'Play the clip';

  @override
  String get musicStopPreview => 'Stop';

  @override
  String get musicPreviewError => 'Couldn\'t play that song.';

  @override
  String get musicAttach => 'Add to the story';

  @override
  String get musicChangeSong => 'Change song';

  @override
  String get storyRemoveForeverTitle => 'Remove from highlights?';

  @override
  String get storyRemoveForeverBody =>
      'This story already expired: being a highlight is the only thing keeping it on your profile. If you remove it, it is deleted forever and cannot be recovered.';

  @override
  String get storyRemoveForeverConfirm => 'Remove and delete';

  @override
  String get toastStoryRemovedForever => 'Story deleted forever';

  @override
  String get toastStoryHighlightError => 'Couldn\'t change it. Try again.';

  @override
  String get makeMainPhoto => 'Make it my main photo';

  @override
  String get toastMainPhoto => 'That\'s your main photo now';

  @override
  String get toastPhotoDeleted => 'Photo deleted';

  @override
  String get toastPhotoDeleteError => 'Couldn\'t delete it.';

  @override
  String get toastUploadingPhoto => 'Uploading the photo…';

  @override
  String get toastStoryPublished =>
      'Story published · after 24 h it moves to your archive';

  @override
  String get toastPhotoAdded => 'Photo added';

  @override
  String get toastPhotoUploadError => 'Couldn\'t upload the photo.';

  @override
  String get toastCameraOpenError => 'Couldn\'t open the camera.';

  @override
  String get toastPhotoTakeError => 'Couldn\'t take the photo.';

  @override
  String get toastGalleryError => 'Couldn\'t open the gallery.';

  @override
  String get toastPublishError => 'Couldn\'t publish the photo.';

  @override
  String get photoErrorSignIn => 'You need to sign in.';

  @override
  String get photoErrorType => 'That file isn\'t a photo (JPG, PNG or WebP).';

  @override
  String get photoErrorSize => 'That photo is too big (8 MB max).';

  @override
  String get photoErrorOneTimeSize =>
      'That photo is too big to send as view-once.';

  @override
  String get photoErrorPermission =>
      'You\'re not allowed to upload that photo.';

  @override
  String get storyMine => 'Your story';

  @override
  String storyMineLeft(String left) {
    return 'Your story · $left';
  }

  @override
  String get storyViewersHint => 'Seen by';

  @override
  String get storyViewersTitle => 'Seen by';

  @override
  String get storyViewersEmpty => 'Nobody has seen it yet.';

  @override
  String get storyLikesTitle => 'Likes';

  @override
  String get storyLikesEmpty => 'Nobody has liked it yet.';

  @override
  String get storyStatsError => 'Couldn\'t load. Try again later.';

  @override
  String get storyStatsNoAnswer =>
      'The list didn\'t arrive. Check your connection.';

  @override
  String get storyLikeGive => 'Like this story';

  @override
  String get storyLikeRemove => 'Unlike this story';

  @override
  String get storyStatsSettings => 'Story settings';

  @override
  String get storyStatsForward => 'Forward';

  @override
  String get storyStatsSoon => 'Coming soon';

  @override
  String get storyStatsDeleteTitle => 'Delete this story?';

  @override
  String get storyStatsDeleteBody =>
      'It\'s deleted forever: it disappears from your profile and from anyone who hasn\'t seen it yet.';

  @override
  String get storyExpired => 'expired';

  @override
  String storyLeftMinutes(int minutes) {
    return '$minutes min left';
  }

  @override
  String storyLeftHours(int hours) {
    return '$hours h left';
  }

  @override
  String storyReplyHint(String name) {
    return 'Reply to $name…';
  }

  @override
  String get storyReplyNeedsMood =>
      'To message them, you two need to connect first.';

  @override
  String get storyMenuReport => 'Report this story';

  @override
  String get storyMenuProfileOptions => 'More profile options';

  @override
  String storyOpenProfile(String name) {
    return 'Open $name\'s profile';
  }

  @override
  String get storyA11yMenu => 'More story options';

  @override
  String get storyA11yClose => 'Close the story';

  @override
  String get toastReplySent => 'Reply sent';

  @override
  String get toastReplyError => 'Couldn\'t send the reply.';

  @override
  String get agoNow => 'just now';

  @override
  String agoMinutes(int minutes) {
    return '$minutes min ago';
  }

  @override
  String agoHours(int hours) {
    return '$hours h ago';
  }

  @override
  String get heartsTitle => 'Hearts';

  @override
  String get heartsToday => 'hearts today';

  @override
  String get heartsTotal => 'in total';

  @override
  String get heartsEmptyTitle => 'No hearts yet';

  @override
  String get heartsEmptyBody =>
      'They show up when someone sends you one, with their name.';

  @override
  String get heartsAnonRow => 'An older heart, with no name';

  @override
  String heartsCountRow(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count hearts',
      one: '1 heart',
    );
    return '$_temp0';
  }

  @override
  String heartsMoreRow(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count more hearts',
      one: '1 more heart',
    );
    return '$_temp0';
  }

  @override
  String heartsNightSummary(String day) {
    return '$day night';
  }

  @override
  String heartsBetween(String from, String to) {
    return 'between $from and $to';
  }

  @override
  String heartsDayHeading(String day, int dayNumber, String month) {
    return '$day $dayNumber $month';
  }

  @override
  String get toastHeartSent => 'Heart sent!';

  @override
  String get toastHeartSentPlain => 'Heart sent';

  @override
  String get toastHeartRemoved => 'Heart taken back';

  @override
  String get toastHeartError => 'Couldn\'t update the heart.';

  @override
  String get settingsTitle => 'Settings';

  @override
  String get settingsSectionAccount => 'Account';

  @override
  String get settingsSectionPrivacy => 'Privacy';

  @override
  String get settingsSectionAbout => 'About moodi';

  @override
  String get settingsNotifications => 'Notifications';

  @override
  String get settingsBlockedUsers => 'Blocked users';

  @override
  String get settingsHideProfile => 'Hide my profile';

  @override
  String get settingsHideProfileSubtitle =>
      'No one sees you in Nearby and you don\'t see anyone either.';

  @override
  String get settingsShareLocation => 'Share location';

  @override
  String get settingsShareLocationSubtitle =>
      'Required for Nearby to work. Always on.';

  @override
  String get settingsBluetooth => 'Detect over Bluetooth';

  @override
  String get settingsBluetoothSubtitle =>
      'Indoors GPS gets it wrong. Bluetooth sees who\'s actually with you. Always on.';

  @override
  String get settingsLanguage => 'Language';

  @override
  String get settingsLanguageSystem => 'Same as my phone';

  @override
  String get settingsHelp => 'Help and contact';

  @override
  String get settingsSignOut => 'Sign out';

  @override
  String get settingsDeleteAccount => 'Delete account';

  @override
  String settingsVersion(String version) {
    return 'moodi $version';
  }

  @override
  String get notifPrefsWhen => 'Ping me when';

  @override
  String get notifPrefsIncoming => 'Someone sends me a mood request';

  @override
  String get notifPrefsAccepted => 'Someone accepts my mood request';

  @override
  String get notifPrefsMessage => 'I get a message';

  @override
  String get notifPrefsExpiring => 'My mood is about to expire';

  @override
  String get notifPrefsHow => 'How';

  @override
  String get notifPrefsSound => 'Sound';

  @override
  String get notifPrefsVibration => 'Vibration';

  @override
  String get notifPrefsSchedule => 'Schedule';

  @override
  String get notifPrefsDndDay => 'Do not disturb during the day';

  @override
  String get notifPrefsDndDaySubtitle => 'No alerts between 09:00 and 19:00.';

  @override
  String get blockedNotice =>
      'You don\'t see each other in Nearby and you can\'t write to each other. They don\'t know you blocked them.';

  @override
  String get blockedEmptyTitle => 'You haven\'t blocked anyone';

  @override
  String get blockedEmptyBody => 'Whoever you block shows up here.';

  @override
  String get blockedUnblock => 'Unblock';

  @override
  String get deleteConfirmWord => 'DELETE';

  @override
  String get deleteTitle => 'Sure you want to delete your account?';

  @override
  String get deleteSubtitle => 'This can\'t be undone.';

  @override
  String get deleteBulletProfile =>
      'Your profile, your photo and your moods are deleted.';

  @override
  String get deleteBulletChats => 'All your chats are deleted.';

  @override
  String get deleteBulletFindable =>
      'No one will be able to find you with this profile again.';

  @override
  String deletePrompt(String word) {
    return 'Type $word to confirm';
  }

  @override
  String get deleteInputHint => 'Type it here';

  @override
  String get deleteReady => 'Done. The button below is active now.';

  @override
  String get deleteNotReady => 'The button turns on once you type the word.';

  @override
  String get deleteButton => 'Delete my account';

  @override
  String get legalTermsTitle => 'Terms and conditions';

  @override
  String get legalPrivacyTitle => 'Privacy Policy';

  @override
  String legalLastUpdated(String date) {
    return 'Last updated: $date';
  }

  @override
  String get toastMoodUpdated => 'Mood updated';

  @override
  String get toastMoodCleared => 'Mood turned off';

  @override
  String get toastMoodSaveError => 'Couldn\'t save your mood.';

  @override
  String get toastEstadoUpdated => 'Mood updated';

  @override
  String get toastEstadoSaveError => 'Couldn’t save the mood.';

  @override
  String get toastEstadoRemoveError => 'Couldn’t remove the mood.';

  @override
  String get toastRequestSent => 'Mood request sent';

  @override
  String get toastRequestError => 'Couldn\'t send the request.';

  @override
  String get toastRequestWithdrawn => 'Request withdrawn';

  @override
  String get toastRequestWithdrawError => 'Couldn\'t withdraw it. Try again.';

  @override
  String get toastMessageSendError => 'Couldn\'t send it. Try again.';

  @override
  String get toastMuted => 'Alerts muted';

  @override
  String get toastReportThanks => 'Thanks. We\'ll look into it.';

  @override
  String get toastReportError => 'Couldn\'t report it. Try again.';

  @override
  String toastBlocked(String name) {
    return 'You blocked $name';
  }

  @override
  String get toastBlockError => 'Couldn\'t block them. Try again.';

  @override
  String get toastUnblockError => 'Couldn\'t unblock them.';

  @override
  String get toastDeleteError => 'Couldn\'t delete it. Try again.';

  @override
  String get toastHelp => 'Write to us from the website';

  @override
  String get homeFeaturedMoods => 'Featured moods';

  @override
  String get homeFeaturedLive => 'What people near you are on';

  @override
  String get homeFeaturedFallback => 'To get you started';

  @override
  String homeFeaturedCount(int count) {
    return '$count now';
  }

  @override
  String get homeStoriesNear => 'Stories near you';

  @override
  String get homeStoriesEmpty => 'Nobody nearby has posted anything yet.';

  @override
  String get homeStoriesA11yAdd => 'Post a story';

  @override
  String storyOnceA11y(String name) {
    return 'One-time story from $name';
  }

  @override
  String get storyOnceSeen => 'Seen';

  @override
  String get storyOnceOpenTitle => 'One look only';

  @override
  String storyOnceOpenBody(String name) {
    return 'This is $name\'s story and it can only be seen once: opening it uses it up.';
  }

  @override
  String get storyOnceOpenConfirm => 'View it now';

  @override
  String get storyOnceAlreadySeen => 'You have already seen that story';

  @override
  String get storyOnceOpenError => 'Could not open it. It may be gone.';

  @override
  String get storyPublishTitle => 'Post a story';

  @override
  String get storyPublishNormal => 'Regular story';

  @override
  String get storyPublishNormalBody =>
      'Lasts 24 h and can be watched as many times as they like.';

  @override
  String get storyPublishOnce => 'One-time view';

  @override
  String get storyPublishOnceBody =>
      'Each person opens it once, then it is gone.';

  @override
  String get toastStoryOncePublished => 'One-time story posted';

  @override
  String get createMoodTitle => 'Create your mood';

  @override
  String get createMoodBody =>
      'Build your own ball and add your line. People near you will see it exactly as you write it.';

  @override
  String get createMoodPreview => 'How it will look';

  @override
  String get createMoodEmojiLabel => 'Emoji';

  @override
  String get createMoodEmojiHint =>
      'Tap one below or type your own with the keyboard.';

  @override
  String get createMoodEmojiError => 'It has to be one emoji, and only one.';

  @override
  String get createMoodTextLabel => 'Your mood';

  @override
  String get createMoodTextHint => 'How you are today';

  @override
  String createMoodTextCount(int count) {
    return '$count characters left';
  }

  @override
  String get createMoodFamilyLabel => 'Which mood it hangs from';

  @override
  String get createMoodFamilyHelp =>
      'A made-up mood has no colour of its own: it inherits the one you pick, and that decides who finds you when filtering.';

  @override
  String get createMoodSave => 'Use this mood';

  @override
  String get createMoodNeedsText => 'Write your line to use it.';

  @override
  String estadosCreateOwn(String texto) {
    return 'Create «$texto»';
  }

  @override
  String get toastMoodPropioSet => 'Your mood is set';

  @override
  String get toastMoodPropioError => 'Could not save your mood. Try again.';

  @override
  String moodPeopleCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count people in this mood',
      one: '1 person in this mood',
    );
    return '$_temp0';
  }

  @override
  String get moodShortConocerGente => 'Meet';

  @override
  String get homeFeaturedUsed => 'most used';

  @override
  String get homeZoneMoods => 'Moods around you';

  @override
  String get archiveTitle => 'Story archive';

  @override
  String get archiveTabArchive => 'Archive';

  @override
  String get archiveTabLikes => 'Likes';

  @override
  String get archiveTabCalendar => 'Calendar';

  @override
  String get archiveTabLocation => 'Location';

  @override
  String get archiveEmpty => 'Your stories will show up here when they expire.';

  @override
  String get archiveEmptyNote =>
      'You don\'t have to mark anything: when they expire, all your stories are saved here.';

  @override
  String get archiveLikesEmpty =>
      'We\'re not saving the likes on your stories yet.';

  @override
  String get archiveLikesEmptyNote =>
      'As soon as we start counting them, your most liked stories will show up here.';

  @override
  String get archiveLikesNone => 'None of your past stories have likes yet.';

  @override
  String get archiveLocationEmpty =>
      'We\'re not saving where your stories were posted yet.';

  @override
  String get archiveLocationNote =>
      'When you post a story we only save the photo, the date and the mood: never where you were.';

  @override
  String get archivePrivacy =>
      'Only you can see your archive. Your expired stories are kept here privately.';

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
  String get emojiTabFace => 'Face';

  @override
  String get emojiTabSkin => 'Colour';

  @override
  String get emojiTabEyes => 'Eyes';

  @override
  String get emojiTabMouth => 'Mouth';

  @override
  String get emojiTabBackground => 'Background';

  @override
  String get emojiTabExtras => 'Extras';

  @override
  String get emoji3dTabCaras => 'Faces';

  @override
  String get emoji3dTabCorazones => 'Hearts';

  @override
  String get emoji3dTabGestos => 'Gestures';

  @override
  String get emoji3dTabAnimales => 'Animals';

  @override
  String get emoji3dTabComida => 'Food';

  @override
  String get emoji3dTabFiesta => 'Party';

  @override
  String get emoji3dTabCosas => 'Things';

  @override
  String get emoji3dTabBola => 'Ball';

  @override
  String get emojiRandom => 'Surprise me';

  @override
  String emojiExtrasHint(int count) {
    return 'Up to $count at a time.';
  }

  @override
  String get misMoodsTitle => 'My moods';

  @override
  String misMoodsCount(int count, int max) {
    return '$count of $max';
  }

  @override
  String get misMoodsSaveHint =>
      'It will be saved to My moods so you can wear it again another day.';

  @override
  String misMoodsFull(int count) {
    return 'You already have $count saved moods: delete one to save this.';
  }

  @override
  String get misMoodsDelete => 'Delete';

  @override
  String get misMoodsDeleteTitle => 'Delete this mood?';

  @override
  String misMoodsDeleteBody(String texto) {
    return '“$texto” will disappear from My moods. The one you are wearing now does not change.';
  }

  @override
  String get toastMiMoodDeleted => 'Mood deleted';

  @override
  String get toastMiMoodError => 'Couldn’t save to My moods. Try again.';

  @override
  String get commonBack => 'Back';

  @override
  String get commonAdd => 'Add';

  @override
  String get storyEditorText => 'Text';

  @override
  String get storyEditorSticker => 'Stickers';

  @override
  String get storyEditorMusic => 'Music';

  @override
  String get storyEditorDraw => 'Draw';

  @override
  String get storyEditorVeil => 'Dim';

  @override
  String get storyEditorDone => 'Done';

  @override
  String get storyEditorCaption => 'Add a caption...';

  @override
  String get storyEditorSend => 'Share';

  @override
  String get storyEditorAudience => 'Your story';

  @override
  String get storyEditorFlattenError =>
      'Couldn\'t burn in the overlays: posting the photo as it is.';

  @override
  String get storyLocationHint => 'Where are you?';

  @override
  String get storyTextHint => 'Type something';

  @override
  String get storyTextSize => 'Text size';

  @override
  String get storyTextColor => 'Colour';

  @override
  String get storyTextAlign => 'Alignment';

  @override
  String get storyTextHighlight => 'Highlight';

  @override
  String get storyTextEffects => 'Effects';

  @override
  String get storyTextEffectNone => 'Plain';

  @override
  String get storyTextEffectShadow => 'Shadow';

  @override
  String get storyTextEffectNeon => 'Neon';

  @override
  String get storyTextEffectOutline => 'Outline';

  @override
  String get storyTextMention => 'Mention';

  @override
  String get storyTextLocation => 'Location';

  @override
  String get musicTabForYou => 'For you';

  @override
  String get musicTabTrending => 'Trending';

  @override
  String get musicTabSaved => 'Saved';

  @override
  String get musicTabMoodi => 'From moodi';

  @override
  String get musicSave => 'Save song';

  @override
  String get musicUnsave => 'Remove from saved';

  @override
  String get musicSavedEmpty =>
      'You haven\'t saved any songs yet. Tap a bookmark to save one.';

  @override
  String get musicStickerNone => 'No sticker';

  @override
  String get musicStickerNoneHint => 'It plays, but stays hidden';

  @override
  String get musicStickerVinyl => 'Vinyl';

  @override
  String get musicStickerCover => 'Cover';

  @override
  String get musicStickerCard => 'Card';

  @override
  String get musicStickerLyrics => 'Music only';

  @override
  String get musicNone => 'No music';

  @override
  String get musicRestore => 'Add music';

  @override
  String musicFragmentSeconds(int n) {
    return '$n seconds';
  }

  @override
  String musicTrimHint(int desde, int hasta) {
    return 'From second $desde to $hasta';
  }

  @override
  String get musicCatalogOffline =>
      'The catalogue isn\'t responding: these are moodi\'s own songs.';

  @override
  String get musicCatalogCached =>
      'No connection to the catalogue: showing the latest results saved.';

  @override
  String get highlightsEmpty =>
      'Highlights keep the stories you pick: they stay on your profile even after they expire.';

  @override
  String get highlightNewScreenTitle => 'Add content';

  @override
  String get highlightNextButton => 'Next';

  @override
  String get highlightNoPastStories => 'You haven\'t posted any stories yet.';

  @override
  String get highlightPublishStory => 'Post a story';

  @override
  String get profileFollow => 'Follow';

  @override
  String get profileUnfollow => 'Unfollow';

  @override
  String get profileFollowRequested => 'Requested';

  @override
  String get profilePrivateLocked =>
      'Private profile. Follow this person to see what they post.';

  @override
  String get settingsPrivateProfile => 'Private profile';

  @override
  String get settingsPrivateProfileSubtitle =>
      'Only people who follow you will see your stories, highlights and photos. Your name, photo and mood stay visible, and you still show up in Nearby.';

  @override
  String get settingsFollowRequests => 'Follow requests';

  @override
  String get followRequestsTitle => 'Follow requests';

  @override
  String get followRequestsEmpty => 'No pending requests.';

  @override
  String get followRequestAccept => 'Accept';

  @override
  String get followRequestReject => 'Decline';

  @override
  String get toastFollowRequestSent =>
      'Request sent. We will let you know when they reply.';

  @override
  String get toastFollowError => 'That did not work. Try again.';

  @override
  String get settingsChatFollowersOnly =>
      'Only people I follow or who follow me';

  @override
  String get settingsChatFollowersOnlySubtitle =>
      'Anyone who follows you can message you directly, whether this is on or off. With this on, everyone else cannot even send you a mood request; the exception is people you follow, because following someone already says you are interested.';

  @override
  String get profileChatClosed =>
      'This person only accepts messages from people who follow them. Follow them and you will be able to write directly.';

  @override
  String get personDirectNotice =>
      'You follow them, so you can write directly.';

  @override
  String get coverPhotoTitle => 'Cover photo';

  @override
  String get coverAddOnTop => 'Add on top';

  @override
  String get coverAddButton => 'Add';

  @override
  String get coverHint =>
      'Drag to move; zoom or rotate with the wheel or the buttons. What’s inside the frame is what shows.';

  @override
  String get coverLayerBackground => 'Background';

  @override
  String coverLayerOnTop(int n) {
    return 'On top $n';
  }

  @override
  String get coverRotate => 'Rotate';

  @override
  String get coverCenter => 'Center';

  @override
  String get coverChange => 'Change';

  @override
  String get coverRemove => 'Remove';

  @override
  String get chatPreviewPhoto => 'Photo';

  @override
  String conversationModeTemporalNotice(String name) {
    return '$name turned on temporary mode. Whatever you write disappears as soon as the other person reads it.';
  }

  @override
  String conversationModeFixedNotice(String name) {
    return '$name went back to normal mode. New messages stay in the conversation.';
  }

  @override
  String get notifSomeone => 'Someone';

  @override
  String notifChatOpened(String name) {
    return '$name started a conversation with you';
  }

  @override
  String notifMoodRequest(String name) {
    return '$name sent you a mood request';
  }

  @override
  String notifMoodAccepted(String name) {
    return '$name accepted your mood request';
  }

  @override
  String notifMoodAcceptedByMe(String name) {
    return 'You accepted $name\'s mood request';
  }

  @override
  String notifMessageOnce(String name) {
    return '$name sent you a view once photo';
  }

  @override
  String notifMessageTemporal(String name) {
    return '$name sent you a temporary message';
  }

  @override
  String notifMessageVoice(String name) {
    return '$name sent you a voice note';
  }

  @override
  String notifMessagePhoto(String name) {
    return '$name sent you a photo';
  }

  @override
  String notifMessageText(String name, String text) {
    return '$name: $text';
  }

  @override
  String notifMoodExpired(String mood) {
    return 'Your $mood mood has expired';
  }

  @override
  String get profileFollowers => 'Followers';

  @override
  String get profileFollowing => 'Following';

  @override
  String get profileLikes => 'Likes';

  @override
  String get followsTitle => 'Followers and following';

  @override
  String get followsSearchHint => 'Search by name';

  @override
  String get followsFollowersEmpty => 'Nobody follows you yet.';

  @override
  String get followsFollowingEmpty => 'You\'re not following anyone yet.';

  @override
  String get followsNoResults => 'Nobody with that name.';

  @override
  String get followsNotFollowingBack => 'You don\'t follow them';

  @override
  String get followsOnlyNotFollowingBack => 'Only the ones you don\'t follow';

  @override
  String get discoverTitle => 'Discover people';

  @override
  String get discoverRequestsSection => 'Follow requests';

  @override
  String get discoverSeeAll => 'See all';

  @override
  String get discoverConfirm => 'Confirm';

  @override
  String get discoverDelete => 'Delete';

  @override
  String get discoverNoRequests => 'You have no pending requests.';

  @override
  String get discoverSuggestionsSection => 'Suggested for you';

  @override
  String get discoverNoSuggestions =>
      'Nobody to suggest yet. Go out with your mood on and come back.';

  @override
  String get discoverDismiss => 'Dismiss';

  @override
  String get discoverReasonFollowsYou => 'Follows you';

  @override
  String get discoverReasonHeart => 'You gave them a heart';

  @override
  String get discoverReasonSameMoodNearby => 'Near you and in your same mood';

  @override
  String get discoverReasonNearby => 'You crossed paths nearby';

  @override
  String get discoverNearbyNow => 'Near you now';

  @override
  String get discoverSameMoodNow => 'In your same mood';

  @override
  String discoverRequestedAgo(String cuando) {
    return 'asked $cuando';
  }

  @override
  String get discoverFollowRequestError => 'It didn’t work, try again.';

  @override
  String get discoverDismissError => 'Couldn’t dismiss.';

  @override
  String agoDays(int days) {
    return '$days d ago';
  }

  @override
  String agoWeeks(int weeks) {
    return '$weeks w ago';
  }

  @override
  String get notificationsLast7Days => 'Last 7 days';

  @override
  String get notificationsLast30Days => 'Last 30 days';

  @override
  String get notificationsOlder => 'Older';

  @override
  String notificationsFollowRequestsSummary(String name, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$name and $count others',
      one: '$name and 1 other',
      zero: '$name',
    );
    return '$_temp0';
  }

  @override
  String notificationsFollowRequestsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count people want to follow you',
      one: '1 person wants to follow you',
    );
    return '$_temp0';
  }

  @override
  String get settingsAgeRange => 'What ages you show up for';

  @override
  String get settingsAgeRangeHelp =>
      'Only people whose age is in this range will see you in Nearby. It doesn’t change who you see.';

  @override
  String get settingsAgeRangeAll => 'No filter: everyone sees you';

  @override
  String settingsAgeRangeSpan(int from, int to) {
    return 'From $from to $to';
  }

  @override
  String settingsAgeRangeSpanUp(int from, int to) {
    return 'From $from to $to and up';
  }

  @override
  String settingsAgeRangeShortUp(int from, int to) {
    return '$from – $to and up';
  }

  @override
  String get settingsAgeRangeMinNote =>
      'Not under 18: people aged 14 to 17 are in a separate space and never cross paths with adults.';

  @override
  String get settingsAgeRangeMinorFixed =>
      'Because you’re under 18, you’re in the 14–17 space: only people your age see you, and you only see people your age. This can’t be changed. When you turn 18 you’ll move to the adult space.';

  @override
  String get moodSoloAdultos =>
      'In the 14–17 space you can’t use party moods or text that mentions alcohol.';

  @override
  String get profileUnder14 => 'You must be at least 14 to use moodi.';

  @override
  String get profileMinorNotice =>
      'Because you’re under 18, you’ll join the 14–17 space, separate from adults, with a private profile by default. We recommend talking about it with your parent or guardian.';

  @override
  String get toastSaved => 'Saved.';

  @override
  String get toastSaveError => 'Couldn’t save.';

  @override
  String homeMoodActiveUntil(String time) {
    return 'active until $time';
  }

  @override
  String get homeChangeMood => 'Change mood';

  @override
  String get chooseMoodTitle => 'Choose your mood';

  @override
  String chooseMoodSubtitle(int count) {
    return '$count moods · or create your own';
  }

  @override
  String get chooseMoodCreateTitle => 'Create your mood';

  @override
  String get chooseMoodCreateBody => 'Give it a name, an emoji and a colour';

  @override
  String chooseMoodPeopleNearby(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count people nearby',
      one: '1 person nearby',
      zero: 'Nobody nearby yet',
    );
    return '$_temp0';
  }

  @override
  String chooseMoodSave(String name) {
    return 'Save “$name”';
  }

  @override
  String get chooseMoodResults => 'Results';

  @override
  String get chooseMoodNoResults => 'Nothing by that name. You can create it.';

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
  String get homeSearchPeople => 'Search people';

  @override
  String get searchPeopleScope => 'Among the people near you right now';

  @override
  String get searchPeopleEmpty => 'Nobody by that name around here.';

  @override
  String get searchPeopleHint => 'Type a name to search.';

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
  String get personNoContentTitle => 'Nothing published yet';

  @override
  String get cameraPickInstead => 'You can pick a photo you already have.';

  @override
  String get searchPeopleTooMany => 'Too many searches. Give it a second.';

  @override
  String get musicTabAll => 'All';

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
  String get musicGenreClassical => 'Classical';

  @override
  String get musicGenreElectronic => 'Electronic';

  @override
  String get musicGenreJazz => 'Jazz';

  @override
  String get musicGenreRock => 'Rock';

  @override
  String get musicGenreUrban => 'Urban';

  @override
  String get musicGenreParty => 'Party';

  @override
  String get musicGenreCinematic => 'Cinematic';

  @override
  String get musicGenreAcoustic => 'Acoustic';

  @override
  String get musicGenreWorld => 'World';

  @override
  String get musicMoodCalm => 'Calm';

  @override
  String get musicMoodHappy => 'Happy';

  @override
  String get musicMoodGroovy => 'Groovy';

  @override
  String get musicMoodIntense => 'Intense';

  @override
  String get musicMoodDark => 'Dark';

  @override
  String get musicMoodMysterious => 'Mysterious';

  @override
  String get highlightEditAction => 'Edit this highlight';

  @override
  String heartsFromRow(String name) {
    return '$name gave you a heart';
  }

  @override
  String heartsLegacyRow(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count from before, with no name',
      one: '1 from before, with no name',
    );
    return '$_temp0';
  }

  @override
  String get arrobaLabel => 'Your handle';

  @override
  String get arrobaHint => 'yourname';

  @override
  String get arrobaAyuda =>
      'It is unique on moodi, so people find you without mixing you up with anyone. Letters, numbers, dot and underscore.';

  @override
  String get arrobaLibre =>
      'Free. It\'s how people will find you, and it\'s unique.';

  @override
  String get arrobaCogida => 'Someone else has it';

  @override
  String get arrobaComprobando => 'Checking…';

  @override
  String arrobaFalloCorta(int min) {
    return 'At least $min characters';
  }

  @override
  String arrobaFalloLarga(int max) {
    return 'At most $max characters';
  }

  @override
  String get arrobaFalloCaracter =>
      'Only unaccented letters, numbers, dot and underscore';

  @override
  String get arrobaFalloEmpiezaMal => 'It has to start with a letter';

  @override
  String get arrobaFalloTerminaMal => 'It cannot end in a dot or an underscore';

  @override
  String get arrobaFalloDobleSeparador => 'No two dots or underscores in a row';

  @override
  String get arrobaFalloReservada => 'That handle is reserved';

  @override
  String get arrobaErrorRed => 'Could not check it. Try again.';

  @override
  String arrobaEspera(int dias) {
    return 'You will be able to change it in $dias days.';
  }

  @override
  String get arrobaTuya => 'This one is already yours';

  @override
  String get chatRequestsLink => 'Requests';

  @override
  String get chatRequestsTitle => 'Chat requests';

  @override
  String get chatRequestsEmptyTitle => 'No chat requests yet';

  @override
  String get chatRequestsEmptyBody =>
      'When someone wants to talk to you, their request shows up here. In Settings you can choose who may send them.';

  @override
  String get cameraRecordingSound => 'Recording sound';

  @override
  String get cameraFlash => 'Flash';

  @override
  String get moderacionBloqueo =>
      'That mood can\'t be published. Try wording it another way: people who don\'t know you are going to read it.';

  @override
  String get moderacionGrave =>
      'That mood goes against moodi\'s rules and can\'t be published.';

  @override
  String get moderacionEscribiendo =>
      'You won\'t be able to publish it like that.';

  @override
  String get moderacionRetirado =>
      'We removed your mood because it broke the rules. You can set a new one whenever you like.';

  @override
  String get emojiTabShape => 'Shape';

  @override
  String get emojiPreviewMap => 'How it looks on the map';

  @override
  String get moderacionNombreRetirado =>
      'We removed your name because it broke the rules. Pick another one to carry on.';

  @override
  String get moderacionRetiradoDenuncia =>
      'Several people reported your mood, so we removed it. If you think that\'s a mistake, you can appeal.';

  @override
  String get moderacionReclamar => 'Appeal';

  @override
  String moderacionReclamaOk(int dias) {
    return 'We gave you your mood back. Nobody can report it again for $dias days.';
  }

  @override
  String get moderacionReclamaNo => 'That mood can\'t be published anyway.';

  @override
  String get moderacionDenunciarMood => 'Report this mood';

  @override
  String get moderacionDenunciaEnviada => 'Thanks. We\'ll look into it.';

  @override
  String get arrobaMasTarde => 'Later';

  @override
  String notifTagged(String name) {
    return '$name tagged you in their story';
  }

  @override
  String get musicMomentParty => 'Party';

  @override
  String get musicMomentChill => 'Chill';

  @override
  String get musicMomentSummer => 'Summer';

  @override
  String get musicMomentMelancholy => 'Melancholy';

  @override
  String get musicMomentEnergy => 'Energy';

  @override
  String get musicMomentCinema => 'Movie mood';

  @override
  String get storyTagPeople => 'Tag';

  @override
  String get storyTagTitle => 'Tag someone';

  @override
  String get storyTagSearch => 'Search';

  @override
  String get storyTagNobody => 'Nobody you follow follows you back yet.';

  @override
  String get storyTagNoMatch => 'Nobody by that name.';

  @override
  String get storyTagLoadError => 'The list could not be loaded.';

  @override
  String storyTagFull(int max) {
    return 'Up to $max people.';
  }

  @override
  String storyTagWithOne(String name) {
    return 'with $name';
  }

  @override
  String storyTagWithMore(String name, int count) {
    return 'with $name and $count more';
  }

  @override
  String get storyTagRemoveMe => 'Remove me from this story';

  @override
  String get storyTagRemovedMe => 'You’re no longer in this story';

  @override
  String get storyTagOpenStory => 'View the story';

  @override
  String musicCatalogCredit(int tracks, int artists) {
    return '$tracks tracks by $artists artists · public domain and CC-BY, commercial use allowed';
  }

  @override
  String storyMusicMenuItem(String title) {
    return 'Music: $title';
  }

  @override
  String get storyMusicTitle => 'Music in this story';

  @override
  String get chooseMoodAllMoods => 'All moods';

  @override
  String get sectionHighlightsShort => 'Highlights';

  @override
  String get storyEditorMute => 'Mute sound';

  @override
  String get storyEditorUnmute => 'Unmute';

  @override
  String get storyEditorMusicMutes =>
      'With music, the video\'s own sound is turned off';

  @override
  String get profileEditAction => 'EDIT';

  @override
  String get profileBackgroundEdit => 'Change your background';

  @override
  String get profileBackgroundTitle => 'Your profile background';

  @override
  String get profileBackgroundColor => 'Choose a colour';

  @override
  String get profileBackgroundPhoto => 'Add a photo';

  @override
  String get profileBackgroundPhotoChange => 'Change the photo';

  @override
  String get profileBackgroundPhotoRemove => 'Remove the photo';

  @override
  String get profileBackgroundUploading => 'Uploading the photo…';

  @override
  String get profileFondoFrame => 'Frame your photo';

  @override
  String get profileFondoHint =>
      'Drag the photo to place it and use the slider to zoom in';

  @override
  String get profileFondoReset => 'Centre';

  @override
  String get profilePhotoChange => 'Change your photo';

  @override
  String get profileEmptyStoriesCta => 'Post your first story';

  @override
  String get moderacionDenunciaQuePasa =>
      'If three different people report it, their mood is taken down and nothing else: they are not blocked or removed, and they can appeal if it was a mistake.';

  @override
  String get moderacionDenunciaConfirmar => 'Report the mood';

  @override
  String notifGrupoInvitacion(String quien, String nombre) {
    return '$quien invited you to $nombre';
  }

  @override
  String notifGrupoMensaje(String quien, String nombre, String extracto) {
    return '$quien in $nombre: $extracto';
  }

  @override
  String notifGrupoMensajeMas(int n) {
    return 'and $n more';
  }

  @override
  String notifGrupoUnido(String quien, String nombre) {
    return '$quien joined $nombre';
  }

  @override
  String notifGrupoExpulsado(String nombre) {
    return 'You are no longer in $nombre';
  }

  @override
  String notifGrupoAdmin(String nombre) {
    return 'You now manage $nombre';
  }

  @override
  String notifGrupoMando(String nombre) {
    return '$nombre is yours now: its creator left';
  }

  @override
  String get resumenMesTitle => 'Your month';

  @override
  String nearbyA11yOpenProfileToFollow(String name) {
    return 'Open $name\'s profile to be able to message them';
  }

  @override
  String get shareNoWay => 'You can\'t share the card from here';

  @override
  String get resumenTituloCorto => 'Your month';

  @override
  String resumenTuMes(String mes) {
    return 'Your $mes';
  }

  @override
  String get resumenPortadaPie => 'Here it is';

  @override
  String get resumenHoraTitulo => 'Your nights start at';

  @override
  String get resumenFraseTitulo => 'What you wrote most';

  @override
  String resumenFraseVeces(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n nights',
      one: 'One night',
    );
    return '$_temp0';
  }

  @override
  String get resumenNocheTitulo => 'Your longest night';

  @override
  String resumenNocheCosas(int n) {
    return '$n things in a single night';
  }

  @override
  String get resumenCorazonesTitulo => 'Hearts you got';

  @override
  String get resumenCorazonesPie => 'And you still don\'t know from whom';

  @override
  String get resumenMoodTitulo => 'Your mood of the month';

  @override
  String resumenMoodVeces(int n) {
    return '$n times';
  }

  @override
  String get resumenSinTitulo => 'No recap this month';

  @override
  String get resumenSinPie => 'Go out, and next month there will be.';

  @override
  String get resumenCompartir => 'Share';

  @override
  String get resumenCambiarMusica => 'Another song';

  @override
  String get resumenCargando => 'Building your month…';

  @override
  String get signupEmailTitle => 'Confirm your email';

  @override
  String get signupEmailBody =>
      'Open it and you\'re in, no need to come back here. Without confirming it we couldn\'t get your account back if you lose your password.';

  @override
  String get signupEmailSentTo => 'We\'ve sent the link to';

  @override
  String get signupEmailWrong =>
      'If it\'s misspelled, [[cambiar]]. Check your spam too.';

  @override
  String get signupEmailChangeLink => 'change it';

  @override
  String get signupEmailWaiting => 'Waiting for you to open the link…';

  @override
  String get signupEmailNotArrived => 'Didn\'t get it?';

  @override
  String get signupEmailResend => 'Resend';

  @override
  String get signupEmailResent => 'We\'ve sent it again. Check your spam too.';

  @override
  String get signupEmailConfirmed => 'Confirmed';

  @override
  String signupStepOf(int paso, int total) {
    return '$paso of $total';
  }

  @override
  String get signupWhoTitle => 'Who are you?';

  @override
  String get signupWhoSubtitle =>
      'Just enough to exist on moodi. Your photo and anything you want to say go inside.';

  @override
  String get signupChangeEmailTitle => 'Change the address';

  @override
  String get signupChangeEmailBody =>
      'We\'ll start over: this account isn\'t confirmed yet, so there\'s nothing to lose. You\'ll have to type the right email and pick a password again.';

  @override
  String get signupChangeEmailCta => 'Start over';

  @override
  String get signupChangeEmailFailed =>
      'It didn\'t work. Use the arrow at the top and create the account with the right email.';

  @override
  String get feedbackTitle => 'Send feedback';

  @override
  String get feedbackSubtitle =>
      'Tell us what you would improve or what isn\'t working. We read it ourselves, without you leaving the app.';

  @override
  String get feedbackHint => 'Write your feedback here…';

  @override
  String get feedbackSend => 'Send';

  @override
  String get toastFeedbackThanks => 'Thanks for your feedback.';

  @override
  String get toastFeedbackError => 'Couldn\'t send it. Try again.';
}
