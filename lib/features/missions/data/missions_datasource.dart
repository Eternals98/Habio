import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:per_habit/features/habit/data/mappers/habit_mapper.dart';
import 'package:per_habit/features/habit/data/models/habit_model.dart';
import 'package:per_habit/features/habit/domain/entities/habit.dart';
import 'package:per_habit/features/missions/domain/mission.dart';

class MissionsDatasource {
  final FirebaseFirestore firestore;

  MissionsDatasource(this.firestore);

  static DocumentReference<Map<String, dynamic>> _doc(
    FirebaseFirestore firestore,
    String uid,
    String id,
  ) => firestore.collection('users').doc(uid).collection('missions').doc(id);

  /// Añade [missions] a un lote. Repetirlas no cuenta dos veces.
  static void addToBatch(
    FirebaseFirestore firestore,
    WriteBatch batch,
    MissionsDone missions,
  ) {
    final MissionsDone(:uid, :ids, :at) = missions;
    batch.set(_doc(firestore, uid, missionDayDoc(at)), {
      'done': FieldValue.arrayUnion(ids),
    }, SetOptions(merge: true));
    if (ids.contains('goal')) {
      batch.set(_doc(firestore, uid, missionWeekDoc(at)), {
        'goalDays': FieldValue.arrayUnion([missionDay(at)]),
      }, SetOptions(merge: true));
    }
  }

  Future<void> record(MissionsDone missions) async {
    final batch = firestore.batch();
    addToBatch(firestore, batch, missions);
    await batch.commit();
  }

  Stream<MissionLog> watch(String uid, String docId) => _doc(
    firestore,
    uid,
    docId,
  ).snapshots().map((doc) => MissionLog.fromMap(doc.data()));

  /// Da el premio una sola vez. Devuelve false, sin cambiar nada, si la misión
  /// no toca, no está hecha o ya se recogió. [habits] son los de las salas del
  /// usuario: solo los usa la misión `all`, que los vuelve a leer.
  Future<bool> claim(
    String uid,
    Mission mission,
    DateTime now, {
    List<Habit> habits = const [],
  }) async {
    final weekly = weeklyMissions.contains(mission);
    if (!weekly && !dailyMissions(now).contains(mission)) return false;

    final userRef = firestore.collection('users').doc(uid);
    final weekRef = _doc(firestore, uid, missionWeekDoc(now));
    final logRef = weekly ? weekRef : _doc(firestore, uid, missionDayDoc(now));
    final merge = SetOptions(merge: true);

    return firestore.runTransaction((tx) async {
      final log = MissionLog.fromMap((await tx.get(logRef)).data());
      if (log.claimed.contains(mission.id)) return false;

      final current = <Habit>[];
      for (final habit in habits) {
        final data =
            (await tx.get(
              firestore
                  .collection('rooms')
                  .doc(habit.roomId)
                  .collection('habits')
                  .doc(habit.id),
            )).data();
        if (data == null) continue; // eliminado
        current.add(HabitMapper.toEntity(HabitModel.fromMap(habit.id, data)));
      }
      if (mission.progress(log, current, now) < mission.total) return false;

      tx.set(logRef, {
        'claimed': FieldValue.arrayUnion([mission.id]),
      }, merge);
      if (!weekly) {
        tx.set(weekRef, {
          'dailyClaims': FieldValue.arrayUnion([
            '${missionDay(now)}:${mission.id}',
          ]),
        }, merge);
      }
      final amount = FieldValue.increment(mission.amount);
      switch (mission.reward) {
        case MissionReward.points:
          tx.update(userRef, {'habipoints': amount});
        case MissionReward.croqueta:
          tx.update(userRef, {'croquetasEspeciales': amount});
        case MissionReward.spin:
          tx.set(userRef.collection('wheel').doc('meta'), {
            'extraSpins': amount,
          }, merge);
      }
      return true;
    });
  }
}
