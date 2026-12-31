import 'dart:async';
import 'dart:convert';

import 'package:anilord/core/l10n/generated/app_localizations.dart';
import 'package:anilord/features/admin/data/admin_providers.dart';
import 'package:anilord/features/admin/domain/admin_models.dart';
import 'package:anilord/features/admin/presentation/banned_screen.dart';
import 'package:anilord/features/auth/domain/app_user.dart';
import 'package:anilord/features/auth/presentation/auth_controller.dart';
import 'package:anilord/features/notifications/data/notification_store.dart';
import 'package:anilord/features/notifications/domain/app_notification.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Sits beside the content in the app stack: a live moderation snapshot
/// covers the navigation with the ban screen at once, and a short-lived timer
/// lifts it when a temporary ban expires while the app stays open. It never
/// wraps the content, so its own failures cannot take the app down.
class SessionAdminGate extends ConsumerStatefulWidget {
  const SessionAdminGate({super.key});

  @override
  ConsumerState<SessionAdminGate> createState() => _SessionAdminGateState();
}

class _SessionAdminGateState extends ConsumerState<SessionAdminGate> {
  Timer? _expiryTimer;

  @override
  void dispose() {
    _expiryTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final AppUser user =
        ref.watch(authControllerProvider).asData?.value ?? const AppUser.guest();
    if (user.isGuest) {
      _expiryTimer?.cancel();
      _expiryTimer = null;
      return const _ReportReplyHost();
    }
    final AsyncValue<ModerationState?> moderation = ref.watch(
      moderationSelfProvider,
    );
    final ModerationState? state = moderation.asData?.value;
    final bool banned = state?.isBannedAt(DateTime.now().toUtc()) ?? false;
    if (banned) {
      // Check again at the end of a temporary ban so access returns without a
      // restart. A permanent ban needs no timer.
      if (!state!.isPermanent) {
        _expiryTimer ??= Timer.periodic(const Duration(seconds: 30), (_) {
          if (mounted) setState(() {});
        });
      } else {
        _expiryTimer?.cancel();
        _expiryTimer = null;
      }
      return Positioned.fill(
        child: SizedBox.expand(child: BannedScreen(moderation: state)),
      );
    }
    _expiryTimer?.cancel();
    _expiryTimer = null;
    return const _ReportReplyHost();
  }
}

/// Turns a new admin reply into an in-app notification once per reply.
class _ReportReplyHost extends ConsumerWidget {
  const _ReportReplyHost();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    ref.listen<AsyncValue<List<UserReport>>>(myReportsProvider, (
      AsyncValue<List<UserReport>>? previous,
      AsyncValue<List<UserReport>> next,
    ) {
      final List<UserReport>? reports = next.asData?.value;
      if (reports == null) return;
      unawaited(_process(reports, l10n));
    });
    return const SizedBox.shrink();
  }

  static Future<void> _process(
    List<UserReport> reports,
    AppLocalizations l10n,
  ) async {
    final NotificationStore? store = NotificationStore.instance;
    if (store == null || reports.isEmpty) return;
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final String uid = reports.first.reporterUid;
      if (uid.isEmpty) return;
      final String key = 'adminReportReplies.$uid';
      Map<String, String> seen = <String, String>{};
      final String? raw = prefs.getString(key);
      if (raw != null) {
        try {
          final Object? decoded = jsonDecode(raw);
          if (decoded is Map) {
            for (final MapEntry<Object?, Object?> entry in decoded.entries) {
              if (entry.value is String) {
                seen[entry.key.toString()] = entry.value! as String;
              }
            }
          }
        } on Object {
          seen = <String, String>{};
        }
      }
      bool changed = false;
      for (final UserReport report in reports) {
        final String signature =
            '${report.adminReply}|${report.repliedAt?.millisecondsSinceEpoch ?? 0}';
        if (seen[report.id] == signature) continue;
        seen[report.id] = signature;
        changed = true;
        if (!report.hasReply) continue;
        final int stamp = report.repliedAt?.millisecondsSinceEpoch ?? 0;
        await store.add(
          AppNotification(
            id: 'report-reply-${report.id}-$stamp',
            kind: AppNotificationKind.reportReply,
            title: l10n.reportReplyNotificationTitle,
            body: l10n.reportReplyNotificationBody,
            route: '/help/reports',
            createdAt:
                report.repliedAt ?? report.updatedAt ?? DateTime.now(),
          ),
        );
      }
      if (changed) {
        await prefs.setString(key, jsonEncode(seen));
      }
    } on Object {
      // A notification failure never affects the report list itself.
    }
  }
}
