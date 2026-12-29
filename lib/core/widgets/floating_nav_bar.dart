import 'dart:ui';

import 'package:anilord/core/l10n/generated/app_localizations.dart';
import 'package:anilord/core/theme/app_colors.dart';
import 'package:anilord/core/theme/app_icons.dart';
import 'package:anilord/core/theme/app_tokens.dart';
import 'package:anilord/core/updates/update_center.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// The Minimal Dock: a small, light, floating capsule with no active-tab
/// background. The active icon turns brand red and grows slightly; labels
/// live in tooltips and semantics so the dock stays quiet.
class FloatingNavBar extends StatelessWidget {
  const FloatingNavBar({
    required this.navigationShell,
    this.onSelected,
    super.key,
  });

  final StatefulNavigationShell navigationShell;

  /// Overrides the default branch switch, e.g. to scroll the active tab to the
  /// top when it is tapped again.
  final ValueChanged<int>? onSelected;

  /// Vertical space the bar occupies, including its margins and the device safe
  /// area, so screen content can stay clear of it.
  static double reservedHeight(BuildContext context) =>
      AppNavBar.height +
      AppSpacing.sm * 2 +
      MediaQuery.viewPaddingOf(context).bottom;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final AppLocalizations l10n = AppLocalizations.of(context);
    final bool isDark = theme.brightness == Brightness.dark;

    return Padding(
      padding: EdgeInsetsDirectional.only(
        start: AppSpacing.md,
        end: AppSpacing.md,
        bottom: MediaQuery.viewPaddingOf(context).bottom + AppSpacing.sm,
      ),
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: AppRadii.pillShape,
          boxShadow: AppShadows.floating(theme.brightness),
        ),
        child: ClipRRect(
          borderRadius: AppRadii.pillShape,
          child: BackdropFilter(
            filter: ImageFilter.blur(
              sigmaX: AppNavBar.blur,
              sigmaY: AppNavBar.blur,
            ),
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: scheme.surface.withValues(
                  alpha: isDark
                      ? AppNavBar.surfaceAlphaDark
                      : AppNavBar.surfaceAlphaLight,
                ),
                borderRadius: AppRadii.pillShape,
                border: Border.all(
                  color: scheme.outlineVariant.withValues(
                    alpha: isDark
                        ? AppNavBar.borderAlpha
                        : AppNavBar.borderAlpha * 0.75,
                  ),
                  width: AppNavBar.borderWidth,
                ),
              ),
              child: ValueListenableBuilder<UpdateCenterState>(
                valueListenable: UpdateCenter.instance.state,
                builder:
                    (
                      BuildContext context,
                      UpdateCenterState center,
                      Widget? child,
                    ) => NavBarContent(
                      labels: <String>[
                        l10n.latestTab,
                        l10n.exploreTab,
                        l10n.libraryTab,
                        l10n.settingsTab,
                      ],
                      selectedIndex: navigationShell.currentIndex,
                      showSettingsDot:
                          center.dotVisible &&
                          navigationShell.currentIndex != 3,
                      onSelected:
                          onSelected ??
                          (int index) => navigationShell.goBranch(
                            index,
                            initialLocation:
                                index == navigationShell.currentIndex,
                          ),
                    ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The destinations, in the order the shell branches are declared.
const List<({IconData icon, IconData activeIcon})> _destinations =
    <({IconData icon, IconData activeIcon})>[
      (icon: AppIcons.latest, activeIcon: AppIcons.latestFill),
      (icon: AppIcons.explore, activeIcon: AppIcons.exploreFill),
      (icon: AppIcons.library, activeIcon: AppIcons.booksFill),
      (icon: AppIcons.settings, activeIcon: AppIcons.gearSixFill),
    ];

/// The dock content: four equal touch targets. Selection is shown by the
/// filled icon, the brand red and a 1.08 scale over 220ms, with no sliding
/// background pill and no overshoot.
class NavBarContent extends StatelessWidget {
  const NavBarContent({
    required this.labels,
    required this.selectedIndex,
    required this.onSelected,
    this.showSettingsDot = false,
    super.key,
  });

  final List<String> labels;
  final int selectedIndex;
  final ValueChanged<int> onSelected;

  /// The green dot on the settings tab while a newer release is known.
  final bool showSettingsDot;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final Color inactive = scheme.onSurfaceVariant.withValues(
      alpha: AppNavBar.inactiveIconAlpha,
    );
    final int count = labels.length.clamp(1, _destinations.length);

    return SizedBox(
      height: AppNavBar.height,
      child: Row(
        children: <Widget>[
          for (int index = 0; index < count; index++)
            Expanded(
              child: _NavTab(
                icon: _destinations[index].icon,
                activeIcon: _destinations[index].activeIcon,
                label: labels[index],
                selected: index == selectedIndex,
                showDot: showSettingsDot && index == 3,
                dotColor: AppColors.updateDot,
                dotRing: scheme.surface,
                activeColor: scheme.primary,
                inactiveColor: inactive,
                onTap: () {
                  if (index != selectedIndex) HapticFeedback.selectionClick();
                  onSelected(index);
                },
              ),
            ),
        ],
      ),
    );
  }
}

class _NavTab extends StatelessWidget {
  const _NavTab({
    required this.icon,
    required this.activeIcon,
    required this.label,
    required this.selected,
    required this.activeColor,
    required this.inactiveColor,
    required this.onTap,
    this.showDot = false,
    this.dotColor,
    this.dotRing,
  });

  final IconData icon;
  final IconData activeIcon;
  final String label;
  final bool selected;
  final bool showDot;
  final Color? dotColor;
  final Color? dotRing;
  final Color activeColor;
  final Color inactiveColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final bool reduceMotion =
        MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final Duration duration = reduceMotion
        ? Duration.zero
        : AppDurations.standard;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: Tooltip(
        message: label,
        excludeFromSemantics: true,
        child: InkResponse(
          onTap: onTap,
          radius: AppSizes.touchTarget,
          containedInkWell: false,
          highlightShape: BoxShape.circle,
          child: Center(
            child: AnimatedScale(
              scale: selected ? 1.08 : 1,
              duration: duration,
              curve: AppCurves.standard,
              child: AnimatedSwitcher(
                duration: duration,
                switchInCurve: AppCurves.standard,
                switchOutCurve: AppCurves.standard,
                transitionBuilder:
                    (Widget child, Animation<double> animation) =>
                        FadeTransition(
                          opacity: animation,
                          child: ScaleTransition(
                            scale: Tween<double>(
                              begin: 0.88,
                              end: 1,
                            ).animate(animation),
                            child: child,
                          ),
                        ),
                child: Stack(
                  clipBehavior: Clip.none,
                  children: <Widget>[
                    Icon(
                      selected ? activeIcon : icon,
                      key: ValueKey<bool>(selected),
                      size: AppNavBar.iconSize,
                      color: selected ? activeColor : inactiveColor,
                    ),
                    if (showDot)
                      PositionedDirectional(
                        top: -1,
                        end: -2,
                        child: Container(
                          key: const ValueKey<String>('settings-update-dot'),
                          width: 9,
                          height: 9,
                          decoration: BoxDecoration(
                            color: dotColor ?? activeColor,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: dotRing ?? activeColor,
                              width: 1.5,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
