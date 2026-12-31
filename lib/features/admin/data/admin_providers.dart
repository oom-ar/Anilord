import 'package:anilord/core/session/session_providers.dart';
import 'package:anilord/features/admin/data/admin_service.dart';
import 'package:anilord/features/admin/domain/admin_models.dart';
import 'package:anilord/features/auth/domain/app_user.dart';
import 'package:anilord/features/auth/presentation/auth_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final adminServiceProvider = Provider<AdminService>((ref) {
  ref.watch(sessionScopeProvider);
  return AdminService();
});

AppUser? _account(Ref ref) {
  final AppUser? user = ref.watch(authControllerProvider).asData?.value;
  if (user == null || user.isGuest) return null;
  return user;
}

/// True while the signed-in account has an admins/{uid} document. It is a
/// live snapshot: granting or revoking access applies without a restart.
final isAdminProvider = StreamProvider<bool>((ref) {
  final AppUser? user = _account(ref);
  if (user == null) return Stream<bool>.value(false);
  return ref.watch(adminServiceProvider).watchIsAdmin(user.id);
});

/// The signed-in account's moderation document, live.
final moderationSelfProvider = StreamProvider<ModerationState?>((ref) {
  final AppUser? user = _account(ref);
  if (user == null) return Stream<ModerationState?>.value(null);
  return ref.watch(adminServiceProvider).watchModeration(user.id);
});

/// Every admin account in the admins collection, with its public identity.
final adminAccountsProvider = StreamProvider<List<AdminAccount>>((ref) {
  final AppUser? user = _account(ref);
  if (user == null) return Stream<List<AdminAccount>>.value(const []);
  return ref.watch(adminServiceProvider).watchAdmins();
});

/// Admin uid set, used to keep the leaderboard flags live.
final adminUidSetProvider = StreamProvider<Set<String>>((ref) {
  final AppUser? user = _account(ref);
  if (user == null) return Stream<Set<String>>.value(const <String>{});
  return ref.watch(adminServiceProvider).watchAdminUids();
});

/// The reports sent by the signed-in account, newest first.
final myReportsProvider = StreamProvider<List<UserReport>>((ref) {
  final AppUser? user = _account(ref);
  if (user == null) return Stream<List<UserReport>>.value(const []);
  return ref.watch(adminServiceProvider).watchMyReports(user.id);
});

/// Reports sent to the current admin, filtered by status.
final adminReportsProvider =
    StreamProvider.family<List<UserReport>, UserReportStatus>((ref, status) {
      final AppUser? user = _account(ref);
      if (user == null || ref.watch(isAdminProvider).value != true) {
        return Stream<List<UserReport>>.value(const []);
      }
      return ref
          .watch(adminServiceProvider)
          .watchAdminReports(user.id, status);
    });

final adminOverviewProvider = FutureProvider.autoDispose<AdminOverview>((
  ref,
) async {
  final AppUser? user = _account(ref);
  if (user == null || ref.watch(isAdminProvider).value != true) {
    return const AdminOverview(users: 0, newUsersThisWeek: 0, openReports: 0);
  }
  return ref.watch(adminServiceProvider).loadOverview(user.id);
});

/// The admin's minimum allowed version, read once and refreshed after a write.
final adminMinimumVersionProvider = FutureProvider.autoDispose<String>((
  ref,
) async {
  final AppUser? user = _account(ref);
  if (user == null || ref.watch(isAdminProvider).value != true) return '';
  return ref.watch(adminServiceProvider).loadMinimumVersion();
});

final adminAuditProvider = StreamProvider<List<AdminActionEntry>>((ref) {
  final AppUser? user = _account(ref);
  if (user == null || ref.watch(isAdminProvider).value != true) {
    return Stream<List<AdminActionEntry>>.value(const []);
  }
  return ref.watch(adminServiceProvider).watchAuditLog();
});
