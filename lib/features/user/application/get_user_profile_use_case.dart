import 'package:per_habit/features/user/domain/entities/user_profile.dart';
import 'package:per_habit/features/user/domain/repositories/user_repository.dart';

/// Caso de uso: obtener el perfil del usuario, creándolo si no existe
class GetUserProfileUseCase {
  final UserRepository repository;

  GetUserProfileUseCase(this.repository);

  Future<UserProfile> call({required String uid, required String email}) async {
    return await repository.getUserProfile(uid) ??
        await repository.createUserProfile(
          UserProfile.initial(id: uid, email: email),
        );
  }
}
