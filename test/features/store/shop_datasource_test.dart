import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:per_habit/features/store/data/datasources/shop_datasource.dart';
import 'package:per_habit/features/store/presentation/controllers/shop_provider.dart';

import '../fake_firestore.dart';

Json item(String id, String category, int cantidad) => {
  'id': id,
  'nombre': 'Nombre $id',
  'descripcion': '',
  'icono': '',
  'category': category,
  'cantidad': cantidad,
};

/// Copia los documentos: el falso los cambia en el sitio.
Map<String, Json> copy(FakeFirestore db) => {
  for (final MapEntry(:key, :value) in db.docs.entries) key: {...value},
};

void main() {
  late FakeFirestore db;
  late ShopDatasourceImpl shop;

  setUp(() {
    db =
        FakeFirestore()
          ..docs['users/ana'] = {'habipoints': 100}
          ..docs['shop/pack'] = {
            'id': 'pack',
            'name': 'Paquete',
            'price': 60,
            'content': [
              item('ducky', 'mascota', 1),
              item('manzana', 'alimento', 2),
              item('manzana', 'alimento', 1),
            ],
          }
          ..docs['shop/oro'] = {
            'id': 'oro',
            'name': 'Pato de oro',
            'price': 1,
            'moneda': 'dinero',
            'content': [item('oro', 'mascota', 1)],
          };
    shop = ShopDatasourceImpl(db);
  });

  test('comprar resta el precio y suma el paquete al inventario', () async {
    db.docs['users/ana/inventory/manzana'] = item('manzana', 'alimento', 4);

    await shop.purchaseShopItem('ana', 'pack');

    expect(db.docs['users/ana'], {'habipoints': 40});
    expect(db.docs['users/ana/inventory/ducky'], item('ducky', 'mascota', 1));
    expect(
      db.docs['users/ana/inventory/manzana'],
      item('manzana', 'alimento', 7),
    );
  });

  test('sin saldo suficiente no cambia nada', () async {
    db.docs['users/ana'] = {'habipoints': 59};
    final before = copy(db);

    await expectLater(shop.purchaseShopItem('ana', 'pack'), throwsException);

    expect(db.docs, before);
    expect(db.docs['users/ana'], {'habipoints': 59});
  });

  test('una entrada de dinero real no se puede comprar', () async {
    final before = copy(db);

    await expectLater(shop.purchaseShopItem('ana', 'oro'), throwsException);

    expect(db.docs, before);
    expect(db.docs['users/ana'], {'habipoints': 100});
  });

  test('la tienda de HabiPoints no enseña las de dinero real', () async {
    final container = ProviderContainer(
      overrides: [shopDatasourceProvider.overrideWithValue(shop)],
    );
    addTearDown(container.dispose);

    final items = await container.read(shopItemsStreamProvider.future);

    expect(items.map((i) => i.id), ['pack']);
  });

  group('migración del inventario antiguo', () {
    setUp(() {
      db.docs['users/ana'] = {
        'habipoints': 5,
        'inventario': {
          'userId': 'ana',
          'mascotas': [item('ducky', 'mascota', 1)],
          'alimentos': [item('manzana', 'alimento', 2)],
        },
      };
      db.docs['users/ana/inventory/manzana'] = item('manzana', 'alimento', 3);
    });

    test('suma los objetos a la subcolección y borra el campo', () async {
      await shop.migrateLegacyInventory('ana');

      expect(db.docs['users/ana'], {'habipoints': 5});
      expect(db.docs['users/ana/inventory/ducky'], item('ducky', 'mascota', 1));
      expect(
        db.docs['users/ana/inventory/manzana'],
        item('manzana', 'alimento', 5),
      );
    });

    test('repetirla no duplica nada', () async {
      await shop.migrateLegacyInventory('ana');
      final after = copy(db);

      await shop.migrateLegacyInventory('ana');

      expect(db.docs, after);
    });

    test('si falla no se pierde el inventario antiguo', () async {
      db.error = Exception('sin conexión');
      final before = copy(db);

      await expectLater(shop.migrateLegacyInventory('ana'), throwsException);

      expect(db.docs, before);
    });

    test('un usuario sin campo antiguo no cambia', () async {
      db.docs['users/beto'] = {'habipoints': 1};

      await shop.migrateLegacyInventory('beto');

      expect(db.docs['users/beto'], {'habipoints': 1});
    });
  });
}
