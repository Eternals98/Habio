import 'package:flutter_test/flutter_test.dart';
import 'package:per_habit/features/game/components/pet/pet_tracker.dart';

void main() {
  late PeriodTracker tracker;

  setUp(() {
    tracker = PeriodTracker(frequencyPeriod: 'day', frequencyCount: 2)
      ..initWith(DateTime(2026, 3, 10, 9));
  });

  test('no cambia nada dentro del mismo día', () {
    expect(tracker.tick(DateTime(2026, 3, 10, 23)), PeriodChange.none);
  });

  test('cuenta el día como cumplido al llegar a la meta', () {
    tracker
      ..addCompletion()
      ..addCompletion();

    expect(tracker.tick(DateTime(2026, 3, 11, 9)), PeriodChange.completed);
    expect(tracker.failCount, 0);
    expect(tracker.doneInPeriod, 0);
  });

  test('suma una falta si no se llega a la meta, con un máximo de 3', () {
    tracker.addCompletion();

    for (var day = 11; day <= 14; day++) {
      expect(tracker.tick(DateTime(2026, 3, day, 9)), PeriodChange.missed);
    }
    expect(tracker.failCount, 3);
  });
}
