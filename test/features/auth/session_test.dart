import 'dart:async';
import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart' show FirebaseAuthException;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:per_habit/core/routes/go_router_refresh.dart';
import 'package:per_habit/features/auth/domain/entities/auth_user.dart';
import 'package:per_habit/features/auth/domain/repositories/auth_repository.dart';
import 'package:per_habit/features/auth/presentation/controllers/auth_controller.dart';
import 'package:per_habit/features/auth/presentation/controllers/auth_providers.dart';
import 'package:per_habit/features/auth/presentation/screens/login_screen.dart';
import 'package:per_habit/features/auth/presentation/screens/register_screen.dart';
import 'package:per_habit/features/auth/presentation/screens/reset_password_screen.dart';
import 'package:per_habit/features/missions/presentation/controllers/missions_provider.dart';
import 'package:per_habit/features/room/domain/entities/room.dart';
import 'package:per_habit/features/room/domain/repositories/room_repository.dart';
import 'package:per_habit/features/room/presentation/controllers/room_providers.dart';
import 'package:per_habit/features/room/presentation/screens/home_screen.dart';
import 'package:per_habit/features/store/presentation/controllers/shop_provider.dart';
import 'package:per_habit/features/user/data/mappers/user_profile_mapper.dart';
import 'package:per_habit/features/user/domain/entities/user_profile.dart';
import 'package:per_habit/features/user/domain/repositories/user_repository.dart';
import 'package:per_habit/features/user/presentation/controllers/user_provider.dart';
import 'package:per_habit/features/user/presentation/screens/user_profile_screen.dart';

const ana = AuthUser(uid: 'ana', email: 'ana@test.com');
const beto = AuthUser(uid: 'beto', email: 'beto@test.com');

UserProfile profileOf(AuthUser user) => UserProfile(
  id: user.uid,
  email: user.email,
  displayName: 'Perfil de ${user.uid}',
  bio: '',
  photoUrl: '',
  habipoints: 0,
);

/// Como Firebase: cada cambio de sesión llega por el stream.
class _FakeAuth extends Fake implements AuthRepository {
  final events = StreamController<AuthUser?>.broadcast();
  AuthUser? current;
  Object? error;

  void emit(AuthUser? user) => events.add(current = user);

  Future<AuthUser> _signIn(String email) async {
    if (error != null) throw error!;
    final user = AuthUser(uid: email.split('@').first, email: email);
    emit(user);
    return user;
  }

  @override
  Stream<AuthUser?> authStateChanges() => events.stream;

  @override
  Future<AuthUser> login({required String email, required String password}) =>
      _signIn(email);

  @override
  Future<AuthUser> register({
    required String email,
    required String password,
  }) => _signIn(email);

  @override
  Future<void> logout() async {
    if (error != null) throw error!;
    emit(null);
  }

  @override
  Future<void> resetPassword({required String email}) async {
    if (error != null) throw error!;
  }
}

class _FakeUsers extends Fake implements UserRepository {
  final profiles = {'ana': profileOf(ana), 'beto': profileOf(beto)};
  final created = <UserProfile>[];

  /// Lo que tarda el servidor en crear o leer un perfil.
  Future<void> Function() server = () async {};

  @override
  Future<UserProfile> createUserProfile(UserProfile profile) async {
    created.add(profile);
    await server();
    return profiles.putIfAbsent(profile.id, () => profile);
  }

  @override
  Future<UserProfile?> getUserProfile(String uid) async {
    final profile = profiles[uid];
    await server();
    return profile;
  }
}

class _FakeRooms extends Fake implements RoomRepository {
  final created = <(String, String)>[];

  @override
  Stream<List<Room>> watchUserRooms(String userId) => Stream.value([]);

  @override
  Future<Room> createRoom(String name, String ownerId) async {
    created.add((name, ownerId));
    return Room(
      id: 'r1',
      name: name,
      ownerId: ownerId,
      members: const [],
      createdAt: DateTime(2024),
      shared: false,
      order: 0,
    );
  }
}

void main() {
  late _FakeAuth auth;
  late _FakeUsers users;
  late _FakeRooms rooms;
  late ProviderContainer container;

  setUp(() {
    auth = _FakeAuth();
    users = _FakeUsers();
    rooms = _FakeRooms();
    container = ProviderContainer(
      overrides: [
        authRepositoryProvider.overrideWithValue(auth),
        userRepositoryProvider.overrideWithValue(users),
        roomRepositoryProvider.overrideWithValue(rooms),
        userStreamProvider.overrideWith(
          (ref, uid) => Stream.value(profileOf(ana)),
        ),
        missionsProvider.overrideWithValue(const AsyncLoading()),
      ],
    );
    addTearDown(container.dispose);
  });

  AuthState session() => container.read(authControllerProvider);
  AuthController controller() =>
      container.read(authControllerProvider.notifier);

  group('sesión', () {
    test('empieza cargando y recupera la sesión guardada', () async {
      expect(session().loading, isTrue);
      expect(session().user, isNull);

      auth.emit(ana);
      await pumpEventQueue();
      expect(session().user, ana);
      expect(session().loading, isFalse);
    });

    test('sin sesión guardada deja de cargar', () async {
      session();
      auth.emit(null);
      await pumpEventQueue();
      expect(session().user, isNull);
      expect(session().loading, isFalse);
    });

    test('cancela la suscripción al cerrarse', () {
      session();
      expect(auth.events.hasListener, isTrue);
      container.dispose();
      expect(auth.events.hasListener, isFalse);
    });

    test(
      'cerrar sesión deja el usuario en null, también desde fuera',
      () async {
        session();
        auth.emit(ana);
        await pumpEventQueue();
        await controller().logout();
        await pumpEventQueue();
        expect(session().user, isNull);
        expect(session().loading, isFalse);

        auth.emit(ana);
        await pumpEventQueue();
        expect(session().user, ana);
        auth.emit(null);
        await pumpEventQueue();
        expect(session().user, isNull);
      },
    );
  });

  group('perfil', () {
    void expectInitial(UserProfile profile, String uid) {
      expect(profile.id, uid);
      expect(profile.email, '$uid@test.com');
      expect(profile.habipoints, 0);
      expect(profile.inventario.mascotas, isEmpty);
    }

    test('al cambiar de cuenta no se ve el anterior', () async {
      final seen = <String?>[];
      container.listen(userControllerProvider, (_, next) {
        seen.add(next.valueOrNull?.id);
      });
      auth.emit(ana);
      await pumpEventQueue();
      expect(seen.last, 'ana');

      // La lectura de ana sigue en camino cuando ya ha entrado beto.
      final slow = Completer<void>();
      users.server = () => slow.future;
      container.invalidate(userControllerProvider);
      await pumpEventQueue();
      auth.emit(null);
      await pumpEventQueue();
      users.server = () async {};
      seen.clear();
      auth.emit(beto);
      await pumpEventQueue();
      slow.complete();
      await pumpEventQueue();

      expect(seen, isNot(contains('ana')));
      expect(seen.last, 'beto');
    });

    test('aparece solo cuando el registro termina de crearlo', () async {
      container.listen(userControllerProvider, (_, __) {});
      auth.emit(null);
      await pumpEventQueue();

      final slow = Completer<void>();
      users.server = () => slow.future;
      final registering = controller().register('nueva@test.com', '123456');
      await pumpEventQueue();
      expect(session().user?.uid, 'nueva');
      expect(container.read(userControllerProvider).isLoading, isTrue);

      slow.complete();
      await registering;
      await pumpEventQueue();
      expect(container.read(userControllerProvider).value?.id, 'nueva');
      expect(users.created, hasLength(1));
      expectInitial(users.created.single, 'nueva');
    });

    test('una cuenta sin perfil lo recibe sin recargar', () async {
      container.listen(userControllerProvider, (_, __) {});
      auth.emit(const AuthUser(uid: 'vieja', email: 'vieja@test.com'));
      await pumpEventQueue();

      expectInitial(users.created.single, 'vieja');
      expect(container.read(userControllerProvider).value?.id, 'vieja');
    });

    test('una cuenta con perfil no escribe nada', () async {
      container.listen(userControllerProvider, (_, __) {});
      auth.emit(ana);
      await pumpEventQueue();

      expect(container.read(userControllerProvider).value?.id, 'ana');
      expect(users.created, isEmpty);
    });

    test('un perfil nuevo se puede convertir para Firestore', () {
      final map = UserProfileMapper.toModel(profileOf(ana)).toMap();
      expect(map['inventario'], containsPair('userId', 'ana'));
    });
  });

  group('mensajes de error', () {
    for (final (code, message) in [
      ('email-already-in-use', 'ya está registrado'),
      ('invalid-credential', 'Correo o contraseña incorrectos.'),
      ('user-not-found', 'Correo o contraseña incorrectos.'),
      ('wrong-password', 'Correo o contraseña incorrectos.'),
      ('weak-password', 'muy débil'),
      ('invalid-email', 'no es válido'),
      ('network-request-failed', 'Sin conexión'),
      ('too-many-requests', 'Demasiados intentos'),
      ('internal-error', 'Algo salió mal'),
    ]) {
      test(code, () async {
        session();
        auth.error = FirebaseAuthException(code: code, message: 'TECHNICAL');
        await controller().login('ana@test.com', '123456');
        expect(session().error, contains(message));
        expect(session().error, isNot(contains('TECHNICAL')));
        expect(session().loading, isFalse);
      });
    }

    test('recuperar contraseña no revela que el correo no existe', () async {
      session();
      auth.error = FirebaseAuthException(code: 'user-not-found');
      await controller().resetPassword('nadie@test.com');
      expect(session().error, isNull);
      expect(session().loading, isFalse);
    });

    test('un error desconocido no enseña texto técnico', () {
      expect(
        authErrorMessage(StateError('TECHNICAL')),
        'Algo salió mal. Inténtalo de nuevo.',
      );
    });
  });

  group('pantallas', () {
    // GoogleFonts busca Poppins en los recursos: se le da una fuente vacía para
    // que no intente descargarla.
    setUp(() {
      final manifest = const StandardMessageCodec().encodeMessage({
        for (final weight in ['Regular', 'SemiBold', 'Bold'])
          'google_fonts/Poppins-$weight.ttf': <Object>[],
      });
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMessageHandler('flutter/assets', (message) async {
            final key = utf8.decode(message!.buffer.asUint8List());
            return key == 'AssetManifest.bin' ? manifest : ByteData(1);
          });
    });

    Future<void> open(WidgetTester tester, String location) async {
      tester.view
        ..physicalSize = const Size(1200, 1600)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final refresh = GoRouterRefreshStream(auth.events.stream);
      addTearDown(refresh.dispose);
      // Misma regla que AppRouter, que no se puede abrir sin Firebase.
      final router = GoRouter(
        initialLocation: location,
        refreshListenable: refresh,
        redirect: (_, state) {
          final path = state.uri.path;
          final isAuthRoute = path == '/login' || path == '/register';
          if (auth.current != null && isAuthRoute) return '/home';
          return null;
        },
        routes: [
          for (final (path, screen) in [
            ('/login', const LoginScreen()),
            ('/register', const RegisterScreen()),
            ('/reset-password', const ResetPasswordScreen()),
            ('/profile', const UserProfileScreen()),
            ('/home', const HomeScreen()),
          ])
            GoRoute(
              path: path,
              name: path.substring(1),
              builder: (_, __) => screen,
            ),
        ],
      );
      addTearDown(router.dispose);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await tester.pump();
    }

    Future<void> submit(WidgetTester tester, String button) async {
      final fields = find.byType(TextFormField);
      await tester.enterText(fields.first, 'nueva@test.com');
      for (var i = 1; i < fields.evaluate().length; i++) {
        await tester.enterText(fields.at(i), '123456');
      }
      await tester.tap(find.widgetWithText(ElevatedButton, button));
      await tester.pumpAndSettle();
    }

    for (final (path, waiting) in [
      ('/home', 'Aún no tienes lugares.'),
      ('/profile', 'Sesión no iniciada'),
    ]) {
      testWidgets('$path carga mientras se restaura la sesión', (tester) async {
        await open(tester, path);
        await tester.pump();
        expect(find.text(waiting), findsNothing);
        expect(find.byType(CircularProgressIndicator), findsWidgets);

        auth.emit(ana);
        await tester.pumpAndSettle();
        expect(find.text('Perfil de ana'), findsOneWidget);
        expect(find.byType(CircularProgressIndicator), findsNothing);
      });
    }

    testWidgets('tras registrarse llega al inicio y crea una sala', (
      tester,
    ) async {
      await open(tester, '/register');
      auth.emit(null);
      await tester.pumpAndSettle();
      // El router cambia de pantalla antes de que el registro termine.
      users.server = () => Future.delayed(const Duration(seconds: 1));
      await submit(tester, 'Registrarse');
      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();

      expect(find.byType(HomeScreen), findsOneWidget);
      expect(find.textContaining('Inicia sesión'), findsNothing);

      await tester.tap(find.byIcon(Icons.add));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Estudio');
      await tester.tap(find.text('Crear'));
      await tester.pumpAndSettle();
      expect(rooms.created, [('Estudio', 'nueva')]);
    });

    testWidgets('el botón de salir lleva al login', (tester) async {
      await open(tester, '/home');
      auth.emit(ana);
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.logout));
      await tester.pumpAndSettle();

      expect(find.byType(LoginScreen), findsOneWidget);
      expect(session().user, isNull);
    });

    testWidgets('si falla el cierre de sesión avisa y no sale', (tester) async {
      await open(tester, '/home');
      auth.emit(ana);
      await tester.pumpAndSettle();
      auth.error = StateError('TECHNICAL');
      await tester.tap(find.byIcon(Icons.logout));
      await tester.pumpAndSettle();

      expect(
        find.textContaining('No se pudo cerrar la sesión'),
        findsOneWidget,
      );
      expect(find.byType(HomeScreen), findsOneWidget);
      expect(session().user, ana);
    });

    testWidgets('si no se puede crear el perfil lo dice sin texto técnico', (
      tester,
    ) async {
      users.server = () async {
        if (users.created.isNotEmpty) throw StateError('TECHNICAL');
      };
      await open(tester, '/profile');
      auth.emit(const AuthUser(uid: 'vieja', email: 'vieja@test.com'));
      await tester.pumpAndSettle();

      expect(users.created, hasLength(1));
      expect(find.textContaining('Hubo un problema'), findsOneWidget);
      expect(find.textContaining('TECHNICAL'), findsNothing);
    });

    for (final (path, button, code, message) in [
      (
        '/register',
        'Registrarse',
        'email-already-in-use',
        'Ese correo ya está registrado. Inicia sesión o usa otro.',
      ),
      (
        '/login',
        'Iniciar sesión',
        'invalid-credential',
        'Correo o contraseña incorrectos.',
      ),
      (
        '/reset-password',
        'Enviar enlace',
        'too-many-requests',
        'Demasiados intentos. Espera unos minutos y vuelve a probar.',
      ),
    ]) {
      testWidgets('$path muestra el error y conserva el texto', (tester) async {
        await open(tester, path);
        auth.emit(null);
        await tester.pumpAndSettle();
        auth.error = FirebaseAuthException(code: code);
        await submit(tester, button);

        expect(find.text(message), findsOneWidget);
        expect(find.text('nueva@test.com'), findsOneWidget);
        final fields = tester.widgetList<EditableText>(
          find.byType(EditableText),
        );
        expect(
          fields.skip(1).map((f) => f.controller.text),
          everyElement('123456'),
        );
      });
    }
  });
}
