import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:per_habit/core/config/models/pet_type_model.dart';
import 'package:per_habit/features/game/components/game_components.dart';
import 'package:per_habit/features/game/components/pet/pet_tracker.dart';
import 'package:per_habit/features/habit/presentation/controllers/habit_provider.dart';
import 'package:per_habit/features/habit/presentation/widgets/pet_type_selector.dart';
import 'package:per_habit/features/user/presentation/controllers/user_provider.dart';

/// Explica por qué murió la mascota y cómo revivirla o, pasado el plazo,
/// cómo adoptar otra.
class DeadPetDialog extends ConsumerStatefulWidget {
  final HabitPetComponent pet;
  final Future<void> Function() onUseCroqueta;
  final Future<void> Function(String petType) onAdopt;

  const DeadPetDialog({
    super.key,
    required this.pet,
    required this.onUseCroqueta,
    required this.onAdopt,
  });

  @override
  ConsumerState<DeadPetDialog> createState() => _DeadPetDialogState();
}

class _DeadPetDialogState extends ConsumerState<DeadPetDialog> {
  bool _busy = false;
  bool _choosing = false;
  PetTypeModel? _selected;

  /// Solo cierra este diálogo: un segundo toque no debe cerrar la sala.
  void _close() {
    if (mounted && ModalRoute.of(context)!.isCurrent) Navigator.pop(context);
  }

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    await action();
    _close();
  }

  static String _format(Duration left) {
    final minutes = left.inMinutes % 60;
    if (left.inHours > 0) return '${left.inHours} h $minutes min';
    return minutes > 0 ? '$minutes min' : 'menos de 1 min';
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final lost = widget.pet.period.isLost(now);
    final croquetas = ref.watch(croquetasProvider);
    final count = croquetas.when<int?>(
      data: (n) => n,
      loading: () => null,
      error: (_, __) => null,
    );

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
          if (lost) ...[
            const Text(
              'Se fue para siempre: pasaron las 24 horas para revivirla.',
            ),
            if (_choosing) ...[
              const SizedBox(height: 8),
              PetTypeSelector(
                selected: _selected,
                onSelected: (pet) => setState(() => _selected = pet),
                enabled: !_busy,
                allowedIds: ref.watch(allowedPetIdsProvider),
              ),
            ],
          ] else ...[
            Text(
              'Te quedan ${_format(widget.pet.period.reviveTimeLeft(now))} '
              'para revivirla.',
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
            if (count != null)
              Text(
                count > 0
                    ? 'Usa una para revivirla.'
                    : 'Para ganar una, cumple alguna meta en 5 días distintos '
                        'de la misma semana y recógela en Misiones.',
              ),
          ],
        ],
      ),
      actions: [
        TextButton(onPressed: _close, child: const Text('Cerrar')),
        if (lost && !_choosing)
          ElevatedButton(
            onPressed: () => setState(() => _choosing = true),
            child: const Text('Adoptar otra mascota'),
          )
        else if (lost)
          ElevatedButton(
            onPressed:
                _busy || _selected == null
                    ? null
                    : () => _run(() => widget.onAdopt(_selected!.id)),
            child: Text(_busy ? 'Adoptando…' : 'Adoptar'),
          )
        else if (count != null && count > 0)
          ElevatedButton(
            onPressed: _busy ? null : () => _run(widget.onUseCroqueta),
            child: Text(_busy ? 'Usando…' : 'Usar croqueta'),
          ),
      ],
    );
  }
}
