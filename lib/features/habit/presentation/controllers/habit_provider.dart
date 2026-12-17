// lib/features/habit/presentation/controllers/habit_provider.dart

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:per_habit/features/habit/application/habit.services.dart';

import 'package:per_habit/core/config/providers/config_provider.dart';
import 'package:per_habit/features/auth/presentation/controllers/auth_providers.dart';
import 'habit_controller.dart';
import 'package:per_habit/features/habit/domain/entities/habit.dart';
import 'package:per_habit/features/habit/domain/reposotories/habit_repository.dart';
import 'package:per_habit/features/habit/data/habit_repository_impl.dart';
import 'package:per_habit/features/habit/data/datasources/habit_datasource.dart';

/// 🔹 Datasource Provider
final habitDatasourceProvider = Provider<HabitDatasource>((ref) {
  return HabitDatasourceImpl(FirebaseFirestore.instance);
});

/// 🔹 Repository Provider
final habitRepositoryProvider = Provider<HabitRepository>((ref) {
  final datasource = ref.read(habitDatasourceProvider);
  return HabitRepositoryImpl(datasource);
});

/// 🔹 Controller Provider
final habitControllerProvider =
    AutoDisposeAsyncNotifierProvider<HabitController, List<Habit>>(
      HabitController.new,
    );

/// Mascotas que el usuario puede poner en un hábito: las de su inventario y
/// teddy, que es gratis.
final allowedPetIdsProvider = Provider.autoDispose<Set<String>>((ref) {
  final uid = ref.watch(
    authControllerProvider.select((auth) => auth.user?.uid),
  );
  final items =
      uid == null
          ? null
          : ref.watch(userInventoryStreamProvider(uid)).valueOrNull;
  return {
    'teddy',
    for (final item in items ?? const [])
      if (item.category == 'mascota' && item.cantidad > 0) item.id,
  };
});

/// 🔹 UseCase Provider
final getHabitsByRoomUseCaseProvider = Provider<GetHabitsByRoomUseCase>((ref) {
  final repository = ref.watch(habitRepositoryProvider);
  return GetHabitsByRoomUseCase(repository);
});

/// 🔹 StreamProvider con roomId dinámico
final habitsByRoomProvider = StreamProvider.family<List<Habit>, String>((
  ref,
  roomId,
) {
  final useCase = ref.watch(getHabitsByRoomUseCaseProvider);
  return useCase(roomId);
});
