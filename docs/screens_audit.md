# مراجعة كل الشاشات (البرومبت 05)

> حالة هذه الجلسة: أُنجز الجرد وكتابة خطة الفحص. لم تُراجع الشاشات بصرياً
> على جهاز، ولم تُجرَ إصلاحات واجهات في هذه الجلسة. كل صف أدناه يذكر الحالة
> الصادقة: «جرد» تعني أن الشاشة مذكورة في الراوتر/الكود ولم تُفحص بصرياً بعد.

## 1) جرد الشاشات

المصدر: `lib/core/router/app_router.dart` و`lib/core/router/app_routes.dart`
و`grep class *Screen extends` (38 شاشة)، مع النوافذ الكبيرة الموحدة عبر
`AppSheets` (جردها في `docs/design_audit.md`).

- الأساسية: Splash، Setup، SignIn، ProgressiveRegister، ForgotPassword،
  EmailVerification، ProfileUnknown، AccountDeletion، Latest، Explore،
  AnimeDetails، Player، Downloads، Library، WhatsNew، RouteErrorScreen.
- الحساب: Settings، Profile، PublicProfile، Notifications، WatchStats،
  SyncDiagnostics (شاشة تشخيص داخل الإعدادات)، SourceHealth، وحوارات
  الأجهزة/الإبلاغ/الإعدادات.
- المجتمع: Leaderboard، Admins، MyReports، AdminReportDetail،
  AdminUserDetail، وإعلانات/تعليقات (نتوءات داخل شاشات).
- المتجر: GameScreen، BadgeClosetScreen، ونوافذ المهام/المتجر/السجل.
- الإدارة: AdminScreen، CannedRepliesScreen، AdminReportDetail،
  AdminUserDetail، AdminUserDetail actions.
- الخاصة: BannedScreen، RouteErrorScreen، شاشات انقطاع الاتصال وحالات
  الخطأ داخل `FeedbackStates`، التحديث الإجباري (`UpdateCenter`).

## 2) قائمة الفحص لكل شاشة (المنهج)

لكل شاشة يُفحص: تسلسل بصري وإجراء أساسي واحد؛ ازدحام ومحاذاة ومسافات؛
قص/التفاف النصوص وتمطيط الصور؛ حالات التحميل (Skeleton مطابق)، الفراغ،
الخطأ مع إعادة، عدم الاتصال؛ عدم ظهور «لا توجد نتائج» قبل انتهاء البحث؛
زر الرجوع والإيماءة وحفظ الحالة؛ إغلاق لوحة المفاتيح؛ أهداف لمس 48dp
ووصف للأيقونات.

## 3) مصفوفة العرض

- اللغة: `ar` (RTL) و`en`.
- المظهر: `light` و`dark` و`black` (باقي السمات في `RenderTheme`).
- الأجهزة في `test/support/render_harness.dart`: هاتف صغير 320×568،
  هاتف 400×860، هاتف كبير 430×932، هاتف عرضي 860×400، تابلت طولي
  800×1280، تابلت عرضي 1280×800.
- حجم الخط: 1.0 و1.3 (والاختبار الحالي يغطي أيضاً 2.0).

## 4) بيانات الحالات القصوى (المطلوب تغطيتها)

اسم ظاهر ويوزر بأقصى طول؛ نبذة كاملة؛ عناوين أعمال طويلة؛ أرقام ضخمة
في الساعات والحلقات والعملات؛ حساب جديد فارغ؛ مكتبة ضخمة؛ أدمن؛ محظور.

## 5) ترتيب التنفيذ

1. حرج: انهيار/منع استخدام/فقد بيانات (يُصلح أولاً فوراً).
2. مهم: قص نصوص، overflow، أزرار رجوع/حفظ حالة، لمس أقل من 48dp.
3. تحسين: محاذاة ومسافات وتفاصيل شكلية.

## 6) جدول الشاشات

| الشاشة | المسار/المكان | المشكلة | الأهمية | الإصلاح | الحالة |
| :--- | :--- | :--- | :--- | :--- | :--- |
| SplashScreen | `/splash` | لم تُفحص بصرياً | — | — | جرد |
| SetupScreen | `/setup` | لم تُفحص بصرياً | — | — | جرد |
| SignInScreen | `/auth/sign-in` | لم تُفحص بصرياً | — | — | جرد |
| ProgressiveRegisterScreen | `/auth/register` | لم تُفحص بصرياً | — | — | جرد |
| ForgotPasswordScreen | `/auth/forgot-password` | لم تُفحص بصرياً | — | — | جرد |
| EmailVerificationScreen | `/auth/verify-email` | توجد اختبارات سابقة (الإرسال/العدّاد/الخروج)؛ لم تُفحص بصرياً | — | — | جرد + اختبارات موجودة |
| ProfileUnknownScreen | `/auth/profile-unknown` | لم تُفحص بصرياً | — | — | جرد |
| AccountDeletionScreen | `/auth/deleting` | لم تُفحص بصرياً | — | — | جرد |
| WhatsNewScreen | `/whats-new` | حُوّلت نافذة سجل الإصدارات إلى `AppSheets.show` في الجلسة السابقة | — | — | جرد |
| LatestScreen | `/latest` | لم تُفحص بصرياً | — | — | جرد |
| ExploreScreen | `/explore` | لم تُفحص بصرياً | — | — | جرد |
| LibraryScreen | `/library` | لم تُفحص بصرياً | — | — | جرد |
| AnimeDetailsScreen | `/anime/:ref` | لم تُفحص بصرياً | — | — | جرد |
| PlayerScreen | `/watch/:episode` | لوحة السيرفرات الجانبية تستخدم `showGeneralDialog` (استثناء المشغل) | مهم | مراجعة لاحقة ضمن المشغل | جرد |
| DownloadsScreen | `/downloads` | لم تُفحص بصرياً | — | — | جرد |
| SettingsScreen | `/settings` | لوحة/رأس الإعدادات معتمد ولا يُعاد تصميمه | — | — | جرد |
| ProfileScreen | `/profile` | لم تُفحص بصرياً | — | — | جرد |
| PublicProfileScreen | `/u/:uid` | أُضيف هيكل/إعادة محاولة سابقاً؛ لم تُفحص بصرياً | — | — | جرد |
| LeaderboardScreen | `/leaderboard` | ترتيب التعادل وإعادة المحاولة أُصلحا سابقاً؛ لم تُفحص بصرياً | — | — | جرد |
| WatchStatsScreen | `/stats` | لم تُفحص بصرياً | — | — | جرد |
| NotificationsScreen | `/notifications` | لم تُفحص بصرياً | — | — | جرد |
| SyncDiagnosticsScreen | الإعدادات | شاشة تشخيص داخل التطبيق (قاعدة 9) | مهم | إزالة/نقل خارج التطبيق في مرحلة لاحقة | جرد — مخالفة محتملة |
| SourceHealthScreen | الإعدادات | شاشة حالة مصادر تشخيصية | تحسين | تقييم الإبقاء/الدمج | جرد |
| NotificationsDiagnosticsScreen | الإشعارات | شاشة تشخيص داخل التطبيق | مهم | تقييم الإزالة | جرد — مخالفة محتملة |
| AdminsScreen | `/admins` | لم تُفحص بصرياً | — | — | جرد |
| MyReportsScreen | `/help/reports` | لم تُفحص بصرياً | — | — | جرد |
| AdminScreen | `/admin` | لم تُفحص بصرياً | — | — | جرد |
| CannedRepliesScreen | `/admin/canned` | لم تُفحص بصرياً | — | — | جرد |
| AdminReportDetailScreen | `/admin/reports/:id` | لم تُفحص بصرياً | — | — | جرد |
| AdminUserDetailScreen | `/admin/users/:uid` | لم تُفحص بصرياً | — | — | جرد |
| GameScreen | `/game` | لم تُفحص بصرياً | — | — | جرد |
| BadgeClosetScreen | `/game/badges` | لم تُفحص بصرياً | — | — | جرد |
| BannedScreen | توجيه الحظر | لم تُفحص بصرياً | — | — | جرد |
| PrivacyScreen | `/privacy` | مغطاة في مصفوفة العرض (تابلت عربي داكن) | — | — | مغطاة اختباراً |
| TermsScreen | `/terms` | لم تُفحص بصرياً | — | — | جرد |
| HelpGuideScreen | `/help/guide` | لم تُفحص بصرياً | — | — | جرد |
| HelpFaqScreen | `/help/faq` | لم تُفحص بصرياً | — | — | جرد |
| RouteErrorScreen | خطأ الراوتر | مغطاة في اختبار المصفوفة (عربي/إنجليزي، خط 2.0) | — | — | مغطاة اختباراً |

## 7) ما تم التحقق منه فعلياً في هذه الجلسة

- `python3 tools/check_design_tokens.py` و`check_toast_usage.py`.
- `flutter analyze`.
- `flutter test test/render_matrix_test.dart`: 39 اختباراً ناجحاً تغطي
  المكونات المشتركة على هاتف صغير وتابلت عرضي، خط 1.0/1.3/2.0،
  السمات الثلاث، والعربية والإنجليزية، مع فحص overflow وأهداف اللمس
  ووصف الأيقونات، إضافة إلى صفحة الخصوصية وشاشة خطأ الراوتر.
- لا اختبارات golden موجودة إلى الآن.

## 8) أين توقفت

اكتمل الجرد وكتابة المنهج والجدول. لم تبدأ مراجعة الشاشات الفردية بصرياً
ولا إصلاحات overflow/الحالات، ولم تُضف اختبارات شاشات جديدة.
