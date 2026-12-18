// lib/features/store/data/datasources/shop_datasource.dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:per_habit/features/inventary/data/models/items_model.dart';
import 'package:per_habit/features/store/data/models/shop_item_model.dart';
import 'package:per_habit/features/user/data/models/user_profile_model.dart';

// Inventario antiguo (campo dentro del user doc), solo para migrarlo
import 'package:per_habit/features/inventary/data/models/inventory_model.dart';

/// Por qué no se pudo comprar, con el texto para el usuario.
enum PurchaseError implements Exception {
  noFunds('No tienes HabiPoints suficientes.'),
  unavailable('Este producto no está disponible.');

  final String message;
  const PurchaseError(this.message);
}

abstract class ShopDatasource {
  Stream<List<ShopItemModel>> watchShopItems();

  /// Compra la entrada `shop/{shopItemId}` con HabiPoints: resta el precio y
  /// suma su contenido al inventario, todo o nada.
  Future<void> purchaseShopItem(String userId, String shopItemId);

  /// Pasa el campo `inventario` antiguo a `users/{uid}/inventory` y lo borra.
  Future<void> migrateLegacyInventory(String userId);
  Future<void> purchaseHabiPoints(String userId, int amount);
  Future<UserProfileModel> getUser(String userId);

  /// 🔴 Para UI en tiempo real (HabiPoints y demás campos del usuario)
  Stream<UserProfileModel> watchUser(String userId);
}

class ShopDatasourceImpl implements ShopDatasource {
  final FirebaseFirestore firestore;
  ShopDatasourceImpl(this.firestore);

  @override
  Stream<List<ShopItemModel>> watchShopItems() {
    return firestore
        .collection('shop')
        .snapshots()
        .map(
          (snapshot) =>
              snapshot.docs
                  .map(
                    (doc) =>
                        ShopItemModel.fromMap({...doc.data(), 'id': doc.id}),
                  )
                  .toList(),
        );
  }

  @override
  Stream<UserProfileModel> watchUser(String userId) {
    return firestore.collection('users').doc(userId).snapshots().map((snap) {
      if (!snap.exists) {
        throw Exception('Usuario no encontrado');
      }
      return UserProfileModel.fromMap(snap.data()!, userId);
    });
  }

  @override
  Future<UserProfileModel> getUser(String userId) async {
    final doc = await firestore.collection('users').doc(userId).get();
    if (!doc.exists) throw Exception('Usuario no encontrado');
    return UserProfileModel.fromMap(doc.data()!, userId);
  }

  @override
  Future<void> purchaseHabiPoints(String userId, int amount) async {
    final userRef = firestore.collection('users').doc(userId);
    await firestore.runTransaction((tx) async {
      final snap = await tx.get(userRef);
      if (!snap.exists) throw Exception('Usuario no encontrado');
      final user = UserProfileModel.fromMap(snap.data()!, userId);
      tx.update(userRef, {'habipoints': user.habipoints + amount});
    });
  }

  @override
  Future<void> purchaseShopItem(String userId, String shopItemId) async {
    final userRef = firestore.collection('users').doc(userId);
    final shopRef = firestore.collection('shop').doc(shopItemId);

    // Los fallos esperados se devuelven y se lanzan fuera: en web, lo que se
    // lanza dentro de la transacción llega envuelto y sin su tipo.
    final problem = await firestore.runTransaction<PurchaseError?>((tx) async {
      // Precio y contenido se leen del servidor, no de lo que mande el móvil.
      final shopSnap = await tx.get(shopRef);
      if (!shopSnap.exists) return PurchaseError.unavailable;
      final shopItem = ShopItemModel.fromMap(shopSnap.data()!);
      if (shopItem.moneda != 'habipoints' ||
          shopItem.price < 0 ||
          shopItem.content.isEmpty ||
          shopItem.content.any((i) => i.id.isEmpty || i.cantidad <= 0)) {
        return PurchaseError.unavailable;
      }

      final userSnap = await tx.get(userRef);
      if (!userSnap.exists) {
        throw Exception('Usuario no encontrado');
      }
      final user = UserProfileModel.fromMap(userSnap.data()!, userId);
      if (user.habipoints < shopItem.price) return PurchaseError.noFunds;

      await _addToInventory(tx, userId, shopItem.content);
      tx.update(userRef, {'habipoints': user.habipoints - shopItem.price});
      return null;
    });
    if (problem != null) throw problem;
  }

  @override
  Future<void> migrateLegacyInventory(String userId) {
    final userRef = firestore.collection('users').doc(userId);
    return firestore.runTransaction((tx) async {
      final userSnap = await tx.get(userRef);
      final legacy = userSnap.data()?['inventario'];
      if (legacy is! Map<String, dynamic>) return;

      final inventario = InventarioModel.fromMap(legacy);
      await _addToInventory(tx, userId, [
        for (final (category, items) in [
          ('mascota', inventario.mascotas),
          ('alimento', inventario.alimentos),
          ('accesorio', inventario.accesorios),
          ('decoracion', inventario.decoraciones),
          ('fondo', inventario.fondos),
        ])
          for (final item in items)
            // Sin id no se puede guardar; uno así bloquearía la migración.
            if (item.id.isNotEmpty && item.cantidad > 0)
              ItemModel(
                id: item.id,
                nombre: item.nombre,
                descripcion: item.descripcion,
                icono: item.icono,
                cantidad: item.cantidad,
                category: category,
              ),
      ]);
      tx.update(userRef, {'inventario': FieldValue.delete()});
    });
  }

  /// Suma [items] a `users/{uid}/inventory` dentro de [tx]. Lee todo antes de
  /// escribir, como exige Firestore.
  Future<void> _addToInventory(
    Transaction tx,
    String userId,
    List<ItemModel> items,
  ) async {
    final inventory = firestore
        .collection('users')
        .doc(userId)
        .collection('inventory');
    final totals = <String, ItemModel>{};
    for (final item in items) {
      final prev = totals[item.id]?.cantidad ?? 0;
      totals[item.id] = item.copyWith(cantidad: prev + item.cantidad);
    }
    final current = {
      for (final id in totals.keys) id: await tx.get(inventory.doc(id)),
    };
    for (final item in totals.values) {
      final have =
          (current[item.id]!.data()?['cantidad'] as num?)?.toInt() ?? 0;
      tx.set(
        inventory.doc(item.id),
        ItemModel(
          id: item.id,
          nombre: item.nombre,
          descripcion: item.descripcion,
          icono: item.icono,
          cantidad: have + item.cantidad,
          category: item.category,
        ).toMap(),
        SetOptions(merge: true),
      );
    }
  }
}
