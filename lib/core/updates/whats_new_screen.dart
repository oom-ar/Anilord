import 'dart:math' as math;

import 'package:anilord/core/format/app_numbers.dart';
import 'package:anilord/core/l10n/generated/app_localizations.dart';
import 'package:anilord/core/theme/app_icons.dart';
import 'package:anilord/core/theme/app_tokens.dart';
import 'package:anilord/core/updates/update_center.dart';
import 'package:anilord/core/updates/update_logic.dart';
import 'package:anilord/core/updates/whats_new_content.dart';
import 'package:anilord/core/widgets/app_sheet.dart';
import 'package:anilord/features/settings/data/app_update_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// «ما الجديد»: swipeable feature cards, a page indicator, and the release
/// history. Shown once after an update and always reachable from settings.
class WhatsNewScreen extends ConsumerStatefulWidget {
  const WhatsNewScreen({this.celebrate = false, super.key});

  /// Shows the short theme-coloured confetti once after an update.
  final bool celebrate;

  @override
  ConsumerState<WhatsNewScreen> createState() => _WhatsNewScreenState();
}

class _WhatsNewScreenState extends ConsumerState<WhatsNewScreen> {
  final PageController _controller = PageController();
  int _page = 0;

  @override
  void initState() {
    super.initState();
    UpdateCenter.instance.markWhatsNewShown();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _tryFeature(WhatsNewFeature feature) {
    final String? route = feature.route;
    if (route == null) return;
    final GoRouter router = GoRouter.of(context);
    Navigator.of(context).maybePop();
    router.go(route);
  }

  Future<void> _openReleaseLog(AppLocalizations l10n) async {
    final UpdateCenterState center = UpdateCenter.instance.state.value;
    final List<AppRelease> cached = center.releases;
    await AppSheets.show<void>(
      context,
      title: l10n.whatsNewReleaseLog,
      body: _ReleaseLogSheet(
        releases: cached,
        currentVersion: center.currentVersion,
        features: whatsNewFeatures(l10n, version: center.currentVersion),
        title: '',
        installedLabel: l10n.whatsNewInstalled,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;

    return ValueListenableBuilder<UpdateCenterState>(
      valueListenable: UpdateCenter.instance.state,
      builder: (BuildContext context, UpdateCenterState center, _) {
        final List<WhatsNewFeature> features = whatsNewFeatures(
          l10n,
          version: center.currentVersion,
        );
        return Scaffold(
          body: Stack(
            children: <Widget>[
              SafeArea(
                child: Column(
                  children: <Widget>[
                    Padding(
                      padding: const EdgeInsetsDirectional.fromSTEB(
                        AppSpacing.md,
                        AppSpacing.sm,
                        AppSpacing.md,
                        0,
                      ),
                      child: Row(
                        children: <Widget>[
                          IconButton(
                            onPressed: () => Navigator.of(context).maybePop(),
                            icon: const Icon(AppIcons.arrowLeft),
                            tooltip: l10n.cancel,
                          ),
                          const SizedBox(width: AppSpacing.xs),
                          Expanded(
                            child: Text(
                              l10n.whatsNewTitle,
                              style: theme.textTheme.titleLarge?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          if (center.currentVersion.isNotEmpty)
                            Text(
                              displayVersion(center.currentVersion),
                              textDirection: TextDirection.ltr,
                              style: theme.textTheme.labelMedium?.copyWith(
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Expanded(
                      child: PageView.builder(
                        controller: _controller,
                        itemCount: features.length,
                        onPageChanged: (int page) =>
                            setState(() => _page = page),
                        itemBuilder: (BuildContext context, int index) {
                          final WhatsNewFeature feature = features[index];
                          final bool isNew =
                              center.badgeVisible &&
                              isFeatureNew(feature, center.currentVersion);
                          return _FeatureCard(
                            feature: feature,
                            isNew: isNew,
                            newLabel: l10n.newBadge,
                            tryLabel: l10n.whatsNewTryNow,
                            onTry: feature.route == null
                                ? null
                                : () => _tryFeature(feature),
                          );
                        },
                      ),
                    ),
                    _PageIndicator(count: features.length, current: _page),
                    const SizedBox(height: AppSpacing.md),
                    Padding(
                      padding: const EdgeInsetsDirectional.fromSTEB(
                        AppSpacing.lg,
                        0,
                        AppSpacing.lg,
                        AppSpacing.md,
                      ),
                      child: Row(
                        children: <Widget>[
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () => _openReleaseLog(l10n),
                              icon: const Icon(AppIcons.clockCounterClockwise),
                              label: Text(l10n.whatsNewReleaseLog),
                            ),
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          Expanded(
                            child: FilledButton(
                              onPressed: () =>
                                  Navigator.of(context).maybePop(),
                              child: Text(l10n.whatsNewDismiss),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              if (widget.celebrate)
                const Positioned.fill(
                  child: IgnorePointer(child: _ConfettiBurst()),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _FeatureCard extends StatelessWidget {
  const _FeatureCard({
    required this.feature,
    required this.isNew,
    required this.newLabel,
    required this.tryLabel,
    required this.onTry,
  });

  final WhatsNewFeature feature;
  final bool isNew;
  final String newLabel;
  final String tryLabel;
  final VoidCallback? onTry;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(
        AppSpacing.lg,
        AppSpacing.md,
        AppSpacing.lg,
        AppSpacing.md,
      ),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: scheme.surfaceContainerLow,
          borderRadius: AppRadii.largeShape,
          border: Border.all(
            color: scheme.outlineVariant.withValues(alpha: 0.2),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: LayoutBuilder(
            builder: (BuildContext context, BoxConstraints constraints) {
              return SingleChildScrollView(
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: constraints.maxHeight),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      Center(
                        child: Container(
                          width: 88,
                          height: 88,
                          decoration: BoxDecoration(
                            color: scheme.primary.withValues(alpha: 0.12),
                            shape: BoxShape.circle,
                          ),
                          alignment: Alignment.center,
                          child: Icon(
                            feature.icon,
                            size: 40,
                            color: scheme.primary,
                          ),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: <Widget>[
                          Flexible(
                            child: Text(
                              feature.title,
                              textAlign: TextAlign.center,
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          if (isNew) ...<Widget>[
                            const SizedBox(width: AppSpacing.xs),
                            _NewChip(label: newLabel),
                          ],
                        ],
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      Text(
                        feature.description,
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: scheme.onSurfaceVariant,
                          height: 1.6,
                        ),
                      ),
                      if (onTry != null) ...<Widget>[
                        const SizedBox(height: AppSpacing.xl),
                        Center(
                          child: FilledButton.tonalIcon(
                            onPressed: onTry,
                            icon: const Icon(AppIcons.arrowRight),
                            label: Text(tryLabel),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

/// The small «جديد» chip shown next to a feature added in the new release.
class NewBadgeChip extends StatelessWidget {
  const NewBadgeChip({required this.label, super.key});

  final String label;

  @override
  Widget build(BuildContext context) => _NewChip(label: label);
}

class _NewChip extends StatelessWidget {
  const _NewChip({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.xs,
        vertical: 2,
      ),
      decoration: BoxDecoration(
        color: scheme.primary.withValues(alpha: 0.14),
        borderRadius: AppRadii.pillShape,
      ),
      child: Text(
        label,
        style: theme.textTheme.labelSmall?.copyWith(
          color: scheme.primary,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _PageIndicator extends StatelessWidget {
  const _PageIndicator({required this.count, required this.current});

  final int count;
  final int current;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: <Widget>[
        for (int index = 0; index < count; index++)
          AnimatedContainer(
            duration: AppDurations.fast,
            curve: AppCurves.standard,
            margin: const EdgeInsets.symmetric(horizontal: 3),
            width: index == current ? 20 : 7,
            height: 7,
            decoration: BoxDecoration(
              color: index == current
                  ? scheme.primary
                  : scheme.outlineVariant.withValues(alpha: 0.6),
              borderRadius: AppRadii.pillShape,
            ),
          ),
      ],
    );
  }
}

/// The release history, available offline from the cached list.
class _ReleaseLogSheet extends StatelessWidget {
  const _ReleaseLogSheet({
    required this.releases,
    required this.currentVersion,
    required this.features,
    required this.title,
    required this.installedLabel,
  });

  final List<AppRelease> releases;
  final String currentVersion;
  final List<WhatsNewFeature> features;
  final String title;
  final String installedLabel;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final AppNumbers numbers = appNumbersOf(context);
    final List<AppRelease> rows = releases.isEmpty
        ? <AppRelease>[
            AppRelease(
              version: currentVersion,
              notes: <String>[
                '${AppLocalizations.of(context).updateNotesNew}:',
                for (final WhatsNewFeature feature in features)
                  '- ${feature.title}',
              ].join('\n'),
              assets: const <AppAsset>[],
              publishedAt: DateTime.now(),
            ),
          ]
        : releases;

    return SafeArea(
      top: false,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.75,
        ),
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(
            AppSpacing.lg,
            0,
            AppSpacing.lg,
            AppSpacing.lg,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              if (title.isNotEmpty) ...<Widget>[
                Text(
                  title,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
              ],
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: rows.length,
                  separatorBuilder: (_, _) =>
                      const SizedBox(height: AppSpacing.sm),
                  itemBuilder: (BuildContext context, int index) {
                    final AppRelease release = rows[index];
                    final bool installed =
                        compareAppVersions(
                          release.version,
                          currentVersion,
                        ) ==
                        0;
                    final ReleaseNotes notes = parseReleaseNotes(release.notes);
                    final DateTime? date = release.publishedAt;
                    return Container(
                      padding: const EdgeInsets.all(AppSpacing.md),
                      decoration: BoxDecoration(
                        color: installed
                            ? scheme.primary.withValues(alpha: 0.08)
                            : scheme.surfaceContainerHigh,
                        borderRadius: AppRadii.mediumShape,
                        border: Border.all(
                          color: installed
                              ? scheme.primary.withValues(alpha: 0.4)
                              : scheme.outlineVariant.withValues(alpha: 0.16),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Row(
                            children: <Widget>[
                              Text(
                                displayVersion(release.version),
                                textDirection: TextDirection.ltr,
                                style: theme.textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              if (installed) ...<Widget>[
                                const SizedBox(width: AppSpacing.xs),
                                _NewChip(label: installedLabel),
                              ],
                              const Spacer(),
                              if (date != null)
                                Text(
                                  numbers.date(date),
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    color: scheme.onSurfaceVariant,
                                  ),
                                ),
                            ],
                          ),
                          if (notes.newItems.isNotEmpty) ...<Widget>[
                            const SizedBox(height: AppSpacing.xs),
                            Text(
                              AppLocalizations.of(context).updateNotesNew,
                              style: theme.textTheme.labelMedium?.copyWith(
                                color: scheme.primary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            for (final String line in notes.newItems)
                              _BulletLine(text: line),
                          ],
                          if (notes.fixItems.isNotEmpty) ...<Widget>[
                            const SizedBox(height: AppSpacing.xs),
                            Text(
                              AppLocalizations.of(context).updateNotesFixes,
                              style: theme.textTheme.labelMedium?.copyWith(
                                color: scheme.tertiary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            for (final String line in notes.fixItems)
                              _BulletLine(text: line),
                          ],
                        ],
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BulletLine extends StatelessWidget {
  const _BulletLine({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsetsDirectional.only(top: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Container(
              width: 4,
              height: 4,
              decoration: BoxDecoration(
                color: theme.colorScheme.onSurfaceVariant,
                shape: BoxShape.circle,
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.xs),
          Expanded(
            child: Text(
              text,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
                height: 1.5,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A short celebration of falling theme-coloured paper pieces.
class _ConfettiBurst extends StatefulWidget {
  const _ConfettiBurst();

  @override
  State<_ConfettiBurst> createState() => _ConfettiBurstState();
}

class _ConfettiBurstState extends State<_ConfettiBurst>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1800),
  );

  @override
  void initState() {
    super.initState();
    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final bool reduceMotion =
        MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (reduceMotion) return const SizedBox.shrink();
    return AnimatedBuilder(
      animation: _controller,
      builder: (BuildContext context, _) => CustomPaint(
        painter: _ConfettiPainter(
          progress: _controller.value,
          colors: <Color>[
            scheme.primary,
            scheme.secondary,
            scheme.tertiary,
            scheme.primaryContainer,
          ],
        ),
      ),
    );
  }
}

class _ConfettiPainter extends CustomPainter {
  _ConfettiPainter({required this.progress, required this.colors});

  final double progress;
  final List<Color> colors;

  static const int _pieces = 44;

  @override
  void paint(Canvas canvas, Size size) {
    if (progress <= 0 || progress >= 1) return;
    final math.Random random = math.Random(7);
    final double fade = progress < 0.75
        ? 1
        : ((1 - progress) / 0.25).clamp(0.0, 1.0);
    for (int index = 0; index < _pieces; index++) {
      final double startX = random.nextDouble() * size.width;
      final double drift = (random.nextDouble() - 0.5) * 90;
      final double delay = random.nextDouble() * 0.25;
      final double t = ((progress - delay) / (1 - delay)).clamp(0.0, 1.0);
      if (t <= 0) continue;
      final double y =
          -20 + t * (size.height * 0.65 + 40) + random.nextDouble() * 30;
      final double x = startX + drift * t;
      final double rotation = t * (2 + random.nextDouble() * 5);
      final double pieceWidth = 5 + random.nextDouble() * 5;
      final double pieceHeight = 9 + random.nextDouble() * 7;
      final Color color = colors[random.nextInt(colors.length)].withValues(
        alpha: 0.85 * fade,
      );
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(rotation);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset.zero,
            width: pieceWidth,
            height: pieceHeight,
          ),
          const Radius.circular(1.5),
        ),
        Paint()..color = color,
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _ConfettiPainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.colors != colors;
}
