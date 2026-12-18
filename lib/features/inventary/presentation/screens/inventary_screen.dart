// lib/features/inventary/presentation/screens/inventary_screen.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:per_habit/core/config/providers/config_provider.dart';
import 'package:per_habit/features/auth/presentation/controllers/auth_providers.dart';
import 'package:per_habit/features/inventary/data/models/items_model.dart';
import 'package:per_habit/features/inventary/presentation/widgets/item_list.dart';
import 'package:per_habit/features/navigation/presentation/widgets/app_bar_actions.dart';
import 'package:per_habit/features/user/presentation/controllers/user_provider.dart';

class InventaryScreen extends ConsumerStatefulWidget {
  const InventaryScreen({super.key});

  @override
  ConsumerState<InventaryScreen> createState() => _InventaryScreenState();
}

class _InventaryScreenState extends ConsumerState<InventaryScreen> {
  String? _selectedCategory;

  @override
  Widget build(BuildContext context) {
    final uid = ref.watch(
      authControllerProvider.select((auth) => auth.user?.uid),
    );
    final AsyncValue<List<ItemModel>> state =
        uid == null
            ? const AsyncLoading()
            : ref.watch(userInventoryStreamProvider(uid));
    final croquetas = ref.watch(croquetasProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Inventario'),
        actions: const [AppBarActions()],
      ),
      body: state.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error:
            (_, __) => Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('No se pudo cargar el inventario.'),
                  const SizedBox(height: 8),
                  ElevatedButton(
                    onPressed:
                        () => ref.invalidate(userInventoryStreamProvider(uid!)),
                    child: const Text('Reintentar'),
                  ),
                ],
              ),
            ),
        data: (items) {
          return Column(
            children: [
              ListTile(
                leading: const Icon(Icons.pets),
                title: const Text('Croquetas especiales'),
                subtitle: Text(
                  croquetas.when(
                    data: (n) => 'Cantidad: $n',
                    loading: () => 'Cargando…',
                    error: (_, __) => 'No se pudo leer la cantidad',
                  ),
                ),
              ),
              _buildCategoryButtons(),
              Expanded(
                child: ItemList(
                  items: items,
                  selectedCategory: _selectedCategory,
                ),
              ),
            ],
          );
        },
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
          for (final MapEntry(:key, :value) in categoryLabels.entries)
            _buildCategoryButton(key, value),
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
          onPressed: () => setState(() => _selectedCategory = category),
          style: ElevatedButton.styleFrom(
            backgroundColor: isSelected ? Theme.of(context).primaryColor : null,
            foregroundColor: isSelected ? Colors.white : null,
          ),
          child: Text(label),
        ),
      ),
    );
  }
}
