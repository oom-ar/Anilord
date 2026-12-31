import 'package:flutter/foundation.dart';

/// Limits shared by the app and firestore.rules.
const int kReportTextMaxLength = 1000;
const int kReportReplyMaxLength = 1000;
const int kReportDurationMaxLength = 140;
const int kBanReasonMaxLength = 300;
const int kAdminAuditDetailsMaxLength = 500;
const int kDailyReportLimit = 3;
const int kCannedReplyMaxLength = 500;

DateTime? _parseDate(Object? value) {
  if (value is String) return DateTime.tryParse(value);
  if (value is DateTime) return value;
  if (value == null) return null;
  try {
    final dynamic v = value;
    final Object? r = v.toDate();
    if (r is DateTime) return r;
  } catch (_) {}
  if (value is Map) {
    final int? seconds = (value['seconds'] as num?)?.toInt();
    if (seconds != null) {
      return DateTime.fromMillisecondsSinceEpoch(seconds * 1000, isUtc: true);
    }
  }
  return null;
}

String _asString(Object? value) => value is String ? value : '';

enum UserReportType {
  account('account'),
  sync('sync'),
  unethicalUser('unethical_user'),
  other('other');

  const UserReportType(this.wireValue);

  final String wireValue;

  static UserReportType fromWire(Object? value) {
    for (final UserReportType type in values) {
      if (type.wireValue == value) return type;
    }
    return UserReportType.other;
  }
}

enum UserReportStatus {
  incoming('new'),
  reviewing('reviewing'),
  resolved('resolved');

  const UserReportStatus(this.wireValue);

  final String wireValue;

  static UserReportStatus fromWire(Object? value) {
    for (final UserReportStatus status in values) {
      if (status.wireValue == value) return status;
    }
    return UserReportStatus.incoming;
  }
}

enum ReportStartedSince {
  firstUse('first_use'),
  shortTime('short_time'),
  other('other');

  const ReportStartedSince(this.wireValue);

  final String wireValue;

  static ReportStartedSince fromWire(Object? value) {
    for (final ReportStartedSince item in values) {
      if (item.wireValue == value) return item;
    }
    return ReportStartedSince.firstUse;
  }
}

/// Why a user was reported for unethical content or behaviour.
enum UserReportReason {
  photo('photo'),
  cover('cover'),
  bio('bio'),
  name('name'),
  other('other');

  const UserReportReason(this.wireValue);

  final String wireValue;

  static UserReportReason? fromWire(Object? value) {
    for (final UserReportReason item in values) {
      if (item.wireValue == value) return item;
    }
    return null;
  }
}

enum AdminActionType {
  hideUser('hide_user'),
  unhideUser('unhide_user'),
  clearAvatar('clear_avatar'),
  clearBio('clear_bio'),
  clearCover('clear_cover'),
  banUser('ban_user'),
  unbanUser('unban_user'),
  reportStatus('report_status'),
  reportReply('report_reply'),
  createPost('create_post'),
  updatePost('update_post'),
  deletePost('delete_post'),
  pinPost('pin_post'),
  unpinPost('unpin_post'),
  deleteComment('delete_comment'),
  blockComments('block_comments'),
  unblockComments('unblock_comments'),
  grantBadge('grant_badge'),
  revokeBadge('revoke_badge'),
  setMinVersion('set_min_version');

  const AdminActionType(this.wireValue);

  final String wireValue;

  static AdminActionType? fromWire(Object? value) {
    for (final AdminActionType action in values) {
      if (action.wireValue == value) return action;
    }
    return null;
  }
}

/// Per-account moderation state, written by admins only.
@immutable
class ModerationState {
  const ModerationState({
    required this.uid,
    this.hidden = false,
    this.banned = false,
    this.banType = 'none',
    this.banReason = '',
    this.banUntil,
    this.avatarCleared = false,
    this.bioCleared = false,
    this.coverCleared = false,
    this.commentsBlocked = false,
    this.commentsBlockedUntil,
    this.updatedAt,
    this.updatedBy = '',
  });

  const ModerationState.empty(this.uid)
    : hidden = false,
      banned = false,
      banType = 'none',
      banReason = '',
      banUntil = null,
      avatarCleared = false,
      bioCleared = false,
      coverCleared = false,
      commentsBlocked = false,
      commentsBlockedUntil = null,
      updatedAt = null,
      updatedBy = '';

  final String uid;
  final bool hidden;
  final bool banned;
  final String banType;
  final String banReason;
  final DateTime? banUntil;
  final bool avatarCleared;
  final bool bioCleared;
  final bool coverCleared;

  /// Reserved for the upcoming comment and post restrictions.
  final bool commentsBlocked;
  final DateTime? commentsBlockedUntil;
  final DateTime? updatedAt;
  final String updatedBy;

  bool get isPermanent => banType == 'permanent';

  bool isBannedAt(DateTime now) {
    if (!banned) return false;
    if (banType == 'permanent') return true;
    if (banType != 'temporary' || banUntil == null) return false;
    return banUntil!.isAfter(now.toUtc());
  }

  bool isCommentsBlockedAt(DateTime now) {
    if (!commentsBlocked) return false;
    if (commentsBlockedUntil == null) return true;
    return commentsBlockedUntil!.isAfter(now.toUtc());
  }

  ModerationState copyWith({
    bool? hidden,
    bool? banned,
    String? banType,
    String? banReason,
    DateTime? banUntil,
    bool clearBanUntil = false,
    bool? avatarCleared,
    bool? bioCleared,
    bool? coverCleared,
    bool? commentsBlocked,
    DateTime? commentsBlockedUntil,
    bool clearCommentsUntil = false,
    String? updatedBy,
  }) => ModerationState(
    uid: uid,
    hidden: hidden ?? this.hidden,
    banned: banned ?? this.banned,
    banType: banType ?? this.banType,
    banReason: banReason ?? this.banReason,
    banUntil: clearBanUntil ? null : (banUntil ?? this.banUntil),
    avatarCleared: avatarCleared ?? this.avatarCleared,
    bioCleared: bioCleared ?? this.bioCleared,
    coverCleared: coverCleared ?? this.coverCleared,
    commentsBlocked: commentsBlocked ?? this.commentsBlocked,
    commentsBlockedUntil: clearCommentsUntil
        ? null
        : (commentsBlockedUntil ?? this.commentsBlockedUntil),
    updatedAt: updatedAt,
    updatedBy: updatedBy ?? this.updatedBy,
  );

  static ModerationState fromMap(String uid, Map<String, Object?> data) =>
      ModerationState(
        uid: uid,
        hidden: data['hidden'] == true,
        banned: data['banned'] == true,
        banType: _asString(data['banType']).isEmpty
            ? 'none'
            : _asString(data['banType']),
        banReason: _asString(data['banReason']),
        banUntil: _parseDate(data['banUntil']),
        avatarCleared: data['avatarCleared'] == true,
        bioCleared: data['bioCleared'] == true,
        coverCleared: data['coverCleared'] == true,
        commentsBlocked: data['commentsBlocked'] == true,
        commentsBlockedUntil: _parseDate(data['commentsBlockedUntil']),
        updatedAt: _parseDate(data['updatedAt']),
        updatedBy: _asString(data['updatedBy']),
      );
}

/// One report from a signed-in user to one admin.
@immutable
class UserReport {
  const UserReport({
    required this.id,
    required this.reporterUid,
    required this.reporterUsername,
    required this.reporterDisplayName,
    required this.reporterAvatar,
    required this.targetAdminUid,
    required this.targetAdminUsername,
    required this.type,
    required this.text,
    required this.reason,
    required this.reportedUsername,
    required this.reportedUid,
    required this.appVersion,
    required this.startedSince,
    required this.startedDetails,
    required this.status,
    required this.adminReply,
    required this.repliedAt,
    required this.repliedBy,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String reporterUid;
  final String reporterUsername;
  final String reporterDisplayName;
  final String reporterAvatar;
  final String targetAdminUid;
  final String targetAdminUsername;
  final UserReportType type;
  final String text;
  final UserReportReason? reason;
  final String reportedUsername;
  final String reportedUid;
  final String appVersion;
  final ReportStartedSince startedSince;
  final String startedDetails;
  final UserReportStatus status;
  final String adminReply;
  final DateTime? repliedAt;
  final String repliedBy;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  bool get hasReply => adminReply.trim().isNotEmpty;

  static UserReport fromMap(String id, Map<String, Object?> data) => UserReport(
    id: id,
    reporterUid: _asString(data['reporterUid']),
    reporterUsername: _asString(data['reporterUsername']),
    reporterDisplayName: _asString(data['reporterDisplayName']),
    reporterAvatar: _asString(data['reporterAvatar']),
    targetAdminUid: _asString(data['targetAdminUid']),
    targetAdminUsername: _asString(data['targetAdminUsername']),
    type: UserReportType.fromWire(data['type']),
    text: _asString(data['text']),
    reason: UserReportReason.fromWire(data['reason']),
    reportedUsername: _asString(data['reportedUsername']),
    reportedUid: _asString(data['reportedUid']),
    appVersion: _asString(data['appVersion']),
    startedSince: ReportStartedSince.fromWire(data['startedSince']),
    startedDetails: _asString(data['startedDetails']),
    status: UserReportStatus.fromWire(data['status']),
    adminReply: _asString(data['adminReply']),
    repliedAt: _parseDate(data['repliedAt']),
    repliedBy: _asString(data['repliedBy']),
    createdAt: _parseDate(data['createdAt']),
    updatedAt: _parseDate(data['updatedAt']),
  );
}

/// One page of the admin users list.
class AdminUsersPage {
  const AdminUsersPage({
    required this.rows,
    required this.cursor,
    required this.hasMore,
  });

  final List<AdminUserRow> rows;
  final Object? cursor;
  final bool hasMore;
}

/// Everything the admin user page shows for one account.
@immutable
class AdminUserDetail {
  const AdminUserDetail({
    required this.profile,
    required this.moderation,
    required this.badges,
    required this.isAdmin,
  });

  final dynamic profile;
  final ModerationState moderation;
  final UserBadges badges;
  final bool isAdmin;
}

/// One admin account and its public identity, when available.
@immutable
class AdminAccount {
  const AdminAccount({
    required this.uid,
    required this.username,
    required this.displayName,
    required this.avatar,
    this.hasProfile = false,
  });

  final String uid;
  final String username;
  final String displayName;
  final String avatar;
  final bool hasProfile;
}

@immutable
class AdminOverview {
  const AdminOverview({
    required this.users,
    required this.newUsersThisWeek,
    required this.openReports,
    this.newUsersToday = 0,
    this.activeUsers = 0,
    this.bannedUsers = 0,
    this.hiddenUsers = 0,
    this.reportsByStatus = const <String, int>{},
    this.reportsByType = const <String, int>{},
    this.newUsersSeries = const <DateTime, int>{},
  });

  final int users;
  final int newUsersThisWeek;
  final int openReports;
  final int newUsersToday;
  final int activeUsers;
  final int bannedUsers;
  final int hiddenUsers;
  final Map<String, int> reportsByStatus;
  final Map<String, int> reportsByType;
  final Map<DateTime, int> newUsersSeries;
}

/// One saved reply an admin can reuse for reports.
@immutable
class CannedReply {
  const CannedReply({
    required this.id,
    required this.text,
    required this.createdBy,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String text;
  final String createdBy;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  static CannedReply fromMap(String id, Map<String, Object?> data) =>
      CannedReply(
        id: id,
        text: _asString(data['text']),
        createdBy: _asString(data['createdBy']),
        createdAt: _parseDate(data['createdAt']),
        updatedAt: _parseDate(data['updatedAt']),
      );
}

/// Badge ids an admin granted to one account.
@immutable
class UserBadges {
  const UserBadges({required this.uid, required this.ids});

  const UserBadges.empty(this.uid) : ids = const <String>[];

  final String uid;
  final List<String> ids;

  static UserBadges fromMap(String uid, Map<String, Object?> data) =>
      UserBadges(
        uid: uid,
        ids: <String>[
          if (data['ids'] is List)
            for (final Object? item in data['ids']! as List<Object?>)
              if (item is String && item.isNotEmpty) item,
        ],
      );
}

@immutable
class AdminUserRow {
  const AdminUserRow({
    required this.uid,
    required this.username,
    required this.displayName,
    required this.avatar,
    required this.joinedAt,
    required this.moderation,
    required this.isAdmin,
  });

  final String uid;
  final String username;
  final String displayName;
  final String avatar;
  final DateTime? joinedAt;
  final ModerationState moderation;
  final bool isAdmin;
}

@immutable
class AdminActionEntry {
  const AdminActionEntry({
    required this.id,
    required this.actorUid,
    required this.actorUsername,
    required this.targetUid,
    required this.targetUsername,
    required this.action,
    required this.reportId,
    required this.details,
    required this.createdAt,
  });

  final String id;
  final String actorUid;
  final String actorUsername;
  final String targetUid;
  final String targetUsername;
  final AdminActionType? action;
  final String reportId;
  final String details;
  final DateTime? createdAt;

  static AdminActionEntry fromMap(
    String id,
    Map<String, Object?> data,
  ) => AdminActionEntry(
    id: id,
    actorUid: _asString(data['actorUid']),
    actorUsername: _asString(data['actorUsername']),
    targetUid: _asString(data['targetUid']),
    targetUsername: _asString(data['targetUsername']),
    action: AdminActionType.fromWire(data['action']),
    reportId: _asString(data['reportId']),
    details: _asString(data['details']),
    createdAt: _parseDate(data['createdAt']),
  );
}

@immutable
class UsernameLookup {
  const UsernameLookup({required this.found, this.uid});

  const UsernameLookup.none() : found = false, uid = null;

  final bool found;
  final String? uid;
}

/// One report plus the history of its status, kept in the report document.
@immutable
class ReportHistoryEntry {
  const ReportHistoryEntry({
    required this.status,
    required this.at,
    required this.by,
  });

  final String status;
  final DateTime? at;
  final String by;
}

int _auditCount(Object? value) => value is num ? value.toInt() : 0;

int adminCountOf(Object? value) => _auditCount(value);
