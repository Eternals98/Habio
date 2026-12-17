// lib/features/game/pet/period_tracker.dart
import 'dart:math';

enum PeriodChange { none, started, completed, missed }

class PeriodTracker {
  static const int maxFails = 3;

  final String frequencyPeriod; // 'day' | 'week'
  final int frequencyCount;

  int doneInPeriod;
  int streak;
  int failCount; // 0..3
  DateTime? lastCompletedDate; // última vez que se cumplió la meta
  String? periodStart; // yyyy-MM-dd, primer día del periodo de doneInPeriod

  PeriodTracker({
    required this.frequencyPeriod,
    required this.frequencyCount,
    this.doneInPeriod = 0,
    this.streak = 0,
    this.failCount = 0,
    this.lastCompletedDate,
    this.periodStart,
  });

  bool get isDead => failCount >= maxFails;
  bool get isGoalMet => doneInPeriod >= frequencyCount;

  /// Primer día (yyyy-MM-dd) del periodo al que pertenece [date].
  static String periodStartOf(DateTime date, String frequencyPeriod) =>
      _startDay(date, frequencyPeriod).toIso8601String().substring(0, 10);

  // En UTC todos los días duran 24 h: el cambio de hora no altera la cuenta.
  static DateTime _startDay(DateTime date, String frequencyPeriod) {
    final daysBack = frequencyPeriod == 'week' ? date.weekday - 1 : 0;
    return DateTime.utc(date.year, date.month, date.day - daysBack);
  }

  void initWith(DateTime now) {
    periodStart = periodStartOf(now, frequencyPeriod);
    doneInPeriod = 0;
  }

  /// Suma una vez. Devuelve false si no cambió nada (muerta o meta cumplida).
  bool addCompletion(DateTime now) {
    if (isDead || isGoalMet) return false;
    doneInPeriod++;
    if (isGoalMet) {
      failCount = 0; // éxito limpia faltas
      // Si se sube la meta tras cumplirla, la racha no cuenta dos veces.
      final last = lastCompletedDate;
      if (last == null ||
          periodStartOf(last, frequencyPeriod) !=
              periodStartOf(now, frequencyPeriod)) {
        streak++;
      }
      lastCompletedDate = now;
    }
    return true;
  }

  /// Pone el estado al día. Solo cambia algo si empezó otro periodo.
  PeriodChange tick(DateTime now) {
    if (isDead) return PeriodChange.none;

    final saved = DateTime.tryParse(periodStart ?? '');
    if (saved == null) {
      initWith(now); // hábito antiguo: sin faltas por el pasado
      return PeriodChange.started;
    }

    final days =
        _startDay(
          now,
          frequencyPeriod,
        ).difference(_startDay(saved, frequencyPeriod)).inDays;
    final passed = days ~/ (frequencyPeriod == 'week' ? 7 : 1);
    if (passed <= 0) return PeriodChange.none; // mismo periodo o reloj atrás

    final missed = isGoalMet ? passed - 1 : passed;
    initWith(now);
    if (missed == 0) return PeriodChange.completed;

    failCount = min(failCount + missed, maxFails);
    streak = 0;
    return PeriodChange.missed;
  }
}
