import 'package:firebase_core/firebase_core.dart' show FirebaseException;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:per_habit/features/auth/domain/entities/auth_user.dart';
import 'package:per_habit/features/auth/domain/repositories/auth_repository.dart';
import 'package:per_habit/features/auth/presentation/controllers/auth_providers.dart';
import 'package:per_habit/features/store/data/datasources/shop_datasource.dart';
import 'package:per_habit/features/store/presentation/controllers/shop_provider.dart';
import 'package:per_habit/features/store/presentation/screens/shop_screen.dart';
import 'package:per_habit/features/user/domain/entities/user_profile.dart';
import 'package:per_habit/features/user/domain/repositories/user_repository.dart';
import 'package:per_habit/features/user/presentation/controllers/user_provider.dart';

import '../fake_firestore.dart';
import 'shop_datasource_test.dart' show item;

class _FakeAuth extends Fake implements AuthRepository {
  @override
  Stream<AuthUser?> authStateChanges() =>
      Stream.value(const AuthUser(uid: 'ana', email: 'ana@test.com'));
}

class _FakeUsers extends Fake implements UserRepository {}

void main() {
  late FakeFirestore db;

  setUp(() {
    db =
        FakeFirestore()
          ..docs['users/ana'] = {'habipoints': 5}
          ..docs['shop/ducky'] = {
            'name': 'Ducky',
            'price': 10,
            'content': [item('ducky', 'mascota', 1)],
          };
  });

  Widget app() => ProviderScope(
    overrides: [
      shopDatasourceProvider.overrideWithValue(ShopDatasourceImpl(db)),
      authRepositoryProvider.overrideWithValue(_FakeAuth()),
      userRepositoryProvider.overrideWithValue(_FakeUsers()),
      userProvider.overrideWith(
        (ref, uid) async => UserProfile.initial(id: uid, email: ''),
      ),
      userStreamProvider.overrideWith(
        (ref, uid) => Stream.value(UserProfile.initial(id: uid, email: '')),
      ),
    ],
    child: MaterialApp.router(
      routerConfig: GoRouter(
        routes: [GoRoute(path: '/', builder: (_, __) => const ShopScreen())],
      ),
    ),
  );

  testWidgets('comprar sin saldo avisa en español y no cambia nada', (
    tester,
  ) async {
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.shopping_cart));
    await tester.pumpAndSettle();

    expect(find.text('No tienes HabiPoints suficientes.'), findsOneWidget);
    expect(find.textContaining('Exception'), findsNothing);
    expect(db.docs['users/ana'], {'habipoints': 5});
  });

  testWidgets('sin productos lo dice', (tester) async {
    db.docs['shop/ducky']!['moneda'] = 'dinero';

    await tester.pumpWidget(app());
    await tester.pumpAndSettle();

    expect(find.text('Todavía no hay productos.'), findsOneWidget);
  });

  test('los demás fallos no enseñan el error en bruto', () {
    expect(
      purchaseErrorMessage(FirebaseException(plugin: 'x', code: 'unavailable')),
      'Sin conexión. Revisa tu internet e inténtalo de nuevo.',
    );
    // Así llega en web lo que se lanza dentro de una transacción.
    expect(
      purchaseErrorMessage(
        Exception('Dart exception thrown from converted Future.'),
      ),
      'No se pudo comprar. Inténtalo de nuevo.',
    );
    expect(
      purchaseErrorMessage(PurchaseError.unavailable),
      'Este producto no está disponible.',
    );
  });
}
