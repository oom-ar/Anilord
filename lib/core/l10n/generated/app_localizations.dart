import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_ar.dart';
import 'app_localizations_en.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'generated/app_localizations.dart';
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
    Locale('ar'),
    Locale('en'),
  ];

  /// No description provided for @timeJustNow.
  ///
  /// In ar, this message translates to:
  /// **'الآن'**
  String get timeJustNow;

  /// No description provided for @timeMinuteAgo.
  ///
  /// In ar, this message translates to:
  /// **'{count, plural, =0{الآن} one{قبل دقيقة} two{قبل دقيقتين} few{قبل {count} دقائق} many{قبل {count} دقيقة} other{قبل {count} دقيقة}}'**
  String timeMinuteAgo(int count);

  /// No description provided for @timeHourAgo.
  ///
  /// In ar, this message translates to:
  /// **'{count, plural, =0{الآن} one{قبل ساعة} two{قبل ساعتين} few{قبل {count} ساعات} many{قبل {count} ساعة} other{قبل {count} ساعة}}'**
  String timeHourAgo(int count);

  /// No description provided for @timeYesterday.
  ///
  /// In ar, this message translates to:
  /// **'أمس'**
  String get timeYesterday;

  /// No description provided for @timeDayAgo.
  ///
  /// In ar, this message translates to:
  /// **'{count, plural, =0{اليوم} one{قبل يوم} two{قبل يومين} few{قبل {count} أيام} many{قبل {count} يومًا} other{قبل {count} يوم}}'**
  String timeDayAgo(int count);

  /// No description provided for @appName.
  ///
  /// In ar, this message translates to:
  /// **'Anilord'**
  String get appName;

  /// No description provided for @latestTab.
  ///
  /// In ar, this message translates to:
  /// **'الأحدث'**
  String get latestTab;

  /// No description provided for @exploreTab.
  ///
  /// In ar, this message translates to:
  /// **'استكشف'**
  String get exploreTab;

  /// No description provided for @libraryTab.
  ///
  /// In ar, this message translates to:
  /// **'مكتبتي'**
  String get libraryTab;

  /// No description provided for @settingsTab.
  ///
  /// In ar, this message translates to:
  /// **'الإعدادات'**
  String get settingsTab;

  /// No description provided for @errorNotFound.
  ///
  /// In ar, this message translates to:
  /// **'هذا المحتوى غير متوفر حاليًا.'**
  String get errorNotFound;

  /// No description provided for @errorUnexpected.
  ///
  /// In ar, this message translates to:
  /// **'حدث خطأ غير متوقع. حاول مجددًا.'**
  String get errorUnexpected;

  /// No description provided for @signInTitle.
  ///
  /// In ar, this message translates to:
  /// **'تسجيل الدخول'**
  String get signInTitle;

  /// No description provided for @registerTitle.
  ///
  /// In ar, this message translates to:
  /// **'إنشاء حساب'**
  String get registerTitle;

  /// No description provided for @completeProfileTitle.
  ///
  /// In ar, this message translates to:
  /// **'أكمل ملفك'**
  String get completeProfileTitle;

  /// No description provided for @forgotTitle.
  ///
  /// In ar, this message translates to:
  /// **'استعادة كلمة المرور'**
  String get forgotTitle;

  /// No description provided for @labelEmail.
  ///
  /// In ar, this message translates to:
  /// **'البريد الإلكتروني'**
  String get labelEmail;

  /// No description provided for @labelPassword.
  ///
  /// In ar, this message translates to:
  /// **'كلمة المرور'**
  String get labelPassword;

  /// No description provided for @labelDisplayName.
  ///
  /// In ar, this message translates to:
  /// **'الاسم الظاهر'**
  String get labelDisplayName;

  /// No description provided for @labelUsername.
  ///
  /// In ar, this message translates to:
  /// **'اسم المستخدم'**
  String get labelUsername;

  /// No description provided for @labelConfirmPassword.
  ///
  /// In ar, this message translates to:
  /// **'تأكيد كلمة المرور'**
  String get labelConfirmPassword;

  /// No description provided for @forgotPassword.
  ///
  /// In ar, this message translates to:
  /// **'نسيت كلمة المرور؟'**
  String get forgotPassword;

  /// No description provided for @forgotPasswordHint.
  ///
  /// In ar, this message translates to:
  /// **'كلمة المرور غير مطابقة — يمكنك إعادة تعيينها الآن برابط يصلك على بريدك.'**
  String get forgotPasswordHint;

  /// No description provided for @signInAction.
  ///
  /// In ar, this message translates to:
  /// **'دخول'**
  String get signInAction;

  /// No description provided for @registerAction.
  ///
  /// In ar, this message translates to:
  /// **'إنشاء الحساب'**
  String get registerAction;

  /// No description provided for @orDivider.
  ///
  /// In ar, this message translates to:
  /// **'أو'**
  String get orDivider;

  /// No description provided for @continueWithGoogle.
  ///
  /// In ar, this message translates to:
  /// **'المتابعة باستخدام Google'**
  String get continueWithGoogle;

  /// No description provided for @continueAsGuest.
  ///
  /// In ar, this message translates to:
  /// **'المتابعة كضيف'**
  String get continueAsGuest;

  /// No description provided for @noAccountPrompt.
  ///
  /// In ar, this message translates to:
  /// **'ليس لديك حساب؟ '**
  String get noAccountPrompt;

  /// No description provided for @noAccountAction.
  ///
  /// In ar, this message translates to:
  /// **'إنشاء حساب'**
  String get noAccountAction;

  /// No description provided for @haveAccountPrompt.
  ///
  /// In ar, this message translates to:
  /// **'لديك حساب؟ '**
  String get haveAccountPrompt;

  /// No description provided for @haveAccountAction.
  ///
  /// In ar, this message translates to:
  /// **'تسجيل الدخول'**
  String get haveAccountAction;

  /// No description provided for @sendResetAction.
  ///
  /// In ar, this message translates to:
  /// **'إرسال رابط الاستعادة'**
  String get sendResetAction;

  /// No description provided for @resetSent.
  ///
  /// In ar, this message translates to:
  /// **'أرسلنا رابط الاستعادة إلى بريدك.'**
  String get resetSent;

  /// No description provided for @backToSignIn.
  ///
  /// In ar, this message translates to:
  /// **'العودة لتسجيل الدخول'**
  String get backToSignIn;

  /// No description provided for @guestName.
  ///
  /// In ar, this message translates to:
  /// **'ضيف'**
  String get guestName;

  /// No description provided for @passwordVisibility.
  ///
  /// In ar, this message translates to:
  /// **'إظهار كلمة المرور أو إخفاؤها'**
  String get passwordVisibility;

  /// No description provided for @authBack.
  ///
  /// In ar, this message translates to:
  /// **'رجوع'**
  String get authBack;

  /// No description provided for @authEmailRequired.
  ///
  /// In ar, this message translates to:
  /// **'أدخل بريدك الإلكتروني.'**
  String get authEmailRequired;

  /// No description provided for @authEmailInvalid.
  ///
  /// In ar, this message translates to:
  /// **'صيغة البريد الإلكتروني غير صحيحة.'**
  String get authEmailInvalid;

  /// No description provided for @authPasswordRequired.
  ///
  /// In ar, this message translates to:
  /// **'أدخل كلمة المرور.'**
  String get authPasswordRequired;

  /// No description provided for @authPasswordTooShort.
  ///
  /// In ar, this message translates to:
  /// **'كلمة المرور قصيرة جدًا: ٦ أحرف على الأقل.'**
  String get authPasswordTooShort;

  /// No description provided for @authDisplayNameRequired.
  ///
  /// In ar, this message translates to:
  /// **'أدخل اسمًا ظاهرًا.'**
  String get authDisplayNameRequired;

  /// No description provided for @authUsernameRequired.
  ///
  /// In ar, this message translates to:
  /// **'أدخل اسم المستخدم.'**
  String get authUsernameRequired;

  /// No description provided for @authUsernameInvalid.
  ///
  /// In ar, this message translates to:
  /// **'٣–٢٠ حرفًا: أحرف صغيرة وأرقام ونقطة وشرطة سفلية.'**
  String get authUsernameInvalid;

  /// No description provided for @authPasswordMismatch.
  ///
  /// In ar, this message translates to:
  /// **'كلمتا المرور غير متطابقتين.'**
  String get authPasswordMismatch;

  /// No description provided for @passwordRuleLength.
  ///
  /// In ar, this message translates to:
  /// **'٨ أحرف أو أكثر'**
  String get passwordRuleLength;

  /// No description provided for @passwordRuleLetter.
  ///
  /// In ar, this message translates to:
  /// **'حرف'**
  String get passwordRuleLetter;

  /// No description provided for @passwordRuleNumber.
  ///
  /// In ar, this message translates to:
  /// **'رقم'**
  String get passwordRuleNumber;

  /// No description provided for @passwordRuleSymbol.
  ///
  /// In ar, this message translates to:
  /// **'رمز'**
  String get passwordRuleSymbol;

  /// No description provided for @authErrorInvalidCredentials.
  ///
  /// In ar, this message translates to:
  /// **'البريد الإلكتروني أو كلمة المرور غير صحيحة.'**
  String get authErrorInvalidCredentials;

  /// No description provided for @authErrorEmailInUse.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر استخدام هذا البريد لإنشاء حساب. جرّب تسجيل الدخول أو استخدم بريدًا آخر.'**
  String get authErrorEmailInUse;

  /// No description provided for @authEmailInUseSignIn.
  ///
  /// In ar, this message translates to:
  /// **'هذا البريد غير متاح لحساب جديد. إن كان لديك حساب فسجّل الدخول به.'**
  String get authEmailInUseSignIn;

  /// No description provided for @emailChangeTaken.
  ///
  /// In ar, this message translates to:
  /// **'هذا البريد غير متاح. اختر بريدًا آخر.'**
  String get emailChangeTaken;

  /// No description provided for @registerEmailInUseResumeTitle.
  ///
  /// In ar, this message translates to:
  /// **'لإكمال حسابك؟'**
  String get registerEmailInUseResumeTitle;

  /// No description provided for @registerEmailInUseResumeBody.
  ///
  /// In ar, this message translates to:
  /// **'إذا بدأت تسجيلًا سابقًا بالبريد نفسه، سجّل الدخول بالبريد وكلمة المرور لإكمال الخطوات المتبقية.'**
  String get registerEmailInUseResumeBody;

  /// No description provided for @registerResumeAction.
  ///
  /// In ar, this message translates to:
  /// **'سجّل دخولك لإكماله'**
  String get registerResumeAction;

  /// No description provided for @authErrorUsernameTaken.
  ///
  /// In ar, this message translates to:
  /// **'اسم المستخدم هذا محجوز.'**
  String get authErrorUsernameTaken;

  /// No description provided for @usernameChecking.
  ///
  /// In ar, this message translates to:
  /// **'جارٍ التحقق…'**
  String get usernameChecking;

  /// No description provided for @usernameAvailable.
  ///
  /// In ar, this message translates to:
  /// **'متوفر'**
  String get usernameAvailable;

  /// No description provided for @usernameTaken.
  ///
  /// In ar, this message translates to:
  /// **'مأخوذ'**
  String get usernameTaken;

  /// No description provided for @authErrorWeakPassword.
  ///
  /// In ar, this message translates to:
  /// **'اختر كلمة مرور أقوى: ٦ أحرف على الأقل.'**
  String get authErrorWeakPassword;

  /// No description provided for @authErrorNetwork.
  ///
  /// In ar, this message translates to:
  /// **'تعذر الاتصال. تحقق من اتصالك وحاول مجددًا.'**
  String get authErrorNetwork;

  /// No description provided for @authErrorUserNotFound.
  ///
  /// In ar, this message translates to:
  /// **'البريد الإلكتروني أو كلمة المرور غير صحيحة.'**
  String get authErrorUserNotFound;

  /// No description provided for @authErrorUnknown.
  ///
  /// In ar, this message translates to:
  /// **'حدث خطأ غير متوقع. حاول مجددًا.'**
  String get authErrorUnknown;

  /// No description provided for @latestEpisodesSection.
  ///
  /// In ar, this message translates to:
  /// **'أحدث الحلقات'**
  String get latestEpisodesSection;

  /// No description provided for @heroWatchNow.
  ///
  /// In ar, this message translates to:
  /// **'شاهد الآن'**
  String get heroWatchNow;

  /// No description provided for @episodeBadge.
  ///
  /// In ar, this message translates to:
  /// **'الحلقة {number}'**
  String episodeBadge(int number);

  /// No description provided for @statusOngoing.
  ///
  /// In ar, this message translates to:
  /// **'مستمر'**
  String get statusOngoing;

  /// No description provided for @statusCompleted.
  ///
  /// In ar, this message translates to:
  /// **'مكتمل'**
  String get statusCompleted;

  /// No description provided for @statusUpcoming.
  ///
  /// In ar, this message translates to:
  /// **'قريباً'**
  String get statusUpcoming;

  /// No description provided for @statusPaused.
  ///
  /// In ar, this message translates to:
  /// **'متوقف'**
  String get statusPaused;

  /// No description provided for @emptyLatest.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد حلقات جديدة الآن.'**
  String get emptyLatest;

  /// No description provided for @errorLoad.
  ///
  /// In ar, this message translates to:
  /// **'تعذر تحميل المحتوى.'**
  String get errorLoad;

  /// No description provided for @unexpectedError.
  ///
  /// In ar, this message translates to:
  /// **'حدث خطأ غير متوقع'**
  String get unexpectedError;

  /// No description provided for @retry.
  ///
  /// In ar, this message translates to:
  /// **'إعادة المحاولة'**
  String get retry;

  /// No description provided for @searchHint.
  ///
  /// In ar, this message translates to:
  /// **'ابحث عن أنمي'**
  String get searchHint;

  /// No description provided for @clearSearch.
  ///
  /// In ar, this message translates to:
  /// **'مسح البحث'**
  String get clearSearch;

  /// No description provided for @openFilters.
  ///
  /// In ar, this message translates to:
  /// **'الفلاتر'**
  String get openFilters;

  /// No description provided for @filtersActive.
  ///
  /// In ar, this message translates to:
  /// **'{count} فلاتر نشطة'**
  String filtersActive(int count);

  /// No description provided for @suggestionsTitle.
  ///
  /// In ar, this message translates to:
  /// **'مقترحات'**
  String get suggestionsTitle;

  /// No description provided for @emptySuggestions.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد اقتراحات الآن.'**
  String get emptySuggestions;

  /// No description provided for @emptySearch.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد نتائج مطابقة.'**
  String get emptySearch;

  /// No description provided for @detailsNoEpisodes.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد حلقات متاحة بعد.'**
  String get detailsNoEpisodes;

  /// No description provided for @clearAll.
  ///
  /// In ar, this message translates to:
  /// **'مسح الكل'**
  String get clearAll;

  /// No description provided for @filterGenres.
  ///
  /// In ar, this message translates to:
  /// **'التصنيفات'**
  String get filterGenres;

  /// No description provided for @filterStatus.
  ///
  /// In ar, this message translates to:
  /// **'الحالة'**
  String get filterStatus;

  /// No description provided for @filterType.
  ///
  /// In ar, this message translates to:
  /// **'النوع'**
  String get filterType;

  /// No description provided for @filterYear.
  ///
  /// In ar, this message translates to:
  /// **'سنة الإصدار'**
  String get filterYear;

  /// No description provided for @filterSort.
  ///
  /// In ar, this message translates to:
  /// **'الترتيب'**
  String get filterSort;

  /// No description provided for @filterAll.
  ///
  /// In ar, this message translates to:
  /// **'الكل'**
  String get filterAll;

  /// No description provided for @typeTv.
  ///
  /// In ar, this message translates to:
  /// **'مسلسل'**
  String get typeTv;

  /// No description provided for @typeMovie.
  ///
  /// In ar, this message translates to:
  /// **'فيلم'**
  String get typeMovie;

  /// No description provided for @typeOva.
  ///
  /// In ar, this message translates to:
  /// **'أوفا'**
  String get typeOva;

  /// No description provided for @typeOna.
  ///
  /// In ar, this message translates to:
  /// **'ONA'**
  String get typeOna;

  /// No description provided for @typeSpecial.
  ///
  /// In ar, this message translates to:
  /// **'حلقة خاصة'**
  String get typeSpecial;

  /// No description provided for @sortNewest.
  ///
  /// In ar, this message translates to:
  /// **'الأحدث'**
  String get sortNewest;

  /// No description provided for @sortTopRated.
  ///
  /// In ar, this message translates to:
  /// **'الأعلى تقييماً'**
  String get sortTopRated;

  /// No description provided for @sortAlphabetical.
  ///
  /// In ar, this message translates to:
  /// **'أبجدياً'**
  String get sortAlphabetical;

  /// No description provided for @filtersReset.
  ///
  /// In ar, this message translates to:
  /// **'إعادة تعيين'**
  String get filtersReset;

  /// No description provided for @filtersApply.
  ///
  /// In ar, this message translates to:
  /// **'تطبيق'**
  String get filtersApply;

  /// No description provided for @backLabel.
  ///
  /// In ar, this message translates to:
  /// **'رجوع'**
  String get backLabel;

  /// No description provided for @shareAction.
  ///
  /// In ar, this message translates to:
  /// **'مشاركة'**
  String get shareAction;

  /// No description provided for @shareText.
  ///
  /// In ar, this message translates to:
  /// **'شاهد {title} على Anilord'**
  String shareText(String title);

  /// No description provided for @watchNow.
  ///
  /// In ar, this message translates to:
  /// **'شاهد الآن'**
  String get watchNow;

  /// No description provided for @shareCardWatch.
  ///
  /// In ar, this message translates to:
  /// **'شاهد الآن على Anilord'**
  String get shareCardWatch;

  /// No description provided for @shareCardRating.
  ///
  /// In ar, this message translates to:
  /// **'التقييم {value}'**
  String shareCardRating(String value);

  /// No description provided for @continueWatching.
  ///
  /// In ar, this message translates to:
  /// **'تابع الحلقة {number}'**
  String continueWatching(int number);

  /// No description provided for @episodeCountLabel.
  ///
  /// In ar, this message translates to:
  /// **'{count} حلقة'**
  String episodeCountLabel(int count);

  /// No description provided for @episodesTitle.
  ///
  /// In ar, this message translates to:
  /// **'الحلقات ({count})'**
  String episodesTitle(int count);

  /// No description provided for @episodeSort.
  ///
  /// In ar, this message translates to:
  /// **'ترتيب الحلقات'**
  String get episodeSort;

  /// No description provided for @infoStudio.
  ///
  /// In ar, this message translates to:
  /// **'الاستوديو'**
  String get infoStudio;

  /// No description provided for @infoSeason.
  ///
  /// In ar, this message translates to:
  /// **'الموسم'**
  String get infoSeason;

  /// No description provided for @infoEpisodeDuration.
  ///
  /// In ar, this message translates to:
  /// **'مدة الحلقة'**
  String get infoEpisodeDuration;

  /// No description provided for @durationMinutes.
  ///
  /// In ar, this message translates to:
  /// **'{minutes} د'**
  String durationMinutes(int minutes);

  /// No description provided for @showMore.
  ///
  /// In ar, this message translates to:
  /// **'عرض المزيد'**
  String get showMore;

  /// No description provided for @showLess.
  ///
  /// In ar, this message translates to:
  /// **'عرض أقل'**
  String get showLess;

  /// No description provided for @markWatched.
  ///
  /// In ar, this message translates to:
  /// **'تعليم كمُشاهدة'**
  String get markWatched;

  /// No description provided for @markUnwatched.
  ///
  /// In ar, this message translates to:
  /// **'تعليم كغير مُشاهدة'**
  String get markUnwatched;

  /// No description provided for @relatedTitle.
  ///
  /// In ar, this message translates to:
  /// **'قد يعجبك أيضاً'**
  String get relatedTitle;

  /// No description provided for @sectionWatching.
  ///
  /// In ar, this message translates to:
  /// **'أُشاهده'**
  String get sectionWatching;

  /// No description provided for @sectionLater.
  ///
  /// In ar, this message translates to:
  /// **'لاحقاً'**
  String get sectionLater;

  /// No description provided for @sectionCompleted.
  ///
  /// In ar, this message translates to:
  /// **'مكتمل'**
  String get sectionCompleted;

  /// No description provided for @sectionSoon.
  ///
  /// In ar, this message translates to:
  /// **'سأشاهده قريباً'**
  String get sectionSoon;

  /// No description provided for @emptySection.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد أعمال في {section}'**
  String emptySection(String section);

  /// No description provided for @lastWatchedEpisode.
  ///
  /// In ar, this message translates to:
  /// **'آخر مشاهدة: الحلقة {number}'**
  String lastWatchedEpisode(int number);

  /// No description provided for @librarySheetTitle.
  ///
  /// In ar, this message translates to:
  /// **'إضافة إلى المكتبة'**
  String get librarySheetTitle;

  /// No description provided for @removeFromLibrary.
  ///
  /// In ar, this message translates to:
  /// **'إزالة من المكتبة'**
  String get removeFromLibrary;

  /// No description provided for @libraryAddedTo.
  ///
  /// In ar, this message translates to:
  /// **'أُضيف إلى {section}'**
  String libraryAddedTo(String section);

  /// No description provided for @libraryRemoved.
  ///
  /// In ar, this message translates to:
  /// **'أُزيل من المكتبة'**
  String get libraryRemoved;

  /// No description provided for @undo.
  ///
  /// In ar, this message translates to:
  /// **'تراجع'**
  String get undo;

  /// No description provided for @playbackFailed.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر تشغيل هذه الحلقة'**
  String get playbackFailed;

  /// No description provided for @play.
  ///
  /// In ar, this message translates to:
  /// **'تشغيل'**
  String get play;

  /// No description provided for @cancel.
  ///
  /// In ar, this message translates to:
  /// **'إلغاء'**
  String get cancel;

  /// No description provided for @nextEpisodeTitle.
  ///
  /// In ar, this message translates to:
  /// **'الحلقة التالية'**
  String get nextEpisodeTitle;

  /// No description provided for @previousEpisode.
  ///
  /// In ar, this message translates to:
  /// **'الحلقة السابقة'**
  String get previousEpisode;

  /// No description provided for @nextEpisode.
  ///
  /// In ar, this message translates to:
  /// **'الحلقة التالية'**
  String get nextEpisode;

  /// No description provided for @skipIntro.
  ///
  /// In ar, this message translates to:
  /// **'تخطّي المقدمة'**
  String get skipIntro;

  /// No description provided for @resumeFrom.
  ///
  /// In ar, this message translates to:
  /// **'استئناف من {time}'**
  String resumeFrom(Object time);

  /// No description provided for @playFromStart.
  ///
  /// In ar, this message translates to:
  /// **'من البداية'**
  String get playFromStart;

  /// No description provided for @serverLabel.
  ///
  /// In ar, this message translates to:
  /// **'سيرفر {number}'**
  String serverLabel(Object number);

  /// No description provided for @qualityTitle.
  ///
  /// In ar, this message translates to:
  /// **'الجودة'**
  String get qualityTitle;

  /// No description provided for @qualityAuto.
  ///
  /// In ar, this message translates to:
  /// **'تلقائي'**
  String get qualityAuto;

  /// No description provided for @speedTitle.
  ///
  /// In ar, this message translates to:
  /// **'السرعة'**
  String get speedTitle;

  /// No description provided for @subtitlesTitle.
  ///
  /// In ar, this message translates to:
  /// **'الترجمة'**
  String get subtitlesTitle;

  /// No description provided for @subtitlesOff.
  ///
  /// In ar, this message translates to:
  /// **'إيقاف'**
  String get subtitlesOff;

  /// No description provided for @subtitleSize.
  ///
  /// In ar, this message translates to:
  /// **'حجم الترجمة'**
  String get subtitleSize;

  /// No description provided for @subtitleSizeSmall.
  ///
  /// In ar, this message translates to:
  /// **'صغير'**
  String get subtitleSizeSmall;

  /// No description provided for @subtitleSizeMedium.
  ///
  /// In ar, this message translates to:
  /// **'متوسط'**
  String get subtitleSizeMedium;

  /// No description provided for @subtitleSizeLarge.
  ///
  /// In ar, this message translates to:
  /// **'كبير'**
  String get subtitleSizeLarge;

  /// No description provided for @subtitleColor.
  ///
  /// In ar, this message translates to:
  /// **'لون الترجمة'**
  String get subtitleColor;

  /// No description provided for @subtitleBackground.
  ///
  /// In ar, this message translates to:
  /// **'خلفية الترجمة'**
  String get subtitleBackground;

  /// No description provided for @sleepTimerTitle.
  ///
  /// In ar, this message translates to:
  /// **'مؤقت النوم'**
  String get sleepTimerTitle;

  /// No description provided for @sleepOff.
  ///
  /// In ar, this message translates to:
  /// **'إيقاف'**
  String get sleepOff;

  /// No description provided for @sleepMinutes.
  ///
  /// In ar, this message translates to:
  /// **'بعد {minutes} دقيقة'**
  String sleepMinutes(Object minutes);

  /// No description provided for @sleepEndOfEpisode.
  ///
  /// In ar, this message translates to:
  /// **'نهاية الحلقة'**
  String get sleepEndOfEpisode;

  /// No description provided for @sleepActiveTooltip.
  ///
  /// In ar, this message translates to:
  /// **'مؤقت النوم مفعّل'**
  String get sleepActiveTooltip;

  /// No description provided for @lockTooltip.
  ///
  /// In ar, this message translates to:
  /// **'قفل الشاشة'**
  String get lockTooltip;

  /// No description provided for @unlockTooltip.
  ///
  /// In ar, this message translates to:
  /// **'فتح الشاشة'**
  String get unlockTooltip;

  /// No description provided for @settingsTooltip.
  ///
  /// In ar, this message translates to:
  /// **'الإعدادات'**
  String get settingsTooltip;

  /// No description provided for @serversTooltip.
  ///
  /// In ar, this message translates to:
  /// **'السيرفرات'**
  String get serversTooltip;

  /// No description provided for @pipTooltip.
  ///
  /// In ar, this message translates to:
  /// **'صورة داخل صورة'**
  String get pipTooltip;

  /// No description provided for @aspectTooltip.
  ///
  /// In ar, this message translates to:
  /// **'نسبة العرض'**
  String get aspectTooltip;

  /// No description provided for @fitContain.
  ///
  /// In ar, this message translates to:
  /// **'ملء الشاشة'**
  String get fitContain;

  /// No description provided for @fitCover.
  ///
  /// In ar, this message translates to:
  /// **'تغطية'**
  String get fitCover;

  /// No description provided for @fitStretch.
  ///
  /// In ar, this message translates to:
  /// **'تمديد'**
  String get fitStretch;

  /// No description provided for @seekBackSeconds.
  ///
  /// In ar, this message translates to:
  /// **'رجوع {seconds} ثانية'**
  String seekBackSeconds(Object seconds);

  /// No description provided for @seekForwardSeconds.
  ///
  /// In ar, this message translates to:
  /// **'تقديم {seconds} ثانية'**
  String seekForwardSeconds(Object seconds);

  /// No description provided for @settingsSectionAppearance.
  ///
  /// In ar, this message translates to:
  /// **'الظهور والعرض'**
  String get settingsSectionAppearance;

  /// No description provided for @settingsSectionContent.
  ///
  /// In ar, this message translates to:
  /// **'المحتوى'**
  String get settingsSectionContent;

  /// No description provided for @googleCancelledToast.
  ///
  /// In ar, this message translates to:
  /// **'تم إلغاء تسجيل الدخول بجوجل'**
  String get googleCancelledToast;

  /// No description provided for @googleSignedIn.
  ///
  /// In ar, this message translates to:
  /// **'تم تسجيل الدخول'**
  String get googleSignedIn;

  /// No description provided for @contentBlockedTitle.
  ///
  /// In ar, this message translates to:
  /// **'هذا المحتوى محجوب'**
  String get contentBlockedTitle;

  /// No description provided for @contentBlockedBody.
  ///
  /// In ar, this message translates to:
  /// **'هو محجوب بسبب إعداد المحتوى +18.'**
  String get contentBlockedBody;

  /// No description provided for @adultContentTitle.
  ///
  /// In ar, this message translates to:
  /// **'المحتوى +18'**
  String get adultContentTitle;

  /// No description provided for @adultContentHint.
  ///
  /// In ar, this message translates to:
  /// **'غير متاح لأقل من 18 سنة'**
  String get adultContentHint;

  /// No description provided for @adultLockedToast.
  ///
  /// In ar, this message translates to:
  /// **'غير متاح لأقل من 18 سنة'**
  String get adultLockedToast;

  /// No description provided for @adultConfirmTitle.
  ///
  /// In ar, this message translates to:
  /// **'إظهار المحتوى +18؟'**
  String get adultConfirmTitle;

  /// No description provided for @adultConfirmBody.
  ///
  /// In ar, this message translates to:
  /// **'سيظهر هذا المحتوى في كل شاشات التطبيق. يمكنك إخفاؤه في أي وقت.'**
  String get adultConfirmBody;

  /// No description provided for @settingsSectionPlayer.
  ///
  /// In ar, this message translates to:
  /// **'المشغل'**
  String get settingsSectionPlayer;

  /// No description provided for @settingsSectionDownloads.
  ///
  /// In ar, this message translates to:
  /// **'التنزيل والتخزين'**
  String get settingsSectionDownloads;

  /// No description provided for @settingsSectionNotifications.
  ///
  /// In ar, this message translates to:
  /// **'الإشعارات'**
  String get settingsSectionNotifications;

  /// No description provided for @randomAnimeAction.
  ///
  /// In ar, this message translates to:
  /// **'عرض أنمي عشوائي'**
  String get randomAnimeAction;

  /// No description provided for @dataSaverTitle.
  ///
  /// In ar, this message translates to:
  /// **'توفير البيانات'**
  String get dataSaverTitle;

  /// No description provided for @dataSaverOff.
  ///
  /// In ar, this message translates to:
  /// **'إيقاف'**
  String get dataSaverOff;

  /// No description provided for @dataSaverMobile.
  ///
  /// In ar, this message translates to:
  /// **'عند استخدام بيانات الهاتف فقط'**
  String get dataSaverMobile;

  /// No description provided for @dataSaverAlways.
  ///
  /// In ar, this message translates to:
  /// **'دائمًا'**
  String get dataSaverAlways;

  /// No description provided for @detailsAction.
  ///
  /// In ar, this message translates to:
  /// **'التفاصيل'**
  String get detailsAction;

  /// No description provided for @addToLibrary.
  ///
  /// In ar, this message translates to:
  /// **'إضافة للمكتبة'**
  String get addToLibrary;

  /// No description provided for @copyTitleAction.
  ///
  /// In ar, this message translates to:
  /// **'نسخ الاسم'**
  String get copyTitleAction;

  /// No description provided for @selectAction.
  ///
  /// In ar, this message translates to:
  /// **'تحديد'**
  String get selectAction;

  /// No description provided for @selectAll.
  ///
  /// In ar, this message translates to:
  /// **'تحديد الكل'**
  String get selectAll;

  /// No description provided for @stepOf.
  ///
  /// In ar, this message translates to:
  /// **'الخطوة {current} من {total}'**
  String stepOf(int current, int total);

  /// No description provided for @selectionCount.
  ///
  /// In ar, this message translates to:
  /// **'{count, plural, zero{لا شيء محدد} one{عنصر واحد محدد} two{عنصران محددان} few{{count} عناصر محددة} many{{count} عنصرًا محددًا} other{{count} عنصر محدد}}'**
  String selectionCount(int count);

  /// No description provided for @deleteSelectedTitle.
  ///
  /// In ar, this message translates to:
  /// **'حذف الحلقات المحددة؟'**
  String get deleteSelectedTitle;

  /// No description provided for @deleteSelectedBody.
  ///
  /// In ar, this message translates to:
  /// **'{count, plural, zero{لن يُحذف شيء.} one{ستُحذف حلقة واحدة من هذا الجهاز.} two{ستُحذف حلقتان من هذا الجهاز.} few{ستُحذف {count} حلقات من هذا الجهاز.} many{سيُحذف {count} حلقة من هذا الجهاز.} other{سيُحذف {count} حلقة من هذا الجهاز.}}'**
  String deleteSelectedBody(int count);

  /// No description provided for @libraryMoved.
  ///
  /// In ar, this message translates to:
  /// **'نُقل إلى {section}'**
  String libraryMoved(String section);

  /// No description provided for @moveToSection.
  ///
  /// In ar, this message translates to:
  /// **'نقل إلى قسم آخر'**
  String get moveToSection;

  /// No description provided for @deleteDownloadAction.
  ///
  /// In ar, this message translates to:
  /// **'حذف التنزيل'**
  String get deleteDownloadAction;

  /// No description provided for @continueAction.
  ///
  /// In ar, this message translates to:
  /// **'متابعة المشاهدة'**
  String get continueAction;

  /// No description provided for @settingsSectionAbout.
  ///
  /// In ar, this message translates to:
  /// **'حول'**
  String get settingsSectionAbout;

  /// No description provided for @settingsLanguage.
  ///
  /// In ar, this message translates to:
  /// **'اللغة'**
  String get settingsLanguage;

  /// No description provided for @languageArabic.
  ///
  /// In ar, this message translates to:
  /// **'العربية'**
  String get languageArabic;

  /// No description provided for @languageEnglish.
  ///
  /// In ar, this message translates to:
  /// **'English'**
  String get languageEnglish;

  /// No description provided for @settingsTheme.
  ///
  /// In ar, this message translates to:
  /// **'السمة'**
  String get settingsTheme;

  /// No description provided for @themeSystem.
  ///
  /// In ar, this message translates to:
  /// **'تلقائي (حسب النظام)'**
  String get themeSystem;

  /// No description provided for @themeLight.
  ///
  /// In ar, this message translates to:
  /// **'فاتح'**
  String get themeLight;

  /// No description provided for @themeDark.
  ///
  /// In ar, this message translates to:
  /// **'داكن'**
  String get themeDark;

  /// No description provided for @settingsAmoled.
  ///
  /// In ar, this message translates to:
  /// **'الوضع الأسود'**
  String get settingsAmoled;

  /// No description provided for @settingsAmoledHint.
  ///
  /// In ar, this message translates to:
  /// **'موصى به لشاشات AMOLED'**
  String get settingsAmoledHint;

  /// No description provided for @settingsFontSize.
  ///
  /// In ar, this message translates to:
  /// **'حجم الخط'**
  String get settingsFontSize;

  /// No description provided for @fontSizeSmall.
  ///
  /// In ar, this message translates to:
  /// **'صغير'**
  String get fontSizeSmall;

  /// No description provided for @fontSizeDefault.
  ///
  /// In ar, this message translates to:
  /// **'افتراضي'**
  String get fontSizeDefault;

  /// No description provided for @fontSizeLarge.
  ///
  /// In ar, this message translates to:
  /// **'كبير'**
  String get fontSizeLarge;

  /// No description provided for @settingsCardLayout.
  ///
  /// In ar, this message translates to:
  /// **'شكل البطاقات'**
  String get settingsCardLayout;

  /// No description provided for @cardLayoutList.
  ///
  /// In ar, this message translates to:
  /// **'قائمة'**
  String get cardLayoutList;

  /// No description provided for @cardLayoutGrid.
  ///
  /// In ar, this message translates to:
  /// **'شبكة'**
  String get cardLayoutGrid;

  /// No description provided for @settingsDigits.
  ///
  /// In ar, this message translates to:
  /// **'الأرقام'**
  String get settingsDigits;

  /// No description provided for @digitsWestern.
  ///
  /// In ar, this message translates to:
  /// **'إنجليزية (0123)'**
  String get digitsWestern;

  /// No description provided for @digitsArabic.
  ///
  /// In ar, this message translates to:
  /// **'عربية (٠١٢٣)'**
  String get digitsArabic;

  /// No description provided for @settingsDensity.
  ///
  /// In ar, this message translates to:
  /// **'كثافة العرض'**
  String get settingsDensity;

  /// No description provided for @densityComfortable.
  ///
  /// In ar, this message translates to:
  /// **'مريح'**
  String get densityComfortable;

  /// No description provided for @densityCompact.
  ///
  /// In ar, this message translates to:
  /// **'مضغوط'**
  String get densityCompact;

  /// No description provided for @durationMinutesShort.
  ///
  /// In ar, this message translates to:
  /// **'{count} د'**
  String durationMinutesShort(int count);

  /// No description provided for @durationHoursShort.
  ///
  /// In ar, this message translates to:
  /// **'{count} س'**
  String durationHoursShort(int count);

  /// No description provided for @durationHoursMinutes.
  ///
  /// In ar, this message translates to:
  /// **'{hours} س {minutes} د'**
  String durationHoursMinutes(int hours, int minutes);

  /// No description provided for @settingsDefaultQuality.
  ///
  /// In ar, this message translates to:
  /// **'الجودة الافتراضية'**
  String get settingsDefaultQuality;

  /// No description provided for @qualityHighest.
  ///
  /// In ar, this message translates to:
  /// **'الأعلى المتاحة'**
  String get qualityHighest;

  /// No description provided for @settingsDefaultSpeed.
  ///
  /// In ar, this message translates to:
  /// **'السرعة الافتراضية'**
  String get settingsDefaultSpeed;

  /// No description provided for @settingsSeekDuration.
  ///
  /// In ar, this message translates to:
  /// **'مدة التقديم بالنقر المزدوج'**
  String get settingsSeekDuration;

  /// No description provided for @secondsShort.
  ///
  /// In ar, this message translates to:
  /// **'‏{seconds} ث'**
  String secondsShort(int seconds);

  /// No description provided for @settingsGestures.
  ///
  /// In ar, this message translates to:
  /// **'الإيماءات'**
  String get settingsGestures;

  /// No description provided for @settingsSeekPreview.
  ///
  /// In ar, this message translates to:
  /// **'معاينة اللقطة عند السحب'**
  String get settingsSeekPreview;

  /// No description provided for @settingsAutoPlayNext.
  ///
  /// In ar, this message translates to:
  /// **'التشغيل التلقائي للحلقة التالية'**
  String get settingsAutoPlayNext;

  /// No description provided for @settingsSkipIntro.
  ///
  /// In ar, this message translates to:
  /// **'زر تخطّي المقدمة'**
  String get settingsSkipIntro;

  /// No description provided for @settingsResume.
  ///
  /// In ar, this message translates to:
  /// **'الاستئناف من آخر موضع'**
  String get settingsResume;

  /// No description provided for @settingsAutoPip.
  ///
  /// In ar, this message translates to:
  /// **'صورة داخل صورة تلقائياً'**
  String get settingsAutoPip;

  /// No description provided for @settingsSubtitles.
  ///
  /// In ar, this message translates to:
  /// **'الترجمة'**
  String get settingsSubtitles;

  /// No description provided for @subtitleBackgroundNone.
  ///
  /// In ar, this message translates to:
  /// **'بلا خلفية'**
  String get subtitleBackgroundNone;

  /// No description provided for @subtitleBackgroundSoft.
  ///
  /// In ar, this message translates to:
  /// **'شبه شفافة'**
  String get subtitleBackgroundSoft;

  /// No description provided for @subtitleBackgroundSolid.
  ///
  /// In ar, this message translates to:
  /// **'صلبة'**
  String get subtitleBackgroundSolid;

  /// No description provided for @subtitlePreview.
  ///
  /// In ar, this message translates to:
  /// **'هكذا تظهر الترجمة أثناء المشاهدة'**
  String get subtitlePreview;

  /// No description provided for @subtitleBackgroundLabel.
  ///
  /// In ar, this message translates to:
  /// **'الخلفية'**
  String get subtitleBackgroundLabel;

  /// No description provided for @settingsDownloadQuality.
  ///
  /// In ar, this message translates to:
  /// **'جودة التنزيل الافتراضية'**
  String get settingsDownloadQuality;

  /// No description provided for @settingsFallbackQuality.
  ///
  /// In ar, this message translates to:
  /// **'الجودة البديلة'**
  String get settingsFallbackQuality;

  /// No description provided for @settingsWifiOnly.
  ///
  /// In ar, this message translates to:
  /// **'التنزيل عبر Wi-Fi فقط'**
  String get settingsWifiOnly;

  /// No description provided for @settingsMaxSpeed.
  ///
  /// In ar, this message translates to:
  /// **'السرعة القصوى للتنزيل'**
  String get settingsMaxSpeed;

  /// No description provided for @speedUnlimited.
  ///
  /// In ar, this message translates to:
  /// **'غير محدودة'**
  String get speedUnlimited;

  /// No description provided for @speedLimit.
  ///
  /// In ar, this message translates to:
  /// **'{speed} م.ب/ث'**
  String speedLimit(String speed);

  /// No description provided for @settingsConcurrent.
  ///
  /// In ar, this message translates to:
  /// **'عدد التنزيلات المتزامنة'**
  String get settingsConcurrent;

  /// No description provided for @settingsDeleteAfterWatch.
  ///
  /// In ar, this message translates to:
  /// **'حذف الحلقة بعد مشاهدتها'**
  String get settingsDeleteAfterWatch;

  /// No description provided for @settingsShowInGallery.
  ///
  /// In ar, this message translates to:
  /// **'إظهار الحلقات في معرض الجهاز'**
  String get settingsShowInGallery;

  /// No description provided for @downloadRemoved.
  ///
  /// In ar, this message translates to:
  /// **'تم حذف الملف من الجهاز'**
  String get downloadRemoved;

  /// No description provided for @settingsStorageUsed.
  ///
  /// In ar, this message translates to:
  /// **'المساحة المستخدمة'**
  String get settingsStorageUsed;

  /// No description provided for @settingsClearCache.
  ///
  /// In ar, this message translates to:
  /// **'مسح ذاكرة التخزين المؤقت'**
  String get settingsClearCache;

  /// No description provided for @cacheClearTitle.
  ///
  /// In ar, this message translates to:
  /// **'مسح ذاكرة التخزين المؤقت'**
  String get cacheClearTitle;

  /// No description provided for @cacheClearBody.
  ///
  /// In ar, this message translates to:
  /// **'سيتم حذف الصور المؤقتة وبيانات المصادر. لن تتأثر مكتبتك أو تقدّم المشاهدة.'**
  String get cacheClearBody;

  /// No description provided for @cacheCleared.
  ///
  /// In ar, this message translates to:
  /// **'تم تحرير {size}'**
  String cacheCleared(String size);

  /// No description provided for @actionClear.
  ///
  /// In ar, this message translates to:
  /// **'مسح'**
  String get actionClear;

  /// No description provided for @sizeKb.
  ///
  /// In ar, this message translates to:
  /// **'{value} ك.ب'**
  String sizeKb(String value);

  /// No description provided for @sizeMb.
  ///
  /// In ar, this message translates to:
  /// **'{value} م.ب'**
  String sizeMb(String value);

  /// No description provided for @settingsNewEpisodes.
  ///
  /// In ar, this message translates to:
  /// **'إشعارات الحلقات الجديدة'**
  String get settingsNewEpisodes;

  /// No description provided for @settingsLibraryAlerts.
  ///
  /// In ar, this message translates to:
  /// **'إشعارات أعمال مكتبتي'**
  String get settingsLibraryAlerts;

  /// No description provided for @settingsQuietHours.
  ///
  /// In ar, this message translates to:
  /// **'وقت الهدوء'**
  String get settingsQuietHours;

  /// No description provided for @settingsQuietFrom.
  ///
  /// In ar, this message translates to:
  /// **'من'**
  String get settingsQuietFrom;

  /// No description provided for @settingsQuietTo.
  ///
  /// In ar, this message translates to:
  /// **'إلى'**
  String get settingsQuietTo;

  /// No description provided for @notificationsDenied.
  ///
  /// In ar, this message translates to:
  /// **'الإشعارات محظورة من إعدادات النظام.'**
  String get notificationsDenied;

  /// No description provided for @openSettingsAction.
  ///
  /// In ar, this message translates to:
  /// **'الإعدادات'**
  String get openSettingsAction;

  /// No description provided for @notificationNewEpisodesChannel.
  ///
  /// In ar, this message translates to:
  /// **'حلقات جديدة'**
  String get notificationNewEpisodesChannel;

  /// No description provided for @notificationLibraryChannel.
  ///
  /// In ar, this message translates to:
  /// **'أعمال مكتبتي'**
  String get notificationLibraryChannel;

  /// No description provided for @settingsCheckUpdates.
  ///
  /// In ar, this message translates to:
  /// **'التحقق من التحديثات'**
  String get settingsCheckUpdates;

  /// No description provided for @settingsChangelog.
  ///
  /// In ar, this message translates to:
  /// **'سجل التغييرات'**
  String get settingsChangelog;

  /// No description provided for @versionLabel.
  ///
  /// In ar, this message translates to:
  /// **'الإصدار {version}'**
  String versionLabel(String version);

  /// No description provided for @updateAvailableTitle.
  ///
  /// In ar, this message translates to:
  /// **'إصدار جديد متاح'**
  String updateAvailableTitle(String version);

  /// No description provided for @updateDownload.
  ///
  /// In ar, this message translates to:
  /// **'تحميل'**
  String get updateDownload;

  /// No description provided for @upToDate.
  ///
  /// In ar, this message translates to:
  /// **'أنت تستخدم أحدث إصدار'**
  String get upToDate;

  /// No description provided for @updateCheckFailed.
  ///
  /// In ar, this message translates to:
  /// **'تعذر التحقق من التحديثات الآن.'**
  String get updateCheckFailed;

  /// No description provided for @changelogEmpty.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد ملاحظات لهذا الإصدار.'**
  String get changelogEmpty;

  /// No description provided for @profileSaved.
  ///
  /// In ar, this message translates to:
  /// **'تم تحديث الملف الشخصي'**
  String get profileSaved;

  /// No description provided for @avatarPickFailed.
  ///
  /// In ar, this message translates to:
  /// **'تعذر اختيار الصورة.'**
  String get avatarPickFailed;

  /// No description provided for @profilePhoto.
  ///
  /// In ar, this message translates to:
  /// **'الصورة الشخصية'**
  String get profilePhoto;

  /// No description provided for @signOutAction.
  ///
  /// In ar, this message translates to:
  /// **'تسجيل الخروج'**
  String get signOutAction;

  /// No description provided for @signOutTitle.
  ///
  /// In ar, this message translates to:
  /// **'تسجيل الخروج'**
  String get signOutTitle;

  /// No description provided for @signOutBody.
  ///
  /// In ar, this message translates to:
  /// **'هل تريد تسجيل الخروج من حسابك؟'**
  String get signOutBody;

  /// No description provided for @signOutUnsyncedBody.
  ///
  /// In ar, this message translates to:
  /// **'هناك تغييرات لم تتم مزامنتها وستُفقد عند تسجيل الخروج.'**
  String get signOutUnsyncedBody;

  /// No description provided for @downloadsTitle.
  ///
  /// In ar, this message translates to:
  /// **'التنزيلات'**
  String get downloadsTitle;

  /// No description provided for @downloadsTabActive.
  ///
  /// In ar, this message translates to:
  /// **'قيد التنزيل'**
  String get downloadsTabActive;

  /// No description provided for @downloadsTabCompleted.
  ///
  /// In ar, this message translates to:
  /// **'المكتملة'**
  String get downloadsTabCompleted;

  /// No description provided for @downloadAction.
  ///
  /// In ar, this message translates to:
  /// **'تنزيل'**
  String get downloadAction;

  /// No description provided for @downloadAll.
  ///
  /// In ar, this message translates to:
  /// **'تنزيل الكل'**
  String get downloadAll;

  /// No description provided for @downloadAllTitle.
  ///
  /// In ar, this message translates to:
  /// **'تنزيل كل الحلقات؟'**
  String get downloadAllTitle;

  /// No description provided for @downloadAllBody.
  ///
  /// In ar, this message translates to:
  /// **'ستُنزّل {count} حلقة من النطاق المحدد بجودة التنزيل الافتراضية.'**
  String downloadAllBody(int count);

  /// No description provided for @downloadNext.
  ///
  /// In ar, this message translates to:
  /// **'الحلقة التالية'**
  String get downloadNext;

  /// No description provided for @downloadNextThree.
  ///
  /// In ar, this message translates to:
  /// **'الحلقات الثلاث التالية'**
  String get downloadNextThree;

  /// No description provided for @downloadNextFive.
  ///
  /// In ar, this message translates to:
  /// **'الحلقات الخمس التالية'**
  String get downloadNextFive;

  /// No description provided for @downloadRemaining.
  ///
  /// In ar, this message translates to:
  /// **'كل الحلقات المتبقية'**
  String get downloadRemaining;

  /// No description provided for @downloadPause.
  ///
  /// In ar, this message translates to:
  /// **'إيقاف مؤقت'**
  String get downloadPause;

  /// No description provided for @downloadResume.
  ///
  /// In ar, this message translates to:
  /// **'استئناف'**
  String get downloadResume;

  /// No description provided for @downloadCancel.
  ///
  /// In ar, this message translates to:
  /// **'إلغاء التنزيل'**
  String get downloadCancel;

  /// No description provided for @downloadDelete.
  ///
  /// In ar, this message translates to:
  /// **'حذف التنزيل'**
  String get downloadDelete;

  /// No description provided for @downloadPlay.
  ///
  /// In ar, this message translates to:
  /// **'تشغيل'**
  String get downloadPlay;

  /// No description provided for @downloadPausedAll.
  ///
  /// In ar, this message translates to:
  /// **'أُوقف كل التنزيلات'**
  String get downloadPausedAll;

  /// No description provided for @downloadsPauseAll.
  ///
  /// In ar, this message translates to:
  /// **'إيقاف الكل'**
  String get downloadsPauseAll;

  /// No description provided for @downloadsResumeAll.
  ///
  /// In ar, this message translates to:
  /// **'استئناف الكل'**
  String get downloadsResumeAll;

  /// No description provided for @downloadQueued.
  ///
  /// In ar, this message translates to:
  /// **'في الانتظار'**
  String get downloadQueued;

  /// No description provided for @downloadPaused.
  ///
  /// In ar, this message translates to:
  /// **'متوقف'**
  String get downloadPaused;

  /// No description provided for @downloadFailed.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر إكمال التنزيل'**
  String get downloadFailed;

  /// No description provided for @downloadCorrupt.
  ///
  /// In ar, this message translates to:
  /// **'الملف تالف'**
  String get downloadCorrupt;

  /// No description provided for @downloadRedownload.
  ///
  /// In ar, this message translates to:
  /// **'إعادة التنزيل'**
  String get downloadRedownload;

  /// No description provided for @downloadUnavailable.
  ///
  /// In ar, this message translates to:
  /// **'هذا العمل غير متاح للتنزيل حالياً'**
  String get downloadUnavailable;

  /// No description provided for @downloadStorageFull.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد مساحة كافية لبدء التنزيل'**
  String get downloadStorageFull;

  /// No description provided for @downloadPausedOffWifi.
  ///
  /// In ar, this message translates to:
  /// **'أُوقف التنزيل مؤقتاً حتى تعود إلى شبكة Wi-Fi'**
  String get downloadPausedOffWifi;

  /// No description provided for @downloadStartFailed.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر بدء التنزيل'**
  String get downloadStartFailed;

  /// No description provided for @downloadStarted.
  ///
  /// In ar, this message translates to:
  /// **'بدأ التنزيل'**
  String get downloadStarted;

  /// No description provided for @downloadsEmptyActive.
  ///
  /// In ar, this message translates to:
  /// **'لا يوجد تنزيل في هذه اللحظة'**
  String get downloadsEmptyActive;

  /// No description provided for @downloadsEmptyCompleted.
  ///
  /// In ar, this message translates to:
  /// **'لم تنزّل أي حلقة بعد'**
  String get downloadsEmptyCompleted;

  /// No description provided for @downloadsStorageSummary.
  ///
  /// In ar, this message translates to:
  /// **'{used} مستخدمة من التنزيلات • {free} متاحة'**
  String downloadsStorageSummary(String used, String free);

  /// No description provided for @downloadsGroupCount.
  ///
  /// In ar, this message translates to:
  /// **'{count} حلقة • {size}'**
  String downloadsGroupCount(int count, String size);

  /// No description provided for @downloadEpisodeLine.
  ///
  /// In ar, this message translates to:
  /// **'الحلقة {number} • {quality}'**
  String downloadEpisodeLine(int number, String quality);

  /// No description provided for @downloadOfTotal.
  ///
  /// In ar, this message translates to:
  /// **'{done} من {total}'**
  String downloadOfTotal(String done, String total);

  /// No description provided for @downloadSpeedLabel.
  ///
  /// In ar, this message translates to:
  /// **'{speed}/ث'**
  String downloadSpeedLabel(String speed);

  /// No description provided for @downloadDeleteGroupTitle.
  ///
  /// In ar, this message translates to:
  /// **'حذف حلقات هذا العمل؟'**
  String get downloadDeleteGroupTitle;

  /// No description provided for @downloadDeleteGroupBody.
  ///
  /// In ar, this message translates to:
  /// **'ستُحذف {count} حلقة من «{title}» من التنزيلات.'**
  String downloadDeleteGroupBody(int count, String title);

  /// No description provided for @downloadsDeleteAllTitle.
  ///
  /// In ar, this message translates to:
  /// **'حذف كل التنزيلات؟'**
  String get downloadsDeleteAllTitle;

  /// No description provided for @downloadsDeleteAllBody.
  ///
  /// In ar, this message translates to:
  /// **'ستُحذف كل الحلقات المنزّلة. تبقى مكتبتك وسجل المشاهدة كما هما.'**
  String get downloadsDeleteAllBody;

  /// No description provided for @downloadDeleted.
  ///
  /// In ar, this message translates to:
  /// **'حُذف التنزيل'**
  String get downloadDeleted;

  /// No description provided for @downloadUndo.
  ///
  /// In ar, this message translates to:
  /// **'تراجع'**
  String get downloadUndo;

  /// No description provided for @downloadRetry.
  ///
  /// In ar, this message translates to:
  /// **'إعادة المحاولة'**
  String get downloadRetry;

  /// No description provided for @downloadOfflineReady.
  ///
  /// In ar, this message translates to:
  /// **'متاح دون اتصال'**
  String get downloadOfflineReady;

  /// No description provided for @downloadNotificationChannel.
  ///
  /// In ar, this message translates to:
  /// **'التنزيلات'**
  String get downloadNotificationChannel;

  /// No description provided for @settingsDeleteAllDownloads.
  ///
  /// In ar, this message translates to:
  /// **'حذف كل التنزيلات'**
  String get settingsDeleteAllDownloads;

  /// No description provided for @profileTitle.
  ///
  /// In ar, this message translates to:
  /// **'الملف الشخصي'**
  String get profileTitle;

  /// No description provided for @accountInfoSection.
  ///
  /// In ar, this message translates to:
  /// **'معلومات الحساب'**
  String get accountInfoSection;

  /// No description provided for @accountSettingsSection.
  ///
  /// In ar, this message translates to:
  /// **'إعدادات الحساب'**
  String get accountSettingsSection;

  /// No description provided for @displayNameLabel.
  ///
  /// In ar, this message translates to:
  /// **'الاسم الظاهر'**
  String get displayNameLabel;

  /// No description provided for @usernameLabel.
  ///
  /// In ar, this message translates to:
  /// **'اسم المستخدم'**
  String get usernameLabel;

  /// No description provided for @emailLabel.
  ///
  /// In ar, this message translates to:
  /// **'البريد الإلكتروني'**
  String get emailLabel;

  /// No description provided for @ageLabel.
  ///
  /// In ar, this message translates to:
  /// **'السن'**
  String get ageLabel;

  /// No description provided for @monthJanuary.
  ///
  /// In ar, this message translates to:
  /// **'يناير'**
  String get monthJanuary;

  /// No description provided for @monthFebruary.
  ///
  /// In ar, this message translates to:
  /// **'فبراير'**
  String get monthFebruary;

  /// No description provided for @monthMarch.
  ///
  /// In ar, this message translates to:
  /// **'مارس'**
  String get monthMarch;

  /// No description provided for @monthApril.
  ///
  /// In ar, this message translates to:
  /// **'أبريل'**
  String get monthApril;

  /// No description provided for @monthMay.
  ///
  /// In ar, this message translates to:
  /// **'مايو'**
  String get monthMay;

  /// No description provided for @monthJune.
  ///
  /// In ar, this message translates to:
  /// **'يونيو'**
  String get monthJune;

  /// No description provided for @monthJuly.
  ///
  /// In ar, this message translates to:
  /// **'يوليو'**
  String get monthJuly;

  /// No description provided for @monthAugust.
  ///
  /// In ar, this message translates to:
  /// **'أغسطس'**
  String get monthAugust;

  /// No description provided for @monthSeptember.
  ///
  /// In ar, this message translates to:
  /// **'سبتمبر'**
  String get monthSeptember;

  /// No description provided for @monthOctober.
  ///
  /// In ar, this message translates to:
  /// **'أكتوبر'**
  String get monthOctober;

  /// No description provided for @monthNovember.
  ///
  /// In ar, this message translates to:
  /// **'نوفمبر'**
  String get monthNovember;

  /// No description provided for @monthDecember.
  ///
  /// In ar, this message translates to:
  /// **'ديسمبر'**
  String get monthDecember;

  /// No description provided for @confirmAction.
  ///
  /// In ar, this message translates to:
  /// **'تأكيد'**
  String get confirmAction;

  /// No description provided for @birthDateTooYoung.
  ///
  /// In ar, this message translates to:
  /// **'العمر الأدنى 13 سنة — اختر تاريخاً أقدم'**
  String get birthDateTooYoung;

  /// No description provided for @birthDateLockedToast.
  ///
  /// In ar, this message translates to:
  /// **'تاريخ الميلاد محفوظ ولا يمكن تغييره'**
  String get birthDateLockedToast;

  /// No description provided for @countryLockedToast.
  ///
  /// In ar, this message translates to:
  /// **'الدولة محفوظة ولا يمكن تغييرها'**
  String get countryLockedToast;

  /// No description provided for @birthDateCountryImmutableTitle.
  ///
  /// In ar, this message translates to:
  /// **'لا يمكن تغيير تاريخ الميلاد والدولة بعد الحفظ'**
  String get birthDateCountryImmutableTitle;

  /// No description provided for @birthDateCountryImmutableBody.
  ///
  /// In ar, this message translates to:
  /// **'راجع التاريخ والدولة قبل التأكيد، فهما لا يُعدّلان لاحقاً.'**
  String get birthDateCountryImmutableBody;

  /// No description provided for @countryLabel.
  ///
  /// In ar, this message translates to:
  /// **'الدولة'**
  String get countryLabel;

  /// No description provided for @appLanguageLabel.
  ///
  /// In ar, this message translates to:
  /// **'اللغة المفضلة'**
  String get appLanguageLabel;

  /// No description provided for @joinedLabel.
  ///
  /// In ar, this message translates to:
  /// **'تاريخ الانضمام'**
  String get joinedLabel;

  /// No description provided for @notSet.
  ///
  /// In ar, this message translates to:
  /// **'غير محدد'**
  String get notSet;

  /// No description provided for @ageYears.
  ///
  /// In ar, this message translates to:
  /// **'{count, plural, =0{أقل من سنة} =1{سنة واحدة} =2{سنتان} few{{count} سنوات} many{{count} سنة} other{{count} سنة}}'**
  String ageYears(int count);

  /// No description provided for @agePickerTitle.
  ///
  /// In ar, this message translates to:
  /// **'اختر السن'**
  String get agePickerTitle;

  /// No description provided for @countryPickerTitle.
  ///
  /// In ar, this message translates to:
  /// **'اختر الدولة'**
  String get countryPickerTitle;

  /// No description provided for @searchCountry.
  ///
  /// In ar, this message translates to:
  /// **'ابحث عن دولة'**
  String get searchCountry;

  /// No description provided for @saveChanges.
  ///
  /// In ar, this message translates to:
  /// **'حفظ'**
  String get saveChanges;

  /// No description provided for @changePasswordTitle.
  ///
  /// In ar, this message translates to:
  /// **'تغيير كلمة المرور'**
  String get changePasswordTitle;

  /// No description provided for @currentPasswordLabel.
  ///
  /// In ar, this message translates to:
  /// **'كلمة المرور الحالية'**
  String get currentPasswordLabel;

  /// No description provided for @newPasswordLabel.
  ///
  /// In ar, this message translates to:
  /// **'كلمة المرور الجديدة'**
  String get newPasswordLabel;

  /// No description provided for @confirmPasswordLabel.
  ///
  /// In ar, this message translates to:
  /// **'تأكيد كلمة المرور'**
  String get confirmPasswordLabel;

  /// No description provided for @passwordUpdated.
  ///
  /// In ar, this message translates to:
  /// **'تم تغيير كلمة المرور'**
  String get passwordUpdated;

  /// No description provided for @linkingTitle.
  ///
  /// In ar, this message translates to:
  /// **'الربط'**
  String get linkingTitle;

  /// No description provided for @linkedStatus.
  ///
  /// In ar, this message translates to:
  /// **'مرتبط'**
  String get linkedStatus;

  /// No description provided for @googleProviderLabel.
  ///
  /// In ar, this message translates to:
  /// **'جوجل'**
  String get googleProviderLabel;

  /// No description provided for @emailProviderLabel.
  ///
  /// In ar, this message translates to:
  /// **'البريد الإلكتروني'**
  String get emailProviderLabel;

  /// No description provided for @linkAction.
  ///
  /// In ar, this message translates to:
  /// **'ربط'**
  String get linkAction;

  /// No description provided for @providerLinked.
  ///
  /// In ar, this message translates to:
  /// **'تم ربط الحساب'**
  String get providerLinked;

  /// No description provided for @syncLabel.
  ///
  /// In ar, this message translates to:
  /// **'المزامنة'**
  String get syncLabel;

  /// No description provided for @deleteAccountAction.
  ///
  /// In ar, this message translates to:
  /// **'حذف الحساب'**
  String get deleteAccountAction;

  /// No description provided for @deleteAccountTitle.
  ///
  /// In ar, this message translates to:
  /// **'حذف حسابك؟'**
  String get deleteAccountTitle;

  /// No description provided for @deleteAccountBody.
  ///
  /// In ar, this message translates to:
  /// **'سيُحذف حسابك وبياناتك نهائياً من هذا الجهاز ومن السحابة.'**
  String get deleteAccountBody;

  /// No description provided for @deleteAccountFieldLabel.
  ///
  /// In ar, this message translates to:
  /// **'اكتب اسم المستخدم {username} للتأكيد'**
  String deleteAccountFieldLabel(String username);

  /// No description provided for @deleteAccountMismatch.
  ///
  /// In ar, this message translates to:
  /// **'اسم المستخدم غير مطابق.'**
  String get deleteAccountMismatch;

  /// No description provided for @deleteAccountWarning.
  ///
  /// In ar, this message translates to:
  /// **'تحذير: لا يمكن التراجع عن حذف الحساب بعد تأكيده.'**
  String get deleteAccountWarning;

  /// No description provided for @deleteAccountAgree.
  ///
  /// In ar, this message translates to:
  /// **'أوافق على حذف حسابي نهائياً ولا يمكن التراجع عن ذلك.'**
  String get deleteAccountAgree;

  /// No description provided for @accountDeleted.
  ///
  /// In ar, this message translates to:
  /// **'تم حذف الحساب'**
  String get accountDeleted;

  /// No description provided for @chooseFromGallery.
  ///
  /// In ar, this message translates to:
  /// **'اختيار من المعرض'**
  String get chooseFromGallery;

  /// No description provided for @removePhoto.
  ///
  /// In ar, this message translates to:
  /// **'إزالة الصورة'**
  String get removePhoto;

  /// No description provided for @photoRemoved.
  ///
  /// In ar, this message translates to:
  /// **'تمت إزالة الصورة'**
  String get photoRemoved;

  /// No description provided for @guestProfileBody.
  ///
  /// In ar, this message translates to:
  /// **'سجّل الدخول لحفظ مكتبتك وأنمياتك على كل أجهزتك.'**
  String get guestProfileBody;

  /// No description provided for @guestSyncPromptTitle.
  ///
  /// In ar, this message translates to:
  /// **'المزامنة تتطلب حساباً'**
  String get guestSyncPromptTitle;

  /// No description provided for @guestSyncPromptBody.
  ///
  /// In ar, this message translates to:
  /// **'أنشئ حساباً لمزامنة مكتبتك وتقدم المشاهدة والإحصائيات عبر أجهزتك.'**
  String get guestSyncPromptBody;

  /// No description provided for @continueWatchingSection.
  ///
  /// In ar, this message translates to:
  /// **'تابع المشاهدة'**
  String get continueWatchingSection;

  /// No description provided for @continueNextEpisode.
  ///
  /// In ar, this message translates to:
  /// **'الحلقة التالية {number}'**
  String continueNextEpisode(int number);

  /// No description provided for @continueEpisodeRemaining.
  ///
  /// In ar, this message translates to:
  /// **'الحلقة {number} • متبقٍ {minutes} د'**
  String continueEpisodeRemaining(int number, int minutes);

  /// No description provided for @continueRemove.
  ///
  /// In ar, this message translates to:
  /// **'إزالة من تابع المشاهدة'**
  String get continueRemove;

  /// No description provided for @continueRemoved.
  ///
  /// In ar, this message translates to:
  /// **'أُزيلت من تابع المشاهدة'**
  String get continueRemoved;

  /// No description provided for @actionFailed.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر إتمام الإجراء.'**
  String get actionFailed;

  /// No description provided for @markWatchedAction.
  ///
  /// In ar, this message translates to:
  /// **'تعليم كمُشاهدة'**
  String get markWatchedAction;

  /// No description provided for @librarySearchHint.
  ///
  /// In ar, this message translates to:
  /// **'ابحث في مكتبتك'**
  String get librarySearchHint;

  /// No description provided for @librarySearchEmpty.
  ///
  /// In ar, this message translates to:
  /// **'لا شيء يطابق بحثك'**
  String get librarySearchEmpty;

  /// No description provided for @sortByTitle.
  ///
  /// In ar, this message translates to:
  /// **'ترتيب'**
  String get sortByTitle;

  /// No description provided for @sortLastUpdated.
  ///
  /// In ar, this message translates to:
  /// **'آخر تحديث'**
  String get sortLastUpdated;

  /// No description provided for @sortDateAdded.
  ///
  /// In ar, this message translates to:
  /// **'تاريخ الإضافة'**
  String get sortDateAdded;

  /// No description provided for @sortAlphabeticalLabel.
  ///
  /// In ar, this message translates to:
  /// **'أبجدياً'**
  String get sortAlphabeticalLabel;

  /// No description provided for @sortTopRatedLabel.
  ///
  /// In ar, this message translates to:
  /// **'الأعلى تقييماً'**
  String get sortTopRatedLabel;

  /// No description provided for @sortAscending.
  ///
  /// In ar, this message translates to:
  /// **'تصاعدي'**
  String get sortAscending;

  /// No description provided for @sortDescending.
  ///
  /// In ar, this message translates to:
  /// **'تنازلي'**
  String get sortDescending;

  /// No description provided for @recentSearchesTitle.
  ///
  /// In ar, this message translates to:
  /// **'عمليات البحث الأخيرة'**
  String get recentSearchesTitle;

  /// No description provided for @clearAllSearches.
  ///
  /// In ar, this message translates to:
  /// **'مسح الكل'**
  String get clearAllSearches;

  /// No description provided for @removeSearchAction.
  ///
  /// In ar, this message translates to:
  /// **'إزالة'**
  String get removeSearchAction;

  /// No description provided for @updateAvailableBody.
  ///
  /// In ar, this message translates to:
  /// **'أنيلورد {version} جاهز بإصلاحات وتحسينات.'**
  String updateAvailableBody(String version);

  /// No description provided for @updateRequiredTitle.
  ///
  /// In ar, this message translates to:
  /// **'التحديث مطلوب'**
  String get updateRequiredTitle;

  /// No description provided for @updateRequiredBody.
  ///
  /// In ar, this message translates to:
  /// **'هذا الإصدار لم يعد قادراً على تحميل المحتوى. حدّث إلى أنيلورد {version} للمتابعة.'**
  String updateRequiredBody(String version);

  /// No description provided for @updateNowAction.
  ///
  /// In ar, this message translates to:
  /// **'تحديث'**
  String get updateNowAction;

  /// No description provided for @updateLaterAction.
  ///
  /// In ar, this message translates to:
  /// **'لاحقاً'**
  String get updateLaterAction;

  /// No description provided for @newVersionTitle.
  ///
  /// In ar, this message translates to:
  /// **'إصدار جديد متاح'**
  String get newVersionTitle;

  /// No description provided for @updateSheetTitle.
  ///
  /// In ar, this message translates to:
  /// **'تحديث جديد متاح'**
  String get updateSheetTitle;

  /// No description provided for @updateSheetSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'نسخة أحدث من أنيلورد جاهزة للتنزيل.'**
  String get updateSheetSubtitle;

  /// No description provided for @updateCurrentVersion.
  ///
  /// In ar, this message translates to:
  /// **'النسخة الحالية'**
  String get updateCurrentVersion;

  /// No description provided for @updateNewVersion.
  ///
  /// In ar, this message translates to:
  /// **'النسخة الجديدة'**
  String get updateNewVersion;

  /// No description provided for @updateSizeLabel.
  ///
  /// In ar, this message translates to:
  /// **'حجم التحديث'**
  String get updateSizeLabel;

  /// No description provided for @updateHighlightsTitle.
  ///
  /// In ar, this message translates to:
  /// **'الجديد في هذا الإصدار'**
  String get updateHighlightsTitle;

  /// No description provided for @updateHighlightsFallback.
  ///
  /// In ar, this message translates to:
  /// **'إصلاحات وتحسينات في السرعة والاستقرار.'**
  String get updateHighlightsFallback;

  /// No description provided for @updateDownloadingLabel.
  ///
  /// In ar, this message translates to:
  /// **'جارٍ التنزيل'**
  String get updateDownloadingLabel;

  /// No description provided for @updateDownloadPercent.
  ///
  /// In ar, this message translates to:
  /// **'{percent}%'**
  String updateDownloadPercent(int percent);

  /// No description provided for @updateDownloadFailed.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر تنزيل التحديث. تحقق من اتصالك ثم أعد المحاولة.'**
  String get updateDownloadFailed;

  /// No description provided for @updateInstallNow.
  ///
  /// In ar, this message translates to:
  /// **'تثبيت التحديث'**
  String get updateInstallNow;

  /// No description provided for @updateReadyToInstall.
  ///
  /// In ar, this message translates to:
  /// **'اكتمل التنزيل. أكمل التثبيت من نافذة النظام.'**
  String get updateReadyToInstall;

  /// No description provided for @updateOpenPage.
  ///
  /// In ar, this message translates to:
  /// **'فتح صفحة الإصدار'**
  String get updateOpenPage;

  /// No description provided for @updateNotificationTitle.
  ///
  /// In ar, this message translates to:
  /// **'تحديث جديد متاح'**
  String get updateNotificationTitle;

  /// No description provided for @updateNotificationBody.
  ///
  /// In ar, this message translates to:
  /// **'أنيلورد {version} متاح الآن. اضغط لتنزيله وتثبيته.'**
  String updateNotificationBody(String version);

  /// No description provided for @updateNotificationChannel.
  ///
  /// In ar, this message translates to:
  /// **'تحديثات التطبيق'**
  String get updateNotificationChannel;

  /// No description provided for @playerFailedTitle.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر تشغيل هذه الحلقة'**
  String get playerFailedTitle;

  /// No description provided for @playerFailedBody.
  ///
  /// In ar, this message translates to:
  /// **'أعد المحاولة، أو اختر خادماً آخر من صفحة التفاصيل.'**
  String get playerFailedBody;

  /// No description provided for @routeFailedTitle.
  ///
  /// In ar, this message translates to:
  /// **'هذه الصفحة غير متاحة'**
  String get routeFailedTitle;

  /// No description provided for @routeFailedBody.
  ///
  /// In ar, this message translates to:
  /// **'الرابط غير صالح. ارجع ثم أعد المحاولة.'**
  String get routeFailedBody;

  /// No description provided for @backToHome.
  ///
  /// In ar, this message translates to:
  /// **'العودة للرئيسية'**
  String get backToHome;

  /// No description provided for @librarySaveFailed.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر الحفظ في المكتبة. أعد المحاولة.'**
  String get librarySaveFailed;

  /// No description provided for @notificationsTitle.
  ///
  /// In ar, this message translates to:
  /// **'الإشعارات'**
  String get notificationsTitle;

  /// No description provided for @notificationsMarkAllRead.
  ///
  /// In ar, this message translates to:
  /// **'تعليم الكل كمقروء'**
  String get notificationsMarkAllRead;

  /// No description provided for @notificationsClearAllTitle.
  ///
  /// In ar, this message translates to:
  /// **'مسح كل الإشعارات؟'**
  String get notificationsClearAllTitle;

  /// No description provided for @notificationsClearAllBody.
  ///
  /// In ar, this message translates to:
  /// **'ستُفرَّغ القائمة بالكامل. لا يمكن التراجع عن هذا الإجراء.'**
  String get notificationsClearAllBody;

  /// No description provided for @notificationsToday.
  ///
  /// In ar, this message translates to:
  /// **'اليوم'**
  String get notificationsToday;

  /// No description provided for @notificationsYesterday.
  ///
  /// In ar, this message translates to:
  /// **'أمس'**
  String get notificationsYesterday;

  /// No description provided for @notificationsOlder.
  ///
  /// In ar, this message translates to:
  /// **'أقدم'**
  String get notificationsOlder;

  /// No description provided for @notificationsEmpty.
  ///
  /// In ar, this message translates to:
  /// **'لا إشعارات بعد'**
  String get notificationsEmpty;

  /// No description provided for @downloadPreparing.
  ///
  /// In ar, this message translates to:
  /// **'جارٍ التحضير'**
  String get downloadPreparing;

  /// No description provided for @downloadWaitingWifi.
  ///
  /// In ar, this message translates to:
  /// **'بانتظار Wi-Fi'**
  String get downloadWaitingWifi;

  /// No description provided for @downloadEtaMinutes.
  ///
  /// In ar, this message translates to:
  /// **'متبقٍ {minutes} د'**
  String downloadEtaMinutes(int minutes);

  /// No description provided for @settingsDownloadNotifications.
  ///
  /// In ar, this message translates to:
  /// **'إشعارات التنزيل'**
  String get settingsDownloadNotifications;

  /// No description provided for @settingsAutoResume.
  ///
  /// In ar, this message translates to:
  /// **'استئناف التنزيلات تلقائياً'**
  String get settingsAutoResume;

  /// No description provided for @downloadSelectEpisodes.
  ///
  /// In ar, this message translates to:
  /// **'اختيار الحلقات'**
  String get downloadSelectEpisodes;

  /// No description provided for @downloadSelectAll.
  ///
  /// In ar, this message translates to:
  /// **'الكل'**
  String get downloadSelectAll;

  /// No description provided for @downloadSelectUnwatched.
  ///
  /// In ar, this message translates to:
  /// **'غير المُشاهدة'**
  String get downloadSelectUnwatched;

  /// No description provided for @downloadSelectCurrentRange.
  ///
  /// In ar, this message translates to:
  /// **'النطاق الحالي'**
  String get downloadSelectCurrentRange;

  /// No description provided for @downloadSelectFromTo.
  ///
  /// In ar, this message translates to:
  /// **'من – إلى'**
  String get downloadSelectFromTo;

  /// No description provided for @downloadSelectedCount.
  ///
  /// In ar, this message translates to:
  /// **'تنزيل ({count})'**
  String downloadSelectedCount(int count);

  /// No description provided for @downloadSelectTitle.
  ///
  /// In ar, this message translates to:
  /// **'اختيار الحلقات'**
  String get downloadSelectTitle;

  /// No description provided for @downloadSelectQuality.
  ///
  /// In ar, this message translates to:
  /// **'الجودة'**
  String get downloadSelectQuality;

  /// No description provided for @episodeAvailableBanner.
  ///
  /// In ar, this message translates to:
  /// **'الحلقة {number} متوفرة الآن 🎉🎉'**
  String episodeAvailableBanner(int number);

  /// No description provided for @movieAvailableBanner.
  ///
  /// In ar, this message translates to:
  /// **'فيلم متوفر الآن 🎉🎉'**
  String get movieAvailableBanner;

  /// No description provided for @notificationFromLibrary.
  ///
  /// In ar, this message translates to:
  /// **'من مكتبتك'**
  String get notificationFromLibrary;

  /// No description provided for @notificationsEpisodeGroup.
  ///
  /// In ar, this message translates to:
  /// **'{count, plural, =0{لا حلقات جديدة} =1{حلقة جديدة} =2{حلقتان جديدتان} few{{count} حلقات جديدة} many{{count} حلقة جديدة} other{{count} حلقات جديدة}}'**
  String notificationsEpisodeGroup(int count);

  /// No description provided for @timeNow.
  ///
  /// In ar, this message translates to:
  /// **'الآن'**
  String get timeNow;

  /// No description provided for @timeMinutesAgo.
  ///
  /// In ar, this message translates to:
  /// **'قبل {minutes} د'**
  String timeMinutesAgo(int minutes);

  /// No description provided for @timeHoursAgo.
  ///
  /// In ar, this message translates to:
  /// **'قبل {hours} س'**
  String timeHoursAgo(int hours);

  /// No description provided for @timeDaysAgo.
  ///
  /// In ar, this message translates to:
  /// **'قبل {days} ي'**
  String timeDaysAgo(int days);

  /// No description provided for @notificationDeleted.
  ///
  /// In ar, this message translates to:
  /// **'تم حذف الإشعار'**
  String get notificationDeleted;

  /// No description provided for @setupLanguageTitle.
  ///
  /// In ar, this message translates to:
  /// **'اختر لغتك'**
  String get setupLanguageTitle;

  /// No description provided for @setupAppearanceTitle.
  ///
  /// In ar, this message translates to:
  /// **'كيف تفضّل المظهر؟'**
  String get setupAppearanceTitle;

  /// No description provided for @setupNotificationsTitle.
  ///
  /// In ar, this message translates to:
  /// **'تنبيهات الحلقات الجديدة'**
  String get setupNotificationsTitle;

  /// No description provided for @setupNotificationsCard.
  ///
  /// In ar, this message translates to:
  /// **'أبلغني عند نزول حلقة جديدة'**
  String get setupNotificationsCard;

  /// No description provided for @setupLater.
  ///
  /// In ar, this message translates to:
  /// **'يمكنك تغيير ذلك لاحقاً من الإعدادات.'**
  String get setupLater;

  /// No description provided for @setupNext.
  ///
  /// In ar, this message translates to:
  /// **'التالي'**
  String get setupNext;

  /// No description provided for @setupBack.
  ///
  /// In ar, this message translates to:
  /// **'رجوع'**
  String get setupBack;

  /// No description provided for @setupStart.
  ///
  /// In ar, this message translates to:
  /// **'ابدأ'**
  String get setupStart;

  /// No description provided for @setupBlack.
  ///
  /// In ar, this message translates to:
  /// **'أسود'**
  String get setupBlack;

  /// No description provided for @contentUnavailable.
  ///
  /// In ar, this message translates to:
  /// **'غير متاح'**
  String get contentUnavailable;

  /// No description provided for @detailsUnavailableTitle.
  ///
  /// In ar, this message translates to:
  /// **'هذا العمل لم يعد متاحاً'**
  String get detailsUnavailableTitle;

  /// No description provided for @detailsUnavailableBody.
  ///
  /// In ar, this message translates to:
  /// **'بقي في مكتبتك وسجلك، لكنه لم يعد متوفراً للمشاهدة.'**
  String get detailsUnavailableBody;

  /// No description provided for @sourceHealthTitle.
  ///
  /// In ar, this message translates to:
  /// **'فحص المصادر'**
  String get sourceHealthTitle;

  /// No description provided for @sourceHealthRun.
  ///
  /// In ar, this message translates to:
  /// **'تشغيل الفحص'**
  String get sourceHealthRun;

  /// No description provided for @sourceHealthCopy.
  ///
  /// In ar, this message translates to:
  /// **'نسخ التقرير'**
  String get sourceHealthCopy;

  /// No description provided for @sourceHealthCopied.
  ///
  /// In ar, this message translates to:
  /// **'تم نسخ التقرير'**
  String get sourceHealthCopied;

  /// No description provided for @sourceHealthEmpty.
  ///
  /// In ar, this message translates to:
  /// **'شغّل الفحص أولاً.'**
  String get sourceHealthEmpty;

  /// No description provided for @sourceHealthHint.
  ///
  /// In ar, this message translates to:
  /// **'فحص سريع لكل مصدر مع الزمن والنتيجة. لا يحتوي التقرير على بيانات شخصية.'**
  String get sourceHealthHint;

  /// No description provided for @privacyTitle.
  ///
  /// In ar, this message translates to:
  /// **'الخصوصية والأمان'**
  String get privacyTitle;

  /// No description provided for @termsTitle.
  ///
  /// In ar, this message translates to:
  /// **'الشروط والأحكام'**
  String get termsTitle;

  /// No description provided for @settingsApply.
  ///
  /// In ar, this message translates to:
  /// **'تطبيق'**
  String get settingsApply;

  /// No description provided for @downloadPausedNotification.
  ///
  /// In ar, this message translates to:
  /// **'متوقف مؤقتاً'**
  String get downloadPausedNotification;

  /// No description provided for @downloadCompletedNotification.
  ///
  /// In ar, this message translates to:
  /// **'تم تنزيل الحلقة {number} ✅'**
  String downloadCompletedNotification(int number);

  /// No description provided for @downloadsRunningTitle.
  ///
  /// In ar, this message translates to:
  /// **'{count} تنزيلات قيد التشغيل'**
  String downloadsRunningTitle(int count);

  /// No description provided for @sizeGb.
  ///
  /// In ar, this message translates to:
  /// **'{value} ج.ب'**
  String sizeGb(String value);

  /// No description provided for @saveAction.
  ///
  /// In ar, this message translates to:
  /// **'حفظ'**
  String get saveAction;

  /// No description provided for @downloadNameLabel.
  ///
  /// In ar, this message translates to:
  /// **'اسم الملف'**
  String get downloadNameLabel;

  /// No description provided for @downloadNameForAll.
  ///
  /// In ar, this message translates to:
  /// **'اسم كل الحلقات'**
  String get downloadNameForAll;

  /// No description provided for @downloadRenameAction.
  ///
  /// In ar, this message translates to:
  /// **'إعادة تسمية'**
  String get downloadRenameAction;

  /// No description provided for @downloadApproximate.
  ///
  /// In ar, this message translates to:
  /// **'≈'**
  String get downloadApproximate;

  /// No description provided for @downloadTotalLine.
  ///
  /// In ar, this message translates to:
  /// **'الإجمالي {size}'**
  String downloadTotalLine(String size);

  /// No description provided for @downloadFreeSpace.
  ///
  /// In ar, this message translates to:
  /// **'متاح {free}'**
  String downloadFreeSpace(String free);

  /// No description provided for @downloadEpisodesCount.
  ///
  /// In ar, this message translates to:
  /// **'{count, plural, =1{حلقة واحدة} =2{حلقتان} few{{count} حلقات} many{{count} حلقة} other{{count} حلقة}}'**
  String downloadEpisodesCount(int count);

  /// No description provided for @diagnosticsTitle.
  ///
  /// In ar, this message translates to:
  /// **'التشخيص'**
  String get diagnosticsTitle;

  /// No description provided for @diagnosticsHint.
  ///
  /// In ar, this message translates to:
  /// **'سجل داخلي للحالات والأخطاء والزمن، لا يحتوي على أسماء المصادر أو عناوينها.'**
  String get diagnosticsHint;

  /// No description provided for @diagnosticsExport.
  ///
  /// In ar, this message translates to:
  /// **'تصدير السجل'**
  String get diagnosticsExport;

  /// No description provided for @diagnosticsClear.
  ///
  /// In ar, this message translates to:
  /// **'مسح السجل'**
  String get diagnosticsClear;

  /// No description provided for @diagnosticsCleared.
  ///
  /// In ar, this message translates to:
  /// **'تم مسح السجل'**
  String get diagnosticsCleared;

  /// No description provided for @diagnosticsEmpty.
  ///
  /// In ar, this message translates to:
  /// **'لا يوجد سجل بعد'**
  String get diagnosticsEmpty;

  /// No description provided for @diagnosticsExportFailed.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر تصدير السجل'**
  String get diagnosticsExportFailed;

  /// No description provided for @titleCopied.
  ///
  /// In ar, this message translates to:
  /// **'تم نسخ اسم العمل'**
  String get titleCopied;

  /// No description provided for @permissionsTitle.
  ///
  /// In ar, this message translates to:
  /// **'قبل أن نبدأ'**
  String get permissionsTitle;

  /// No description provided for @permissionsStep.
  ///
  /// In ar, this message translates to:
  /// **'الصلاحية {step} من {total}'**
  String permissionsStep(int step, int total);

  /// No description provided for @permissionsAllow.
  ///
  /// In ar, this message translates to:
  /// **'السماح'**
  String get permissionsAllow;

  /// No description provided for @permissionsOpenSettings.
  ///
  /// In ar, this message translates to:
  /// **'فتح الإعدادات'**
  String get permissionsOpenSettings;

  /// No description provided for @permissionsLater.
  ///
  /// In ar, this message translates to:
  /// **'لاحقاً'**
  String get permissionsLater;

  /// No description provided for @permissionsDenied.
  ///
  /// In ar, this message translates to:
  /// **'لم يُمنح الإذن، يمكنك تفعيله من إعدادات الجهاز'**
  String get permissionsDenied;

  /// No description provided for @permissionNotificationsTitle.
  ///
  /// In ar, this message translates to:
  /// **'الإشعارات'**
  String get permissionNotificationsTitle;

  /// No description provided for @permissionNotificationsBody.
  ///
  /// In ar, this message translates to:
  /// **'حتى يظهر تنزيل الحلقات وتقدّمه في لوحة إشعارات جهازك، وتصلك الحلقات الجديدة.'**
  String get permissionNotificationsBody;

  /// No description provided for @permissionStorageTitle.
  ///
  /// In ar, this message translates to:
  /// **'التخزين'**
  String get permissionStorageTitle;

  /// No description provided for @permissionStorageBody.
  ///
  /// In ar, this message translates to:
  /// **'لحفظ الحلقات المنزّلة في ذاكرة الجهاز وقراءتها دون إنترنت.'**
  String get permissionStorageBody;

  /// No description provided for @permissionBackgroundTitle.
  ///
  /// In ar, this message translates to:
  /// **'العمل في الخلفية'**
  String get permissionBackgroundTitle;

  /// No description provided for @permissionBackgroundBody.
  ///
  /// In ar, this message translates to:
  /// **'ليكمل التنزيل وفحص الحلقات الجديدة بينما التطبيق في الخلفية.'**
  String get permissionBackgroundBody;

  /// No description provided for @permissionBatteryTitle.
  ///
  /// In ar, this message translates to:
  /// **'تحسين البطارية'**
  String get permissionBatteryTitle;

  /// No description provided for @permissionBatteryBody.
  ///
  /// In ar, this message translates to:
  /// **'استثناء التطبيق من تحسين البطارية يمنع النظام من قطع التنزيل الطويل.'**
  String get permissionBatteryBody;

  /// No description provided for @watchStatsTitle.
  ///
  /// In ar, this message translates to:
  /// **'إحصائياتي'**
  String get watchStatsTitle;

  /// No description provided for @watchStatsQuickLabel.
  ///
  /// In ar, this message translates to:
  /// **'وقت المشاهدة'**
  String get watchStatsQuickLabel;

  /// No description provided for @watchStatsEpisodesLabel.
  ///
  /// In ar, this message translates to:
  /// **'حلقة'**
  String get watchStatsEpisodesLabel;

  /// No description provided for @watchStatsStreakLabel.
  ///
  /// In ar, this message translates to:
  /// **'أيام متتالية'**
  String get watchStatsStreakLabel;

  /// No description provided for @watchStatsThisWeek.
  ///
  /// In ar, this message translates to:
  /// **'هذا الأسبوع'**
  String get watchStatsThisWeek;

  /// No description provided for @watchStatsThisMonth.
  ///
  /// In ar, this message translates to:
  /// **'هذا الشهر'**
  String get watchStatsThisMonth;

  /// No description provided for @watchStatsAllTime.
  ///
  /// In ar, this message translates to:
  /// **'كل الوقت'**
  String get watchStatsAllTime;

  /// No description provided for @watchStatsWatchTime.
  ///
  /// In ar, this message translates to:
  /// **'وقت المشاهدة'**
  String get watchStatsWatchTime;

  /// No description provided for @watchStatsEpisodesWatched.
  ///
  /// In ar, this message translates to:
  /// **'الحلقات المشاهدة'**
  String get watchStatsEpisodesWatched;

  /// No description provided for @watchStatsCompleted.
  ///
  /// In ar, this message translates to:
  /// **'الأعمال المكتملة'**
  String get watchStatsCompleted;

  /// No description provided for @watchStatsInProgress.
  ///
  /// In ar, this message translates to:
  /// **'الأعمال الجارية'**
  String get watchStatsInProgress;

  /// No description provided for @watchStatsLongestStreak.
  ///
  /// In ar, this message translates to:
  /// **'أطول سلسلة: {days} يوم'**
  String watchStatsLongestStreak(Object days);

  /// No description provided for @watchStatsEmpty.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد مشاهدات في هذه الفترة'**
  String get watchStatsEmpty;

  /// No description provided for @watchStatsAveragePerDay.
  ///
  /// In ar, this message translates to:
  /// **'متوسط يومي'**
  String get watchStatsAveragePerDay;

  /// No description provided for @watchStatsMostWatchedTime.
  ///
  /// In ar, this message translates to:
  /// **'أكثر وقت تشاهد فيه'**
  String get watchStatsMostWatchedTime;

  /// No description provided for @watchStatsMostActiveDay.
  ///
  /// In ar, this message translates to:
  /// **'أكثر يوم نشاطاً'**
  String get watchStatsMostActiveDay;

  /// No description provided for @watchStatsMorning.
  ///
  /// In ar, this message translates to:
  /// **'صباحاً (5–12)'**
  String get watchStatsMorning;

  /// No description provided for @watchStatsAfternoon.
  ///
  /// In ar, this message translates to:
  /// **'ظهراً (12–17)'**
  String get watchStatsAfternoon;

  /// No description provided for @watchStatsEvening.
  ///
  /// In ar, this message translates to:
  /// **'مساءً (17–21)'**
  String get watchStatsEvening;

  /// No description provided for @watchStatsNight.
  ///
  /// In ar, this message translates to:
  /// **'ليلاً (21–5)'**
  String get watchStatsNight;

  /// No description provided for @watchStatsOther.
  ///
  /// In ar, this message translates to:
  /// **'أخرى'**
  String get watchStatsOther;

  /// No description provided for @watchStatsTopGenre.
  ///
  /// In ar, this message translates to:
  /// **'النوع المفضل'**
  String get watchStatsTopGenre;

  /// No description provided for @watchStatsMostWatched.
  ///
  /// In ar, this message translates to:
  /// **'الأكثر مشاهدة'**
  String get watchStatsMostWatched;

  /// No description provided for @emailVerificationTitle.
  ///
  /// In ar, this message translates to:
  /// **'تحقق من بريدك'**
  String get emailVerificationTitle;

  /// No description provided for @emailVerificationBody.
  ///
  /// In ar, this message translates to:
  /// **'بريد التحقق يُرسل إلى {email}. افتح الرابط الموجود فيه للتحقق من حسابك، ثم عُد إلى هنا.'**
  String emailVerificationBody(String email);

  /// No description provided for @emailVerificationSent.
  ///
  /// In ar, this message translates to:
  /// **'تم إرسال بريد التحقق.'**
  String get emailVerificationSent;

  /// No description provided for @emailVerificationSentTo.
  ///
  /// In ar, this message translates to:
  /// **'تم إرسال بريد التحقق إلى {email}.'**
  String emailVerificationSentTo(String email);

  /// No description provided for @emailVerificationSpamHint.
  ///
  /// In ar, this message translates to:
  /// **'لم تجد الرسالة؟ تحقق من مجلد الرسائل غير المرغوبة.'**
  String get emailVerificationSpamHint;

  /// No description provided for @emailVerificationSending.
  ///
  /// In ar, this message translates to:
  /// **'جارٍ إرسال بريد التحقق…'**
  String get emailVerificationSending;

  /// No description provided for @emailVerificationNotSent.
  ///
  /// In ar, this message translates to:
  /// **'لم يُرسل بريد التحقق بعد. اضغط لإعادة الإرسال.'**
  String get emailVerificationNotSent;

  /// No description provided for @emailVerificationResend.
  ///
  /// In ar, this message translates to:
  /// **'إعادة إرسال بريد التحقق'**
  String get emailVerificationResend;

  /// No description provided for @reportProblemTitle.
  ///
  /// In ar, this message translates to:
  /// **'الإبلاغ عن مشكلة'**
  String get reportProblemTitle;

  /// No description provided for @reportProblemHint.
  ///
  /// In ar, this message translates to:
  /// **'صف ما حدث…'**
  String get reportProblemHint;

  /// No description provided for @reportProblemSubmit.
  ///
  /// In ar, this message translates to:
  /// **'إرسال'**
  String get reportProblemSubmit;

  /// No description provided for @reportProblemAction.
  ///
  /// In ar, this message translates to:
  /// **'الإبلاغ عن مشكلة'**
  String get reportProblemAction;

  /// No description provided for @reportProblemSuccess.
  ///
  /// In ar, this message translates to:
  /// **'شكراً، وصلنا بلاغك'**
  String get reportProblemSuccess;

  /// No description provided for @reportProblemLimitReached.
  ///
  /// In ar, this message translates to:
  /// **'لقد وصلت للحد اليومي (3 بلاغات).'**
  String get reportProblemLimitReached;

  /// No description provided for @reportProblemSignInRequired.
  ///
  /// In ar, this message translates to:
  /// **'سجّل الدخول للإبلاغ عن مشكلة.'**
  String get reportProblemSignInRequired;

  /// No description provided for @usernameTooShort.
  ///
  /// In ar, this message translates to:
  /// **'قصير (3 أحرف على الأقل)'**
  String get usernameTooShort;

  /// No description provided for @usernameTooLong.
  ///
  /// In ar, this message translates to:
  /// **'طويل (20 حرفًا كحد أقصى)'**
  String get usernameTooLong;

  /// No description provided for @usernameMustStartWithLetter.
  ///
  /// In ar, this message translates to:
  /// **'يجب أن يبدأ بحرف'**
  String get usernameMustStartWithLetter;

  /// No description provided for @usernameInvalidChars.
  ///
  /// In ar, this message translates to:
  /// **'أحرف غير مسموح بها'**
  String get usernameInvalidChars;

  /// No description provided for @usernameReserved.
  ///
  /// In ar, this message translates to:
  /// **'اسم محجوز'**
  String get usernameReserved;

  /// No description provided for @usernameRepeatedSeparators.
  ///
  /// In ar, this message translates to:
  /// **'لا تكرر النقطة أو الشرطة السفلية'**
  String get usernameRepeatedSeparators;

  /// No description provided for @usernameTrailingSeparator.
  ///
  /// In ar, this message translates to:
  /// **'لا ينتهي بنقطة أو شرطة سفلية'**
  String get usernameTrailingSeparator;

  /// No description provided for @usernameBlocked.
  ///
  /// In ar, this message translates to:
  /// **'هذا الاسم غير مناسب'**
  String get usernameBlocked;

  /// No description provided for @usernameCheckFailed.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر التحقق'**
  String get usernameCheckFailed;

  /// No description provided for @authDisplayNameTooShort.
  ///
  /// In ar, this message translates to:
  /// **'الاسم قصير (حرفان على الأقل)'**
  String get authDisplayNameTooShort;

  /// No description provided for @authDisplayNameTooLong.
  ///
  /// In ar, this message translates to:
  /// **'الاسم طويل (30 حرفاً كحد أقصى)'**
  String get authDisplayNameTooLong;

  /// No description provided for @authErrorGoogleSignIn.
  ///
  /// In ar, this message translates to:
  /// **'تعذر تسجيل الدخول بجوجل. حاول مجددًا.'**
  String get authErrorGoogleSignIn;

  /// No description provided for @authErrorGoogleConfig.
  ///
  /// In ar, this message translates to:
  /// **'إعداد تسجيل الدخول بجوجل غير صحيح في هذا الإصدار. تأكد من تحديث التطبيق من المصدر الرسمي.'**
  String get authErrorGoogleConfig;

  /// No description provided for @authErrorGoogleNetwork.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر الوصول إلى جوجل. تحقق من اتصالك ثم حاول مجددًا.'**
  String get authErrorGoogleNetwork;

  /// No description provided for @authErrorGoogleToken.
  ///
  /// In ar, this message translates to:
  /// **'لم يصدر جوجل بيانات الدخول. حدّث خدمات جوجل بلاي ثم حاول مجددًا.'**
  String get authErrorGoogleToken;

  /// No description provided for @authErrorUsernameCooldown.
  ///
  /// In ar, this message translates to:
  /// **'يمكنك تغيير اسم المستخدم بدءًا من {date}.'**
  String authErrorUsernameCooldown(String date);

  /// No description provided for @authErrorAgeRestricted.
  ///
  /// In ar, this message translates to:
  /// **'يجب أن يكون عمرك ١٣ سنة على الأقل.'**
  String get authErrorAgeRestricted;

  /// No description provided for @authErrorDifferentCredential.
  ///
  /// In ar, this message translates to:
  /// **'هذا البريد مسجّل بطريقة دخول أخرى. سجّل بكلمة المرور ثم اربط جوجل.'**
  String get authErrorDifferentCredential;

  /// No description provided for @authErrorEmailNotVerified.
  ///
  /// In ar, this message translates to:
  /// **'تحقّق من بريدك الإلكتروني أولاً.'**
  String get authErrorEmailNotVerified;

  /// No description provided for @authErrorPlayServices.
  ///
  /// In ar, this message translates to:
  /// **'خدمات جوجل بلاي غير متوفرة أو تحتاج تحديثًا.'**
  String get authErrorPlayServices;

  /// No description provided for @authErrorTooManyRequests.
  ///
  /// In ar, this message translates to:
  /// **'محاولات كثيرة. انتظر قليلاً ثم حاول مجددًا.'**
  String get authErrorTooManyRequests;

  /// No description provided for @authErrorOperationNotAllowed.
  ///
  /// In ar, this message translates to:
  /// **'هذه الطريقة غير مفعّلة حاليًا.'**
  String get authErrorOperationNotAllowed;

  /// No description provided for @authErrorUserDisabled.
  ///
  /// In ar, this message translates to:
  /// **'تم إيقاف هذا الحساب. تواصل مع الدعم.'**
  String get authErrorUserDisabled;

  /// No description provided for @authErrorRequiresRecentLogin.
  ///
  /// In ar, this message translates to:
  /// **'سجّل الدخول مرة أخرى لإتمام هذه الخطوة.'**
  String get authErrorRequiresRecentLogin;

  /// No description provided for @authOfflineNotice.
  ///
  /// In ar, this message translates to:
  /// **'لا يوجد اتصال بالإنترنت. تحقق من اتصالك للمتابعة.'**
  String get authOfflineNotice;

  /// No description provided for @authSessionEnded.
  ///
  /// In ar, this message translates to:
  /// **'انتهت جلستك. سجّل الدخول مرة أخرى.'**
  String get authSessionEnded;

  /// No description provided for @authNext.
  ///
  /// In ar, this message translates to:
  /// **'التالي'**
  String get authNext;

  /// No description provided for @photoLabel.
  ///
  /// In ar, this message translates to:
  /// **'الصورة'**
  String get photoLabel;

  /// No description provided for @photoChooseOptional.
  ///
  /// In ar, this message translates to:
  /// **'اختيار صورة (اختياري)'**
  String get photoChooseOptional;

  /// No description provided for @skipAction.
  ///
  /// In ar, this message translates to:
  /// **'تخطّي'**
  String get skipAction;

  /// No description provided for @birthDateChoose.
  ///
  /// In ar, this message translates to:
  /// **'اختيار تاريخ الميلاد'**
  String get birthDateChoose;

  /// No description provided for @labelCountry.
  ///
  /// In ar, this message translates to:
  /// **'الدولة'**
  String get labelCountry;

  /// No description provided for @cropImageTitle.
  ///
  /// In ar, this message translates to:
  /// **'قص الصورة'**
  String get cropImageTitle;

  /// No description provided for @photoTooLarge.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر ضغط الصورة بما يكفي. اختر صورة أخرى.'**
  String get photoTooLarge;

  /// No description provided for @registerDiscardTitle.
  ///
  /// In ar, this message translates to:
  /// **'إنهاء التسجيل؟'**
  String get registerDiscardTitle;

  /// No description provided for @registerDiscardBody.
  ///
  /// In ar, this message translates to:
  /// **'ستفقد ما أدخلته هنا. يمكنك المتابعة لاحقاً بتسجيل الدخول بالبريد نفسه.'**
  String get registerDiscardBody;

  /// No description provided for @discardAction.
  ///
  /// In ar, this message translates to:
  /// **'إنهاء'**
  String get discardAction;

  /// No description provided for @emailChangeTitle.
  ///
  /// In ar, this message translates to:
  /// **'تغيير البريد الإلكتروني'**
  String get emailChangeTitle;

  /// No description provided for @emailVerificationNewEmail.
  ///
  /// In ar, this message translates to:
  /// **'البريد الجديد'**
  String get emailVerificationNewEmail;

  /// No description provided for @emailVerificationOpenMail.
  ///
  /// In ar, this message translates to:
  /// **'فتح البريد'**
  String get emailVerificationOpenMail;

  /// No description provided for @emailVerificationResendIn.
  ///
  /// In ar, this message translates to:
  /// **'إعادة الإرسال خلال {seconds} ثانية'**
  String emailVerificationResendIn(int seconds);

  /// No description provided for @emailVerificationChangeEmail.
  ///
  /// In ar, this message translates to:
  /// **'تغيير البريد'**
  String get emailVerificationChangeEmail;

  /// No description provided for @emailVerificationChangeSent.
  ///
  /// In ar, this message translates to:
  /// **'أرسلنا رابط التحقق إلى البريد الجديد.'**
  String get emailVerificationChangeSent;

  /// No description provided for @emailVerificationCheckNow.
  ///
  /// In ar, this message translates to:
  /// **'تحققت الآن'**
  String get emailVerificationCheckNow;

  /// No description provided for @emailVerificationWaiting.
  ///
  /// In ar, this message translates to:
  /// **'بانتظار تأكيد التحقق…'**
  String get emailVerificationWaiting;

  /// No description provided for @emailVerificationDone.
  ///
  /// In ar, this message translates to:
  /// **'تم التحقق من بريدك'**
  String get emailVerificationDone;

  /// No description provided for @emailVerificationPending.
  ///
  /// In ar, this message translates to:
  /// **'لم يتم التحقق بعد — افتح الرابط في رسالة البريد'**
  String get emailVerificationPending;

  /// No description provided for @emailVerificationOffline.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر الاتصال — تحقق من الشبكة وأعد المحاولة'**
  String get emailVerificationOffline;

  /// No description provided for @emailVerificationRetryIn.
  ///
  /// In ar, this message translates to:
  /// **'إعادة المحاولة خلال {seconds}'**
  String emailVerificationRetryIn(int seconds);

  /// No description provided for @sendAction.
  ///
  /// In ar, this message translates to:
  /// **'إرسال'**
  String get sendAction;

  /// No description provided for @syncStatusSynced.
  ///
  /// In ar, this message translates to:
  /// **'تمت المزامنة'**
  String get syncStatusSynced;

  /// No description provided for @syncStatusSyncing.
  ///
  /// In ar, this message translates to:
  /// **'جارٍ المزامنة…'**
  String get syncStatusSyncing;

  /// No description provided for @syncStatusOffline.
  ///
  /// In ar, this message translates to:
  /// **'بانتظار الاتصال'**
  String get syncStatusOffline;

  /// No description provided for @syncStatusOff.
  ///
  /// In ar, this message translates to:
  /// **'المزامنة موقوفة'**
  String get syncStatusOff;

  /// No description provided for @linkEmailBody.
  ///
  /// In ar, this message translates to:
  /// **'أضف كلمة مرور لهذا البريد حتى تعمل أيضاً بتسجيل الدخول بالبريد.'**
  String get linkEmailBody;

  /// No description provided for @emailChangeBody.
  ///
  /// In ar, this message translates to:
  /// **'سنرسل رابط تحقق إلى البريد الجديد. يبقى بريدك الحالي فعّالاً حتى تتحقق منه.'**
  String get emailChangeBody;

  /// No description provided for @deleteAccountProgressing.
  ///
  /// In ar, this message translates to:
  /// **'جارٍ حذف الحساب…'**
  String get deleteAccountProgressing;

  /// No description provided for @authLinkGoogleTitle.
  ///
  /// In ar, this message translates to:
  /// **'ربط جوجل بالحساب'**
  String get authLinkGoogleTitle;

  /// No description provided for @authLinkGoogleBody.
  ///
  /// In ar, this message translates to:
  /// **'هذا البريد مسجّل بكلمة مرور. أدخل كلمة المرور لربط جوجل.'**
  String authLinkGoogleBody(String email);

  /// No description provided for @editDisplayNameTitle.
  ///
  /// In ar, this message translates to:
  /// **'تعديل الاسم الظاهر'**
  String get editDisplayNameTitle;

  /// No description provided for @editUsernameTitle.
  ///
  /// In ar, this message translates to:
  /// **'تعديل اسم المستخدم'**
  String get editUsernameTitle;

  /// No description provided for @displayNameUpdated.
  ///
  /// In ar, this message translates to:
  /// **'تم تحديث الاسم الظاهر'**
  String get displayNameUpdated;

  /// No description provided for @usernameUpdated.
  ///
  /// In ar, this message translates to:
  /// **'تم تحديث اسم المستخدم'**
  String get usernameUpdated;

  /// No description provided for @okAction.
  ///
  /// In ar, this message translates to:
  /// **'حسناً'**
  String get okAction;

  /// No description provided for @countdownDays.
  ///
  /// In ar, this message translates to:
  /// **'يوم'**
  String get countdownDays;

  /// No description provided for @countdownHours.
  ///
  /// In ar, this message translates to:
  /// **'ساعة'**
  String get countdownHours;

  /// No description provided for @countdownMinutes.
  ///
  /// In ar, this message translates to:
  /// **'دقيقة'**
  String get countdownMinutes;

  /// No description provided for @countdownSeconds.
  ///
  /// In ar, this message translates to:
  /// **'ثانية'**
  String get countdownSeconds;

  /// No description provided for @nextChangeDate.
  ///
  /// In ar, this message translates to:
  /// **'يمكنك التغيير في {date}'**
  String nextChangeDate(String date);

  /// No description provided for @authErrorDisplayNameCooldown.
  ///
  /// In ar, this message translates to:
  /// **'يمكنك تغيير الاسم الظاهر بدءًا من {date}.'**
  String authErrorDisplayNameCooldown(String date);

  /// No description provided for @syncStatusIdle.
  ///
  /// In ar, this message translates to:
  /// **'بانتظار المزامنة'**
  String get syncStatusIdle;

  /// No description provided for @syncStatusError.
  ///
  /// In ar, this message translates to:
  /// **'تعذّرت المزامنة'**
  String get syncStatusError;

  /// No description provided for @syncStatusThrottled.
  ///
  /// In ar, this message translates to:
  /// **'مزامنة مخففة'**
  String get syncStatusThrottled;

  /// No description provided for @syncDiagnosticsTitle.
  ///
  /// In ar, this message translates to:
  /// **'تقرير المزامنة'**
  String get syncDiagnosticsTitle;

  /// No description provided for @syncDiagnosticsSummary.
  ///
  /// In ar, this message translates to:
  /// **'الملخص'**
  String get syncDiagnosticsSummary;

  /// No description provided for @syncDiagnosticsDay.
  ///
  /// In ar, this message translates to:
  /// **'اليوم'**
  String get syncDiagnosticsDay;

  /// No description provided for @syncDiagnosticsState.
  ///
  /// In ar, this message translates to:
  /// **'الحالة'**
  String get syncDiagnosticsState;

  /// No description provided for @syncDiagnosticsReads.
  ///
  /// In ar, this message translates to:
  /// **'قراءات اليوم'**
  String get syncDiagnosticsReads;

  /// No description provided for @syncDiagnosticsWrites.
  ///
  /// In ar, this message translates to:
  /// **'كتابات اليوم'**
  String get syncDiagnosticsWrites;

  /// No description provided for @syncDiagnosticsCollections.
  ///
  /// In ar, this message translates to:
  /// **'المجموعات (منذ البدء / اليوم)'**
  String get syncDiagnosticsCollections;

  /// No description provided for @syncDiagnosticsCursors.
  ///
  /// In ar, this message translates to:
  /// **'المؤشرات'**
  String get syncDiagnosticsCursors;

  /// No description provided for @syncDiagnosticsOutbox.
  ///
  /// In ar, this message translates to:
  /// **'حجم قائمة الانتظار'**
  String get syncDiagnosticsOutbox;

  /// No description provided for @syncDiagnosticsListeners.
  ///
  /// In ar, this message translates to:
  /// **'المستمعون المتصلون'**
  String get syncDiagnosticsListeners;

  /// No description provided for @syncDiagnosticsLastFullRead.
  ///
  /// In ar, this message translates to:
  /// **'آخر قراءة كاملة'**
  String get syncDiagnosticsLastFullRead;

  /// No description provided for @syncDiagnosticsSafetyValve.
  ///
  /// In ar, this message translates to:
  /// **'مرات تفعيل صمام الأمان'**
  String get syncDiagnosticsSafetyValve;

  /// No description provided for @syncDiagnosticsNone.
  ///
  /// In ar, this message translates to:
  /// **'لا شيء'**
  String get syncDiagnosticsNone;

  /// No description provided for @syncModeTitle.
  ///
  /// In ar, this message translates to:
  /// **'وضع المزامنة'**
  String get syncModeTitle;

  /// No description provided for @syncModeSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'اختر كيف تُزامن بيانات هذا الجهاز مع حسابك'**
  String get syncModeSubtitle;

  /// No description provided for @syncModeOff.
  ///
  /// In ar, this message translates to:
  /// **'إيقاف المزامنة'**
  String get syncModeOff;

  /// No description provided for @syncModeOffHint.
  ///
  /// In ar, this message translates to:
  /// **'إيقاف الرفع والتنزيل والمستمعات مع بقاء بياناتك المحلية كما هي'**
  String get syncModeOffHint;

  /// No description provided for @syncModeInstant.
  ///
  /// In ar, this message translates to:
  /// **'فورية (الافتراضي)'**
  String get syncModeInstant;

  /// No description provided for @syncModeInstantHint.
  ///
  /// In ar, this message translates to:
  /// **'تغييراتك تصل فوراً وتصل تغييرات الأجهزة الأخرى مباشرة'**
  String get syncModeInstantHint;

  /// No description provided for @syncModeHourly.
  ///
  /// In ar, this message translates to:
  /// **'كل ساعة'**
  String get syncModeHourly;

  /// No description provided for @syncModeSixHours.
  ///
  /// In ar, this message translates to:
  /// **'كل ٦ ساعات'**
  String get syncModeSixHours;

  /// No description provided for @syncModeDaily.
  ///
  /// In ar, this message translates to:
  /// **'كل يوم'**
  String get syncModeDaily;

  /// No description provided for @syncModeChanged.
  ///
  /// In ar, this message translates to:
  /// **'تم تغيير وضع المزامنة'**
  String get syncModeChanged;

  /// No description provided for @syncLastTimeTitle.
  ///
  /// In ar, this message translates to:
  /// **'آخر مزامنة ناجحة'**
  String get syncLastTimeTitle;

  /// No description provided for @syncNever.
  ///
  /// In ar, this message translates to:
  /// **'لم تتم بعد'**
  String get syncNever;

  /// No description provided for @syncPendingTitle.
  ///
  /// In ar, this message translates to:
  /// **'تغييرات معلّقة'**
  String get syncPendingTitle;

  /// No description provided for @syncPendingCount.
  ///
  /// In ar, this message translates to:
  /// **'{count}'**
  String syncPendingCount(int count);

  /// No description provided for @syncNowAction.
  ///
  /// In ar, this message translates to:
  /// **'مزامنة الآن'**
  String get syncNowAction;

  /// No description provided for @syncNowSuccess.
  ///
  /// In ar, this message translates to:
  /// **'تمت المزامنة بنجاح'**
  String get syncNowSuccess;

  /// No description provided for @syncNowFailed.
  ///
  /// In ar, this message translates to:
  /// **'تعذّرت المزامنة. تحقق من اتصالك وحاول مجددًا.'**
  String get syncNowFailed;

  /// No description provided for @syncModeScheduledHint.
  ///
  /// In ar, this message translates to:
  /// **'التغييرات تُحفظ محلياً وتُرفع وتُنزّل في الوقت المحدد'**
  String get syncModeScheduledHint;

  /// No description provided for @authErrorPermissionDenied.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر حفظ البيانات بسبب صلاحيات الحساب. حدّث التطبيق أو تحقق من إعدادات Firestore.'**
  String get authErrorPermissionDenied;

  /// No description provided for @authErrorWrongPassword.
  ///
  /// In ar, this message translates to:
  /// **'كلمة المرور غير صحيحة. تحقق منها وحاول مجددًا.'**
  String get authErrorWrongPassword;

  /// No description provided for @authErrorExpiredLink.
  ///
  /// In ar, this message translates to:
  /// **'انتهت صلاحية الرابط أو تم استخدامه. اطلب رابطًا جديدًا.'**
  String get authErrorExpiredLink;

  /// No description provided for @completionContinue.
  ///
  /// In ar, this message translates to:
  /// **'متابعة'**
  String get completionContinue;

  /// No description provided for @completionFinish.
  ///
  /// In ar, this message translates to:
  /// **'إنهاء'**
  String get completionFinish;

  /// No description provided for @completionUsernameTitle.
  ///
  /// In ar, this message translates to:
  /// **'اختر اسم المستخدم'**
  String get completionUsernameTitle;

  /// No description provided for @completionDisplayTitle.
  ///
  /// In ar, this message translates to:
  /// **'الاسم الظاهر'**
  String get completionDisplayTitle;

  /// No description provided for @completionBirthTitle.
  ///
  /// In ar, this message translates to:
  /// **'تاريخ الميلاد'**
  String get completionBirthTitle;

  /// No description provided for @completionCountryTitle.
  ///
  /// In ar, this message translates to:
  /// **'الدولة'**
  String get completionCountryTitle;

  /// No description provided for @completionPhotoChange.
  ///
  /// In ar, this message translates to:
  /// **'تغيير الصورة'**
  String get completionPhotoChange;

  /// No description provided for @completionPhotoRemove.
  ///
  /// In ar, this message translates to:
  /// **'إزالة الصورة'**
  String get completionPhotoRemove;

  /// No description provided for @completionSignOutConfirmTitle.
  ///
  /// In ar, this message translates to:
  /// **'تسجيل الخروج؟'**
  String get completionSignOutConfirmTitle;

  /// No description provided for @completionSignOutConfirmBody.
  ///
  /// In ar, this message translates to:
  /// **'إذا خرجت الآن سيبقى حسابك ناقصًا، وسنطلب منك إكمال الملف عند الدخول مرة أخرى.'**
  String get completionSignOutConfirmBody;

  /// No description provided for @unlinkAction.
  ///
  /// In ar, this message translates to:
  /// **'إلغاء الربط'**
  String get unlinkAction;

  /// No description provided for @unlinkProviderTitle.
  ///
  /// In ar, this message translates to:
  /// **'إلغاء ربط {provider}؟'**
  String unlinkProviderTitle(String provider);

  /// No description provided for @unlinkProviderBody.
  ///
  /// In ar, this message translates to:
  /// **'لن تتمكن بعد الآن من استخدام {provider} للدخول إلى هذا الحساب.'**
  String unlinkProviderBody(String provider);

  /// No description provided for @providerUnlinked.
  ///
  /// In ar, this message translates to:
  /// **'تم إلغاء ربط المزوّد'**
  String get providerUnlinked;

  /// No description provided for @backToTopTooltip.
  ///
  /// In ar, this message translates to:
  /// **'العودة إلى الأعلى'**
  String get backToTopTooltip;

  /// No description provided for @settingsGroupWatch.
  ///
  /// In ar, this message translates to:
  /// **'المشاهدة'**
  String get settingsGroupWatch;

  /// No description provided for @settingsGroupApp.
  ///
  /// In ar, this message translates to:
  /// **'التطبيق'**
  String get settingsGroupApp;

  /// No description provided for @settingsGroupOther.
  ///
  /// In ar, this message translates to:
  /// **'أخرى'**
  String get settingsGroupOther;

  /// No description provided for @settingsSectionPrivacy.
  ///
  /// In ar, this message translates to:
  /// **'الخصوصية والأمان'**
  String get settingsSectionPrivacy;

  /// No description provided for @settingsSectionHelp.
  ///
  /// In ar, this message translates to:
  /// **'المساعدة'**
  String get settingsSectionHelp;

  /// No description provided for @settingsHelpGuide.
  ///
  /// In ar, this message translates to:
  /// **'دليل الاستخدام'**
  String get settingsHelpGuide;

  /// No description provided for @settingsHelpFaq.
  ///
  /// In ar, this message translates to:
  /// **'الأسئلة الشائعة'**
  String get settingsHelpFaq;

  /// No description provided for @settingsHelpGuideHint.
  ///
  /// In ar, this message translates to:
  /// **'كيف تشاهد وتنزّل وتحفظ أعمالك'**
  String get settingsHelpGuideHint;

  /// No description provided for @settingsReset.
  ///
  /// In ar, this message translates to:
  /// **'إعادة ضبط الإعدادات'**
  String get settingsReset;

  /// No description provided for @settingsResetTitle.
  ///
  /// In ar, this message translates to:
  /// **'إعادة ضبط الإعدادات؟'**
  String get settingsResetTitle;

  /// No description provided for @settingsResetBody.
  ///
  /// In ar, this message translates to:
  /// **'ستعود خيارات المظهر واللغة والمشغّل والتنزيل والإشعارات إلى الافتراضي. تبقى مكتبتك وتنزيلاتك وحسابك كما هي.'**
  String get settingsResetBody;

  /// No description provided for @settingsResetDone.
  ///
  /// In ar, this message translates to:
  /// **'أُعيد ضبط الإعدادات'**
  String get settingsResetDone;

  /// No description provided for @helpContactTitle.
  ///
  /// In ar, this message translates to:
  /// **'تواصل معنا'**
  String get helpContactTitle;

  /// No description provided for @helpContactBody.
  ///
  /// In ar, this message translates to:
  /// **'لم تجد إجابة؟ راسلنا على {email}.'**
  String helpContactBody(Object email);

  /// No description provided for @offlineStrip.
  ///
  /// In ar, this message translates to:
  /// **'لا يوجد اتصال بالإنترنت — نعرض المحتوى المحفوظ.'**
  String get offlineStrip;

  /// No description provided for @newBadge.
  ///
  /// In ar, this message translates to:
  /// **'جديد'**
  String get newBadge;

  /// No description provided for @playerLoading.
  ///
  /// In ar, this message translates to:
  /// **'جارٍ تحضير الحلقة…'**
  String get playerLoading;

  /// No description provided for @playbackErrorOffline.
  ///
  /// In ar, this message translates to:
  /// **'لا يوجد اتصال بالإنترنت'**
  String get playbackErrorOffline;

  /// No description provided for @playbackErrorNoLinks.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد روابط متاحة لهذه الحلقة'**
  String get playbackErrorNoLinks;

  /// No description provided for @playbackErrorGeo.
  ///
  /// In ar, this message translates to:
  /// **'هذه الحلقة غير متاحة في منطقتك'**
  String get playbackErrorGeo;

  /// No description provided for @playbackErrorExpired.
  ///
  /// In ar, this message translates to:
  /// **'انتهت صلاحية الرابط، حاول مجددًا'**
  String get playbackErrorExpired;

  /// No description provided for @playbackErrorDecode.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر فك ترميز الفيديو'**
  String get playbackErrorDecode;

  /// No description provided for @playbackErrorServer.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر الاتصال بالسيرفر'**
  String get playbackErrorServer;

  /// No description provided for @serverSwitchFailed.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر تشغيل السيرفر. تمت العودة إلى السيرفر السابق.'**
  String get serverSwitchFailed;

  /// No description provided for @serversEmpty.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد سيرفرات جاهزة الآن'**
  String get serversEmpty;

  /// No description provided for @serverSwitched.
  ///
  /// In ar, this message translates to:
  /// **'تم التبديل إلى {server}'**
  String serverSwitched(Object server);

  /// No description provided for @playbackStalled.
  ///
  /// In ar, this message translates to:
  /// **'توقّف التشغيل'**
  String get playbackStalled;

  /// No description provided for @playbackManualHint.
  ///
  /// In ar, this message translates to:
  /// **'اختر سيرفراً أو جودة أخرى من إعدادات المشغّل، ثم اضغط إعادة المحاولة.'**
  String get playbackManualHint;

  /// No description provided for @moreTooltip.
  ///
  /// In ar, this message translates to:
  /// **'المزيد'**
  String get moreTooltip;

  /// No description provided for @episodesTooltip.
  ///
  /// In ar, this message translates to:
  /// **'الحلقات'**
  String get episodesTooltip;

  /// No description provided for @rotationLockOn.
  ///
  /// In ar, this message translates to:
  /// **'قفل التدوير مفعّل'**
  String get rotationLockOn;

  /// No description provided for @rotationLockOff.
  ///
  /// In ar, this message translates to:
  /// **'قفل التدوير متوقف'**
  String get rotationLockOff;

  /// No description provided for @screenshotTooltip.
  ///
  /// In ar, this message translates to:
  /// **'لقطة شاشة'**
  String get screenshotTooltip;

  /// No description provided for @screenshotSaved.
  ///
  /// In ar, this message translates to:
  /// **'حُفظت اللقطة في معرض Anilord'**
  String get screenshotSaved;

  /// No description provided for @screenshotFailed.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر حفظ اللقطة'**
  String get screenshotFailed;

  /// No description provided for @settingsSectionServer.
  ///
  /// In ar, this message translates to:
  /// **'السيرفر'**
  String get settingsSectionServer;

  /// No description provided for @settingsSectionAudio.
  ///
  /// In ar, this message translates to:
  /// **'الصوت'**
  String get settingsSectionAudio;

  /// No description provided for @settingsSectionPicture.
  ///
  /// In ar, this message translates to:
  /// **'الصورة'**
  String get settingsSectionPicture;

  /// No description provided for @settingsSectionOptions.
  ///
  /// In ar, this message translates to:
  /// **'خيارات'**
  String get settingsSectionOptions;

  /// No description provided for @fallbackQuality.
  ///
  /// In ar, this message translates to:
  /// **'الجودة الاحتياطية'**
  String get fallbackQuality;

  /// No description provided for @audioTracks.
  ///
  /// In ar, this message translates to:
  /// **'المسارات الصوتية'**
  String get audioTracks;

  /// No description provided for @audioTrackDefault.
  ///
  /// In ar, this message translates to:
  /// **'المسار الافتراضي'**
  String get audioTrackDefault;

  /// No description provided for @loudnessNormalize.
  ///
  /// In ar, this message translates to:
  /// **'تطبيع الصوت'**
  String get loudnessNormalize;

  /// No description provided for @dialogueBoost.
  ///
  /// In ar, this message translates to:
  /// **'تقوية الحوار'**
  String get dialogueBoost;

  /// No description provided for @aspectFit.
  ///
  /// In ar, this message translates to:
  /// **'ملاءمة'**
  String get aspectFit;

  /// No description provided for @aspect169.
  ///
  /// In ar, this message translates to:
  /// **'16:9'**
  String get aspect169;

  /// No description provided for @aspect43.
  ///
  /// In ar, this message translates to:
  /// **'4:3'**
  String get aspect43;

  /// No description provided for @nightFilter.
  ///
  /// In ar, this message translates to:
  /// **'الفلتر الدافئ'**
  String get nightFilter;

  /// No description provided for @skipOutro.
  ///
  /// In ar, this message translates to:
  /// **'تخطّي النهاية'**
  String get skipOutro;

  /// No description provided for @lastEpisode.
  ///
  /// In ar, this message translates to:
  /// **'الحلقة الأخيرة'**
  String get lastEpisode;

  /// No description provided for @nextCardStartsIn.
  ///
  /// In ar, this message translates to:
  /// **'بعد {seconds} ث'**
  String nextCardStartsIn(int seconds);

  /// No description provided for @episodesPanelTitle.
  ///
  /// In ar, this message translates to:
  /// **'الحلقات'**
  String get episodesPanelTitle;

  /// No description provided for @jumpToEpisodeHint.
  ///
  /// In ar, this message translates to:
  /// **'رقم الحلقة'**
  String get jumpToEpisodeHint;

  /// No description provided for @seasonLabel.
  ///
  /// In ar, this message translates to:
  /// **'الموسم {number}'**
  String seasonLabel(int number);

  /// No description provided for @allSeasons.
  ///
  /// In ar, this message translates to:
  /// **'كل المواسم'**
  String get allSeasons;

  /// No description provided for @watchedStatus.
  ///
  /// In ar, this message translates to:
  /// **'تمت المشاهدة'**
  String get watchedStatus;

  /// No description provided for @watchingStatus.
  ///
  /// In ar, this message translates to:
  /// **'جارٍ المشاهدة'**
  String get watchingStatus;

  /// No description provided for @downloadedStatus.
  ///
  /// In ar, this message translates to:
  /// **'مُحمّلة'**
  String get downloadedStatus;

  /// No description provided for @currentStatus.
  ///
  /// In ar, this message translates to:
  /// **'الحالية'**
  String get currentStatus;

  /// No description provided for @playerNoSubtitles.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد ترجمات متاحة'**
  String get playerNoSubtitles;

  /// No description provided for @gestureDoubleTap.
  ///
  /// In ar, this message translates to:
  /// **'الضغط المزدوج للتقديم'**
  String get gestureDoubleTap;

  /// No description provided for @gestureVertical.
  ///
  /// In ar, this message translates to:
  /// **'سحب الصوت والسطوع'**
  String get gestureVertical;

  /// No description provided for @gestureBoost.
  ///
  /// In ar, this message translates to:
  /// **'الضغط المطوّل للسرعة'**
  String get gestureBoost;

  /// No description provided for @gesturePinch.
  ///
  /// In ar, this message translates to:
  /// **'القرص للتكبير'**
  String get gesturePinch;

  /// No description provided for @backgroundAudio.
  ///
  /// In ar, this message translates to:
  /// **'متابعة الصوت في الخلفية'**
  String get backgroundAudio;

  /// No description provided for @playerEndsAt.
  ///
  /// In ar, this message translates to:
  /// **'ينتهي {time}'**
  String playerEndsAt(String time);

  /// No description provided for @pause.
  ///
  /// In ar, this message translates to:
  /// **'إيقاف مؤقت'**
  String get pause;

  /// No description provided for @voiceSearch.
  ///
  /// In ar, this message translates to:
  /// **'بحث صوتي'**
  String get voiceSearch;

  /// No description provided for @voicePermissionDenied.
  ///
  /// In ar, this message translates to:
  /// **'لم يتم منح إذن الميكروفون. افتح الإعدادات لتمكينه.'**
  String get voicePermissionDenied;

  /// No description provided for @voiceOpenSettings.
  ///
  /// In ar, this message translates to:
  /// **'فتح الإعدادات'**
  String get voiceOpenSettings;

  /// No description provided for @voiceNoSpeechService.
  ///
  /// In ar, this message translates to:
  /// **'التعرّف على الصوت غير متاح على هذا الجهاز.'**
  String get voiceNoSpeechService;

  /// No description provided for @voiceNoInternet.
  ///
  /// In ar, this message translates to:
  /// **'يلزم اتصال بالإنترنت لخدمة التعرّف على الصوت.'**
  String get voiceNoInternet;

  /// No description provided for @voiceRecognitionError.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر التعرّف على الصوت. حاول مرة أخرى.'**
  String get voiceRecognitionError;

  /// No description provided for @voiceBusy.
  ///
  /// In ar, this message translates to:
  /// **'محرك التعرّف مشغول. حاول لاحقاً.'**
  String get voiceBusy;

  /// No description provided for @voiceNoSpeechDetected.
  ///
  /// In ar, this message translates to:
  /// **'لم أسمع شيئاً، حاول مرة أخرى.'**
  String get voiceNoSpeechDetected;

  /// No description provided for @voiceInitializing.
  ///
  /// In ar, this message translates to:
  /// **'جارٍ التهيئة…'**
  String get voiceInitializing;

  /// No description provided for @voiceListeningNow.
  ///
  /// In ar, this message translates to:
  /// **'تحدّث الآن'**
  String get voiceListeningNow;

  /// No description provided for @voiceProcessing.
  ///
  /// In ar, this message translates to:
  /// **'جارٍ المعالجة…'**
  String get voiceProcessing;

  /// No description provided for @voiceListeningIndicator.
  ///
  /// In ar, this message translates to:
  /// **'جارٍ الاستماع…'**
  String get voiceListeningIndicator;

  /// No description provided for @voiceRetry.
  ///
  /// In ar, this message translates to:
  /// **'إعادة المحاولة'**
  String get voiceRetry;

  /// No description provided for @voiceContinue.
  ///
  /// In ar, this message translates to:
  /// **'متابعة'**
  String get voiceContinue;

  /// No description provided for @voiceClose.
  ///
  /// In ar, this message translates to:
  /// **'إغلاق'**
  String get voiceClose;

  /// No description provided for @voiceStop.
  ///
  /// In ar, this message translates to:
  /// **'إنهاء'**
  String get voiceStop;

  /// No description provided for @voiceCancel.
  ///
  /// In ar, this message translates to:
  /// **'إلغاء البحث الصوتي'**
  String get voiceCancel;

  /// No description provided for @voicePermissionRationale.
  ///
  /// In ar, this message translates to:
  /// **'يحتاج البحث الصوتي إلى الميكروفون لتحويل كلامك إلى نص. لا يُسجَّل شيء بعد انتهاء البحث.'**
  String get voicePermissionRationale;

  /// No description provided for @voicePermanentlyDenied.
  ///
  /// In ar, this message translates to:
  /// **'إذن الميكروفون مرفوض. فعّله من إعدادات التطبيق ثم حاول مرة أخرى.'**
  String get voicePermanentlyDenied;

  /// No description provided for @voiceNoLocales.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد لغة تعرّف صوتي مثبتة على هذا الجهاز.'**
  String get voiceNoLocales;

  /// No description provided for @voiceLanguageTitle.
  ///
  /// In ar, this message translates to:
  /// **'لغة البحث الصوتي'**
  String get voiceLanguageTitle;

  /// No description provided for @voiceLanguageApp.
  ///
  /// In ar, this message translates to:
  /// **'لغة التطبيق'**
  String get voiceLanguageApp;

  /// No description provided for @voiceLanguageMore.
  ///
  /// In ar, this message translates to:
  /// **'المزيد من اللغات'**
  String get voiceLanguageMore;

  /// No description provided for @voiceLanguageSearch.
  ///
  /// In ar, this message translates to:
  /// **'ابحث عن لغة'**
  String get voiceLanguageSearch;

  /// No description provided for @voiceLanguageEmpty.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد لغة مطابقة.'**
  String get voiceLanguageEmpty;

  /// No description provided for @serverQualityGood.
  ///
  /// In ar, this message translates to:
  /// **'جيد'**
  String get serverQualityGood;

  /// No description provided for @serverQualityMedium.
  ///
  /// In ar, this message translates to:
  /// **'متوسط'**
  String get serverQualityMedium;

  /// No description provided for @serverQualityWeak.
  ///
  /// In ar, this message translates to:
  /// **'ضعيف'**
  String get serverQualityWeak;

  /// No description provided for @serverQualityUnavailable.
  ///
  /// In ar, this message translates to:
  /// **'غير متاح'**
  String get serverQualityUnavailable;

  /// No description provided for @serverQualityUnmeasured.
  ///
  /// In ar, this message translates to:
  /// **'غير مُقاس'**
  String get serverQualityUnmeasured;

  /// No description provided for @reportProblemTypePlayback.
  ///
  /// In ar, this message translates to:
  /// **'الحلقة لا تعمل'**
  String get reportProblemTypePlayback;

  /// No description provided for @reportProblemTypeQuality.
  ///
  /// In ar, this message translates to:
  /// **'جودة سيئة'**
  String get reportProblemTypeQuality;

  /// No description provided for @reportProblemTypeSubtitles.
  ///
  /// In ar, this message translates to:
  /// **'ترجمة خاطئة'**
  String get reportProblemTypeSubtitles;

  /// No description provided for @reportProblemTypeAudioSync.
  ///
  /// In ar, this message translates to:
  /// **'الصوت غير متزامن'**
  String get reportProblemTypeAudioSync;

  /// No description provided for @reportProblemTypeWrongInfo.
  ///
  /// In ar, this message translates to:
  /// **'معلومات خاطئة'**
  String get reportProblemTypeWrongInfo;

  /// No description provided for @reportProblemTypeOther.
  ///
  /// In ar, this message translates to:
  /// **'أخرى'**
  String get reportProblemTypeOther;

  /// No description provided for @reportProblemFailed.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر إرسال البلاغ. تحقق من اتصالك وحاول مجددًا.'**
  String get reportProblemFailed;

  /// No description provided for @authErrorTransient.
  ///
  /// In ar, this message translates to:
  /// **'الخادم مشغول. حاول مجددًا.'**
  String get authErrorTransient;

  /// No description provided for @profileUnknownTitle.
  ///
  /// In ar, this message translates to:
  /// **'جارٍ التحقق من حسابك…'**
  String get profileUnknownTitle;

  /// No description provided for @profileUnknownBody.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر قراءة ملفك الآن. سنعيد المحاولة تلقائيًا.'**
  String get profileUnknownBody;

  /// No description provided for @deletionResumeTitle.
  ///
  /// In ar, this message translates to:
  /// **'إكمال حذف الحساب'**
  String get deletionResumeTitle;

  /// No description provided for @deletionResumeBody.
  ///
  /// In ar, this message translates to:
  /// **'بدأ حذف حسابك ولم يكتمل. أعد تسجيل الدخول لإكماله.'**
  String get deletionResumeBody;

  /// No description provided for @toastLibraryAddedTo.
  ///
  /// In ar, this message translates to:
  /// **'أُضيف إلى {section}'**
  String toastLibraryAddedTo(String section);

  /// No description provided for @toastLibraryRemoved.
  ///
  /// In ar, this message translates to:
  /// **'أُزيل من المكتبة'**
  String get toastLibraryRemoved;

  /// No description provided for @toastLibraryMoved.
  ///
  /// In ar, this message translates to:
  /// **'نُقل إلى {section}'**
  String toastLibraryMoved(String section);

  /// No description provided for @toastLibrarySaveFailed.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر الحفظ في المكتبة'**
  String get toastLibrarySaveFailed;

  /// No description provided for @toastContinueRemoved.
  ///
  /// In ar, this message translates to:
  /// **'أُزيل من متابعة المشاهدة'**
  String get toastContinueRemoved;

  /// No description provided for @toastTitleCopied.
  ///
  /// In ar, this message translates to:
  /// **'نُسخ الاسم'**
  String get toastTitleCopied;

  /// No description provided for @toastReportCopied.
  ///
  /// In ar, this message translates to:
  /// **'نُسخ التقرير'**
  String get toastReportCopied;

  /// No description provided for @toastActionFailed.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر الإتمام'**
  String get toastActionFailed;

  /// No description provided for @toastGameAlreadyClaimed.
  String get toastGameAlreadyClaimed;

  /// No description provided for @toastGameDailyLimit.
  String get toastGameDailyLimit;

  /// No description provided for @toastGameTaskIncomplete.
  String get toastGameTaskIncomplete;

  /// No description provided for @toastGameNotEnoughCoins.
  String get toastGameNotEnoughCoins;

  /// No description provided for @toastGameUnavailable.
  String get toastGameUnavailable;

  /// No description provided for @toastGameVerifyEmail.
  String get toastGameVerifyEmail;

  /// No description provided for @toastReportSent.
  ///
  /// In ar, this message translates to:
  /// **'أُرسل البلاغ'**
  String get toastReportSent;

  /// No description provided for @toastReportFailed.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر إرسال البلاغ'**
  String get toastReportFailed;

  /// No description provided for @toastReportLimit.
  ///
  /// In ar, this message translates to:
  /// **'تجاوزت الحد اليومي (3 بلاغات)'**
  String get toastReportLimit;

  /// No description provided for @toastReportSignIn.
  ///
  /// In ar, this message translates to:
  /// **'سجّل الدخول أولاً'**
  String get toastReportSignIn;

  /// No description provided for @toastDownloadStarted.
  ///
  /// In ar, this message translates to:
  /// **'بدأ التنزيل'**
  String get toastDownloadStarted;

  /// No description provided for @toastDownloadDeleted.
  ///
  /// In ar, this message translates to:
  /// **'حُذف التنزيل'**
  String get toastDownloadDeleted;

  /// No description provided for @toastDownloadStartFailed.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر بدء التنزيل'**
  String get toastDownloadStartFailed;

  /// No description provided for @toastDownloadsPaused.
  ///
  /// In ar, this message translates to:
  /// **'أُوقفت التنزيلات مؤقتاً'**
  String get toastDownloadsPaused;

  /// No description provided for @toastSettingsReset.
  ///
  /// In ar, this message translates to:
  /// **'أُعيد ضبط الإعدادات'**
  String get toastSettingsReset;

  /// No description provided for @toastCacheCleared.
  ///
  /// In ar, this message translates to:
  /// **'حُرّر {size}'**
  String toastCacheCleared(String size);

  /// No description provided for @toastUpdateCheckFailed.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر التحقق من التحديث'**
  String get toastUpdateCheckFailed;

  /// No description provided for @toastNotificationsBlocked.
  ///
  /// In ar, this message translates to:
  /// **'الإشعارات محظورة'**
  String get toastNotificationsBlocked;

  /// No description provided for @toastAdultLocked.
  ///
  /// In ar, this message translates to:
  /// **'غير متاح لأقل من 18 سنة'**
  String get toastAdultLocked;

  /// No description provided for @toastDiagnosticsCleared.
  ///
  /// In ar, this message translates to:
  /// **'مُسح السجل'**
  String get toastDiagnosticsCleared;

  /// No description provided for @toastDiagnosticsEmpty.
  ///
  /// In ar, this message translates to:
  /// **'لا يوجد سجل بعد'**
  String get toastDiagnosticsEmpty;

  /// No description provided for @toastDiagnosticsExportFailed.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر تصدير السجل'**
  String get toastDiagnosticsExportFailed;

  /// No description provided for @toastSourceHealthEmpty.
  ///
  /// In ar, this message translates to:
  /// **'شغّل الفحص أولاً'**
  String get toastSourceHealthEmpty;

  /// No description provided for @toastNotificationRemoved.
  ///
  /// In ar, this message translates to:
  /// **'حُذف الإشعار'**
  String get toastNotificationRemoved;

  /// No description provided for @toastProfileUpdated.
  ///
  /// In ar, this message translates to:
  /// **'حُدّث الملف الشخصي'**
  String get toastProfileUpdated;

  /// No description provided for @toastNameUpdated.
  ///
  /// In ar, this message translates to:
  /// **'حُدّث الاسم الظاهر'**
  String get toastNameUpdated;

  /// No description provided for @toastUsernameUpdated.
  ///
  /// In ar, this message translates to:
  /// **'حُدّث اسم المستخدم'**
  String get toastUsernameUpdated;

  /// No description provided for @toastPasswordUpdated.
  ///
  /// In ar, this message translates to:
  /// **'حُدّثت كلمة المرور'**
  String get toastPasswordUpdated;

  /// No description provided for @toastProviderLinked.
  ///
  /// In ar, this message translates to:
  /// **'رُبط الحساب'**
  String get toastProviderLinked;

  /// No description provided for @toastProviderUnlinked.
  ///
  /// In ar, this message translates to:
  /// **'أُزيل الربط'**
  String get toastProviderUnlinked;

  /// No description provided for @toastPhotoRemoved.
  ///
  /// In ar, this message translates to:
  /// **'أُزيلت الصورة'**
  String get toastPhotoRemoved;

  /// No description provided for @toastPhotoTooLarge.
  ///
  /// In ar, this message translates to:
  /// **'الصورة كبيرة جداً'**
  String get toastPhotoTooLarge;

  /// No description provided for @toastAvatarPickFailed.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر اختيار الصورة'**
  String get toastAvatarPickFailed;

  /// No description provided for @toastAccountDeleted.
  ///
  /// In ar, this message translates to:
  /// **'حُذف الحساب'**
  String get toastAccountDeleted;

  /// No description provided for @toastBirthDateLocked.
  ///
  /// In ar, this message translates to:
  /// **'تاريخ الميلاد محفوظ'**
  String get toastBirthDateLocked;

  /// No description provided for @toastCountryLocked.
  ///
  /// In ar, this message translates to:
  /// **'الدولة محفوظة'**
  String get toastCountryLocked;

  /// No description provided for @toastSyncModeUpdated.
  ///
  /// In ar, this message translates to:
  /// **'حُدّث وضع المزامنة'**
  String get toastSyncModeUpdated;

  /// No description provided for @toastSyncFailed.
  ///
  /// In ar, this message translates to:
  /// **'تعذّرت المزامنة'**
  String get toastSyncFailed;

  /// No description provided for @toastSignOutPending.
  ///
  /// In ar, this message translates to:
  /// **'تعذر إرسال بعض التغييرات'**
  String get toastSignOutPending;

  /// No description provided for @toastSignedIn.
  ///
  /// In ar, this message translates to:
  /// **'سُجّل الدخول'**
  String get toastSignedIn;

  /// No description provided for @toastSignInCancelled.
  ///
  /// In ar, this message translates to:
  /// **'أُلغي تسجيل الدخول'**
  String get toastSignInCancelled;

  /// No description provided for @toastSessionEnded.
  ///
  /// In ar, this message translates to:
  /// **'انتهت الجلسة'**
  String get toastSessionEnded;

  /// No description provided for @toastEmailVerificationSent.
  ///
  /// In ar, this message translates to:
  /// **'أُرسل رابط التحقق'**
  String get toastEmailVerificationSent;

  /// No description provided for @toastEmailVerified.
  ///
  /// In ar, this message translates to:
  /// **'تم التحقق من البريد'**
  String get toastEmailVerified;

  /// No description provided for @toastAuthWrongCredentials.
  ///
  /// In ar, this message translates to:
  /// **'بيانات الدخول غير صحيحة'**
  String get toastAuthWrongCredentials;

  /// No description provided for @toastAuthEmailInUse.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر استخدام هذا البريد'**
  String get toastAuthEmailInUse;

  /// No description provided for @toastAuthUsernameTaken.
  ///
  /// In ar, this message translates to:
  /// **'اسم المستخدم محجوز'**
  String get toastAuthUsernameTaken;

  /// No description provided for @toastAuthWeakPassword.
  ///
  /// In ar, this message translates to:
  /// **'كلمة المرور ضعيفة'**
  String get toastAuthWeakPassword;

  /// No description provided for @toastAuthUserNotFound.
  ///
  /// In ar, this message translates to:
  /// **'بيانات الدخول غير صحيحة'**
  String get toastAuthUserNotFound;

  /// No description provided for @toastAuthAgeRestricted.
  ///
  /// In ar, this message translates to:
  /// **'العمر أقل من المسموح'**
  String get toastAuthAgeRestricted;

  /// No description provided for @toastAuthSignInFailed.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر تسجيل الدخول'**
  String get toastAuthSignInFailed;

  /// No description provided for @toastAuthEmailNotVerified.
  ///
  /// In ar, this message translates to:
  /// **'تحقّق من بريدك أولاً'**
  String get toastAuthEmailNotVerified;

  /// No description provided for @toastAuthMethodUnavailable.
  ///
  /// In ar, this message translates to:
  /// **'الطريقة غير متاحة'**
  String get toastAuthMethodUnavailable;

  /// No description provided for @toastAuthAccountDisabled.
  ///
  /// In ar, this message translates to:
  /// **'الحساب موقوف'**
  String get toastAuthAccountDisabled;

  /// No description provided for @toastAuthSignInAgain.
  ///
  /// In ar, this message translates to:
  /// **'سجّل الدخول مجدداً'**
  String get toastAuthSignInAgain;

  /// No description provided for @toastAuthEmailFirst.
  ///
  /// In ar, this message translates to:
  /// **'سجّل بالبريد أولاً'**
  String get toastAuthEmailFirst;

  /// No description provided for @toastAuthCooldown.
  ///
  /// In ar, this message translates to:
  /// **'متاح بدءاً من {date}'**
  String toastAuthCooldown(String date);

  /// No description provided for @toastAuthPlayServices.
  ///
  /// In ar, this message translates to:
  /// **'حدّث خدمات جوجل بلاي'**
  String get toastAuthPlayServices;

  /// No description provided for @toastFieldInvalidEmail.
  ///
  /// In ar, this message translates to:
  /// **'بريد غير صالح'**
  String get toastFieldInvalidEmail;

  /// No description provided for @toastFieldPasswordMismatch.
  ///
  /// In ar, this message translates to:
  /// **'كلمتا المرور مختلفتان'**
  String get toastFieldPasswordMismatch;

  /// No description provided for @toastFieldDisplayName.
  ///
  /// In ar, this message translates to:
  /// **'أدخل الاسم الظاهر'**
  String get toastFieldDisplayName;

  /// No description provided for @toastFieldUsername.
  ///
  /// In ar, this message translates to:
  /// **'اسم المستخدم غير صالح'**
  String get toastFieldUsername;

  /// No description provided for @toastFieldBirthDate.
  ///
  /// In ar, this message translates to:
  /// **'اختر تاريخ الميلاد'**
  String get toastFieldBirthDate;

  /// No description provided for @toastFieldCountry.
  ///
  /// In ar, this message translates to:
  /// **'اختر الدولة'**
  String get toastFieldCountry;

  /// No description provided for @toastScreenshotSaved.
  ///
  /// In ar, this message translates to:
  /// **'حُفظت الصورة'**
  String get toastScreenshotSaved;

  /// No description provided for @toastScreenshotFailed.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر حفظ الصورة'**
  String get toastScreenshotFailed;

  /// No description provided for @toastNoResults.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد نتائج'**
  String get toastNoResults;

  /// No description provided for @toastErrorOffline.
  ///
  /// In ar, this message translates to:
  /// **'لا يوجد اتصال'**
  String get toastErrorOffline;

  /// No description provided for @toastErrorTimeout.
  ///
  /// In ar, this message translates to:
  /// **'انتهت المهلة'**
  String get toastErrorTimeout;

  /// No description provided for @toastErrorSourceDown.
  ///
  /// In ar, this message translates to:
  /// **'المحتوى غير متاح'**
  String get toastErrorSourceDown;

  /// No description provided for @toastErrorPermission.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد صلاحية'**
  String get toastErrorPermission;

  /// No description provided for @toastErrorQuota.
  ///
  /// In ar, this message translates to:
  /// **'تجاوزت الحد اليومي'**
  String get toastErrorQuota;

  /// No description provided for @toastErrorNotFound.
  ///
  /// In ar, this message translates to:
  /// **'غير موجود'**
  String get toastErrorNotFound;

  /// No description provided for @toastErrorBusy.
  ///
  /// In ar, this message translates to:
  /// **'الخدمة مشغولة'**
  String get toastErrorBusy;

  /// No description provided for @toastErrorUnknown.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر الإتمام'**
  String get toastErrorUnknown;

  /// No description provided for @toastUpToDate.
  ///
  /// In ar, this message translates to:
  /// **'أنت على أحدث إصدار'**
  String get toastUpToDate;

  /// No description provided for @toastChangelogEmpty.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد ملاحظات'**
  String get toastChangelogEmpty;

  /// No description provided for @downloadNoLinks.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد روابط متاحة لهذه الحلقة'**
  String get downloadNoLinks;

  /// No description provided for @downloadOffline.
  ///
  /// In ar, this message translates to:
  /// **'لا يوجد اتصال بالإنترنت'**
  String get downloadOffline;

  /// No description provided for @downloadPermissionNeeded.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر بدء التنزيل؛ تحقّق من أذونات الإشعارات والبطارية'**
  String get downloadPermissionNeeded;

  /// No description provided for @downloadSourceUnavailable.
  ///
  /// In ar, this message translates to:
  /// **'المصدر غير متاح الآن'**
  String get downloadSourceUnavailable;

  /// No description provided for @downloadExists.
  ///
  /// In ar, this message translates to:
  /// **'هذه الحلقة قيد التنزيل بالفعل'**
  String get downloadExists;

  /// No description provided for @downloadEpisodeNotFound.
  ///
  /// In ar, this message translates to:
  /// **'لم يُعثر على هذه الحلقة في العمل'**
  String get downloadEpisodeNotFound;

  /// No description provided for @downloadQualityUnavailable.
  ///
  /// In ar, this message translates to:
  /// **'الجودة المختارة غير متاحة'**
  String get downloadQualityUnavailable;

  /// No description provided for @downloadWifiOnly.
  ///
  /// In ar, this message translates to:
  /// **'التنزيل عبر Wi-Fi فقط'**
  String get downloadWifiOnly;

  /// No description provided for @downloadSourceDisabled.
  ///
  /// In ar, this message translates to:
  /// **'هذا المصدر معطّل أو أُزيل'**
  String get downloadSourceDisabled;

  /// No description provided for @downloadAdultHidden.
  ///
  /// In ar, this message translates to:
  /// **'هذا المحتوى مخفي بإعدادات المحتوى'**
  String get downloadAdultHidden;

  /// No description provided for @downloadUnknown.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر التنزيل'**
  String get downloadUnknown;

  /// No description provided for @toastDownloadActionFailed.
  ///
  /// In ar, this message translates to:
  /// **'{message}'**
  String toastDownloadActionFailed(String message);

  /// No description provided for @continueOnMobileAction.
  ///
  /// In ar, this message translates to:
  /// **'متابعة عبر بيانات الجوال'**
  String get continueOnMobileAction;

  /// No description provided for @toastDownloadPreparing.
  ///
  /// In ar, this message translates to:
  /// **'جارٍ التحضير'**
  String get toastDownloadPreparing;

  /// No description provided for @didYouMean.
  ///
  /// In ar, this message translates to:
  /// **'هل تقصد: {query}؟'**
  String didYouMean(String query);

  /// No description provided for @downloadFastest.
  ///
  /// In ar, this message translates to:
  /// **'الأسرع'**
  String get downloadFastest;

  /// No description provided for @downloadRestartedChanged.
  ///
  /// In ar, this message translates to:
  /// **'تغيّر الملف على السيرفر، أُعيد التنزيل من البداية'**
  String get downloadRestartedChanged;

  /// No description provided for @settingsSmartDownload.
  ///
  /// In ar, this message translates to:
  /// **'التنزيل الذكي'**
  String get settingsSmartDownload;

  /// No description provided for @settingsSmartDownloadFooter.
  ///
  /// In ar, this message translates to:
  /// **'ينزّل الحلقات الجديدة لأعمال «مكتبتي» فقط'**
  String get settingsSmartDownloadFooter;

  /// No description provided for @guestViewOnly.
  ///
  /// In ar, this message translates to:
  /// **'المشاهدة متاحة كضيف.'**
  String get guestViewOnly;

  /// No description provided for @settingsWhatsNew.
  ///
  /// In ar, this message translates to:
  /// **'ما الجديد'**
  String get settingsWhatsNew;

  /// No description provided for @updateSectionTitle.
  ///
  /// In ar, this message translates to:
  /// **'التحديثات'**
  String get updateSectionTitle;

  /// No description provided for @updateRemindersToggle.
  ///
  /// In ar, this message translates to:
  /// **'تذكير بالتحديثات'**
  String get updateRemindersToggle;

  /// No description provided for @updateAvailableVersion.
  ///
  /// In ar, this message translates to:
  /// **'الإصدار {version} متاح'**
  String updateAvailableVersion(String version);

  /// No description provided for @updateAutoUpdate.
  ///
  /// In ar, this message translates to:
  /// **'التحديث التلقائي'**
  String get updateAutoUpdate;

  /// No description provided for @updateAutoUpdateWifiOnly.
  ///
  /// In ar, this message translates to:
  /// **'التنزيل عبر الواي فاي فقط'**
  String get updateAutoUpdateWifiOnly;

  /// No description provided for @updateNotesNew.
  ///
  /// In ar, this message translates to:
  /// **'جديد'**
  String get updateNotesNew;

  /// No description provided for @updateNotesFixes.
  ///
  /// In ar, this message translates to:
  /// **'إصلاحات'**
  String get updateNotesFixes;

  /// No description provided for @updateResumeAction.
  ///
  /// In ar, this message translates to:
  /// **'استئناف'**
  String get updateResumeAction;

  /// No description provided for @updateRetryAction.
  ///
  /// In ar, this message translates to:
  /// **'إعادة المحاولة'**
  String get updateRetryAction;

  /// No description provided for @updateVerifying.
  ///
  /// In ar, this message translates to:
  /// **'جارٍ التحقق من التنزيل...'**
  String get updateVerifying;

  /// No description provided for @updateReadyNotificationTitle.
  ///
  /// In ar, this message translates to:
  /// **'التحديث جاهز للتثبيت'**
  String get updateReadyNotificationTitle;

  /// No description provided for @updateDownloadReadyBody.
  ///
  /// In ar, this message translates to:
  /// **'تم تنزيل أنيلورد {version} وهو جاهز للتثبيت.'**
  String updateDownloadReadyBody(String version);

  /// No description provided for @updatePermissionNeeded.
  ///
  /// In ar, this message translates to:
  /// **'اسمح بتثبيت التطبيقات لإكمال التحديث.'**
  String get updatePermissionNeeded;

  /// No description provided for @updateInstallFailed.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر التحقق من ملف التحديث. اضغط إعادة المحاولة لتنزيله من جديد.'**
  String get updateInstallFailed;

  /// No description provided for @updateChecking.
  ///
  /// In ar, this message translates to:
  /// **'جارٍ التحقق من التحديثات...'**
  String get updateChecking;

  /// No description provided for @whatsNewTitle.
  ///
  /// In ar, this message translates to:
  /// **'ما الجديد'**
  String get whatsNewTitle;

  /// No description provided for @whatsNewTryNow.
  ///
  /// In ar, this message translates to:
  /// **'جرّبها الآن'**
  String get whatsNewTryNow;

  /// No description provided for @whatsNewReleaseLog.
  ///
  /// In ar, this message translates to:
  /// **'سجل الإصدارات'**
  String get whatsNewReleaseLog;

  /// No description provided for @whatsNewInstalled.
  ///
  /// In ar, this message translates to:
  /// **'المثبَّت'**
  String get whatsNewInstalled;

  /// No description provided for @whatsNewNotifyTitle.
  ///
  /// In ar, this message translates to:
  /// **'إشعارات أذكى'**
  String get whatsNewNotifyTitle;

  /// No description provided for @whatsNewNotifyDesc.
  ///
  /// In ar, this message translates to:
  /// **'قنوات منفصلة للحلقات الجديدة ومكتبتي والتحديثات والتنزيل. إشعارات مكتبتي بغلاف كبير وأولوية أعلى.'**
  String get whatsNewNotifyDesc;

  /// No description provided for @whatsNewUpdateTitle.
  ///
  /// In ar, this message translates to:
  /// **'تحديثات داخل التطبيق'**
  String get whatsNewUpdateTitle;

  /// No description provided for @whatsNewUpdateDesc.
  ///
  /// In ar, this message translates to:
  /// **'نافذة التحديث تعرض الجديد والإصلاحات، وتنزّل في الخلفية وتتحقق من الملف وتثبّته بموافقتك.'**
  String get whatsNewUpdateDesc;

  /// No description provided for @whatsNewDownloadTitle.
  ///
  /// In ar, this message translates to:
  /// **'تنزيلات أكثر موثوقية'**
  String get whatsNewDownloadTitle;

  /// No description provided for @whatsNewDownloadDesc.
  ///
  /// In ar, this message translates to:
  /// **'التنزيل يستأنف بعد الإيقاف، ويظهر تقدمه في الإشعارات، ويتوقف بهدوء عند الإلغاء.'**
  String get whatsNewDownloadDesc;

  /// No description provided for @whatsNewWhatsNewTitle.
  ///
  /// In ar, this message translates to:
  /// **'ما الجديد وسجل الإصدارات'**
  String get whatsNewWhatsNewTitle;

  /// No description provided for @whatsNewWhatsNewDesc.
  ///
  /// In ar, this message translates to:
  /// **'اسحب بطاقات كل إصدار، وجرّب كل ميزة من بطاقتها، واقرأ السجل الكامل دون إنترنت.'**
  String get whatsNewWhatsNewDesc;

  /// No description provided for @whatsNewDismiss.
  ///
  /// In ar, this message translates to:
  /// **'ابدأ استخدام التطبيق'**
  String get whatsNewDismiss;

  /// No description provided for @remindMe.
  ///
  /// In ar, this message translates to:
  /// **'ذكّرني'**
  String get remindMe;

  /// No description provided for @reminderSet.
  ///
  /// In ar, this message translates to:
  /// **'تم التذكير'**
  String get reminderSet;

  /// No description provided for @movieSectionTitle.
  ///
  /// In ar, this message translates to:
  /// **'الفيلم'**
  String get movieSectionTitle;

  /// No description provided for @infoMovieDuration.
  ///
  /// In ar, this message translates to:
  /// **'مدة الفيلم'**
  String get infoMovieDuration;

  /// No description provided for @durationHours.
  ///
  /// In ar, this message translates to:
  /// **'{hours} س {minutes} د'**
  String durationHours(int hours, int minutes);

  /// No description provided for @downloadDownloaded.
  ///
  /// In ar, this message translates to:
  /// **'محمّلة'**
  String get downloadDownloaded;

  /// No description provided for @downloadWatched.
  ///
  /// In ar, this message translates to:
  /// **'تمت المشاهدة'**
  String get downloadWatched;

  /// No description provided for @durationHoursOnly.
  ///
  /// In ar, this message translates to:
  /// **'{hours} س'**
  String durationHoursOnly(int hours);

  /// No description provided for @securitySection.
  ///
  /// In ar, this message translates to:
  /// **'الأمان'**
  String get securitySection;

  /// No description provided for @linkedAccountsSection.
  ///
  /// In ar, this message translates to:
  /// **'ربط الحسابات'**
  String get linkedAccountsSection;

  /// No description provided for @consentAgreePrefix.
  ///
  /// In ar, this message translates to:
  /// **'أوافق على'**
  String get consentAgreePrefix;

  /// No description provided for @consentTermsLink.
  ///
  /// In ar, this message translates to:
  /// **'الشروط والأحكام'**
  String get consentTermsLink;

  /// No description provided for @consentAnd.
  ///
  /// In ar, this message translates to:
  /// **'و'**
  String get consentAnd;

  /// No description provided for @consentPrivacyLink.
  ///
  /// In ar, this message translates to:
  /// **'سياسة الخصوصية'**
  String get consentPrivacyLink;

  /// No description provided for @consentRequiredMessage.
  ///
  /// In ar, this message translates to:
  /// **'يجب الموافقة على الشروط وسياسة الخصوصية للمتابعة.'**
  String get consentRequiredMessage;

  /// No description provided for @consentDialogTitle.
  ///
  /// In ar, this message translates to:
  /// **'الشروط والخصوصية'**
  String get consentDialogTitle;

  /// No description provided for @consentDialogBody.
  ///
  /// In ar, this message translates to:
  /// **'راجع الشروط والأحكام وسياسة الخصوصية للمتابعة.'**
  String get consentDialogBody;

  /// No description provided for @consentAction.
  ///
  /// In ar, this message translates to:
  /// **'موافقة'**
  String get consentAction;

  /// No description provided for @consentSaveFailed.
  ///
  /// In ar, this message translates to:
  /// **'تعذر الحفظ. تحقق من اتصالك وحاول مرة أخرى.'**
  String get consentSaveFailed;

  /// No description provided for @syncCategoriesTitle.
  ///
  /// In ar, this message translates to:
  /// **'ما تتم مزامنته'**
  String get syncCategoriesTitle;

  /// No description provided for @syncToggleLibrary.
  ///
  /// In ar, this message translates to:
  /// **'المكتبة'**
  String get syncToggleLibrary;

  /// No description provided for @syncToggleProgress.
  ///
  /// In ar, this message translates to:
  /// **'التقدم والحلقات المشاهدة'**
  String get syncToggleProgress;

  /// No description provided for @syncToggleStats.
  ///
  /// In ar, this message translates to:
  /// **'الإحصائيات'**
  String get syncToggleStats;

  /// No description provided for @syncToggleSettings.
  ///
  /// In ar, this message translates to:
  /// **'الإعدادات'**
  String get syncToggleSettings;

  /// No description provided for @syncToggleSearch.
  ///
  /// In ar, this message translates to:
  /// **'سجل البحث'**
  String get syncToggleSearch;

  /// No description provided for @devicesTitle.
  ///
  /// In ar, this message translates to:
  /// **'أجهزتي'**
  String get devicesTitle;

  /// No description provided for @deviceThisDevice.
  ///
  /// In ar, this message translates to:
  /// **'هذا الجهاز'**
  String get deviceThisDevice;

  /// No description provided for @devicePlatformAndroid.
  ///
  /// In ar, this message translates to:
  /// **'Android'**
  String get devicePlatformAndroid;

  /// No description provided for @devicePlatformIos.
  ///
  /// In ar, this message translates to:
  /// **'iOS'**
  String get devicePlatformIos;

  /// No description provided for @devicePlatformOther.
  ///
  /// In ar, this message translates to:
  /// **'جهاز'**
  String get devicePlatformOther;

  /// No description provided for @deviceRenameTitle.
  ///
  /// In ar, this message translates to:
  /// **'إعادة تسمية الجهاز'**
  String get deviceRenameTitle;

  /// No description provided for @deviceNameLabel.
  ///
  /// In ar, this message translates to:
  /// **'اسم الجهاز'**
  String get deviceNameLabel;

  /// No description provided for @deviceRenameEmpty.
  ///
  /// In ar, this message translates to:
  /// **'أدخل اسماً.'**
  String get deviceRenameEmpty;

  /// No description provided for @deviceOptionsDetails.
  ///
  /// In ar, this message translates to:
  /// **'التفاصيل'**
  String get deviceOptionsDetails;

  /// No description provided for @deviceDetailsTitle.
  ///
  /// In ar, this message translates to:
  /// **'تفاصيل الجهاز'**
  String get deviceDetailsTitle;

  /// No description provided for @deviceLabelName.
  ///
  /// In ar, this message translates to:
  /// **'الاسم'**
  String get deviceLabelName;

  /// No description provided for @deviceLabelPlatform.
  ///
  /// In ar, this message translates to:
  /// **'النظام'**
  String get deviceLabelPlatform;

  /// No description provided for @deviceLabelVersion.
  ///
  /// In ar, this message translates to:
  /// **'إصدار التطبيق'**
  String get deviceLabelVersion;

  /// No description provided for @deviceLabelLastActive.
  ///
  /// In ar, this message translates to:
  /// **'آخر نشاط'**
  String get deviceLabelLastActive;

  /// No description provided for @deviceLabelStatus.
  ///
  /// In ar, this message translates to:
  /// **'الحالة'**
  String get deviceLabelStatus;

  /// No description provided for @deviceStatusActive.
  ///
  /// In ar, this message translates to:
  /// **'نشط'**
  String get deviceStatusActive;

  /// No description provided for @deviceStatusSignedOut.
  ///
  /// In ar, this message translates to:
  /// **'تم تسجيل الخروج'**
  String get deviceStatusSignedOut;

  /// No description provided for @deviceSignOutTitle.
  ///
  /// In ar, this message translates to:
  /// **'تسجيل الخروج من الجهاز؟'**
  String get deviceSignOutTitle;

  /// No description provided for @deviceSignOutThisBody.
  ///
  /// In ar, this message translates to:
  /// **'سيتم تسجيل خروجك الآن ومسح بيانات الحساب من هذا الجهاز.'**
  String get deviceSignOutThisBody;

  /// No description provided for @deviceSignOutOtherBody.
  ///
  /// In ar, this message translates to:
  /// **'سيسجل الجهاز الخروج عند أول اتصال بالإنترنت.'**
  String get deviceSignOutOtherBody;

  /// No description provided for @deviceSignOutOthers.
  ///
  /// In ar, this message translates to:
  /// **'تسجيل خروج كل الأجهزة الأخرى'**
  String get deviceSignOutOthers;

  /// No description provided for @deviceSignOutOthersTitle.
  ///
  /// In ar, this message translates to:
  /// **'تسجيل خروج الأجهزة الأخرى؟'**
  String get deviceSignOutOthersTitle;

  /// No description provided for @deviceSignOutOthersBody.
  ///
  /// In ar, this message translates to:
  /// **'ستُطلب إعادة المصادقة. الأجهزة ذات الإصدارات القديمة قد لا تستجيب.'**
  String get deviceSignOutOthersBody;

  /// No description provided for @devicesEmpty.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد أجهزة أخرى.'**
  String get devicesEmpty;

  /// No description provided for @devicesLoadFailed.
  ///
  /// In ar, this message translates to:
  /// **'تعذر تحميل الأجهزة.'**
  String get devicesLoadFailed;

  /// No description provided for @toastDeviceRenamed.
  ///
  /// In ar, this message translates to:
  /// **'تم تغيير اسم الجهاز'**
  String get toastDeviceRenamed;

  /// No description provided for @toastDeviceSignedOut.
  ///
  /// In ar, this message translates to:
  /// **'تم تسجيل خروج الجهاز'**
  String get toastDeviceSignedOut;

  /// No description provided for @toastDeviceSignOutRequested.
  ///
  /// In ar, this message translates to:
  /// **'تم إرسال طلب تسجيل الخروج'**
  String get toastDeviceSignOutRequested;

  /// No description provided for @dataManagementSection.
  ///
  /// In ar, this message translates to:
  /// **'إدارة البيانات'**
  String get dataManagementSection;

  /// No description provided for @wipeDataTitle.
  ///
  /// In ar, this message translates to:
  /// **'مسح بيانات المشاهدة'**
  String get wipeDataTitle;

  /// No description provided for @wipeProgressLabel.
  ///
  /// In ar, this message translates to:
  /// **'السجل والتقدم'**
  String get wipeProgressLabel;

  /// No description provided for @wipeLibraryLabel.
  ///
  /// In ar, this message translates to:
  /// **'المكتبة'**
  String get wipeLibraryLabel;

  /// No description provided for @wipeStatsLabel.
  ///
  /// In ar, this message translates to:
  /// **'الإحصائيات'**
  String get wipeStatsLabel;

  /// No description provided for @wipeConfirmTitle.
  ///
  /// In ar, this message translates to:
  /// **'مسح البيانات المحددة؟'**
  String get wipeConfirmTitle;

  /// No description provided for @wipeConfirmAction.
  ///
  /// In ar, this message translates to:
  /// **'مسح'**
  String get wipeConfirmAction;

  /// No description provided for @wipeListSeparator.
  ///
  /// In ar, this message translates to:
  /// **'، '**
  String get wipeListSeparator;

  /// No description provided for @toastWipeDone.
  ///
  /// In ar, this message translates to:
  /// **'تم مسح البيانات'**
  String get toastWipeDone;

  /// No description provided for @wipeConfirmBody.
  ///
  /// In ar, this message translates to:
  /// **'سيُحذف من حسابك وجميع أجهزتك: {what}. لا يمكن التراجع.'**
  String wipeConfirmBody(String what);

  /// No description provided for @publicAccountSection.
  ///
  /// In ar, this message translates to:
  /// **'الحساب العام'**
  String get publicAccountSection;

  /// No description provided for @publicVisibleLabel.
  ///
  /// In ar, this message translates to:
  /// **'الظهور للعام'**
  String get publicVisibleLabel;

  /// No description provided for @publicCoverLabel.
  ///
  /// In ar, this message translates to:
  /// **'صورة الغلاف'**
  String get publicCoverLabel;

  /// No description provided for @publicCoverAdd.
  ///
  /// In ar, this message translates to:
  /// **'إضافة غلاف'**
  String get publicCoverAdd;

  /// No description provided for @publicCoverChange.
  ///
  /// In ar, this message translates to:
  /// **'تغيير الغلاف'**
  String get publicCoverChange;

  /// No description provided for @publicCoverRemove.
  ///
  /// In ar, this message translates to:
  /// **'حذف الغلاف'**
  String get publicCoverRemove;

  /// No description provided for @publicCoverTooLarge.
  ///
  /// In ar, this message translates to:
  /// **'تعذر ضغط صورة الغلاف'**
  String get publicCoverTooLarge;

  /// No description provided for @publicBioLabel.
  ///
  /// In ar, this message translates to:
  /// **'النبذة'**
  String get publicBioLabel;

  /// No description provided for @publicBioTitle.
  ///
  /// In ar, this message translates to:
  /// **'تعديل النبذة'**
  String get publicBioTitle;

  /// No description provided for @publicLibraryLabel.
  ///
  /// In ar, this message translates to:
  /// **'عرض مكتبتي'**
  String get publicLibraryLabel;

  /// No description provided for @publicLibrarySectionsLabel.
  ///
  /// In ar, this message translates to:
  /// **'الأقسام المعروضة'**
  String get publicLibrarySectionsLabel;

  /// No description provided for @publicLibraryAll.
  ///
  /// In ar, this message translates to:
  /// **'الكل'**
  String get publicLibraryAll;

  /// No description provided for @publicPreviewAction.
  ///
  /// In ar, this message translates to:
  /// **'معاينة صفحتي العامة'**
  String get publicPreviewAction;

  /// No description provided for @publicPageTitle.
  ///
  /// In ar, this message translates to:
  /// **'الحساب العام'**
  String get publicPageTitle;

  /// No description provided for @publicPageClosed.
  ///
  /// In ar, this message translates to:
  /// **'هذه الصفحة العامة غير متاحة.'**
  String get publicPageClosed;

  /// No description provided for @publicSignInRequired.
  ///
  /// In ar, this message translates to:
  /// **'سجّل الدخول لعرض الحسابات العامة.'**
  String get publicSignInRequired;

  /// No description provided for @publicJoinedSince.
  ///
  /// In ar, this message translates to:
  /// **'عضو منذ {date}'**
  String publicJoinedSince(String date);

  /// No description provided for @publicStatRank.
  ///
  /// In ar, this message translates to:
  /// **'الترتيب'**
  String get publicStatRank;

  /// No description provided for @publicStatEpisodes.
  ///
  /// In ar, this message translates to:
  /// **'الحلقات'**
  String get publicStatEpisodes;

  /// No description provided for @publicStatHours.
  ///
  /// In ar, this message translates to:
  /// **'الساعات'**
  String get publicStatHours;

  /// No description provided for @publicTopGenres.
  ///
  /// In ar, this message translates to:
  /// **'أكثر التصنيفات'**
  String get publicTopGenres;

  /// No description provided for @publicBadgesTitle.
  ///
  /// In ar, this message translates to:
  /// **'الأوسمة'**
  String get publicBadgesTitle;

  /// No description provided for @publicWeeklyChampion.
  ///
  /// In ar, this message translates to:
  /// **'بطل الأسبوع'**
  String get publicWeeklyChampion;

  /// No description provided for @publicFavoritesTitle.
  ///
  /// In ar, this message translates to:
  /// **'المفضلة'**
  String get publicFavoritesTitle;

  /// No description provided for @publicFavoritesEmpty.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد أعمال معروضة.'**
  String get publicFavoritesEmpty;

  /// No description provided for @publicLeaderboardTitle.
  ///
  /// In ar, this message translates to:
  /// **'المتصدرين'**
  String get publicLeaderboardTitle;

  /// No description provided for @leaderboardHoursTab.
  ///
  /// In ar, this message translates to:
  /// **'ساعات المشاهدة'**
  String get leaderboardHoursTab;

  /// No description provided for @leaderboardEpisodesTab.
  ///
  /// In ar, this message translates to:
  /// **'الحلقات'**
  String get leaderboardEpisodesTab;

  /// No description provided for @leaderboardWeekly.
  ///
  /// In ar, this message translates to:
  /// **'أسبوعي'**
  String get leaderboardWeekly;

  /// No description provided for @leaderboardAllTime.
  ///
  /// In ar, this message translates to:
  /// **'كل الوقت'**
  String get leaderboardAllTime;

  /// No description provided for @leaderboardResetsIn.
  ///
  /// In ar, this message translates to:
  /// **'يتجدد خلال {time}'**
  String leaderboardResetsIn(String time);

  /// No description provided for @leaderboardFewerThanTen.
  ///
  /// In ar, this message translates to:
  /// **'أقل من 10 مستخدمين في الترتيب.'**
  String get leaderboardFewerThanTen;

  /// No description provided for @leaderboardEmpty.
  ///
  /// In ar, this message translates to:
  /// **'لا يوجد متصدرون بعد.'**
  String get leaderboardEmpty;

  /// No description provided for @leaderboardOffline.
  ///
  /// In ar, this message translates to:
  /// **'لا يوجد اتصال بالإنترنت.'**
  String get leaderboardOffline;

  /// No description provided for @leaderboardSignInRequired.
  ///
  /// In ar, this message translates to:
  /// **'سجّل الدخول لعرض المتصدرين.'**
  String get leaderboardSignInRequired;

  /// No description provided for @leaderboardRank.
  ///
  /// In ar, this message translates to:
  /// **'المركز {rank}'**
  String leaderboardRank(int rank);

  /// No description provided for @adminsPageTitle.
  ///
  /// In ar, this message translates to:
  /// **'المشرفون'**
  String get adminsPageTitle;

  /// No description provided for @adminsPageEmpty.
  ///
  /// In ar, this message translates to:
  /// **'لا يوجد مشرفون بعد'**
  String get adminsPageEmpty;

  /// No description provided for @adminsPageFallbackName.
  ///
  /// In ar, this message translates to:
  /// **'مشرف'**
  String get adminsPageFallbackName;

  /// No description provided for @adminPanelTitle.
  ///
  /// In ar, this message translates to:
  /// **'لوحة الإدارة'**
  String get adminPanelTitle;

  /// No description provided for @adminBadgeTooltip.
  ///
  /// In ar, this message translates to:
  /// **'لوحة الإدارة'**
  String get adminBadgeTooltip;

  /// No description provided for @adminOnlyMessage.
  ///
  /// In ar, this message translates to:
  /// **'هذه الصفحة للإدارة فقط.'**
  String get adminOnlyMessage;

  /// No description provided for @myReportsTitle.
  ///
  /// In ar, this message translates to:
  /// **'بلاغاتي'**
  String get myReportsTitle;

  /// No description provided for @myReportsEmpty.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد بلاغات'**
  String get myReportsEmpty;

  /// No description provided for @myReportsSignInRequired.
  ///
  /// In ar, this message translates to:
  /// **'سجّل الدخول لمتابعة بلاغاتك.'**
  String get myReportsSignInRequired;

  /// No description provided for @reportTarget.
  ///
  /// In ar, this message translates to:
  /// **'إلى @{username}'**
  String reportTarget(String username);

  /// No description provided for @reportTypeLabel.
  ///
  /// In ar, this message translates to:
  /// **'النوع'**
  String get reportTypeLabel;

  /// No description provided for @reportTypeAccount.
  ///
  /// In ar, this message translates to:
  /// **'حسابي'**
  String get reportTypeAccount;

  /// No description provided for @reportTypeSync.
  ///
  /// In ar, this message translates to:
  /// **'المزامنة'**
  String get reportTypeSync;

  /// No description provided for @reportTypeUnethical.
  ///
  /// In ar, this message translates to:
  /// **'محتوى أو تعامل غير أخلاقي من مستخدم آخر'**
  String get reportTypeUnethical;

  /// No description provided for @reportTypeOther.
  ///
  /// In ar, this message translates to:
  /// **'أخرى'**
  String get reportTypeOther;

  /// No description provided for @reportTextLabel.
  ///
  /// In ar, this message translates to:
  /// **'نص المشكلة'**
  String get reportTextLabel;

  /// No description provided for @reportTextHint.
  ///
  /// In ar, this message translates to:
  /// **'اكتب المشكلة بالتفصيل…'**
  String get reportTextHint;

  /// No description provided for @reportReportedUserLabel.
  ///
  /// In ar, this message translates to:
  /// **'المستخدم المُبلَّغ عنه'**
  String get reportReportedUserLabel;

  /// No description provided for @reportUsernameHint.
  ///
  /// In ar, this message translates to:
  /// **'username@'**
  String get reportUsernameHint;

  /// No description provided for @reportUsernameChecking.
  ///
  /// In ar, this message translates to:
  /// **'جارٍ التحقق…'**
  String get reportUsernameChecking;

  /// No description provided for @reportUsernameFound.
  ///
  /// In ar, this message translates to:
  /// **'المستخدم موجود'**
  String get reportUsernameFound;

  /// No description provided for @reportUsernameNotFound.
  ///
  /// In ar, this message translates to:
  /// **'لا يوجد مستخدم بهذا الاسم'**
  String get reportUsernameNotFound;

  /// No description provided for @reportAppVersionLabel.
  ///
  /// In ar, this message translates to:
  /// **'إصدار التطبيق'**
  String get reportAppVersionLabel;

  /// No description provided for @reportStartedSinceLabel.
  ///
  /// In ar, this message translates to:
  /// **'بدأت منذ'**
  String get reportStartedSinceLabel;

  /// No description provided for @reportStartedFirstUse.
  ///
  /// In ar, this message translates to:
  /// **'أول استخدام'**
  String get reportStartedFirstUse;

  /// No description provided for @reportStartedShort.
  ///
  /// In ar, this message translates to:
  /// **'مدة قصيرة'**
  String get reportStartedShort;

  /// No description provided for @reportStartedOther.
  ///
  /// In ar, this message translates to:
  /// **'أخرى'**
  String get reportStartedOther;

  /// No description provided for @reportStartedDetailsLabel.
  ///
  /// In ar, this message translates to:
  /// **'اكتب المدة'**
  String get reportStartedDetailsLabel;

  /// No description provided for @reportStartedDetailsHint.
  ///
  /// In ar, this message translates to:
  /// **'مثال: ثلاثة أيام'**
  String get reportStartedDetailsHint;

  /// No description provided for @reportReplyLabel.
  ///
  /// In ar, this message translates to:
  /// **'رد الإدارة'**
  String get reportReplyLabel;

  /// No description provided for @reportStatusNew.
  ///
  /// In ar, this message translates to:
  /// **'جديد'**
  String get reportStatusNew;

  /// No description provided for @reportStatusReviewing.
  ///
  /// In ar, this message translates to:
  /// **'قيد المراجعة'**
  String get reportStatusReviewing;

  /// No description provided for @reportStatusResolved.
  ///
  /// In ar, this message translates to:
  /// **'تم الحل'**
  String get reportStatusResolved;

  /// No description provided for @reportReplyNotificationTitle.
  ///
  /// In ar, this message translates to:
  /// **'رد على بلاغك'**
  String get reportReplyNotificationTitle;

  /// No description provided for @reportReplyNotificationBody.
  ///
  /// In ar, this message translates to:
  /// **'ردّ المشرف على بلاغك.'**
  String get reportReplyNotificationBody;

  /// No description provided for @adminTabOverview.
  ///
  /// In ar, this message translates to:
  /// **'نظرة عامة'**
  String get adminTabOverview;

  /// No description provided for @adminTabReports.
  ///
  /// In ar, this message translates to:
  /// **'البلاغات'**
  String get adminTabReports;

  /// No description provided for @adminTabUsers.
  ///
  /// In ar, this message translates to:
  /// **'المستخدمون'**
  String get adminTabUsers;

  /// No description provided for @adminTabAudit.
  ///
  /// In ar, this message translates to:
  /// **'سجل الإجراءات'**
  String get adminTabAudit;

  /// No description provided for @adminOverviewUsers.
  ///
  /// In ar, this message translates to:
  /// **'المستخدمون'**
  String get adminOverviewUsers;

  /// No description provided for @adminOverviewNewUsers.
  ///
  /// In ar, this message translates to:
  /// **'الجدد هذا الأسبوع'**
  String get adminOverviewNewUsers;

  /// No description provided for @adminOverviewOpenReports.
  ///
  /// In ar, this message translates to:
  /// **'البلاغات المفتوحة'**
  String get adminOverviewOpenReports;

  /// No description provided for @adminNoReports.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد بلاغات'**
  String get adminNoReports;

  /// No description provided for @adminReplyAction.
  ///
  /// In ar, this message translates to:
  /// **'رد'**
  String get adminReplyAction;

  /// No description provided for @adminReplyTitle.
  ///
  /// In ar, this message translates to:
  /// **'الرد على المرسل'**
  String get adminReplyTitle;

  /// No description provided for @adminReplyHint.
  ///
  /// In ar, this message translates to:
  /// **'اكتب الرد…'**
  String get adminReplyHint;

  /// No description provided for @adminReplySend.
  ///
  /// In ar, this message translates to:
  /// **'إرسال الرد'**
  String get adminReplySend;

  /// No description provided for @adminReportReporter.
  ///
  /// In ar, this message translates to:
  /// **'المرسل'**
  String get adminReportReporter;

  /// No description provided for @adminUserSearchHint.
  ///
  /// In ar, this message translates to:
  /// **'ابحث باسم المستخدم'**
  String get adminUserSearchHint;

  /// No description provided for @adminUserSearchEmpty.
  ///
  /// In ar, this message translates to:
  /// **'اكتب اسم مستخدم للبحث.'**
  String get adminUserSearchEmpty;

  /// No description provided for @adminUserNoResults.
  ///
  /// In ar, this message translates to:
  /// **'لا يوجد مستخدمون'**
  String get adminUserNoResults;

  /// No description provided for @adminUserAdminCannotModerate.
  ///
  /// In ar, this message translates to:
  /// **'لا يمكن تطبيق الإجراءات على مشرف'**
  String get adminUserAdminCannotModerate;

  /// No description provided for @adminActionHide.
  ///
  /// In ar, this message translates to:
  /// **'إخفاء من المتصدرين'**
  String get adminActionHide;

  /// No description provided for @adminActionShow.
  ///
  /// In ar, this message translates to:
  /// **'إظهار في المتصدرين'**
  String get adminActionShow;

  /// No description provided for @adminActionClearAvatar.
  ///
  /// In ar, this message translates to:
  /// **'حذف الصورة العامة'**
  String get adminActionClearAvatar;

  /// No description provided for @adminActionClearCover.
  ///
  /// In ar, this message translates to:
  /// **'حذف الغلاف'**
  String get adminActionClearCover;

  /// No description provided for @adminActionClearBio.
  ///
  /// In ar, this message translates to:
  /// **'حذف النبذة'**
  String get adminActionClearBio;

  /// No description provided for @adminActionBan.
  ///
  /// In ar, this message translates to:
  /// **'حظر'**
  String get adminActionBan;

  /// No description provided for @adminActionUnban.
  ///
  /// In ar, this message translates to:
  /// **'رفع الحظر'**
  String get adminActionUnban;

  /// No description provided for @adminActionBanTitle.
  ///
  /// In ar, this message translates to:
  /// **'حظر المستخدم'**
  String get adminActionBanTitle;

  /// No description provided for @adminActionBanReason.
  ///
  /// In ar, this message translates to:
  /// **'السبب'**
  String get adminActionBanReason;

  /// No description provided for @adminActionBanReasonHint.
  ///
  /// In ar, this message translates to:
  /// **'اكتب سبب الحظر…'**
  String get adminActionBanReasonHint;

  /// No description provided for @adminActionBanDuration.
  ///
  /// In ar, this message translates to:
  /// **'المدة'**
  String get adminActionBanDuration;

  /// No description provided for @adminBan1Day.
  ///
  /// In ar, this message translates to:
  /// **'يوم'**
  String get adminBan1Day;

  /// No description provided for @adminBan7Days.
  ///
  /// In ar, this message translates to:
  /// **'7 أيام'**
  String get adminBan7Days;

  /// No description provided for @adminBan30Days.
  ///
  /// In ar, this message translates to:
  /// **'30 يوم'**
  String get adminBan30Days;

  /// No description provided for @adminBanPermanent.
  ///
  /// In ar, this message translates to:
  /// **'دائم'**
  String get adminBanPermanent;

  /// No description provided for @adminUserBanned.
  ///
  /// In ar, this message translates to:
  /// **'محظور'**
  String get adminUserBanned;

  /// No description provided for @adminUserHidden.
  ///
  /// In ar, this message translates to:
  /// **'مخفي من المتصدرين'**
  String get adminUserHidden;

  /// No description provided for @adminUserAvatarCleared.
  ///
  /// In ar, this message translates to:
  /// **'تم حذف الصورة العامة'**
  String get adminUserAvatarCleared;

  /// No description provided for @adminUserBioCleared.
  ///
  /// In ar, this message translates to:
  /// **'تم حذف النبذة'**
  String get adminUserBioCleared;

  /// No description provided for @adminUserCoverCleared.
  ///
  /// In ar, this message translates to:
  /// **'تم حذف الغلاف'**
  String get adminUserCoverCleared;

  /// No description provided for @adminAuditEmpty.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد إجراءات بعد'**
  String get adminAuditEmpty;

  /// No description provided for @adminAuditHide.
  ///
  /// In ar, this message translates to:
  /// **'أخفى من المتصدرين'**
  String get adminAuditHide;

  /// No description provided for @adminAuditUnhide.
  ///
  /// In ar, this message translates to:
  /// **'أظهر في المتصدرين'**
  String get adminAuditUnhide;

  /// No description provided for @adminAuditClearAvatar.
  ///
  /// In ar, this message translates to:
  /// **'حذف الصورة العامة'**
  String get adminAuditClearAvatar;

  /// No description provided for @adminAuditClearBio.
  ///
  /// In ar, this message translates to:
  /// **'حذف النبذة'**
  String get adminAuditClearBio;

  /// No description provided for @adminAuditClearCover.
  ///
  /// In ar, this message translates to:
  /// **'حذف الغلاف'**
  String get adminAuditClearCover;

  /// No description provided for @adminAuditBan.
  ///
  /// In ar, this message translates to:
  /// **'حظر مستخدماً'**
  String get adminAuditBan;

  /// No description provided for @adminAuditUnban.
  ///
  /// In ar, this message translates to:
  /// **'رفع الحظر'**
  String get adminAuditUnban;

  /// No description provided for @adminAuditReportStatus.
  ///
  /// In ar, this message translates to:
  /// **'غيّر حالة بلاغ'**
  String get adminAuditReportStatus;

  /// No description provided for @adminAuditReportReply.
  ///
  /// In ar, this message translates to:
  /// **'رد على بلاغ'**
  String get adminAuditReportReply;

  /// No description provided for @bannedTitle.
  ///
  /// In ar, this message translates to:
  /// **'تم حظر حسابك'**
  String get bannedTitle;

  /// No description provided for @bannedReason.
  ///
  /// In ar, this message translates to:
  /// **'السبب'**
  String get bannedReason;

  /// No description provided for @bannedDuration.
  ///
  /// In ar, this message translates to:
  /// **'المدة'**
  String get bannedDuration;

  /// No description provided for @bannedPermanent.
  ///
  /// In ar, this message translates to:
  /// **'دائم'**
  String get bannedPermanent;

  /// No description provided for @bannedUntil.
  ///
  /// In ar, this message translates to:
  /// **'حتى {date}'**
  String bannedUntil(String date);

  /// No description provided for @bannedSignOut.
  ///
  /// In ar, this message translates to:
  /// **'تسجيل الخروج'**
  String get bannedSignOut;

  /// No description provided for @postsTitle.
  ///
  /// In ar, this message translates to:
  /// **'الإعلانات'**
  String get postsTitle;

  /// No description provided for @postsEmpty.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد منشورات بعد'**
  String get postsEmpty;

  /// No description provided for @postShowMore.
  ///
  /// In ar, this message translates to:
  /// **'عرض المزيد'**
  String get postShowMore;

  /// No description provided for @postPinned.
  ///
  /// In ar, this message translates to:
  /// **'مثبت'**
  String get postPinned;

  /// No description provided for @postPollEnded.
  ///
  /// In ar, this message translates to:
  /// **'انتهى التصويت'**
  String get postPollEnded;

  /// No description provided for @postPollHint.
  ///
  /// In ar, this message translates to:
  /// **'اختر إجابة واحدة'**
  String get postPollHint;

  /// No description provided for @postPollVotes.
  ///
  /// In ar, this message translates to:
  /// **'{count} صوت'**
  String postPollVotes(int count);

  /// No description provided for @postLike.
  ///
  /// In ar, this message translates to:
  /// **'إعجاب'**
  String get postLike;

  /// No description provided for @postComments.
  ///
  /// In ar, this message translates to:
  /// **'التعليقات'**
  String get postComments;

  /// No description provided for @postCommentsEmpty.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد تعليقات'**
  String get postCommentsEmpty;

  /// No description provided for @postCommentHint.
  ///
  /// In ar, this message translates to:
  /// **'اكتب تعليقاً…'**
  String get postCommentHint;

  /// No description provided for @postCommentSend.
  ///
  /// In ar, this message translates to:
  /// **'إرسال'**
  String get postCommentSend;

  /// No description provided for @postCommentBlocked.
  ///
  /// In ar, this message translates to:
  /// **'التعليق موقوف لحسابك.'**
  String get postCommentBlocked;

  /// No description provided for @postDeleteTitle.
  ///
  /// In ar, this message translates to:
  /// **'حذف المنشور'**
  String get postDeleteTitle;

  /// No description provided for @postDeleteBody.
  ///
  /// In ar, this message translates to:
  /// **'هل تريد حذف هذا المنشور نهائياً؟'**
  String get postDeleteBody;

  /// No description provided for @commentDeleteTitle.
  ///
  /// In ar, this message translates to:
  /// **'حذف التعليق'**
  String get commentDeleteTitle;

  /// No description provided for @commentDeleteBody.
  ///
  /// In ar, this message translates to:
  /// **'هل تريد حذف هذا التعليق؟'**
  String get commentDeleteBody;

  /// No description provided for @deleteAction.
  ///
  /// In ar, this message translates to:
  /// **'حذف'**
  String get deleteAction;

  /// No description provided for @loadingLabel.
  ///
  /// In ar, this message translates to:
  /// **'جارٍ التحميل…'**
  String get loadingLabel;

  /// No description provided for @adminTabPosts.
  ///
  /// In ar, this message translates to:
  /// **'المنشورات'**
  String get adminTabPosts;

  /// No description provided for @adminPostsCreate.
  ///
  /// In ar, this message translates to:
  /// **'منشور جديد'**
  String get adminPostsCreate;

  /// No description provided for @adminPostsEdit.
  ///
  /// In ar, this message translates to:
  /// **'تعديل المنشور'**
  String get adminPostsEdit;

  /// No description provided for @adminPostsEmpty.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد منشورات'**
  String get adminPostsEmpty;

  /// No description provided for @adminPostTypeLabel.
  ///
  /// In ar, this message translates to:
  /// **'نوع المنشور'**
  String get adminPostTypeLabel;

  /// No description provided for @adminPostTypeText.
  ///
  /// In ar, this message translates to:
  /// **'نص'**
  String get adminPostTypeText;

  /// No description provided for @adminPostTypeImage.
  ///
  /// In ar, this message translates to:
  /// **'صورة'**
  String get adminPostTypeImage;

  /// No description provided for @adminPostTypePoll.
  ///
  /// In ar, this message translates to:
  /// **'تصويت'**
  String get adminPostTypePoll;

  /// No description provided for @adminPostTextLabel.
  ///
  /// In ar, this message translates to:
  /// **'النص'**
  String get adminPostTextLabel;

  /// No description provided for @adminPostTextHint.
  ///
  /// In ar, this message translates to:
  /// **'اكتب محتوى المنشور…'**
  String get adminPostTextHint;

  /// No description provided for @adminPostImageAdd.
  ///
  /// In ar, this message translates to:
  /// **'اختيار صورة'**
  String get adminPostImageAdd;

  /// No description provided for @adminPostImageChange.
  ///
  /// In ar, this message translates to:
  /// **'تغيير الصورة'**
  String get adminPostImageChange;

  /// No description provided for @adminPostImageRemove.
  ///
  /// In ar, this message translates to:
  /// **'إزالة الصورة'**
  String get adminPostImageRemove;

  /// No description provided for @adminPostImageHint.
  ///
  /// In ar, this message translates to:
  /// **'نص اختياري مع الصورة'**
  String get adminPostImageHint;

  /// No description provided for @adminPostPollOptionsLabel.
  ///
  /// In ar, this message translates to:
  /// **'خيارات التصويت'**
  String get adminPostPollOptionsLabel;

  /// No description provided for @adminPostPollOptionHint.
  ///
  /// In ar, this message translates to:
  /// **'خيار {n}'**
  String adminPostPollOptionHint(String n);

  /// No description provided for @adminPostAddOption.
  ///
  /// In ar, this message translates to:
  /// **'إضافة خيار'**
  String get adminPostAddOption;

  /// No description provided for @adminPostPollDuration.
  ///
  /// In ar, this message translates to:
  /// **'مدة التصويت'**
  String get adminPostPollDuration;

  /// No description provided for @adminPostPollNoEnd.
  ///
  /// In ar, this message translates to:
  /// **'بدون نهاية'**
  String get adminPostPollNoEnd;

  /// No description provided for @adminPostPoll1Day.
  ///
  /// In ar, this message translates to:
  /// **'يوم'**
  String get adminPostPoll1Day;

  /// No description provided for @adminPostPoll3Days.
  ///
  /// In ar, this message translates to:
  /// **'3 أيام'**
  String get adminPostPoll3Days;

  /// No description provided for @adminPostPoll7Days.
  ///
  /// In ar, this message translates to:
  /// **'7 أيام'**
  String get adminPostPoll7Days;

  /// No description provided for @adminPostNotifyUsers.
  ///
  /// In ar, this message translates to:
  /// **'إشعار المستخدمين'**
  String get adminPostNotifyUsers;

  /// No description provided for @adminPostNotifyHint.
  ///
  /// In ar, this message translates to:
  /// **'يُرسل إشعاراً عند النشر عبر الفحص الدوري.'**
  String get adminPostNotifyHint;

  /// No description provided for @adminPostPreview.
  ///
  /// In ar, this message translates to:
  /// **'معاينة'**
  String get adminPostPreview;

  /// No description provided for @adminPostHidePreview.
  ///
  /// In ar, this message translates to:
  /// **'إخفاء المعاينة'**
  String get adminPostHidePreview;

  /// No description provided for @adminPostPublish.
  ///
  /// In ar, this message translates to:
  /// **'نشر'**
  String get adminPostPublish;

  /// No description provided for @adminPostSave.
  ///
  /// In ar, this message translates to:
  /// **'حفظ التعديلات'**
  String get adminPostSave;

  /// No description provided for @adminPostPinned.
  ///
  /// In ar, this message translates to:
  /// **'مثبت'**
  String get adminPostPinned;

  /// No description provided for @adminPostPin.
  ///
  /// In ar, this message translates to:
  /// **'تثبيت'**
  String get adminPostPin;

  /// No description provided for @adminPostUnpin.
  ///
  /// In ar, this message translates to:
  /// **'إلغاء التثبيت'**
  String get adminPostUnpin;

  /// No description provided for @adminPostDelete.
  ///
  /// In ar, this message translates to:
  /// **'حذف'**
  String get adminPostDelete;

  /// No description provided for @adminPostPollResults.
  ///
  /// In ar, this message translates to:
  /// **'نتائج التصويت'**
  String get adminPostPollResults;

  /// No description provided for @adminPostCommentsManage.
  ///
  /// In ar, this message translates to:
  /// **'إدارة التعليقات'**
  String get adminPostCommentsManage;

  /// No description provided for @adminPostOtherAdmin.
  ///
  /// In ar, this message translates to:
  /// **'منشور مشرف آخر'**
  String get adminPostOtherAdmin;

  /// No description provided for @adminNotifyPill.
  ///
  /// In ar, this message translates to:
  /// **'إشعار'**
  String get adminNotifyPill;

  /// No description provided for @adminUserCommentsBlocked.
  ///
  /// In ar, this message translates to:
  /// **'التعليق موقوف'**
  String get adminUserCommentsBlocked;

  /// No description provided for @adminActionBlockComments.
  ///
  /// In ar, this message translates to:
  /// **'منع التعليق'**
  String get adminActionBlockComments;

  /// No description provided for @adminActionUnblockComments.
  ///
  /// In ar, this message translates to:
  /// **'إلغاء منع التعليق'**
  String get adminActionUnblockComments;

  /// No description provided for @adminAuditCreatePost.
  ///
  /// In ar, this message translates to:
  /// **'أنشأ منشوراً'**
  String get adminAuditCreatePost;

  /// No description provided for @adminAuditUpdatePost.
  ///
  /// In ar, this message translates to:
  /// **'عدّل منشوراً'**
  String get adminAuditUpdatePost;

  /// No description provided for @adminAuditDeletePost.
  ///
  /// In ar, this message translates to:
  /// **'حذف منشوراً'**
  String get adminAuditDeletePost;

  /// No description provided for @adminAuditPinPost.
  ///
  /// In ar, this message translates to:
  /// **'ثبّت منشوراً'**
  String get adminAuditPinPost;

  /// No description provided for @adminAuditUnpinPost.
  ///
  /// In ar, this message translates to:
  /// **'ألغى تثبيت منشور'**
  String get adminAuditUnpinPost;

  /// No description provided for @adminAuditDeleteComment.
  ///
  /// In ar, this message translates to:
  /// **'حذف تعليقاً'**
  String get adminAuditDeleteComment;

  /// No description provided for @adminAuditBlockComments.
  ///
  /// In ar, this message translates to:
  /// **'منع مستخدماً من التعليق'**
  String get adminAuditBlockComments;

  /// No description provided for @adminAuditUnblockComments.
  ///
  /// In ar, this message translates to:
  /// **'ألغى منع التعليق'**
  String get adminAuditUnblockComments;

  /// No description provided for @adminAuditSetMinVersion.
  ///
  /// In ar, this message translates to:
  /// **'غيّر أقل إصدار مسموح'**
  String get adminAuditSetMinVersion;

  /// No description provided for @adminMinVersionTitle.
  ///
  /// In ar, this message translates to:
  /// **'التحديث الإجباري'**
  String get adminMinVersionTitle;

  /// No description provided for @adminMinVersionCurrent.
  ///
  /// In ar, this message translates to:
  /// **'أقل إصدار مسموح'**
  String get adminMinVersionCurrent;

  /// No description provided for @adminMinVersionNone.
  ///
  /// In ar, this message translates to:
  /// **'لا يوجد حد أدنى'**
  String get adminMinVersionNone;

  /// No description provided for @adminMinVersionChoose.
  ///
  /// In ar, this message translates to:
  /// **'اختيار الإصدار'**
  String get adminMinVersionChoose;

  /// No description provided for @adminMinVersionChooseTitle.
  ///
  /// In ar, this message translates to:
  /// **'أقل إصدار مسموح'**
  String get adminMinVersionChooseTitle;

  /// No description provided for @adminMinVersionLatestHint.
  ///
  /// In ar, this message translates to:
  /// **'لا يمكن اختيار إصدار أحدث من آخر إصدار منشور.'**
  String get adminMinVersionLatestHint;

  /// No description provided for @adminMinVersionConfirmTitle.
  ///
  /// In ar, this message translates to:
  /// **'تأكيد أقل إصدار'**
  String get adminMinVersionConfirmTitle;

  /// No description provided for @adminMinVersionConfirmBody.
  ///
  /// In ar, this message translates to:
  /// **'سيُطلب من جميع المستخدمين بإصدار أقدم من {version} التحديث فوراً.'**
  String adminMinVersionConfirmBody(String version);

  /// No description provided for @adminMinVersionConfirmBodyNone.
  ///
  /// In ar, this message translates to:
  /// **'سيُلغى حد التحديث الإجباري.'**
  String get adminMinVersionConfirmBodyNone;

  /// No description provided for @postNotificationTitle.
  ///
  /// In ar, this message translates to:
  /// **'منشور جديد من {author}'**
  String postNotificationTitle(String author);

  /// No description provided for @postNotificationBody.
  ///
  /// In ar, this message translates to:
  /// **'افتح الإعلانات لقراءة المنشور.'**
  String get postNotificationBody;

  /// No description provided for @toastActionDone.
  ///
  /// In ar, this message translates to:
  /// **'تم'**
  String get toastActionDone;

  /// No description provided for @toastPostCommentBlocked.
  ///
  /// In ar, this message translates to:
  /// **'التعليق موقوف لحسابك'**
  String get toastPostCommentBlocked;

  /// No description provided for @toastPostCommentTooFast.
  ///
  /// In ar, this message translates to:
  /// **'انتظر 30 ثانية قبل التعليق مرة أخرى'**
  String get toastPostCommentTooFast;

  /// No description provided for @toastPostTextRequired.
  ///
  /// In ar, this message translates to:
  /// **'اكتب نص المنشور'**
  String get toastPostTextRequired;

  /// No description provided for @toastPostImageRequired.
  ///
  /// In ar, this message translates to:
  /// **'اختر صورة للمنشور'**
  String get toastPostImageRequired;

  /// No description provided for @toastPostPollInvalid.
  ///
  /// In ar, this message translates to:
  /// **'أضف خيارين إلى 4 خيارات غير فارغة'**
  String get toastPostPollInvalid;

  /// No description provided for @closeAction.
  ///
  /// In ar, this message translates to:
  /// **'إغلاق'**
  String get closeAction;

  /// No description provided for @badgeFeatured.
  ///
  /// In ar, this message translates to:
  /// **'مميز'**
  String get badgeFeatured;

  /// No description provided for @badgeFeaturedDesc.
  ///
  /// In ar, this message translates to:
  /// **'وسام يمنحه الأدمن لأصحاب المحتوى المميز.'**
  String get badgeFeaturedDesc;

  /// No description provided for @badgeSupporter.
  ///
  /// In ar, this message translates to:
  /// **'داعم'**
  String get badgeSupporter;

  /// No description provided for @badgeSupporterDesc.
  ///
  /// In ar, this message translates to:
  /// **'وسام يمنحه الأدمن لداعمي التطبيق.'**
  String get badgeSupporterDesc;

  /// No description provided for @badgeAdminName.
  ///
  /// In ar, this message translates to:
  /// **'مشرف'**
  String get badgeAdminName;

  /// No description provided for @badgeAdminDesc.
  ///
  /// In ar, this message translates to:
  /// **'حساب مشرف موثّق في التطبيق.'**
  String get badgeAdminDesc;

  /// No description provided for @badgeWeeklyName.
  ///
  /// In ar, this message translates to:
  /// **'بطل الأسبوع'**
  String get badgeWeeklyName;

  /// No description provided for @badgeWeeklyDesc.
  ///
  /// In ar, this message translates to:
  /// **'أكثر وقت مشاهدة في أسبوع.'**
  String get badgeWeeklyDesc;

  /// No description provided for @badgesManageTitle.
  ///
  /// In ar, this message translates to:
  /// **'إدارة الأوسمة'**
  String get badgesManageTitle;

  /// No description provided for @badgeGrant.
  ///
  /// In ar, this message translates to:
  /// **'منح'**
  String get badgeGrant;

  /// No description provided for @badgeRevoke.
  ///
  /// In ar, this message translates to:
  /// **'سحب'**
  String get badgeRevoke;

  /// No description provided for @toastBadgeGranted.
  ///
  /// In ar, this message translates to:
  /// **'أُضيف الوسام'**
  String get toastBadgeGranted;

  /// No description provided for @toastBadgeRevoked.
  ///
  /// In ar, this message translates to:
  /// **'أُزيل الوسام'**
  String get toastBadgeRevoked;

  /// No description provided for @adminAuditGrantBadge.
  ///
  /// In ar, this message translates to:
  /// **'منح وساماً'**
  String get adminAuditGrantBadge;

  /// No description provided for @adminAuditRevokeBadge.
  ///
  /// In ar, this message translates to:
  /// **'سحب وساماً'**
  String get adminAuditRevokeBadge;

  /// No description provided for @reportReasonLabel.
  ///
  /// In ar, this message translates to:
  /// **'السبب'**
  String get reportReasonLabel;

  /// No description provided for @reportReasonPhoto.
  ///
  /// In ar, this message translates to:
  /// **'صورة مسيئة'**
  String get reportReasonPhoto;

  /// No description provided for @reportReasonCover.
  ///
  /// In ar, this message translates to:
  /// **'غلاف مسيء'**
  String get reportReasonCover;

  /// No description provided for @reportReasonBio.
  ///
  /// In ar, this message translates to:
  /// **'نبذة مسيئة'**
  String get reportReasonBio;

  /// No description provided for @reportReasonName.
  ///
  /// In ar, this message translates to:
  /// **'اسم مسيء'**
  String get reportReasonName;

  /// No description provided for @reportReasonOther.
  ///
  /// In ar, this message translates to:
  /// **'أخرى'**
  String get reportReasonOther;

  /// No description provided for @reportAdminLabel.
  ///
  /// In ar, this message translates to:
  /// **'إرسال البلاغ إلى'**
  String get reportAdminLabel;

  /// No description provided for @reportUserAction.
  ///
  /// In ar, this message translates to:
  /// **'إبلاغ'**
  String get reportUserAction;

  /// No description provided for @reportUserTitle.
  ///
  /// In ar, this message translates to:
  /// **'الإبلاغ عن {username}'**
  String reportUserTitle(String username);

  /// No description provided for @leaderboardSearchHint.
  ///
  /// In ar, this message translates to:
  /// **'ابحث عن @username'**
  String get leaderboardSearchHint;

  /// No description provided for @leaderboardSearchRecent.
  ///
  /// In ar, this message translates to:
  /// **'عمليات البحث الأخيرة'**
  String get leaderboardSearchRecent;

  /// No description provided for @leaderboardSearchClear.
  ///
  /// In ar, this message translates to:
  /// **'مسح'**
  String get leaderboardSearchClear;

  /// No description provided for @leaderboardSearchNoResults.
  ///
  /// In ar, this message translates to:
  /// **'لا نتائج'**
  String get leaderboardSearchNoResults;

  /// No description provided for @leaderboardUpdated.
  ///
  /// In ar, this message translates to:
  /// **'تم التحديث'**
  String get leaderboardUpdated;

  /// No description provided for @leaderboardCachedNotice.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر التحديث، عرض نسخة محفوظة'**
  String get leaderboardCachedNotice;

  /// No description provided for @leaderboardOpenStats.
  ///
  /// In ar, this message translates to:
  /// **'إحصائياتي'**
  String get leaderboardOpenStats;

  /// No description provided for @publicCompatibility.
  ///
  /// In ar, this message translates to:
  /// **'التوافق {percent}%'**
  String publicCompatibility(String percent);

  /// No description provided for @publicCompatibilityTitle.
  ///
  /// In ar, this message translates to:
  /// **'نسبة التوافق'**
  String get publicCompatibilityTitle;

  /// No description provided for @publicSharedWorks.
  ///
  /// In ar, this message translates to:
  /// **'الأعمال المشتركة'**
  String get publicSharedWorks;

  /// No description provided for @publicSharedWorksEmpty.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد أعمال مشتركة'**
  String get publicSharedWorksEmpty;

  /// No description provided for @adminTabReplies.
  ///
  /// In ar, this message translates to:
  /// **'الردود الجاهزة'**
  String get adminTabReplies;

  /// No description provided for @adminOverviewNewToday.
  ///
  /// In ar, this message translates to:
  /// **'جدد اليوم'**
  String get adminOverviewNewToday;

  /// No description provided for @adminOverviewActive.
  ///
  /// In ar, this message translates to:
  /// **'النشطون هذا الأسبوع'**
  String get adminOverviewActive;

  /// No description provided for @adminOverviewBanned.
  ///
  /// In ar, this message translates to:
  /// **'المحظورون'**
  String get adminOverviewBanned;

  /// No description provided for @adminOverviewHidden.
  ///
  /// In ar, this message translates to:
  /// **'المخفيون'**
  String get adminOverviewHidden;

  /// No description provided for @adminOverviewReportsByStatus.
  ///
  /// In ar, this message translates to:
  /// **'البلاغات حسب الحالة'**
  String get adminOverviewReportsByStatus;

  /// No description provided for @adminOverviewReportsByType.
  ///
  /// In ar, this message translates to:
  /// **'البلاغات حسب النوع'**
  String get adminOverviewReportsByType;

  /// No description provided for @adminOverviewNewUsersChart.
  ///
  /// In ar, this message translates to:
  /// **'المستخدمون الجدد'**
  String get adminOverviewNewUsersChart;

  /// No description provided for @adminOverviewQuickActions.
  ///
  /// In ar, this message translates to:
  /// **'اختصارات سريعة'**
  String get adminOverviewQuickActions;

  /// No description provided for @adminReportsAll.
  ///
  /// In ar, this message translates to:
  /// **'الكل'**
  String get adminReportsAll;

  /// No description provided for @adminReportsFilterType.
  ///
  /// In ar, this message translates to:
  /// **'تصفية بالنوع'**
  String get adminReportsFilterType;

  /// No description provided for @adminReportsSearchHint.
  ///
  /// In ar, this message translates to:
  /// **'بحث في البلاغات'**
  String get adminReportsSearchHint;

  /// No description provided for @adminReportDetailsTitle.
  ///
  /// In ar, this message translates to:
  /// **'تفاصيل البلاغ'**
  String get adminReportDetailsTitle;

  /// No description provided for @adminReportFrom.
  ///
  /// In ar, this message translates to:
  /// **'المرسل'**
  String get adminReportFrom;

  /// No description provided for @adminReportAbout.
  ///
  /// In ar, this message translates to:
  /// **'المبلَّغ عنه'**
  String get adminReportAbout;

  /// No description provided for @adminReportAppVersion.
  ///
  /// In ar, this message translates to:
  /// **'الإصدار'**
  String get adminReportAppVersion;

  /// No description provided for @adminReportAge.
  ///
  /// In ar, this message translates to:
  /// **'منذ'**
  String get adminReportAge;

  /// No description provided for @adminReportDate.
  ///
  /// In ar, this message translates to:
  /// **'التاريخ'**
  String get adminReportDate;

  /// No description provided for @adminReportReason.
  ///
  /// In ar, this message translates to:
  /// **'السبب'**
  String get adminReportReason;

  /// No description provided for @adminReportHistory.
  ///
  /// In ar, this message translates to:
  /// **'سجل الحالة'**
  String get adminReportHistory;

  /// No description provided for @adminReportText.
  ///
  /// In ar, this message translates to:
  /// **'نص البلاغ'**
  String get adminReportText;

  /// No description provided for @adminReportStartedSince.
  ///
  /// In ar, this message translates to:
  /// **'يستخدم التطبيق منذ'**
  String get adminReportStartedSince;

  /// No description provided for @adminCannedRepliesTitle.
  ///
  /// In ar, this message translates to:
  /// **'الردود الجاهزة'**
  String get adminCannedRepliesTitle;

  /// No description provided for @adminCannedRepliesEmpty.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد ردود جاهزة'**
  String get adminCannedRepliesEmpty;

  /// No description provided for @adminCannedReplyAdd.
  ///
  /// In ar, this message translates to:
  /// **'إضافة رد'**
  String get adminCannedReplyAdd;

  /// No description provided for @adminCannedReplyEdit.
  ///
  /// In ar, this message translates to:
  /// **'تعديل الرد'**
  String get adminCannedReplyEdit;

  /// No description provided for @adminCannedReplyHint.
  ///
  /// In ar, this message translates to:
  /// **'اكتب نص الرد…'**
  String get adminCannedReplyHint;

  /// No description provided for @adminCannedReplySendOneTap.
  ///
  /// In ar, this message translates to:
  /// **'إرسال'**
  String get adminCannedReplySendOneTap;

  /// No description provided for @adminCannedReplyDeleteTitle.
  ///
  /// In ar, this message translates to:
  /// **'حذف الرد'**
  String get adminCannedReplyDeleteTitle;

  /// No description provided for @adminCannedReplyDeleteBody.
  ///
  /// In ar, this message translates to:
  /// **'هل تريد حذف هذا الرد؟'**
  String get adminCannedReplyDeleteBody;

  /// No description provided for @toastCannedReplySaved.
  ///
  /// In ar, this message translates to:
  /// **'حُفظ الرد'**
  String get toastCannedReplySaved;

  /// No description provided for @toastCannedReplyDeleted.
  ///
  /// In ar, this message translates to:
  /// **'حُذف الرد'**
  String get toastCannedReplyDeleted;

  /// No description provided for @adminUsersNew.
  ///
  /// In ar, this message translates to:
  /// **'جديد'**
  String get adminUsersNew;

  /// No description provided for @adminUsersFilterBanned.
  ///
  /// In ar, this message translates to:
  /// **'محظور'**
  String get adminUsersFilterBanned;

  /// No description provided for @adminUsersFilterHidden.
  ///
  /// In ar, this message translates to:
  /// **'مخفي'**
  String get adminUsersFilterHidden;

  /// No description provided for @adminUsersFilterAdmin.
  ///
  /// In ar, this message translates to:
  /// **'أدمن'**
  String get adminUsersFilterAdmin;

  /// No description provided for @adminUsersLoadMore.
  ///
  /// In ar, this message translates to:
  /// **'المزيد'**
  String get adminUsersLoadMore;

  /// No description provided for @adminUserTitle.
  ///
  /// In ar, this message translates to:
  /// **'صفحة المستخدم'**
  String get adminUserTitle;

  /// No description provided for @adminUserPublicData.
  ///
  /// In ar, this message translates to:
  /// **'البيانات العامة'**
  String get adminUserPublicData;

  /// No description provided for @adminUserStats.
  ///
  /// In ar, this message translates to:
  /// **'الإحصائيات'**
  String get adminUserStats;

  /// No description provided for @adminUserReports.
  ///
  /// In ar, this message translates to:
  /// **'البلاغات'**
  String get adminUserReports;

  /// No description provided for @adminUserAudit.
  ///
  /// In ar, this message translates to:
  /// **'تاريخ الإجراءات'**
  String get adminUserAudit;

  /// No description provided for @adminUserBioEmpty.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد نبذة'**
  String get adminUserBioEmpty;

  /// No description provided for @adminUserJoined.
  ///
  /// In ar, this message translates to:
  /// **'تاريخ الانضمام'**
  String get adminUserJoined;

  /// No description provided for @adminUserActions.
  ///
  /// In ar, this message translates to:
  /// **'الإجراءات'**
  String get adminUserActions;

  /// No description provided for @adminUserNoReports.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد بلاغات'**
  String get adminUserNoReports;

  /// No description provided for @adminUserNoAudit.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد إجراءات'**
  String get adminUserNoAudit;

  /// No description provided for @adminAuditFilterAdmin.
  ///
  /// In ar, this message translates to:
  /// **'كل المشرفين'**
  String get adminAuditFilterAdmin;

  /// No description provided for @adminAuditFilterType.
  ///
  /// In ar, this message translates to:
  /// **'كل الأنواع'**
  String get adminAuditFilterType;

  /// No description provided for @adminConfirmActionTitle.
  ///
  /// In ar, this message translates to:
  /// **'تأكيد الإجراء'**
  String get adminConfirmActionTitle;

  /// No description provided for @adminConfirmActionBody.
  ///
  /// In ar, this message translates to:
  /// **'هل تريد تنفيذ هذا الإجراء؟'**
  String get adminConfirmActionBody;

  /// No description provided for @adminConfirmAction.
  ///
  /// In ar, this message translates to:
  /// **'تأكيد'**
  String get adminConfirmAction;

  /// No description provided for @adminCommentsBlocked.
  ///
  /// In ar, this message translates to:
  /// **'التعليق موقوف'**
  String get adminCommentsBlocked;

  /// No description provided for @adminCommentsAllow.
  ///
  /// In ar, this message translates to:
  /// **'السماح بالتعليق'**
  String get adminCommentsAllow;

  /// No description provided for @adminUserLink.
  ///
  /// In ar, this message translates to:
  /// **'عرض الصفحة العامة'**
  String get adminUserLink;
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
      <String>['ar', 'en'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'ar':
      return AppLocalizationsAr();
    case 'en':
      return AppLocalizationsEn();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
