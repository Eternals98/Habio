import 'package:per_habit/features/user/domain/entities/user_profile.dart';

abstract class UserRepository {
  /// Crea el perfil solo si no existe y devuelve el que queda guardado.
  Future<UserProfile> createUserProfile(UserProfile profile);

  /// Devuelve `null` solo si el perfil no existe; si falla la lectura, lanza.
  Future<UserProfile?> getUserProfile(String uid);

  /// Croquetas especiales que tiene el usuario.
  Stream<int> watchCroquetas(String uid);
  Future<void> updateUserProfile(UserProfile profile);
}
