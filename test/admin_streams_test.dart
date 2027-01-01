import 'dart:async';

import 'package:anilord/features/admin/data/admin_providers.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a quiet live stream stays healthy after its first answer', () async {
    final StreamController<int> source = StreamController<int>();
    final List<int> events = <int>[];
    final List<Object> errors = <Object>[];
    final StreamSubscription<int> sub = timeoutFirstEvent(
      source.stream,
      const Duration(milliseconds: 80),
    ).listen(events.add, onError: errors.add);

    source.add(1);
    await Future<void>.delayed(const Duration(milliseconds: 200));
    source.add(2);
    await Future<void>.delayed(const Duration(milliseconds: 20));

    expect(events, <int>[1, 2]);
    expect(errors, isEmpty);

    await sub.cancel();
    await source.close();
  });

  test('a stream with no first answer reports a timeout', () async {
    final StreamController<int> source = StreamController<int>();
    Object? error;
    timeoutFirstEvent(
      source.stream,
      const Duration(milliseconds: 40),
    ).listen((int _) {}, onError: (Object e) => error = e);
    await Future<void>.delayed(const Duration(milliseconds: 100));
    expect(error, isA<TimeoutException>());
    await source.close();
  });
}
