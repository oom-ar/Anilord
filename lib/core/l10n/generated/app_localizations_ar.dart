// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Arabic (`ar`).
class AppLocalizationsAr extends AppLocalizations {
  AppLocalizationsAr([String locale = 'ar']) : super(locale);

  @override
  String get timeJustNow => 'الآن';

  @override
  String timeMinuteAgo(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'قبل $count دقيقة',
      many: 'قبل $count دقيقة',
      few: 'قبل $count دقائق',
      two: 'قبل دقيقتين',
      one: 'قبل دقيقة',
      zero: 'الآن',
    );
    return '$_temp0';
  }

  @override
  String timeHourAgo(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'قبل $count ساعة',
      many: 'قبل $count ساعة',
      few: 'قبل $count ساعات',
      two: 'قبل ساعتين',
      one: 'قبل ساعة',
      zero: 'الآن',
    );
    return '$_temp0';
  }

  @override
  String get timeYesterday => 'أمس';

  @override
  String timeDayAgo(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'قبل $count يوم',
      many: 'قبل $count يومًا',
      few: 'قبل $count أيام',
      two: 'قبل يومين',
      one: 'قبل يوم',
      zero: 'اليوم',
    );
    return '$_temp0';
  }

  @override
  String get appName => 'Anilord';

  @override
  String get latestTab => 'الأحدث';

  @override
  String get exploreTab => 'استكشف';

  @override
  String get libraryTab => 'مكتبتي';

  @override
  String get settingsTab => 'الإعدادات';

  @override
  String get errorNotFound => 'هذا المحتوى غير متوفر حاليًا.';

  @override
  String get errorUnexpected => 'حدث خطأ غير متوقع. حاول مجددًا.';

  @override
  String get signInTitle => 'تسجيل الدخول';

  @override
  String get registerTitle => 'إنشاء حساب';

  @override
  String get completeProfileTitle => 'أكمل ملفك';

  @override
  String get forgotTitle => 'استعادة كلمة المرور';

  @override
  String get labelEmail => 'البريد الإلكتروني';

  @override
  String get labelPassword => 'كلمة المرور';

  @override
  String get labelDisplayName => 'الاسم الظاهر';

  @override
  String get labelUsername => 'اسم المستخدم';

  @override
  String get labelConfirmPassword => 'تأكيد كلمة المرور';

  @override
  String get forgotPassword => 'نسيت كلمة المرور؟';

  @override
  String get forgotPasswordHint =>
      'كلمة المرور غير مطابقة — يمكنك إعادة تعيينها الآن برابط يصلك على بريدك.';

  @override
  String get signInAction => 'دخول';

  @override
  String get registerAction => 'إنشاء الحساب';

  @override
  String get orDivider => 'أو';

  @override
  String get continueWithGoogle => 'المتابعة باستخدام Google';

  @override
  String get continueAsGuest => 'المتابعة كضيف';

  @override
  String get noAccountPrompt => 'ليس لديك حساب؟ ';

  @override
  String get noAccountAction => 'إنشاء حساب';

  @override
  String get haveAccountPrompt => 'لديك حساب؟ ';

  @override
  String get haveAccountAction => 'تسجيل الدخول';

  @override
  String get sendResetAction => 'إرسال رابط الاستعادة';

  @override
  String get resetSent => 'أرسلنا رابط الاستعادة إلى بريدك.';

  @override
  String get backToSignIn => 'العودة لتسجيل الدخول';

  @override
  String get guestName => 'ضيف';

  @override
  String get passwordVisibility => 'إظهار كلمة المرور أو إخفاؤها';

  @override
  String get authBack => 'رجوع';

  @override
  String get authEmailRequired => 'أدخل بريدك الإلكتروني.';

  @override
  String get authEmailInvalid => 'صيغة البريد الإلكتروني غير صحيحة.';

  @override
  String get authPasswordRequired => 'أدخل كلمة المرور.';

  @override
  String get authPasswordTooShort =>
      'كلمة المرور قصيرة جدًا: ٦ أحرف على الأقل.';

  @override
  String get authDisplayNameRequired => 'أدخل اسمًا ظاهرًا.';

  @override
  String get authUsernameRequired => 'أدخل اسم المستخدم.';

  @override
  String get authUsernameInvalid =>
      '٣–٢٠ حرفًا: أحرف صغيرة وأرقام ونقطة وشرطة سفلية.';

  @override
  String get authPasswordMismatch => 'كلمتا المرور غير متطابقتين.';

  @override
  String get passwordRuleLength => '٨ أحرف أو أكثر';

  @override
  String get passwordRuleLetter => 'حرف';

  @override
  String get passwordRuleNumber => 'رقم';

  @override
  String get passwordRuleSymbol => 'رمز';

  @override
  String get authErrorInvalidCredentials =>
      'البريد الإلكتروني أو كلمة المرور غير صحيحة.';

  @override
  String get authErrorEmailInUse =>
      'تعذّر استخدام هذا البريد لإنشاء حساب. جرّب تسجيل الدخول أو استخدم بريدًا آخر.';

  @override
  String get authEmailInUseSignIn =>
      'هذا البريد غير متاح لحساب جديد. إن كان لديك حساب فسجّل الدخول به.';

  @override
  String get emailChangeTaken => 'هذا البريد غير متاح. اختر بريدًا آخر.';

  @override
  String get registerEmailInUseResumeTitle => 'لإكمال حسابك؟';

  @override
  String get registerEmailInUseResumeBody =>
      'إذا بدأت تسجيلًا سابقًا بالبريد نفسه، سجّل الدخول بالبريد وكلمة المرور لإكمال الخطوات المتبقية.';

  @override
  String get registerResumeAction => 'سجّل دخولك لإكماله';

  @override
  String get authErrorUsernameTaken => 'اسم المستخدم هذا محجوز.';

  @override
  String get usernameChecking => 'جارٍ التحقق…';

  @override
  String get usernameAvailable => 'متوفر';

  @override
  String get usernameTaken => 'مأخوذ';

  @override
  String get authErrorWeakPassword => 'اختر كلمة مرور أقوى: ٦ أحرف على الأقل.';

  @override
  String get authErrorNetwork => 'تعذر الاتصال. تحقق من اتصالك وحاول مجددًا.';

  @override
  String get authErrorUserNotFound =>
      'البريد الإلكتروني أو كلمة المرور غير صحيحة.';

  @override
  String get authErrorUnknown => 'حدث خطأ غير متوقع. حاول مجددًا.';

  @override
  String get latestEpisodesSection => 'أحدث الحلقات';

  @override
  String get heroWatchNow => 'شاهد الآن';

  @override
  String episodeBadge(int number) {
    return 'الحلقة $number';
  }

  @override
  String get statusOngoing => 'مستمر';

  @override
  String get statusCompleted => 'مكتمل';

  @override
  String get statusUpcoming => 'قريباً';

  @override
  String get statusPaused => 'متوقف';

  @override
  String get emptyLatest => 'لا توجد حلقات جديدة الآن.';

  @override
  String get errorLoad => 'تعذر تحميل المحتوى.';

  @override
  String get unexpectedError => 'حدث خطأ غير متوقع';

  @override
  String get retry => 'إعادة المحاولة';

  @override
  String get searchHint => 'ابحث عن أنمي';

  @override
  String get clearSearch => 'مسح البحث';

  @override
  String get openFilters => 'الفلاتر';

  @override
  String filtersActive(int count) {
    return '$count فلاتر نشطة';
  }

  @override
  String get suggestionsTitle => 'مقترحات';

  @override
  String get emptySuggestions => 'لا توجد اقتراحات الآن.';

  @override
  String get emptySearch => 'لا توجد نتائج مطابقة.';

  @override
  String get detailsNoEpisodes => 'لا توجد حلقات متاحة بعد.';

  @override
  String get clearAll => 'مسح الكل';

  @override
  String get filterGenres => 'التصنيفات';

  @override
  String get filterStatus => 'الحالة';

  @override
  String get filterType => 'النوع';

  @override
  String get filterYear => 'سنة الإصدار';

  @override
  String get filterSort => 'الترتيب';

  @override
  String get filterAll => 'الكل';

  @override
  String get typeTv => 'مسلسل';

  @override
  String get typeMovie => 'فيلم';

  @override
  String get typeOva => 'أوفا';

  @override
  String get typeOna => 'ONA';

  @override
  String get typeSpecial => 'حلقة خاصة';

  @override
  String get sortNewest => 'الأحدث';

  @override
  String get sortTopRated => 'الأعلى تقييماً';

  @override
  String get sortAlphabetical => 'أبجدياً';

  @override
  String get filtersReset => 'إعادة تعيين';

  @override
  String get filtersApply => 'تطبيق';

  @override
  String get backLabel => 'رجوع';

  @override
  String get shareAction => 'مشاركة';

  @override
  String shareText(String title) {
    return 'شاهد $title على Anilord';
  }

  @override
  String get watchNow => 'شاهد الآن';

  @override
  String get shareCardWatch => 'شاهد الآن على Anilord';

  @override
  String shareCardRating(String value) {
    return 'التقييم $value';
  }

  @override
  String continueWatching(int number) {
    return 'تابع الحلقة $number';
  }

  @override
  String episodeCountLabel(int count) {
    return '$count حلقة';
  }

  @override
  String episodesTitle(int count) {
    return 'الحلقات ($count)';
  }

  @override
  String get episodeSort => 'ترتيب الحلقات';

  @override
  String get infoStudio => 'الاستوديو';

  @override
  String get infoSeason => 'الموسم';

  @override
  String get infoEpisodeDuration => 'مدة الحلقة';

  @override
  String durationMinutes(int minutes) {
    return '$minutes د';
  }

  @override
  String get showMore => 'عرض المزيد';

  @override
  String get showLess => 'عرض أقل';

  @override
  String get markWatched => 'تعليم كمُشاهدة';

  @override
  String get markUnwatched => 'تعليم كغير مُشاهدة';

  @override
  String get relatedTitle => 'قد يعجبك أيضاً';

  @override
  String get sectionWatching => 'أُشاهده';

  @override
  String get sectionLater => 'لاحقاً';

  @override
  String get sectionCompleted => 'مكتمل';

  @override
  String get sectionSoon => 'سأشاهده قريباً';

  @override
  String emptySection(String section) {
    return 'لا توجد أعمال في $section';
  }

  @override
  String lastWatchedEpisode(int number) {
    return 'آخر مشاهدة: الحلقة $number';
  }

  @override
  String get librarySheetTitle => 'إضافة إلى المكتبة';

  @override
  String get removeFromLibrary => 'إزالة من المكتبة';

  @override
  String libraryAddedTo(String section) {
    return 'أُضيف إلى $section';
  }

  @override
  String get libraryRemoved => 'أُزيل من المكتبة';

  @override
  String get undo => 'تراجع';

  @override
  String get playbackFailed => 'تعذّر تشغيل هذه الحلقة';

  @override
  String get play => 'تشغيل';

  @override
  String get cancel => 'إلغاء';

  @override
  String get nextEpisodeTitle => 'الحلقة التالية';

  @override
  String get previousEpisode => 'الحلقة السابقة';

  @override
  String get nextEpisode => 'الحلقة التالية';

  @override
  String get skipIntro => 'تخطّي المقدمة';

  @override
  String resumeFrom(Object time) {
    return 'استئناف من $time';
  }

  @override
  String get playFromStart => 'من البداية';

  @override
  String serverLabel(Object number) {
    return 'سيرفر $number';
  }

  @override
  String get qualityTitle => 'الجودة';

  @override
  String get qualityAuto => 'تلقائي';

  @override
  String get speedTitle => 'السرعة';

  @override
  String get subtitlesTitle => 'الترجمة';

  @override
  String get subtitlesOff => 'إيقاف';

  @override
  String get subtitleSize => 'حجم الترجمة';

  @override
  String get subtitleSizeSmall => 'صغير';

  @override
  String get subtitleSizeMedium => 'متوسط';

  @override
  String get subtitleSizeLarge => 'كبير';

  @override
  String get subtitleColor => 'لون الترجمة';

  @override
  String get subtitleBackground => 'خلفية الترجمة';

  @override
  String get sleepTimerTitle => 'مؤقت النوم';

  @override
  String get sleepOff => 'إيقاف';

  @override
  String sleepMinutes(Object minutes) {
    return 'بعد $minutes دقيقة';
  }

  @override
  String get sleepEndOfEpisode => 'نهاية الحلقة';

  @override
  String get sleepActiveTooltip => 'مؤقت النوم مفعّل';

  @override
  String get lockTooltip => 'قفل الشاشة';

  @override
  String get unlockTooltip => 'فتح الشاشة';

  @override
  String get settingsTooltip => 'الإعدادات';

  @override
  String get serversTooltip => 'السيرفرات';

  @override
  String get pipTooltip => 'صورة داخل صورة';

  @override
  String get aspectTooltip => 'نسبة العرض';

  @override
  String get fitContain => 'ملء الشاشة';

  @override
  String get fitCover => 'تغطية';

  @override
  String get fitStretch => 'تمديد';

  @override
  String seekBackSeconds(Object seconds) {
    return 'رجوع $seconds ثانية';
  }

  @override
  String seekForwardSeconds(Object seconds) {
    return 'تقديم $seconds ثانية';
  }

  @override
  String get settingsSectionAppearance => 'الظهور والعرض';

  @override
  String get settingsSectionContent => 'المحتوى';

  @override
  String get googleCancelledToast => 'تم إلغاء تسجيل الدخول بجوجل';

  @override
  String get googleSignedIn => 'تم تسجيل الدخول';

  @override
  String get contentBlockedTitle => 'هذا المحتوى محجوب';

  @override
  String get contentBlockedBody => 'هو محجوب بسبب إعداد المحتوى +18.';

  @override
  String get adultContentTitle => 'المحتوى +18';

  @override
  String get adultContentHint => 'غير متاح لأقل من 18 سنة';

  @override
  String get adultLockedToast => 'غير متاح لأقل من 18 سنة';

  @override
  String get adultConfirmTitle => 'إظهار المحتوى +18؟';

  @override
  String get adultConfirmBody =>
      'سيظهر هذا المحتوى في كل شاشات التطبيق. يمكنك إخفاؤه في أي وقت.';

  @override
  String get settingsSectionPlayer => 'المشغل';

  @override
  String get settingsSectionDownloads => 'التنزيل والتخزين';

  @override
  String get settingsSectionNotifications => 'الإشعارات';

  @override
  String get randomAnimeAction => 'عرض أنمي عشوائي';

  @override
  String get dataSaverTitle => 'توفير البيانات';

  @override
  String get dataSaverOff => 'إيقاف';

  @override
  String get dataSaverMobile => 'عند استخدام بيانات الهاتف فقط';

  @override
  String get dataSaverAlways => 'دائمًا';

  @override
  String get detailsAction => 'التفاصيل';

  @override
  String get addToLibrary => 'إضافة للمكتبة';

  @override
  String get copyTitleAction => 'نسخ الاسم';

  @override
  String get selectAction => 'تحديد';

  @override
  String get selectAll => 'تحديد الكل';

  @override
  String stepOf(int current, int total) {
    return 'الخطوة $current من $total';
  }

  @override
  String selectionCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count عنصر محدد',
      many: '$count عنصرًا محددًا',
      few: '$count عناصر محددة',
      two: 'عنصران محددان',
      one: 'عنصر واحد محدد',
      zero: 'لا شيء محدد',
    );
    return '$_temp0';
  }

  @override
  String get deleteSelectedTitle => 'حذف الحلقات المحددة؟';

  @override
  String deleteSelectedBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'سيُحذف $count حلقة من هذا الجهاز.',
      many: 'سيُحذف $count حلقة من هذا الجهاز.',
      few: 'ستُحذف $count حلقات من هذا الجهاز.',
      two: 'ستُحذف حلقتان من هذا الجهاز.',
      one: 'ستُحذف حلقة واحدة من هذا الجهاز.',
      zero: 'لن يُحذف شيء.',
    );
    return '$_temp0';
  }

  @override
  String libraryMoved(String section) {
    return 'نُقل إلى $section';
  }

  @override
  String get moveToSection => 'نقل إلى قسم آخر';

  @override
  String get deleteDownloadAction => 'حذف التنزيل';

  @override
  String get continueAction => 'متابعة المشاهدة';

  @override
  String get settingsSectionAbout => 'حول';

  @override
  String get settingsLanguage => 'اللغة';

  @override
  String get languageArabic => 'العربية';

  @override
  String get languageEnglish => 'English';

  @override
  String get settingsTheme => 'السمة';

  @override
  String get themeSystem => 'تلقائي (حسب النظام)';

  @override
  String get themeLight => 'فاتح';

  @override
  String get themeDark => 'داكن';

  @override
  String get settingsAmoled => 'الوضع الأسود';

  @override
  String get settingsAmoledHint => 'موصى به لشاشات AMOLED';

  @override
  String get settingsFontSize => 'حجم الخط';

  @override
  String get fontSizeSmall => 'صغير';

  @override
  String get fontSizeDefault => 'افتراضي';

  @override
  String get fontSizeLarge => 'كبير';

  @override
  String get settingsCardLayout => 'شكل البطاقات';

  @override
  String get cardLayoutList => 'قائمة';

  @override
  String get cardLayoutGrid => 'شبكة';

  @override
  String get settingsDigits => 'الأرقام';

  @override
  String get digitsWestern => 'إنجليزية (0123)';

  @override
  String get digitsArabic => 'عربية (٠١٢٣)';

  @override
  String get settingsDensity => 'كثافة العرض';

  @override
  String get densityComfortable => 'مريح';

  @override
  String get densityCompact => 'مضغوط';

  @override
  String durationMinutesShort(int count) {
    return '$count د';
  }

  @override
  String durationHoursShort(int count) {
    return '$count س';
  }

  @override
  String durationHoursMinutes(int hours, int minutes) {
    return '$hours س $minutes د';
  }

  @override
  String get settingsDefaultQuality => 'الجودة الافتراضية';

  @override
  String get qualityHighest => 'الأعلى المتاحة';

  @override
  String get settingsDefaultSpeed => 'السرعة الافتراضية';

  @override
  String get settingsSeekDuration => 'مدة التقديم بالنقر المزدوج';

  @override
  String secondsShort(int seconds) {
    return '‏$seconds ث';
  }

  @override
  String get settingsGestures => 'الإيماءات';

  @override
  String get settingsSeekPreview => 'معاينة اللقطة عند السحب';

  @override
  String get settingsAutoPlayNext => 'التشغيل التلقائي للحلقة التالية';

  @override
  String get settingsSkipIntro => 'زر تخطّي المقدمة';

  @override
  String get settingsResume => 'الاستئناف من آخر موضع';

  @override
  String get settingsAutoPip => 'صورة داخل صورة تلقائياً';

  @override
  String get settingsSubtitles => 'الترجمة';

  @override
  String get subtitleBackgroundNone => 'بلا خلفية';

  @override
  String get subtitleBackgroundSoft => 'شبه شفافة';

  @override
  String get subtitleBackgroundSolid => 'صلبة';

  @override
  String get subtitlePreview => 'هكذا تظهر الترجمة أثناء المشاهدة';

  @override
  String get subtitleBackgroundLabel => 'الخلفية';

  @override
  String get settingsDownloadQuality => 'جودة التنزيل الافتراضية';

  @override
  String get settingsFallbackQuality => 'الجودة البديلة';

  @override
  String get settingsWifiOnly => 'التنزيل عبر Wi-Fi فقط';

  @override
  String get settingsMaxSpeed => 'السرعة القصوى للتنزيل';

  @override
  String get speedUnlimited => 'غير محدودة';

  @override
  String speedLimit(String speed) {
    return '$speed م.ب/ث';
  }

  @override
  String get settingsConcurrent => 'عدد التنزيلات المتزامنة';

  @override
  String get settingsDeleteAfterWatch => 'حذف الحلقة بعد مشاهدتها';

  @override
  String get settingsShowInGallery => 'إظهار الحلقات في معرض الجهاز';

  @override
  String get downloadRemoved => 'تم حذف الملف من الجهاز';

  @override
  String get settingsStorageUsed => 'المساحة المستخدمة';

  @override
  String get settingsClearCache => 'مسح ذاكرة التخزين المؤقت';

  @override
  String get cacheClearTitle => 'مسح ذاكرة التخزين المؤقت';

  @override
  String get cacheClearBody =>
      'سيتم حذف الصور المؤقتة وبيانات المصادر. لن تتأثر مكتبتك أو تقدّم المشاهدة.';

  @override
  String cacheCleared(String size) {
    return 'تم تحرير $size';
  }

  @override
  String get actionClear => 'مسح';

  @override
  String sizeKb(String value) {
    return '$value ك.ب';
  }

  @override
  String sizeMb(String value) {
    return '$value م.ب';
  }

  @override
  String get settingsNewEpisodes => 'إشعارات الحلقات الجديدة';

  @override
  String get settingsLibraryAlerts => 'إشعارات أعمال مكتبتي';

  @override
  String get settingsQuietHours => 'وقت الهدوء';

  @override
  String get settingsQuietFrom => 'من';

  @override
  String get settingsQuietTo => 'إلى';

  @override
  String get notificationsDenied => 'الإشعارات محظورة من إعدادات النظام.';

  @override
  String get openSettingsAction => 'الإعدادات';

  @override
  String get notificationNewEpisodesChannel => 'حلقات جديدة';

  @override
  String get notificationLibraryChannel => 'أعمال مكتبتي';

  @override
  String get settingsCheckUpdates => 'التحقق من التحديثات';

  @override
  String get settingsChangelog => 'سجل التغييرات';

  @override
  String versionLabel(String version) {
    return 'الإصدار $version';
  }

  @override
  String updateAvailableTitle(String version) {
    return 'إصدار جديد متاح';
  }

  @override
  String get updateDownload => 'تحميل';

  @override
  String get upToDate => 'أنت تستخدم أحدث إصدار';

  @override
  String get updateCheckFailed => 'تعذر التحقق من التحديثات الآن.';

  @override
  String get changelogEmpty => 'لا توجد ملاحظات لهذا الإصدار.';

  @override
  String get profileSaved => 'تم تحديث الملف الشخصي';

  @override
  String get avatarPickFailed => 'تعذر اختيار الصورة.';

  @override
  String get profilePhoto => 'الصورة الشخصية';

  @override
  String get signOutAction => 'تسجيل الخروج';

  @override
  String get signOutTitle => 'تسجيل الخروج';

  @override
  String get signOutBody => 'هل تريد تسجيل الخروج من حسابك؟';

  @override
  String get signOutUnsyncedBody =>
      'هناك تغييرات لم تتم مزامنتها وستُفقد عند تسجيل الخروج.';

  @override
  String get downloadsTitle => 'التنزيلات';

  @override
  String get downloadsTabActive => 'قيد التنزيل';

  @override
  String get downloadsTabCompleted => 'المكتملة';

  @override
  String get downloadAction => 'تنزيل';

  @override
  String get downloadAll => 'تنزيل الكل';

  @override
  String get downloadAllTitle => 'تنزيل كل الحلقات؟';

  @override
  String downloadAllBody(int count) {
    return 'ستُنزّل $count حلقة من النطاق المحدد بجودة التنزيل الافتراضية.';
  }

  @override
  String get downloadNext => 'الحلقة التالية';

  @override
  String get downloadNextThree => 'الحلقات الثلاث التالية';

  @override
  String get downloadNextFive => 'الحلقات الخمس التالية';

  @override
  String get downloadRemaining => 'كل الحلقات المتبقية';

  @override
  String get downloadPause => 'إيقاف مؤقت';

  @override
  String get downloadResume => 'استئناف';

  @override
  String get downloadCancel => 'إلغاء التنزيل';

  @override
  String get downloadDelete => 'حذف التنزيل';

  @override
  String get downloadPlay => 'تشغيل';

  @override
  String get downloadPausedAll => 'أُوقف كل التنزيلات';

  @override
  String get downloadsPauseAll => 'إيقاف الكل';

  @override
  String get downloadsResumeAll => 'استئناف الكل';

  @override
  String get downloadQueued => 'في الانتظار';

  @override
  String get downloadPaused => 'متوقف';

  @override
  String get downloadFailed => 'تعذّر إكمال التنزيل';

  @override
  String get downloadCorrupt => 'الملف تالف';

  @override
  String get downloadRedownload => 'إعادة التنزيل';

  @override
  String get downloadUnavailable => 'هذا العمل غير متاح للتنزيل حالياً';

  @override
  String get downloadStorageFull => 'لا توجد مساحة كافية لبدء التنزيل';

  @override
  String get downloadPausedOffWifi =>
      'أُوقف التنزيل مؤقتاً حتى تعود إلى شبكة Wi-Fi';

  @override
  String get downloadStartFailed => 'تعذّر بدء التنزيل';

  @override
  String get downloadStarted => 'بدأ التنزيل';

  @override
  String get downloadsEmptyActive => 'لا يوجد تنزيل في هذه اللحظة';

  @override
  String get downloadsEmptyCompleted => 'لم تنزّل أي حلقة بعد';

  @override
  String downloadsStorageSummary(String used, String free) {
    return '$used مستخدمة من التنزيلات • $free متاحة';
  }

  @override
  String downloadsGroupCount(int count, String size) {
    return '$count حلقة • $size';
  }

  @override
  String downloadEpisodeLine(int number, String quality) {
    return 'الحلقة $number • $quality';
  }

  @override
  String downloadOfTotal(String done, String total) {
    return '$done من $total';
  }

  @override
  String downloadSpeedLabel(String speed) {
    return '$speed/ث';
  }

  @override
  String get downloadDeleteGroupTitle => 'حذف حلقات هذا العمل؟';

  @override
  String downloadDeleteGroupBody(int count, String title) {
    return 'ستُحذف $count حلقة من «$title» من التنزيلات.';
  }

  @override
  String get downloadsDeleteAllTitle => 'حذف كل التنزيلات؟';

  @override
  String get downloadsDeleteAllBody =>
      'ستُحذف كل الحلقات المنزّلة. تبقى مكتبتك وسجل المشاهدة كما هما.';

  @override
  String get downloadDeleted => 'حُذف التنزيل';

  @override
  String get downloadUndo => 'تراجع';

  @override
  String get downloadRetry => 'إعادة المحاولة';

  @override
  String get downloadOfflineReady => 'متاح دون اتصال';

  @override
  String get downloadNotificationChannel => 'التنزيلات';

  @override
  String get settingsDeleteAllDownloads => 'حذف كل التنزيلات';

  @override
  String get profileTitle => 'الملف الشخصي';

  @override
  String get accountInfoSection => 'معلومات الحساب';

  @override
  String get accountSettingsSection => 'إعدادات الحساب';

  @override
  String get displayNameLabel => 'الاسم الظاهر';

  @override
  String get usernameLabel => 'اسم المستخدم';

  @override
  String get emailLabel => 'البريد الإلكتروني';

  @override
  String get ageLabel => 'السن';

  @override
  String get monthJanuary => 'يناير';

  @override
  String get monthFebruary => 'فبراير';

  @override
  String get monthMarch => 'مارس';

  @override
  String get monthApril => 'أبريل';

  @override
  String get monthMay => 'مايو';

  @override
  String get monthJune => 'يونيو';

  @override
  String get monthJuly => 'يوليو';

  @override
  String get monthAugust => 'أغسطس';

  @override
  String get monthSeptember => 'سبتمبر';

  @override
  String get monthOctober => 'أكتوبر';

  @override
  String get monthNovember => 'نوفمبر';

  @override
  String get monthDecember => 'ديسمبر';

  @override
  String get confirmAction => 'تأكيد';

  @override
  String get birthDateTooYoung => 'العمر الأدنى 13 سنة — اختر تاريخاً أقدم';

  @override
  String get birthDateLockedToast => 'تاريخ الميلاد محفوظ ولا يمكن تغييره';

  @override
  String get countryLockedToast => 'الدولة محفوظة ولا يمكن تغييرها';

  @override
  String get birthDateCountryImmutableTitle =>
      'لا يمكن تغيير تاريخ الميلاد والدولة بعد الحفظ';

  @override
  String get birthDateCountryImmutableBody =>
      'راجع التاريخ والدولة قبل التأكيد، فهما لا يُعدّلان لاحقاً.';

  @override
  String get countryLabel => 'الدولة';

  @override
  String get appLanguageLabel => 'اللغة المفضلة';

  @override
  String get joinedLabel => 'تاريخ الانضمام';

  @override
  String get notSet => 'غير محدد';

  @override
  String ageYears(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count سنة',
      many: '$count سنة',
      few: '$count سنوات',
      two: 'سنتان',
      one: 'سنة واحدة',
      zero: 'أقل من سنة',
    );
    return '$_temp0';
  }

  @override
  String get agePickerTitle => 'اختر السن';

  @override
  String get countryPickerTitle => 'اختر الدولة';

  @override
  String get searchCountry => 'ابحث عن دولة';

  @override
  String get saveChanges => 'حفظ';

  @override
  String get changePasswordTitle => 'تغيير كلمة المرور';

  @override
  String get currentPasswordLabel => 'كلمة المرور الحالية';

  @override
  String get newPasswordLabel => 'كلمة المرور الجديدة';

  @override
  String get confirmPasswordLabel => 'تأكيد كلمة المرور';

  @override
  String get passwordUpdated => 'تم تغيير كلمة المرور';

  @override
  String get linkingTitle => 'الربط';

  @override
  String get linkedStatus => 'مرتبط';

  @override
  String get googleProviderLabel => 'جوجل';

  @override
  String get emailProviderLabel => 'البريد الإلكتروني';

  @override
  String get linkAction => 'ربط';

  @override
  String get providerLinked => 'تم ربط الحساب';

  @override
  String get syncLabel => 'المزامنة';

  @override
  String get deleteAccountAction => 'حذف الحساب';

  @override
  String get deleteAccountTitle => 'حذف حسابك؟';

  @override
  String get deleteAccountBody =>
      'سيُحذف حسابك وبياناتك نهائياً من هذا الجهاز ومن السحابة.';

  @override
  String deleteAccountFieldLabel(String username) {
    return 'اكتب اسم المستخدم $username للتأكيد';
  }

  @override
  String get deleteAccountMismatch => 'اسم المستخدم غير مطابق.';

  @override
  String get deleteAccountWarning =>
      'تحذير: لا يمكن التراجع عن حذف الحساب بعد تأكيده.';

  @override
  String get deleteAccountAgree =>
      'أوافق على حذف حسابي نهائياً ولا يمكن التراجع عن ذلك.';

  @override
  String get accountDeleted => 'تم حذف الحساب';

  @override
  String get chooseFromGallery => 'اختيار من المعرض';

  @override
  String get removePhoto => 'إزالة الصورة';

  @override
  String get photoRemoved => 'تمت إزالة الصورة';

  @override
  String get guestProfileBody =>
      'سجّل الدخول لحفظ مكتبتك وأنمياتك على كل أجهزتك.';

  @override
  String get guestSyncPromptTitle => 'المزامنة تتطلب حساباً';

  @override
  String get guestSyncPromptBody =>
      'أنشئ حساباً لمزامنة مكتبتك وتقدم المشاهدة والإحصائيات عبر أجهزتك.';

  @override
  String get continueWatchingSection => 'تابع المشاهدة';

  @override
  String continueNextEpisode(int number) {
    return 'الحلقة التالية $number';
  }

  @override
  String continueEpisodeRemaining(int number, int minutes) {
    return 'الحلقة $number • متبقٍ $minutes د';
  }

  @override
  String get continueRemove => 'إزالة من تابع المشاهدة';

  @override
  String get continueRemoved => 'أُزيلت من تابع المشاهدة';

  @override
  String get actionFailed => 'تعذّر إتمام الإجراء.';

  @override
  String get markWatchedAction => 'تعليم كمُشاهدة';

  @override
  String get librarySearchHint => 'ابحث في مكتبتك';

  @override
  String get librarySearchEmpty => 'لا شيء يطابق بحثك';

  @override
  String get sortByTitle => 'ترتيب';

  @override
  String get sortLastUpdated => 'آخر تحديث';

  @override
  String get sortDateAdded => 'تاريخ الإضافة';

  @override
  String get sortAlphabeticalLabel => 'أبجدياً';

  @override
  String get sortTopRatedLabel => 'الأعلى تقييماً';

  @override
  String get sortAscending => 'تصاعدي';

  @override
  String get sortDescending => 'تنازلي';

  @override
  String get recentSearchesTitle => 'عمليات البحث الأخيرة';

  @override
  String get clearAllSearches => 'مسح الكل';

  @override
  String get removeSearchAction => 'إزالة';

  @override
  String updateAvailableBody(String version) {
    return 'أنيلورد $version جاهز بإصلاحات وتحسينات.';
  }

  @override
  String get updateRequiredTitle => 'التحديث مطلوب';

  @override
  String updateRequiredBody(String version) {
    return 'هذا الإصدار لم يعد قادراً على تحميل المحتوى. حدّث إلى أنيلورد $version للمتابعة.';
  }

  @override
  String get updateNowAction => 'تحديث';

  @override
  String get updateLaterAction => 'لاحقاً';

  @override
  String get newVersionTitle => 'إصدار جديد متاح';

  @override
  String get updateSheetTitle => 'تحديث جديد متاح';

  @override
  String get updateSheetSubtitle => 'نسخة أحدث من أنيلورد جاهزة للتنزيل.';

  @override
  String get updateCurrentVersion => 'النسخة الحالية';

  @override
  String get updateNewVersion => 'النسخة الجديدة';

  @override
  String get updateSizeLabel => 'حجم التحديث';

  @override
  String get updateHighlightsTitle => 'الجديد في هذا الإصدار';

  @override
  String get updateHighlightsFallback =>
      'إصلاحات وتحسينات في السرعة والاستقرار.';

  @override
  String get updateDownloadingLabel => 'جارٍ التنزيل';

  @override
  String updateDownloadPercent(int percent) {
    return '$percent%';
  }

  @override
  String get updateDownloadFailed =>
      'تعذّر تنزيل التحديث. تحقق من اتصالك ثم أعد المحاولة.';

  @override
  String get updateInstallNow => 'تثبيت التحديث';

  @override
  String get updateReadyToInstall =>
      'اكتمل التنزيل. أكمل التثبيت من نافذة النظام.';

  @override
  String get updateOpenPage => 'فتح صفحة الإصدار';

  @override
  String get updateNotificationTitle => 'تحديث جديد متاح';

  @override
  String updateNotificationBody(String version) {
    return 'أنيلورد $version متاح الآن. اضغط لتنزيله وتثبيته.';
  }

  @override
  String get updateNotificationChannel => 'تحديثات التطبيق';

  @override
  String get playerFailedTitle => 'تعذّر تشغيل هذه الحلقة';

  @override
  String get playerFailedBody =>
      'أعد المحاولة، أو اختر خادماً آخر من صفحة التفاصيل.';

  @override
  String get routeFailedTitle => 'هذه الصفحة غير متاحة';

  @override
  String get routeFailedBody => 'الرابط غير صالح. ارجع ثم أعد المحاولة.';

  @override
  String get backToHome => 'العودة للرئيسية';

  @override
  String get librarySaveFailed => 'تعذّر الحفظ في المكتبة. أعد المحاولة.';

  @override
  String get notificationsTitle => 'الإشعارات';

  @override
  String get notificationsMarkAllRead => 'تعليم الكل كمقروء';

  @override
  String get notificationsClearAllTitle => 'مسح كل الإشعارات؟';

  @override
  String get notificationsClearAllBody =>
      'ستُفرَّغ القائمة بالكامل. لا يمكن التراجع عن هذا الإجراء.';

  @override
  String get notificationsToday => 'اليوم';

  @override
  String get notificationsYesterday => 'أمس';

  @override
  String get notificationsOlder => 'أقدم';

  @override
  String get notificationsEmpty => 'لا إشعارات بعد';

  @override
  String get downloadPreparing => 'جارٍ التحضير';

  @override
  String get downloadWaitingWifi => 'بانتظار Wi-Fi';

  @override
  String downloadEtaMinutes(int minutes) {
    return 'متبقٍ $minutes د';
  }

  @override
  String get settingsDownloadNotifications => 'إشعارات التنزيل';

  @override
  String get settingsAutoResume => 'استئناف التنزيلات تلقائياً';

  @override
  String get downloadSelectEpisodes => 'اختيار الحلقات';

  @override
  String get downloadSelectAll => 'الكل';

  @override
  String get downloadSelectUnwatched => 'غير المُشاهدة';

  @override
  String get downloadSelectCurrentRange => 'النطاق الحالي';

  @override
  String get downloadSelectFromTo => 'من – إلى';

  @override
  String downloadSelectedCount(int count) {
    return 'تنزيل ($count)';
  }

  @override
  String get downloadSelectTitle => 'اختيار الحلقات';

  @override
  String get downloadSelectQuality => 'الجودة';

  @override
  String episodeAvailableBanner(int number) {
    return 'الحلقة $number متوفرة الآن 🎉🎉';
  }

  @override
  String get movieAvailableBanner => 'فيلم متوفر الآن 🎉🎉';

  @override
  String get notificationFromLibrary => 'من مكتبتك';

  @override
  String notificationsEpisodeGroup(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count حلقات جديدة',
      many: '$count حلقة جديدة',
      few: '$count حلقات جديدة',
      two: 'حلقتان جديدتان',
      one: 'حلقة جديدة',
      zero: 'لا حلقات جديدة',
    );
    return '$_temp0';
  }

  @override
  String get timeNow => 'الآن';

  @override
  String timeMinutesAgo(int minutes) {
    return 'قبل $minutes د';
  }

  @override
  String timeHoursAgo(int hours) {
    return 'قبل $hours س';
  }

  @override
  String timeDaysAgo(int days) {
    return 'قبل $days ي';
  }

  @override
  String get notificationDeleted => 'تم حذف الإشعار';

  @override
  String get setupLanguageTitle => 'اختر لغتك';

  @override
  String get setupAppearanceTitle => 'كيف تفضّل المظهر؟';

  @override
  String get setupNotificationsTitle => 'تنبيهات الحلقات الجديدة';

  @override
  String get setupNotificationsCard => 'أبلغني عند نزول حلقة جديدة';

  @override
  String get setupLater => 'يمكنك تغيير ذلك لاحقاً من الإعدادات.';

  @override
  String get setupNext => 'التالي';

  @override
  String get setupBack => 'رجوع';

  @override
  String get setupStart => 'ابدأ';

  @override
  String get setupBlack => 'أسود';

  @override
  String get contentUnavailable => 'غير متاح';

  @override
  String get detailsUnavailableTitle => 'هذا العمل لم يعد متاحاً';

  @override
  String get detailsUnavailableBody =>
      'بقي في مكتبتك وسجلك، لكنه لم يعد متوفراً للمشاهدة.';

  @override
  String get sourceHealthTitle => 'فحص المصادر';

  @override
  String get sourceHealthRun => 'تشغيل الفحص';

  @override
  String get sourceHealthCopy => 'نسخ التقرير';

  @override
  String get sourceHealthCopied => 'تم نسخ التقرير';

  @override
  String get sourceHealthEmpty => 'شغّل الفحص أولاً.';

  @override
  String get sourceHealthHint =>
      'فحص سريع لكل مصدر مع الزمن والنتيجة. لا يحتوي التقرير على بيانات شخصية.';

  @override
  String get privacyTitle => 'الخصوصية والأمان';

  @override
  String get termsTitle => 'الشروط والأحكام';

  @override
  String get settingsApply => 'تطبيق';

  @override
  String get downloadPausedNotification => 'متوقف مؤقتاً';

  @override
  String downloadCompletedNotification(int number) {
    return 'تم تنزيل الحلقة $number ✅';
  }

  @override
  String downloadsRunningTitle(int count) {
    return '$count تنزيلات قيد التشغيل';
  }

  @override
  String sizeGb(String value) {
    return '$value ج.ب';
  }

  @override
  String get saveAction => 'حفظ';

  @override
  String get downloadNameLabel => 'اسم الملف';

  @override
  String get downloadNameForAll => 'اسم كل الحلقات';

  @override
  String get downloadRenameAction => 'إعادة تسمية';

  @override
  String get downloadApproximate => '≈';

  @override
  String downloadTotalLine(String size) {
    return 'الإجمالي $size';
  }

  @override
  String downloadFreeSpace(String free) {
    return 'متاح $free';
  }

  @override
  String downloadEpisodesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count حلقة',
      many: '$count حلقة',
      few: '$count حلقات',
      two: 'حلقتان',
      one: 'حلقة واحدة',
    );
    return '$_temp0';
  }

  @override
  String get diagnosticsTitle => 'التشخيص';

  @override
  String get diagnosticsHint =>
      'سجل داخلي للحالات والأخطاء والزمن، لا يحتوي على أسماء المصادر أو عناوينها.';

  @override
  String get diagnosticsExport => 'تصدير السجل';

  @override
  String get diagnosticsClear => 'مسح السجل';

  @override
  String get diagnosticsCleared => 'تم مسح السجل';

  @override
  String get diagnosticsEmpty => 'لا يوجد سجل بعد';

  @override
  String get diagnosticsExportFailed => 'تعذّر تصدير السجل';

  @override
  String get titleCopied => 'تم نسخ اسم العمل';

  @override
  String get permissionsTitle => 'قبل أن نبدأ';

  @override
  String permissionsStep(int step, int total) {
    return 'الصلاحية $step من $total';
  }

  @override
  String get permissionsAllow => 'السماح';

  @override
  String get permissionsOpenSettings => 'فتح الإعدادات';

  @override
  String get permissionsLater => 'لاحقاً';

  @override
  String get permissionsDenied =>
      'لم يُمنح الإذن، يمكنك تفعيله من إعدادات الجهاز';

  @override
  String get permissionNotificationsTitle => 'الإشعارات';

  @override
  String get permissionNotificationsBody =>
      'حتى يظهر تنزيل الحلقات وتقدّمه في لوحة إشعارات جهازك، وتصلك الحلقات الجديدة.';

  @override
  String get permissionStorageTitle => 'التخزين';

  @override
  String get permissionStorageBody =>
      'لحفظ الحلقات المنزّلة في ذاكرة الجهاز وقراءتها دون إنترنت.';

  @override
  String get permissionBackgroundTitle => 'العمل في الخلفية';

  @override
  String get permissionBackgroundBody =>
      'ليكمل التنزيل وفحص الحلقات الجديدة بينما التطبيق في الخلفية.';

  @override
  String get permissionBatteryTitle => 'تحسين البطارية';

  @override
  String get permissionBatteryBody =>
      'استثناء التطبيق من تحسين البطارية يمنع النظام من قطع التنزيل الطويل.';

  @override
  String get watchStatsTitle => 'إحصائياتي';

  @override
  String get watchStatsQuickLabel => 'وقت المشاهدة';

  @override
  String get watchStatsEpisodesLabel => 'حلقة';

  @override
  String get watchStatsStreakLabel => 'أيام متتالية';

  @override
  String get watchStatsThisWeek => 'هذا الأسبوع';

  @override
  String get watchStatsThisMonth => 'هذا الشهر';

  @override
  String get watchStatsAllTime => 'كل الوقت';

  @override
  String get watchStatsWatchTime => 'وقت المشاهدة';

  @override
  String get watchStatsEpisodesWatched => 'الحلقات المشاهدة';

  @override
  String get watchStatsCompleted => 'الأعمال المكتملة';

  @override
  String get watchStatsInProgress => 'الأعمال الجارية';

  @override
  String watchStatsLongestStreak(Object days) {
    return 'أطول سلسلة: $days يوم';
  }

  @override
  String get watchStatsEmpty => 'لا توجد مشاهدات في هذه الفترة';

  @override
  String get watchStatsAveragePerDay => 'متوسط يومي';

  @override
  String get watchStatsMostWatchedTime => 'أكثر وقت تشاهد فيه';

  @override
  String get watchStatsMostActiveDay => 'أكثر يوم نشاطاً';

  @override
  String get watchStatsMorning => 'صباحاً (5–12)';

  @override
  String get watchStatsAfternoon => 'ظهراً (12–17)';

  @override
  String get watchStatsEvening => 'مساءً (17–21)';

  @override
  String get watchStatsNight => 'ليلاً (21–5)';

  @override
  String get watchStatsOther => 'أخرى';

  @override
  String get watchStatsTopGenre => 'النوع المفضل';

  @override
  String get watchStatsMostWatched => 'الأكثر مشاهدة';

  @override
  String get emailVerificationTitle => 'تحقق من بريدك';

  @override
  String emailVerificationBody(String email) {
    return 'بريد التحقق يُرسل إلى $email. افتح الرابط الموجود فيه للتحقق من حسابك، ثم عُد إلى هنا.';
  }

  @override
  String get emailVerificationSent => 'تم إرسال بريد التحقق.';

  @override
  String emailVerificationSentTo(String email) {
    return 'تم إرسال بريد التحقق إلى $email.';
  }

  @override
  String get emailVerificationSpamHint =>
      'لم تجد الرسالة؟ تحقق من مجلد الرسائل غير المرغوبة.';

  @override
  String get emailVerificationSending => 'جارٍ إرسال بريد التحقق…';

  @override
  String get emailVerificationNotSent =>
      'لم يُرسل بريد التحقق بعد. اضغط لإعادة الإرسال.';

  @override
  String get emailVerificationResend => 'إعادة إرسال بريد التحقق';

  @override
  String get reportProblemTitle => 'الإبلاغ عن مشكلة';

  @override
  String get reportProblemHint => 'صف ما حدث…';

  @override
  String get reportProblemSubmit => 'إرسال';

  @override
  String get reportProblemAction => 'الإبلاغ عن مشكلة';

  @override
  String get reportProblemSuccess => 'شكراً، وصلنا بلاغك';

  @override
  String get reportProblemLimitReached => 'لقد وصلت للحد اليومي (3 بلاغات).';

  @override
  String get reportProblemSignInRequired => 'سجّل الدخول للإبلاغ عن مشكلة.';

  @override
  String get usernameTooShort => 'قصير (3 أحرف على الأقل)';

  @override
  String get usernameTooLong => 'طويل (20 حرفًا كحد أقصى)';

  @override
  String get usernameMustStartWithLetter => 'يجب أن يبدأ بحرف';

  @override
  String get usernameInvalidChars => 'أحرف غير مسموح بها';

  @override
  String get usernameReserved => 'اسم محجوز';

  @override
  String get usernameRepeatedSeparators => 'لا تكرر النقطة أو الشرطة السفلية';

  @override
  String get usernameTrailingSeparator => 'لا ينتهي بنقطة أو شرطة سفلية';

  @override
  String get usernameBlocked => 'هذا الاسم غير مناسب';

  @override
  String get usernameCheckFailed => 'تعذّر التحقق';

  @override
  String get authDisplayNameTooShort => 'الاسم قصير (حرفان على الأقل)';

  @override
  String get authDisplayNameTooLong => 'الاسم طويل (30 حرفاً كحد أقصى)';

  @override
  String get authErrorGoogleSignIn => 'تعذر تسجيل الدخول بجوجل. حاول مجددًا.';

  @override
  String get authErrorGoogleConfig =>
      'إعداد تسجيل الدخول بجوجل غير صحيح في هذا الإصدار. تأكد من تحديث التطبيق من المصدر الرسمي.';

  @override
  String get authErrorGoogleNetwork =>
      'تعذّر الوصول إلى جوجل. تحقق من اتصالك ثم حاول مجددًا.';

  @override
  String get authErrorGoogleToken =>
      'لم يصدر جوجل بيانات الدخول. حدّث خدمات جوجل بلاي ثم حاول مجددًا.';

  @override
  String authErrorUsernameCooldown(String date) {
    return 'يمكنك تغيير اسم المستخدم بدءًا من $date.';
  }

  @override
  String get authErrorAgeRestricted => 'يجب أن يكون عمرك ١٣ سنة على الأقل.';

  @override
  String get authErrorDifferentCredential =>
      'هذا البريد مسجّل بطريقة دخول أخرى. سجّل بكلمة المرور ثم اربط جوجل.';

  @override
  String get authErrorEmailNotVerified => 'تحقّق من بريدك الإلكتروني أولاً.';

  @override
  String get authErrorPlayServices =>
      'خدمات جوجل بلاي غير متوفرة أو تحتاج تحديثًا.';

  @override
  String get authErrorTooManyRequests =>
      'محاولات كثيرة. انتظر قليلاً ثم حاول مجددًا.';

  @override
  String get authErrorOperationNotAllowed => 'هذه الطريقة غير مفعّلة حاليًا.';

  @override
  String get authErrorUserDisabled => 'تم إيقاف هذا الحساب. تواصل مع الدعم.';

  @override
  String get authErrorRequiresRecentLogin =>
      'سجّل الدخول مرة أخرى لإتمام هذه الخطوة.';

  @override
  String get authOfflineNotice =>
      'لا يوجد اتصال بالإنترنت. تحقق من اتصالك للمتابعة.';

  @override
  String get authSessionEnded => 'انتهت جلستك. سجّل الدخول مرة أخرى.';

  @override
  String get authNext => 'التالي';

  @override
  String get photoLabel => 'الصورة';

  @override
  String get photoChooseOptional => 'اختيار صورة (اختياري)';

  @override
  String get skipAction => 'تخطّي';

  @override
  String get birthDateChoose => 'اختيار تاريخ الميلاد';

  @override
  String get labelCountry => 'الدولة';

  @override
  String get cropImageTitle => 'قص الصورة';

  @override
  String get photoTooLarge => 'تعذّر ضغط الصورة بما يكفي. اختر صورة أخرى.';

  @override
  String get registerDiscardTitle => 'إنهاء التسجيل؟';

  @override
  String get registerDiscardBody =>
      'ستفقد ما أدخلته هنا. يمكنك المتابعة لاحقاً بتسجيل الدخول بالبريد نفسه.';

  @override
  String get discardAction => 'إنهاء';

  @override
  String get emailChangeTitle => 'تغيير البريد الإلكتروني';

  @override
  String get emailVerificationNewEmail => 'البريد الجديد';

  @override
  String get emailVerificationOpenMail => 'فتح البريد';

  @override
  String emailVerificationResendIn(int seconds) {
    return 'إعادة الإرسال خلال $seconds ثانية';
  }

  @override
  String get emailVerificationChangeEmail => 'تغيير البريد';

  @override
  String get emailVerificationChangeSent =>
      'أرسلنا رابط التحقق إلى البريد الجديد.';

  @override
  String get emailVerificationCheckNow => 'تحققت الآن';

  @override
  String get emailVerificationWaiting => 'بانتظار تأكيد التحقق…';

  @override
  String get emailVerificationDone => 'تم التحقق من بريدك';

  @override
  String get emailVerificationPending =>
      'لم يتم التحقق بعد — افتح الرابط في رسالة البريد';

  @override
  String get emailVerificationOffline =>
      'تعذّر الاتصال — تحقق من الشبكة وأعد المحاولة';

  @override
  String emailVerificationRetryIn(int seconds) {
    return 'إعادة المحاولة خلال $seconds';
  }

  @override
  String get sendAction => 'إرسال';

  @override
  String get syncStatusSynced => 'تمت المزامنة';

  @override
  String get syncStatusSyncing => 'جارٍ المزامنة…';

  @override
  String get syncStatusOffline => 'بانتظار الاتصال';

  @override
  String get syncStatusOff => 'المزامنة موقوفة';

  @override
  String get linkEmailBody =>
      'أضف كلمة مرور لهذا البريد حتى تعمل أيضاً بتسجيل الدخول بالبريد.';

  @override
  String get emailChangeBody =>
      'سنرسل رابط تحقق إلى البريد الجديد. يبقى بريدك الحالي فعّالاً حتى تتحقق منه.';

  @override
  String get deleteAccountProgressing => 'جارٍ حذف الحساب…';

  @override
  String get authLinkGoogleTitle => 'ربط جوجل بالحساب';

  @override
  String authLinkGoogleBody(String email) {
    return 'هذا البريد مسجّل بكلمة مرور. أدخل كلمة المرور لربط جوجل.';
  }

  @override
  String get editDisplayNameTitle => 'تعديل الاسم الظاهر';

  @override
  String get editUsernameTitle => 'تعديل اسم المستخدم';

  @override
  String get displayNameUpdated => 'تم تحديث الاسم الظاهر';

  @override
  String get usernameUpdated => 'تم تحديث اسم المستخدم';

  @override
  String get okAction => 'حسناً';

  @override
  String get countdownDays => 'يوم';

  @override
  String get countdownHours => 'ساعة';

  @override
  String get countdownMinutes => 'دقيقة';

  @override
  String get countdownSeconds => 'ثانية';

  @override
  String nextChangeDate(String date) {
    return 'يمكنك التغيير في $date';
  }

  @override
  String authErrorDisplayNameCooldown(String date) {
    return 'يمكنك تغيير الاسم الظاهر بدءًا من $date.';
  }

  @override
  String get syncStatusIdle => 'بانتظار المزامنة';

  @override
  String get syncStatusError => 'تعذّرت المزامنة';

  @override
  String get syncStatusThrottled => 'مزامنة مخففة';

  @override
  String get syncDiagnosticsTitle => 'تقرير المزامنة';

  @override
  String get syncDiagnosticsSummary => 'الملخص';

  @override
  String get syncDiagnosticsDay => 'اليوم';

  @override
  String get syncDiagnosticsState => 'الحالة';

  @override
  String get syncDiagnosticsReads => 'قراءات اليوم';

  @override
  String get syncDiagnosticsWrites => 'كتابات اليوم';

  @override
  String get syncDiagnosticsCollections => 'المجموعات (منذ البدء / اليوم)';

  @override
  String get syncDiagnosticsCursors => 'المؤشرات';

  @override
  String get syncDiagnosticsOutbox => 'حجم قائمة الانتظار';

  @override
  String get syncDiagnosticsListeners => 'المستمعون المتصلون';

  @override
  String get syncDiagnosticsLastFullRead => 'آخر قراءة كاملة';

  @override
  String get syncDiagnosticsSafetyValve => 'مرات تفعيل صمام الأمان';

  @override
  String get syncDiagnosticsNone => 'لا شيء';

  @override
  String get syncModeTitle => 'وضع المزامنة';

  @override
  String get syncModeSubtitle => 'اختر كيف تُزامن بيانات هذا الجهاز مع حسابك';

  @override
  String get syncModeOff => 'إيقاف المزامنة';

  @override
  String get syncModeOffHint =>
      'إيقاف الرفع والتنزيل والمستمعات مع بقاء بياناتك المحلية كما هي';

  @override
  String get syncModeInstant => 'فورية (الافتراضي)';

  @override
  String get syncModeInstantHint =>
      'تغييراتك تصل فوراً وتصل تغييرات الأجهزة الأخرى مباشرة';

  @override
  String get syncModeHourly => 'كل ساعة';

  @override
  String get syncModeSixHours => 'كل ٦ ساعات';

  @override
  String get syncModeDaily => 'كل يوم';

  @override
  String get syncModeChanged => 'تم تغيير وضع المزامنة';

  @override
  String get syncLastTimeTitle => 'آخر مزامنة ناجحة';

  @override
  String get syncNever => 'لم تتم بعد';

  @override
  String get syncPendingTitle => 'تغييرات معلّقة';

  @override
  String syncPendingCount(int count) {
    return '$count';
  }

  @override
  String get syncNowAction => 'مزامنة الآن';

  @override
  String get syncNowSuccess => 'تمت المزامنة بنجاح';

  @override
  String get syncNowFailed => 'تعذّرت المزامنة. تحقق من اتصالك وحاول مجددًا.';

  @override
  String get syncModeScheduledHint =>
      'التغييرات تُحفظ محلياً وتُرفع وتُنزّل في الوقت المحدد';

  @override
  String get authErrorPermissionDenied =>
      'تعذّر حفظ البيانات بسبب صلاحيات الحساب. حدّث التطبيق أو تحقق من إعدادات Firestore.';

  @override
  String get authErrorWrongPassword =>
      'كلمة المرور غير صحيحة. تحقق منها وحاول مجددًا.';

  @override
  String get authErrorExpiredLink =>
      'انتهت صلاحية الرابط أو تم استخدامه. اطلب رابطًا جديدًا.';

  @override
  String get completionContinue => 'متابعة';

  @override
  String get completionFinish => 'إنهاء';

  @override
  String get completionUsernameTitle => 'اختر اسم المستخدم';

  @override
  String get completionDisplayTitle => 'الاسم الظاهر';

  @override
  String get completionBirthTitle => 'تاريخ الميلاد';

  @override
  String get completionCountryTitle => 'الدولة';

  @override
  String get completionPhotoChange => 'تغيير الصورة';

  @override
  String get completionPhotoRemove => 'إزالة الصورة';

  @override
  String get completionSignOutConfirmTitle => 'تسجيل الخروج؟';

  @override
  String get completionSignOutConfirmBody =>
      'إذا خرجت الآن سيبقى حسابك ناقصًا، وسنطلب منك إكمال الملف عند الدخول مرة أخرى.';

  @override
  String get unlinkAction => 'إلغاء الربط';

  @override
  String unlinkProviderTitle(String provider) {
    return 'إلغاء ربط $provider؟';
  }

  @override
  String unlinkProviderBody(String provider) {
    return 'لن تتمكن بعد الآن من استخدام $provider للدخول إلى هذا الحساب.';
  }

  @override
  String get providerUnlinked => 'تم إلغاء ربط المزوّد';

  @override
  String get backToTopTooltip => 'العودة إلى الأعلى';

  @override
  String get settingsGroupWatch => 'المشاهدة';

  @override
  String get settingsGroupApp => 'التطبيق';

  @override
  String get settingsGroupOther => 'أخرى';

  @override
  String get settingsSectionPrivacy => 'الخصوصية والأمان';

  @override
  String get settingsSectionHelp => 'المساعدة';

  @override
  String get settingsHelpGuide => 'دليل الاستخدام';

  @override
  String get settingsHelpFaq => 'الأسئلة الشائعة';

  @override
  String get settingsHelpGuideHint => 'كيف تشاهد وتنزّل وتحفظ أعمالك';

  @override
  String get settingsReset => 'إعادة ضبط الإعدادات';

  @override
  String get settingsResetTitle => 'إعادة ضبط الإعدادات؟';

  @override
  String get settingsResetBody =>
      'ستعود خيارات المظهر واللغة والمشغّل والتنزيل والإشعارات إلى الافتراضي. تبقى مكتبتك وتنزيلاتك وحسابك كما هي.';

  @override
  String get settingsResetDone => 'أُعيد ضبط الإعدادات';

  @override
  String get helpContactTitle => 'تواصل معنا';

  @override
  String helpContactBody(Object email) {
    return 'لم تجد إجابة؟ راسلنا على $email.';
  }

  @override
  String get offlineStrip => 'لا يوجد اتصال بالإنترنت — نعرض المحتوى المحفوظ.';

  @override
  String get newBadge => 'جديد';

  @override
  String get playerLoading => 'جارٍ تحضير الحلقة…';

  @override
  String get playbackErrorOffline => 'لا يوجد اتصال بالإنترنت';

  @override
  String get playbackErrorNoLinks => 'لا توجد روابط متاحة لهذه الحلقة';

  @override
  String get playbackErrorGeo => 'هذه الحلقة غير متاحة في منطقتك';

  @override
  String get playbackErrorExpired => 'انتهت صلاحية الرابط، حاول مجددًا';

  @override
  String get playbackErrorDecode => 'تعذّر فك ترميز الفيديو';

  @override
  String get playbackErrorServer => 'تعذّر الاتصال بالسيرفر';

  @override
  String get serverSwitchFailed =>
      'تعذّر تشغيل السيرفر. تمت العودة إلى السيرفر السابق.';

  @override
  String get serversEmpty => 'لا توجد سيرفرات جاهزة الآن';

  @override
  String serverSwitched(Object server) {
    return 'تم التبديل إلى $server';
  }

  @override
  String get playbackStalled => 'توقّف التشغيل';

  @override
  String get playbackManualHint =>
      'اختر سيرفراً أو جودة أخرى من إعدادات المشغّل، ثم اضغط إعادة المحاولة.';

  @override
  String get moreTooltip => 'المزيد';

  @override
  String get episodesTooltip => 'الحلقات';

  @override
  String get rotationLockOn => 'قفل التدوير مفعّل';

  @override
  String get rotationLockOff => 'قفل التدوير متوقف';

  @override
  String get screenshotTooltip => 'لقطة شاشة';

  @override
  String get screenshotSaved => 'حُفظت اللقطة في معرض Anilord';

  @override
  String get screenshotFailed => 'تعذّر حفظ اللقطة';

  @override
  String get settingsSectionServer => 'السيرفر';

  @override
  String get settingsSectionAudio => 'الصوت';

  @override
  String get settingsSectionPicture => 'الصورة';

  @override
  String get settingsSectionOptions => 'خيارات';

  @override
  String get fallbackQuality => 'الجودة الاحتياطية';

  @override
  String get audioTracks => 'المسارات الصوتية';

  @override
  String get audioTrackDefault => 'المسار الافتراضي';

  @override
  String get loudnessNormalize => 'تطبيع الصوت';

  @override
  String get dialogueBoost => 'تقوية الحوار';

  @override
  String get aspectFit => 'ملاءمة';

  @override
  String get aspect169 => '16:9';

  @override
  String get aspect43 => '4:3';

  @override
  String get nightFilter => 'الفلتر الدافئ';

  @override
  String get skipOutro => 'تخطّي النهاية';

  @override
  String get lastEpisode => 'الحلقة الأخيرة';

  @override
  String nextCardStartsIn(int seconds) {
    return 'بعد $seconds ث';
  }

  @override
  String get episodesPanelTitle => 'الحلقات';

  @override
  String get jumpToEpisodeHint => 'رقم الحلقة';

  @override
  String seasonLabel(int number) {
    return 'الموسم $number';
  }

  @override
  String get allSeasons => 'كل المواسم';

  @override
  String get watchedStatus => 'تمت المشاهدة';

  @override
  String get watchingStatus => 'جارٍ المشاهدة';

  @override
  String get downloadedStatus => 'مُحمّلة';

  @override
  String get currentStatus => 'الحالية';

  @override
  String get playerNoSubtitles => 'لا توجد ترجمات متاحة';

  @override
  String get gestureDoubleTap => 'الضغط المزدوج للتقديم';

  @override
  String get gestureVertical => 'سحب الصوت والسطوع';

  @override
  String get gestureBoost => 'الضغط المطوّل للسرعة';

  @override
  String get gesturePinch => 'القرص للتكبير';

  @override
  String get backgroundAudio => 'متابعة الصوت في الخلفية';

  @override
  String playerEndsAt(String time) {
    return 'ينتهي $time';
  }

  @override
  String get pause => 'إيقاف مؤقت';

  @override
  String get voiceSearch => 'بحث صوتي';

  @override
  String get voicePermissionDenied =>
      'لم يتم منح إذن الميكروفون. افتح الإعدادات لتمكينه.';

  @override
  String get voiceOpenSettings => 'فتح الإعدادات';

  @override
  String get voiceNoSpeechService =>
      'التعرّف على الصوت غير متاح على هذا الجهاز.';

  @override
  String get voiceNoInternet => 'يلزم اتصال بالإنترنت لخدمة التعرّف على الصوت.';

  @override
  String get voiceRecognitionError => 'تعذّر التعرّف على الصوت. حاول مرة أخرى.';

  @override
  String get voiceBusy => 'محرك التعرّف مشغول. حاول لاحقاً.';

  @override
  String get voiceNoSpeechDetected => 'لم أسمع شيئاً، حاول مرة أخرى.';

  @override
  String get voiceInitializing => 'جارٍ التهيئة…';

  @override
  String get voiceListeningNow => 'تحدّث الآن';

  @override
  String get voiceProcessing => 'جارٍ المعالجة…';

  @override
  String get voiceListeningIndicator => 'جارٍ الاستماع…';

  @override
  String get voiceRetry => 'إعادة المحاولة';

  @override
  String get voiceContinue => 'متابعة';

  @override
  String get voiceClose => 'إغلاق';

  @override
  String get voiceStop => 'إنهاء';

  @override
  String get voiceCancel => 'إلغاء البحث الصوتي';

  @override
  String get voicePermissionRationale =>
      'يحتاج البحث الصوتي إلى الميكروفون لتحويل كلامك إلى نص. لا يُسجَّل شيء بعد انتهاء البحث.';

  @override
  String get voicePermanentlyDenied =>
      'إذن الميكروفون مرفوض. فعّله من إعدادات التطبيق ثم حاول مرة أخرى.';

  @override
  String get voiceNoLocales => 'لا توجد لغة تعرّف صوتي مثبتة على هذا الجهاز.';

  @override
  String get voiceLanguageTitle => 'لغة البحث الصوتي';

  @override
  String get voiceLanguageApp => 'لغة التطبيق';

  @override
  String get voiceLanguageMore => 'المزيد من اللغات';

  @override
  String get voiceLanguageSearch => 'ابحث عن لغة';

  @override
  String get voiceLanguageEmpty => 'لا توجد لغة مطابقة.';

  @override
  String get serverQualityGood => 'جيد';

  @override
  String get serverQualityMedium => 'متوسط';

  @override
  String get serverQualityWeak => 'ضعيف';

  @override
  String get serverQualityUnavailable => 'غير متاح';

  @override
  String get serverQualityUnmeasured => 'غير مُقاس';

  @override
  String get reportProblemTypePlayback => 'الحلقة لا تعمل';

  @override
  String get reportProblemTypeQuality => 'جودة سيئة';

  @override
  String get reportProblemTypeSubtitles => 'ترجمة خاطئة';

  @override
  String get reportProblemTypeAudioSync => 'الصوت غير متزامن';

  @override
  String get reportProblemTypeWrongInfo => 'معلومات خاطئة';

  @override
  String get reportProblemTypeOther => 'أخرى';

  @override
  String get reportProblemFailed =>
      'تعذّر إرسال البلاغ. تحقق من اتصالك وحاول مجددًا.';

  @override
  String get authErrorTransient => 'الخادم مشغول. حاول مجددًا.';

  @override
  String get profileUnknownTitle => 'جارٍ التحقق من حسابك…';

  @override
  String get profileUnknownBody =>
      'تعذّر قراءة ملفك الآن. سنعيد المحاولة تلقائيًا.';

  @override
  String get deletionResumeTitle => 'إكمال حذف الحساب';

  @override
  String get deletionResumeBody =>
      'بدأ حذف حسابك ولم يكتمل. أعد تسجيل الدخول لإكماله.';

  @override
  String toastLibraryAddedTo(String section) {
    return 'أُضيف إلى $section';
  }

  @override
  String get toastLibraryRemoved => 'أُزيل من المكتبة';

  @override
  String toastLibraryMoved(String section) {
    return 'نُقل إلى $section';
  }

  @override
  String get toastLibrarySaveFailed => 'تعذّر الحفظ في المكتبة';

  @override
  String get toastContinueRemoved => 'أُزيل من متابعة المشاهدة';

  @override
  String get toastTitleCopied => 'نُسخ الاسم';

  @override
  String get toastReportCopied => 'نُسخ التقرير';

  @override
  String get toastActionFailed => 'تعذّر الإتمام';

  @override
  String get toastGameAlreadyClaimed => 'استُلمت المكافأة مسبقاً';

  @override
  String get toastGameDailyLimit => 'بلغت الحد اليومي';

  @override
  String get toastGameTaskIncomplete => 'لم تكتمل المهمة';

  @override
  String get toastGameNotEnoughCoins => 'الرصيد غير كافٍ';

  @override
  String get toastGameUnavailable => 'المتجر غير متاح مؤقتاً';

  @override
  String get toastGameVerifyEmail => 'وثّق بريدك أولاً';

  @override
  String get toastReportSent => 'أُرسل البلاغ';

  @override
  String get toastReportFailed => 'تعذّر إرسال البلاغ';

  @override
  String get toastReportLimit => 'تجاوزت الحد اليومي (3 بلاغات)';

  @override
  String get toastReportSignIn => 'سجّل الدخول أولاً';

  @override
  String get toastDownloadStarted => 'بدأ التنزيل';

  @override
  String get toastDownloadDeleted => 'حُذف التنزيل';

  @override
  String get toastDownloadStartFailed => 'تعذّر بدء التنزيل';

  @override
  String get toastDownloadsPaused => 'أُوقفت التنزيلات مؤقتاً';

  @override
  String get toastSettingsReset => 'أُعيد ضبط الإعدادات';

  @override
  String toastCacheCleared(String size) {
    return 'حُرّر $size';
  }

  @override
  String get toastUpdateCheckFailed => 'تعذّر التحقق من التحديث';

  @override
  String get toastNotificationsBlocked => 'الإشعارات محظورة';

  @override
  String get toastAdultLocked => 'غير متاح لأقل من 18 سنة';

  @override
  String get toastDiagnosticsCleared => 'مُسح السجل';

  @override
  String get toastDiagnosticsEmpty => 'لا يوجد سجل بعد';

  @override
  String get toastDiagnosticsExportFailed => 'تعذّر تصدير السجل';

  @override
  String get toastSourceHealthEmpty => 'شغّل الفحص أولاً';

  @override
  String get toastNotificationRemoved => 'حُذف الإشعار';

  @override
  String get toastProfileUpdated => 'حُدّث الملف الشخصي';

  @override
  String get toastNameUpdated => 'حُدّث الاسم الظاهر';

  @override
  String get toastUsernameUpdated => 'حُدّث اسم المستخدم';

  @override
  String get toastPasswordUpdated => 'حُدّثت كلمة المرور';

  @override
  String get toastProviderLinked => 'رُبط الحساب';

  @override
  String get toastProviderUnlinked => 'أُزيل الربط';

  @override
  String get toastPhotoRemoved => 'أُزيلت الصورة';

  @override
  String get toastPhotoTooLarge => 'الصورة كبيرة جداً';

  @override
  String get toastAvatarPickFailed => 'تعذّر اختيار الصورة';

  @override
  String get toastAccountDeleted => 'حُذف الحساب';

  @override
  String get toastBirthDateLocked => 'تاريخ الميلاد محفوظ';

  @override
  String get toastCountryLocked => 'الدولة محفوظة';

  @override
  String get toastSyncModeUpdated => 'حُدّث وضع المزامنة';

  @override
  String get toastSyncFailed => 'تعذّرت المزامنة';

  @override
  String get toastSignOutPending => 'تعذر إرسال بعض التغييرات';

  @override
  String get toastSignedIn => 'سُجّل الدخول';

  @override
  String get toastSignInCancelled => 'أُلغي تسجيل الدخول';

  @override
  String get toastSessionEnded => 'انتهت الجلسة';

  @override
  String get toastEmailVerificationSent => 'أُرسل رابط التحقق';

  @override
  String get toastEmailVerified => 'تم التحقق من البريد';

  @override
  String get toastAuthWrongCredentials => 'بيانات الدخول غير صحيحة';

  @override
  String get toastAuthEmailInUse => 'تعذّر استخدام هذا البريد';

  @override
  String get toastAuthUsernameTaken => 'اسم المستخدم محجوز';

  @override
  String get toastAuthWeakPassword => 'كلمة المرور ضعيفة';

  @override
  String get toastAuthUserNotFound => 'بيانات الدخول غير صحيحة';

  @override
  String get toastAuthAgeRestricted => 'العمر أقل من المسموح';

  @override
  String get toastAuthSignInFailed => 'تعذّر تسجيل الدخول';

  @override
  String get toastAuthEmailNotVerified => 'تحقّق من بريدك أولاً';

  @override
  String get toastAuthMethodUnavailable => 'الطريقة غير متاحة';

  @override
  String get toastAuthAccountDisabled => 'الحساب موقوف';

  @override
  String get toastAuthSignInAgain => 'سجّل الدخول مجدداً';

  @override
  String get toastAuthEmailFirst => 'سجّل بالبريد أولاً';

  @override
  String toastAuthCooldown(String date) {
    return 'متاح بدءاً من $date';
  }

  @override
  String get toastAuthPlayServices => 'حدّث خدمات جوجل بلاي';

  @override
  String get toastFieldInvalidEmail => 'بريد غير صالح';

  @override
  String get toastFieldPasswordMismatch => 'كلمتا المرور مختلفتان';

  @override
  String get toastFieldDisplayName => 'أدخل الاسم الظاهر';

  @override
  String get toastFieldUsername => 'اسم المستخدم غير صالح';

  @override
  String get toastFieldBirthDate => 'اختر تاريخ الميلاد';

  @override
  String get toastFieldCountry => 'اختر الدولة';

  @override
  String get toastScreenshotSaved => 'حُفظت الصورة';

  @override
  String get toastScreenshotFailed => 'تعذّر حفظ الصورة';

  @override
  String get toastNoResults => 'لا توجد نتائج';

  @override
  String get toastErrorOffline => 'لا يوجد اتصال';

  @override
  String get toastErrorTimeout => 'انتهت المهلة';

  @override
  String get toastErrorSourceDown => 'المحتوى غير متاح';

  @override
  String get toastErrorPermission => 'لا توجد صلاحية';

  @override
  String get toastErrorQuota => 'تجاوزت الحد اليومي';

  @override
  String get toastErrorNotFound => 'غير موجود';

  @override
  String get toastErrorBusy => 'الخدمة مشغولة';

  @override
  String get toastErrorUnknown => 'تعذّر الإتمام';

  @override
  String get toastUpToDate => 'أنت على أحدث إصدار';

  @override
  String get toastChangelogEmpty => 'لا توجد ملاحظات';

  @override
  String get downloadNoLinks => 'لا توجد روابط متاحة لهذه الحلقة';

  @override
  String get downloadOffline => 'لا يوجد اتصال بالإنترنت';

  @override
  String get downloadPermissionNeeded =>
      'تعذّر بدء التنزيل؛ تحقّق من أذونات الإشعارات والبطارية';

  @override
  String get downloadSourceUnavailable => 'المصدر غير متاح الآن';

  @override
  String get downloadExists => 'هذه الحلقة قيد التنزيل بالفعل';

  @override
  String get downloadEpisodeNotFound => 'لم يُعثر على هذه الحلقة في العمل';

  @override
  String get downloadQualityUnavailable => 'الجودة المختارة غير متاحة';

  @override
  String get downloadWifiOnly => 'التنزيل عبر Wi-Fi فقط';

  @override
  String get downloadSourceDisabled => 'هذا المصدر معطّل أو أُزيل';

  @override
  String get downloadAdultHidden => 'هذا المحتوى مخفي بإعدادات المحتوى';

  @override
  String get downloadUnknown => 'تعذّر التنزيل';

  @override
  String toastDownloadActionFailed(String message) {
    return '$message';
  }

  @override
  String get continueOnMobileAction => 'متابعة عبر بيانات الجوال';

  @override
  String get toastDownloadPreparing => 'جارٍ التحضير';

  @override
  String didYouMean(String query) {
    return 'هل تقصد: $query؟';
  }

  @override
  String get downloadFastest => 'الأسرع';

  @override
  String get downloadRestartedChanged =>
      'تغيّر الملف على السيرفر، أُعيد التنزيل من البداية';

  @override
  String get settingsSmartDownload => 'التنزيل الذكي';

  @override
  String get settingsSmartDownloadFooter =>
      'ينزّل الحلقات الجديدة لأعمال «مكتبتي» فقط';

  @override
  String get guestViewOnly => 'المشاهدة متاحة كضيف.';

  @override
  String get settingsWhatsNew => 'ما الجديد';

  @override
  String get updateSectionTitle => 'التحديثات';

  @override
  String get updateRemindersToggle => 'تذكير بالتحديثات';

  @override
  String updateAvailableVersion(String version) {
    return 'الإصدار $version متاح';
  }

  @override
  String get updateAutoUpdate => 'التحديث التلقائي';

  @override
  String get updateAutoUpdateWifiOnly => 'التنزيل عبر الواي فاي فقط';

  @override
  String get updateNotesNew => 'جديد';

  @override
  String get updateNotesFixes => 'إصلاحات';

  @override
  String get updateResumeAction => 'استئناف';

  @override
  String get updateRetryAction => 'إعادة المحاولة';

  @override
  String get updateVerifying => 'جارٍ التحقق من التنزيل...';

  @override
  String get updateReadyNotificationTitle => 'التحديث جاهز للتثبيت';

  @override
  String updateDownloadReadyBody(String version) {
    return 'تم تنزيل أنيلورد $version وهو جاهز للتثبيت.';
  }

  @override
  String get updatePermissionNeeded => 'اسمح بتثبيت التطبيقات لإكمال التحديث.';

  @override
  String get updateInstallFailed =>
      'تعذّر التحقق من ملف التحديث. اضغط إعادة المحاولة لتنزيله من جديد.';

  @override
  String get updateChecking => 'جارٍ التحقق من التحديثات...';

  @override
  String get whatsNewTitle => 'ما الجديد';

  @override
  String get whatsNewTryNow => 'جرّبها الآن';

  @override
  String get whatsNewReleaseLog => 'سجل الإصدارات';

  @override
  String get whatsNewInstalled => 'المثبَّت';

  @override
  String get whatsNewNotifyTitle => 'إشعارات أذكى';

  @override
  String get whatsNewNotifyDesc =>
      'قنوات منفصلة للحلقات الجديدة ومكتبتي والتحديثات والتنزيل. إشعارات مكتبتي بغلاف كبير وأولوية أعلى.';

  @override
  String get whatsNewUpdateTitle => 'تحديثات داخل التطبيق';

  @override
  String get whatsNewUpdateDesc =>
      'نافذة التحديث تعرض الجديد والإصلاحات، وتنزّل في الخلفية وتتحقق من الملف وتثبّته بموافقتك.';

  @override
  String get whatsNewDownloadTitle => 'تنزيلات أكثر موثوقية';

  @override
  String get whatsNewDownloadDesc =>
      'التنزيل يستأنف بعد الإيقاف، ويظهر تقدمه في الإشعارات، ويتوقف بهدوء عند الإلغاء.';

  @override
  String get whatsNewWhatsNewTitle => 'ما الجديد وسجل الإصدارات';

  @override
  String get whatsNewWhatsNewDesc =>
      'اسحب بطاقات كل إصدار، وجرّب كل ميزة من بطاقتها، واقرأ السجل الكامل دون إنترنت.';

  @override
  String get whatsNewDismiss => 'ابدأ استخدام التطبيق';

  @override
  String get remindMe => 'ذكّرني';

  @override
  String get reminderSet => 'تم التذكير';

  @override
  String get movieSectionTitle => 'الفيلم';

  @override
  String get infoMovieDuration => 'مدة الفيلم';

  @override
  String durationHours(int hours, int minutes) {
    return '$hours س $minutes د';
  }

  @override
  String get downloadDownloaded => 'محمّلة';

  @override
  String get downloadWatched => 'تمت المشاهدة';

  @override
  String durationHoursOnly(int hours) {
    return '$hours س';
  }

  @override
  String get securitySection => 'الأمان';

  @override
  String get linkedAccountsSection => 'ربط الحسابات';

  @override
  String get consentAgreePrefix => 'أوافق على';

  @override
  String get consentTermsLink => 'الشروط والأحكام';

  @override
  String get consentAnd => 'و';

  @override
  String get consentPrivacyLink => 'سياسة الخصوصية';

  @override
  String get consentRequiredMessage =>
      'يجب الموافقة على الشروط وسياسة الخصوصية للمتابعة.';

  @override
  String get consentDialogTitle => 'الشروط والخصوصية';

  @override
  String get consentDialogBody =>
      'راجع الشروط والأحكام وسياسة الخصوصية للمتابعة.';

  @override
  String get consentAction => 'موافقة';

  @override
  String get consentSaveFailed => 'تعذر الحفظ. تحقق من اتصالك وحاول مرة أخرى.';

  @override
  String get syncCategoriesTitle => 'ما تتم مزامنته';

  @override
  String get syncToggleLibrary => 'المكتبة';

  @override
  String get syncToggleProgress => 'التقدم والحلقات المشاهدة';

  @override
  String get syncToggleStats => 'الإحصائيات';

  @override
  String get syncToggleSettings => 'الإعدادات';

  @override
  String get syncToggleSearch => 'سجل البحث';

  @override
  String get devicesTitle => 'أجهزتي';

  @override
  String get deviceThisDevice => 'هذا الجهاز';

  @override
  String get devicePlatformAndroid => 'Android';

  @override
  String get devicePlatformIos => 'iOS';

  @override
  String get devicePlatformOther => 'جهاز';

  @override
  String get deviceRenameTitle => 'إعادة تسمية الجهاز';

  @override
  String get deviceNameLabel => 'اسم الجهاز';

  @override
  String get deviceRenameEmpty => 'أدخل اسماً.';

  @override
  String get deviceOptionsDetails => 'التفاصيل';

  @override
  String get deviceDetailsTitle => 'تفاصيل الجهاز';

  @override
  String get deviceLabelName => 'الاسم';

  @override
  String get deviceLabelPlatform => 'النظام';

  @override
  String get deviceLabelVersion => 'إصدار التطبيق';

  @override
  String get deviceLabelLastActive => 'آخر نشاط';

  @override
  String get deviceLabelStatus => 'الحالة';

  @override
  String get deviceStatusActive => 'نشط';

  @override
  String get deviceStatusSignedOut => 'تم تسجيل الخروج';

  @override
  String get deviceSignOutTitle => 'تسجيل الخروج من الجهاز؟';

  @override
  String get deviceSignOutThisBody =>
      'سيتم تسجيل خروجك الآن ومسح بيانات الحساب من هذا الجهاز.';

  @override
  String get deviceSignOutOtherBody =>
      'سيسجل الجهاز الخروج عند أول اتصال بالإنترنت.';

  @override
  String get deviceSignOutOthers => 'تسجيل خروج كل الأجهزة الأخرى';

  @override
  String get deviceSignOutOthersTitle => 'تسجيل خروج الأجهزة الأخرى؟';

  @override
  String get deviceSignOutOthersBody =>
      'ستُطلب إعادة المصادقة. الأجهزة ذات الإصدارات القديمة قد لا تستجيب.';

  @override
  String get devicesEmpty => 'لا توجد أجهزة أخرى.';

  @override
  String get devicesLoadFailed => 'تعذر تحميل الأجهزة.';

  @override
  String get toastDeviceRenamed => 'تم تغيير اسم الجهاز';

  @override
  String get toastDeviceSignedOut => 'تم تسجيل خروج الجهاز';

  @override
  String get toastDeviceSignOutRequested => 'تم إرسال طلب تسجيل الخروج';

  @override
  String get dataManagementSection => 'إدارة البيانات';

  @override
  String get wipeDataTitle => 'مسح بيانات المشاهدة';

  @override
  String get wipeProgressLabel => 'السجل والتقدم';

  @override
  String get wipeLibraryLabel => 'المكتبة';

  @override
  String get wipeStatsLabel => 'الإحصائيات';

  @override
  String get wipeConfirmTitle => 'مسح البيانات المحددة؟';

  @override
  String get wipeConfirmAction => 'مسح';

  @override
  String get wipeListSeparator => '، ';

  @override
  String get toastWipeDone => 'تم مسح البيانات';

  @override
  String wipeConfirmBody(String what) {
    return 'سيُحذف من حسابك وجميع أجهزتك: $what. لا يمكن التراجع.';
  }

  @override
  String get publicAccountSection => 'الحساب العام';

  @override
  String get publicVisibleLabel => 'الظهور للعام';

  @override
  String get publicCoverLabel => 'صورة الغلاف';

  @override
  String get publicCoverAdd => 'إضافة غلاف';

  @override
  String get publicCoverChange => 'تغيير الغلاف';

  @override
  String get publicCoverRemove => 'حذف الغلاف';

  @override
  String get publicCoverTooLarge => 'تعذر ضغط صورة الغلاف';

  @override
  String get publicBioLabel => 'النبذة';

  @override
  String get publicBioTitle => 'تعديل النبذة';

  @override
  String get publicLibraryLabel => 'عرض مكتبتي';

  @override
  String get publicLibrarySectionsLabel => 'الأقسام المعروضة';

  @override
  String get publicLibraryAll => 'الكل';

  @override
  String get publicPreviewAction => 'معاينة صفحتي العامة';

  @override
  String get publicPageTitle => 'الحساب العام';

  @override
  String get publicPageClosed => 'هذه الصفحة العامة غير متاحة.';

  @override
  String get publicSignInRequired => 'سجّل الدخول لعرض الحسابات العامة.';

  @override
  String publicJoinedSince(String date) {
    return 'عضو منذ $date';
  }

  @override
  String get publicStatRank => 'الترتيب';

  @override
  String get publicStatEpisodes => 'الحلقات';

  @override
  String get publicStatHours => 'الساعات';

  @override
  String get publicTopGenres => 'أكثر التصنيفات';

  @override
  String get publicBadgesTitle => 'الأوسمة';

  @override
  String get publicWeeklyChampion => 'بطل الأسبوع';

  @override
  String get publicFavoritesTitle => 'المفضلة';

  @override
  String get publicFavoritesEmpty => 'لا توجد أعمال معروضة.';

  @override
  String get publicLeaderboardTitle => 'المتصدرين';

  @override
  String get leaderboardHoursTab => 'ساعات المشاهدة';

  @override
  String get leaderboardEpisodesTab => 'الحلقات';

  @override
  String get leaderboardWeekly => 'أسبوعي';

  @override
  String get leaderboardAllTime => 'كل الوقت';

  @override
  String leaderboardResetsIn(String time) {
    return 'يتجدد خلال $time';
  }

  @override
  String get leaderboardFewerThanTen => 'أقل من 10 مستخدمين في الترتيب.';

  @override
  String get leaderboardEmpty => 'لا يوجد متصدرون بعد.';

  @override
  String get leaderboardOffline => 'لا يوجد اتصال بالإنترنت.';

  @override
  String get leaderboardSignInRequired => 'سجّل الدخول لعرض المتصدرين.';

  @override
  String leaderboardRank(int rank) {
    return 'المركز $rank';
  }

  @override
  String get adminsPageTitle => 'المشرفون';

  @override
  String get adminsPageEmpty => 'لا يوجد مشرفون بعد';

  @override
  String get adminsPageFallbackName => 'مشرف';

  @override
  String get adminPanelTitle => 'لوحة الإدارة';

  @override
  String get adminBadgeTooltip => 'لوحة الإدارة';

  @override
  String get adminOnlyMessage => 'هذه الصفحة للإدارة فقط.';

  @override
  String get myReportsTitle => 'بلاغاتي';

  @override
  String get myReportsEmpty => 'لا توجد بلاغات';

  @override
  String get myReportsSignInRequired => 'سجّل الدخول لمتابعة بلاغاتك.';

  @override
  String reportTarget(String username) {
    return 'إلى @$username';
  }

  @override
  String get reportTypeLabel => 'النوع';

  @override
  String get reportTypeAccount => 'حسابي';

  @override
  String get reportTypeSync => 'المزامنة';

  @override
  String get reportTypeUnethical => 'محتوى أو تعامل غير أخلاقي من مستخدم آخر';

  @override
  String get reportTypeOther => 'أخرى';

  @override
  String get reportTextLabel => 'نص المشكلة';

  @override
  String get reportTextHint => 'اكتب المشكلة بالتفصيل…';

  @override
  String get reportReportedUserLabel => 'المستخدم المُبلَّغ عنه';

  @override
  String get reportUsernameHint => 'username@';

  @override
  String get reportUsernameChecking => 'جارٍ التحقق…';

  @override
  String get reportUsernameFound => 'المستخدم موجود';

  @override
  String get reportUsernameNotFound => 'لا يوجد مستخدم بهذا الاسم';

  @override
  String get reportAppVersionLabel => 'إصدار التطبيق';

  @override
  String get reportStartedSinceLabel => 'بدأت منذ';

  @override
  String get reportStartedFirstUse => 'أول استخدام';

  @override
  String get reportStartedShort => 'مدة قصيرة';

  @override
  String get reportStartedOther => 'أخرى';

  @override
  String get reportStartedDetailsLabel => 'اكتب المدة';

  @override
  String get reportStartedDetailsHint => 'مثال: ثلاثة أيام';

  @override
  String get reportReplyLabel => 'رد الإدارة';

  @override
  String get reportStatusNew => 'جديد';

  @override
  String get reportStatusReviewing => 'قيد المراجعة';

  @override
  String get reportStatusResolved => 'تم الحل';

  @override
  String get reportReplyNotificationTitle => 'رد على بلاغك';

  @override
  String get reportReplyNotificationBody => 'ردّ المشرف على بلاغك.';

  @override
  String get adminTabOverview => 'نظرة عامة';

  @override
  String get adminTabReports => 'البلاغات';

  @override
  String get adminTabUsers => 'المستخدمون';

  @override
  String get adminTabAudit => 'سجل الإجراءات';

  @override
  String get adminOverviewUsers => 'المستخدمون';

  @override
  String get adminOverviewNewUsers => 'الجدد هذا الأسبوع';

  @override
  String get adminOverviewOpenReports => 'البلاغات المفتوحة';

  @override
  String get adminNoReports => 'لا توجد بلاغات';

  @override
  String get adminReplyAction => 'رد';

  @override
  String get adminReplyTitle => 'الرد على المرسل';

  @override
  String get adminReplyHint => 'اكتب الرد…';

  @override
  String get adminReplySend => 'إرسال الرد';

  @override
  String get adminReportReporter => 'المرسل';

  @override
  String get adminUserSearchHint => 'ابحث باسم المستخدم';

  @override
  String get adminUserSearchEmpty => 'اكتب اسم مستخدم للبحث.';

  @override
  String get adminUserNoResults => 'لا يوجد مستخدمون';

  @override
  String get adminUserAdminCannotModerate => 'لا يمكن تطبيق الإجراءات على مشرف';

  @override
  String get adminActionHide => 'إخفاء من المتصدرين';

  @override
  String get adminActionShow => 'إظهار في المتصدرين';

  @override
  String get adminActionClearAvatar => 'حذف الصورة العامة';

  @override
  String get adminActionClearCover => 'حذف الغلاف';

  @override
  String get adminActionClearBio => 'حذف النبذة';

  @override
  String get adminActionBan => 'حظر';

  @override
  String get adminActionUnban => 'رفع الحظر';

  @override
  String get adminActionBanTitle => 'حظر المستخدم';

  @override
  String get adminActionBanReason => 'السبب';

  @override
  String get adminActionBanReasonHint => 'اكتب سبب الحظر…';

  @override
  String get adminActionBanDuration => 'المدة';

  @override
  String get adminBan1Day => 'يوم';

  @override
  String get adminBan7Days => '7 أيام';

  @override
  String get adminBan30Days => '30 يوم';

  @override
  String get adminBanPermanent => 'دائم';

  @override
  String get adminUserBanned => 'محظور';

  @override
  String get adminUserHidden => 'مخفي من المتصدرين';

  @override
  String get adminUserAvatarCleared => 'تم حذف الصورة العامة';

  @override
  String get adminUserBioCleared => 'تم حذف النبذة';

  @override
  String get adminUserCoverCleared => 'تم حذف الغلاف';

  @override
  String get adminAuditEmpty => 'لا توجد إجراءات بعد';

  @override
  String get adminAuditHide => 'أخفى من المتصدرين';

  @override
  String get adminAuditUnhide => 'أظهر في المتصدرين';

  @override
  String get adminAuditClearAvatar => 'حذف الصورة العامة';

  @override
  String get adminAuditClearBio => 'حذف النبذة';

  @override
  String get adminAuditClearCover => 'حذف الغلاف';

  @override
  String get adminAuditBan => 'حظر مستخدماً';

  @override
  String get adminAuditUnban => 'رفع الحظر';

  @override
  String get adminAuditReportStatus => 'غيّر حالة بلاغ';

  @override
  String get adminAuditReportReply => 'رد على بلاغ';

  @override
  String get bannedTitle => 'تم حظر حسابك';

  @override
  String get bannedReason => 'السبب';

  @override
  String get bannedDuration => 'المدة';

  @override
  String get bannedPermanent => 'دائم';

  @override
  String bannedUntil(String date) {
    return 'حتى $date';
  }

  @override
  String get bannedSignOut => 'تسجيل الخروج';

  @override
  String get postsTitle => 'الإعلانات';

  @override
  String get postsEmpty => 'لا توجد منشورات بعد';

  @override
  String get postShowMore => 'عرض المزيد';

  @override
  String get postPinned => 'مثبت';

  @override
  String get postPollEnded => 'انتهى التصويت';

  @override
  String get postPollHint => 'اختر إجابة واحدة';

  @override
  String postPollVotes(int count) {
    return '$count صوت';
  }

  @override
  String get postLike => 'إعجاب';

  @override
  String get postComments => 'التعليقات';

  @override
  String get postCommentsEmpty => 'لا توجد تعليقات';

  @override
  String get postCommentHint => 'اكتب تعليقاً…';

  @override
  String get postCommentSend => 'إرسال';

  @override
  String get postCommentBlocked => 'التعليق موقوف لحسابك.';

  @override
  String get postDeleteTitle => 'حذف المنشور';

  @override
  String get postDeleteBody => 'هل تريد حذف هذا المنشور نهائياً؟';

  @override
  String get commentDeleteTitle => 'حذف التعليق';

  @override
  String get commentDeleteBody => 'هل تريد حذف هذا التعليق؟';

  @override
  String get deleteAction => 'حذف';

  @override
  String get loadingLabel => 'جارٍ التحميل…';

  @override
  String get adminTabPosts => 'المنشورات';

  @override
  String get adminPostsCreate => 'منشور جديد';

  @override
  String get adminPostsEdit => 'تعديل المنشور';

  @override
  String get adminPostsEmpty => 'لا توجد منشورات';

  @override
  String get adminPostTypeLabel => 'نوع المنشور';

  @override
  String get adminPostTypeText => 'نص';

  @override
  String get adminPostTypeImage => 'صورة';

  @override
  String get adminPostTypePoll => 'تصويت';

  @override
  String get adminPostTextLabel => 'النص';

  @override
  String get adminPostTextHint => 'اكتب محتوى المنشور…';

  @override
  String get adminPostImageAdd => 'اختيار صورة';

  @override
  String get adminPostImageChange => 'تغيير الصورة';

  @override
  String get adminPostImageRemove => 'إزالة الصورة';

  @override
  String get adminPostImageHint => 'نص اختياري مع الصورة';

  @override
  String get adminPostPollOptionsLabel => 'خيارات التصويت';

  @override
  String adminPostPollOptionHint(String n) {
    return 'خيار $n';
  }

  @override
  String get adminPostAddOption => 'إضافة خيار';

  @override
  String get adminPostPollDuration => 'مدة التصويت';

  @override
  String get adminPostPollNoEnd => 'بدون نهاية';

  @override
  String get adminPostPoll1Day => 'يوم';

  @override
  String get adminPostPoll3Days => '3 أيام';

  @override
  String get adminPostPoll7Days => '7 أيام';

  @override
  String get adminPostNotifyUsers => 'إشعار المستخدمين';

  @override
  String get adminPostNotifyHint => 'يُرسل إشعاراً عند النشر عبر الفحص الدوري.';

  @override
  String get adminPostPreview => 'معاينة';

  @override
  String get adminPostHidePreview => 'إخفاء المعاينة';

  @override
  String get adminPostPublish => 'نشر';

  @override
  String get adminPostSave => 'حفظ التعديلات';

  @override
  String get adminPostPinned => 'مثبت';

  @override
  String get adminPostPin => 'تثبيت';

  @override
  String get adminPostUnpin => 'إلغاء التثبيت';

  @override
  String get adminPostDelete => 'حذف';

  @override
  String get adminPostPollResults => 'نتائج التصويت';

  @override
  String get adminPostCommentsManage => 'إدارة التعليقات';

  @override
  String get adminPostOtherAdmin => 'منشور مشرف آخر';

  @override
  String get adminNotifyPill => 'إشعار';

  @override
  String get adminUserCommentsBlocked => 'التعليق موقوف';

  @override
  String get adminActionBlockComments => 'منع التعليق';

  @override
  String get adminActionUnblockComments => 'إلغاء منع التعليق';

  @override
  String get adminAuditCreatePost => 'أنشأ منشوراً';

  @override
  String get adminAuditUpdatePost => 'عدّل منشوراً';

  @override
  String get adminAuditDeletePost => 'حذف منشوراً';

  @override
  String get adminAuditPinPost => 'ثبّت منشوراً';

  @override
  String get adminAuditUnpinPost => 'ألغى تثبيت منشور';

  @override
  String get adminAuditDeleteComment => 'حذف تعليقاً';

  @override
  String get adminAuditBlockComments => 'منع مستخدماً من التعليق';

  @override
  String get adminAuditUnblockComments => 'ألغى منع التعليق';

  @override
  String get adminAuditSetMinVersion => 'غيّر أقل إصدار مسموح';

  @override
  String get adminMinVersionTitle => 'التحديث الإجباري';

  @override
  String get adminMinVersionCurrent => 'أقل إصدار مسموح';

  @override
  String get adminMinVersionNone => 'لا يوجد حد أدنى';

  @override
  String get adminMinVersionChoose => 'اختيار الإصدار';

  @override
  String get adminMinVersionChooseTitle => 'أقل إصدار مسموح';

  @override
  String get adminMinVersionLatestHint =>
      'لا يمكن اختيار إصدار أحدث من آخر إصدار منشور.';

  @override
  String get adminMinVersionConfirmTitle => 'تأكيد أقل إصدار';

  @override
  String adminMinVersionConfirmBody(String version) {
    return 'سيُطلب من جميع المستخدمين بإصدار أقدم من $version التحديث فوراً.';
  }

  @override
  String get adminMinVersionConfirmBodyNone => 'سيُلغى حد التحديث الإجباري.';

  @override
  String postNotificationTitle(String author) {
    return 'منشور جديد من $author';
  }

  @override
  String get postNotificationBody => 'افتح الإعلانات لقراءة المنشور.';

  @override
  String get toastActionDone => 'تم';

  @override
  String get toastPostCommentBlocked => 'التعليق موقوف لحسابك';

  @override
  String get toastPostCommentTooFast => 'انتظر 30 ثانية قبل التعليق مرة أخرى';

  @override
  String get toastPostTextRequired => 'اكتب نص المنشور';

  @override
  String get toastPostImageRequired => 'اختر صورة للمنشور';

  @override
  String get toastPostPollInvalid => 'أضف خيارين إلى 4 خيارات غير فارغة';

  @override
  String get closeAction => 'إغلاق';

  @override
  String get badgeFeatured => 'مميز';

  @override
  String get badgeFeaturedDesc => 'وسام يمنحه الأدمن لأصحاب المحتوى المميز.';

  @override
  String get badgeSupporter => 'داعم';

  @override
  String get badgeSupporterDesc => 'وسام يمنحه الأدمن لداعمي التطبيق.';

  @override
  String get badgeAdminName => 'مشرف';

  @override
  String get badgeAdminDesc => 'حساب مشرف موثّق في التطبيق.';

  @override
  String get badgeWeeklyName => 'بطل الأسبوع';

  @override
  String get badgeWeeklyDesc => 'أكثر وقت مشاهدة في أسبوع.';

  @override
  String get badgesManageTitle => 'إدارة الأوسمة';

  @override
  String get badgeGrant => 'منح';

  @override
  String get badgeRevoke => 'سحب';

  @override
  String get toastBadgeGranted => 'أُضيف الوسام';

  @override
  String get toastBadgeRevoked => 'أُزيل الوسام';

  @override
  String get adminAuditGrantBadge => 'منح وساماً';

  @override
  String get adminAuditRevokeBadge => 'سحب وساماً';

  @override
  String get reportReasonLabel => 'السبب';

  @override
  String get reportReasonPhoto => 'صورة مسيئة';

  @override
  String get reportReasonCover => 'غلاف مسيء';

  @override
  String get reportReasonBio => 'نبذة مسيئة';

  @override
  String get reportReasonName => 'اسم مسيء';

  @override
  String get reportReasonOther => 'أخرى';

  @override
  String get reportAdminLabel => 'إرسال البلاغ إلى';

  @override
  String get reportUserAction => 'إبلاغ';

  @override
  String reportUserTitle(String username) {
    return 'الإبلاغ عن $username';
  }

  @override
  String get leaderboardSearchHint => 'ابحث عن @username';

  @override
  String get leaderboardSearchRecent => 'عمليات البحث الأخيرة';

  @override
  String get leaderboardSearchClear => 'مسح';

  @override
  String get leaderboardSearchNoResults => 'لا نتائج';

  @override
  String get leaderboardUpdated => 'تم التحديث';

  @override
  String get leaderboardCachedNotice => 'تعذّر التحديث، عرض نسخة محفوظة';

  @override
  String get leaderboardOpenStats => 'إحصائياتي';

  @override
  String publicCompatibility(String percent) {
    return 'التوافق $percent%';
  }

  @override
  String get publicCompatibilityTitle => 'نسبة التوافق';

  @override
  String get publicSharedWorks => 'الأعمال المشتركة';

  @override
  String get publicSharedWorksEmpty => 'لا توجد أعمال مشتركة';

  @override
  String get adminTabReplies => 'الردود الجاهزة';

  @override
  String get adminOverviewNewToday => 'جدد اليوم';

  @override
  String get adminOverviewActive => 'النشطون هذا الأسبوع';

  @override
  String get adminOverviewBanned => 'المحظورون';

  @override
  String get adminOverviewHidden => 'المخفيون';

  @override
  String get adminOverviewReportsByStatus => 'البلاغات حسب الحالة';

  @override
  String get adminOverviewReportsByType => 'البلاغات حسب النوع';

  @override
  String get adminOverviewNewUsersChart => 'المستخدمون الجدد';

  @override
  String get adminOverviewQuickActions => 'اختصارات سريعة';

  @override
  String get adminReportsAll => 'الكل';

  @override
  String get adminReportsFilterType => 'تصفية بالنوع';

  @override
  String get adminReportsSearchHint => 'بحث في البلاغات';

  @override
  String get adminReportDetailsTitle => 'تفاصيل البلاغ';

  @override
  String get adminReportFrom => 'المرسل';

  @override
  String get adminReportAbout => 'المبلَّغ عنه';

  @override
  String get adminReportAppVersion => 'الإصدار';

  @override
  String get adminReportAge => 'منذ';

  @override
  String get adminReportDate => 'التاريخ';

  @override
  String get adminReportReason => 'السبب';

  @override
  String get adminReportHistory => 'سجل الحالة';

  @override
  String get adminReportText => 'نص البلاغ';

  @override
  String get adminReportStartedSince => 'يستخدم التطبيق منذ';

  @override
  String get adminCannedRepliesTitle => 'الردود الجاهزة';

  @override
  String get adminCannedRepliesEmpty => 'لا توجد ردود جاهزة';

  @override
  String get adminCannedReplyAdd => 'إضافة رد';

  @override
  String get adminCannedReplyEdit => 'تعديل الرد';

  @override
  String get adminCannedReplyHint => 'اكتب نص الرد…';

  @override
  String get adminCannedReplySendOneTap => 'إرسال';

  @override
  String get adminCannedReplyDeleteTitle => 'حذف الرد';

  @override
  String get adminCannedReplyDeleteBody => 'هل تريد حذف هذا الرد؟';

  @override
  String get toastCannedReplySaved => 'حُفظ الرد';

  @override
  String get toastCannedReplyDeleted => 'حُذف الرد';

  @override
  String get adminUsersNew => 'جديد';

  @override
  String get adminUsersFilterBanned => 'محظور';

  @override
  String get adminUsersFilterHidden => 'مخفي';

  @override
  String get adminUsersFilterAdmin => 'أدمن';

  @override
  String get adminUsersLoadMore => 'المزيد';

  @override
  String get adminUserTitle => 'صفحة المستخدم';

  @override
  String get adminUserPublicData => 'البيانات العامة';

  @override
  String get adminUserStats => 'الإحصائيات';

  @override
  String get adminUserReports => 'البلاغات';

  @override
  String get adminUserAudit => 'تاريخ الإجراءات';

  @override
  String get adminUserBioEmpty => 'لا توجد نبذة';

  @override
  String get adminUserJoined => 'تاريخ الانضمام';

  @override
  String get adminUserActions => 'الإجراءات';

  @override
  String get adminUserNoReports => 'لا توجد بلاغات';

  @override
  String get adminUserNoAudit => 'لا توجد إجراءات';

  @override
  String get adminAuditFilterAdmin => 'كل المشرفين';

  @override
  String get adminAuditFilterType => 'كل الأنواع';

  @override
  String get adminConfirmActionTitle => 'تأكيد الإجراء';

  @override
  String get adminConfirmActionBody => 'هل تريد تنفيذ هذا الإجراء؟';

  @override
  String get adminConfirmAction => 'تأكيد';

  @override
  String get adminCommentsBlocked => 'التعليق موقوف';

  @override
  String get adminCommentsAllow => 'السماح بالتعليق';

  @override
  String get adminUserLink => 'عرض الصفحة العامة';
}
