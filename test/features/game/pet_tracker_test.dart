import 'package:flutter_test/flutter_test.dart';
import 'package:per_habit/features/game/components/pet/pet_tracker.dart';
import 'package:per_habit/features/habit/data/mappers/habit_mapper.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../habit/fake_habit_datasource.dart';

void main() {
  final today = DateTime(2026, 3, 10, 9);
  late PeriodTracker tracker;

  setUp(() {
    tracker = PeriodTracker(frequencyPeriod: 'day', frequencyCount: 2)
      ..initWith(today);
  });

  PeriodTracker weekly({String? periodStart}) => PeriodTracker(
    frequencyPeriod: 'week',
    frequencyCount: 1,
    periodStart: periodStart,
  );

  test('no cambia nada dentro del mismo día', () {
    expect(tracker.tick(DateTime(2026, 3, 10, 23)), PeriodChange.none);
  });

  test('cuenta el día como cumplido al llegar a la meta', () {
    tracker
      ..addCompletion(today)
      ..addCompletion(today);

    expect(tracker.tick(DateTime(2026, 3, 11, 9)), PeriodChange.completed);
    expect(tracker.failCount, 0);
    expect(tracker.doneInPeriod, 0);
    expect(tracker.streak, 1);
    expect(tracker.periodStart, '2026-03-11');
  });

  test('suma una falta si no se llega a la meta, con un máximo de 3', () {
    tracker.addCompletion(today);

    for (var day = 11; day <= 13; day++) {
      expect(tracker.tick(DateTime(2026, 3, day, 9)), PeriodChange.missed);
    }
    // Con 3 faltas muere y el tiempo ya no la cambia.
    expect(tracker.tick(DateTime(2026, 3, 14, 9)), PeriodChange.none);
    expect(tracker.failCount, 3);
  });

  test('la meta parcial suma progreso pero no racha ni limpia faltas', () {
    tracker.failCount = 1;

    expect(tracker.addCompletion(today), isTrue);
    expect(tracker.doneInPeriod, 1);
    expect(tracker.streak, 0);
    expect(tracker.failCount, 1);
    expect(tracker.lastCompletedDate, isNull);
  });

  test('completar de más no hace nada y la racha sube una sola vez', () {
    tracker
      ..failCount = 2
      ..addCompletion(today)
      ..addCompletion(today);

    expect(tracker.addCompletion(today), isFalse);
    expect(tracker.doneInPeriod, 2);
    expect(tracker.streak, 1);
    expect(tracker.failCount, 0);
    expect(tracker.lastCompletedDate, today);
  });

  test('subir la meta tras cumplirla no cuenta la racha dos veces', () {
    final edited = PeriodTracker(
      frequencyPeriod: 'day',
      frequencyCount: 2,
      doneInPeriod: 1,
      streak: 5,
      lastCompletedDate: today,
      periodStart: '2026-03-10',
    )..addCompletion(today);

    expect(edited.doneInPeriod, 2);
    expect(edited.streak, 5);
  });

  for (final (days, fails) in [(1, 1), (2, 2), (3, 3), (40, 3)]) {
    test('$days días sin cumplir dejan $fails faltas', () {
      tracker
        ..streak = 4
        ..addCompletion(today);

      expect(
        tracker.tick(DateTime(2026, 3, 10 + days, 9)),
        PeriodChange.missed,
      );
      expect(tracker.failCount, fails);
      expect(tracker.isDead, fails == 3);
      expect(tracker.streak, 0);
      expect(tracker.doneInPeriod, 0);
    });
  }

  test('el día cumplido no cuenta como falta, los siguientes sí', () {
    tracker
      ..addCompletion(today)
      ..addCompletion(today);

    expect(tracker.tick(DateTime(2026, 3, 13, 9)), PeriodChange.missed);
    expect(tracker.failCount, 2);
    expect(tracker.streak, 0);
  });

  test('muerta no se puede completar', () {
    tracker.failCount = 3;

    expect(tracker.addCompletion(today), isFalse);
    expect(tracker.doneInPeriod, 0);
    expect(tracker.failCount, 3);
  });

  test('un hábito antiguo empieza hoy, sin faltas por el pasado', () {
    final old = PeriodTracker(frequencyPeriod: 'day', frequencyCount: 1);

    expect(old.tick(today), PeriodChange.started);
    expect(old.periodStart, '2026-03-10');
    expect(old.failCount, 0);
    expect(old.tick(today), PeriodChange.none);
  });

  test('si el reloj va hacia atrás no cambia nada', () {
    tracker.addCompletion(today);

    expect(tracker.tick(DateTime(2026, 3, 1)), PeriodChange.none);
    expect(tracker.doneInPeriod, 1);
    expect(tracker.periodStart, '2026-03-10');
  });

  test('el cambio de año es un solo día', () {
    tracker.initWith(DateTime(2025, 12, 31, 23, 59));

    expect(tracker.tick(DateTime(2026, 1, 1)), PeriodChange.missed);
    expect(tracker.failCount, 1);
  });

  test('el cambio de hora no suma ni quita días', () {
    tzdata.initializeTimeZones();
    final ny = tz.getLocation('America/New_York');

    // El 8 de marzo de 2026 dura 23 h y el 1 de noviembre, 25 h.
    for (final (month, day) in [(3, 8), (11, 1)]) {
      final t = PeriodTracker(frequencyPeriod: 'day', frequencyCount: 1)
        ..initWith(tz.TZDateTime(ny, 2026, month, day));
      expect(
        t.tick(tz.TZDateTime(ny, 2026, month, day, 23, 59)),
        PeriodChange.none,
      );
      t.tick(tz.TZDateTime(ny, 2026, month, day + 1));
      expect(t.failCount, 1);

      final w = weekly()..initWith(tz.TZDateTime(ny, 2026, month, day));
      w.tick(tz.TZDateTime(ny, 2026, month, day + 1));
      expect(w.failCount, 1);
    }
  });

  test('1 y 8 de enero de 2024 son semanas distintas', () {
    final w = weekly()..initWith(DateTime(2024, 1, 1));

    expect(w.tick(DateTime(2024, 1, 7, 23, 59)), PeriodChange.none);
    expect(w.tick(DateTime(2024, 1, 8)), PeriodChange.missed);
    expect(w.failCount, 1);
    expect(w.periodStart, '2024-01-08');
  });

  test('la semana empieza el lunes aunque cruce el año', () {
    expect(
      PeriodTracker.periodStartOf(DateTime(2026, 1, 4), 'week'),
      '2025-12-29',
    );
    final w = weekly(periodStart: '2025-12-29');
    expect(w.tick(DateTime(2026, 1, 4)), PeriodChange.none);
    expect(w.tick(DateTime(2026, 1, 19)), PeriodChange.missed);
    expect(w.isDead, isTrue);
  });

  group('croqueta especial', () {
    for (final (streak, earned) in [
      (6, false),
      (7, true),
      (8, false),
      (14, true),
    ]) {
      test('la racha $streak ${earned ? '' : 'no '}gana una', () {
        final t = PeriodTracker(
          frequencyPeriod: 'day',
          frequencyCount: 1,
          streak: streak - 1,
        )..initWith(today);

        expect(t.addCompletion(today), isTrue);
        expect(t.streak, streak);
        expect(t.earnedCroqueta, earned);
      });
    }

    test('solo se gana al cumplir la meta y una vez por periodo', () {
      tracker
        ..streak = 6
        ..addCompletion(today);
      expect(tracker.earnedCroqueta, isFalse);

      tracker.addCompletion(today);
      expect(tracker.earnedCroqueta, isTrue);
      tracker.addCompletion(today);
      expect(tracker.earnedCroqueta, isFalse);

      // Subir la meta y volver a cumplirla el mismo día no da otra.
      final edited = PeriodTracker(
        frequencyPeriod: 'day',
        frequencyCount: 3,
        doneInPeriod: 2,
        streak: 7,
        lastCompletedDate: today,
        periodStart: '2026-03-10',
      )..addCompletion(today);
      expect(edited.isGoalMet, isTrue);
      expect(edited.earnedCroqueta, isFalse);
    });

    test('dice cuántas metas faltan', () {
      for (final (streak, left) in [(0, 7), (6, 1), (7, 7), (10, 4)]) {
        tracker.streak = streak;
        expect(tracker.goalsToCroqueta, left);
      }
    });
  });

  group('plazo para revivir', () {
    final died = DateTime(2026, 3, 10, 9);

    PeriodTracker dead({DateTime? diedAt}) => PeriodTracker(
      frequencyPeriod: 'day',
      frequencyCount: 4,
      doneInPeriod: 2,
      streak: 5,
      failCount: 3,
      lastCompletedDate: DateTime(2026, 2, 1),
      periodStart: '2026-03-07',
      diedAt: diedAt,
    );

    test('al morir se apunta el momento en que se registra', () {
      final now = DateTime(2026, 3, 20, 18, 30);

      expect(tracker.tick(DateTime(2026, 3, 12, 9)), PeriodChange.missed);
      expect((tracker.failCount, tracker.diedAt), (2, null));
      expect(tracker.tick(now), PeriodChange.missed);
      expect((tracker.failCount, tracker.diedAt), (3, now));
      expect(tracker.reviveTimeLeft(now), const Duration(hours: 24));
    });

    test('una muerta antigua recibe la fecha una sola vez', () {
      final old = dead();

      expect(old.isLost(died), isFalse);
      expect(old.tick(died), PeriodChange.deathDated);
      expect(old.diedAt, died);
      expect(old.tick(DateTime(2026, 3, 30)), PeriodChange.none);
      expect(old.diedAt, died);
      expect((old.failCount, old.streak, old.doneInPeriod), (3, 5, 2));
    });

    test('a las 23 h 59 min se puede revivir y a las 24 h no', () {
      final almost = died.add(const Duration(hours: 23, minutes: 59));
      final t = dead(diedAt: died);

      expect(t.reviveTimeLeft(almost), const Duration(minutes: 1));
      expect(t.isLost(almost), isFalse);
      expect(dead(diedAt: died).revive(almost), isTrue);

      final end = died.add(const Duration(hours: 24));
      expect(t.reviveTimeLeft(end), Duration.zero);
      expect(t.isLost(end), isTrue);
      expect(t.revive(end), isFalse);
      expect((t.failCount, t.diedAt), (3, died));
    });

    test('con el reloj hacia atrás no quedan más de 24 horas', () {
      final t = dead(diedAt: died);
      final before = died.subtract(const Duration(days: 5));

      expect(t.reviveTimeLeft(before), const Duration(hours: 24));
      expect(t.isLost(before), isFalse);
    });

    test('el plazo dura 24 horas exactas aunque cambie la hora', () {
      tzdata.initializeTimeZones();
      final ny = tz.getLocation('America/New_York');
      final start = tz.TZDateTime(ny, 2026, 3, 7, 12);

      expect(
        dead(diedAt: start).isLost(tz.TZDateTime(ny, 2026, 3, 8, 12, 59)),
        isFalse,
      );
      expect(
        dead(diedAt: start).isLost(tz.TZDateTime(ny, 2026, 3, 8, 13)),
        isTrue,
      );
    });

    test('revivir empieza de cero en el periodo actual', () {
      final t = dead(diedAt: died);

      expect(t.revive(DateTime(2026, 3, 11, 8)), isTrue);
      expect((t.failCount, t.streak, t.doneInPeriod), (0, 0, 0));
      expect(t.periodStart, '2026-03-11');
      expect(t.diedAt, isNull);
      expect(t.lastCompletedDate, DateTime(2026, 2, 1));
      expect(t.tick(DateTime(2026, 3, 11, 9)), PeriodChange.none);
    });

    test('una mascota viva no se puede revivir ni cambiar', () {
      tracker
        ..failCount = 2
        ..streak = 4
        ..addCompletion(today);

      expect(tracker.revive(today), isFalse);
      expect(
        (tracker.failCount, tracker.streak, tracker.doneInPeriod),
        (2, 4, 1),
      );
      expect(
        PeriodTracker.adopt(testHabit(failCount: 2), 'ducky', today),
        isNull,
      );
    });

    test('adoptar cambia la mascota y conserva el hábito', () {
      final lost = testHabit(
        progress: 1,
        streak: 5,
        failCount: 3,
        periodStart: '2026-03-07',
        diedAt: died,
      );
      final now = died.add(const Duration(hours: 24));

      expect(PeriodTracker.adopt(lost, 'ducky', died), isNull);
      final adopted = PeriodTracker.adopt(lost, 'ducky', now)!;
      expect(HabitMapper.toModel(adopted).toMap(), {
        ...HabitMapper.toModel(lost).toMap(),
        'petType': 'ducky',
        'level': 1,
        'experience': 0,
        'life': 100,
        'failCount': 0,
        'streak': 0,
        'progress': 0,
        'periodStart': '2026-03-11',
        'diedAt': null,
      });
    });
  });
}
