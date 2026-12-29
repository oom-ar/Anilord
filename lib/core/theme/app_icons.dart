import 'package:material_ui/material_ui.dart';

abstract final class AppIcons {
  /// The app's one icon set: Phosphor, line weight for idle controls and fill
  /// weight for the selected/active state. No screen imports an icon package or
  /// names a glyph directly; every concept resolves through this class.
  ///
  /// Phosphor marks every glyph as direction-sensitive, which makes Flutter
  /// mirror neutral icons (play, bell, settings) in Arabic. Each glyph here is
  /// declared with the correct flag: only true directional arrows, chevrons and
  /// exit/share glyphs mirror in right-to-left reading order.

  static const IconData arrowCircleDown = IconData(
    0xe028,
    fontFamily: 'PhosphorRegular',
    fontPackage: 'phosphor_icons',
    matchTextDirection: false,
  );
  static const IconData arrowClockwise = IconData(
    0xe036,
    fontFamily: 'PhosphorRegular',
    fontPackage: 'phosphor_icons',
    matchTextDirection: false,
  );
  static const IconData arrowCounterClockwise = IconData(
    0xe038,
    fontFamily: 'PhosphorRegular',
    fontPackage: 'phosphor_icons',
    matchTextDirection: false,
  );
  static const IconData arrowLeft = IconData(
    0xe058,
    fontFamily: 'PhosphorRegular',
    fontPackage: 'phosphor_icons',
    matchTextDirection: true,
  );
  static const IconData arrowRight = IconData(
    0xe06c,
    fontFamily: 'PhosphorRegular',
    fontPackage: 'phosphor_icons',
    matchTextDirection: true,
  );
  static const IconData arrowsClockwise = IconData(
    0xe094,
    fontFamily: 'PhosphorRegular',
    fontPackage: 'phosphor_icons',
    matchTextDirection: false,
  );
  static const IconData arrowsDownUp = IconData(
    0xe098,
    fontFamily: 'PhosphorRegular',
    fontPackage: 'phosphor_icons',
    matchTextDirection: false,
  );
  static const IconData arrowsLeftRight = IconData(
    0xe0a0,
    fontFamily: 'PhosphorRegular',
    fontPackage: 'phosphor_icons',
    matchTextDirection: true,
  );
  static const IconData at = IconData(
    0xe0ac,
    fontFamily: 'PhosphorRegular',
    fontPackage: 'phosphor_icons',
    matchTextDirection: false,
  );
  static const IconData batteryCharging = IconData(
    0xe0ba,
    fontFamily: 'PhosphorRegular',
    fontPackage: 'phosphor_icons',
    matchTextDirection: false,
  );
  static const IconData bell = IconData(
    0xe0ce,
    fontFamily: 'PhosphorRegular',
    fontPackage: 'phosphor_icons',
    matchTextDirection: false,
  );
  static const IconData bellRinging = IconData(
    0xe5e8,
    fontFamily: 'PhosphorRegular',
    fontPackage: 'phosphor_icons',
    matchTextDirection: false,
  );
  static const IconData bellSimple = IconData(
    0xe0d0,
    fontFamily: 'PhosphorRegular',
    fontPackage: 'phosphor_icons',
    matchTextDirection: false,
  );
  static const IconData bellSlash = IconData(
    0xe0d4,
    fontFamily: 'PhosphorRegular',
    fontPackage: 'phosphor_icons',
    matchTextDirection: false,
  );
  static const IconData bookmarkSimple = IconData(
    0xe0ea,
    fontFamily: 'PhosphorRegular',
    fontPackage: 'phosphor_icons',
    matchTextDirection: false,
  );
  static const IconData booksFill = IconData(
    0xe758,
    fontFamily: 'PhosphorFill',
    fontPackage: 'phosphor_icons',
    matchTextDirection: false,
  );
  static const IconData books = IconData(
    0xe758,
    fontFamily: 'PhosphorRegular',
    fontPackage: 'phosphor_icons',
    matchTextDirection: false,
  );
  static const IconData broom = IconData(
    0xec54,
    fontFamily: 'PhosphorRegular',
    fontPackage: 'phosphor_icons',
    matchTextDirection: false,
  );
  static const IconData calendar = IconData(
    0xe108,
    fontFamily: 'PhosphorRegular',
    fontPackage: 'phosphor_icons',
    matchTextDirection: false,
  );
  static const IconData calendarBlankFill = IconData(
    0xe10a,
    fontFamily: 'PhosphorFill',
    fontPackage: 'phosphor_icons',
    matchTextDirection: false,
  );
  static const IconData calendarBlank = IconData(
    0xe10a,
    fontFamily: 'PhosphorRegular',
    fontPackage: 'phosphor_icons',
    matchTextDirection: false,
  );
  static const IconData calendarPlus = IconData(
    0xe714,
    fontFamily: 'PhosphorRegular',
    fontPackage: 'phosphor_icons',
    matchTextDirection: false,
  );
  static const IconData camera = IconData(
    0xe10e,
    fontFamily: 'PhosphorRegular',
    fontPackage: 'phosphor_icons',
    matchTextDirection: false,
  );
  static const IconData caretDown = IconData(
    0xe136,
    fontFamily: 'PhosphorRegular',
    fontPackage: 'phosphor_icons',
    matchTextDirection: false,
  );
  static const IconData caretLeft = IconData(
    0xe138,
    fontFamily: 'PhosphorRegular',
    fontPackage: 'phosphor_icons',
    matchTextDirection: true,
  );
  static const IconData caretRight = IconData(
    0xe13a,
    fontFamily: 'PhosphorRegular',
    fontPackage: 'phosphor_icons',
    matchTextDirection: true,
  );
  static const IconData chartBar = IconData(
    0xe150,
    fontFamily: 'PhosphorRegular',
    fontPackage: 'phosphor_icons',
    matchTextDirection: false,
  );
  static const IconData checkFill = IconData(
    0xe182,
    fontFamily: 'PhosphorFill',
    fontPackage: 'phosphor_icons',
    matchTextDirection: false,
  );
  static const IconData check = IconData(
    0xe182,
    fontFamily: 'PhosphorRegular',
    fontPackage: 'phosphor_icons',
    matchTextDirection: false,
  );
  static const IconData checkCircleFill = IconData(
    0xe184,
    fontFamily: 'PhosphorFill',
    fontPackage: 'phosphor_icons',
    matchTextDirection: false,
  );
  static const IconData checkCircle = IconData(
    0xe184,
    fontFamily: 'PhosphorRegular',
    fontPackage: 'phosphor_icons',
    matchTextDirection: false,
  );
  static const IconData checkSquare = IconData(
    0xe186,
    fontFamily: 'PhosphorRegular',
    fontPackage: 'phosphor_icons',
    matchTextDirection: false,
  );
  static const IconData checks = IconData(
    0xe53a,
    fontFamily: 'PhosphorRegular',
    fontPackage: 'phosphor_icons',
    matchTextDirection: false,
  );
  static const IconData circle = IconData(
    0xe18a,
    fontFamily: 'PhosphorRegular',
    fontPackage: 'phosphor_icons',
    matchTextDirection: false,
  );
  static const IconData circleHalf = IconData(
    0xe18c,
    fontFamily: 'PhosphorRegular',
    fontPackage: 'phosphor_icons',
    matchTextDirection: false,
  );
  static const IconData clockFill = IconData(
    0xe19a,
    fontFamily: 'PhosphorFill',
    fontPackage: 'phosphor_icons',
    matchTextDirection: false,
  );
  static const IconData clock = IconData(
    0xe19a,
    fontFamily: 'PhosphorRegular',
    fontPackage: 'phosphor_icons',
    matchTextDirection: false,
  );
  static const IconData clockCounterClockwise = IconData(
    0xe1a0,
    fontFamily: 'PhosphorRegular',
    fontPackage: 'phosphor_icons',
    matchTextDirection: false,
  );
  static const IconData cloudArrowUp = IconData(
    0xe1ae,
    fontFamily: 'PhosphorRegular',
    fontPackage: 'phosphor_icons',
    matchTextDirection: false,
  );
  static const IconData cloudSlash = IconData(
    0xe1b6,
    fontFamily: 'PhosphorRegular',
    fontPackage: 'phosphor_icons',
    matchTextDirection: false,
  );
  static const IconData compassFill = IconData(
    0xe1c8,
    fontFamily: 'PhosphorFill',
    fontPackage: 'phosphor_icons',
    matchTextDirection: false,
  );
  static const IconData compass = IconData(
    0xe1c8,
    fontFamily: 'PhosphorRegular',
    fontPackage: 'phosphor_icons',
    matchTextDirection: false,
  );
  static const IconData copy = IconData(
    0xe1ca,
    fontFamily: 'PhosphorRegular',
    fontPackage: 'phosphor_icons',
    matchTextDirection: false,
  );
  static const IconData crop = IconData(
    0xe1d4,
    fontFamily: 'PhosphorRegular',
    fontPackage: 'phosphor_icons',
    matchTextDirection: false,
  );
  static const IconData dotsThreeVertical = IconData(
    0xe208,
    fontFamily: 'PhosphorRegular',
    fontPackage: 'phosphor_icons',
    matchTextDirection: false,
  );
  static const IconData downloadSimpleFill = IconData(
    0xe20c,
    fontFamily: 'PhosphorFill',
    fontPackage: 'phosphor_icons',
    matchTextDirection: false,
  );
  static const IconData downloadSimple = IconData(
    0xe20c,
    fontFamily: 'PhosphorRegular',
    fontPackage: 'phosphor_icons',
    matchTextDirection: false,
  );
  static const IconData envelopeSimple = IconData(
    0xe218,
    fontFamily: 'PhosphorRegular',
    fontPackage: 'phosphor_icons',
    matchTextDirection: false,
  );
  static const IconData export = IconData(
    0xeaf0,
    fontFamily: 'PhosphorRegular',
    fontPackage: 'phosphor_icons',
    matchTextDirection: true,
  );
  static const IconData eye = IconData(
    0xe220,
    fontFamily: 'PhosphorRegular',
    fontPackage: 'phosphor_icons',
    matchTextDirection: false,
  );
  static const IconData eyeSlash = IconData(
    0xe224,
    fontFamily: 'PhosphorRegular',
    fontPackage: 'phosphor_icons',
    matchTextDirection: false,
  );
  static const IconData fastForward = IconData(
    0xe6a6,
    fontFamily: 'PhosphorRegular',
    fontPackage: 'phosphor_icons',
    matchTextDirection: true,
  );
  static const IconData fileText = IconData(
    0xe23a,
    fontFamily: 'PhosphorRegular',
    fontPackage: 'phosphor_icons',
    matchTextDirection: false,
  );
  static const IconData fire = IconData(
    0xe242,
    fontFamily: 'PhosphorRegular',
    fontPackage: 'phosphor_icons',
    matchTextDirection: false,
  );
  static const IconData fireFill = IconData(
    0xe242,
    fontFamily: 'PhosphorFill',
    fontPackage: 'phosphor_icons',
    matchTextDirection: false,
  );
  static const IconData flag = IconData(
    0xe244,
    fontFamily: 'PhosphorRegular',
    fontPackage: 'phosphor_icons',
    matchTextDirection: false,
  );
  static const IconData funnel = IconData(
    0xe266,
    fontFamily: 'PhosphorRegular',
    fontPackage: 'phosphor_icons',
    matchTextDirection: false,
  );
  static const IconData gauge = IconData(
    0xe628,
    fontFamily: 'PhosphorRegular',
    fontPackage: 'phosphor_icons',
    matchTextDirection: false,
  );
  static const IconData gearSixFill = IconData(
    0xe272,
    fontFamily: 'PhosphorFill',
    fontPackage: 'phosphor_icons',
    matchTextDirection: false,
  );
  static const IconData gearSix = IconData(
    0xe272,
    fontFamily: 'PhosphorRegular',
    fontPackage: 'phosphor_icons',
    matchTextDirection: false,
  );
  static const IconData globe = IconData(
    0xe288,
    fontFamily: 'PhosphorRegular',
    fontPackage: 'phosphor_icons',
    matchTextDirection: false,
  );
  static const IconData handPointing = IconData(
    0xe29a,
    fontFamily: 'PhosphorRegular',
    fontPackage: 'phosphor_icons',
    matchTextDirection: false,
  );
  static const IconData hardDrives = IconData(
    0xe2a0,
    fontFamily: 'PhosphorRegular',
    fontPackage: 'phosphor_icons',
    matchTextDirection: false,
  );
  static const IconData hash = IconData(
    0xe2a2,
    fontFamily: 'PhosphorRegular',
    fontPackage: 'phosphor_icons',
    matchTextDirection: false,
  );
  static const IconData identificationBadge = IconData(
    0xe6f6,
    fontFamily: 'PhosphorRegular',
    fontPackage: 'phosphor_icons',
    matchTextDirection: false,
  );
  static const IconData image = IconData(
    0xe2ca,
    fontFamily: 'PhosphorRegular',
    fontPackage: 'phosphor_icons',
    matchTextDirection: false,
  );
  static const IconData imageSquare = IconData(
    0xe2cc,
    fontFamily: 'PhosphorRegular',
    fontPackage: 'phosphor_icons',
    matchTextDirection: false,
  );
  static const IconData images = IconData(
    0xe836,
    fontFamily: 'PhosphorRegular',
    fontPackage: 'phosphor_icons',
    matchTextDirection: false,
  );
  static const IconData infoFill = IconData(
    0xe2ce,
    fontFamily: 'PhosphorFill',
    fontPackage: 'phosphor_icons',
    matchTextDirection: false,
  );
  static const IconData info = IconData(
    0xe2ce,
    fontFamily: 'PhosphorRegular',
    fontPackage: 'phosphor_icons',
    matchTextDirection: false,
  );
  static const IconData leaf = IconData(
    0xe2da,
    fontFamily: 'PhosphorRegular',
    fontPackage: 'phosphor_icons',
    matchTextDirection: false,
  );
  static const IconData linkSimple = IconData(
    0xe2e6,
    fontFamily: 'PhosphorRegular',
    fontPackage: 'phosphor_icons',
    matchTextDirection: false,
  );
  static const IconData listChecks = IconData(
    0xeadc,
    fontFamily: 'PhosphorRegular',
    fontPackage: 'phosphor_icons',
    matchTextDirection: false,
  );
  static const IconData lock = IconData(
    0xe2fa,
    fontFamily: 'PhosphorRegular',
    fontPackage: 'phosphor_icons',
    matchTextDirection: false,
  );
  static const IconData lockSimple = IconData(
    0xe308,
    fontFamily: 'PhosphorRegular',
    fontPackage: 'phosphor_icons',
    matchTextDirection: false,
  );
  static const IconData magnifyingGlass = IconData(
    0xe30c,
    fontFamily: 'PhosphorRegular',
    fontPackage: 'phosphor_icons',
    matchTextDirection: false,
  );
  static const IconData moon = IconData(
    0xe330,
    fontFamily: 'PhosphorRegular',
    fontPackage: 'phosphor_icons',
    matchTextDirection: false,
  );
  static const IconData moonStars = IconData(
    0xe58e,
    fontFamily: 'PhosphorRegular',
    fontPackage: 'phosphor_icons',
    matchTextDirection: false,
  );
  static const IconData paintBrush = IconData(
    0xe6f0,
    fontFamily: 'PhosphorRegular',
    fontPackage: 'phosphor_icons',
    matchTextDirection: false,
  );
  static const IconData pauseFill = IconData(
    0xe39e,
    fontFamily: 'PhosphorFill',
    fontPackage: 'phosphor_icons',
    matchTextDirection: false,
  );
  static const IconData pause = IconData(
    0xe39e,
    fontFamily: 'PhosphorRegular',
    fontPackage: 'phosphor_icons',
    matchTextDirection: false,
  );
  static const IconData pauseCircle = IconData(
    0xe3a0,
    fontFamily: 'PhosphorRegular',
    fontPackage: 'phosphor_icons',
    matchTextDirection: false,
  );
  static const IconData pencilSimple = IconData(
    0xe3b4,
    fontFamily: 'PhosphorRegular',
    fontPackage: 'phosphor_icons',
    matchTextDirection: false,
  );
  static const IconData pictureInpicture = IconData(
    0xe64c,
    fontFamily: 'PhosphorRegular',
    fontPackage: 'phosphor_icons',
    matchTextDirection: false,
  );
  static const IconData playFill = IconData(
    0xe3d0,
    fontFamily: 'PhosphorFill',
    fontPackage: 'phosphor_icons',
    matchTextDirection: false,
  );
  static const IconData play = IconData(
    0xe3d0,
    fontFamily: 'PhosphorRegular',
    fontPackage: 'phosphor_icons',
    matchTextDirection: false,
  );
  static const IconData playCircleFill = IconData(
    0xe3d2,
    fontFamily: 'PhosphorFill',
    fontPackage: 'phosphor_icons',
    matchTextDirection: false,
  );
  static const IconData playCircle = IconData(
    0xe3d2,
    fontFamily: 'PhosphorRegular',
    fontPackage: 'phosphor_icons',
    matchTextDirection: false,
  );
  static const IconData plus = IconData(
    0xe3d4,
    fontFamily: 'PhosphorRegular',
    fontPackage: 'phosphor_icons',
    matchTextDirection: false,
  );
  static const IconData rows = IconData(
    0xe5a2,
    fontFamily: 'PhosphorRegular',
    fontPackage: 'phosphor_icons',
    matchTextDirection: false,
  );
  static const IconData shareNetwork = IconData(
    0xe408,
    fontFamily: 'PhosphorRegular',
    fontPackage: 'phosphor_icons',
    matchTextDirection: true,
  );
  static const IconData shieldCheck = IconData(
    0xe40c,
    fontFamily: 'PhosphorRegular',
    fontPackage: 'phosphor_icons',
    matchTextDirection: false,
  );
  static const IconData shieldChevron = IconData(
    0xe40e,
    fontFamily: 'PhosphorRegular',
    fontPackage: 'phosphor_icons',
    matchTextDirection: false,
  );
  static const IconData shuffle = IconData(
    0xe422,
    fontFamily: 'PhosphorRegular',
    fontPackage: 'phosphor_icons',
    matchTextDirection: false,
  );
  static const IconData signOut = IconData(
    0xe42a,
    fontFamily: 'PhosphorRegular',
    fontPackage: 'phosphor_icons',
    matchTextDirection: true,
  );
  static const IconData skipBack = IconData(
    0xe5a4,
    fontFamily: 'PhosphorRegular',
    fontPackage: 'phosphor_icons',
    matchTextDirection: true,
  );
  static const IconData skipForward = IconData(
    0xe5a6,
    fontFamily: 'PhosphorRegular',
    fontPackage: 'phosphor_icons',
    matchTextDirection: true,
  );
  static const IconData slidersHorizontal = IconData(
    0xe434,
    fontFamily: 'PhosphorRegular',
    fontPackage: 'phosphor_icons',
    matchTextDirection: false,
  );
  static const IconData sortAscending = IconData(
    0xe444,
    fontFamily: 'PhosphorRegular',
    fontPackage: 'phosphor_icons',
    matchTextDirection: false,
  );
  static const IconData sortDescending = IconData(
    0xe446,
    fontFamily: 'PhosphorRegular',
    fontPackage: 'phosphor_icons',
    matchTextDirection: false,
  );
  static const IconData sparkleFill = IconData(
    0xe6a2,
    fontFamily: 'PhosphorFill',
    fontPackage: 'phosphor_icons',
    matchTextDirection: false,
  );
  static const IconData sparkle = IconData(
    0xe6a2,
    fontFamily: 'PhosphorRegular',
    fontPackage: 'phosphor_icons',
    matchTextDirection: false,
  );
  static const IconData speakerHigh = IconData(
    0xe44a,
    fontFamily: 'PhosphorRegular',
    fontPackage: 'phosphor_icons',
    matchTextDirection: false,
  );
  static const IconData speakerLow = IconData(
    0xe44c,
    fontFamily: 'PhosphorRegular',
    fontPackage: 'phosphor_icons',
    matchTextDirection: false,
  );
  static const IconData speakerSlash = IconData(
    0xe45a,
    fontFamily: 'PhosphorRegular',
    fontPackage: 'phosphor_icons',
    matchTextDirection: false,
  );
  static const IconData microphone = IconData(
    0xe326,
    fontFamily: 'PhosphorRegular',
    fontPackage: 'phosphor_icons',
    matchTextDirection: false,
  );
  static const IconData stopCircle = IconData(
    0xe46e,
    fontFamily: 'PhosphorRegular',
    fontPackage: 'phosphor_icons',
    matchTextDirection: false,
  );
  static const IconData microphoneSlash = IconData(
    0xe328,
    fontFamily: 'PhosphorRegular',
    fontPackage: 'phosphor_icons',
    matchTextDirection: false,
  );
  static const IconData squaresFour = IconData(
    0xe464,
    fontFamily: 'PhosphorRegular',
    fontPackage: 'phosphor_icons',
    matchTextDirection: false,
  );
  static const IconData stack = IconData(
    0xe466,
    fontFamily: 'PhosphorRegular',
    fontPackage: 'phosphor_icons',
    matchTextDirection: false,
  );
  static const IconData star = IconData(
    0xe46a,
    fontFamily: 'PhosphorRegular',
    fontPackage: 'phosphor_icons',
    matchTextDirection: false,
  );
  static const IconData subtitles = IconData(
    0xe1a8,
    fontFamily: 'PhosphorRegular',
    fontPackage: 'phosphor_icons',
    matchTextDirection: false,
  );
  static const IconData sun = IconData(
    0xe472,
    fontFamily: 'PhosphorRegular',
    fontPackage: 'phosphor_icons',
    matchTextDirection: false,
  );
  static const IconData television = IconData(
    0xe754,
    fontFamily: 'PhosphorRegular',
    fontPackage: 'phosphor_icons',
    matchTextDirection: false,
  );
  static const IconData textT = IconData(
    0xe48a,
    fontFamily: 'PhosphorRegular',
    fontPackage: 'phosphor_icons',
    matchTextDirection: false,
  );
  static const IconData translate = IconData(
    0xe4a2,
    fontFamily: 'PhosphorRegular',
    fontPackage: 'phosphor_icons',
    matchTextDirection: false,
  );
  static const IconData trash = IconData(
    0xe4a6,
    fontFamily: 'PhosphorRegular',
    fontPackage: 'phosphor_icons',
    matchTextDirection: false,
  );
  static const IconData user = IconData(
    0xe4c2,
    fontFamily: 'PhosphorRegular',
    fontPackage: 'phosphor_icons',
    matchTextDirection: false,
  );
  static const IconData warningFill = IconData(
    0xe4e0,
    fontFamily: 'PhosphorFill',
    fontPackage: 'phosphor_icons',
    matchTextDirection: false,
  );
  static const IconData warningCircleFill = IconData(
    0xe4e2,
    fontFamily: 'PhosphorFill',
    fontPackage: 'phosphor_icons',
    matchTextDirection: false,
  );
  static const IconData warningCircle = IconData(
    0xe4e2,
    fontFamily: 'PhosphorRegular',
    fontPackage: 'phosphor_icons',
    matchTextDirection: false,
  );
  static const IconData warningOctagonFill = IconData(
    0xe4e4,
    fontFamily: 'PhosphorFill',
    fontPackage: 'phosphor_icons',
    matchTextDirection: false,
  );
  static const IconData warningOctagon = IconData(
    0xe4e4,
    fontFamily: 'PhosphorRegular',
    fontPackage: 'phosphor_icons',
    matchTextDirection: false,
  );
  static const IconData wifiHigh = IconData(
    0xe4ea,
    fontFamily: 'PhosphorRegular',
    fontPackage: 'phosphor_icons',
    matchTextDirection: false,
  );
  static const IconData wifiSlash = IconData(
    0xe4f2,
    fontFamily: 'PhosphorRegular',
    fontPackage: 'phosphor_icons',
    matchTextDirection: false,
  );
  static const IconData x = IconData(
    0xe4f6,
    fontFamily: 'PhosphorRegular',
    fontPackage: 'phosphor_icons',
    matchTextDirection: false,
  );
  static const IconData xCircleFill = IconData(
    0xe4f8,
    fontFamily: 'PhosphorFill',
    fontPackage: 'phosphor_icons',
    matchTextDirection: false,
  );
  static const IconData xCircle = IconData(
    0xe4f8,
    fontFamily: 'PhosphorRegular',
    fontPackage: 'phosphor_icons',
    matchTextDirection: false,
  );

  // Semantic names used by new code.
  static const IconData starFilled = IconData(
    0xe46a,
    fontFamily: 'PhosphorFill',
    fontPackage: 'phosphor_icons',
    matchTextDirection: false,
  );
  static const IconData checkBold = IconData(
    0xe182,
    fontFamily: 'PhosphorBold',
    fontPackage: 'phosphor_icons',
    matchTextDirection: false,
  );
  static const IconData warning = IconData(
    0xe4e0,
    fontFamily: 'PhosphorFill',
    fontPackage: 'phosphor_icons',
    matchTextDirection: false,
  );
  static const IconData download = IconData(
    0xe20c,
    fontFamily: 'PhosphorRegular',
    fontPackage: 'phosphor_icons',
    matchTextDirection: false,
  );
  static const IconData library = IconData(
    0xe758,
    fontFamily: 'PhosphorRegular',
    fontPackage: 'phosphor_icons',
    matchTextDirection: false,
  );
  static const IconData add = IconData(
    0xe3d4,
    fontFamily: 'PhosphorRegular',
    fontPackage: 'phosphor_icons',
    matchTextDirection: false,
  );
  static const IconData remove = IconData(
    0xe4a6,
    fontFamily: 'PhosphorRegular',
    fontPackage: 'phosphor_icons',
    matchTextDirection: false,
  );
  static const IconData error = IconData(
    0xe4e2,
    fontFamily: 'PhosphorRegular',
    fontPackage: 'phosphor_icons',
    matchTextDirection: false,
  );
  static const IconData retry = IconData(
    0xe036,
    fontFamily: 'PhosphorRegular',
    fontPackage: 'phosphor_icons',
    matchTextDirection: false,
  );
  static const IconData settings = IconData(
    0xe272,
    fontFamily: 'PhosphorRegular',
    fontPackage: 'phosphor_icons',
    matchTextDirection: false,
  );
  static const IconData notification = IconData(
    0xe0ce,
    fontFamily: 'PhosphorRegular',
    fontPackage: 'phosphor_icons',
    matchTextDirection: false,
  );
  static const IconData search = IconData(
    0xe30c,
    fontFamily: 'PhosphorRegular',
    fontPackage: 'phosphor_icons',
    matchTextDirection: false,
  );
  static const IconData filter = IconData(
    0xe266,
    fontFamily: 'PhosphorRegular',
    fontPackage: 'phosphor_icons',
    matchTextDirection: false,
  );
  static const IconData share = IconData(
    0xe408,
    fontFamily: 'PhosphorRegular',
    fontPackage: 'phosphor_icons',
    matchTextDirection: true,
  );
  static const IconData back = IconData(
    0xe058,
    fontFamily: 'PhosphorRegular',
    fontPackage: 'phosphor_icons',
    matchTextDirection: true,
  );
  static const IconData forward = IconData(
    0xe06c,
    fontFamily: 'PhosphorRegular',
    fontPackage: 'phosphor_icons',
    matchTextDirection: true,
  );
  static const IconData close = IconData(
    0xe4f6,
    fontFamily: 'PhosphorRegular',
    fontPackage: 'phosphor_icons',
    matchTextDirection: false,
  );
  static const IconData more = IconData(
    0xe208,
    fontFamily: 'PhosphorRegular',
    fontPackage: 'phosphor_icons',
    matchTextDirection: false,
  );
  // «الأحدث» wears the app's flame, line when idle and filled when selected.
  static const IconData latest = fire;
  static const IconData latestFill = fireFill;
  static const IconData exploreFill = IconData(
    0xe1c8,
    fontFamily: 'PhosphorFill',
    fontPackage: 'phosphor_icons',
    matchTextDirection: false,
  );
  static const IconData arrowUp = IconData(
    0xe08e,
    fontFamily: 'PhosphorRegular',
    fontPackage: 'phosphor_icons',
    matchTextDirection: false,
  );
  static const IconData bookOpenText = IconData(
    0xe8f2,
    fontFamily: 'PhosphorRegular',
    fontPackage: 'phosphor_icons',
    matchTextDirection: false,
  );
  static const IconData question = IconData(
    0xe3e8,
    fontFamily: 'PhosphorRegular',
    fontPackage: 'phosphor_icons',
    matchTextDirection: false,
  );
  static const IconData explore = IconData(
    0xe1c8,
    fontFamily: 'PhosphorRegular',
    fontPackage: 'phosphor_icons',
    matchTextDirection: false,
  );
  static const IconData success = IconData(
    0xe184,
    fontFamily: 'PhosphorFill',
    fontPackage: 'phosphor_icons',
    matchTextDirection: false,
  );
  static const IconData edit = IconData(
    0xe3b4,
    fontFamily: 'PhosphorRegular',
    fontPackage: 'phosphor_icons',
    matchTextDirection: false,
  );
  static const IconData account = IconData(
    0xe4c2,
    fontFamily: 'PhosphorRegular',
    fontPackage: 'phosphor_icons',
    matchTextDirection: false,
  );
  static const IconData history = IconData(
    0xe1a0,
    fontFamily: 'PhosphorRegular',
    fontPackage: 'phosphor_icons',
    matchTextDirection: false,
  );
  static const IconData tv = IconData(
    0xe754,
    fontFamily: 'PhosphorRegular',
    fontPackage: 'phosphor_icons',
    matchTextDirection: false,
  );
  static const IconData refresh = IconData(
    0xe036,
    fontFamily: 'PhosphorRegular',
    fontPackage: 'phosphor_icons',
    matchTextDirection: false,
  );
}
