import 'dart:async';

import 'package:anilord/core/startup/backend.dart';
import 'package:anilord/core/updates/update_logic.dart';
import 'package:anilord/features/admin/domain/admin_models.dart';
import 'package:anilord/features/auth/domain/app_user.dart';
import 'package:anilord/features/public_profile/domain/public_profile_models.dart';
import 'package:anilord/features/public_profile/domain/week_key.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

/// The daily report quota is already used up.
class ReportLimitException implements Exception {
  const ReportLimitException();
}

/// Firestore operations for admins, reports and moderation. Every operation is
/// also guarded by firestore.rules; this class never trusts the UI alone.
class AdminService {
  AdminService({
    FirebaseFirestore? firestore,
    DateTime Function()? clock,
  }) : _provided = firestore,
       _clock = clock ?? DateTime.now;

  /// Null means "use the ready backend when a method runs", so building the
  /// service never touches Firebase.
  final FirebaseFirestore? _provided;
  FirebaseFirestore get _firestore => _provided ?? Backend.firestore;
  final DateTime Function() _clock;

  CollectionReference<Map<String, dynamic>> get _admins =>
      _firestore.collection('admins');
  CollectionReference<Map<String, dynamic>> get _profiles =>
      _firestore.collection('publicProfiles');
  CollectionReference<Map<String, dynamic>> get _moderation =>
      _firestore.collection('moderation');
  CollectionReference<Map<String, dynamic>> get _reports =>
      _firestore.collection('userReports');
  CollectionReference<Map<String, dynamic>> get _audit =>
      _firestore.collection('adminActions');

  // ------------------------------------------------------------ admin status

  Stream<bool> watchIsAdmin(String uid) =>
      _admins.doc(uid).snapshots().map((DocumentSnapshot<Map<String, dynamic>> snap) => snap.exists);

  Stream<ModerationState?> watchModeration(String uid) => _moderation
      .doc(uid)
      .snapshots()
      .map(
        (DocumentSnapshot<Map<String, dynamic>> snap) => snap.exists
            ? ModerationState.fromMap(uid, snap.data() ?? const {})
            : null,
      );

  Future<ModerationState?> getModeration(String uid) async {
    final DocumentSnapshot<Map<String, dynamic>> snap = await _moderation
        .doc(uid)
        .get();
    if (!snap.exists) return null;
    return ModerationState.fromMap(uid, snap.data() ?? const {});
  }

  Stream<Set<String>> watchAdminUids() => _admins
      .snapshots()
      .map((QuerySnapshot<Map<String, dynamic>> snap) => <String>{
            for (final QueryDocumentSnapshot<Map<String, dynamic>> doc
                in snap.docs)
              doc.id,
          });

  Stream<List<AdminAccount>> watchAdmins() => _admins.snapshots().asyncMap((
    QuerySnapshot<Map<String, dynamic>> snap,
  ) async {
    final List<AdminAccount> list = await Future.wait(
      snap.docs.map((QueryDocumentSnapshot<Map<String, dynamic>> doc) async {
        try {
          final DocumentSnapshot<Map<String, dynamic>> profile = await _profiles
              .doc(doc.id)
              .get();
          if (!profile.exists) {
            return AdminAccount(
              uid: doc.id,
              username: '',
              displayName: '',
              avatar: '',
            );
          }
          final Map<String, Object?> data =
              profile.data() ?? const <String, Object?>{};
          return AdminAccount(
            uid: doc.id,
            username: data['username'] is String
                ? data['username']! as String
                : '',
            displayName: data['displayName'] is String
                ? data['displayName']! as String
                : '',
            avatar: data['avatar'] is String ? data['avatar']! as String : '',
            hasProfile: true,
          );
        } on Object {
          return AdminAccount(
            uid: doc.id,
            username: '',
            displayName: '',
            avatar: '',
          );
        }
      }),
    );
    list.sort((AdminAccount a, AdminAccount b) {
      if (a.hasProfile != b.hasProfile) return a.hasProfile ? -1 : 1;
      final int byName = a.username.compareTo(b.username);
      if (byName != 0) return byName;
      return a.uid.compareTo(b.uid);
    });
    return list;
  });

  // ------------------------------------------------------------- overview

  Future<AdminOverview> loadOverview(String adminUid) async {
    final DateTime now = _clock().toUtc();
    final DateTime weekStart = startOfWeekUtc(now);
    final DateTime dayStart = DateTime.utc(now.year, now.month, now.day);
    final DateTime seriesStart = dayStart.subtract(const Duration(days: 13));
    final AggregateQuerySnapshot usersSnap = await _profiles.count().get();
    final AggregateQuerySnapshot activeSnap = await _profiles
        .where('weekKey', isEqualTo: currentWeekKey(now))
        .count()
        .get();

    // Profiles that joined in the last 14 days give today, this week and the
    // small chart without scanning the whole collection.
    final QuerySnapshot<Map<String, dynamic>> newProfiles = await _profiles
        .where(
          'joinedAt',
          isGreaterThanOrEqualTo: Timestamp.fromDate(seriesStart),
        )
        .get();
    int newToday = 0;
    int newThisWeek = 0;
    final Map<DateTime, int> series = <DateTime, int>{
      for (int i = 0; i < 14; i++)
        DateTime.utc(seriesStart.year, seriesStart.month, seriesStart.day + i):
            0,
    };
    for (final QueryDocumentSnapshot<Map<String, dynamic>> doc
        in newProfiles.docs) {
      final DateTime? joined = _dateOf(doc.data()['joinedAt'])?.toUtc();
      if (joined == null) continue;
      if (!joined.isBefore(weekStart)) newThisWeek++;
      if (!joined.isBefore(dayStart)) newToday++;
      final DateTime bucket = DateTime.utc(
        joined.year,
        joined.month,
        joined.day,
      );
      if (series.containsKey(bucket)) series[bucket] = series[bucket]! + 1;
    }

    int banned = 0;
    int hidden = 0;
    try {
      final QuerySnapshot<Map<String, dynamic>> moderation = await _moderation
          .get();
      for (final QueryDocumentSnapshot<Map<String, dynamic>> doc
          in moderation.docs) {
        final ModerationState state = ModerationState.fromMap(
          doc.id,
          doc.data(),
        );
        if (state.isBannedAt(now)) banned++;
        if (state.hidden) hidden++;
      }
    } on Object {
      // Moderation counts stay zero when the read fails.
    }

    final Map<String, int> byStatus = <String, int>{};
    final Map<String, int> byType = <String, int>{};
    try {
      final QuerySnapshot<Map<String, dynamic>> reports = await _reports
          .where('targetAdminUid', isEqualTo: adminUid)
          .get();
      for (final QueryDocumentSnapshot<Map<String, dynamic>> doc
          in reports.docs) {
        final UserReport report = UserReport.fromMap(doc.id, doc.data());
        byStatus[report.status.wireValue] =
            (byStatus[report.status.wireValue] ?? 0) + 1;
        byType[report.type.wireValue] =
            (byType[report.type.wireValue] ?? 0) + 1;
      }
    } on Object {
      // Report counts stay empty when the read fails.
    }
    return AdminOverview(
      users: usersSnap.count ?? 0,
      newUsersThisWeek: newThisWeek,
      openReports:
          (byStatus[UserReportStatus.incoming.wireValue] ?? 0) +
          (byStatus[UserReportStatus.reviewing.wireValue] ?? 0),
      newUsersToday: newToday,
      activeUsers: activeSnap.count ?? 0,
      bannedUsers: banned,
      hiddenUsers: hidden,
      reportsByStatus: byStatus,
      reportsByType: byType,
      newUsersSeries: series,
    );
  }

  // -------------------------------------------------------------- reports

  Future<UsernameLookup> lookupUsername(String raw) async {
    final String name = raw.trim().toLowerCase();
    if (name.length < 3 || name.length > 20) return const UsernameLookup.none();
    if (!RegExp(r'^[a-z][a-z0-9._]*$').hasMatch(name)) {
      return const UsernameLookup.none();
    }
    try {
      final DocumentSnapshot<Map<String, dynamic>> snap = await _firestore
          .collection('usernames')
          .doc(name)
          .get();
      if (!snap.exists) return const UsernameLookup.none();
      final Object? uid = snap.data()?['uid'];
      if (uid is String && uid.isNotEmpty) {
        return UsernameLookup(found: true, uid: uid);
      }
      return const UsernameLookup.none();
    } on FirebaseException catch (error) {
      // A missing handle is readable as a missing document. An existing handle
      // owned by another account is denied by the privacy rule, which still
      // proves it exists without revealing its uid.
      if (error.code == 'permission-denied') {
        return const UsernameLookup(found: true, uid: '');
      }
      rethrow;
    }
  }

  /// Admin-only: resolves a handle to its public profile uid. Handles without
  /// a public profile stay unresolved.
  Future<String?> findProfileUidByUsername(String raw) async {
    final String name = raw.trim().toLowerCase();
    if (name.isEmpty) return null;
    final QuerySnapshot<Map<String, dynamic>> snap = await _profiles
        .where('username', isEqualTo: name)
        .limit(1)
        .get();
    if (snap.docs.isEmpty) return null;
    return snap.docs.first.id;
  }

  Stream<List<UserReport>> watchMyReports(String uid) => _reports
      .where('reporterUid', isEqualTo: uid)
      .orderBy('createdAt', descending: true)
      .limit(50)
      .snapshots()
      .where(
        (QuerySnapshot<Map<String, dynamic>> snap) =>
            !snap.metadata.hasPendingWrites,
      )
      .map(_reportsFromSnapshot);

  Stream<List<UserReport>> watchAdminReports(
    String adminUid,
    UserReportStatus status,
  ) => _reports
      .where('targetAdminUid', isEqualTo: adminUid)
      .where('status', isEqualTo: status.wireValue)
      .orderBy('createdAt', descending: true)
      .limit(100)
      .snapshots()
      .where(
        (QuerySnapshot<Map<String, dynamic>> snap) =>
            !snap.metadata.hasPendingWrites,
      )
      .map(_reportsFromSnapshot);

  /// Every report sent to this admin, all statuses, newest first. No status
  /// filter and no orderBy on the server, so it never needs a new index; the
  /// list is small and sorted on the device.
  Stream<List<UserReport>> watchAllAdminReports(String adminUid) => _reports
      .where('targetAdminUid', isEqualTo: adminUid)
      .limit(300)
      .snapshots()
      .where(
        (QuerySnapshot<Map<String, dynamic>> snap) =>
            !snap.metadata.hasPendingWrites,
      )
      .map((QuerySnapshot<Map<String, dynamic>> snap) {
        final List<UserReport> list = _reportsFromSnapshot(snap);
        list.sort((UserReport a, UserReport b) {
          final DateTime? x = a.createdAt;
          final DateTime? y = b.createdAt;
          if (x == null && y == null) return 0;
          if (x == null) return 1;
          if (y == null) return -1;
          return y.compareTo(x);
        });
        return list;
      });

  Stream<List<ReportHistoryEntry>> watchReportHistory(
    String reportId,
  ) => _reports
      .doc(reportId)
      .collection('history')
      .limit(50)
      .snapshots()
      .map((QuerySnapshot<Map<String, dynamic>> snap) {
        final List<ReportHistoryEntry> list = <ReportHistoryEntry>[
          for (final QueryDocumentSnapshot<Map<String, dynamic>> doc
              in snap.docs)
            ReportHistoryEntry(
              status: doc.data()['status'] is String
                  ? doc.data()['status']! as String
                  : '',
              at: _dateOf(doc.data()['at']),
              by: doc.data()['by'] is String
                  ? doc.data()['by']! as String
                  : '',
            ),
        ];
        list.sort((ReportHistoryEntry a, ReportHistoryEntry b) {
          final DateTime? x = a.at;
          final DateTime? y = b.at;
          if (x == null && y == null) return 0;
          if (x == null) return 1;
          if (y == null) return -1;
          return y.compareTo(x);
        });
        return list;
      });

  List<UserReport> _reportsFromSnapshot(
    QuerySnapshot<Map<String, dynamic>> snap,
  ) => <UserReport>[
    for (final QueryDocumentSnapshot<Map<String, dynamic>> doc in snap.docs)
      UserReport.fromMap(doc.id, doc.data()),
  ];

  Future<void> submitReport({
    required AppUser user,
    required String targetAdminUid,
    required String targetAdminUsername,
    required UserReportType type,
    required String text,
    required String reportedUsername,
    required String reportedUid,
    String reason = '',
    required String appVersion,
    required ReportStartedSince startedSince,
    required String startedDetails,
  }) async {
    final String uid = user.id;
    final DocumentReference<Map<String, dynamic>> quotaRef = _firestore
        .collection('reportQuota')
        .doc(uid);
    final DocumentReference<Map<String, dynamic>> reportRef = _reports.doc();
    final DateTime now = _clock().toUtc();

    await _firestore.runTransaction<void>((Transaction tx) async {
      final DocumentSnapshot<Map<String, dynamic>> profileSnap = await tx.get(
        _profiles.doc(uid),
      );
      final Map<String, Object?> profile =
          profileSnap.data() ?? const <String, Object?>{};
      final String reporterUsername = profile['username'] is String &&
              (profile['username']! as String).isNotEmpty
          ? profile['username']! as String
          : (user.username ?? '');
      final String reporterDisplayName = profile['displayName'] is String &&
              (profile['displayName']! as String).trim().isNotEmpty
          ? (profile['displayName']! as String).trim()
          : (user.displayName.trim().isNotEmpty
                ? user.displayName.trim()
                : reporterUsername);
      final String reporterAvatar = profile['avatar'] is String
          ? profile['avatar']! as String
          : '';
      final DocumentSnapshot<Map<String, dynamic>> quotaSnap = await tx.get(
        quotaRef,
      );
      int nextCount = 1;
      bool reset = true;
      if (quotaSnap.exists) {
        final Map<String, Object?> data =
            quotaSnap.data() ?? const <String, Object?>{};
        final DateTime? windowStart = _dateOf(data['windowStart']);
        final int previous = data['count'] is num
            ? (data['count']! as num).toInt()
            : 0;
        if (windowStart != null &&
            now.difference(windowStart).inMilliseconds <
                const Duration(hours: 24).inMilliseconds) {
          if (previous >= kDailyReportLimit) {
            throw const ReportLimitException();
          }
          nextCount = previous + 1;
          reset = false;
        }
      }
      if (reset) {
        tx.set(quotaRef, <String, Object?>{
          'uid': uid,
          'windowStart': FieldValue.serverTimestamp(),
          'count': 1,
          'updatedAt': FieldValue.serverTimestamp(),
        });
      } else {
        tx.update(quotaRef, <String, Object?>{
          'count': nextCount,
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }
      final String trimmedText = text.trim();
      final String trimmedReported = type == UserReportType.unethicalUser
          ? reportedUsername.trim().toLowerCase()
          : '';
      tx.set(reportRef, <String, Object?>{
        'reporterUid': uid,
        'reporterUsername': reporterUsername,
        'reporterDisplayName': reporterDisplayName,
        'reporterAvatar': reporterAvatar,
        'targetAdminUid': targetAdminUid,
        'targetAdminUsername': targetAdminUsername.trim(),
        'type': type.wireValue,
        'text': trimmedText,
        'reason': type == UserReportType.unethicalUser ? reason : '',
        'reportedUsername': trimmedReported,
        'reportedUid': type == UserReportType.unethicalUser ? reportedUid : '',
        'appVersion': appVersion.trim(),
        'startedSince': startedSince.wireValue,
        'startedDetails': startedSince == ReportStartedSince.other
            ? startedDetails.trim()
            : '',
        'status': UserReportStatus.incoming.wireValue,
        'adminReply': '',
        'repliedAt': null,
        'repliedBy': '',
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
  }

  // ----------------------------------------------------------- moderation

  Map<String, Object?> _moderationFields(
    ModerationState state,
    String actorUid,
  ) => <String, Object?>{
    'uid': state.uid,
    'hidden': state.hidden,
    'banned': state.banned,
    'banType': state.banType,
    'banReason': state.banReason,
    'banUntil': state.banUntil == null
        ? null
        : Timestamp.fromDate(state.banUntil!.toUtc()),
    'avatarCleared': state.avatarCleared,
    'bioCleared': state.bioCleared,
    'coverCleared': state.coverCleared,
    'commentsBlocked': state.commentsBlocked,
    'commentsBlockedUntil': state.commentsBlockedUntil == null
        ? null
        : Timestamp.fromDate(state.commentsBlockedUntil!.toUtc()),
    'updatedAt': FieldValue.serverTimestamp(),
    'updatedBy': actorUid,
  };

  Future<ModerationState> _moderationOrEmpty(String uid) async =>
      await getModeration(uid) ?? ModerationState.empty(uid);

  Future<void> setHidden({
    required AppUser actor,
    required String targetUid,
    required String targetUsername,
    required bool hidden,
  }) async {
    final ModerationState current = await _moderationOrEmpty(targetUid);
    final WriteBatch batch = _firestore.batch();
    batch.set(
      _moderation.doc(targetUid),
      _moderationFields(
        current.copyWith(hidden: hidden, updatedBy: actor.id),
        actor.id,
      ),
    );
    batch.update(_profiles.doc(targetUid), <String, Object?>{
      'hidden': hidden,
      'updatedAt': FieldValue.serverTimestamp(),
    });
    _addAudit(
      batch,
      actor: actor,
      targetUid: targetUid,
      targetUsername: targetUsername,
      action: hidden ? AdminActionType.hideUser : AdminActionType.unhideUser,
      details: '',
    );
    await batch.commit();
  }

  Future<void> clearAvatar({
    required AppUser actor,
    required String targetUid,
    required String targetUsername,
  }) async {
    final ModerationState current = await _moderationOrEmpty(targetUid);
    final WriteBatch batch = _firestore.batch();
    batch.set(
      _moderation.doc(targetUid),
      _moderationFields(
        current.copyWith(avatarCleared: true, updatedBy: actor.id),
        actor.id,
      ),
    );
    batch.update(_profiles.doc(targetUid), <String, Object?>{
      'avatar': '',
      'updatedAt': FieldValue.serverTimestamp(),
    });
    _addAudit(
      batch,
      actor: actor,
      targetUid: targetUid,
      targetUsername: targetUsername,
      action: AdminActionType.clearAvatar,
      details: '',
    );
    await batch.commit();
  }

  Future<void> clearBio({
    required AppUser actor,
    required String targetUid,
    required String targetUsername,
  }) async {
    final ModerationState current = await _moderationOrEmpty(targetUid);
    final WriteBatch batch = _firestore.batch();
    batch.set(
      _moderation.doc(targetUid),
      _moderationFields(
        current.copyWith(bioCleared: true, updatedBy: actor.id),
        actor.id,
      ),
    );
    batch.update(_profiles.doc(targetUid), <String, Object?>{
      'bio': '',
      'updatedAt': FieldValue.serverTimestamp(),
    });
    _addAudit(
      batch,
      actor: actor,
      targetUid: targetUid,
      targetUsername: targetUsername,
      action: AdminActionType.clearBio,
      details: '',
    );
    await batch.commit();
  }

  Future<void> clearCover({
    required AppUser actor,
    required String targetUid,
    required String targetUsername,
  }) async {
    final ModerationState current = await _moderationOrEmpty(targetUid);
    final WriteBatch batch = _firestore.batch();
    batch.set(
      _moderation.doc(targetUid),
      _moderationFields(
        current.copyWith(coverCleared: true, updatedBy: actor.id),
        actor.id,
      ),
    );
    batch.delete(_profiles.doc(targetUid).collection('cover').doc('main'));
    _addAudit(
      batch,
      actor: actor,
      targetUid: targetUid,
      targetUsername: targetUsername,
      action: AdminActionType.clearCover,
      details: '',
    );
    await batch.commit();
  }

  Future<void> banUser({
    required AppUser actor,
    required String targetUid,
    required String targetUsername,
    required String reason,
    Duration? duration,
  }) async {
    final ModerationState current = await _moderationOrEmpty(targetUid);
    final DateTime now = _clock().toUtc();
    final ModerationState next = duration == null
        ? current.copyWith(
            banned: true,
            banType: 'permanent',
            banReason: reason.trim(),
            clearBanUntil: true,
            updatedBy: actor.id,
          )
        : current.copyWith(
            banned: true,
            banType: 'temporary',
            banReason: reason.trim(),
            banUntil: now.add(duration),
            updatedBy: actor.id,
          );
    final WriteBatch batch = _firestore.batch();
    batch.set(_moderation.doc(targetUid), _moderationFields(next, actor.id));
    _addAudit(
      batch,
      actor: actor,
      targetUid: targetUid,
      targetUsername: targetUsername,
      action: AdminActionType.banUser,
      details: duration == null
          ? reason.trim()
          : '${duration.inDays}d: ${reason.trim()}',
    );
    await batch.commit();
  }

  Future<void> unbanUser({
    required AppUser actor,
    required String targetUid,
    required String targetUsername,
  }) async {
    final ModerationState current = await _moderationOrEmpty(targetUid);
    final ModerationState next = current.copyWith(
      banned: false,
      banType: 'none',
      banReason: '',
      clearBanUntil: true,
      updatedBy: actor.id,
    );
    final WriteBatch batch = _firestore.batch();
    batch.set(_moderation.doc(targetUid), _moderationFields(next, actor.id));
    _addAudit(
      batch,
      actor: actor,
      targetUid: targetUid,
      targetUsername: targetUsername,
      action: AdminActionType.unbanUser,
      details: '',
    );
    await batch.commit();
  }

  /// Blocks or unblocks commenting for one user. The whole moderation
  /// document is written so the existing fields stay intact.
  Future<void> setCommentsBlocked({
    required AppUser actor,
    required String targetUid,
    required String targetUsername,
    required bool blocked,
  }) async {
    final ModerationState current = await _moderationOrEmpty(targetUid);
    final ModerationState next = current.copyWith(
      commentsBlocked: blocked,
      clearCommentsUntil: true,
      updatedBy: actor.id,
    );
    final WriteBatch batch = _firestore.batch();
    batch.set(_moderation.doc(targetUid), _moderationFields(next, actor.id));
    _addAudit(
      batch,
      actor: actor,
      targetUid: targetUid,
      targetUsername: targetUsername,
      action: blocked
          ? AdminActionType.blockComments
          : AdminActionType.unblockComments,
      details: '',
    );
    await batch.commit();
  }

  /// Reads the forced-update floor from config/app. An empty string means no
  /// minimum is set.
  Future<String> loadMinimumVersion() async {
    final DocumentSnapshot<Map<String, dynamic>> snap = await _firestore
        .collection('config')
        .doc('app')
        .get();
    final Object? value = snap.data()?['minimumVersion'];
    return value is String ? value : '';
  }

  /// Sets the minimum allowed app version. It can never be newer than the
  /// latest published release; an empty value clears the floor.
  Future<void> setMinimumVersion({
    required AppUser actor,
    required String version,
    required String latestPublishedVersion,
  }) async {
    final String next = version.trim();
    if (next.isNotEmpty) {
      if (!RegExp(r'^\d+\.\d+\.\d+$').hasMatch(next)) {
        throw ArgumentError.value(version, 'version');
      }
      if (latestPublishedVersion.trim().isEmpty ||
          compareAppVersions(next, latestPublishedVersion.trim()) > 0) {
        throw ArgumentError.value(version, 'version');
      }
    }
    final WriteBatch batch = _firestore.batch();
    batch.set(
      _firestore.collection('config').doc('app'),
      <String, Object?>{
        'minimumVersion': next,
        'updatedAt': FieldValue.serverTimestamp(),
        'updatedBy': actor.id,
      },
    );
    _addAudit(
      batch,
      actor: actor,
      targetUid: '',
      targetUsername: '',
      action: AdminActionType.setMinVersion,
      details: next.isEmpty ? 'none' : next,
    );
    await batch.commit();
  }

  Future<void> updateReport({
    required AppUser actor,
    required UserReport report,
    required UserReportStatus status,
    required String reply,
  }) async {
    final String trimmed = reply.trim();
    final bool replyChanged = trimmed != report.adminReply;
    final WriteBatch batch = _firestore.batch();
    if (report.status != status || replyChanged) {
      batch.set(_reports.doc(report.id).collection('history').doc(),
          <String, Object?>{
            'status': status.wireValue,
            'by': actor.id,
            'at': FieldValue.serverTimestamp(),
          });
    }
    batch.update(_reports.doc(report.id), <String, Object?>{
      'status': status.wireValue,
      'adminReply': trimmed,
      'repliedAt': replyChanged
          ? FieldValue.serverTimestamp()
          : (report.repliedAt == null
                ? null
                : Timestamp.fromDate(report.repliedAt!.toUtc())),
      'repliedBy': replyChanged ? actor.id : report.repliedBy,
      'updatedAt': FieldValue.serverTimestamp(),
    });
    final String snippet = trimmed.length > 200
        ? trimmed.substring(0, 200)
        : trimmed;
    _addAudit(
      batch,
      actor: actor,
      targetUid: report.reporterUid,
      targetUsername: report.reporterUsername,
      action: replyChanged && trimmed.isNotEmpty
          ? AdminActionType.reportReply
          : AdminActionType.reportStatus,
      reportId: report.id,
      details: snippet.isEmpty ? status.wireValue : '$snippet (${status.wireValue})',
    );
    await batch.commit();
  }

  void _addAudit(
    WriteBatch batch, {
    required AppUser actor,
    required String targetUid,
    required String targetUsername,
    required AdminActionType action,
    required String details,
    String reportId = '',
  }) {
    final String clipped = details.length > kAdminAuditDetailsMaxLength
        ? details.substring(0, kAdminAuditDetailsMaxLength)
        : details;
    batch.set(_audit.doc(), <String, Object?>{
      'actorUid': actor.id,
      'actorUsername': actor.username ?? '',
      'targetUid': targetUid,
      'targetUsername': targetUsername,
      'action': action.wireValue,
      'reportId': reportId,
      'details': clipped,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  // ---------------------------------------------------------------- users

  Future<List<AdminUserRow>> searchUsers(String query) async {
    final String prefix = query.trim().toLowerCase();
    if (prefix.isEmpty) return const <AdminUserRow>[];
    final QuerySnapshot<Map<String, dynamic>> snap = await _profiles
        .orderBy('username')
        .startAt(<Object?>[prefix])
        .endAt(<Object?>['$prefix\uf8ff'])
        .limit(20)
        .get();
    final Set<String> adminUids = await _adminUidSet();
    final List<AdminUserRow> rows = <AdminUserRow>[];
    for (final QueryDocumentSnapshot<Map<String, dynamic>> doc in snap.docs) {
      final Map<String, Object?> data = doc.data();
      final PublicProfile? profile = PublicProfile.fromMap(doc.id, data);
      if (profile == null) continue;
      ModerationState moderation = ModerationState.empty(doc.id);
      try {
        moderation = await _moderationOrEmpty(doc.id);
      } on Object {
        moderation = ModerationState.empty(doc.id);
      }
      rows.add(
        AdminUserRow(
          uid: doc.id,
          username: profile.username,
          displayName: profile.displayName,
          avatar: profile.avatar,
          joinedAt: profile.joinedAt,
          moderation: moderation,
          isAdmin: adminUids.contains(doc.id),
        ),
      );
    }
    return rows;
  }

  Future<Set<String>> _adminUidSet() async {
    final QuerySnapshot<Map<String, dynamic>> snap = await _admins.get();
    return <String>{
      for (final QueryDocumentSnapshot<Map<String, dynamic>> doc in snap.docs)
        doc.id,
    };
  }

  Stream<List<AdminActionEntry>> watchAuditLog() => _audit
      .orderBy('createdAt', descending: true)
      .limit(100)
      .snapshots()
      .map(
        (QuerySnapshot<Map<String, dynamic>> snap) => <AdminActionEntry>[
          for (final QueryDocumentSnapshot<Map<String, dynamic>> doc
              in snap.docs)
            AdminActionEntry.fromMap(doc.id, doc.data()),
        ],
      );

  /// One page of accounts, newest first, for the admin users list. The page
  /// cursor is the last profile document of the previous page.
  Future<AdminUsersPage> loadUsersPage({
    DocumentSnapshot<Map<String, dynamic>>? after,
    int limit = 20,
  }) async {
    Query<Map<String, dynamic>> query = _profiles.orderBy(
      'joinedAt',
      descending: true,
    );
    if (after != null) query = query.startAfterDocument(after);
    final QuerySnapshot<Map<String, dynamic>> snap = await query
        .limit(limit + 1)
        .get();
    final bool hasMore = snap.docs.length > limit;
    final List<QueryDocumentSnapshot<Map<String, dynamic>>> docs = hasMore
        ? snap.docs.take(limit).toList()
        : snap.docs;
    final Set<String> adminUids = await _adminUidSet();
    final Map<String, ModerationState> moderation = <String, ModerationState>{};
    // Read only the moderation rows of the current page, not the whole
    // collection. Firestore allows at most 30 values in a whereIn query.
    final List<String> pageUids = <String>[for (final doc in docs) doc.id];
    try {
      for (int i = 0; i < pageUids.length; i += 30) {
        final List<String> chunk = pageUids.sublist(
          i,
          i + 30 > pageUids.length ? pageUids.length : i + 30,
        );
        final QuerySnapshot<Map<String, dynamic>> mods = await _moderation
            .where(FieldPath.documentId, whereIn: chunk)
            .get();
        for (final QueryDocumentSnapshot<Map<String, dynamic>> doc
            in mods.docs) {
          moderation[doc.id] = ModerationState.fromMap(doc.id, doc.data());
        }
      }
    } on Object {
      // Moderation stays empty when the read fails.
    }
    final List<AdminUserRow> rows = <AdminUserRow>[];
    for (final QueryDocumentSnapshot<Map<String, dynamic>> doc in docs) {
      final PublicProfile? profile = PublicProfile.fromMap(doc.id, doc.data());
      if (profile == null) continue;
      rows.add(
        AdminUserRow(
          uid: doc.id,
          username: profile.username,
          displayName: profile.displayName,
          avatar: profile.avatar,
          joinedAt: profile.joinedAt,
          moderation:
              moderation[doc.id] ?? ModerationState.empty(doc.id),
          isAdmin: adminUids.contains(doc.id),
        ),
      );
    }
    return AdminUsersPage(
      rows: rows,
      cursor: docs.isEmpty ? null : docs.last,
      hasMore: hasMore,
    );
  }

  /// Full admin view of one account: public profile, moderation and badges.
  Future<AdminUserDetail> loadUserDetail(String uid) async {
    final DocumentSnapshot<Map<String, dynamic>> snap = await _profiles
        .doc(uid)
        .get();
    if (!snap.exists) {
      throw StateError('profile missing');
    }
    final PublicProfile? profile = PublicProfile.fromMap(
      uid,
      snap.data() ?? const <String, Object?> {},
    );
    if (profile == null) throw StateError('profile invalid');
    final ModerationState moderation = await _moderationOrEmpty(uid);
    final UserBadges badges = await getUserBadges(uid);
    final bool isAdmin = (await _adminUidSet()).contains(uid);
    return AdminUserDetail(
      profile: profile,
      moderation: moderation,
      badges: badges,
      isAdmin: isAdmin,
    );
  }

  /// Reports addressed to this admin that name the given @username.
  Future<List<UserReport>> loadReportsAboutUser({
    required String adminUid,
    required String username,
  }) async {
    final String name = username.trim().toLowerCase();
    if (name.isEmpty) return const <UserReport>[];
    try {
      final QuerySnapshot<Map<String, dynamic>> snap = await _reports
          .where('targetAdminUid', isEqualTo: adminUid)
          .limit(300)
          .get();
      final List<UserReport> list = <UserReport>[
        for (final QueryDocumentSnapshot<Map<String, dynamic>> doc
            in snap.docs)
          if ((doc.data()['reportedUsername'] is String) &&
              (doc.data()['reportedUsername']! as String) == name)
            UserReport.fromMap(doc.id, doc.data()),
      ];
      list.sort((UserReport a, UserReport b) {
        final DateTime? x = a.createdAt;
        final DateTime? y = b.createdAt;
        if (x == null && y == null) return 0;
        if (x == null) return 1;
        if (y == null) return -1;
        return y.compareTo(x);
      });
      return list;
    } on Object {
      return const <UserReport>[];
    }
  }

  /// Audit entries that targeted one account, newest first.
  Future<List<AdminActionEntry>> loadAuditForUser(String uid) async {
    try {
      final QuerySnapshot<Map<String, dynamic>> snap = await _audit
          .where('targetUid', isEqualTo: uid)
          .limit(100)
          .get();
      final List<AdminActionEntry> list = <AdminActionEntry>[
        for (final QueryDocumentSnapshot<Map<String, dynamic>> doc
            in snap.docs)
          AdminActionEntry.fromMap(doc.id, doc.data()),
      ];
      list.sort((AdminActionEntry a, AdminActionEntry b) {
        final DateTime? x = a.createdAt;
        final DateTime? y = b.createdAt;
        if (x == null && y == null) return 0;
        if (x == null) return 1;
        if (y == null) return -1;
        return x.compareTo(y);
      });
      return list;
    } on Object {
      return const <AdminActionEntry>[];
    }
  }

  // --------------------------------------------------------------- badges

  Future<UserBadges> getUserBadges(String uid) async {
    try {
      final DocumentSnapshot<Map<String, dynamic>> snap = await _firestore
          .collection('userBadges')
          .doc(uid)
          .get();
      if (!snap.exists) return UserBadges.empty(uid);
      return UserBadges.fromMap(uid, snap.data() ?? const <String, Object?>{});
    } on Object {
      return UserBadges.empty(uid);
    }
  }

  Stream<List<String>> watchUserBadges(String uid) => _firestore
      .collection('userBadges')
      .doc(uid)
      .snapshots()
      .map(
        (DocumentSnapshot<Map<String, dynamic>> snap) => snap.exists
            ? UserBadges.fromMap(
                uid,
                snap.data() ?? const <String, Object?> {},
              ).ids
            : const <String>[],
      );

  Stream<Map<String, List<String>>> watchAllBadges() => _firestore
      .collection('userBadges')
      .snapshots()
      .map((QuerySnapshot<Map<String, dynamic>> snap) {
        return <String, List<String>>{
          for (final QueryDocumentSnapshot<Map<String, dynamic>> doc
              in snap.docs)
            doc.id: UserBadges.fromMap(doc.id, doc.data()).ids,
        };
      });

  Future<void> setBadge({
    required AppUser actor,
    required String targetUid,
    required String targetUsername,
    required String badgeId,
    required bool grant,
  }) async {
    final UserBadges current = await getUserBadges(targetUid);
    final List<String> ids = <String>[
      for (final String id in current.ids)
        if (id != badgeId) id,
      if (grant) badgeId,
    ];
    final WriteBatch batch = _firestore.batch();
    batch.set(_firestore.collection('userBadges').doc(targetUid),
        <String, Object?>{
          'uid': targetUid,
          'ids': ids,
          'updatedAt': FieldValue.serverTimestamp(),
          'updatedBy': actor.id,
        });
    _addAudit(
      batch,
      actor: actor,
      targetUid: targetUid,
      targetUsername: targetUsername,
      action: grant ? AdminActionType.grantBadge : AdminActionType.revokeBadge,
      details: badgeId,
    );
    await batch.commit();
  }

  // -------------------------------------------------------- canned replies

  Stream<List<CannedReply>> watchCannedReplies() => _firestore
      .collection('cannedReplies')
      .limit(100)
      .snapshots()
      .where(
        (QuerySnapshot<Map<String, dynamic>> snap) =>
            !snap.metadata.hasPendingWrites,
      )
      .map((QuerySnapshot<Map<String, dynamic>> snap) {
        final List<CannedReply> list = <CannedReply>[
          for (final QueryDocumentSnapshot<Map<String, dynamic>> doc
              in snap.docs)
            CannedReply.fromMap(doc.id, doc.data()),
        ];
        list.sort((CannedReply a, CannedReply b) {
          final DateTime? x = a.createdAt;
          final DateTime? y = b.createdAt;
          if (x == null && y == null) return 0;
          if (x == null) return 1;
          if (y == null) return -1;
          return x.compareTo(y);
        });
        return list;
      });

  Future<void> saveCannedReply({
    required AppUser actor,
    String? id,
    required String text,
  }) async {
    final String trimmed = text.trim();
    if (trimmed.isEmpty) throw ArgumentError.value(text, 'text');
    final String clipped = trimmed.length > kCannedReplyMaxLength
        ? trimmed.substring(0, kCannedReplyMaxLength)
        : trimmed;
    final CollectionReference<Map<String, dynamic>> col = _firestore
        .collection('cannedReplies');
    if (id == null || id.isEmpty) {
      await col.add(<String, Object?>{
        'text': clipped,
        'createdBy': actor.id,
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } else {
      final DocumentSnapshot<Map<String, dynamic>> old = await col.doc(id).get();
      await col.doc(id).set(<String, Object?>{
        'text': clipped,
        'createdBy': old.data()?['createdBy'] ?? actor.id,
        'createdAt': old.data()?['createdAt'] ?? FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    }
  }

  Future<void> deleteCannedReply(String id) =>
      _firestore.collection('cannedReplies').doc(id).delete();

  DateTime? _dateOf(Object? value) {
    if (value == null) return null;
    try {
      final dynamic v = value;
      final Object? result = v.toDate();
      if (result is DateTime) return result;
    } catch (_) {}
    if (value is DateTime) return value;
    return null;
  }
}
