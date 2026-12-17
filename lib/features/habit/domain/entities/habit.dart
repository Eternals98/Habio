// lib/features/habit/domain/entities/habit.dart
class Habit {
  final String id;
  final String name;
  final String petType;

  /// ✅ Nuevo: personalidad del hábito
  final String personalityId;

  final int goal;
  final int progress;
  final int life;
  final int points;
  final int level;
  final int experience;
  final String baseStatus;
  final String? tempStatus;
  final int streak;
  final DateTime? lastCompletedDate; // última vez que se cumplió la meta
  final int failCount; // 0..3; con 3 la mascota está muerta
  final String? periodStart; // yyyy-MM-dd, primer día del periodo de progress
  final int rescueDays; // 0..2, días seguidos de la misión de rescate
  final String? rescueLastDay; // yyyy-MM-dd, se ignora si rescueDays es 0
  final String roomId;
  final DateTime createdAt;

  /// Frecuencia flexible
  final int frequencyCount; // veces por periodo
  final List<String> scheduleTimes; // HH:mm si 'day', vacío si 'week'
  final String frequencyPeriod; // 'day' | 'week'

  Habit({
    required this.id,
    required this.name,
    required this.petType,
    required this.personalityId, // ✅ obligatorio
    required this.goal,
    required this.progress,
    required this.life,
    required this.points,
    required this.level,
    required this.experience,
    required this.baseStatus,
    required this.tempStatus,
    required this.streak,
    required this.lastCompletedDate,
    required this.failCount,
    required this.periodStart,
    required this.rescueDays,
    required this.rescueLastDay,
    required this.roomId,
    required this.createdAt,
    required this.frequencyCount,
    required this.scheduleTimes,
    required this.frequencyPeriod, // ✅ era var; ahora String
  });

  Habit copyWith({
    String? name,
    String? petType,
    String? personalityId,
    int? goal,
    int? progress,
    int? life,
    int? points,
    int? level,
    int? experience,
    String? baseStatus,
    String? tempStatus,
    int? streak,
    DateTime? lastCompletedDate,
    int? failCount,
    String? periodStart,
    int? rescueDays,
    String? rescueLastDay,
    String? roomId,
    DateTime? createdAt,
    int? frequencyCount,
    List<String>? scheduleTimes,
    String? frequencyPeriod,
  }) {
    return Habit(
      id: id,
      name: name ?? this.name,
      petType: petType ?? this.petType,
      personalityId: personalityId ?? this.personalityId,
      goal: goal ?? this.goal,
      progress: progress ?? this.progress,
      life: life ?? this.life,
      points: points ?? this.points,
      level: level ?? this.level,
      experience: experience ?? this.experience,
      baseStatus: baseStatus ?? this.baseStatus,
      tempStatus: tempStatus ?? this.tempStatus,
      streak: streak ?? this.streak,
      lastCompletedDate: lastCompletedDate ?? this.lastCompletedDate,
      failCount: failCount ?? this.failCount,
      periodStart: periodStart ?? this.periodStart,
      rescueDays: rescueDays ?? this.rescueDays,
      rescueLastDay: rescueLastDay ?? this.rescueLastDay,
      roomId: roomId ?? this.roomId,
      createdAt: createdAt ?? this.createdAt,
      frequencyCount: frequencyCount ?? this.frequencyCount,
      scheduleTimes: scheduleTimes ?? this.scheduleTimes,
      frequencyPeriod: frequencyPeriod ?? this.frequencyPeriod,
    );
  }
}
