import 'dart:math';

import 'package:per_habit/features/game/components/pet/pet_tracker.dart';
import 'package:per_habit/features/habit/domain/entities/habit.dart';

enum MissionReward { points, croqueta, spin }

class Mission {
  final String id;
  final String text;
  final MissionReward reward;
  final int amount;
  final int total; // veces que hay que hacerla
  final String unit; // qué se cuenta si hay que hacerla varias veces

  const Mission(
    this.id,
    this.text,
    this.reward,
    this.amount, {
    this.total = 1,
    this.unit = '',
  });

  String get rewardText => switch (reward) {
    MissionReward.points => '$amount HabiPoints',
    MissionReward.croqueta => '$amount croqueta que revive',
    MissionReward.spin => '$amount giro extra de la ruleta',
  };

  /// Cuánto se lleva hecho, como mucho [total]. [log] es el documento de la
  /// misión, del día o de la semana de [now]; [habits], los de las salas propias.
  int progress(MissionLog log, List<Habit> habits, DateTime now) =>
      min(total, switch (id) {
        'all' => allDailyGoalsMet(habits, now) ? 1 : 0,
        'week_days' => log.goalDays.length,
        'week_claims' => log.dailyClaims.length,
        _ => log.done.contains(id) ? 1 : 0,
      });
}

const _groups = [
  [
    Mission('mark', 'Marca un hábito', MissionReward.points, 10),
    Mission('goal', 'Cumple la meta de un hábito', MissionReward.points, 10),
  ],
  [
    Mission(
      'all',
      'Cumple todas tus metas diarias de hoy',
      MissionReward.points,
      20,
    ),
    Mission(
      'early',
      'Cumple una meta antes de las 12:00',
      MissionReward.points,
      20,
    ),
    Mission(
      'streak',
      'Cumple una meta y llega a una racha de 3 o más',
      MissionReward.points,
      20,
    ),
  ],
  [
    Mission('wheel', 'Gira la ruleta', MissionReward.points, 5),
    Mission('visit', 'Entra en una de tus salas', MissionReward.points, 5),
    Mission(
      'carry',
      'Pasea a una mascota: arrástrala',
      MissionReward.points,
      5,
    ),
    Mission(
      'pet',
      'Toca a una mascota para ver cómo está',
      MissionReward.points,
      5,
    ),
  ],
];

const weeklyMissions = [
  Mission(
    'week_days',
    'Cumple alguna meta en 5 días distintos',
    MissionReward.croqueta,
    1,
    total: 5,
    unit: 'días',
  ),
  Mission(
    'week_claims',
    'Completa 10 misiones diarias y recoge sus premios',
    MissionReward.spin,
    1,
    total: 10,
    unit: 'misiones',
  ),
];

/// Las 3 misiones de ese día, una de cada grupo e iguales para todos.
List<Mission> dailyMissions(DateTime now) {
  // En UTC todos los días duran 24 h: el cambio de hora no altera la cuenta.
  final day =
      DateTime.utc(
        now.year,
        now.month,
        now.day,
      ).difference(DateTime.utc(2026)).inDays;
  return [for (final group in _groups) group[day % group.length]];
}

String missionDay(DateTime now) => PeriodTracker.periodStartOf(now, 'day');
String missionDayDoc(DateTime now) => 'day_${missionDay(now)}';
String missionWeekDoc(DateTime now) =>
    'week_${PeriodTracker.periodStartOf(now, 'week')}';

/// Lo guardado en un documento de misiones, del día o de la semana.
class MissionLog {
  final Set<String> done; // solo en el del día
  final Set<String> goalDays; // solo en el de la semana
  final Set<String> dailyClaims; // solo en el de la semana
  final Set<String> claimed;

  MissionLog.fromMap(Map<String, dynamic>? map)
    : done = Set.from(map?['done'] ?? const []),
      goalDays = Set.from(map?['goalDays'] ?? const []),
      dailyClaims = Set.from(map?['dailyClaims'] ?? const []),
      claimed = Set.from(map?['claimed'] ?? const []);
}

/// Misiones que [uid] hizo a la vez con una acción en el momento [at].
class MissionsDone {
  final String uid;
  final List<String> ids;
  final DateTime at;

  const MissionsDone(this.uid, this.ids, this.at);
}

/// Misiones que se hacen al marcar un hábito. [habit] ya incluye la marca.
List<String> missionsOfMark(Habit habit, DateTime now) => [
  'mark',
  if (habit.progress >= habit.frequencyCount) ...[
    'goal',
    if (now.hour < 12) 'early',
    if (habit.streak >= 3) 'streak',
  ],
];

/// Si están cumplidos hoy todos los hábitos diarios con mascota viva. Hace
/// falta al menos uno.
bool allDailyGoalsMet(List<Habit> habits, DateTime now) {
  final daily =
      habits
          .where((h) => h.frequencyPeriod == 'day')
          // Puede haber empezado otro día sin que se haya abierto la sala.
          .map((h) => PeriodTracker.fromHabit(h)..tick(now))
          .where((t) => !t.isDead)
          .toList();
  return daily.isNotEmpty &&
      daily.every((t) => t.isGoalMet && t.periodStart == missionDay(now));
}

/// Una misión con su avance, lista para mostrar.
class MissionStatus {
  final Mission mission;
  final int progress;
  final bool claimed;

  MissionStatus(this.mission, MissionLog log, List<Habit> habits, DateTime now)
    : progress = mission.progress(log, habits, now),
      claimed = log.claimed.contains(mission.id);

  bool get isDone => progress >= mission.total;
  bool get canClaim => isDone && !claimed;
}
