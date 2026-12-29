import 'package:anilord/core/l10n/generated/app_localizations.dart';
import 'package:anilord/core/theme/app_icons.dart';
import 'package:anilord/core/updates/update_logic.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart';

/// One large feature shown as a swipeable card in «ما الجديد».
@immutable
class WhatsNewFeature {
  const WhatsNewFeature({
    required this.id,
    required this.icon,
    required this.title,
    required this.description,
    this.route,
    this.addedIn = '0.6',
  });

  final String id;
  final IconData icon;
  final String title;
  final String description;

  /// Where «جرّبها الآن» goes. Null hides the button when the feature has no
  /// single place in the app.
  final String? route;

  /// The release that added the feature; the «جديد» badge follows it.
  final String addedIn;
}

/// The features added in each version, newest first.
List<WhatsNewFeature> whatsNewFeatures(
  AppLocalizations l10n, {
  String? version,
}) {
  final String target = version == null ? '' : _majorMinor(version);
  final List<WhatsNewFeature> all = <WhatsNewFeature>[
    WhatsNewFeature(
      id: 'notifications',
      icon: AppIcons.bellRinging,
      title: l10n.whatsNewNotifyTitle,
      description: l10n.whatsNewNotifyDesc,
      route: '/notifications',
      addedIn: '0.6',
    ),
    WhatsNewFeature(
      id: 'in_app_updates',
      icon: AppIcons.arrowClockwise,
      title: l10n.whatsNewUpdateTitle,
      description: l10n.whatsNewUpdateDesc,
      route: '/settings',
      addedIn: '0.6',
    ),
    WhatsNewFeature(
      id: 'downloads',
      icon: AppIcons.downloadSimple,
      title: l10n.whatsNewDownloadTitle,
      description: l10n.whatsNewDownloadDesc,
      route: '/downloads',
      addedIn: '0.6',
    ),
    WhatsNewFeature(
      id: 'whats_new',
      icon: AppIcons.sparkle,
      title: l10n.whatsNewWhatsNewTitle,
      description: l10n.whatsNewWhatsNewDesc,
      // No single screen: this card is the screen itself, so the button hides.
      route: null,
      addedIn: '0.6',
    ),
  ];
  if (target.isEmpty) return all;
  final List<WhatsNewFeature> matching = <WhatsNewFeature>[
    for (final WhatsNewFeature feature in all)
      if (_majorMinor(feature.addedIn) == target) feature,
  ];
  return matching.isEmpty ? all : matching;
}

String _majorMinor(String version) {
  final List<int> parts = versionParts(version);
  if (parts.length < 2) return '${parts.first}';
  return '${parts[0]}.${parts[1]}';
}

/// Whether [feature] belongs to the release that armed the «جديد» badge.
bool isFeatureNew(WhatsNewFeature feature, String currentVersion) =>
    _majorMinor(feature.addedIn) == _majorMinor(currentVersion);
