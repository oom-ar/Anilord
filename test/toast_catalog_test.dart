import 'dart:convert';
import 'dart:io';

import 'package:anilord/core/l10n/generated/app_localizations.dart';
import 'package:anilord/core/widgets/toast_messages.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Copy style limits agreed for every toast: short, calm, one or two lines.
const int _maxWords = 7;
const int _maxChars = 44;

final RegExp _emoji = RegExp(
  r'[\u{1F300}-\u{1FAFF}\u{2600}-\u{27BF}]',
  unicode: true,
);
const List<String> _forbidden = <String>[
  'http',
  'www.',
  'catalogue',
  'cartoon-sp',
  'exception',
  'firebase',
  'firestore',
  'stacktrace',
  'تم بنجاح',
  'الرجاء',
  'please',
];

String _catalogKey(ToastKey key) {
  final String name = key.name;
  return 'toast${name[0].toUpperCase()}${name.substring(1)}';
}

void _checkCopy(String where, String locale, String text) {
  expect(text.trim(), isNotEmpty, reason: '$where [$locale] is empty');
  expect(
    text.endsWith('.') || text.endsWith('!') || text.endsWith('؟'),
    isFalse,
    reason: '$where [$locale] ends with punctuation: "$text"',
  );
  expect(
    text.contains('!') || text.contains('！'),
    isFalse,
    reason: '$where [$locale] contains an exclamation mark: "$text"',
  );
  expect(
    _emoji.hasMatch(text),
    isFalse,
    reason: '$where [$locale] contains an emoji: "$text"',
  );
  final String lower = text.toLowerCase();
  for (final String word in _forbidden) {
    expect(
      lower.contains(word),
      isFalse,
      reason: '$where [$locale] contains "$word": "$text"',
    );
  }
  expect(
    text.length,
    lessThanOrEqualTo(_maxChars),
    reason: '$where [$locale] is too long (${text.length}): "$text"',
  );
  final int words = text
      .trim()
      .split(RegExp(r'\s+'))
      .where((String part) => part.isNotEmpty)
      .length;
  expect(
    words,
    lessThanOrEqualTo(_maxWords),
    reason: '$where [$locale] has $words words: "$text"',
  );
}

void main() {
  final Map<String, dynamic> ar =
      jsonDecode(File('lib/core/l10n/app_ar.arb').readAsStringSync())
          as Map<String, dynamic>;
  final Map<String, dynamic> en =
      jsonDecode(File('lib/core/l10n/app_en.arb').readAsStringSync())
          as Map<String, dynamic>;

  test('every toast catalog key exists in both languages and is in style', () {
    final AppLocalizations arL10n = lookupAppLocalizations(const Locale('ar'));
    final AppLocalizations enL10n = lookupAppLocalizations(const Locale('en'));
    for (final ToastKey key in ToastKey.values) {
      final String arbKey = _catalogKey(key);
      expect(ar.containsKey(arbKey), isTrue, reason: 'missing ar $arbKey');
      expect(en.containsKey(arbKey), isTrue, reason: 'missing en $arbKey');
      final ToastMessage message = ToastMessage(key, arg: '5');
      final String arText = toastMessageText(arL10n, message);
      final String enText = toastMessageText(enL10n, message);
      _checkCopy(arbKey, 'ar', arText);
      _checkCopy(arbKey, 'en', enText);
      expect(arText.contains('{'), isFalse, reason: 'unfilled $arbKey');
      expect(enText.contains('{'), isFalse, reason: 'unfilled $arbKey');
    }
  });

  test('no stray toast key exists outside the catalog', () {
    final Set<String> expected = ToastKey.values
        .map(_catalogKey)
        .toSet();
    for (final Map<String, dynamic> catalog in <Map<String, dynamic>>[ar, en]) {
      final Iterable<String> actual = catalog.keys.where(
        (String key) => key.startsWith('toast') && !key.startsWith('toast@'),
      );
      for (final String key in actual) {
        expect(
          expected.contains(key),
          isTrue,
          reason: '$key is not in ToastKey; add it or remove it',
        );
      }
    }
  });

  test('action labels are short and clean', () {
    final AppLocalizations arL10n = lookupAppLocalizations(const Locale('ar'));
    final AppLocalizations enL10n = lookupAppLocalizations(const Locale('en'));
    for (final ToastAction action in ToastAction.values) {
      _checkCopy('action ${action.name}', 'ar', toastActionText(arL10n, action));
      _checkCopy('action ${action.name}', 'en', toastActionText(enL10n, action));
    }
  });
}
