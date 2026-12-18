import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:per_habit/core/config/present/screens/tabs/catalogo_tab.dart';
import 'package:per_habit/core/config/providers/config_provider.dart';
import 'package:per_habit/core/config/services/item_service.dart';
import 'package:per_habit/features/auth/domain/entities/auth_user.dart';
import 'package:per_habit/features/auth/domain/repositories/auth_repository.dart';
import 'package:per_habit/features/auth/presentation/controllers/auth_providers.dart';
import 'package:per_habit/features/habit/presentation/controllers/habit_provider.dart';
import 'package:per_habit/features/inventary/data/models/items_model.dart';
import 'package:per_habit/features/inventary/presentation/screens/inventary_screen.dart';
import 'package:per_habit/features/store/data/datasources/shop_datasource.dart';
import 'package:per_habit/features/store/data/models/catalogo_item_model.dart';
import 'package:per_habit/features/store/presentation/controllers/shop_provider.dart';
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

class _FakeUsers extends Fake implements UserRepository {
  @override
  Stream<int> watchCroquetas(String uid) => Stream.value(0);
}

CatalogItemModel catalog(
  String id, {
  bool wheelEnabled = false,
  int wheelWeight = 1,
  List<String>? fuentes,
}) => CatalogItemModel(
  id: id,
  nombre: id,
  descripcion: '',
  icono: '',
  category: 'alimento',
  wheelEnabled: wheelEnabled,
  wheelWeight: wheelWeight,
  fuentes: fuentes,
);

void main() {
  late FakeFirestore db;

  setUp(() => db = FakeFirestore()..docs['users/ana'] = {'habipoints': 10});

  List<Override> overrides() => [
    firestoreProvider.overrideWithValue(db),
    authRepositoryProvider.overrideWithValue(_FakeAuth()),
    userRepositoryProvider.overrideWithValue(_FakeUsers()),
    userStreamProvider.overrideWith(
      (ref, uid) => Stream.value(UserProfile.initial(id: uid, email: '')),
    ),
  ];

  test('una mascota comprada se puede poner en un hábito', () async {
    db.docs['shop/ducky'] = {
      'id': 'ducky',
      'name': 'Ducky',
      'price': 10,
      'content': [item('ducky', 'mascota', 1)],
    };
    final container = ProviderContainer(overrides: overrides());
    addTearDown(container.dispose);
    container.listen(allowedPetIdsProvider, (_, __) {});
    await pumpEventQueue();
    expect(container.read(allowedPetIdsProvider), {'teddy'});

    await ShopDatasourceImpl(db).purchaseShopItem('ana', 'ducky');
    await pumpEventQueue();

    expect(container.read(allowedPetIdsProvider), {'teddy', 'ducky'});
  });

  group('pantalla de inventario', () {
    Widget app() => ProviderScope(
      overrides: overrides(),
      child: const MaterialApp(home: InventaryScreen()),
    );

    testWidgets('agrupa por categoría y oculta los que tienen 0', (
      tester,
    ) async {
      db.docs['users/ana/inventory/ducky'] = item('ducky', 'mascota', 1);
      db.docs['users/ana/inventory/manzana'] = item('manzana', 'alimento', 2);
      db.docs['users/ana/inventory/pera'] = item('pera', 'alimento', 0);

      await tester.pumpWidget(app());
      expect(find.byType(CircularProgressIndicator), findsWidgets);
      expect(find.text('Nombre ducky'), findsNothing);
      await tester.pumpAndSettle();

      expect(find.text('Nombre ducky'), findsOneWidget);
      expect(find.text('Nombre manzana'), findsOneWidget);
      expect(find.text('Nombre pera'), findsNothing);
      expect(
        tester.getTopLeft(find.text('Mascotas').last).dy,
        lessThan(tester.getTopLeft(find.text('Nombre ducky')).dy),
      );
      expect(
        tester.getTopLeft(find.text('Alimentos').last).dy,
        lessThan(tester.getTopLeft(find.text('Nombre manzana')).dy),
      );
      expect(
        tester.getTopLeft(find.text('Nombre ducky')).dy,
        lessThan(tester.getTopLeft(find.text('Alimentos').last).dy),
      );
    });

    testWidgets('sin objetos lo dice', (tester) async {
      db.docs['users/ana/inventory/pera'] = item('pera', 'alimento', 0);

      await tester.pumpWidget(app());
      await tester.pumpAndSettle();

      expect(find.text('No tienes objetos todavía.'), findsOneWidget);
    });

    testWidgets('si falla la lectura lo dice en español y deja reintentar', (
      tester,
    ) async {
      var reads = 0;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            ...overrides(),
            userInventoryStreamProvider.overrideWith(
              (ref, uid) =>
                  ++reads == 1
                      ? Stream.error(Exception('cloud_firestore/unavailable'))
                      : Stream.value([
                        ItemModel.fromMap(item('ducky', 'mascota', 1)),
                      ]),
            ),
          ],
          child: const MaterialApp(home: InventaryScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('No se pudo cargar el inventario.'), findsOneWidget);
      expect(find.textContaining('unavailable'), findsNothing);

      await tester.tap(find.text('Reintentar'));
      await tester.pumpAndSettle();

      expect(find.text('Nombre ducky'), findsOneWidget);
    });

    testWidgets('con un filtro sin objetos lo dice', (tester) async {
      db.docs['users/ana/inventory/ducky'] = item('ducky', 'mascota', 1);

      await tester.pumpWidget(app());
      await tester.pumpAndSettle();
      final fondos = find.widgetWithText(ElevatedButton, 'Fondos');
      await tester.ensureVisible(fondos);
      await tester.tap(fondos);
      await tester.pump();

      expect(find.text('No tienes objetos de esta categoría.'), findsOneWidget);
    });
  });

  test('la ruleta mira fuentes y, si faltan, wheelEnabled', () {
    final pool = wheelPool([
      catalog('viejo_si', wheelEnabled: true),
      catalog('viejo_no'),
      catalog('ruleta', fuentes: ['tienda', 'ruleta']),
      catalog('solo_tienda', wheelEnabled: true, fuentes: ['tienda']),
      catalog('solo_evento', fuentes: ['evento']),
      catalog('sin_peso', fuentes: ['ruleta'], wheelWeight: 0),
    ]);

    expect(pool.map((c) => c.id), ['viejo_si', 'ruleta']);
  });

  testWidgets('el panel marca las fuentes de un objeto', (tester) async {
    final it = catalog('manzana', wheelEnabled: true, wheelWeight: 3);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          catalogItemsStreamProvider.overrideWith((ref) => Stream.value([it])),
          petTypesStreamProvider.overrideWith((ref) => Stream.value([])),
          catalogItemServiceProvider.overrideWithValue(
            CatalogItemService(db: db, collectionPath: 'catalogItems'),
          ),
        ],
        child: const MaterialApp(home: Scaffold(body: CatalogTab())),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Fuentes'));
    await tester.pumpAndSettle();
    Finder inDialog(String label) => find.descendant(
      of: find.byType(AlertDialog),
      matching: find.widgetWithText(CheckboxListTile, label),
    );
    CheckboxListTile box(String label) => tester.widget(inDialog(label));
    expect(box('Ruleta').value, isTrue); // objeto antiguo con wheelEnabled
    expect(box('Tienda').value, isFalse);
    await tester.tap(inDialog('Tienda'));
    await tester.tap(inDialog('Ruleta'));
    await tester.pump();
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();

    expect(db.docs['catalogItems/manzana'], {
      ...it.toMap(),
      'fuentes': ['tienda'],
      'wheelEnabled': false,
    });
    expect(find.byType(AlertDialog), findsNothing);
  });
}
