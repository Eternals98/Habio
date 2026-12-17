// lib/features/habit/data/habit_repository_impl.dart
import 'package:per_habit/features/habit/data/datasources/habit_datasource.dart';
import 'package:per_habit/features/habit/domain/entities/habit.dart';
import 'package:per_habit/features/habit/domain/reposotories/habit_repository.dart';
import 'package:per_habit/features/missions/domain/mission.dart';

import 'mappers/habit_mapper.dart';

class HabitRepositoryImpl implements HabitRepository {
  final HabitDatasource remoteDatasource;

  HabitRepositoryImpl(this.remoteDatasource);

  @override
  Future<void> createHabit(Habit habit) async {
    final model = HabitMapper.toModel(habit);
    await remoteDatasource.createHabit(model);
  }

  @override
  Future<void> updateHabit(Habit habit) async {
    final model = HabitMapper.toModel(habit);
    await remoteDatasource.updateHabit(model);
  }

  @override
  Future<void> updateProgress(
    Habit habit, {
    MissionsDone? missions,
    bool diedAtOnly = false,
  }) async {
    final model = HabitMapper.toModel(habit);
    await remoteDatasource.updateProgress(
      habit.id,
      habit.roomId,
      diedAtOnly ? model.toDiedAtMap() : model.toProgressMap(),
      missions: missions,
    );
  }

  @override
  Future<bool> useCroqueta(
    Habit habit,
    String uid,
    Habit? Function(Habit current) revive,
  ) {
    return remoteDatasource.useCroqueta(habit.id, habit.roomId, uid, (model) {
      final revived = revive(HabitMapper.toEntity(model));
      return revived == null
          ? null
          : HabitMapper.toModel(revived).toProgressMap();
    });
  }

  @override
  Future<bool> adoptPet(Habit habit, Habit? Function(Habit current) adopt) {
    return remoteDatasource.adoptPet(habit.id, habit.roomId, (model) {
      final adopted = adopt(HabitMapper.toEntity(model));
      return adopted == null
          ? null
          : HabitMapper.toModel(adopted).toAdoptionMap();
    });
  }

@override
  Future<void> deleteHabit(Habit habit) async {
    await remoteDatasource.deleteHabit(habit.id, habit.roomId);
  }

  @override
  Stream<List<Habit>> getHabitsByRoom(String roomId) {
    return remoteDatasource
        .getHabitsByRoom(roomId)
        .map((models) => models.map(HabitMapper.toEntity).toList());
  }
}
