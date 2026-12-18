import 'package:firebase_core/firebase_core.dart' show FirebaseException;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:per_habit/features/auth/presentation/controllers/auth_providers.dart';
import 'package:per_habit/features/navigation/presentation/widgets/app_bar_actions.dart';
import 'package:per_habit/features/store/data/datasources/shop_datasource.dart';
import 'package:per_habit/features/store/domain/entities/shop_item.dart';
import 'package:per_habit/features/store/presentation/controllers/shop_provider.dart';
import 'package:per_habit/features/store/presentation/widgets/item_list.dart';

/// Aviso en español para un fallo al comprar; nunca el error en bruto.
String purchaseErrorMessage(Object error) => switch (error) {
  PurchaseError(:final message) => message,
  FirebaseException(code: 'unavailable' || 'network-request-failed') =>
    'Sin conexión. Revisa tu internet e inténtalo de nuevo.',
  _ => 'No se pudo comprar. Inténtalo de nuevo.',
};

class ShopScreen extends ConsumerStatefulWidget {
  const ShopScreen({super.key});

  @override
  ConsumerState<ShopScreen> createState() => _ShopScreenState();
}

class _ShopScreenState extends ConsumerState<ShopScreen> {
  String? _selectedCategory;
  bool _buying = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final category = GoRouterState.of(context).uri.queryParameters['category'];
    if (category != null &&
        category == 'habipoints' &&
        _selectedCategory != 'habipoints') {
      setState(() => _selectedCategory = 'habipoints');
    }
  }

  @override
  Widget build(BuildContext context) {
    final userId = ref.watch(
      authControllerProvider.select((auth) => auth.user?.uid),
    );
    if (userId == null) {
      return const Scaffold(
        body: Center(
          child: Text('Por favor, inicia sesión para ver la tienda.'),
        ),
      );
    }

    final shopItemsState = ref.watch(shopItemsStreamProvider);
    ref.watch(userProvider(userId));

    return Scaffold(
      appBar: AppBar(
        title: const Text('Tienda'),
        actions: const [AppBarActions()],
      ),
      body: Column(
        children: [
          _buildCategoryButtons(),
          Expanded(
            child: shopItemsState.when(
              data:
                  (shopItems) => ShopItemList(
                    shopItems: shopItems,
                    selectedCategory: _selectedCategory,
                    onPurchase: (shopItem) => _onPurchase(shopItem),
                  ),
              loading: () => const Center(child: CircularProgressIndicator()),
              error:
                  (_, __) => Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text('No se pudo cargar la tienda.'),
                        const SizedBox(height: 8),
                        ElevatedButton(
                          onPressed:
                              () => ref.invalidate(shopItemsStreamProvider),
                          child: const Text('Reintentar'),
                        ),
                      ],
                    ),
                  ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCategoryButtons() {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.all(8.0),
      child: Row(
        children: [
          _buildCategoryButton(null, 'Todos'),
          _buildCategoryButton('oferta', 'Ofertas'),
          _buildCategoryButton('mascota', 'Mascotas'),
          _buildCategoryButton('alimento', 'Alimentos'),
          _buildCategoryButton('accesorio', 'Accesorios'),
          _buildCategoryButton('decoracion', 'Decoraciones'),
          _buildCategoryButton('fondo', 'Fondos'),
          _buildCategoryButton('habipoints', 'HabiPoints'),
        ],
      ),
    );
  }

  Widget _buildCategoryButton(String? category, String label) {
    final isSelected = _selectedCategory == category;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4.0),
      child: Semantics(
        selected: isSelected,
        child: ElevatedButton(
          onPressed: () {
            setState(() {
              _selectedCategory = category;
            });
          },
          style: ElevatedButton.styleFrom(
            backgroundColor: isSelected ? Theme.of(context).primaryColor : null,
            foregroundColor: isSelected ? Colors.white : null,
          ),
          child: Text(label),
        ),
      ),
    );
  }

  void _onPurchase(ShopItem shopItem) async {
    if (_buying) return; // un doble toque no compra dos veces
    final userId = ref.read(authControllerProvider).user?.uid ?? '';
    if (userId.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Por favor, inicia sesión para comprar.')),
      );
      return;
    }
    _buying = true;
    try {
      if (shopItem.name.contains('HabiPoints')) {
        final amount = _getHabiPointsAmount(shopItem);
        if (amount == null) return;
        await ref.read(
          purchaseHabiPointsProvider(
            PurchaseHabiPointsParams(userId, amount),
          ).future,
        );
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Compraste $amount HabiPoints')),
          );
        }
      } else {
        await ref.read(
          purchaseShopItemProvider(
            PurchaseShopItemParams(userId, shopItem),
          ).future,
        );
        if (mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text('Compraste ${shopItem.name}')));
        }
      }
    } catch (e) {
      debugPrint('Error al comprar: $e');
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(purchaseErrorMessage(e))));
      }
    } finally {
      _buying = false;
    }
  }

  int? _getHabiPointsAmount(ShopItem shopItem) {
    final packages = {
      '100 HabiPoints': 100,
      '500 HabiPoints': 500,
      '1000 HabiPoints': 1000,
    };
    return packages[shopItem.name];
  }
}
