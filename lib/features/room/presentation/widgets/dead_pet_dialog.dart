import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:per_habit/features/game/components/game_components.dart';
import 'package:per_habit/features/game/components/pet/pet_tracker.dart';
import 'package:per_habit/features/user/presentation/controllers/user_provider.dart';

/// Explica por qué murió la mascota y cómo revivirla.
class DeadPetDialog extends ConsumerStatefulWidget {
  final HabitPetComponent pet;
  final Future<void> Function() onUseCroqueta;
  final VoidCallback onRescued;

  const DeadPetDialog({
    super.key,
    required this.pet,
    required this.onUseCroqueta,
    required this.onRescued,
  });

  @override
  ConsumerState<DeadPetDialog> createState() => _DeadPetDialogState();
}

class _DeadPetDialogState extends ConsumerState<DeadPetDialog> {
  bool _using = false;

  /// Solo cierra este diálogo: un segundo toque no debe cerrar la sala.
  void _close() {
    if (mounted && ModalRoute.of(context)!.isCurrent) Navigator.pop(context);
  }

  Future<void> _useCroqueta() async {
    if (_using) return;
    setState(() => _using = true);
    await widget.onUseCroqueta();
    _close();
  }

  void _markRescue() {
    if (widget.pet.markRescue()) widget.onRescued();
    if (widget.pet.period.isDead) {
      setState(() {});
    } else {
      _close();
    }
  }

  @override
  Widget build(BuildContext context) {
    final croquetas = ref.watch(croquetasProvider);
    final count = croquetas.when<int?>(
      data: (n) => n,
      loading: () => null,
      error: (_, __) => null,
    );
    final period = widget.pet.period;
    final now = DateTime.now();
    final hasCroquetas = count != null && count > 0;
    final showRescue = count == 0 || period.isRescueActive(now);
    final canMark = period.canMarkRescue(now);

    return AlertDialog(
      scrollable: true,
      title: Text(widget.pet.name),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Murió tras ${PeriodTracker.maxFails} periodos sin cumplir.',
          ),
          const SizedBox(height: 8),
          croquetas.when(
            data: (n) => Text('Croquetas especiales: $n'),
            loading:
                () => const CircularProgressIndicator(
                  semanticsLabel: 'Cargando croquetas',
                ),
            error:
                (_, __) =>
                    const Text('No se pudo leer cuántas croquetas tienes.'),
          ),
          if (hasCroquetas) const Text('Usa una para revivirla.'),
          if (showRescue) ...[
            const SizedBox(height: 8),
            const Text(
              'Misión de rescate: cumple el hábito y márcalo '
              '${PeriodTracker.rescueGoal} días seguidos para revivirla.',
            ),
            Text(
              'Día ${period.rescueDayOn(now)} de ${PeriodTracker.rescueGoal}',
            ),
            if (!canMark) const Text('Vuelve mañana'),
          ],
        ],
      ),
      actions: [
        TextButton(onPressed: _close, child: const Text('Cerrar')),
        if (showRescue)
          ElevatedButton(
            onPressed: _using || !canMark ? null : _markRescue,
            child: const Text('Marcar hoy'),
          ),
        if (hasCroquetas)
          ElevatedButton(
            onPressed: _using ? null : _useCroqueta,
            child: Text(_using ? 'Usando…' : 'Usar croqueta'),
          ),
      ],
    );
  }
}
