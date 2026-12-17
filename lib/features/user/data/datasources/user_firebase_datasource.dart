import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:per_habit/features/user/data/models/user_profile_model.dart';

class UserFirestoreDatasource {
  final _usersRef = FirebaseFirestore.instance.collection('users');

  /// La transacción exige conexión y nunca pisa un documento existente.
  Future<UserProfileModel> createUser(UserProfileModel user) {
    final ref = _usersRef.doc(user.id);
    return FirebaseFirestore.instance.runTransaction((tx) async {
      final doc = await tx.get(ref);
      if (doc.exists) return UserProfileModel.fromMap(doc.data()!, doc.id);
      tx.set(ref, user.toMap());
      return user;
    });
  }

  Future<UserProfileModel?> getUser(String uid) async {
    final doc = await _usersRef.doc(uid).get();
    if (!doc.exists) return null;
    return UserProfileModel.fromMap(doc.data()!, doc.id);
  }

  Stream<int> watchCroquetas(String uid) {
    return _usersRef
        .doc(uid)
        .snapshots()
        .map(
          (doc) => (doc.data()?['croquetasEspeciales'] as num?)?.toInt() ?? 0,
        );
  }

  Future<void> updateUser(UserProfileModel user) async {
    // El inventario y los puntos los guardan la tienda y la ruleta: aquí se
    // pisarían con valores viejos.
    final fields =
        user.toMap()
          ..remove('inventario')
          ..remove('habipoints');
    await _usersRef.doc(user.id).update(fields);
  }
}
