// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get timeJustNow => 'Just now';

  @override
  String timeMinuteAgo(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count min ago',
      one: '1 min ago',
      zero: 'Just now',
    );
    return '$_temp0';
  }

  @override
  String timeHourAgo(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count hours ago',
      one: '1 hour ago',
      zero: 'Just now',
    );
    return '$_temp0';
  }

  @override
  String get timeYesterday => 'Yesterday';

  @override
  String timeDayAgo(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count days ago',
      one: '1 day ago',
    );
    return '$_temp0';
  }

  @override
  String get appName => 'Anilord';

  @override
  String get latestTab => 'Latest';

  @override
  String get exploreTab => 'Explore';

  @override
  String get libraryTab => 'My Library';

  @override
  String get settingsTab => 'Settings';

  @override
  String get errorNotFound => 'This content is not available at the moment.';

  @override
  String get errorUnexpected => 'Something went wrong. Try again.';

  @override
  String get signInTitle => 'Sign in';

  @override
  String get registerTitle => 'Create an account';

  @override
  String get completeProfileTitle => 'Finish your profile';

  @override
  String get forgotTitle => 'Reset your password';

  @override
  String get labelEmail => 'Email';

  @override
  String get labelPassword => 'Password';

  @override
  String get labelDisplayName => 'Display name';

  @override
  String get labelUsername => 'Username';

  @override
  String get labelConfirmPassword => 'Confirm password';

  @override
  String get forgotPassword => 'Forgot your password?';

  @override
  String get forgotPasswordHint =>
      'That password does not match — you can reset it with a link sent to your address.';

  @override
  String get signInAction => 'Sign in';

  @override
  String get registerAction => 'Create account';

  @override
  String get orDivider => 'or';

  @override
  String get continueWithGoogle => 'Continue with Google';

  @override
  String get continueAsGuest => 'Continue as a guest';

  @override
  String get noAccountPrompt => 'Don\'t have an account? ';

  @override
  String get noAccountAction => 'Create one';

  @override
  String get haveAccountPrompt => 'Already have an account? ';

  @override
  String get haveAccountAction => 'Sign in';

  @override
  String get sendResetAction => 'Send recovery link';

  @override
  String get resetSent => 'We sent a recovery link to your inbox.';

  @override
  String get backToSignIn => 'Back to sign in';

  @override
  String get guestName => 'Guest';

  @override
  String get passwordVisibility => 'Show or hide the password';

  @override
  String get authBack => 'Back';

  @override
  String get authEmailRequired => 'Enter your email.';

  @override
  String get authEmailInvalid => 'That email address doesn\'t look right.';

  @override
  String get authPasswordRequired => 'Enter your password.';

  @override
  String get authPasswordTooShort => 'Use at least 6 characters.';

  @override
  String get authDisplayNameRequired => 'Enter a display name.';

  @override
  String get authUsernameRequired => 'Enter a username.';

  @override
  String get authUsernameInvalid =>
      '3–20 characters: lowercase letters, numbers, dot or underscore.';

  @override
  String get authPasswordMismatch => 'The passwords don\'t match.';

  @override
  String get passwordRuleLength => '8 characters or more';

  @override
  String get passwordRuleLetter => 'a letter';

  @override
  String get passwordRuleNumber => 'a number';

  @override
  String get passwordRuleSymbol => 'a symbol';

  @override
  String get authErrorInvalidCredentials =>
      'The email or password is incorrect.';

  @override
  String get authErrorEmailInUse =>
      'This email cannot be used for a new account. Try signing in, or use a different email.';

  @override
  String get authEmailInUseSignIn =>
      'This email is not available for a new account. If you already have one, sign in with it.';

  @override
  String get emailChangeTaken =>
      'This email is not available. Choose a different one.';

  @override
  String get registerEmailInUseResumeTitle => 'Finishing a sign-up?';

  @override
  String get registerEmailInUseResumeBody =>
      'If you started signing up earlier with this email, sign in with the same email and password to finish the remaining steps.';

  @override
  String get registerResumeAction => 'Sign in to finish it';

  @override
  String get authErrorUsernameTaken => 'That username is taken.';

  @override
  String get usernameChecking => 'checking…';

  @override
  String get usernameAvailable => 'available';

  @override
  String get usernameTaken => 'taken';

  @override
  String get authErrorWeakPassword =>
      'Choose a stronger password: at least 6 characters.';

  @override
  String get authErrorNetwork =>
      'Could not connect. Check your connection and try again.';

  @override
  String get authErrorUserNotFound => 'Wrong email or password.';

  @override
  String get authErrorUnknown => 'Something went wrong. Try again.';

  @override
  String get latestEpisodesSection => 'Latest episodes';

  @override
  String get heroWatchNow => 'Watch now';

  @override
  String episodeBadge(int number) {
    return 'Episode $number';
  }

  @override
  String get statusOngoing => 'Ongoing';

  @override
  String get statusCompleted => 'Completed';

  @override
  String get statusUpcoming => 'Upcoming';

  @override
  String get statusPaused => 'Paused';

  @override
  String get emptyLatest => 'No new episodes right now.';

  @override
  String get errorLoad => 'Couldn\'t load this content.';

  @override
  String get unexpectedError => 'Something went wrong';

  @override
  String get retry => 'Try again';

  @override
  String get searchHint => 'Search anime';

  @override
  String get clearSearch => 'Clear search';

  @override
  String get openFilters => 'Filters';

  @override
  String filtersActive(int count) {
    return '$count active filters';
  }

  @override
  String get suggestionsTitle => 'Suggestions';

  @override
  String get emptySuggestions => 'No suggestions right now.';

  @override
  String get emptySearch => 'No matching results.';

  @override
  String get detailsNoEpisodes => 'No episodes are available yet.';

  @override
  String get clearAll => 'Clear all';

  @override
  String get filterGenres => 'Genres';

  @override
  String get filterStatus => 'Status';

  @override
  String get filterType => 'Type';

  @override
  String get filterYear => 'Year';

  @override
  String get filterSort => 'Sort';

  @override
  String get filterAll => 'All';

  @override
  String get typeTv => 'TV';

  @override
  String get typeMovie => 'Movie';

  @override
  String get typeOva => 'OVA';

  @override
  String get typeOna => 'ONA';

  @override
  String get typeSpecial => 'Special';

  @override
  String get sortNewest => 'Newest';

  @override
  String get sortTopRated => 'Top rated';

  @override
  String get sortAlphabetical => 'Alphabetical';

  @override
  String get filtersReset => 'Reset';

  @override
  String get filtersApply => 'Apply';

  @override
  String get backLabel => 'Back';

  @override
  String get shareAction => 'Share';

  @override
  String shareText(String title) {
    return 'Watch $title on Anilord';
  }

  @override
  String get watchNow => 'Watch now';

  @override
  String get shareCardWatch => 'Watch now on Anilord';

  @override
  String shareCardRating(String value) {
    return 'Rating $value';
  }

  @override
  String continueWatching(int number) {
    return 'Continue episode $number';
  }

  @override
  String episodeCountLabel(int count) {
    return '$count episodes';
  }

  @override
  String episodesTitle(int count) {
    return 'Episodes ($count)';
  }

  @override
  String get episodeSort => 'Sort episodes';

  @override
  String get infoStudio => 'Studio';

  @override
  String get infoSeason => 'Season';

  @override
  String get infoEpisodeDuration => 'Episode duration';

  @override
  String durationMinutes(int minutes) {
    return '$minutes min';
  }

  @override
  String get showMore => 'Show more';

  @override
  String get showLess => 'Show less';

  @override
  String get markWatched => 'Mark as watched';

  @override
  String get markUnwatched => 'Mark as unwatched';

  @override
  String get relatedTitle => 'You might also like';

  @override
  String get sectionWatching => 'Watching';

  @override
  String get sectionLater => 'Later';

  @override
  String get sectionCompleted => 'Completed';

  @override
  String get sectionSoon => 'Watch soon';

  @override
  String emptySection(String section) {
    return 'No titles in $section';
  }

  @override
  String lastWatchedEpisode(int number) {
    return 'Last watched: episode $number';
  }

  @override
  String get librarySheetTitle => 'Add to library';

  @override
  String get removeFromLibrary => 'Remove from library';

  @override
  String libraryAddedTo(String section) {
    return 'Added to $section';
  }

  @override
  String get libraryRemoved => 'Removed from the library';

  @override
  String get undo => 'Undo';

  @override
  String get playbackFailed => 'This episode couldn\'t play';

  @override
  String get play => 'Play';

  @override
  String get cancel => 'Cancel';

  @override
  String get nextEpisodeTitle => 'Next episode';

  @override
  String get previousEpisode => 'Previous episode';

  @override
  String get nextEpisode => 'Next episode';

  @override
  String get skipIntro => 'Skip intro';

  @override
  String resumeFrom(Object time) {
    return 'Resume from $time';
  }

  @override
  String get playFromStart => 'From the start';

  @override
  String serverLabel(Object number) {
    return 'Server $number';
  }

  @override
  String get qualityTitle => 'Quality';

  @override
  String get qualityAuto => 'Auto';

  @override
  String get speedTitle => 'Speed';

  @override
  String get subtitlesTitle => 'Subtitles';

  @override
  String get subtitlesOff => 'Off';

  @override
  String get subtitleSize => 'Subtitle size';

  @override
  String get subtitleSizeSmall => 'Small';

  @override
  String get subtitleSizeMedium => 'Medium';

  @override
  String get subtitleSizeLarge => 'Large';

  @override
  String get subtitleColor => 'Subtitle color';

  @override
  String get subtitleBackground => 'Subtitle background';

  @override
  String get sleepTimerTitle => 'Sleep timer';

  @override
  String get sleepOff => 'Off';

  @override
  String sleepMinutes(Object minutes) {
    return 'After $minutes minutes';
  }

  @override
  String get sleepEndOfEpisode => 'End of episode';

  @override
  String get sleepActiveTooltip => 'Sleep timer is on';

  @override
  String get lockTooltip => 'Lock screen';

  @override
  String get unlockTooltip => 'Unlock screen';

  @override
  String get settingsTooltip => 'Settings';

  @override
  String get serversTooltip => 'Servers';

  @override
  String get pipTooltip => 'Picture in picture';

  @override
  String get aspectTooltip => 'Aspect ratio';

  @override
  String get fitContain => 'Fit';

  @override
  String get fitCover => 'Fill';

  @override
  String get fitStretch => 'Stretch';

  @override
  String seekBackSeconds(Object seconds) {
    return 'Back $seconds seconds';
  }

  @override
  String seekForwardSeconds(Object seconds) {
    return 'Forward $seconds seconds';
  }

  @override
  String get settingsSectionAppearance => 'Appearance & display';

  @override
  String get settingsSectionContent => 'Content';

  @override
  String get googleCancelledToast => 'Google sign-in was cancelled';

  @override
  String get googleSignedIn => 'Signed in';

  @override
  String get contentBlockedTitle => 'This title is hidden';

  @override
  String get contentBlockedBody => 'It is kept behind the +18 content setting.';

  @override
  String get adultContentTitle => '+18 content';

  @override
  String get adultContentHint => 'Not available under 18';

  @override
  String get adultLockedToast => 'Not available under 18';

  @override
  String get adultConfirmTitle => 'Show +18 content?';

  @override
  String get adultConfirmBody =>
      'It will appear across every screen. You can hide it again at any time.';

  @override
  String get settingsSectionPlayer => 'Player';

  @override
  String get settingsSectionDownloads => 'Downloads & storage';

  @override
  String get settingsSectionNotifications => 'Notifications';

  @override
  String get randomAnimeAction => 'Show a random title';

  @override
  String get dataSaverTitle => 'Data saver';

  @override
  String get dataSaverOff => 'Off';

  @override
  String get dataSaverMobile => 'On mobile data only';

  @override
  String get dataSaverAlways => 'Always';

  @override
  String get detailsAction => 'Details';

  @override
  String get addToLibrary => 'Add to library';

  @override
  String get copyTitleAction => 'Copy name';

  @override
  String get selectAction => 'Select';

  @override
  String get selectAll => 'Select all';

  @override
  String stepOf(int current, int total) {
    return 'Step $current of $total';
  }

  @override
  String selectionCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count selected',
      one: 'One selected',
    );
    return '$_temp0';
  }

  @override
  String get deleteSelectedTitle => 'Delete the selected episodes?';

  @override
  String deleteSelectedBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count episodes are removed from this device.',
      one: 'One episode is removed from this device.',
    );
    return '$_temp0';
  }

  @override
  String libraryMoved(String section) {
    return 'Moved to $section';
  }

  @override
  String get moveToSection => 'Move to another section';

  @override
  String get deleteDownloadAction => 'Delete download';

  @override
  String get continueAction => 'Continue watching';

  @override
  String get settingsSectionAbout => 'About';

  @override
  String get settingsLanguage => 'Language';

  @override
  String get languageArabic => 'Arabic';

  @override
  String get languageEnglish => 'English';

  @override
  String get settingsTheme => 'Theme';

  @override
  String get themeSystem => 'System default';

  @override
  String get themeLight => 'Light';

  @override
  String get themeDark => 'Dark';

  @override
  String get settingsAmoled => 'Black mode';

  @override
  String get settingsAmoledHint => 'Recommended for AMOLED screens';

  @override
  String get settingsFontSize => 'Text size';

  @override
  String get fontSizeSmall => 'Small';

  @override
  String get fontSizeDefault => 'Default';

  @override
  String get fontSizeLarge => 'Large';

  @override
  String get settingsCardLayout => 'Card layout';

  @override
  String get cardLayoutList => 'List';

  @override
  String get cardLayoutGrid => 'Grid';

  @override
  String get settingsDigits => 'Numbers';

  @override
  String get digitsWestern => 'Western (0123)';

  @override
  String get digitsArabic => 'Arabic-Indic (٠١٢٣)';

  @override
  String get settingsDensity => 'List density';

  @override
  String get densityComfortable => 'Comfortable';

  @override
  String get densityCompact => 'Compact';

  @override
  String durationMinutesShort(int count) {
    return '$count m';
  }

  @override
  String durationHoursShort(int count) {
    return '$count h';
  }

  @override
  String durationHoursMinutes(int hours, int minutes) {
    return '$hours h $minutes m';
  }

  @override
  String get settingsDefaultQuality => 'Default quality';

  @override
  String get qualityHighest => 'Highest available';

  @override
  String get settingsDefaultSpeed => 'Default speed';

  @override
  String get settingsSeekDuration => 'Double-tap seek';

  @override
  String secondsShort(int seconds) {
    return '${seconds}s';
  }

  @override
  String get settingsGestures => 'Gestures';

  @override
  String get settingsSeekPreview => 'Seek preview while dragging';

  @override
  String get settingsAutoPlayNext => 'Auto-play next episode';

  @override
  String get settingsSkipIntro => 'Skip intro button';

  @override
  String get settingsResume => 'Resume from last position';

  @override
  String get settingsAutoPip => 'Auto picture-in-picture';

  @override
  String get settingsSubtitles => 'Subtitles';

  @override
  String get subtitleBackgroundNone => 'None';

  @override
  String get subtitleBackgroundSoft => 'Semi-transparent';

  @override
  String get subtitleBackgroundSolid => 'Solid';

  @override
  String get subtitlePreview => 'This is how subtitles appear';

  @override
  String get subtitleBackgroundLabel => 'Background';

  @override
  String get settingsDownloadQuality => 'Default download quality';

  @override
  String get settingsFallbackQuality => 'Fallback quality';

  @override
  String get settingsWifiOnly => 'Wi-Fi only downloads';

  @override
  String get settingsMaxSpeed => 'Download speed limit';

  @override
  String get speedUnlimited => 'Unlimited';

  @override
  String speedLimit(String speed) {
    return '$speed MB/s';
  }

  @override
  String get settingsConcurrent => 'Simultaneous downloads';

  @override
  String get settingsDeleteAfterWatch => 'Delete episode after watching';

  @override
  String get settingsShowInGallery => 'Show episodes in the device gallery';

  @override
  String get downloadRemoved => 'The file was removed from the device';

  @override
  String get settingsStorageUsed => 'Storage used';

  @override
  String get settingsClearCache => 'Clear cache';

  @override
  String get cacheClearTitle => 'Clear cache';

  @override
  String get cacheClearBody =>
      'Cached images and source data will be removed. Your library and progress stay untouched.';

  @override
  String cacheCleared(String size) {
    return 'Freed $size';
  }

  @override
  String get actionClear => 'Clear';

  @override
  String sizeKb(String value) {
    return '$value KB';
  }

  @override
  String sizeMb(String value) {
    return '$value MB';
  }

  @override
  String get settingsNewEpisodes => 'New episode alerts';

  @override
  String get settingsLibraryAlerts => 'My library alerts';

  @override
  String get settingsQuietHours => 'Quiet hours';

  @override
  String get settingsQuietFrom => 'From';

  @override
  String get settingsQuietTo => 'To';

  @override
  String get notificationsDenied =>
      'Notifications are blocked in your system settings.';

  @override
  String get openSettingsAction => 'Settings';

  @override
  String get notificationNewEpisodesChannel => 'New episodes';

  @override
  String get notificationLibraryChannel => 'My library';

  @override
  String get settingsCheckUpdates => 'Check for updates';

  @override
  String get settingsChangelog => 'Changelog';

  @override
  String versionLabel(String version) {
    return 'Version $version';
  }

  @override
  String updateAvailableTitle(String version) {
    return 'A new version is available';
  }

  @override
  String get updateDownload => 'Download';

  @override
  String get upToDate => 'You\'re on the latest version';

  @override
  String get updateCheckFailed => 'Couldn\'t check for updates right now.';

  @override
  String get changelogEmpty => 'No notes for this release.';

  @override
  String get profileSaved => 'Profile updated';

  @override
  String get avatarPickFailed => 'Couldn\'t pick that image.';

  @override
  String get profilePhoto => 'Profile photo';

  @override
  String get signOutAction => 'Sign out';

  @override
  String get signOutTitle => 'Sign out';

  @override
  String get signOutBody => 'Do you want to sign out of your account?';

  @override
  String get signOutUnsyncedBody =>
      'Some changes have not been synced and will be lost when you sign out.';

  @override
  String get downloadsTitle => 'Downloads';

  @override
  String get downloadsTabActive => 'Downloading';

  @override
  String get downloadsTabCompleted => 'Completed';

  @override
  String get downloadAction => 'Download';

  @override
  String get downloadAll => 'Download all';

  @override
  String get downloadAllTitle => 'Download every episode?';

  @override
  String downloadAllBody(int count) {
    return '$count episodes from the selected range will be downloaded at the default quality.';
  }

  @override
  String get downloadNext => 'Next episode';

  @override
  String get downloadNextThree => 'Next three episodes';

  @override
  String get downloadNextFive => 'Next five episodes';

  @override
  String get downloadRemaining => 'All remaining episodes';

  @override
  String get downloadPause => 'Pause';

  @override
  String get downloadResume => 'Resume';

  @override
  String get downloadCancel => 'Cancel download';

  @override
  String get downloadDelete => 'Delete download';

  @override
  String get downloadPlay => 'Play';

  @override
  String get downloadPausedAll => 'Every download was paused';

  @override
  String get downloadsPauseAll => 'Pause all';

  @override
  String get downloadsResumeAll => 'Resume all';

  @override
  String get downloadQueued => 'Queued';

  @override
  String get downloadPaused => 'Paused';

  @override
  String get downloadFailed => 'The download could not finish';

  @override
  String get downloadCorrupt => 'The file is damaged';

  @override
  String get downloadRedownload => 'Download again';

  @override
  String get downloadUnavailable => 'This title cannot be downloaded right now';

  @override
  String get downloadStorageFull =>
      'There is not enough space to start the download';

  @override
  String get downloadPausedOffWifi => 'Downloads paused until Wi-Fi returns';

  @override
  String get downloadStartFailed => 'The download could not start';

  @override
  String get downloadStarted => 'Download started';

  @override
  String get downloadsEmptyActive => 'Nothing is downloading right now';

  @override
  String get downloadsEmptyCompleted => 'No episode has been downloaded yet';

  @override
  String downloadsStorageSummary(String used, String free) {
    return '$used used by downloads • $free free';
  }

  @override
  String downloadsGroupCount(int count, String size) {
    return '$count episodes • $size';
  }

  @override
  String downloadEpisodeLine(int number, String quality) {
    return 'Episode $number • $quality';
  }

  @override
  String downloadOfTotal(String done, String total) {
    return '$done of $total';
  }

  @override
  String downloadSpeedLabel(String speed) {
    return '$speed/s';
  }

  @override
  String get downloadDeleteGroupTitle => 'Delete these episodes?';

  @override
  String downloadDeleteGroupBody(int count, String title) {
    return '$count episodes of “$title” will be removed from downloads.';
  }

  @override
  String get downloadsDeleteAllTitle => 'Delete every download?';

  @override
  String get downloadsDeleteAllBody =>
      'All downloaded episodes will be removed. Your library and watch history stay as they are.';

  @override
  String get downloadDeleted => 'Download deleted';

  @override
  String get downloadUndo => 'Undo';

  @override
  String get downloadRetry => 'Try again';

  @override
  String get downloadOfflineReady => 'Available offline';

  @override
  String get downloadNotificationChannel => 'Downloads';

  @override
  String get settingsDeleteAllDownloads => 'Delete all downloads';

  @override
  String get profileTitle => 'Profile';

  @override
  String get accountInfoSection => 'Account info';

  @override
  String get accountSettingsSection => 'Account settings';

  @override
  String get displayNameLabel => 'Display name';

  @override
  String get usernameLabel => 'Username';

  @override
  String get emailLabel => 'Email address';

  @override
  String get ageLabel => 'Age';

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
  String get confirmAction => 'Confirm';

  @override
  String get birthDateTooYoung =>
      'The minimum age is 13 — pick an earlier date';

  @override
  String get birthDateLockedToast =>
      'The birth date is saved and can\'t be changed';

  @override
  String get countryLockedToast => 'The country is saved and can\'t be changed';

  @override
  String get birthDateCountryImmutableTitle =>
      'The birth date and country can\'t be changed after saving';

  @override
  String get birthDateCountryImmutableBody =>
      'Check the date and country before confirming; neither can be edited later.';

  @override
  String get countryLabel => 'Country';

  @override
  String get appLanguageLabel => 'Preferred language';

  @override
  String get joinedLabel => 'Joined';

  @override
  String get notSet => 'Not set';

  @override
  String ageYears(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count years old',
      one: '1 year old',
    );
    return '$_temp0';
  }

  @override
  String get agePickerTitle => 'Choose your age';

  @override
  String get countryPickerTitle => 'Choose your country';

  @override
  String get searchCountry => 'Search countries';

  @override
  String get saveChanges => 'Save';

  @override
  String get changePasswordTitle => 'Change password';

  @override
  String get currentPasswordLabel => 'Current password';

  @override
  String get newPasswordLabel => 'New password';

  @override
  String get confirmPasswordLabel => 'Confirm password';

  @override
  String get passwordUpdated => 'Password changed';

  @override
  String get linkingTitle => 'Linked accounts';

  @override
  String get linkedStatus => 'Linked';

  @override
  String get googleProviderLabel => 'Google';

  @override
  String get emailProviderLabel => 'Email';

  @override
  String get linkAction => 'Link';

  @override
  String get providerLinked => 'Account linked';

  @override
  String get syncLabel => 'Sync';

  @override
  String get deleteAccountAction => 'Delete account';

  @override
  String get deleteAccountTitle => 'Delete your account?';

  @override
  String get deleteAccountBody =>
      'Your account and its data will be permanently deleted from this device and from the cloud.';

  @override
  String deleteAccountFieldLabel(String username) {
    return 'Type the username $username to confirm';
  }

  @override
  String get deleteAccountMismatch => 'The username does not match.';

  @override
  String get deleteAccountWarning =>
      'Warning: deleting your account cannot be undone.';

  @override
  String get deleteAccountAgree =>
      'I understand that my account will be permanently deleted and this cannot be undone.';

  @override
  String get accountDeleted => 'Account deleted';

  @override
  String get chooseFromGallery => 'Choose from gallery';

  @override
  String get removePhoto => 'Remove photo';

  @override
  String get photoRemoved => 'Photo removed';

  @override
  String get guestProfileBody =>
      'Sign in to keep your library and your anime on all your devices.';

  @override
  String get guestSyncPromptTitle => 'Sync requires an account';

  @override
  String get guestSyncPromptBody =>
      'Create an account to sync your library, watch progress and stats across your devices.';

  @override
  String get continueWatchingSection => 'Continue watching';

  @override
  String continueNextEpisode(int number) {
    return 'Next episode $number';
  }

  @override
  String continueEpisodeRemaining(int number, int minutes) {
    return 'Episode $number • $minutes min left';
  }

  @override
  String get continueRemove => 'Remove from continue watching';

  @override
  String get continueRemoved => 'Removed from continue watching';

  @override
  String get actionFailed => 'That action could not be completed.';

  @override
  String get markWatchedAction => 'Mark as watched';

  @override
  String get librarySearchHint => 'Search your library';

  @override
  String get librarySearchEmpty => 'Nothing matches your search';

  @override
  String get sortByTitle => 'Sort';

  @override
  String get sortLastUpdated => 'Last updated';

  @override
  String get sortDateAdded => 'Date added';

  @override
  String get sortAlphabeticalLabel => 'Alphabetical';

  @override
  String get sortTopRatedLabel => 'Top rated';

  @override
  String get sortAscending => 'Ascending';

  @override
  String get sortDescending => 'Descending';

  @override
  String get recentSearchesTitle => 'Recent searches';

  @override
  String get clearAllSearches => 'Clear all';

  @override
  String get removeSearchAction => 'Remove';

  @override
  String updateAvailableBody(String version) {
    return 'Anilord $version is ready with fixes and improvements.';
  }

  @override
  String get updateRequiredTitle => 'Update required';

  @override
  String updateRequiredBody(String version) {
    return 'This version can no longer load content. Update to Anilord $version to continue.';
  }

  @override
  String get updateNowAction => 'Update';

  @override
  String get updateLaterAction => 'Later';

  @override
  String get newVersionTitle => 'New version available';

  @override
  String get updateSheetTitle => 'A new update is ready';

  @override
  String get updateSheetSubtitle =>
      'A newer version of Anilord is ready to download.';

  @override
  String get updateCurrentVersion => 'Current version';

  @override
  String get updateNewVersion => 'New version';

  @override
  String get updateSizeLabel => 'Update size';

  @override
  String get updateHighlightsTitle => 'What is new';

  @override
  String get updateHighlightsFallback => 'Speed and stability fixes.';

  @override
  String get updateDownloadingLabel => 'Downloading';

  @override
  String updateDownloadPercent(int percent) {
    return '$percent%';
  }

  @override
  String get updateDownloadFailed =>
      'The update could not download. Check your connection and try again.';

  @override
  String get updateInstallNow => 'Install update';

  @override
  String get updateReadyToInstall =>
      'Download finished. Complete the install in the system window.';

  @override
  String get updateOpenPage => 'Open the release page';

  @override
  String get updateNotificationTitle => 'A new update is ready';

  @override
  String updateNotificationBody(String version) {
    return 'Anilord $version is available now. Tap to download and install.';
  }

  @override
  String get updateNotificationChannel => 'App updates';

  @override
  String get playerFailedTitle => 'This episode could not start';

  @override
  String get playerFailedBody =>
      'Try again, or pick another server from the details page.';

  @override
  String get routeFailedTitle => 'This page is not available';

  @override
  String get routeFailedBody =>
      'The link was not valid. Go back and try again.';

  @override
  String get backToHome => 'Back to home';

  @override
  String get librarySaveFailed => 'Could not save to the library. Try again.';

  @override
  String get notificationsTitle => 'Notifications';

  @override
  String get notificationsMarkAllRead => 'Mark all as read';

  @override
  String get notificationsClearAllTitle => 'Clear every notification?';

  @override
  String get notificationsClearAllBody =>
      'The list is emptied. This cannot be undone.';

  @override
  String get notificationsToday => 'Today';

  @override
  String get notificationsYesterday => 'Yesterday';

  @override
  String get notificationsOlder => 'Older';

  @override
  String get notificationsEmpty => 'No notifications yet';

  @override
  String get downloadPreparing => 'Preparing';

  @override
  String get downloadWaitingWifi => 'Waiting for Wi-Fi';

  @override
  String downloadEtaMinutes(int minutes) {
    return '$minutes min left';
  }

  @override
  String get settingsDownloadNotifications => 'Download notifications';

  @override
  String get settingsAutoResume => 'Resume downloads automatically';

  @override
  String get downloadSelectEpisodes => 'Choose episodes';

  @override
  String get downloadSelectAll => 'All';

  @override
  String get downloadSelectUnwatched => 'Unwatched';

  @override
  String get downloadSelectCurrentRange => 'Current range';

  @override
  String get downloadSelectFromTo => 'From – to';

  @override
  String downloadSelectedCount(int count) {
    return 'Download ($count)';
  }

  @override
  String get downloadSelectTitle => 'Choose episodes';

  @override
  String get downloadSelectQuality => 'Quality';

  @override
  String episodeAvailableBanner(int number) {
    return 'Episode $number is now available 🎉🎉';
  }

  @override
  String get movieAvailableBanner => 'New movie available now 🎉🎉';

  @override
  String get notificationFromLibrary => 'From your library';

  @override
  String notificationsEpisodeGroup(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count new episodes',
      one: '1 new episode',
      zero: 'No new episodes',
    );
    return '$_temp0';
  }

  @override
  String get timeNow => 'Now';

  @override
  String timeMinutesAgo(int minutes) {
    return '$minutes min ago';
  }

  @override
  String timeHoursAgo(int hours) {
    return '$hours h ago';
  }

  @override
  String timeDaysAgo(int days) {
    return '$days d ago';
  }

  @override
  String get notificationDeleted => 'Notification removed';

  @override
  String get setupLanguageTitle => 'Choose your language';

  @override
  String get setupAppearanceTitle => 'How should it look?';

  @override
  String get setupNotificationsTitle => 'New episode alerts';

  @override
  String get setupNotificationsCard => 'Tell me when a new episode arrives';

  @override
  String get setupLater => 'You can change this later in Settings.';

  @override
  String get setupNext => 'Next';

  @override
  String get setupBack => 'Back';

  @override
  String get setupStart => 'Start';

  @override
  String get setupBlack => 'Black';

  @override
  String get contentUnavailable => 'Unavailable';

  @override
  String get detailsUnavailableTitle => 'This title is no longer available';

  @override
  String get detailsUnavailableBody =>
      'It stays in your library and history, but it is no longer available to watch.';

  @override
  String get sourceHealthTitle => 'Source check';

  @override
  String get sourceHealthRun => 'Run check';

  @override
  String get sourceHealthCopy => 'Copy report';

  @override
  String get sourceHealthCopied => 'Report copied';

  @override
  String get sourceHealthEmpty => 'Run the check first.';

  @override
  String get sourceHealthHint =>
      'A quick check per source with timing and result. The report holds no personal data.';

  @override
  String get privacyTitle => 'Privacy and security';

  @override
  String get termsTitle => 'Terms and conditions';

  @override
  String get settingsApply => 'Apply';

  @override
  String get downloadPausedNotification => 'Paused';

  @override
  String downloadCompletedNotification(int number) {
    return 'Episode $number downloaded ✅';
  }

  @override
  String downloadsRunningTitle(int count) {
    return '$count downloads running';
  }

  @override
  String sizeGb(String value) {
    return '$value GB';
  }

  @override
  String get saveAction => 'Save';

  @override
  String get downloadNameLabel => 'File name';

  @override
  String get downloadNameForAll => 'Name for all episodes';

  @override
  String get downloadRenameAction => 'Rename';

  @override
  String get downloadApproximate => '≈';

  @override
  String downloadTotalLine(String size) {
    return 'Total $size';
  }

  @override
  String downloadFreeSpace(String free) {
    return '$free free';
  }

  @override
  String downloadEpisodesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count episodes',
      one: '1 episode',
    );
    return '$_temp0';
  }

  @override
  String get diagnosticsTitle => 'Diagnostics';

  @override
  String get diagnosticsHint =>
      'An internal log of states, errors and timings. It holds no source names or addresses.';

  @override
  String get diagnosticsExport => 'Export log';

  @override
  String get diagnosticsClear => 'Clear log';

  @override
  String get diagnosticsCleared => 'Log cleared';

  @override
  String get diagnosticsEmpty => 'No log yet';

  @override
  String get diagnosticsExportFailed => 'Couldn\'t export the log';

  @override
  String get titleCopied => 'Title copied';

  @override
  String get permissionsTitle => 'Before we start';

  @override
  String permissionsStep(int step, int total) {
    return 'Permission $step of $total';
  }

  @override
  String get permissionsAllow => 'Allow';

  @override
  String get permissionsOpenSettings => 'Open settings';

  @override
  String get permissionsLater => 'Later';

  @override
  String get permissionsDenied =>
      'Not granted — you can turn it on in the device settings';

  @override
  String get permissionNotificationsTitle => 'Notifications';

  @override
  String get permissionNotificationsBody =>
      'So downloads and their progress show in your device\'s notification shade, and new episodes reach you.';

  @override
  String get permissionStorageTitle => 'Storage';

  @override
  String get permissionStorageBody =>
      'To keep downloaded episodes on the device and read them offline.';

  @override
  String get permissionBackgroundTitle => 'Background work';

  @override
  String get permissionBackgroundBody =>
      'So a download and the new-episode check continue while the app is in the background.';

  @override
  String get permissionBatteryTitle => 'Battery optimisation';

  @override
  String get permissionBatteryBody =>
      'Exempting the app stops the system from cutting a long download short.';

  @override
  String get watchStatsTitle => 'My Statistics';

  @override
  String get watchStatsQuickLabel => 'Watch time';

  @override
  String get watchStatsEpisodesLabel => 'Episodes';

  @override
  String get watchStatsStreakLabel => 'Day streak';

  @override
  String get watchStatsThisWeek => 'This week';

  @override
  String get watchStatsThisMonth => 'This month';

  @override
  String get watchStatsAllTime => 'All time';

  @override
  String get watchStatsWatchTime => 'Watch time';

  @override
  String get watchStatsEpisodesWatched => 'Episodes watched';

  @override
  String get watchStatsCompleted => 'Completed works';

  @override
  String get watchStatsInProgress => 'In progress';

  @override
  String watchStatsLongestStreak(Object days) {
    return 'Longest streak: $days days';
  }

  @override
  String get watchStatsEmpty => 'No views in this period';

  @override
  String get watchStatsAveragePerDay => 'Daily average';

  @override
  String get watchStatsMostWatchedTime => 'You watch mostly';

  @override
  String get watchStatsMostActiveDay => 'Most active day';

  @override
  String get watchStatsMorning => 'Morning (5–12)';

  @override
  String get watchStatsAfternoon => 'Afternoon (12–17)';

  @override
  String get watchStatsEvening => 'Evening (17–21)';

  @override
  String get watchStatsNight => 'Night (21–5)';

  @override
  String get watchStatsOther => 'Other';

  @override
  String get watchStatsTopGenre => 'Top genre';

  @override
  String get watchStatsMostWatched => 'Most watched';

  @override
  String get emailVerificationTitle => 'Verify your email';

  @override
  String emailVerificationBody(String email) {
    return 'A verification link is sent to $email. Open it to verify your account, then come back.';
  }

  @override
  String get emailVerificationSent => 'Verification email sent.';

  @override
  String emailVerificationSentTo(String email) {
    return 'Verification email sent to $email.';
  }

  @override
  String get emailVerificationSpamHint =>
      "Can't find it? Check your spam folder.";

  @override
  String get emailVerificationSending => 'Sending verification email…';

  @override
  String get emailVerificationNotSent =>
      'Verification email not sent yet. Tap to resend.';

  @override
  String get emailVerificationResend => 'Resend verification email';

  @override
  String get reportProblemTitle => 'Report a problem';

  @override
  String get reportProblemHint => 'Describe what went wrong…';

  @override
  String get reportProblemSubmit => 'Send';

  @override
  String get reportProblemAction => 'Report a problem';

  @override
  String get reportProblemSuccess => 'Thanks, we received your report.';

  @override
  String get reportProblemLimitReached =>
      'You reached the daily limit (3 reports).';

  @override
  String get reportProblemSignInRequired => 'Sign in to report a problem.';

  @override
  String get usernameTooShort => 'too short (at least 3 characters)';

  @override
  String get usernameTooLong => 'too long (max 20 characters)';

  @override
  String get usernameMustStartWithLetter => 'must start with a letter';

  @override
  String get usernameInvalidChars => 'invalid characters';

  @override
  String get usernameReserved => 'reserved name';

  @override
  String get usernameRepeatedSeparators => 'no repeated dot or underscore';

  @override
  String get usernameTrailingSeparator => 'cannot end with a dot or underscore';

  @override
  String get usernameBlocked => 'that name is not allowed';

  @override
  String get usernameCheckFailed => 'Couldn\'t check';

  @override
  String get authDisplayNameTooShort => 'At least 2 characters';

  @override
  String get authDisplayNameTooLong => 'At most 30 characters';

  @override
  String get authErrorGoogleSignIn =>
      'Google sign-in failed. Please try again.';

  @override
  String get authErrorGoogleConfig =>
      'Google sign-in is misconfigured in this build. Make sure the app is the official build.';

  @override
  String get authErrorGoogleNetwork =>
      'Google could not be reached. Check your connection and try again.';

  @override
  String get authErrorGoogleToken =>
      'Google did not return sign-in data. Update Google Play services and try again.';

  @override
  String authErrorUsernameCooldown(String date) {
    return 'You can change your username from $date.';
  }

  @override
  String get authErrorAgeRestricted => 'You must be at least 13 years old.';

  @override
  String get authErrorDifferentCredential =>
      'That email already signs in another way. Sign in with your password, then link Google.';

  @override
  String get authErrorEmailNotVerified => 'Verify your email address first.';

  @override
  String get authErrorPlayServices =>
      'Google Play services is missing or out of date.';

  @override
  String get authErrorTooManyRequests =>
      'Too many attempts. Wait a moment and try again.';

  @override
  String get authErrorOperationNotAllowed =>
      'That sign-in method is not enabled right now.';

  @override
  String get authErrorUserDisabled =>
      'This account has been disabled. Contact support.';

  @override
  String get authErrorRequiresRecentLogin =>
      'Sign in again to finish this step.';

  @override
  String get authOfflineNotice =>
      'No internet connection. Check your connection to continue.';

  @override
  String get authSessionEnded => 'Your session ended. Sign in again.';

  @override
  String get authNext => 'Next';

  @override
  String get photoLabel => 'Photo';

  @override
  String get photoChooseOptional => 'Choose a photo (optional)';

  @override
  String get skipAction => 'Skip';

  @override
  String get birthDateChoose => 'Choose your birth date';

  @override
  String get labelCountry => 'Country';

  @override
  String get cropImageTitle => 'Crop photo';

  @override
  String get photoTooLarge =>
      'The photo could not be compressed enough. Pick another one.';

  @override
  String get registerDiscardTitle => 'Leave registration?';

  @override
  String get registerDiscardBody =>
      'What you entered here is lost. You can resume later by signing in with the same email.';

  @override
  String get discardAction => 'Leave';

  @override
  String get emailChangeTitle => 'Change email address';

  @override
  String get emailVerificationNewEmail => 'New email';

  @override
  String get emailVerificationOpenMail => 'Open email';

  @override
  String emailVerificationResendIn(int seconds) {
    return 'Resend in ${seconds}s';
  }

  @override
  String get emailVerificationChangeEmail => 'Change email';

  @override
  String get emailVerificationChangeSent =>
      'We sent a verification link to the new address.';

  @override
  String get emailVerificationCheckNow => 'I\'ve verified';

  @override
  String get emailVerificationWaiting => 'Waiting for confirmation…';

  @override
  String get emailVerificationDone => 'Your address is verified';

  @override
  String get emailVerificationPending =>
      'Not verified yet — open the link in the email';

  @override
  String get emailVerificationOffline =>
      'Couldn\'t reach the network — check it and try again';

  @override
  String emailVerificationRetryIn(int seconds) {
    return 'Retry in $seconds';
  }

  @override
  String get sendAction => 'Send';

  @override
  String get syncStatusSynced => 'Synced';

  @override
  String get syncStatusSyncing => 'Syncing…';

  @override
  String get syncStatusOffline => 'Waiting for connection';

  @override
  String get syncStatusOff => 'Sync is off';

  @override
  String get linkEmailBody => 'Add a password so this email can sign in too.';

  @override
  String get emailChangeBody =>
      'We will send a verification link to the new address. Your current email stays active until you verify it.';

  @override
  String get deleteAccountProgressing => 'Deleting your account…';

  @override
  String get authLinkGoogleTitle => 'Link Google to your account';

  @override
  String authLinkGoogleBody(String email) {
    return 'That email already has a password. Enter it to link Google to the account.';
  }

  @override
  String get editDisplayNameTitle => 'Edit display name';

  @override
  String get editUsernameTitle => 'Edit username';

  @override
  String get displayNameUpdated => 'Display name updated';

  @override
  String get usernameUpdated => 'Username updated';

  @override
  String get okAction => 'OK';

  @override
  String get countdownDays => 'days';

  @override
  String get countdownHours => 'hours';

  @override
  String get countdownMinutes => 'min';

  @override
  String get countdownSeconds => 'sec';

  @override
  String nextChangeDate(String date) {
    return 'Available again on $date';
  }

  @override
  String authErrorDisplayNameCooldown(String date) {
    return 'You can change your display name from $date.';
  }

  @override
  String get syncStatusIdle => 'Waiting to sync';

  @override
  String get syncStatusError => 'Sync failed';

  @override
  String get syncStatusThrottled => 'Reduced sync';

  @override
  String get syncDiagnosticsTitle => 'Sync report';

  @override
  String get syncDiagnosticsSummary => 'Summary';

  @override
  String get syncDiagnosticsDay => 'Day';

  @override
  String get syncDiagnosticsState => 'State';

  @override
  String get syncDiagnosticsReads => 'Reads today';

  @override
  String get syncDiagnosticsWrites => 'Writes today';

  @override
  String get syncDiagnosticsCollections => 'Collections (start / today)';

  @override
  String get syncDiagnosticsCursors => 'Cursors';

  @override
  String get syncDiagnosticsOutbox => 'Outbox size';

  @override
  String get syncDiagnosticsListeners => 'Attached listeners';

  @override
  String get syncDiagnosticsLastFullRead => 'Last full read';

  @override
  String get syncDiagnosticsSafetyValve => 'Safety valve triggers';

  @override
  String get syncDiagnosticsNone => 'None';

  @override
  String get syncModeTitle => 'Sync mode';

  @override
  String get syncModeSubtitle =>
      'Choose how this device syncs with your account';

  @override
  String get syncModeOff => 'Sync off';

  @override
  String get syncModeOffHint =>
      'Stop uploads, downloads and listeners; local data stays untouched';

  @override
  String get syncModeInstant => 'Instant (default)';

  @override
  String get syncModeInstantHint =>
      'Your changes reach the cloud at once and other devices show up live';

  @override
  String get syncModeHourly => 'Every hour';

  @override
  String get syncModeSixHours => 'Every 6 hours';

  @override
  String get syncModeDaily => 'Every day';

  @override
  String get syncModeChanged => 'Sync mode changed';

  @override
  String get syncLastTimeTitle => 'Last successful sync';

  @override
  String get syncNever => 'Not yet';

  @override
  String get syncPendingTitle => 'Pending changes';

  @override
  String syncPendingCount(int count) {
    return '$count';
  }

  @override
  String get syncNowAction => 'Sync now';

  @override
  String get syncNowSuccess => 'Sync completed';

  @override
  String get syncNowFailed =>
      'Sync failed. Check your connection and try again.';

  @override
  String get syncModeScheduledHint =>
      'Changes stay local and upload/download on schedule';

  @override
  String get authErrorPermissionDenied =>
      'The data could not be saved because of account permissions. Update the app or check Firestore rules.';

  @override
  String get authErrorWrongPassword =>
      'The password is wrong. Check it and try again.';

  @override
  String get authErrorExpiredLink =>
      'This link has expired or was already used. Request a new one.';

  @override
  String get completionContinue => 'Continue';

  @override
  String get completionFinish => 'Finish';

  @override
  String get completionUsernameTitle => 'Choose a username';

  @override
  String get completionDisplayTitle => 'Display name';

  @override
  String get completionBirthTitle => 'Birth date';

  @override
  String get completionCountryTitle => 'Country';

  @override
  String get completionPhotoChange => 'Change photo';

  @override
  String get completionPhotoRemove => 'Remove photo';

  @override
  String get completionSignOutConfirmTitle => 'Sign out?';

  @override
  String get completionSignOutConfirmBody =>
      'If you sign out now your account stays incomplete. You will finish the profile when you sign in again.';

  @override
  String get unlinkAction => 'Unlink';

  @override
  String unlinkProviderTitle(String provider) {
    return 'Unlink $provider?';
  }

  @override
  String unlinkProviderBody(String provider) {
    return 'You will no longer be able to use $provider to sign in to this account.';
  }

  @override
  String get providerUnlinked => 'Provider unlinked';

  @override
  String get backToTopTooltip => 'Back to top';

  @override
  String get settingsGroupWatch => 'Watching';

  @override
  String get settingsGroupApp => 'App';

  @override
  String get settingsGroupOther => 'More';

  @override
  String get settingsSectionPrivacy => 'Privacy & security';

  @override
  String get settingsSectionHelp => 'Help';

  @override
  String get settingsHelpGuide => 'How to use the app';

  @override
  String get settingsHelpFaq => 'Frequently asked questions';

  @override
  String get settingsHelpGuideHint => 'How to watch, download and save titles';

  @override
  String get settingsReset => 'Reset settings';

  @override
  String get settingsResetTitle => 'Reset settings?';

  @override
  String get settingsResetBody =>
      'Appearance, language, player, download and notification options return to their defaults. Your library, downloads and account stay as they are.';

  @override
  String get settingsResetDone => 'Settings were reset';

  @override
  String get helpContactTitle => 'Contact us';

  @override
  String helpContactBody(Object email) {
    return 'Did not find an answer? Write to us at $email.';
  }

  @override
  String get offlineStrip => 'No internet connection — showing saved content.';

  @override
  String get newBadge => 'New';

  @override
  String get playerLoading => 'Preparing the episode…';

  @override
  String get playbackErrorOffline => 'No internet connection';

  @override
  String get playbackErrorNoLinks => 'No links are available for this episode';

  @override
  String get playbackErrorGeo => 'This episode is not available in your region';

  @override
  String get playbackErrorExpired => 'The link expired. Try again.';

  @override
  String get playbackErrorDecode => 'The video could not be decoded';

  @override
  String get playbackErrorServer => 'Could not connect to the server';

  @override
  String get serverSwitchFailed =>
      'Could not play that server. Back on the previous one.';

  @override
  String get serversEmpty => 'No ready servers right now';

  @override
  String serverSwitched(Object server) {
    return 'Switched to $server';
  }

  @override
  String get playbackStalled => 'Playback stopped';

  @override
  String get playbackManualHint =>
      'Pick another server or quality from the player settings, then tap Retry.';

  @override
  String get moreTooltip => 'More';

  @override
  String get episodesTooltip => 'Episodes';

  @override
  String get rotationLockOn => 'Rotation locked';

  @override
  String get rotationLockOff => 'Rotation unlocked';

  @override
  String get screenshotTooltip => 'Screenshot';

  @override
  String get screenshotSaved => 'Screenshot saved to the Anilord album';

  @override
  String get screenshotFailed => 'Could not save the screenshot';

  @override
  String get settingsSectionServer => 'Server';

  @override
  String get settingsSectionAudio => 'Audio';

  @override
  String get settingsSectionPicture => 'Picture';

  @override
  String get settingsSectionOptions => 'Options';

  @override
  String get fallbackQuality => 'Fallback quality';

  @override
  String get audioTracks => 'Audio tracks';

  @override
  String get audioTrackDefault => 'Default track';

  @override
  String get loudnessNormalize => 'Loudness normalization';

  @override
  String get dialogueBoost => 'Dialogue boost';

  @override
  String get aspectFit => 'Fit';

  @override
  String get aspect169 => '16:9';

  @override
  String get aspect43 => '4:3';

  @override
  String get nightFilter => 'Warm filter';

  @override
  String get skipOutro => 'Skip outro';

  @override
  String get lastEpisode => 'Last episode';

  @override
  String nextCardStartsIn(int seconds) {
    return 'In ${seconds}s';
  }

  @override
  String get episodesPanelTitle => 'Episodes';

  @override
  String get jumpToEpisodeHint => 'Episode number';

  @override
  String seasonLabel(int number) {
    return 'Season $number';
  }

  @override
  String get allSeasons => 'All seasons';

  @override
  String get watchedStatus => 'Watched';

  @override
  String get watchingStatus => 'Watching';

  @override
  String get downloadedStatus => 'Downloaded';

  @override
  String get currentStatus => 'Current';

  @override
  String get playerNoSubtitles => 'No subtitles available';

  @override
  String get gestureDoubleTap => 'Double-tap to seek';

  @override
  String get gestureVertical => 'Volume and brightness drag';

  @override
  String get gestureBoost => 'Long-press speed boost';

  @override
  String get gesturePinch => 'Pinch to zoom';

  @override
  String get backgroundAudio => 'Continue audio in background';

  @override
  String playerEndsAt(String time) {
    return 'Ends $time';
  }

  @override
  String get pause => 'Pause';

  @override
  String get voiceSearch => 'Voice search';

  @override
  String get voicePermissionDenied =>
      'Microphone permission denied. Open settings to enable it.';

  @override
  String get voiceOpenSettings => 'Open settings';

  @override
  String get voiceNoSpeechService =>
      'Speech recognition is not available on this device.';

  @override
  String get voiceNoInternet =>
      'Speech recognition needs an internet connection.';

  @override
  String get voiceRecognitionError => 'Speech recognition failed. Try again.';

  @override
  String get voiceBusy => 'The recognition engine is busy. Try later.';

  @override
  String get voiceNoSpeechDetected => 'I did not hear anything. Try again.';

  @override
  String get voiceInitializing => 'Getting ready…';

  @override
  String get voiceListeningNow => 'Speak now';

  @override
  String get voiceProcessing => 'Processing…';

  @override
  String get voiceListeningIndicator => 'Listening…';

  @override
  String get voiceRetry => 'Try again';

  @override
  String get voiceContinue => 'Continue';

  @override
  String get voiceClose => 'Close';

  @override
  String get voiceStop => 'Finish';

  @override
  String get voiceCancel => 'Cancel voice search';

  @override
  String get voicePermissionRationale =>
      'Voice search needs the microphone to turn your speech into text. Nothing is recorded after the search ends.';

  @override
  String get voicePermanentlyDenied =>
      'Microphone access is blocked. Enable it in the app settings, then try again.';

  @override
  String get voiceNoLocales =>
      'No speech language is installed on this device.';

  @override
  String get voiceLanguageTitle => 'Voice search language';

  @override
  String get voiceLanguageApp => 'App language';

  @override
  String get voiceLanguageMore => 'More languages';

  @override
  String get voiceLanguageSearch => 'Search for a language';

  @override
  String get voiceLanguageEmpty => 'No matching language.';

  @override
  String get serverQualityGood => 'Good';

  @override
  String get serverQualityMedium => 'Fair';

  @override
  String get serverQualityWeak => 'Weak';

  @override
  String get serverQualityUnavailable => 'Unavailable';

  @override
  String get serverQualityUnmeasured => 'Unmeasured';

  @override
  String get reportProblemTypePlayback => 'Episode not working';

  @override
  String get reportProblemTypeQuality => 'Bad quality';

  @override
  String get reportProblemTypeSubtitles => 'Wrong subtitles';

  @override
  String get reportProblemTypeAudioSync => 'Audio out of sync';

  @override
  String get reportProblemTypeWrongInfo => 'Wrong information';

  @override
  String get reportProblemTypeOther => 'Other';

  @override
  String get reportProblemFailed =>
      'Could not send the report. Check your connection and try again.';

  @override
  String get authErrorTransient => 'The server is busy. Try again.';

  @override
  String get profileUnknownTitle => 'Checking your account…';

  @override
  String get profileUnknownBody =>
      'Could not read your profile now. We will retry automatically.';

  @override
  String get deletionResumeTitle => 'Finish deleting your account';

  @override
  String get deletionResumeBody =>
      'Your account deletion started but did not finish. Sign in again to complete it.';

  @override
  String toastLibraryAddedTo(String section) {
    return 'Added to $section';
  }

  @override
  String get toastLibraryRemoved => 'Removed from library';

  @override
  String toastLibraryMoved(String section) {
    return 'Moved to $section';
  }

  @override
  String get toastLibrarySaveFailed => 'Couldn\'t save to library';

  @override
  String get toastContinueRemoved => 'Removed from continue watching';

  @override
  String get toastTitleCopied => 'Name copied';

  @override
  String get toastReportCopied => 'Report copied';

  @override
  String get toastActionFailed => 'Couldn\'t complete';

  @override
  String get toastGameAlreadyClaimed => 'Reward already claimed';

  @override
  String get toastGameDailyLimit => 'Daily limit reached';

  @override
  String get toastGameTaskIncomplete => 'Task not complete';

  @override
  String get toastGameNotEnoughCoins => 'Not enough coins';

  @override
  String get toastGameUnavailable => 'Shop temporarily unavailable';

  @override
  String get toastGameVerifyEmail => 'Verify your email first';

  @override
  String get toastReportSent => 'Report sent';

  @override
  String get toastReportFailed => 'Couldn\'t send report';

  @override
  String get toastReportLimit => 'Daily limit reached (3 reports)';

  @override
  String get toastReportSignIn => 'Sign in first';

  @override
  String get toastDownloadStarted => 'Download started';

  @override
  String get toastDownloadDeleted => 'Download deleted';

  @override
  String get toastDownloadStartFailed => 'Couldn\'t start download';

  @override
  String get toastDownloadsPaused => 'Downloads paused';

  @override
  String get toastSettingsReset => 'Settings reset';

  @override
  String toastCacheCleared(String size) {
    return 'Freed $size';
  }

  @override
  String get toastUpdateCheckFailed => 'Couldn\'t check updates';

  @override
  String get toastNotificationsBlocked => 'Notifications are blocked';

  @override
  String get toastAdultLocked => 'Not available under 18';

  @override
  String get toastDiagnosticsCleared => 'Log cleared';

  @override
  String get toastDiagnosticsEmpty => 'No log yet';

  @override
  String get toastDiagnosticsExportFailed => 'Couldn\'t export log';

  @override
  String get toastSourceHealthEmpty => 'Run the check first';

  @override
  String get toastNotificationRemoved => 'Notification removed';

  @override
  String get toastProfileUpdated => 'Profile updated';

  @override
  String get toastNameUpdated => 'Name updated';

  @override
  String get toastUsernameUpdated => 'Username updated';

  @override
  String get toastPasswordUpdated => 'Password updated';

  @override
  String get toastProviderLinked => 'Account linked';

  @override
  String get toastProviderUnlinked => 'Account unlinked';

  @override
  String get toastPhotoRemoved => 'Photo removed';

  @override
  String get toastPhotoTooLarge => 'Image too large';

  @override
  String get toastAvatarPickFailed => 'Couldn\'t pick image';

  @override
  String get toastAccountDeleted => 'Account deleted';

  @override
  String get toastBirthDateLocked => 'Birth date is locked';

  @override
  String get toastCountryLocked => 'Country is locked';

  @override
  String get toastSyncModeUpdated => 'Sync mode updated';

  @override
  String get toastSyncFailed => 'Sync failed';

  @override
  String get toastSignOutPending => 'Some changes could not be sent';

  @override
  String get toastSignedIn => 'Signed in';

  @override
  String get toastSignInCancelled => 'Sign-in cancelled';

  @override
  String get toastSessionEnded => 'Session expired';

  @override
  String get toastEmailVerificationSent => 'Verification link sent';

  @override
  String get toastEmailVerified => 'Email verified';

  @override
  String get toastAuthWrongCredentials => 'Wrong email or password';

  @override
  String get toastAuthEmailInUse => 'That email cannot be used';

  @override
  String get toastAuthUsernameTaken => 'Username taken';

  @override
  String get toastAuthWeakPassword => 'Password too weak';

  @override
  String get toastAuthUserNotFound => 'Wrong email or password';

  @override
  String get toastAuthAgeRestricted => 'Age not eligible';

  @override
  String get toastAuthSignInFailed => 'Sign-in failed';

  @override
  String get toastAuthEmailNotVerified => 'Verify your email first';

  @override
  String get toastAuthMethodUnavailable => 'Method unavailable';

  @override
  String get toastAuthAccountDisabled => 'Account disabled';

  @override
  String get toastAuthSignInAgain => 'Sign in again';

  @override
  String get toastAuthEmailFirst => 'Sign in with email first';

  @override
  String toastAuthCooldown(String date) {
    return 'Available from $date';
  }

  @override
  String get toastAuthPlayServices => 'Update Google Play services';

  @override
  String get toastFieldInvalidEmail => 'Invalid email';

  @override
  String get toastFieldPasswordMismatch => 'Passwords don\'t match';

  @override
  String get toastFieldDisplayName => 'Enter a display name';

  @override
  String get toastFieldUsername => 'Invalid username';

  @override
  String get toastFieldBirthDate => 'Choose a birth date';

  @override
  String get toastFieldCountry => 'Choose a country';

  @override
  String get toastScreenshotSaved => 'Screenshot saved';

  @override
  String get toastScreenshotFailed => 'Couldn\'t save screenshot';

  @override
  String get toastNoResults => 'No results';

  @override
  String get toastErrorOffline => 'No connection';

  @override
  String get toastErrorTimeout => 'Timed out';

  @override
  String get toastErrorSourceDown => 'Content unavailable';

  @override
  String get toastErrorPermission => 'Permission denied';

  @override
  String get toastErrorQuota => 'Daily limit reached';

  @override
  String get toastErrorNotFound => 'Not found';

  @override
  String get toastErrorBusy => 'Service busy';

  @override
  String get toastErrorUnknown => 'Something went wrong';

  @override
  String get toastUpToDate => 'Up to date';

  @override
  String get toastChangelogEmpty => 'No notes yet';

  @override
  String get downloadNoLinks => 'No playable link for this episode';

  @override
  String get downloadOffline => 'No internet connection';

  @override
  String get downloadPermissionNeeded =>
      'Download could not start; check notification and battery permissions';

  @override
  String get downloadSourceUnavailable => 'Source is unavailable now';

  @override
  String get downloadExists => 'This episode is already downloading';

  @override
  String get downloadEpisodeNotFound => 'Episode not found in this title';

  @override
  String get downloadQualityUnavailable => 'Chosen quality is unavailable';

  @override
  String get downloadWifiOnly => 'Downloads use Wi-Fi only';

  @override
  String get downloadSourceDisabled => 'This source is disabled or removed';

  @override
  String get downloadAdultHidden =>
      'This content is hidden by content settings';

  @override
  String get downloadUnknown => 'Download failed';

  @override
  String toastDownloadActionFailed(String message) {
    return '$message';
  }

  @override
  String get continueOnMobileAction => 'Continue on mobile data';

  @override
  String get toastDownloadPreparing => 'Preparing';

  @override
  String didYouMean(String query) {
    return 'Did you mean: $query?';
  }

  @override
  String get downloadFastest => 'Fastest';

  @override
  String get downloadRestartedChanged =>
      'The file changed on the server, so the download restarted';

  @override
  String get settingsSmartDownload => 'Smart download';

  @override
  String get settingsSmartDownloadFooter =>
      'Downloads new episodes of titles in My Library only';

  @override
  String get guestViewOnly => 'Watching is available as a guest.';

  @override
  String get settingsWhatsNew => 'What\'s new';

  @override
  String get updateSectionTitle => 'Updates';

  @override
  String get updateRemindersToggle => 'Update reminders';

  @override
  String updateAvailableVersion(String version) {
    return 'Version $version is available';
  }

  @override
  String get updateAutoUpdate => 'Automatic update';

  @override
  String get updateAutoUpdateWifiOnly => 'Download on Wi-Fi only';

  @override
  String get updateNotesNew => 'New';

  @override
  String get updateNotesFixes => 'Fixes';

  @override
  String get updateResumeAction => 'Resume';

  @override
  String get updateRetryAction => 'Retry';

  @override
  String get updateVerifying => 'Verifying the download...';

  @override
  String get updateReadyNotificationTitle => 'Update ready to install';

  @override
  String updateDownloadReadyBody(String version) {
    return 'Anilord $version is downloaded and ready to install.';
  }

  @override
  String get updatePermissionNeeded =>
      'Allow installing apps to finish the update.';

  @override
  String get updateInstallFailed =>
      'The update file could not be verified. Tap retry to download it again.';

  @override
  String get updateChecking => 'Checking for updates...';

  @override
  String get whatsNewTitle => 'What\'s new';

  @override
  String get whatsNewTryNow => 'Try it now';

  @override
  String get whatsNewReleaseLog => 'Release history';

  @override
  String get whatsNewInstalled => 'Installed';

  @override
  String get whatsNewNotifyTitle => 'Smarter notifications';

  @override
  String get whatsNewNotifyDesc =>
      'Separate channels for new episodes, My Library, updates and downloads. My Library cards come with a big cover and higher priority.';

  @override
  String get whatsNewUpdateTitle => 'Updates inside the app';

  @override
  String get whatsNewUpdateDesc =>
      'The update card shows what is new and what was fixed, downloads in the background, verifies the file and installs it with your approval.';

  @override
  String get whatsNewDownloadTitle => 'More reliable downloads';

  @override
  String get whatsNewDownloadDesc =>
      'Downloads resume after a pause, show progress in the notification shade and stop cleanly when cancelled.';

  @override
  String get whatsNewWhatsNewTitle => 'What\'s new and release history';

  @override
  String get whatsNewWhatsNewDesc =>
      'Swipe through the highlights of each release, try each feature from its card, and read the full history offline.';

  @override
  String get whatsNewDismiss => 'Start using the app';

  @override
  String get remindMe => 'Remind me';

  @override
  String get reminderSet => 'Reminder set';

  @override
  String get movieSectionTitle => 'Movie';

  @override
  String get infoMovieDuration => 'Movie duration';

  @override
  String durationHours(int hours, int minutes) {
    return '$hours h $minutes m';
  }

  @override
  String get downloadDownloaded => 'Downloaded';

  @override
  String get downloadWatched => 'Watched';

  @override
  String durationHoursOnly(int hours) {
    return '$hours h';
  }

  @override
  String get securitySection => 'Security';

  @override
  String get linkedAccountsSection => 'Linked accounts';

  @override
  String get consentAgreePrefix => 'I agree to';

  @override
  String get consentTermsLink => 'Terms of Service';

  @override
  String get consentAnd => 'and';

  @override
  String get consentPrivacyLink => 'Privacy Policy';

  @override
  String get consentRequiredMessage =>
      'You must accept the Terms and Privacy Policy to continue.';

  @override
  String get consentDialogTitle => 'Terms and Privacy';

  @override
  String get consentDialogBody =>
      'Review the Terms of Service and Privacy Policy to continue.';

  @override
  String get consentAction => 'Agree';

  @override
  String get consentSaveFailed =>
      'Could not save. Check your connection and try again.';

  @override
  String get syncCategoriesTitle => 'What syncs';

  @override
  String get syncToggleLibrary => 'Library';

  @override
  String get syncToggleProgress => 'Progress and watched episodes';

  @override
  String get syncToggleStats => 'Statistics';

  @override
  String get syncToggleSettings => 'Settings';

  @override
  String get syncToggleSearch => 'Search history';

  @override
  String get devicesTitle => 'My devices';

  @override
  String get deviceThisDevice => 'This device';

  @override
  String get devicePlatformAndroid => 'Android';

  @override
  String get devicePlatformIos => 'iOS';

  @override
  String get devicePlatformOther => 'Device';

  @override
  String get deviceRenameTitle => 'Rename device';

  @override
  String get deviceNameLabel => 'Device name';

  @override
  String get deviceRenameEmpty => 'Enter a name.';

  @override
  String get deviceOptionsDetails => 'Details';

  @override
  String get deviceDetailsTitle => 'Device details';

  @override
  String get deviceLabelName => 'Name';

  @override
  String get deviceLabelPlatform => 'System';

  @override
  String get deviceLabelVersion => 'App version';

  @override
  String get deviceLabelLastActive => 'Last active';

  @override
  String get deviceLabelStatus => 'Status';

  @override
  String get deviceStatusActive => 'Active';

  @override
  String get deviceStatusSignedOut => 'Signed out';

  @override
  String get deviceSignOutTitle => 'Sign out this device?';

  @override
  String get deviceSignOutThisBody =>
      'You will be signed out now and the account data on this device will be cleared.';

  @override
  String get deviceSignOutOtherBody =>
      'The device will sign out the next time it connects to the internet.';

  @override
  String get deviceSignOutOthers => 'Sign out all other devices';

  @override
  String get deviceSignOutOthersTitle => 'Sign out other devices?';

  @override
  String get deviceSignOutOthersBody =>
      'You will be asked to verify your identity. Devices on older versions may not respond.';

  @override
  String get devicesEmpty => 'No other devices.';

  @override
  String get devicesLoadFailed => 'Could not load devices.';

  @override
  String get toastDeviceRenamed => 'Device renamed';

  @override
  String get toastDeviceSignedOut => 'Device signed out';

  @override
  String get toastDeviceSignOutRequested => 'Sign-out request sent';

  @override
  String get dataManagementSection => 'Data management';

  @override
  String get wipeDataTitle => 'Clear viewing data';

  @override
  String get wipeProgressLabel => 'History and progress';

  @override
  String get wipeLibraryLabel => 'Library';

  @override
  String get wipeStatsLabel => 'Statistics';

  @override
  String get wipeConfirmTitle => 'Clear the selected data?';

  @override
  String get wipeConfirmAction => 'Clear';

  @override
  String get wipeListSeparator => ', ';

  @override
  String get toastWipeDone => 'Data cleared';

  @override
  String wipeConfirmBody(String what) {
    return 'This will be deleted from your account and all your devices: $what. This cannot be undone.';
  }

  @override
  String get publicAccountSection => 'Public account';

  @override
  String get publicVisibleLabel => 'Visible to everyone';

  @override
  String get publicCoverLabel => 'Cover image';

  @override
  String get publicCoverAdd => 'Add cover';

  @override
  String get publicCoverChange => 'Change cover';

  @override
  String get publicCoverRemove => 'Remove cover';

  @override
  String get publicCoverTooLarge => 'Could not compress the cover';

  @override
  String get publicBioLabel => 'Bio';

  @override
  String get publicBioTitle => 'Edit bio';

  @override
  String get publicLibraryLabel => 'Show my library';

  @override
  String get publicLibrarySectionsLabel => 'Shown sections';

  @override
  String get publicLibraryAll => 'All';

  @override
  String get publicPreviewAction => 'Preview my public page';

  @override
  String get publicPageTitle => 'Public profile';

  @override
  String get publicPageClosed => 'This public page is not available.';

  @override
  String get publicSignInRequired => 'Sign in to view public profiles.';

  @override
  String publicJoinedSince(String date) {
    return 'Member since $date';
  }

  @override
  String get publicStatRank => 'Rank';

  @override
  String get publicStatEpisodes => 'Episodes';

  @override
  String get publicStatHours => 'Hours';

  @override
  String get publicTopGenres => 'Top genres';

  @override
  String get publicBadgesTitle => 'Badges';

  @override
  String get publicWeeklyChampion => 'Weekly champion';

  @override
  String get publicFavoritesTitle => 'Favorites';

  @override
  String get publicFavoritesEmpty => 'No titles to show yet.';

  @override
  String get publicLeaderboardTitle => 'Leaderboard';

  @override
  String get leaderboardHoursTab => 'Watch hours';

  @override
  String get leaderboardEpisodesTab => 'Episodes';

  @override
  String get leaderboardWeekly => 'Weekly';

  @override
  String get leaderboardAllTime => 'All time';

  @override
  String leaderboardResetsIn(String time) {
    return 'Resets in $time';
  }

  @override
  String get leaderboardFewerThanTen => 'Fewer than 10 users are ranked.';

  @override
  String get leaderboardEmpty => 'No rankings yet.';

  @override
  String get leaderboardOffline => 'No internet connection.';

  @override
  String get leaderboardSignInRequired => 'Sign in to see the leaderboard.';

  @override
  String leaderboardRank(int rank) {
    return 'Rank $rank';
  }

  @override
  String get adminsPageTitle => 'Admins';

  @override
  String get adminsPageEmpty => 'No admins yet';

  @override
  String get adminsPageFallbackName => 'Admin';

  @override
  String get adminPanelTitle => 'Admin panel';

  @override
  String get adminBadgeTooltip => 'Admin panel';

  @override
  String get adminOnlyMessage => 'This page is for admins only.';

  @override
  String get myReportsTitle => 'My reports';

  @override
  String get myReportsEmpty => 'No reports yet';

  @override
  String get myReportsSignInRequired => 'Sign in to follow your reports.';

  @override
  String reportTarget(String username) {
    return 'To @$username';
  }

  @override
  String get reportTypeLabel => 'Type';

  @override
  String get reportTypeAccount => 'My account';

  @override
  String get reportTypeSync => 'Sync';

  @override
  String get reportTypeUnethical =>
      'Unethical content or behaviour from another user';

  @override
  String get reportTypeOther => 'Other';

  @override
  String get reportTextLabel => 'Describe the problem';

  @override
  String get reportTextHint => 'Describe the problem in detail…';

  @override
  String get reportReportedUserLabel => 'Reported user';

  @override
  String get reportUsernameHint => '@username';

  @override
  String get reportUsernameChecking => 'Checking…';

  @override
  String get reportUsernameFound => 'User found';

  @override
  String get reportUsernameNotFound => 'No user with this username';

  @override
  String get reportAppVersionLabel => 'App version';

  @override
  String get reportStartedSinceLabel => 'Started since';

  @override
  String get reportStartedFirstUse => 'First use';

  @override
  String get reportStartedShort => 'Short time';

  @override
  String get reportStartedOther => 'Other';

  @override
  String get reportStartedDetailsLabel => 'Write the duration';

  @override
  String get reportStartedDetailsHint => 'Example: three days';

  @override
  String get reportReplyLabel => 'Admin reply';

  @override
  String get reportStatusNew => 'New';

  @override
  String get reportStatusReviewing => 'Under review';

  @override
  String get reportStatusResolved => 'Resolved';

  @override
  String get reportReplyNotificationTitle => 'Reply to your report';

  @override
  String get reportReplyNotificationBody => 'An admin replied to your report.';

  @override
  String get adminTabOverview => 'Overview';

  @override
  String get adminTabReports => 'Reports';

  @override
  String get adminTabUsers => 'Users';

  @override
  String get adminTabAudit => 'Audit log';

  @override
  String get adminOverviewUsers => 'Users';

  @override
  String get adminOverviewNewUsers => 'New this week';

  @override
  String get adminOverviewOpenReports => 'Open reports';

  @override
  String get adminNoReports => 'No reports';

  @override
  String get adminReplyAction => 'Reply';

  @override
  String get adminReplyTitle => 'Reply to reporter';

  @override
  String get adminReplyHint => 'Write a reply…';

  @override
  String get adminReplySend => 'Send reply';

  @override
  String get adminReportReporter => 'Reporter';

  @override
  String get adminUserSearchHint => 'Search by @username';

  @override
  String get adminUserSearchEmpty => 'Type a username to search.';

  @override
  String get adminUserNoResults => 'No users found';

  @override
  String get adminUserAdminCannotModerate => 'Admins cannot be moderated';

  @override
  String get adminActionHide => 'Hide from leaderboard';

  @override
  String get adminActionShow => 'Show in leaderboard';

  @override
  String get adminActionClearAvatar => 'Delete public photo';

  @override
  String get adminActionClearCover => 'Delete cover';

  @override
  String get adminActionClearBio => 'Delete bio';

  @override
  String get adminActionBan => 'Ban';

  @override
  String get adminActionUnban => 'Unban';

  @override
  String get adminActionBanTitle => 'Ban user';

  @override
  String get adminActionBanReason => 'Reason';

  @override
  String get adminActionBanReasonHint => 'Write the ban reason…';

  @override
  String get adminActionBanDuration => 'Duration';

  @override
  String get adminBan1Day => '1 day';

  @override
  String get adminBan7Days => '7 days';

  @override
  String get adminBan30Days => '30 days';

  @override
  String get adminBanPermanent => 'Permanent';

  @override
  String get adminUserBanned => 'Banned';

  @override
  String get adminUserHidden => 'Hidden from leaderboard';

  @override
  String get adminUserAvatarCleared => 'Public photo removed';

  @override
  String get adminUserBioCleared => 'Bio removed';

  @override
  String get adminUserCoverCleared => 'Cover removed';

  @override
  String get adminAuditEmpty => 'No actions yet';

  @override
  String get adminAuditHide => 'Hid from leaderboard';

  @override
  String get adminAuditUnhide => 'Showed in leaderboard';

  @override
  String get adminAuditClearAvatar => 'Removed public photo';

  @override
  String get adminAuditClearBio => 'Removed bio';

  @override
  String get adminAuditClearCover => 'Removed cover';

  @override
  String get adminAuditBan => 'Banned a user';

  @override
  String get adminAuditUnban => 'Unbanned a user';

  @override
  String get adminAuditReportStatus => 'Changed a report status';

  @override
  String get adminAuditReportReply => 'Replied to a report';

  @override
  String get bannedTitle => 'Your account is banned';

  @override
  String get bannedReason => 'Reason';

  @override
  String get bannedDuration => 'Duration';

  @override
  String get bannedPermanent => 'Permanent';

  @override
  String bannedUntil(String date) {
    return 'Until $date';
  }

  @override
  String get bannedSignOut => 'Sign out';

  @override
  String get postsTitle => 'Announcements';

  @override
  String get postsEmpty => 'No posts yet';

  @override
  String get postShowMore => 'Show more';

  @override
  String get postPinned => 'Pinned';

  @override
  String get postPollEnded => 'Poll ended';

  @override
  String get postPollHint => 'Choose one answer';

  @override
  String postPollVotes(int count) {
    return '$count votes';
  }

  @override
  String get postLike => 'Like';

  @override
  String get postComments => 'Comments';

  @override
  String get postCommentsEmpty => 'No comments';

  @override
  String get postCommentHint => 'Write a comment…';

  @override
  String get postCommentSend => 'Send';

  @override
  String get postCommentBlocked => 'Commenting is blocked for your account.';

  @override
  String get postDeleteTitle => 'Delete post';

  @override
  String get postDeleteBody => 'Delete this post permanently?';

  @override
  String get commentDeleteTitle => 'Delete comment';

  @override
  String get commentDeleteBody => 'Delete this comment?';

  @override
  String get deleteAction => 'Delete';

  @override
  String get loadingLabel => 'Loading…';

  @override
  String get adminTabPosts => 'Posts';

  @override
  String get adminPostsCreate => 'New post';

  @override
  String get adminPostsEdit => 'Edit post';

  @override
  String get adminPostsEmpty => 'No posts';

  @override
  String get adminPostTypeLabel => 'Post type';

  @override
  String get adminPostTypeText => 'Text';

  @override
  String get adminPostTypeImage => 'Image';

  @override
  String get adminPostTypePoll => 'Poll';

  @override
  String get adminPostTextLabel => 'Text';

  @override
  String get adminPostTextHint => 'Write the post content…';

  @override
  String get adminPostImageAdd => 'Choose image';

  @override
  String get adminPostImageChange => 'Change image';

  @override
  String get adminPostImageRemove => 'Remove image';

  @override
  String get adminPostImageHint => 'Optional text with the image';

  @override
  String get adminPostPollOptionsLabel => 'Poll options';

  @override
  String adminPostPollOptionHint(String n) {
    return 'Option $n';
  }

  @override
  String get adminPostAddOption => 'Add option';

  @override
  String get adminPostPollDuration => 'Poll duration';

  @override
  String get adminPostPollNoEnd => 'No end';

  @override
  String get adminPostPoll1Day => '1 day';

  @override
  String get adminPostPoll3Days => '3 days';

  @override
  String get adminPostPoll7Days => '7 days';

  @override
  String get adminPostNotifyUsers => 'Notify users';

  @override
  String get adminPostNotifyHint =>
      'Sends a notification on publish through the periodic check.';

  @override
  String get adminPostPreview => 'Preview';

  @override
  String get adminPostHidePreview => 'Hide preview';

  @override
  String get adminPostPublish => 'Publish';

  @override
  String get adminPostSave => 'Save changes';

  @override
  String get adminPostPinned => 'Pinned';

  @override
  String get adminPostPin => 'Pin';

  @override
  String get adminPostUnpin => 'Unpin';

  @override
  String get adminPostDelete => 'Delete';

  @override
  String get adminPostPollResults => 'Poll results';

  @override
  String get adminPostCommentsManage => 'Manage comments';

  @override
  String get adminPostOtherAdmin => 'Post by another admin';

  @override
  String get adminNotifyPill => 'Notify';

  @override
  String get adminUserCommentsBlocked => 'Commenting blocked';

  @override
  String get adminActionBlockComments => 'Block comments';

  @override
  String get adminActionUnblockComments => 'Unblock comments';

  @override
  String get adminAuditCreatePost => 'Created a post';

  @override
  String get adminAuditUpdatePost => 'Updated a post';

  @override
  String get adminAuditDeletePost => 'Deleted a post';

  @override
  String get adminAuditPinPost => 'Pinned a post';

  @override
  String get adminAuditUnpinPost => 'Unpinned a post';

  @override
  String get adminAuditDeleteComment => 'Deleted a comment';

  @override
  String get adminAuditBlockComments => 'Blocked a user from commenting';

  @override
  String get adminAuditUnblockComments => 'Unblocked commenting';

  @override
  String get adminAuditSetMinVersion => 'Changed the minimum allowed version';

  @override
  String get adminMinVersionTitle => 'Forced update';

  @override
  String get adminMinVersionCurrent => 'Minimum allowed version';

  @override
  String get adminMinVersionNone => 'No minimum';

  @override
  String get adminMinVersionChoose => 'Choose version';

  @override
  String get adminMinVersionChooseTitle => 'Minimum allowed version';

  @override
  String get adminMinVersionLatestHint =>
      'You cannot choose a version newer than the latest published release.';

  @override
  String get adminMinVersionConfirmTitle => 'Confirm minimum version';

  @override
  String adminMinVersionConfirmBody(String version) {
    return 'All users on a version older than $version will be asked to update immediately.';
  }

  @override
  String get adminMinVersionConfirmBodyNone =>
      'The forced update floor will be removed.';

  @override
  String postNotificationTitle(String author) {
    return 'New post from $author';
  }

  @override
  String get postNotificationBody => 'Open announcements to read the post.';

  @override
  String get toastActionDone => 'Done';

  @override
  String get toastPostCommentBlocked =>
      'Commenting is blocked for your account';

  @override
  String get toastPostCommentTooFast =>
      'Wait 30 seconds before commenting again';

  @override
  String get toastPostTextRequired => 'Write the post text';

  @override
  String get toastPostImageRequired => 'Choose an image for the post';

  @override
  String get toastPostPollInvalid => 'Add 2 to 4 non-empty options';

  @override
  String get closeAction => 'Close';

  @override
  String get badgeFeatured => 'Featured';

  @override
  String get badgeFeaturedDesc =>
      'Granted by an admin to outstanding community members.';

  @override
  String get badgeSupporter => 'Supporter';

  @override
  String get badgeSupporterDesc =>
      'Granted by an admin to supporters of the app.';

  @override
  String get badgeAdminName => 'Admin';

  @override
  String get badgeAdminDesc => 'A verified admin account.';

  @override
  String get badgeWeeklyName => 'Weekly champion';

  @override
  String get badgeWeeklyDesc => 'The most watch time in one week.';

  @override
  String get badgesManageTitle => 'Manage badges';

  @override
  String get badgeGrant => 'Grant';

  @override
  String get badgeRevoke => 'Revoke';

  @override
  String get toastBadgeGranted => 'Badge granted';

  @override
  String get toastBadgeRevoked => 'Badge revoked';

  @override
  String get adminAuditGrantBadge => 'Granted a badge';

  @override
  String get adminAuditRevokeBadge => 'Revoked a badge';

  @override
  String get reportReasonLabel => 'Reason';

  @override
  String get reportReasonPhoto => 'Offensive photo';

  @override
  String get reportReasonCover => 'Offensive cover';

  @override
  String get reportReasonBio => 'Offensive bio';

  @override
  String get reportReasonName => 'Offensive name';

  @override
  String get reportReasonOther => 'Other';

  @override
  String get reportAdminLabel => 'Send report to';

  @override
  String get reportUserAction => 'Report';

  @override
  String reportUserTitle(String username) {
    return 'Report $username';
  }

  @override
  String get leaderboardSearchHint => 'Search @username';

  @override
  String get leaderboardSearchRecent => 'Recent searches';

  @override
  String get leaderboardSearchClear => 'Clear';

  @override
  String get leaderboardSearchNoResults => 'No results';

  @override
  String get leaderboardUpdated => 'Updated';

  @override
  String get leaderboardCachedNotice =>
      'Could not refresh; showing the saved copy';

  @override
  String get leaderboardOpenStats => 'My statistics';

  @override
  String publicCompatibility(String percent) {
    return 'Compatibility $percent%';
  }

  @override
  String get publicCompatibilityTitle => 'Compatibility';

  @override
  String get publicSharedWorks => 'Shared works';

  @override
  String get publicSharedWorksEmpty => 'No shared works';

  @override
  String get adminTabReplies => 'Canned replies';

  @override
  String get adminOverviewNewToday => 'New today';

  @override
  String get adminOverviewActive => 'Active this week';

  @override
  String get adminOverviewBanned => 'Banned';

  @override
  String get adminOverviewHidden => 'Hidden';

  @override
  String get adminOverviewReportsByStatus => 'Reports by status';

  @override
  String get adminOverviewReportsByType => 'Reports by type';

  @override
  String get adminOverviewNewUsersChart => 'New users';

  @override
  String get adminOverviewQuickActions => 'Quick actions';

  @override
  String get adminReportsAll => 'All';

  @override
  String get adminReportsFilterType => 'Filter by type';

  @override
  String get adminReportsSearchHint => 'Search reports';

  @override
  String get adminReportDetailsTitle => 'Report details';

  @override
  String get adminReportFrom => 'Reporter';

  @override
  String get adminReportAbout => 'Reported user';

  @override
  String get adminReportAppVersion => 'App version';

  @override
  String get adminReportAge => 'Age';

  @override
  String get adminReportDate => 'Date';

  @override
  String get adminReportReason => 'Reason';

  @override
  String get adminReportHistory => 'Status history';

  @override
  String get adminReportText => 'Report text';

  @override
  String get adminReportStartedSince => 'Using the app for';

  @override
  String get adminCannedRepliesTitle => 'Canned replies';

  @override
  String get adminCannedRepliesEmpty => 'No canned replies';

  @override
  String get adminCannedReplyAdd => 'Add reply';

  @override
  String get adminCannedReplyEdit => 'Edit reply';

  @override
  String get adminCannedReplyHint => 'Write the reply…';

  @override
  String get adminCannedReplySendOneTap => 'Send';

  @override
  String get adminCannedReplyDeleteTitle => 'Delete reply';

  @override
  String get adminCannedReplyDeleteBody => 'Delete this reply?';

  @override
  String get toastCannedReplySaved => 'Reply saved';

  @override
  String get toastCannedReplyDeleted => 'Reply deleted';

  @override
  String get adminUsersNew => 'New';

  @override
  String get adminUsersFilterBanned => 'Banned';

  @override
  String get adminUsersFilterHidden => 'Hidden';

  @override
  String get adminUsersFilterAdmin => 'Admin';

  @override
  String get adminUsersLoadMore => 'Load more';

  @override
  String get adminUserTitle => 'User page';

  @override
  String get adminUserPublicData => 'Public details';

  @override
  String get adminUserStats => 'Statistics';

  @override
  String get adminUserReports => 'Reports';

  @override
  String get adminUserAudit => 'Action history';

  @override
  String get adminUserBioEmpty => 'No bio';

  @override
  String get adminUserJoined => 'Joined';

  @override
  String get adminUserActions => 'Actions';

  @override
  String get adminUserNoReports => 'No reports';

  @override
  String get adminUserNoAudit => 'No actions';

  @override
  String get adminAuditFilterAdmin => 'All admins';

  @override
  String get adminAuditFilterType => 'All types';

  @override
  String get adminConfirmActionTitle => 'Confirm action';

  @override
  String get adminConfirmActionBody => 'Run this action?';

  @override
  String get adminConfirmAction => 'Confirm';

  @override
  String get adminCommentsBlocked => 'Comments blocked';

  @override
  String get adminCommentsAllow => 'Allow comments';

  @override
  String get adminUserLink => 'View public page';
}
