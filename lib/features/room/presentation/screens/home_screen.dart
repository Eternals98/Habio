import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:per_habit/features/auth/presentation/controllers/auth_providers.dart';
import 'package:per_habit/features/missions/presentation/widgets/missions_button.dart';
import 'package:per_habit/features/navigation/presentation/widgets/app_bar_actions.dart';
import 'package:per_habit/features/room/domain/entities/room.dart';
import 'package:per_habit/features/room/presentation/controllers/room_providers.dart';
import 'package:per_habit/features/room/presentation/screens/spin_wheel_dialog.dart';
import 'package:per_habit/features/room/presentation/widgets/create_room_dialog.dart';
import 'package:per_habit/features/room/presentation/widgets/room_carousel.dart';
import 'package:per_habit/features/user/presentation/controllers/user_provider.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  int _selectedIndex = 0;

  Future<void> _createRoom() async {
    final user = ref.read(authControllerProvider).user;
    if (user == null) return;

    final name = await CreateRoomDialog.show(context);
    if (name != null && name.isNotEmpty) {
      await ref.read(roomControllerProvider.notifier).create(name, user.uid);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authControllerProvider).user;
    final roomsAsync =
        user == null
            ? const AsyncValue<List<Room>>.loading()
            : ref.watch(roomStreamProvider(user.uid));
    final userState = ref.watch(userControllerProvider);

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Mis lugares'),
            userState.when(
              data:
                  (profile) => Text(
                    profile?.displayName ?? 'Usuario',
                    style: Theme.of(context).textTheme.labelMedium,
                  ),
              loading: () => const SizedBox.shrink(),
              error:
                  (_, __) =>
                      const Text('Error', style: TextStyle(fontSize: 12)),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Ruleta',
            icon: const Icon(Icons.casino),
            onPressed:
                user == null
                    ? null
                    : () => SpinWheelDialog.show(context, ref, user.uid),
          ),
          const AppBarActions(),
        ],
        // En su propia línea: arriba no cabe otro icono en un móvil pequeño.
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(48),
          child: Align(
            alignment: Alignment.centerLeft,
            child: MissionsButton(),
          ),
        ),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _createRoom,
        child: const Icon(Icons.add),
      ),
      body: roomsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Error: $e')),
        data: (rooms) {
          if (rooms.isEmpty) {
            return const Center(child: Text('Aún no tienes lugares.'));
          }

          return RoomCarousel(
            rooms: rooms,
            selectedIndex: _selectedIndex,
            onPageChanged: (index) {
              setState(() => _selectedIndex = index);
            },
            onTap: (room) => context.push('/room/${room.id}'),
            onEdit: (room) async {
              final name = await CreateRoomDialog.show(context);
              if (name != null && name.isNotEmpty) {
                await ref
                    .read(roomControllerProvider.notifier)
                    .rename(room.id, name);
              }
            },
            onDelete: (room) async {
              await ref.read(roomControllerProvider.notifier).remove(room.id);
            },
          );
        },
      ),
    );
  }
}
