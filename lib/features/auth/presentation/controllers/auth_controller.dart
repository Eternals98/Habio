import 'dart:async';

import 'package:firebase_core/firebase_core.dart' show FirebaseException;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:per_habit/features/auth/application/login_case_use_case.dart';
import 'package:per_habit/features/auth/application/register_use_case.dart';
import 'package:per_habit/features/auth/application/reset_password_use_case.dart';
import 'package:per_habit/features/auth/domain/entities/auth_user.dart';
import 'package:per_habit/features/auth/domain/repositories/auth_repository.dart';


/// Traduce un error de autenticación a un mensaje sencillo.
/// El de credenciales no dice si el correo existe.
String authErrorMessage(Object error) {
  return switch (error is FirebaseException ? error.code : null) {
    'email-already-in-use' =>
      'Ese correo ya está registrado. Inicia sesión o usa otro.',
    'invalid-credential' ||
    'invalid-login-credentials' ||
    'user-not-found' ||
    'wrong-password' => 'Correo o contraseña incorrectos.',
    'weak-password' =>
      'La contraseña es muy débil. Usa una más larga, con letras y números.',
    'invalid-email' => 'El correo no es válido. Revísalo.',
    'network-request-failed' ||
    'unavailable' => 'Sin conexión. Revisa tu internet e inténtalo de nuevo.',
    'too-many-requests' =>
      'Demasiados intentos. Espera unos minutos y vuelve a probar.',
    _ => 'Algo salió mal. Inténtalo de nuevo.',
  };
}

/// Estado del controlador de autenticación
class AuthState {
  final bool loading;
  final AuthUser? user;
  final String? error;

  const AuthState({
    this.loading = false,
    this.user,
    this.error,
  });

  AuthState copyWith({
    bool? loading,
    AuthUser? user,
    String? error,
  }) {
    return AuthState(
      loading: loading ?? this.loading,
      user: user ?? this.user,
      error: error,
    );
  }
}

/// Controlador de autenticación con lógica desacoplada de la UI
class AuthController extends StateNotifier<AuthState> {
  final LoginUseCase loginUseCase;
  final RegisterUseCase registerUseCase;
  final ResetPasswordUseCase resetPasswordUseCase;
  final AuthRepository repository;
  late final StreamSubscription<AuthUser?> _authSubscription;

  AuthController({
    required this.loginUseCase,
    required this.registerUseCase,
    required this.resetPasswordUseCase,
    required this.repository,
  }) : super(const AuthState(loading: true)) {
    // Única fuente de `user`. Hasta el primer evento se está restaurando la
    // sesión; después, `loading` pertenece a la operación en curso.
    var restoring = true;
    void onUser(AuthUser? user) {
      state = AuthState(loading: state.loading && !restoring, user: user);
      restoring = false;
    }

    _authSubscription = repository.authStateChanges().listen(
      onUser,
      onError: (_) => onUser(null),
    );
  }

  @override
  void dispose() {
    _authSubscription.cancel();
    super.dispose();
  }

  Future<void> login(String email, String password) async {
    state = state.copyWith(loading: true, error: null);
    try {
      await loginUseCase(email: email, password: password);
      state = state.copyWith(loading: false);
    } catch (e) {
      state = state.copyWith(loading: false, error: authErrorMessage(e));
    }
  }

  Future<void> register(String email, String password) async {
    state = state.copyWith(loading: true, error: null);
    try {
      await registerUseCase(email: email, password: password);
      state = state.copyWith(loading: false);
    } catch (e) {
      state = state.copyWith(loading: false, error: authErrorMessage(e));
    }
  }

  Future<void> resetPassword(String email) async {
    state = state.copyWith(loading: true, error: null);
    try {
      await resetPasswordUseCase(email: email);
      state = state.copyWith(loading: false);
    } catch (e) {
      // Un correo sin cuenta se trata como enviado para no revelarlo.
      final noAccount = e is FirebaseException && e.code == 'user-not-found';
      state = state.copyWith(
        loading: false,
        error: noAccount ? null : authErrorMessage(e),
      );
    }
  }

  Future<void> logout() async {
    state = state.copyWith(loading: true, error: null);
  try {
    await repository.logout(); // Cierra sesión en Firebase
    state = const AuthState(user: null, loading: false);
  } catch (e) {
    state = state.copyWith(
      loading: false,
      error: 'No se pudo cerrar la sesión. Sigue abierta, inténtalo de nuevo.',
    );
  }
  }
}
