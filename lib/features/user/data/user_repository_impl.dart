import 'package:per_habit/features/user/data/datasources/user_firebase_datasource.dart';
import 'package:per_habit/features/user/data/mappers/user_profile_mapper.dart';
import 'package:per_habit/features/user/domain/entities/user_profile.dart';
import 'package:per_habit/features/user/domain/repositories/user_repository.dart';

class UserRepositoryImpl implements UserRepository {
  final UserFirestoreDatasource _datasource;

  UserRepositoryImpl(this._datasource);

  @override
  Future<UserProfile> createUserProfile(UserProfile profile) async {
    final model = UserProfileMapper.toModel(profile);
    return UserProfileMapper.fromModel(await _datasource.createUser(model));
  }

  @override
  Future<UserProfile?> getUserProfile(String uid) async {
    final model = await _datasource.getUser(uid);
    return model == null ? null : UserProfileMapper.fromModel(model);
  }

  @override
  Stream<int> watchCroquetas(String uid) => _datasource.watchCroquetas(uid);

  @override
  Future<void> updateUserProfile(UserProfile profile) {
    final model = UserProfileMapper.toModel(profile);
    return _datasource.updateUser(model);
  }
}
