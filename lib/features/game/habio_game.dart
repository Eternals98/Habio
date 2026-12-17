import 'dart:async';

import 'package:flame/game.dart';
import 'package:per_habit/features/game/components/game_background.dart';
import 'package:per_habit/features/game/components/game_components.dart';
import 'package:per_habit/features/habit/domain/entities/habit.dart';

class HabioGame extends FlameGame {
  final String roomId;
  final List<Habit> initialHabits;

  /// Con `markedAt`, el guardado es por marcar el hábito en ese momento.
  final void Function(Habit habit, {DateTime? markedAt, bool diedAtOnly})?
  onSaveProgress;

  /// Recibe el id de la misión que se acaba de hacer en la sala.
  final void Function(String id)? onMission;
  final void Function(HabitPetComponent pet)? onDeadPetTap;

  HabioGame({
    required this.roomId,
    this.initialHabits = const [],
    this.onSaveProgress,
    this.onMission,
    this.onDeadPetTap,
  });

  late List<Habit> _habits = initialHabits;
  final Map<String, HabitPetComponent> _pets = {};

  late double groundY;

  @override
  Future<void> onLoad() async {
    await super.onLoad();

    add(GameBackground());

    groundY = size.y * 0.7;

    _syncPets();
  }

  /// Crea, actualiza y quita mascotas para reflejar la lista de hábitos.
  void syncHabits(List<Habit> habits) {
    _habits = habits;
    if (isLoaded) _syncPets();
  }

  void _syncPets() {
    final ids = _habits.map((h) => h.id).toSet();
    _pets.removeWhere((id, pet) {
      if (ids.contains(id)) return false;
      pet.removeFromParent();
      return true;
    });

    for (final h in _habits) {
      final pet = _pets[h.id];
      if (pet != null) {
        pet.updateHabit(h);
        continue;
      }
      add(
        _pets[h.id] = HabitPetComponent.fromHabit(h, groundY)
          ..position = Vector2(80 + 120.0 * _pets.length, groundY),
      );
    }
  }
}
