import 'package:flutter/foundation.dart';

/// Limits shared by the app and firestore.rules.
const int kPostTextMaxLength = 2000;
const int kPostPollOptionMaxLength = 80;
const int kPostCommentMaxLength = 300;
const int kPostImageMaxBytes = 500 * 1024;
const int kPostsPageSize = 10;
const int kCommentsPageSize = 20;

DateTime? parsePostDate(Object? value) {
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

String _stringOf(Object? value) => value is String ? value : '';

enum AdminPostType {
  text('text'),
  image('image'),
  poll('poll');

  const AdminPostType(this.wireValue);

  final String wireValue;

  static AdminPostType fromWire(Object? value) {
    for (final AdminPostType type in values) {
      if (type.wireValue == value) return type;
    }
    return AdminPostType.text;
  }
}

@immutable
class AdminPost {
  const AdminPost({
    required this.id,
    required this.authorUid,
    required this.authorUsername,
    required this.authorDisplayName,
    required this.authorAvatar,
    required this.type,
    required this.text,
    required this.pollOptions,
    required this.pollEndsAt,
    required this.pinned,
    required this.notifyUsers,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String authorUid;
  final String authorUsername;
  final String authorDisplayName;
  final String authorAvatar;
  final AdminPostType type;
  final String text;
  final List<String> pollOptions;
  final DateTime? pollEndsAt;
  final bool pinned;
  final bool notifyUsers;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  bool isPollEndedAt(DateTime now) {
    final DateTime? end = pollEndsAt;
    return type == AdminPostType.poll && end != null && !end.isAfter(now.toUtc());
  }

  AdminPost copyWith({bool? pinned}) => AdminPost(
    id: id,
    authorUid: authorUid,
    authorUsername: authorUsername,
    authorDisplayName: authorDisplayName,
    authorAvatar: authorAvatar,
    type: type,
    text: text,
    pollOptions: pollOptions,
    pollEndsAt: pollEndsAt,
    pinned: pinned ?? this.pinned,
    notifyUsers: notifyUsers,
    createdAt: createdAt,
    updatedAt: updatedAt,
  );

  static AdminPost fromMap(String id, Map<String, Object?> data) {
    final Object? rawOptions = data['pollOptions'];
    return AdminPost(
      id: id,
      authorUid: _stringOf(data['authorUid']),
      authorUsername: _stringOf(data['authorUsername']),
      authorDisplayName: _stringOf(data['authorDisplayName']),
      authorAvatar: _stringOf(data['authorAvatar']),
      type: AdminPostType.fromWire(data['type']),
      text: _stringOf(data['text']),
      pollOptions: <String>[
        if (rawOptions is List)
          for (final Object? item in rawOptions)
            if (item is String) item,
      ],
      pollEndsAt: parsePostDate(data['pollEndsAt']),
      pinned: data['pinned'] == true,
      notifyUsers: data['notifyUsers'] == true,
      createdAt: parsePostDate(data['createdAt']),
      updatedAt: parsePostDate(data['updatedAt']),
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
    'id': id,
    'authorUid': authorUid,
    'authorUsername': authorUsername,
    'authorDisplayName': authorDisplayName,
    'authorAvatar': authorAvatar,
    'type': type.wireValue,
    'text': text,
    'pollOptions': pollOptions,
    'pollEndsAt': pollEndsAt?.toUtc().toIso8601String(),
    'pinned': pinned,
    'notifyUsers': notifyUsers,
    'createdAt': createdAt?.toUtc().toIso8601String(),
    'updatedAt': updatedAt?.toUtc().toIso8601String(),
  };

  static AdminPost? fromJson(Object? value) {
    if (value is! Map) return null;
    final String id = _stringOf(value['id']);
    if (id.isEmpty) return null;
    return AdminPost(
      id: id,
      authorUid: _stringOf(value['authorUid']),
      authorUsername: _stringOf(value['authorUsername']),
      authorDisplayName: _stringOf(value['authorDisplayName']),
      authorAvatar: _stringOf(value['authorAvatar']),
      type: AdminPostType.fromWire(value['type']),
      text: _stringOf(value['text']),
      pollOptions: <String>[
        if (value['pollOptions'] is List)
          for (final Object? item in value['pollOptions'] as List)
            if (item is String) item,
      ],
      pollEndsAt: parsePostDate(value['pollEndsAt']),
      pinned: value['pinned'] == true,
      notifyUsers: value['notifyUsers'] == true,
      createdAt: parsePostDate(value['createdAt']),
      updatedAt: parsePostDate(value['updatedAt']),
    );
  }
}

@immutable
class PostComment {
  const PostComment({
    required this.id,
    required this.uid,
    required this.username,
    required this.displayName,
    required this.avatar,
    required this.text,
    required this.createdAt,
    this.avatarFrame = '',
    this.title = '',
    this.nameColor = '',
    this.commentSticker = '',
  });

  final String id;
  final String uid;
  final String username;
  final String displayName;
  final String avatar;
  final String text;
  final DateTime? createdAt;

  /// The author's equipped shop look captured when the comment was written.
  final String avatarFrame;
  final String title;
  final String nameColor;
  final String commentSticker;

  static PostComment fromMap(String id, Map<String, Object?> data) =>
      PostComment(
        id: id,
        uid: _stringOf(data['uid']),
        username: _stringOf(data['username']),
        displayName: _stringOf(data['displayName']),
        avatar: _stringOf(data['avatar']),
        text: _stringOf(data['text']),
        createdAt: parsePostDate(data['createdAt']),
        avatarFrame: _stringOf(data['avatarFrame']),
        title: _stringOf(data['title']),
        nameColor: _stringOf(data['nameColor']),
        commentSticker: _stringOf(data['commentSticker']),
      );

  Map<String, Object?> toJson() => <String, Object?>{
    'id': id,
    'uid': uid,
    'username': username,
    'displayName': displayName,
    'avatar': avatar,
    'text': text,
    'createdAt': createdAt?.toUtc().toIso8601String(),
    'avatarFrame': avatarFrame,
    'title': title,
    'nameColor': nameColor,
    'commentSticker': commentSticker,
  };

  static PostComment? fromJson(Object? value) {
    if (value is! Map) return null;
    final String id = _stringOf(value['id']);
    if (id.isEmpty) return null;
    return PostComment(
      id: id,
      uid: _stringOf(value['uid']),
      username: _stringOf(value['username']),
      displayName: _stringOf(value['displayName']),
      avatar: _stringOf(value['avatar']),
      text: _stringOf(value['text']),
      createdAt: parsePostDate(value['createdAt']),
    );
  }
}

@immutable
class PollResults {
  const PollResults({
    required this.counts,
    required this.myVote,
    required this.total,
  });

  final List<int> counts;
  final int? myVote;
  final int total;

  double share(int index) {
    if (total <= 0 || index < 0 || index >= counts.length) return 0;
    return counts[index] / total;
  }
}

@immutable
class LikeState {
  const LikeState({required this.count, required this.liked});

  final int count;
  final bool liked;
}
