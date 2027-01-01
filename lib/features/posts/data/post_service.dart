import 'dart:async';
import 'dart:convert';
import 'package:anilord/core/constants/storage_keys.dart';
import 'package:anilord/core/startup/backend.dart';
import 'package:anilord/features/admin/domain/admin_models.dart';
import 'package:anilord/features/auth/domain/app_user.dart';
import 'package:anilord/features/game/data/game_service.dart';
import 'package:anilord/features/posts/domain/post_models.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A rejected comment write: either the 30 second cooldown or a comment block.
class CommentRejectedException implements Exception {
  const CommentRejectedException(this.code);
  final String code;
}

/// One page of admin posts, newest first per author with the pinned post on
/// top. [cursor] is null when the page came from the local cache.
class PostPage {
  const PostPage({
    required this.posts,
    required this.cursor,
    required this.hasMore,
    required this.fromCache,
  });

  final List<AdminPost> posts;
  final DocumentSnapshot<Map<String, dynamic>>? cursor;
  final bool hasMore;
  final bool fromCache;
}

class CommentsPage {
  const CommentsPage({
    required this.comments,
    required this.cursor,
    required this.hasMore,
    required this.fromCache,
  });

  final List<PostComment> comments;
  final DocumentSnapshot<Map<String, dynamic>>? cursor;
  final bool hasMore;
  final bool fromCache;
}

/// Firestore operations for admin posts, likes, polls and comments. Spark plan
/// only: images live as data URLs in a separate media document, counters use
/// aggregate count queries and every action is guarded by firestore.rules.
class PostService {
  PostService({
    FirebaseFirestore? firestore,
    SharedPreferences? prefs,
    DateTime Function()? clock,
  }) : _provided = firestore,
       // ignore: prefer_initializing_formals
       _prefs = prefs,
       _clock = clock ?? DateTime.now;

  /// Null means "use the ready backend when a method runs", so building the
  /// service never touches Firebase.
  final FirebaseFirestore? _provided;
  FirebaseFirestore get _firestore => _provided ?? Backend.firestore;
  SharedPreferences? _prefs;
  final DateTime Function() _clock;

  /// In-memory only image cache; the compressed pictures are too large to
  /// duplicate in preferences.
  final Map<String, String> _mediaMemory = <String, String>{};
  final Map<String, Future<String?>> _mediaInflight =
      <String, Future<String?>>{};

  CollectionReference<Map<String, dynamic>> get _posts =>
      _firestore.collection('adminPosts');

  CollectionReference<Map<String, dynamic>> get _audit =>
      _firestore.collection('adminActions');

  Future<SharedPreferences> _preferences() async =>
      _prefs ??= await SharedPreferences.getInstance();

  // ----------------------------------------------------------- posts paging

  String _postsCacheKey(String scopeKey) => '${StorageKeys.postsCache}.$scopeKey';

  Future<PostPage> loadPosts({
    required String scopeKey,
    String? authorUid,
    int limit = kPostsPageSize,
    DocumentSnapshot<Map<String, dynamic>>? cursor,
    bool forceRefresh = false,
  }) async {
    final bool firstPage = cursor == null;
    if (firstPage && !forceRefresh) {
      final PostPage? cached = await _readCachedPosts(scopeKey);
      if (cached != null) return cached;
    }
    try {
      Query<Map<String, dynamic>> query = _posts;
      if (authorUid != null) {
        query = query
            .where('authorUid', isEqualTo: authorUid)
            .orderBy('pinned', descending: true)
            .orderBy('createdAt', descending: true);
      } else {
        query = query.orderBy('createdAt', descending: true);
      }
      if (cursor != null) query = query.startAfterDocument(cursor);
      final QuerySnapshot<Map<String, dynamic>> snap = await query
          .limit(limit)
          .get();
      final List<AdminPost> posts = <AdminPost>[
        for (final QueryDocumentSnapshot<Map<String, dynamic>> doc
            in snap.docs)
          AdminPost.fromMap(doc.id, doc.data()),
      ];
      if (firstPage) await _writeCachedPosts(scopeKey, posts);
      return PostPage(
        posts: posts,
        cursor: snap.docs.isEmpty ? cursor : snap.docs.last,
        hasMore: snap.docs.length == limit,
        fromCache: false,
      );
    } on Object {
      if (firstPage && !forceRefresh) {
        final PostPage? cached = await _readCachedPosts(scopeKey);
        if (cached != null) return cached;
      }
      rethrow;
    }
  }

  Future<PostPage?> _readCachedPosts(String scopeKey) async {
    try {
      final SharedPreferences prefs = await _preferences();
      final String? raw = prefs.getString(_postsCacheKey(scopeKey));
      if (raw == null) return null;
      final Object? decoded = jsonDecode(raw);
      if (decoded is! Map) return null;
      final Object? list = decoded['posts'];
      if (list is! List) return null;
      final List<AdminPost> posts = <AdminPost>[
        for (final Object? item in list)
          if (AdminPost.fromJson(item) case final AdminPost post) post,
      ];
      if (posts.isEmpty) return null;
      return PostPage(
        posts: posts,
        cursor: null,
        hasMore: posts.length >= kPostsPageSize,
        fromCache: true,
      );
    } on Object {
      return null;
    }
  }

  Future<void> _writeCachedPosts(String scopeKey, List<AdminPost> posts) async {
    try {
      final SharedPreferences prefs = await _preferences();
      await prefs.setString(
        _postsCacheKey(scopeKey),
        jsonEncode(<String, Object?>{
          'fetchedAt': _clock().toUtc().millisecondsSinceEpoch,
          'posts': <Object?>[for (final AdminPost post in posts) post.toJson()],
        }),
      );
    } on Object {
      // A full or broken cache never blocks the network result.
    }
  }

  // ------------------------------------------------------------ post media

  Future<String?> loadMedia(String postId) {
    final String? cached = _mediaMemory[postId];
    if (cached != null) return Future<String?>.value(cached);
    final Future<String?>? pending = _mediaInflight[postId];
    if (pending != null) return pending;
    final Future<String?> future = _fetchMedia(postId);
    _mediaInflight[postId] = future;
    return future.whenComplete(() => _mediaInflight.remove(postId));
  }

  Future<String?> _fetchMedia(String postId) async {
    try {
      final DocumentSnapshot<Map<String, dynamic>> snap = await _posts
          .doc(postId)
          .collection('media')
          .doc('main')
          .get();
      final Object? data = snap.data()?['data'];
      if (!snap.exists || data is! String || data.isEmpty) return null;
      _rememberMedia(postId, data);
      return data;
    } on Object {
      return null;
    }
  }

  void _rememberMedia(String postId, String data) {
    if (_mediaMemory.length >= 30 && !_mediaMemory.containsKey(postId)) {
      _mediaMemory.remove(_mediaMemory.keys.first);
    }
    _mediaMemory[postId] = data;
  }

  // ------------------------------------------------------- create / update

  Future<Map<String, String>> _authorIdentity(AppUser actor) async {
    String username = (actor.username ?? '').trim();
    String displayName = actor.displayName.trim();
    String avatar = '';
    try {
      final DocumentSnapshot<Map<String, dynamic>> snap = await _firestore
          .collection('publicProfiles')
          .doc(actor.id)
          .get();
      final Map<String, dynamic>? data = snap.data();
      if (data != null) {
        final Object? u = data['username'];
        final Object? d = data['displayName'];
        final Object? a = data['avatar'];
        if (u is String && u.isNotEmpty) username = u;
        if (d is String && d.trim().isNotEmpty) displayName = d.trim();
        if (a is String) avatar = a;
      }
    } on Object {
      // Fall back to the account fields; rules still check the final shape.
    }
    if (username.isEmpty) username = 'admin';
    if (username.length > 20) username = username.substring(0, 20);
    if (displayName.isEmpty) displayName = username;
    if (displayName.length > 60) displayName = displayName.substring(0, 60);
    return <String, String>{
      'username': username,
      'displayName': displayName,
      'avatar': avatar,
      'avatarFrame': '',
      'title': '',
      'nameColor': '',
      'commentSticker': '',
    };
  }

  /// The author's equipped shop look, captured with the comment so every
  /// viewer sees the same frame, title, name colour and comment sticker.
  Future<Map<String, String>> _commentCosmetics(String uid) async {
    try {
      final DocumentSnapshot<Map<String, dynamic>> snap = await _firestore
          .doc('users/$uid/gameProfile/main')
          .get();
      final Map<String, dynamic>? data = snap.data();
      if (data == null) return const <String, String>{};
      String read(String key) => data[key] is String ? data[key] as String : '';
      return <String, String>{
        'avatarFrame': read('avatarFrame'),
        'title': read('title'),
        'nameColor': read('nameColor'),
        'commentSticker': read('commentSticker'),
      };
    } on Object {
      return const <String, String>{};
    }
  }

  void _addAudit(
    WriteBatch batch, {
    required AppUser actor,
    required String targetUid,
    required String targetUsername,
    required AdminActionType action,
    required String details,
  }) {
    final String clipped = details.length > kAdminAuditDetailsMaxLength
        ? details.substring(0, kAdminAuditDetailsMaxLength)
        : details;
    batch.set(_audit.doc(), <String, Object?>{
      'actorUid': actor.id,
      'actorUsername': actor.username ?? '',
      'targetUid': targetUid,
      'targetUsername': targetUsername.length > 20
          ? targetUsername.substring(0, 20)
          : targetUsername,
      'action': action.wireValue,
      'reportId': '',
      'details': clipped,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  String _snippet(String text) {
    final String clean = text.trim().replaceAll(RegExp(r'\s+'), ' ');
    return clean.length > 80 ? clean.substring(0, 80) : clean;
  }

  List<String> _cleanOptions(AdminPostType type, List<String> options) =>
      type == AdminPostType.poll
      ? <String>[for (final String o in options) o.trim()]
      : const <String>[];

  Future<void> createPost({
    required AppUser actor,
    required AdminPostType type,
    required String text,
    required List<String> pollOptions,
    required DateTime? pollEndsAt,
    required bool notifyUsers,
    String? imageDataUrl,
  }) async {
    final Map<String, String> identity = await _authorIdentity(actor);
    final DocumentReference<Map<String, dynamic>> postRef = _posts.doc();
    final WriteBatch batch = _firestore.batch();
    batch.set(postRef, <String, Object?>{
      'authorUid': actor.id,
      'authorUsername': identity['username'],
      'authorDisplayName': identity['displayName'],
      'authorAvatar': identity['avatar'],
      'type': type.wireValue,
      'text': text.trim(),
      'pollOptions': _cleanOptions(type, pollOptions),
      'pollEndsAt': type == AdminPostType.poll && pollEndsAt != null
          ? Timestamp.fromDate(pollEndsAt.toUtc())
          : null,
      'pinned': false,
      'notifyUsers': notifyUsers,
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
      'schemaVersion': 1,
    });
    if (type == AdminPostType.image && imageDataUrl != null) {
      batch.set(postRef.collection('media').doc('main'), <String, Object?>{
        'data': imageDataUrl,
        'updatedAt': FieldValue.serverTimestamp(),
      });
      _rememberMedia(postRef.id, imageDataUrl);
    }
    _addAudit(
      batch,
      actor: actor,
      targetUid: postRef.id,
      targetUsername: identity['username'] ?? '',
      action: AdminActionType.createPost,
      details: '${type.wireValue}${notifyUsers ? ' notify' : ''} ${_snippet(text)}',
    );
    await batch.commit();
  }

  Future<void> updatePost({
    required AppUser actor,
    required AdminPost post,
    required AdminPostType type,
    required String text,
    required List<String> pollOptions,
    required DateTime? pollEndsAt,
    String? imageDataUrl,
    bool removeImage = false,
  }) async {
    final Map<String, String> identity = await _authorIdentity(actor);
    final WriteBatch batch = _firestore.batch();
    batch.update(_posts.doc(post.id), <String, Object?>{
      'authorUsername': identity['username'],
      'authorDisplayName': identity['displayName'],
      'authorAvatar': identity['avatar'],
      'type': type.wireValue,
      'text': text.trim(),
      'pollOptions': _cleanOptions(type, pollOptions),
      'pollEndsAt': type == AdminPostType.poll && pollEndsAt != null
          ? Timestamp.fromDate(pollEndsAt.toUtc())
          : null,
      'updatedAt': FieldValue.serverTimestamp(),
    });
    final DocumentReference<Map<String, dynamic>> mediaRef = _posts
        .doc(post.id)
        .collection('media')
        .doc('main');
    if (type == AdminPostType.image && imageDataUrl != null) {
      batch.set(mediaRef, <String, Object?>{
        'data': imageDataUrl,
        'updatedAt': FieldValue.serverTimestamp(),
      });
      _rememberMedia(post.id, imageDataUrl);
    } else if (removeImage || type != AdminPostType.image) {
      batch.delete(mediaRef);
      _mediaMemory.remove(post.id);
    }
    _addAudit(
      batch,
      actor: actor,
      targetUid: post.id,
      targetUsername: post.authorUsername,
      action: AdminActionType.updatePost,
      details: '${type.wireValue} ${_snippet(text)}',
    );
    await batch.commit();
  }

  Future<void> deletePost({
    required AppUser actor,
    required AdminPost post,
  }) async {
    final WriteBatch batch = _firestore.batch();
    batch.delete(_posts.doc(post.id).collection('media').doc('main'));
    batch.delete(_posts.doc(post.id));
    _addAudit(
      batch,
      actor: actor,
      targetUid: post.id,
      targetUsername: post.authorUsername,
      action: AdminActionType.deletePost,
      details: _snippet(post.text),
    );
    await batch.commit();
    _mediaMemory.remove(post.id);
  }

  Future<void> setPinned({
    required AppUser actor,
    required AdminPost post,
    required bool pinned,
  }) async {
    final WriteBatch batch = _firestore.batch();
    if (pinned) {
      final QuerySnapshot<Map<String, dynamic>> currentPinned = await _posts
          .where('authorUid', isEqualTo: actor.id)
          .where('pinned', isEqualTo: true)
          .limit(10)
          .get();
      for (final QueryDocumentSnapshot<Map<String, dynamic>> doc
          in currentPinned.docs) {
        if (doc.id == post.id) continue;
        batch.update(doc.reference, <String, Object?>{
          'pinned': false,
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }
    }
    batch.update(_posts.doc(post.id), <String, Object?>{
      'pinned': pinned,
      'updatedAt': FieldValue.serverTimestamp(),
    });
    _addAudit(
      batch,
      actor: actor,
      targetUid: post.id,
      targetUsername: post.authorUsername,
      action: pinned ? AdminActionType.pinPost : AdminActionType.unpinPost,
      details: _snippet(post.text),
    );
    await batch.commit();
  }

  // ------------------------------------------------------------ likes

  Future<LikeState> loadLikeState(String postId, String? viewerUid) async {
    final AggregateQuerySnapshot countSnap = await _posts
        .doc(postId)
        .collection('likes')
        .count()
        .get();
    bool liked = false;
    if (viewerUid != null && viewerUid.isNotEmpty) {
      try {
        final DocumentSnapshot<Map<String, dynamic>> mine = await _posts
            .doc(postId)
            .collection('likes')
            .doc(viewerUid)
            .get();
        liked = mine.exists;
      } on Object {
        liked = false;
      }
    }
    return LikeState(count: countSnap.count ?? 0, liked: liked);
  }

  Future<int> toggleLike({
    required String postId,
    required String uid,
    required bool currentlyLiked,
  }) async {
    final DocumentReference<Map<String, dynamic>> ref = _posts
        .doc(postId)
        .collection('likes')
        .doc(uid);
    if (currentlyLiked) {
      await ref.delete();
    } else {
      await ref.set(<String, Object?>{
        'uid': uid,
        'createdAt': FieldValue.serverTimestamp(),
      });
    }
    final AggregateQuerySnapshot countSnap = await _posts
        .doc(postId)
        .collection('likes')
        .count()
        .get();
    return countSnap.count ?? 0;
  }

  // ------------------------------------------------------------ polls

  Future<PollResults> loadPollResults({
    required String postId,
    required int optionCount,
    required String? viewerUid,
  }) async {
    final CollectionReference<Map<String, dynamic>> votes = _posts
        .doc(postId)
        .collection('votes');
    final List<int> counts = <int>[];
    for (int i = 0; i < optionCount; i++) {
      final AggregateQuerySnapshot snap = await votes
          .where('optionIndex', isEqualTo: i)
          .count()
          .get();
      counts.add(snap.count ?? 0);
    }
    int? mine;
    if (viewerUid != null && viewerUid.isNotEmpty) {
      try {
        final DocumentSnapshot<Map<String, dynamic>> vote = await votes
            .doc(viewerUid)
            .get();
        final Object? index = vote.data()?['optionIndex'];
        if (vote.exists && index is num) mine = index.toInt();
      } on Object {
        mine = null;
      }
    }
    int total = 0;
    for (final int c in counts) {
      total += c;
    }
    return PollResults(counts: counts, myVote: mine, total: total);
  }

  Future<void> castVote({
    required String postId,
    required String uid,
    required int optionIndex,
  }) async {
    await _posts.doc(postId).collection('votes').doc(uid).set(
      <String, Object?>{
        'uid': uid,
        'optionIndex': optionIndex,
        'createdAt': FieldValue.serverTimestamp(),
      },
    );
    unawaited(GameService().recordVote(uid, postId, optionIndex));
  }

  // ---------------------------------------------------------- comments

  String _commentsCacheKey(String postId) =>
      '${StorageKeys.postCommentsCachePrefix}$postId';

  Future<CommentsPage> loadComments(
    String postId, {
    DocumentSnapshot<Map<String, dynamic>>? cursor,
    int limit = kCommentsPageSize,
    bool forceRefresh = false,
  }) async {
    final bool firstPage = cursor == null;
    if (firstPage && !forceRefresh) {
      final CommentsPage? cached = await _readCachedComments(postId);
      if (cached != null) return cached;
    }
    try {
      Query<Map<String, dynamic>> query = _posts
          .doc(postId)
          .collection('comments')
          .orderBy('createdAt', descending: true);
      if (cursor != null) query = query.startAfterDocument(cursor);
      final QuerySnapshot<Map<String, dynamic>> snap = await query
          .limit(limit)
          .get();
      final List<PostComment> comments = <PostComment>[
        for (final QueryDocumentSnapshot<Map<String, dynamic>> doc
            in snap.docs)
          PostComment.fromMap(doc.id, doc.data()),
      ];
      if (firstPage) await _writeCachedComments(postId, comments);
      return CommentsPage(
        comments: comments,
        cursor: snap.docs.isEmpty ? cursor : snap.docs.last,
        hasMore: snap.docs.length == limit,
        fromCache: false,
      );
    } on Object {
      if (firstPage && !forceRefresh) {
        final CommentsPage? cached = await _readCachedComments(postId);
        if (cached != null) return cached;
      }
      rethrow;
    }
  }

  Future<CommentsPage?> _readCachedComments(String postId) async {
    try {
      final SharedPreferences prefs = await _preferences();
      final String? raw = prefs.getString(_commentsCacheKey(postId));
      if (raw == null) return null;
      final Object? decoded = jsonDecode(raw);
      if (decoded is! Map) return null;
      final Object? list = decoded['comments'];
      if (list is! List) return null;
      final List<PostComment> comments = <PostComment>[
        for (final Object? item in list)
          if (PostComment.fromJson(item) case final PostComment comment) comment,
      ];
      if (comments.isEmpty) return null;
      return CommentsPage(
        comments: comments,
        cursor: null,
        hasMore: comments.length >= kCommentsPageSize,
        fromCache: true,
      );
    } on Object {
      return null;
    }
  }

  Future<void> _writeCachedComments(
    String postId,
    List<PostComment> comments,
  ) async {
    try {
      final SharedPreferences prefs = await _preferences();
      await prefs.setString(
        _commentsCacheKey(postId),
        jsonEncode(<String, Object?>{
          'fetchedAt': _clock().toUtc().millisecondsSinceEpoch,
          'comments': <Object?>[
            for (final PostComment comment in comments) comment.toJson(),
          ],
        }),
      );
    } on Object {
      // Cache is best effort.
    }
  }

  Future<int> countComments(String postId) async {
    final AggregateQuerySnapshot snap = await _posts
        .doc(postId)
        .collection('comments')
        .count()
        .get();
    return snap.count ?? 0;
  }

  Future<void> addComment({
    required AppUser actor,
    required String postId,
    required String text,
  }) async {
    final Map<String, String> identity = await _authorIdentity(actor);
    final Map<String, String> cosmetics = await _commentCosmetics(actor.id);
    final DocumentReference<Map<String, dynamic>> commentRef = _posts
        .doc(postId)
        .collection('comments')
        .doc();
    final WriteBatch batch = _firestore.batch();
    batch.set(commentRef, <String, Object?>{
      'uid': actor.id,
      'username': identity['username'],
      'displayName': identity['displayName'],
      'avatar': identity['avatar'],
      'text': text.trim(),
      'avatarFrame': cosmetics['avatarFrame'] ?? '',
      'title': cosmetics['title'] ?? '',
      'nameColor': cosmetics['nameColor'] ?? '',
      'commentSticker': cosmetics['commentSticker'] ?? '',
      'createdAt': FieldValue.serverTimestamp(),
    });
    // The rules require this cooldown document in the same commit, so two
    // comments can never be less than 30 seconds apart.
    batch.set(_firestore.collection('commentCooldown').doc(actor.id), <String, Object?>{
      'uid': actor.id,
      'lastCommentAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
    try {
      await batch.commit();
    } on FirebaseException catch (error) {
      throw CommentRejectedException(error.code);
    }
    unawaited(GameService().recordComment(actor.id, postId, commentRef.id));
    try {
      final SharedPreferences prefs = await _preferences();
      await prefs.remove(_commentsCacheKey(postId));
    } on Object {
      // Ignore cache cleanup failure.
    }
  }

  Future<void> deleteComment({
    required AppUser actor,
    required String postId,
    required PostComment comment,
    bool asAdmin = false,
  }) async {
    final WriteBatch batch = _firestore.batch();
    batch.delete(_posts.doc(postId).collection('comments').doc(comment.id));
    if (asAdmin) {
      _addAudit(
        batch,
        actor: actor,
        targetUid: comment.uid,
        targetUsername: comment.username,
        action: AdminActionType.deleteComment,
        details: _snippet(comment.text),
      );
    }
    await batch.commit();
    try {
      final SharedPreferences prefs = await _preferences();
      await prefs.remove(_commentsCacheKey(postId));
    } on Object {
      // Ignore cache cleanup failure.
    }
  }
}
