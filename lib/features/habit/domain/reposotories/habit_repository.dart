import 'package:per_habit/features/habit/domain/entities/habit.dart';

abstract class HabitRepository {
  Future<void> createHabit(Habit habit);
  Future<void> updateHabit(Habit habit);
  /// Con [earnedBy], ese usuario gana una croqueta especial a la vez.
  /// Con [diedAtOnly] guarda solo la fecha de la muerte.
  Future<void> updateProgress(
    Habit habit, {
    String? earnedBy,
    bool diedAtOnly = false,
  });

  /// Gasta una croqueta de [uid] y guarda lo que devuelva [revive] con el
  /// hábito actual. Si devuelve null o no hay croquetas, no cambia nada.
  Future<bool> useCroqueta(
    Habit habit,
    String uid,
    Habit? Function(Habit current) revive,
  );

  /// Guarda la mascota nueva que devuelva [adopt] con el hábito actual. Si
  /// devuelve null, no cambia nada.
  Future<bool> adoptPet(Habit habit, Habit? Function(Habit current) adopt);
  Future<void> deleteHabit(Habit habit);
  Stream<List<Habit>> getHabitsByRoom(String roomId);
}
