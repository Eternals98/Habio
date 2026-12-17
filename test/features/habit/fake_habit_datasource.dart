import 'dart:async';

import 'package:per_habit/features/game/components/pet/pet_tracker.dart';
import 'package:per_habit/features/habit/data/datasources/habit_datasource.dart';
import 'package:per_habit/features/habit/data/mappers/habit_mapper.dart';
import 'package:per_habit/features/habit/data/models/habit_model.dart';
import 'package:per_habit/features/habit/domain/entities/habit.dart';

class FakeHabitDatasource implements HabitDatasource {
  final snapshots = StreamController<List<HabitModel>>.broadcast();
  final progressWrites = <(String, String, Map<String, dynamic>)>[];

  /// Quién gana una croqueta en cada guardado de [progressWrites].
  final earnedBy = <String?>[];
  final croquetaUses = <(String, Map<String, dynamic>?)>[];
  final fullWrites = <HabitModel>[];

  /// El hábito que ve la transacción al usar una croqueta.
  Habit? stored;

  /// Lo que tarda o falla el servidor en cada guardado de progreso.
  Future<void> Function() server = () async {};

  void emit(List<Habit> habits) =>
      snapshots.add(habits.map(HabitMapper.toModel).toList());

  @override
  Future<void> createHabit(HabitModel habit) async => fullWrites.add(habit);

  @override
  Future<void> updateHabit(HabitModel habit) async => fullWrites.add(habit);

  @override
  Future<void> updateProgress(
    String habitId,
    String roomId,
    Map<String, dynamic> fields, {
    String? earnedBy,
  }) {
    progressWrites.add((habitId, roomId, fields));
    this.earnedBy.add(earnedBy);
    return server();
  }

  @override
  Future<bool> useCroqueta(
    String habitId,
    String roomId,
    String uid,
    Map<String, dynamic>? Function(HabitModel current) revive,
  ) async {
    final fields = revive(HabitMapper.toModel(stored!));
    croquetaUses.add((uid, fields));
    await server();
    return fields != null;
  }

  @override
  Future<void> deleteHabit(String habitId, String roomId) async {}

  @override
  Stream<List<HabitModel>> getHabitsByRoom(String roomId) => snapshots.stream;
}

/// Primer día del periodo diario de hace [days] días.
String daysAgo(int days) {
  final now = DateTime.now();
  return PeriodTracker.periodStartOf(
    DateTime(now.year, now.month, now.day - days),
    'day',
  );
}

Habit testHabit({
  String id = 'h1',
  String name = 'Leer',
  int progress = 0,
  int streak = 0,
  int failCount = 0,
  int frequencyCount = 1,
  String? periodStart,
  int rescueDays = 0,
  String? rescueLastDay,
}) => Habit(
  id: id,
  name: name,
  petType: 'teddy',
  personalityId: 'carinoso',
  goal: frequencyCount,
  progress: progress,
  life: 70,
  points: 15,
  level: 4,
  experience: 33,
  baseStatus: 'sad',
  tempStatus: 'excited',
  streak: streak,
  lastCompletedDate: DateTime(2024, 5, 6, 7),
  failCount: failCount,
  periodStart: periodStart ?? daysAgo(0),
  rescueDays: rescueDays,
  rescueLastDay: rescueLastDay,
  roomId: 'sala',
  createdAt: DateTime(2024, 1, 2, 3),
  frequencyCount: frequencyCount,
  scheduleTimes: const ['08:00'],
  frequencyPeriod: 'day',
);
