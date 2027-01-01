import 'dart:async';

import 'package:anilord/core/session/session_providers.dart';
import 'package:anilord/core/startup/backend.dart';
import 'package:anilord/core/startup/startup_providers.dart';
import 'package:anilord/features/admin/data/admin_service.dart';
import 'package:anilord/features/admin/domain/admin_models.dart';
import 'package:anilord/features/auth/domain/app_user.dart';
import 'package:anilord/features/auth/presentation/auth_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final adminServiceProvider = Provider<AdminService>((ref) {
  ref.watch(sessionScopeProvider);
  backendReadyOf(ref);
  return AdminService(firestore: Backend.firestoreOrNull);
});

AppUser? _account(Ref ref) {
  // Without Firebase no admin stream is opened; the readiness watch rebuilds
  // every provider as soon as the backend starts.
  if (!backendReadyOf(ref)) return null;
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

/// Reports can take long on a weak network. A timeout turns that into a clear
/// error with a retry button instead of a spinner that never ends.
const Duration kReportsStreamTimeout = Duration(seconds: 15);

/// Applies [duration] to the first answer of [source] only. A live Firestore
/// stream can stay quiet for minutes after its data arrived; timing out the
/// whole stream then showed a false failure over valid data.
Stream<T> timeoutFirstEvent<T>(Stream<T> source, Duration duration) {
  late StreamController<T> controller;
  StreamSubscription<T>? subscription;
  Timer? timer;
  bool answered = false;

  void cancelTimer() {
    timer?.cancel();
    timer = null;
  }

  controller = StreamController<T>(
    onListen: () {
      timer = Timer(duration, () {
        if (answered || controller.isClosed) return;
        answered = true;
        controller.addError(
          TimeoutException('No first response within $duration'),
        );
        unawaited(subscription?.cancel());
        unawaited(controller.close());
      });
      subscription = source.listen(
        (T event) {
          answered = true;
          cancelTimer();
          if (!controller.isClosed) controller.add(event);
        },
        onError: (Object error, StackTrace stack) {
          answered = true;
          cancelTimer();
          if (!controller.isClosed) controller.addError(error, stack);
        },
        onDone: () {
          cancelTimer();
          if (!controller.isClosed) unawaited(controller.close());
        },
      );
    },
    onCancel: () {
      cancelTimer();
      return subscription?.cancel();
    },
  );
  return controller.stream;
}

/// Riverpod 3 retries failed providers by itself and shows loading again,
/// which hides the real error behind an endless spinner. Reports must show
/// the error with a retry action, so automatic retry is disabled here.
Duration? _noRetry(int retryCount, Object error) => null;

/// The reports sent by the signed-in account, newest first.
final myReportsProvider = StreamProvider<List<UserReport>>(
  (ref) {
    final AppUser? user = _account(ref);
    if (user == null) return Stream<List<UserReport>>.value(const []);
    return timeoutFirstEvent(
      ref.watch(adminServiceProvider).watchMyReports(user.id),
      kReportsStreamTimeout,
    );
  },
  retry: _noRetry,
);

/// Reports sent to the current admin, filtered by status.
final adminReportsProvider =
    StreamProvider.family<List<UserReport>, UserReportStatus>(
      (ref, status) {
        final AppUser? user = _account(ref);
        if (user == null || ref.watch(isAdminProvider).value != true) {
          return Stream<List<UserReport>>.value(const []);
        }
        return timeoutFirstEvent(
          ref.watch(adminServiceProvider).watchAdminReports(user.id, status),
          kReportsStreamTimeout,
        );
      },
      retry: _noRetry,
    );

/// Every granted badge, live, so leaderboard and pages stay current.
final allUserBadgesProvider = StreamProvider<Map<String, List<String>>>(
  (ref) {
    final AppUser? user = _account(ref);
    if (user == null) {
      return Stream<Map<String, List<String>>>.value(
        const <String, List<String>>{},
      );
    }
    return ref.watch(adminServiceProvider).watchAllBadges();
  },
  retry: (int retryCount, Object error) => null,
);

/// Live badges for one account only, used by the public profile page.
final publicUserBadgesProvider = StreamProvider.family<List<String>, String>(
  (ref, uid) {
    if (uid.isEmpty || !backendReadyOf(ref)) {
      return Stream<List<String>>.value(const <String>[]);
    }
    return ref.watch(adminServiceProvider).watchUserBadges(uid);
  },
  retry: (int retryCount, Object error) => null,
);

/// Admin-managed ready replies for reports.
final cannedRepliesProvider = StreamProvider<List<CannedReply>>(
  (ref) {
    final AppUser? user = _account(ref);
    if (user == null || ref.watch(isAdminProvider).value != true) {
      return Stream<List<CannedReply>>.value(const []);
    }
    return timeoutFirstEvent(
      ref.watch(adminServiceProvider).watchCannedReplies(),
      kReportsStreamTimeout,
    );
  },
  retry: _noRetry,
);

/// Count of new reports waiting for the signed-in admin, for the entry icon.
final adminNewReportsCountProvider = Provider<int>((ref) {
  final List<UserReport>? reports = ref.watch(adminAllReportsProvider).asData?.value;
  if (reports == null) return 0;
  int count = 0;
  for (final UserReport report in reports) {
    if (report.status == UserReportStatus.incoming) count++;
  }
  return count;
});

/// All reports sent to the current admin, every status, for the overview.
final adminAllReportsProvider = StreamProvider<List<UserReport>>(
  (ref) {
    final AppUser? user = _account(ref);
    if (user == null || ref.watch(isAdminProvider).value != true) {
      return Stream<List<UserReport>>.value(const []);
    }
    return timeoutFirstEvent(
      ref.watch(adminServiceProvider).watchAllAdminReports(user.id),
      kReportsStreamTimeout,
    );
  },
  retry: _noRetry,
);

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
