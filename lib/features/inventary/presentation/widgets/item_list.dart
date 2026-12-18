import 'package:flutter/material.dart';
import 'package:per_habit/features/inventary/data/models/items_model.dart';

/// Categorías del inventario, en el orden en que se muestran.
const categoryLabels = {
  'mascota': 'Mascotas',
  'alimento': 'Alimentos',
  'accesorio': 'Accesorios',
  'decoracion': 'Decoraciones',
  'fondo': 'Fondos',
};

/// Objetos agrupados por categoría, sin los que tienen cantidad 0.
class ItemList extends StatelessWidget {
  final List<ItemModel> items;
  final String? selectedCategory;

  const ItemList({super.key, required this.items, this.selectedCategory});

  @override
  Widget build(BuildContext context) {
    final byCategory = <String, List<ItemModel>>{};
    for (final item in items) {
      if (item.cantidad <= 0) continue;
      if (selectedCategory != null && item.category != selectedCategory) {
        continue;
      }
      (byCategory[item.category] ??= []).add(item);
    }
    if (byCategory.isEmpty) {
      return Center(
        child: Text(
          selectedCategory == null
              ? 'No tienes objetos todavía.'
              : 'No tienes objetos de esta categoría.',
        ),
      );
    }

    final categories = [
      ...categoryLabels.keys.where(byCategory.containsKey),
      ...byCategory.keys.where((c) => !categoryLabels.containsKey(c)),
    ];
    return ListView(
      children: [
        for (final category in categories) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: Semantics(
              header: true,
              child: Text(
                categoryLabels[category] ?? category,
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
          ),
          for (final item
              in byCategory[category]!
                ..sort((a, b) => a.nombre.compareTo(b.nombre)))
            ListTile(
              title: Text(item.nombre),
              subtitle: Text('Cantidad: ${item.cantidad}'),
            ),
        ],
      ],
    );
  }
}
