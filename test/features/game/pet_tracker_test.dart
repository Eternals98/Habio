import 'package:flutter_test/flutter_test.dart';
import 'package:per_habit/features/game/components/pet/pet_tracker.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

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

  group('misión de rescate', () {
    PeriodTracker dead({
      String period = 'day',
      int rescueDays = 0,
      String? rescueLastDay,
    }) => PeriodTracker(
      frequencyPeriod: period,
      frequencyCount: 4,
      doneInPeriod: 2,
      streak: 5,
      failCount: 3,
      lastCompletedDate: DateTime(2026, 2, 1),
      periodStart: '2026-02-04',
      rescueDays: rescueDays,
      rescueLastDay: rescueLastDay,
    );

    for (final (period, start) in [
      ('day', '2026-03-12'),
      ('week', '2026-03-09'),
    ]) {
      test('tres días seguidos reviven un hábito de tipo $period', () {
        final t = dead(period: period);

        expect(t.rescueDayOn(today), 1);
        expect(t.markRescue(today), isTrue);
        expect((t.rescueDays, t.rescueLastDay), (1, '2026-03-10'));
        expect(t.rescueDayOn(DateTime(2026, 3, 11)), 2);
        expect(t.markRescue(DateTime(2026, 3, 11, 23, 59)), isTrue);
        expect((t.rescueDays, t.isDead), (2, true));
        expect(t.markRescue(DateTime(2026, 3, 12)), isTrue);

        expect(t.isDead, isFalse);
        expect(t.failCount, 0);
        expect(t.doneInPeriod, 0);
        expect(t.streak, 0);
        expect(t.periodStart, start);
        expect(t.rescueDays, 0);
        expect(t.rescueLastDay, isNull);
        expect(t.lastCompletedDate, DateTime(2026, 2, 1));
        expect(t.tick(DateTime(2026, 3, 12, 1)), PeriodChange.none);
      });
    }

    test('dos marcas el mismo día cuentan una', () {
      final t = dead()..markRescue(today);

      expect(t.canMarkRescue(today), isFalse);
      expect(t.markRescue(DateTime(2026, 3, 10, 23)), isFalse);
      expect(t.rescueDays, 1);
      expect(t.rescueDayOn(today), 1);
      expect(t.isRescueActive(today), isTrue);
    });

    test('si se salta un día, la siguiente marca es el día 1', () {
      final t = dead(rescueDays: 2, rescueLastDay: '2026-03-08');

      expect(t.isRescueActive(today), isFalse);
      expect(t.rescueDayOn(today), 1);
      expect(t.markRescue(today), isTrue);
      expect((t.rescueDays, t.rescueLastDay), (1, '2026-03-10'));
      expect(t.isDead, isTrue);
    });

    test('si el reloj va hacia atrás no cambia nada', () {
      final t = dead(rescueDays: 2, rescueLastDay: '2026-03-11');

      expect(t.markRescue(today), isFalse);
      expect(t.isRescueActive(today), isFalse);
      expect((t.rescueDays, t.rescueLastDay), (2, '2026-03-11'));
    });

    test('sin días marcados se ignora la última fecha', () {
      final t = dead(rescueLastDay: '2026-03-10');

      expect(t.isRescueActive(today), isFalse);
      expect(t.markRescue(today), isTrue);
      expect(t.rescueDays, 1);
    });

    test('cruza el mes y el año', () {
      for (final (last, now) in [
        ('2026-02-28', DateTime(2026, 3, 1)),
        ('2025-12-31', DateTime(2026, 1, 1)),
      ]) {
        final t = dead(rescueDays: 2, rescueLastDay: last);
        expect(t.markRescue(now), isTrue);
        expect(t.isDead, isFalse);
      }
    });

    test('el cambio de hora no rompe la cuenta', () {
      tzdata.initializeTimeZones();
      final ny = tz.getLocation('America/New_York');

      for (final (month, day) in [(3, 7), (10, 31)]) {
        final t = dead()..markRescue(tz.TZDateTime(ny, 2026, month, day, 23));
        t.markRescue(tz.TZDateTime(ny, 2026, month, day + 1));
        expect(t.rescueDays, 2);
        expect(
          t.markRescue(tz.TZDateTime(ny, 2026, month, day + 1, 23, 59)),
          isFalse,
        );
        t.markRescue(tz.TZDateTime(ny, 2026, month, day + 2));
        expect(t.isDead, isFalse);
      }
    });

    test('una mascota viva no puede marcar misión ni revivir', () {
      tracker
        ..failCount = 2
        ..streak = 4
        ..addCompletion(today);

      expect(tracker.canMarkRescue(today), isFalse);
      expect(tracker.markRescue(today), isFalse);
      expect(tracker.revive(today), isFalse);
      expect(
        (tracker.failCount, tracker.streak, tracker.doneInPeriod),
        (2, 4, 1),
      );
      expect((tracker.rescueDays, tracker.rescueLastDay), (0, null));
    });
  });
}
