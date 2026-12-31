import 'package:anilord/core/startup/startup_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Keeps the backend readiness stream alive for the whole app lifetime, so a
/// failed or slow Firebase start keeps being retried in the background even
/// while no feature is currently watching it.
class BackendReadinessKeeper extends ConsumerWidget {
  const BackendReadinessKeeper({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(backendReadyProvider);
    return const SizedBox.shrink();
  }
}
