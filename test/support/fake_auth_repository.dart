import 'dart:async';

import 'package:anilord/features/auth/domain/app_user.dart';
import 'package:anilord/features/auth/domain/auth_repository.dart';

/// A session stream with no backend behind it, so the whole app can be pumped
/// with Firebase missing. Only the members the app calls are implemented.
class FakeAuthRepository implements AuthRepository {
  FakeAuthRepository([StreamController<AppUser?>? controller])
    : controller = controller ?? StreamController<AppUser?>.broadcast();

  final StreamController<AppUser?> controller;
  final List<String> calls = <String>[];

  void emit(AppUser? user) => controller.add(user);

  @override
  Stream<AppUser?> authStateChanges() {
    calls.add('stream-opened');
    return controller.stream;
  }

  @override
  Future<void> clearLocalCaches() async {}

  @override
  Future<AppUser?> refreshProfile() async => null;

  @override
  Future<void> signOut() async {}

  @override
  Future<DateTime> fetchServerTime() async => DateTime.now().toUtc();

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError(
    '${invocation.memberName} is not used in this test',
  );
}
