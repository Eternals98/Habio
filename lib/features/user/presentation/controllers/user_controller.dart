import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:per_habit/features/auth/domain/entities/auth_user.dart';
import 'package:per_habit/features/user/application/get_user_profile_use_case.dart';
import 'package:per_habit/features/user/application/update_user_profile_use_case.dart';
import 'package:per_habit/features/user/domain/entities/user_profile.dart';

/// Estado del perfil de usuario
typedef UserState = AsyncValue<UserProfile?>;

class UserController extends StateNotifier<UserState> {
  final GetUserProfileUseCase getUserProfile;
  final UpdateUserProfileUseCase updateUserProfile;
  final AuthUser? user;

  UserController({
    required this.getUserProfile,
    required this.updateUserProfile,
    required this.user,
    required bool authLoading,
  }) : super(const AsyncValue.loading()) {
    // Durante el registro hay sesión, pero el perfil aún no se ha creado.
    if (!authLoading) _loadProfile();
  }

  Future<void> _loadProfile() async {
    final user = this.user;
    if (user == null) {
      state = const AsyncValue.data(null);
      return;
    }
    try {
      final profile = await getUserProfile(
        uid: user.uid,
        email: user.email,
      );
      if (!mounted) return;
      state = AsyncValue.data(profile);
    } catch (e, stackTrace) {
      if (!mounted) return;
      state = AsyncValue.error(e, stackTrace);
    }
  }

  Future<void> updateProfile(UserProfile newProfile) async {
    state = const AsyncValue.loading();
    try {
      await updateUserProfile(newProfile);
      if (!mounted) return;
      state = AsyncValue.data(newProfile);
    } catch (e, stackTrace) {
      if (!mounted) return;
      state = AsyncValue.error(e, stackTrace);
    }
  }
}
