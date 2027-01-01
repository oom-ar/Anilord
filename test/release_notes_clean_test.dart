import 'package:anilord/core/updates/update_logic.dart';
import 'package:anilord/features/settings/data/app_update_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const String hashA =
      'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa';
  const String hashB =
      'bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb';

  const String body = '''
## المميزات الجديدة
- عناصر المتجر تظهر الآن في ملفك العام
- مظهر جديد لصفحة التحميل

## التحسينات
- استلام النقاط يصبح فورياً

## الإصلاحات
- إصلاح عدم ظهور الإطار في التعليقات

## SHA-256

| APK | SHA-256 |
|---|---|
| `Anilord-v1.0.0-arm64-v8a.apk` | `$hashA` |
| `Anilord-v1.0.0-universal.apk` | `$hashB` |

## What's new
- Shop items now show on your public page

## Improvements
- Faster point claims

## Fixes
- Fixed missing frame in comments
''';

  test('release notes keep user text and drop every hash line', () {
    final ReleaseNotes notes = parseReleaseNotes(body);
    expect(notes.newItems, contains('عناصر المتجر تظهر الآن في ملفك العام'));
    expect(notes.newItems, contains('مظهر جديد لصفحة التحميل'));
    expect(notes.newItems, contains('استلام النقاط يصبح فورياً'));
    expect(notes.newItems, contains('Shop items now show on your public page'));
    expect(notes.newItems, contains('Faster point claims'));
    expect(notes.fixItems, contains('إصلاح عدم ظهور الإطار في التعليقات'));
    expect(notes.fixItems, contains('Fixed missing frame in comments'));
    for (final String line in <String>[...notes.newItems, ...notes.fixItems]) {
      expect(line.toLowerCase(), isNot(contains('sha')));
      expect(line, isNot(contains(hashA)));
      expect(line, isNot(contains(hashB)));
      expect(line, isNot(startsWith('|')));
    }
  });

  test('display notes and highlights never show hashes or tables', () {
    const AppRelease release = AppRelease(
      version: '1.0.0',
      notes: body,
      assets: <AppAsset>[],
    );
    expect(release.displayNotes, contains('المميزات الجديدة'));
    expect(release.displayNotes.toLowerCase(), isNot(contains('sha-256')));
    expect(release.displayNotes, isNot(contains(hashA)));
    expect(release.displayNotes, isNot(contains('| APK |')));
    for (final String line in release.highlights) {
      expect(line.toLowerCase(), isNot(contains('sha')));
      expect(line, isNot(contains(hashA)));
    }
    expect(release.highlights, isNotEmpty);
  });

  test('a legacy release with only a checksum table shows no technical rows', () {
    const AppRelease legacy = AppRelease(
      version: '0.6.0',
      notes: '## جديد\n- تحسينات عامة\n\nSHA-256 Anilord-v0.6.0.apk: $hashA\n',
      assets: <AppAsset>[],
    );
    expect(legacy.parsedNotes.newItems, <String>['تحسينات عامة']);
    expect(legacy.displayNotes.toLowerCase(), isNot(contains('sha-256')));
    expect(legacy.displayNotes, isNot(contains(hashA)));
    for (final String line in legacy.highlights) {
      expect(line.toLowerCase(), isNot(contains('sha')));
    }
  });
}
