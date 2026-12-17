// lib/features/game/pet/period_tracker.dart
import 'dart:math';

import 'package:per_habit/features/habit/domain/entities/habit.dart';

enum PeriodChange { none, started, completed, missed }

class PeriodTracker {
  static const int maxFails = 3;
  static const int rescueGoal = 3; // días seguidos de la misión de rescate
  static const int croquetaStreak = 7; // metas seguidas por croqueta

  final String frequencyPeriod; // 'day' | 'week'
  final int frequencyCount;

  int doneInPeriod;
  int streak;
  int failCount; // 0..3
  DateTime? lastCompletedDate; // última vez que se cumplió la meta
  String? periodStart; // yyyy-MM-dd, primer día del periodo de doneInPeriod
  int rescueDays; // 0..2, días seguidos marcados en la misión de rescate
  String? rescueLastDay; // yyyy-MM-dd, se ignora si rescueDays es 0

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
    this.rescueDays = 0,
    this.rescueLastDay,
  });

  factory PeriodTracker.fromHabit(Habit h) => PeriodTracker(
    frequencyPeriod: h.frequencyPeriod,
    frequencyCount: h.frequencyCount,
    doneInPeriod: h.progress,
    streak: h.streak,
    failCount: h.failCount,
    lastCompletedDate: h.lastCompletedDate,
    periodStart: h.periodStart,
    rescueDays: h.rescueDays,
    rescueLastDay: h.rescueLastDay,
  );

  /// [habit] con el progreso de este seguimiento.
  Habit applyTo(Habit habit) => habit.copyWith(
    progress: doneInPeriod,
    streak: streak,
    failCount: failCount,
    lastCompletedDate: lastCompletedDate,
    periodStart: periodStart,
    rescueDays: rescueDays,
    rescueLastDay: rescueLastDay,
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

  /// Días naturales desde la última marca de la misión; null si no hay.
  int? _daysSinceRescueMark(DateTime now) {
    final last = DateTime.tryParse(rescueLastDay ?? '');
    if (rescueDays == 0 || last == null) return null;
    return _startDay(now, 'day').difference(_startDay(last, 'day')).inDays;
  }

  /// La misión está empezada y aún se puede seguir.
  bool isRescueActive(DateTime now) {
    final days = _daysSinceRescueMark(now);
    return days == 0 || days == 1;
  }

  /// Falso si ya se marcó hoy o si el reloj va hacia atrás.
  bool canMarkRescue(DateTime now) =>
      isDead && (_daysSinceRescueMark(now) ?? 1) > 0;

  /// Día de la misión (1..3) que corresponde a [now].
  int rescueDayOn(DateTime now) => switch (_daysSinceRescueMark(now)) {
    null || > 1 => 1,
    1 => rescueDays + 1,
    _ => rescueDays,
  };

  /// Marca un día de la misión; con el tercero revive. Devuelve false si no
  /// cambió nada.
  bool markRescue(DateTime now) {
    if (!canMarkRescue(now)) return false;
    rescueDays = rescueDayOn(now);
    rescueLastDay = periodStartOf(now, 'day');
    if (rescueDays >= rescueGoal) revive(now);
    return true;
  }

  /// Vuelve a empezar en el periodo actual. Devuelve false si ya está viva.
  bool revive(DateTime now) {
    if (!isDead) return false;
    failCount = 0;
    streak = 0;
    rescueDays = 0;
    rescueLastDay = null;
    initWith(now);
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
