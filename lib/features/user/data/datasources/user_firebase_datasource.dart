import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:per_habit/features/user/data/models/user_profile_model.dart';

class UserFirestoreDatasource {
  final _usersRef = FirebaseFirestore.instance.collection('users');

  Future<void> createUser(UserProfileModel user) async {
    await _usersRef.doc(user.id).set(user.toMap());
  }

  Future<UserProfileModel?> getUser(String uid) async {
    final doc = await _usersRef.doc(uid).get();
    if (!doc.exists) return null;
    return UserProfileModel.fromMap(doc.data()!, doc.id);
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
