import 'package:anilord/core/theme/app_tokens.dart';
import 'package:material_ui/material_ui.dart';
import 'package:skeletonizer/skeletonizer.dart';

/// The loading shape of the public page. Every block uses the same sizes and
/// paddings as the real page (cover, centred avatar, username, name, bio,
/// stats box and favourites row), so nothing shifts when the data arrives.
class PublicProfileSkeleton extends StatelessWidget {
  const PublicProfileSkeleton({this.wide = false, super.key});

  final bool wide;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final double coverHeight = wide ? 240 : 170;
    final double avatarSize = wide ? 112 : 92;
    final double cardWidth = wide ? 136 : 112;
    final double rowHeight = cardWidth / AppSizes.posterAspectRatio + 46;
    final Color bone = scheme.surfaceContainerHighest;
    final Widget block = ColoredBox(color: bone);

    return Align(
      alignment: AlignmentDirectional.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: AppSizes.maxContentWidth),
        child: Skeletonizer(
          key: const ValueKey<String>('public-profile-skeleton'),
          enabled: true,
          child: ListView(
            physics: const NeverScrollableScrollPhysics(),
            padding: const EdgeInsetsDirectional.fromSTEB(
              AppSpacing.md,
              AppSpacing.xs,
              AppSpacing.md,
              AppSpacing.xxl,
            ),
            children: <Widget>[
              SizedBox(
                key: const ValueKey<String>('skeleton-cover'),
                height: coverHeight + avatarSize * 0.5 + 8,
                child: Stack(
                  clipBehavior: Clip.none,
                  alignment: Alignment.bottomCenter,
                  children: <Widget>[
                    Positioned.fill(
                      bottom: avatarSize * 0.5 + 8,
                      child: ClipRRect(
                        borderRadius: AppRadii.extraLargeShape,
                        child: block,
                      ),
                    ),
                    Positioned(
                      bottom: 0,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: scheme.surface,
                          shape: BoxShape.circle,
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(4),
                          child: SizedBox(
                            key: const ValueKey<String>('skeleton-avatar'),
                            width: avatarSize,
                            height: avatarSize,
                            child: ClipOval(child: block),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              Center(
                child: SizedBox(
                  key: const ValueKey<String>('skeleton-username'),
                  width: 110,
                  height: 16,
                  child: block,
                ),
              ),
              const SizedBox(height: 2),
              Center(
                child: SizedBox(
                  key: const ValueKey<String>('skeleton-name'),
                  width: 170,
                  height: 28,
                  child: block,
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              Center(
                child: SizedBox(
                  key: const ValueKey<String>('skeleton-bio'),
                  width: 220,
                  height: 16,
                  child: block,
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              Container(
                key: const ValueKey<String>('skeleton-stats'),
                height: 70,
                decoration: BoxDecoration(
                  color: scheme.surfaceContainerHighest,
                  borderRadius: AppRadii.largeShape,
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: SizedBox(width: 120, height: 20, child: block),
              ),
              const SizedBox(height: AppSpacing.sm),
              SizedBox(
                key: const ValueKey<String>('skeleton-favorites'),
                height: rowHeight,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: 4,
                  separatorBuilder: (_, _) => const SizedBox(width: AppSpacing.sm),
                  itemBuilder: (BuildContext context, int index) => SizedBox(
                    width: cardWidth,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        AspectRatio(
                          aspectRatio: AppSizes.posterAspectRatio,
                          child: ClipRRect(
                            borderRadius: AppRadii.mediumShape,
                            child: block,
                          ),
                        ),
                        const SizedBox(height: 6),
                        SizedBox(width: cardWidth * 0.8, height: 12, child: block),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
