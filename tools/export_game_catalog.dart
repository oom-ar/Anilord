// Exports the game catalog to build/game_catalog.json.
// Run: dart run tools/export_game_catalog.dart
// Then upload it with tools/upload_game_catalog.mjs.
import 'dart:convert';
import 'dart:io';

import 'package:anilord/features/game/domain/game_catalog.dart';

void main() {
  final DateTime now = DateTime.now().toUtc();
  final Map<String, Object?> out = <String, Object?>{
    'tasks': exportTasksCatalog(),
    'shop': exportShopCatalog(now),
    'config': <String, Object?>{
      'maxDailyEarn': 3000,
      'badges': <String, bool>{
        for (final GameBadgeDef badge in kGameBadges) badge.id: true,
      },
    },
  };
  final File file = File('build/game_catalog.json');
  file.parent.createSync(recursive: true);
  file.writeAsStringSync(const JsonEncoder.withIndent('  ').convert(out));
  stdout.writeln(
    'Wrote ${file.path}: ${kTasks.length} tasks, '
    '${kShopItems.length} shop items, ${kGameBadges.length} badges.',
  );
}
