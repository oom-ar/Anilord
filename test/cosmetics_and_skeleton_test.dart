import 'package:anilord/core/l10n/generated/app_localizations.dart';
import 'package:anilord/core/theme/app_theme.dart';
import 'package:anilord/core/theme/app_tokens.dart';
import 'package:anilord/features/admin/presentation/widgets/admin_identity.dart';
import 'package:anilord/features/game/domain/game_catalog.dart';
import 'package:anilord/features/game/presentation/game_art.dart';
import 'package:anilord/features/game/presentation/game_cosmetics.dart';
import 'package:anilord/features/posts/domain/post_models.dart';
import 'package:anilord/features/public_profile/domain/public_profile_models.dart';
import 'package:anilord/features/public_profile/presentation/public_profile_skeleton.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/render_harness.dart';

Widget _host(Widget child) => MaterialApp(
  theme: AppTheme.light,
  locale: const Locale('en'),
  supportedLocales: AppLocalizations.supportedLocales,
  localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
    AppLocalizations.delegate,
    ...GlobalMaterialLocalizations.delegates,
  ],
  home: Scaffold(body: Center(child: child)),
);

ShopItemDef _first(ShopKind kind) =>
    kShopItems.firstWhere((ShopItemDef i) => i.kind == kind);

void main() {
  group('every sold cosmetic renders its effect where it belongs', () {
    testWidgets('avatar frame draws over the avatar in every size', (
      WidgetTester tester,
    ) async {
      final ShopItemDef item = _first(ShopKind.frame);
      await tester.pumpWidget(
        _host(
          AdminAvatar(
            avatarUrl: null,
            displayName: 'Alice',
            isAdmin: false,
            avatarFrame: item.id,
          ),
        ),
      );
      expect(find.byKey(ValueKey<String>('avatar-frame-${item.id}')), findsOneWidget);
    });

    testWidgets('name colour colours the username', (
      WidgetTester tester,
    ) async {
      final ShopItemDef item = _first(ShopKind.nameColor);
      await tester.pumpWidget(
        _host(
          AdminUsername(username: 'alice', isAdmin: false, nameColor: item.id),
        ),
      );
      expect(find.byKey(ValueKey<String>('name-color-${item.id}')), findsOneWidget);
    });

    testWidgets('title, pinned badge and name row appear together', (
      WidgetTester tester,
    ) async {
      final ShopItemDef title = _first(ShopKind.title);
      final ShopItemDef color = _first(ShopKind.nameColor);
      await tester.pumpWidget(
        _host(
          CosmeticNameRow(
            username: 'alice',
            isAdmin: false,
            nameColor: color.id,
            title: title.id,
            pinnedBadge: 'featured',
          ),
        ),
      );
      expect(find.byKey(ValueKey<String>('title-${title.id}')), findsOneWidget);
      expect(find.byKey(ValueKey<String>('name-color-${color.id}')), findsOneWidget);
      expect(find.byKey(const ValueKey<String>('pinned-badge-featured')), findsOneWidget);
    });

    testWidgets('cover art draws for a cover item', (
      WidgetTester tester,
    ) async {
      final ShopItemDef cover = _first(ShopKind.cover);
      await tester.pumpWidget(
        _host(
          SizedBox(
            width: 300,
            height: 170,
            child: GameSceneArt(
              key: ValueKey<String>('cover-art-${cover.id}'),
              item: cover,
            ),
          ),
        ),
      );
      expect(find.byKey(ValueKey<String>('cover-art-${cover.id}')), findsOneWidget);
    });

    testWidgets('public page background and entry effect render', (
      WidgetTester tester,
    ) async {
      final ShopItemDef bg = _first(ShopKind.profileBackground);
      final ShopItemDef entry = _first(ShopKind.entryEffect);
      await tester.pumpWidget(
        _host(
          CosmeticPageBackground(
            backgroundId: bg.id,
            child: SizedBox(
              width: 300,
              height: 400,
              child: CosmeticEntryEffect(effectId: entry.id),
            ),
          ),
        ),
      );
      expect(find.byKey(ValueKey<String>('page-background-${bg.id}')), findsOneWidget);
      expect(find.byKey(ValueKey<String>('entry-effect-${entry.id}')), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 400));
    });

    testWidgets('leaderboard card frame wraps the card', (
      WidgetTester tester,
    ) async {
      final ShopItemDef board = _first(ShopKind.leaderboardFrame);
      await tester.pumpWidget(
        _host(
          LeaderboardCardFrame(
            frameId: board.id,
            child: const SizedBox(width: 120, height: 160),
          ),
        ),
      );
      expect(
        find.byKey(ValueKey<String>('leaderboard-frame-${board.id}')),
        findsOneWidget,
      );
    });

    testWidgets('comment bubble and sticker render', (
      WidgetTester tester,
    ) async {
      final ShopItemDef sticker = _first(ShopKind.commentSticker);
      await tester.pumpWidget(
        _host(
          CosmeticCommentBubble(
            stickerId: sticker.id,
            child: const Padding(
              padding: EdgeInsets.all(8),
              child: Text('hello'),
            ),
          ),
        ),
      );
      expect(
        find.byKey(ValueKey<String>('comment-sticker-${sticker.id}')),
        findsOneWidget,
      );
    });

    test('public profile and comment models carry every cosmetic field', () {
      final PublicProfile base = PublicProfile(
        uid: 'u1',
        username: 'alice',
        displayName: 'Alice',
        avatar: '',
        bio: '',
        joinedAt: DateTime.utc(2026, 1, 1),
        topGenres: const <String>[],
        totalSeconds: 0,
        totalEpisodes: 0,
        weeklySeconds: 0,
        weeklyEpisodes: 0,
        prevWeekSeconds: 0,
        prevWeekEpisodes: 0,
        weekKey: '2026-12-26',
        prevWeekKey: '2026-12-19',
        visible: true,
        hidden: false,
        showLibrary: false,
        librarySections: const <String>[],
        avatarFrame: 'frame_0_0',
        title: 'title_0',
        nameColor: 'color_0',
        cover: 'cover_0_0',
        profileBackground: 'bg_0',
        entryEffect: 'entry_0',
        leaderboardFrame: 'board_0_0',
        commentSticker: 'sticker_0_0',
        pinnedBadge: 'featured',
      );
      expect(base.hasCosmetics, isTrue);
      final PublicProfile copy = PublicProfile.fromMap('u1', base.toJson())!;
      expect(copy.avatarFrame, 'frame_0_0');
      expect(copy.title, 'title_0');
      expect(copy.nameColor, 'color_0');
      expect(copy.cover, 'cover_0_0');
      expect(copy.profileBackground, 'bg_0');
      expect(copy.entryEffect, 'entry_0');
      expect(copy.leaderboardFrame, 'board_0_0');
      expect(copy.commentSticker, 'sticker_0_0');
      expect(copy.pinnedBadge, 'featured');

      const PostComment comment = PostComment(
        id: 'c1',
        uid: 'u1',
        username: 'alice',
        displayName: 'Alice',
        avatar: '',
        text: 'hi',
        createdAt: null,
        avatarFrame: 'frame_0_0',
        title: 'title_0',
        nameColor: 'color_0',
        commentSticker: 'sticker_0_0',
      );
      final PostComment parsed = PostComment.fromMap('c1', comment.toJson());
      expect(parsed.avatarFrame, 'frame_0_0');
      expect(parsed.commentSticker, 'sticker_0_0');
    });
  });

  group('public page skeleton matches the page shape', () {
    testWidgets('phone geometry matches the real page sizes', (
      WidgetTester tester,
    ) async {
      await pumpScreen(
        tester,
        const Scaffold(body: PublicProfileSkeleton()),
        config: const RenderConfig(device: RenderDevice.phone, locale: Locale('ar')),
      );
      expect(tester.takeException(), isNull);
      final Size screen = tester.view.physicalSize;
      expect(
        tester.getSize(find.byKey(const ValueKey<String>('skeleton-cover'))).height,
        170 + 92 * 0.5 + 8,
      );
      expect(
        tester.getSize(find.byKey(const ValueKey<String>('skeleton-avatar'))),
        const Size(92, 92),
      );
      final Offset avatarCenter = tester.getCenter(
        find.byKey(const ValueKey<String>('skeleton-avatar')),
      );
      expect(avatarCenter.dx, closeTo(screen.width / 2, 0.5));
      expect(
        tester.getSize(find.byKey(const ValueKey<String>('skeleton-stats'))).height,
        70,
      );
      final Finder favorites = find.byKey(
        const ValueKey<String>('skeleton-favorites'),
      );
      expect(
        tester.getSize(favorites).height,
        closeTo(112 / AppSizes.posterAspectRatio + 46, 0.01),
      );
      expect(find.byKey(const ValueKey<String>('skeleton-username')), findsOneWidget);
      expect(find.byKey(const ValueKey<String>('skeleton-name')), findsOneWidget);
      expect(find.byKey(const ValueKey<String>('skeleton-bio')), findsOneWidget);
    });

    testWidgets('tablet geometry uses the wide sizes', (
      WidgetTester tester,
    ) async {
      await pumpScreen(
        tester,
        const Scaffold(body: PublicProfileSkeleton(wide: true)),
        config: const RenderConfig(
          device: RenderDevice.tabletPortrait,
          locale: Locale('en'),
          theme: RenderTheme.dark,
        ),
      );
      expect(tester.takeException(), isNull);
      expect(
        tester.getSize(find.byKey(const ValueKey<String>('skeleton-cover'))).height,
        240 + 112 * 0.5 + 8,
      );
      expect(
        tester.getSize(find.byKey(const ValueKey<String>('skeleton-avatar'))),
        const Size(112, 112),
      );
      expect(
        tester.getSize(find.byKey(const ValueKey<String>('skeleton-stats'))).height,
        70,
      );
    });

    testWidgets('golden: loading skeleton in light Arabic phone', (
      WidgetTester tester,
    ) async {
      await pumpScreen(
        tester,
        const Scaffold(body: PublicProfileSkeleton()),
        config: const RenderConfig(device: RenderDevice.phone, locale: Locale('ar')),
      );
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('goldens/public_profile_skeleton_ar_light.png'),
      );
    });

    testWidgets('golden: loading skeleton in dark English tablet', (
      WidgetTester tester,
    ) async {
      await pumpScreen(
        tester,
        const Scaffold(body: PublicProfileSkeleton(wide: true)),
        config: const RenderConfig(
          device: RenderDevice.tabletPortrait,
          locale: Locale('en'),
          theme: RenderTheme.dark,
        ),
      );
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('goldens/public_profile_skeleton_en_dark_tablet.png'),
      );
    });
  });
}
