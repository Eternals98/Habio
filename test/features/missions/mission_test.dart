import 'package:flutter_test/flutter_test.dart';
import 'package:per_habit/features/habit/domain/entities/habit.dart';
import 'package:per_habit/features/missions/domain/mission.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../habit/fake_habit_datasource.dart';

void main() {
  List<String> ids(DateTime day) => [for (final m in dailyMissions(day)) m.id];

  group('rotación', () {
    const groups = [
      {'mark', 'goal'},
      {'all', 'early', 'streak'},
      {'wheel', 'visit', 'carry', 'pet'},
    ];

    test(
      '400 días con una de cada grupo y sin repetir la del día anterior',
      () {
        final seen = <String>{};
        for (var i = 0; i < 400; i++) {
          final today = ids(DateTime(2026, 12, 1 + i));
          expect(today, hasLength(3));
          for (var g = 0; g < 3; g++) {
            expect(groups[g], contains(today[g]));
          }
          expect(ids(DateTime(2026, 12, i)), isNot(anyElement(isIn(today))));
          seen.addAll(today);
        }
        expect(seen, groups.expand((g) => g).toSet());
      },
    );

    test('avanza un día exacto al cambiar de mes, de año y en bisiesto', () {
      for (final (last, first) in [
        (DateTime(2026, 4, 30, 23, 59), DateTime(2026, 5, 1)),
        (DateTime(2026, 12, 31, 23, 59), DateTime(2027, 1, 1)),
        (DateTime(2028, 2, 29, 23, 59), DateTime(2028, 3, 1)),
        (DateTime(2025, 12, 31, 23, 59), DateTime(2026, 1, 1)),
      ]) {
        for (var g = 0; g < 3; g++) {
          final group = groups[g].toList();
          final before = group.indexOf(ids(last)[g]);
          expect(ids(first)[g], group[(before + 1) % group.length]);
        }
        expect(missionDayDoc(last), isNot(missionDayDoc(first)));
      }
    });

    test('el cambio de hora no salta ni repite un día', () {
      tzdata.initializeTimeZones();
      final ny = tz.getLocation('America/New_York');
      for (final (month, day) in [(3, 8), (11, 1)]) {
        final start = tz.TZDateTime(ny, 2026, month, day);
        final end = tz.TZDateTime(ny, 2026, month, day, 23, 59);
        final next = tz.TZDateTime(ny, 2026, month, day + 1);
        expect(ids(start), ids(end));
        expect(ids(start), ids(DateTime(2026, month, day)));
        expect(ids(next), ids(DateTime(2026, month, day + 1)));
        expect(missionDayDoc(start), missionDayDoc(end));
      }
    });
  });

  test('la semana va de lunes a domingo, también al cruzar el año', () {
    expect(missionWeekDoc(DateTime(2026, 12, 28)), 'week_2026-12-28');
    expect(missionWeekDoc(DateTime(2027, 1, 3, 23, 59)), 'week_2026-12-28');
    expect(missionWeekDoc(DateTime(2027, 1, 4)), 'week_2027-01-04');
    expect(missionDayDoc(DateTime(2027, 1, 3, 23, 59)), 'day_2027-01-03');
  });

  group('al marcar', () {
    final morning = DateTime(2026, 12, 17, 11, 59);
    final noon = DateTime(2026, 12, 17, 12);

    test('una marca parcial solo cuenta como marca', () {
      final habit = testHabit(progress: 1, frequencyCount: 2, streak: 9);
      expect(missionsOfMark(habit, morning), ['mark']);
    });

    test('early vale a las 11:59 y no a las 12:00', () {
      final habit = testHabit(progress: 1);
      expect(missionsOfMark(habit, morning), ['mark', 'goal', 'early']);
      expect(missionsOfMark(habit, noon), ['mark', 'goal']);
    });

    test('streak pide una racha de 3', () {
      expect(
        missionsOfMark(testHabit(progress: 1, streak: 2), noon),
        isNot(contains('streak')),
      );
      expect(
        missionsOfMark(testHabit(progress: 1, streak: 3), noon),
        contains('streak'),
      );
    });
  });

  group('all', () {
    final now = DateTime(2026, 12, 17, 9);
    Habit habit(int progress, {int fails = 0, String start = '2026-12-17'}) =>
        testHabit(
          progress: progress,
          failCount: fails,
          periodStart: start,
          diedAt: fails == 3 ? now : null,
        );
    final weekly = habit(
      0,
      start: '2026-12-14',
    ).copyWith(frequencyPeriod: 'week');

    for (final (name, habits, done) in [
      ('sin hábitos', <Habit>[], false),
      ('uno cumplido', [habit(1)], true),
      ('uno sin cumplir', [habit(0)], false),
      ('varios cumplidos', [habit(1), habit(1)], true),
      ('uno de varios sin cumplir', [habit(1), habit(0)], false),
      ('una muerta no cuenta', [habit(1), habit(0, fails: 3)], true),
      ('solo una muerta', [habit(0, fails: 3)], false),
      (
        'una que ya debería estar muerta no cuenta',
        [habit(1), habit(0, start: '2026-12-10')],
        true,
      ),
      ('uno semanal no cuenta', [habit(1), weekly], true),
      ('solo uno semanal', [weekly], false),
      ('cumplido ayer', [habit(1, start: '2026-12-16')], false),
      (
        'cumplido con el reloj adelantado',
        [habit(1, start: '2026-12-18')],
        false,
      ),
    ]) {
      test(name, () => expect(allDailyGoalsMet(habits, now), done));
    }
  });

  test('el avance semanal no pasa del total ni cuenta repetidos', () {
    final log = MissionLog.fromMap({
      'goalDays': ['a', 'b', 'b'],
      'dailyClaims': [for (var i = 0; i < 12; i++) '$i'],
    });
    final [days, claims] = [
      for (final m in weeklyMissions)
        MissionStatus(m, log, const [], DateTime(2026)),
    ];
    expect((days.progress, days.canClaim), (2, false));
    expect((claims.progress, claims.canClaim), (10, true));
  });
}
