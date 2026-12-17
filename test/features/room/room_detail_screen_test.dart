import 'dart:async';
import 'dart:ui' as ui;

import 'package:flame/components.dart';
import 'package:flame/flame.dart';
import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:per_habit/core/config/providers/config_provider.dart';
import 'package:per_habit/features/auth/domain/entities/auth_user.dart';
import 'package:per_habit/features/auth/domain/repositories/auth_repository.dart';
import 'package:per_habit/features/auth/presentation/controllers/auth_providers.dart';
import 'package:per_habit/features/game/components/game_components.dart';
import 'package:per_habit/features/game/components/pet/pet_anim.dart';
import 'package:per_habit/features/game/components/pet/pet_tracker.dart';
import 'package:per_habit/features/game/habio_game.dart';
import 'package:per_habit/features/game/widgets/speech_bubble_component.dart';
import 'package:per_habit/features/habit/domain/entities/habit.dart';
import 'package:per_habit/features/habit/presentation/controllers/habit_provider.dart';
import 'package:per_habit/features/room/domain/entities/room.dart';
import 'package:per_habit/features/room/domain/repositories/room_repository.dart';
import 'package:per_habit/features/room/presentation/controllers/room_providers.dart';
import 'package:per_habit/features/room/presentation/screens/room_detail_screen.dart';
import 'package:per_habit/features/user/domain/repositories/user_repository.dart';
import 'package:per_habit/features/user/presentation/controllers/user_provider.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../habit/fake_habit_datasource.dart';

class _FakeAuth extends Fake implements AuthRepository {
  @override
  Stream<AuthUser?> authStateChanges() => Stream.value(null);
}

class _FakeUsers extends Fake implements UserRepository {}

class _FakeRooms extends Fake implements RoomRepository {
  @override
  Future<Room> getRoomById(String roomId) async => Room(
    id: roomId,
    name: 'Sala',
    ownerId: 'u1',
    members: const [],
    createdAt: DateTime(2024),
    shared: false,
    order: 0,
  );
}

void main() {
  const channel = MethodChannel('dexterous.com/flutter/local_notifications');
  final notificationCalls = <String>[];
  late FakeHabitDatasource datasource;

  setUp(() {
    tzdata.initializeTimeZones();
    tz.setLocalLocation(tz.UTC);
    notificationCalls.clear();
    datasource = FakeHabitDatasource();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          notificationCalls.add(call.method);
          return null;
        });
  });

  HabioGame game(WidgetTester tester) =>
      tester
          .widget<GameWidget<HabioGame>>(
            find.byType(GameWidget<HabioGame>, skipOffstage: false),
          )
          .game!;

  List<HabitPetComponent> pets(WidgetTester tester) =>
      game(tester).children.whereType<HabitPetComponent>().toList();

  SpriteAnimationGroupComponent<PetAnim> visual(HabitPetComponent pet) =>
      pet.children.whereType<SpriteAnimationGroupComponent<PetAnim>>().single;

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> emit(WidgetTester tester, List<Habit> habits) async {
    datasource.emit(habits);
    await settle(tester);
  }

  Future<void> openRoom(WidgetTester tester, List<Habit> habits) async {
    final image = await tester.runAsync(() {
      final recorder = ui.PictureRecorder();
      Canvas(recorder).drawRect(const Rect.fromLTWH(0, 0, 16, 7), Paint());
      return recorder.endRecording().toImage(16, 7);
    });
    Flame.images.add('pets/teddy_full.png', image!);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          habitDatasourceProvider.overrideWithValue(datasource),
          roomRepositoryProvider.overrideWithValue(_FakeRooms()),
          authRepositoryProvider.overrideWithValue(_FakeAuth()),
          userRepositoryProvider.overrideWithValue(_FakeUsers()),
          petTypesProvider.overrideWith((ref) async => []),
          personalitiesProvider.overrideWith((ref) async => []),
        ],
        child: const MaterialApp(home: RoomDetailsScreen(roomId: 'sala')),
      ),
    );
    await emit(tester, habits);
  }

  Future<void> tapPet(WidgetTester tester) async {
    final origin = tester.getTopLeft(find.byType(GameWidget<HabioGame>));
    final position = pets(tester).first.position;
    await tester.tapAt(origin + Offset(position.x, position.y));
    await settle(tester);
  }

  Future<void> complete(WidgetTester tester) async {
    await tapPet(tester);
    await tester.tap(find.text('Completar ahora'));
    await tester.pump();
  }

  Future<void> saveForm(WidgetTester tester) async {
    await tester.drag(find.byType(ListView), const Offset(0, -1000));
    await settle(tester);
    await tester.tap(find.text('Guardar cambios'));
    await settle(tester);
  }

  Map<String, dynamic> lastWrite() => datasource.progressWrites.last.$3;

  testWidgets('al abrir muestra lo guardado y no guarda si nada cambió', (
    tester,
  ) async {
    await openRoom(tester, [
      testHabit(progress: 1, streak: 3, failCount: 2, frequencyCount: 2),
    ]);

    expect(datasource.progressWrites, isEmpty);
    await tapPet(tester);
    expect(find.text('Faltas: 2'), findsOneWidget);
    expect(find.text('Progreso actual: 1 / 2 (día)'), findsOneWidget);
    expect(find.text('Racha: 3'), findsOneWidget);
  });

  testWidgets('al abrir calcula los días pasados y guarda una sola vez', (
    tester,
  ) async {
    await openRoom(tester, [testHabit(streak: 3, periodStart: daysAgo(2))]);

    expect(datasource.progressWrites, hasLength(1));
    expect(lastWrite()['failCount'], 2);
    expect(lastWrite()['streak'], 0);
    expect(lastWrite()['periodStart'], daysAgo(0));
    expect(pets(tester).single.currentHabit.failCount, 2);
  });

  testWidgets('completar celebra sin esperar al servidor y el eco no repite', (
    tester,
  ) async {
    datasource.server = () => Completer<void>().future; // sin conexión
    await openRoom(tester, [testHabit(streak: 3, failCount: 1)]);
    await complete(tester);

    final pet = pets(tester).single;
    expect(visual(pet).current, PetAnim.celebrate);
    expect(datasource.progressWrites, hasLength(1));
    expect(lastWrite()['progress'], 1);
    expect(lastWrite()['streak'], 4);
    expect(lastWrite()['failCount'], 0);

    await settle(tester);
    await settle(tester);
    expect(visual(pet).current, isNot(PetAnim.celebrate));
    await emit(tester, [pet.currentHabit]);

    expect(visual(pet).current, isNot(PetAnim.celebrate));
    expect(pets(tester), [pet]);
    expect(datasource.progressWrites, hasLength(1));

    await tapPet(tester);
    expect(
      find.text('La meta de este periodo ya está cumplida'),
      findsOneWidget,
    );
    final button = tester.widget<ElevatedButton>(
      find.widgetWithText(ElevatedButton, 'Completar ahora'),
    );
    expect(button.onPressed, isNull);
  });

  testWidgets('crear, editar y eliminar hábitos se refleja en la sala', (
    tester,
  ) async {
    await openRoom(tester, [testHabit()]);
    final first = pets(tester).single;

    await emit(tester, [testHabit(id: 'h2'), testHabit(name: 'Correr')]);
    expect(pets(tester), hasLength(2));
    expect(first.name, 'Correr');

    await emit(tester, [testHabit(id: 'h2')]);
    expect(pets(tester).single.habitId, 'h2');
    expect(datasource.progressWrites, isEmpty);
  });

  testWidgets('la muerta se queda quieta, callada y solo ofrece Cerrar', (
    tester,
  ) async {
    await openRoom(tester, [testHabit(failCount: 3, periodStart: daysAgo(9))]);

    final pet = pets(tester).single;
    final x = pet.position.x;
    expect(visual(pet).animationTicker!.isLastFrame, isTrue);
    for (var i = 0; i < 10; i++) {
      await settle(tester);
    }
    expect(pets(tester), [pet]);
    expect(pet.position.x, x);
    expect(visual(pet).current, PetAnim.dead);
    expect(visual(pet).animationTicker!.isLastFrame, isTrue);
    expect(pet.children.whereType<SpeechBubbleComponent>(), isEmpty);
    expect(datasource.progressWrites, isEmpty);
    expect(notificationCalls, everyElement('cancel'));
    expect(notificationCalls, isNotEmpty);

    await tapPet(tester);
    expect(find.text('Murió tras 3 periodos sin cumplir.'), findsOneWidget);
    expect(find.text('Cerrar'), findsOneWidget);
    expect(find.text('Editar'), findsNothing);
    expect(find.text('Completar ahora'), findsNothing);
  });

  testWidgets('si muere al abrir, se guarda y no se quedan avisos', (
    tester,
  ) async {
    await openRoom(tester, [testHabit(periodStart: daysAgo(3))]);
    await settle(tester);
    await settle(tester);

    final pet = pets(tester).single;
    expect(datasource.progressWrites, hasLength(1));
    expect(lastWrite()['failCount'], 3);
    expect(visual(pet).current, PetAnim.dead);
    expect(visual(pet).animationTicker!.isLastFrame, isTrue);
    expect(pet.children.whereType<SpeechBubbleComponent>(), isEmpty);
    expect(notificationCalls, everyElement('cancel'));
  });

  testWidgets('si falla el guardado avisa y no reintenta en bucle', (
    tester,
  ) async {
    final old = testHabit(periodStart: daysAgo(1));
    datasource.server = () async {
      if (datasource.progressWrites.length > 3) return; // corta el bucle
      datasource.emit([old]); // Firestore deshace el cambio local
      throw Exception('permission-denied');
    };
    await openRoom(tester, [old]);

    expect(find.text('No se pudo guardar el progreso.'), findsOneWidget);
    expect(datasource.progressWrites, hasLength(1));
  });

  testWidgets('editar desde el juego conserva los datos del hábito', (
    tester,
  ) async {
    await openRoom(tester, [
      testHabit(progress: 1, streak: 3, failCount: 1, frequencyCount: 3),
    ]);
    await complete(tester);
    await settle(tester);

    await tapPet(tester);
    await tester.tap(find.text('Editar'));
    await settle(tester);
    await tester.enterText(find.byType(TextFormField), 'Correr');
    await settle(tester);
    await saveForm(tester);

    final saved = datasource.fullWrites.single;
    expect(saved.name, 'Correr');
    expect(saved.progress, 2);
    expect(saved.streak, 3);
    expect(saved.failCount, 1);
    expect(saved.periodStart, daysAgo(0));
    expect(saved.lastCompletedDate, DateTime(2024, 5, 6, 7));
    expect(saved.level, 4);
    expect(saved.experience, 33);
    expect(saved.life, 70);
    expect(saved.points, 15);
    expect(saved.baseStatus, 'sad');
    expect(saved.createdAt, DateTime(2024, 1, 2, 3));
  });

  testWidgets('pasar de semana a día no inventa faltas', (tester) async {
    final old = testHabit(
      progress: 1,
      periodStart: PeriodTracker.periodStartOf(DateTime.now(), 'week'),
    ).copyWith(frequencyPeriod: 'week', scheduleTimes: const []);
    await openRoom(tester, [old]);

    await tapPet(tester);
    await tester.tap(find.text('Editar'));
    await settle(tester);
    await tester.tap(find.text('Por día'));
    await settle(tester);
    await saveForm(tester);

    expect(datasource.fullWrites.single.frequencyPeriod, 'day');
    expect(datasource.fullWrites.single.progress, 1);
    expect(datasource.fullWrites.single.periodStart, daysAgo(0));
  });
}
