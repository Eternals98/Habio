// lib/features/game/pet/period_tracker.dart
import 'dart:math';

import 'package:per_habit/features/habit/domain/entities/habit.dart';

enum PeriodChange { none, started, completed, missed, deathDated }

class PeriodTracker {
  static const int maxFails = 3;
  static const int croquetaStreak = 7; // metas seguidas por croqueta
  static const Duration reviveWindow = Duration(hours: 24); // para revivirla

  final String frequencyPeriod; // 'day' | 'week'
  final int frequencyCount;

  int doneInPeriod;
  int streak;
  int failCount; // 0..3
  DateTime? lastCompletedDate; // última vez que se cumplió la meta
  String? periodStart; // yyyy-MM-dd, primer día del periodo de doneInPeriod
  DateTime? diedAt; // cuándo se registró la muerte

  /// Si la última marca ganó una croqueta especial.
  bool earnedCroqueta = false;

  PeriodTracker({
    required this.frequencyPeriod,
    required this.frequencyCount,
    this.doneInPeriod = 0,
    this.streak = 0,
    this.failCount = 0,
    this.lastCompletedDate,
    this.periodStart,
    this.diedAt,
  });

  factory PeriodTracker.fromHabit(Habit h) => PeriodTracker(
    frequencyPeriod: h.frequencyPeriod,
    frequencyCount: h.frequencyCount,
    doneInPeriod: h.progress,
    streak: h.streak,
    failCount: h.failCount,
    lastCompletedDate: h.lastCompletedDate,
    periodStart: h.periodStart,
    diedAt: h.diedAt,
  );

  /// [habit] con el progreso de este seguimiento.
  Habit applyTo(Habit habit) => habit.copyWith(
    progress: doneInPeriod,
    streak: streak,
    failCount: failCount,
    lastCompletedDate: lastCompletedDate,
    periodStart: periodStart,
    diedAt: () => diedAt,
  );

  bool get isDead => failCount >= maxFails;
  bool get isGoalMet => doneInPeriod >= frequencyCount;

  /// Metas seguidas que faltan para la próxima croqueta especial.
  int get goalsToCroqueta => croquetaStreak - streak % croquetaStreak;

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
    earnedCroqueta = false;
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
        earnedCroqueta = streak % croquetaStreak == 0;
      }
      lastCompletedDate = now;
    }
    return true;
  }

  /// Lo que queda para revivirla. Si el reloj va hacia atrás, no pasa de 24 h.
  Duration reviveTimeLeft(DateTime now) {
    final left = reviveWindow - now.difference(diedAt ?? now);
    if (left.isNegative) return Duration.zero;
    return left > reviveWindow ? reviveWindow : left;
  }

  /// Murió y ya pasó el plazo: ninguna croqueta la revive.
  bool isLost(DateTime now) => isDead && reviveTimeLeft(now) == Duration.zero;

  /// Vuelve a empezar en el periodo actual. Devuelve false si ya está viva o
  /// si pasó el plazo.
  bool revive(DateTime now) {
    if (!isDead || isLost(now)) return false;
    _restart(now);
    return true;
  }

  /// [habit] con una mascota nueva, o null si la actual no está perdida.
  static Habit? adopt(Habit habit, String petType, DateTime now) {
    final tracker = PeriodTracker.fromHabit(habit);
    if (!tracker.isLost(now)) return null;
    tracker._restart(now);
    return tracker
        .applyTo(habit)
        .copyWith(petType: petType, level: 1, experience: 0, life: 100);
  }

  void _restart(DateTime now) {
    failCount = 0;
    streak = 0;
    diedAt = null;
    initWith(now);
  }

  /// Pone el estado al día. Solo cambia algo si empezó otro periodo o si una
  /// mascota muerta aún no tiene la fecha de su muerte.
  PeriodChange tick(DateTime now) {
    if (isDead) {
      if (diedAt != null) return PeriodChange.none;
      diedAt = now;
      return PeriodChange.deathDated;
    }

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
    if (isDead) diedAt = now;
    return PeriodChange.missed;
  }
}
