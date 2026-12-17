import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:per_habit/core/config/providers/config_provider.dart';
import 'package:per_habit/features/auth/presentation/controllers/auth_providers.dart';
import 'package:per_habit/features/habit/domain/entities/habit.dart';
import 'package:per_habit/features/habit/presentation/controllers/habit_provider.dart';
import 'package:per_habit/features/missions/data/missions_datasource.dart';
import 'package:per_habit/features/missions/domain/mission.dart';
import 'package:per_habit/features/room/presentation/controllers/room_providers.dart';

final missionsDatasourceProvider = Provider<MissionsDatasource>((ref) {
  return MissionsDatasource(FirebaseFirestore.instance);
});

/// La hora del móvil. Las pruebas la cambian.
final missionsClockProvider = Provider<DateTime Function()>(
  (_) => DateTime.now,
);

/// Se renueva al cambiar el día. Mira cada minuto en vez de esperar a
/// medianoche, porque con el móvil dormido los temporizadores se retrasan.
final _todayProvider = Provider.autoDispose<DateTime>((ref) {
  final clock = ref.watch(missionsClockProvider);
  final now = clock();
  final timer = Timer.periodic(const Duration(minutes: 1), (_) {
    if (missionDay(clock()) != missionDay(now)) ref.invalidateSelf();
  });
  ref.onDispose(timer.cancel);
  return now;
});

/// Un documento de misiones. La clave lleva el usuario para no enseñar nunca
/// el de la cuenta anterior.
final missionLogProvider = StreamProvider.autoDispose
    .family<MissionLog, ({String uid, String docId})>((ref, key) {
      return ref.watch(missionsDatasourceProvider).watch(key.uid, key.docId);
    });

/// Hábitos de las salas cuyo dueño es el usuario.
final _ownHabitsProvider = FutureProvider.autoDispose
    .family<List<Habit>, String>((ref, uid) async {
      final rooms = await ref.watch(roomStreamProvider(uid).future);
      final byRoom = await Future.wait([
        for (final room in rooms.where((r) => r.isOwner(uid)))
          ref
              .watch(habitsByRoomProvider(room.id).future)
              .then((habits) => habits.map((h) => h.copyWith(roomId: room.id))),
      ]);
      return [for (final habits in byRoom) ...habits];
    });

/// Las 3 misiones de hoy y después las 2 de la semana.
final missionsProvider = Provider.autoDispose<AsyncValue<List<MissionStatus>>>((
  ref,
) {
  final uid = ref.watch(
    authControllerProvider.select((auth) => auth.user?.uid),
  );
  if (uid == null) return const AsyncLoading();

  final now = ref.watch(_todayProvider);
  final daily = dailyMissions(now);
  final day = ref.watch(
    missionLogProvider((uid: uid, docId: missionDayDoc(now))),
  );
  final week = ref.watch(
    missionLogProvider((uid: uid, docId: missionWeekDoc(now))),
  );
  // Los hábitos de todas las salas solo se leen el día que hacen falta.
  final habits =
      daily.any((m) => m.id == 'all')
          ? ref.watch(_ownHabitsProvider(uid))
          : const AsyncData(<Habit>[]);

  for (final value in [day, week, habits]) {
    if (value.hasError && !value.isLoading) {
      return AsyncError(value.error!, value.stackTrace!);
    }
  }
  if (!day.hasValue || !week.hasValue || !habits.hasValue) {
    return const AsyncLoading();
  }
  return AsyncData([
    for (final m in daily)
      MissionStatus(m, day.requireValue, habits.requireValue, now),
    for (final m in weeklyMissions)
      MissionStatus(m, week.requireValue, const [], now),
  ]);
});

final missionsControllerProvider = Provider<MissionsController>(
  MissionsController.new,
);

class MissionsController {
  final Ref _ref;

  MissionsController(this._ref);

  String? get _uid => _ref.read(authControllerProvider).user?.uid;

  /// Lo que queda por anotar de [ids], o null si ya está todo anotado.
  MissionsDone? pending(List<String> ids, DateTime at) {
    final uid = _uid;
    if (uid == null) return null;
    final log = _ref.read(
      missionLogProvider((uid: uid, docId: missionDayDoc(at))),
    );
    final done = log.valueOrNull?.done ?? const {};
    final left = ids.where((id) => !done.contains(id)).toList();
    return left.isEmpty ? null : MissionsDone(uid, left, at);
  }

  /// Anota una misión. Si falla, no molesta: se vuelve a intentar al repetirla.
  Future<void> record(String id) async {
    final missions = pending([id], _ref.read(missionsClockProvider)());
    if (missions == null) return;
    try {
      await _ref.read(missionsDatasourceProvider).record(missions);
    } catch (_) {}
  }

  Future<bool> claim(Mission mission) async {
    final uid = _uid;
    if (uid == null) return false;
    final habits =
        mission.id == 'all'
            ? await _ref.read(_ownHabitsProvider(uid).future)
            : const <Habit>[];
    final claimed = await _ref
        .read(missionsDatasourceProvider)
        .claim(
          uid,
          mission,
          _ref.read(missionsClockProvider)(),
          habits: habits,
        );
    // La ruleta lee sus giros una vez y los guarda: hay que pedirlos de nuevo.
    if (claimed && mission.reward == MissionReward.spin) {
      _ref.invalidate(userWheelMetaProvider(uid));
    }
    return claimed;
  }

  void retry() {
    _ref
      ..invalidate(missionLogProvider)
      ..invalidate(roomStreamProvider)
      ..invalidate(habitsByRoomProvider);
  }
}
