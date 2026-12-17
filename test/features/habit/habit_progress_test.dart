import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:per_habit/features/habit/application/habit.services.dart';
import 'package:per_habit/features/habit/data/habit_repository_impl.dart';
import 'package:per_habit/features/habit/data/mappers/habit_mapper.dart';
import 'package:per_habit/features/habit/data/models/habit_model.dart';

import 'fake_habit_datasource.dart';

void main() {
  final habit = testHabit(
    progress: 1,
    streak: 2,
    failCount: 1,
    periodStart: '2026-03-10',
    rescueDays: 2,
    rescueLastDay: '2026-03-09',
  );

  test('guardar el progreso escribe solo sus 7 campos', () async {
    final datasource = FakeHabitDatasource();
    await HabitRepositoryImpl(datasource).updateProgress(habit);

    expect(datasource.fullWrites, isEmpty);
    final (habitId, roomId, fields) = datasource.progressWrites.single;
    expect((habitId, roomId), ('h1', 'sala'));
    expect(fields, {
      'progress': 1,
      'streak': 2,
      'lastCompletedDate': Timestamp.fromDate(DateTime(2024, 5, 6, 7)),
      'failCount': 1,
      'periodStart': '2026-03-10',
      'rescueDays': 2,
      'rescueLastDay': '2026-03-09',
    });
    expect(datasource.earnedBy, [null]);
  });

  test(
    'los campos nuevos sobreviven al documento y faltan en los antiguos',
    () {
      final map = HabitMapper.toModel(habit).toMap();
      final read = HabitMapper.toEntity(HabitModel.fromMap('h1', map));
      expect(read.failCount, 1);
      expect(read.periodStart, '2026-03-10');
      expect(read.rescueDays, 2);
      expect(read.rescueLastDay, '2026-03-09');

      map
        ..remove('failCount')
        ..remove('periodStart')
        ..remove('rescueDays')
        ..remove('rescueLastDay');
      final old = HabitModel.fromMap('h1', map);
      expect(old.failCount, 0);
      expect(old.periodStart, isNull);
      expect(old.rescueDays, 0);
      expect(old.rescueLastDay, isNull);
    },
  );

  test('los casos de uso conservan faltas, periodo y misión', () async {
    final datasource = FakeHabitDatasource();
    final repository = HabitRepositoryImpl(datasource);
    final levelUp = LevelUpHabitUseCase(repository);

    await ClearTempStatusUseCase(repository)(habit);
    await levelUp(
      habit: habit,
      rewardTable: const [],
      maxLevel: 10,
      isFirstUseOfPetType: false,
    );
    await AddExperienceToHabitUseCase(
      repository: repository,
      levelUpHabit: levelUp,
    )(
      habit: habit,
      xpGain: 1,
      xpToLevelUp: 100,
      rewardTable: const [],
      maxLevel: 10,
      isFirstUseOfPetType: false,
    );
    await UpdatePetStatusUseCase(repository)(habit, const []);

    expect(datasource.fullWrites, hasLength(4));
    expect(datasource.fullWrites.first.tempStatus, isNull);
    for (final saved in datasource.fullWrites) {
      expect(saved.failCount, 1);
      expect(saved.periodStart, '2026-03-10');
      expect(saved.streak, 2);
      expect(saved.rescueDays, 2);
      expect(saved.rescueLastDay, '2026-03-09');
    }
  });
}
