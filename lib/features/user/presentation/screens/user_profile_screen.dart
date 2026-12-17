import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:per_habit/features/auth/presentation/controllers/auth_providers.dart';
import 'package:per_habit/features/navigation/presentation/widgets/app_bar_actions.dart';
import 'package:per_habit/features/user/presentation/controllers/user_provider.dart';
import 'package:per_habit/features/user/presentation/widgets/user_profile_form.dart';

class UserProfileScreen extends ConsumerStatefulWidget {
  const UserProfileScreen({super.key});

  @override
  ConsumerState<UserProfileScreen> createState() => _UserProfileScreenState();
}

class _UserProfileScreenState extends ConsumerState<UserProfileScreen> {
  @override
  Widget build(BuildContext context) {
    final userState = ref.watch(userControllerProvider);
    final authState = ref.watch(authControllerProvider);

    if (authState.user == null) {
      return Scaffold(
        body: Center(
          child:
              authState.loading
                  ? const CircularProgressIndicator()
                  : const Text('Sesión no iniciada'),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Perfil de usuario'),
        actions: [
          const AppBarActions(), // puedes dejarlo
          IconButton(
            icon: const Icon(Icons.admin_panel_settings),
            onPressed: () => context.go('/admin'),
          ),
        ],
      ),
      body: userState.when(
        data:
            (profile) =>
                profile == null
                    ? const Center(child: Text('Perfil no encontrado'))
                    : Padding(
                      padding: const EdgeInsets.all(16),
                      child: UserProfileForm(profile: profile),
                    ),
        loading: () => const Center(child: CircularProgressIndicator()),
        error:
            (_, __) => const Center(
              child: Text(
                'Hubo un problema con tu perfil. Revisa tu internet y vuelve a abrir la app.',
                textAlign: TextAlign.center,
              ),
            ),
      ),
    );
  }
}
