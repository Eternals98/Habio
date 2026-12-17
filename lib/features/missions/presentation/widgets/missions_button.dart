import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:per_habit/features/missions/presentation/controllers/missions_provider.dart';

/// Abre las misiones y dice cuántos premios hay por recoger.
class MissionsButton extends ConsumerWidget {
  const MissionsButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final missions = ref.watch(missionsProvider).valueOrNull ?? const [];
    final count = missions.where((m) => m.canClaim).length;

    return TextButton.icon(
      onPressed: () => context.push('/missions'),
      icon: Badge(
        isLabelVisible: count > 0,
        label: Text(
          '$count',
          semanticsLabel:
              count == 1
                  ? '1 premio por recoger'
                  : '$count premios por recoger',
        ),
        child: const Icon(Icons.flag),
      ),
      label: const Text('Misiones'),
    );
  }
}
