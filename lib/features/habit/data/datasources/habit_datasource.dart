import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:per_habit/features/habit/data/models/habit_model.dart';
import 'package:per_habit/features/missions/data/missions_datasource.dart';
import 'package:per_habit/features/missions/domain/mission.dart';

abstract class HabitDatasource {
  Future<void> createHabit(HabitModel habit);
  Future<void> updateHabit(HabitModel habit);
  Future<void> updateProgress(
    String habitId,
    String roomId,
    Map<String, dynamic> fields, {
    MissionsDone? missions,
  });
  Future<bool> useCroqueta(
    String habitId,
    String roomId,
    String uid,
    Map<String, dynamic>? Function(HabitModel current) revive,
  );
  Future<bool> adoptPet(
    String habitId,
    String roomId,
    Map<String, dynamic>? Function(HabitModel current) adopt,
  );
  Future<void> deleteHabit(String habitId, String roomId);
  Stream<List<HabitModel>> getHabitsByRoom(String roomId);
}

class HabitDatasourceImpl implements HabitDatasource {
  final FirebaseFirestore firestore;

  HabitDatasourceImpl(this.firestore);

  @override
  Future<void> createHabit(HabitModel habit) async {
    final docRef = firestore
        .collection('rooms')
        .doc(habit.roomId)
        .collection('habits')
        .doc(habit.id);

    await docRef.set(habit.toMap());
  }

  @override
  Future<void> updateHabit(HabitModel habit) async {
    final docRef = firestore
        .collection('rooms')
        .doc(habit.roomId)
        .collection('habits')
        .doc(habit.id);

    await docRef.update(habit.toMap());
  }

  @override
  Future<void> updateProgress(
    String habitId,
    String roomId,
    Map<String, dynamic> fields, {
    MissionsDone? missions,
  }) async {
    final docRef = firestore
        .collection('rooms')
        .doc(roomId)
        .collection('habits')
        .doc(habitId);

    if (missions == null) {
      await docRef.update(fields);
      return;
    }

    // Un lote funciona sin conexión y guarda todo o nada.
    final batch = firestore.batch()..update(docRef, fields);
    MissionsDatasource.addToBatch(firestore, batch, missions);
    await batch.commit();
  }

  @override
  Future<bool> useCroqueta(
    String habitId,
    String roomId,
    String uid,
    Map<String, dynamic>? Function(HabitModel current) revive,
  ) {
    final habitRef = firestore
        .collection('rooms')
        .doc(roomId)
        .collection('habits')
        .doc(habitId);
    final userRef = firestore.collection('users').doc(uid);

    return firestore.runTransaction((tx) async {
      final habit = (await tx.get(habitRef)).data();
      final user = (await tx.get(userRef)).data();
      final croquetas = (user?['croquetasEspeciales'] as num?)?.toInt() ?? 0;
      if (habit == null || croquetas < 1) return false;

      final fields = revive(HabitModel.fromMap(habitId, habit));
      if (fields == null) return false;

      tx
        ..update(habitRef, fields)
        ..update(userRef, {'croquetasEspeciales': croquetas - 1});
      return true;
    });
  }

  @override
  Future<bool> adoptPet(
    String habitId,
    String roomId,
    Map<String, dynamic>? Function(HabitModel current) adopt,
  ) {
    final habitRef = firestore
        .collection('rooms')
        .doc(roomId)
        .collection('habits')
        .doc(habitId);

    return firestore.runTransaction((tx) async {
      final habit = (await tx.get(habitRef)).data();
      if (habit == null) return false;

      final fields = adopt(HabitModel.fromMap(habitId, habit));
      if (fields == null) return false;

      tx.update(habitRef, fields);
      return true;
    });
  }

  @override
  Future<void> deleteHabit(String habitId, String roomId) async {
    final docRef = firestore
        .collection('rooms')
        .doc(roomId)
        .collection('habits')
        .doc(habitId);

    await docRef.delete();
  }

  @override
  Stream<List<HabitModel>> getHabitsByRoom(String roomId) {
    return firestore
        .collection('rooms')
        .doc(roomId)
        .collection('habits')
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snapshot) {
          return snapshot.docs.map((doc) {
            return HabitModel.fromFirestore(doc);
          }).toList();
        });
  }
}
