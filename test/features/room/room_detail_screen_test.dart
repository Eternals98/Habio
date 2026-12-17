import 'dart:async';
import 'dart:ui' as ui;

import 'package:cloud_firestore/cloud_firestore.dart' show Timestamp;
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
import 'package:per_habit/features/habit/presentation/screens/edit_habit_screen.dart';
import 'package:per_habit/features/inventary/domain/entities/inventory.dart';
import 'package:per_habit/features/inventary/domain/repositories/inventary_repository.dart';
import 'package:per_habit/features/inventary/presentation/controllers/inventary_provider.dart';
import 'package:per_habit/features/inventary/presentation/screens/inventary_screen.dart';
import 'package:per_habit/features/room/domain/entities/room.dart';
import 'package:per_habit/features/room/domain/repositories/room_repository.dart';
import 'package:per_habit/features/room/presentation/controllers/room_providers.dart';
import 'package:per_habit/features/room/presentation/screens/room_detail_screen.dart';
import 'package:per_habit/features/store/presentation/controllers/shop_provider.dart';
import 'package:per_habit/features/user/domain/entities/user_profile.dart';
import 'package:per_habit/features/user/domain/repositories/user_repository.dart';
import 'package:per_habit/features/user/presentation/controllers/user_provider.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../habit/fake_habit_datasource.dart';

class _FakeAuth extends Fake implements AuthRepository {
  final events = StreamController<AuthUser?>.broadcast();

  @override
  Stream<AuthUser?> authStateChanges() async* {
    yield const AuthUser(uid: 'ana', email: 'ana@test.com');
    yield* events.stream;
  }
}

class _FakeUsers extends Fake implements UserRepository {
  final croquetas = {'ana': Stream.value(0)};

  @override
  Stream<int> watchCroquetas(String uid) => croquetas[uid]!;
}

class _FakeInventory extends Fake implements InventarioRepository {
  @override
  Stream<Inventario> getInventoryByUser(String userId) =>
      Stream.value(Inventario(userId: userId));
}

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
  late _FakeAuth auth;
  late _FakeUsers users;

  setUp(() {
    tzdata.initializeTimeZones();
    tz.setLocalLocation(tz.UTC);
    notificationCalls.clear();
    datasource = FakeHabitDatasource();
    auth = _FakeAuth();
    users = _FakeUsers();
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

  Widget app(Widget home) => ProviderScope(
    overrides: [
      habitDatasourceProvider.overrideWithValue(datasource),
      roomRepositoryProvider.overrideWithValue(_FakeRooms()),
      authRepositoryProvider.overrideWithValue(auth),
      userRepositoryProvider.overrideWithValue(users),
      inventoryRepositoryProvider.overrideWithValue(_FakeInventory()),
      userStreamProvider.overrideWith(
        (ref, uid) => Stream.value(UserProfile.initial(id: uid, email: '')),
      ),
      userInventoryStreamProvider.overrideWith(
        (ref, uid) => const Stream.empty(),
      ),
      petTypesProvider.overrideWith((ref) async => []),
      personalitiesProvider.overrideWith((ref) async => []),
    ],
    child: MaterialApp(home: home),
  );

  Future<void> openRoom(WidgetTester tester, List<Habit> habits) async {
    final image = await tester.runAsync(() {
      final recorder = ui.PictureRecorder();
      Canvas(recorder).drawRect(const Rect.fromLTWH(0, 0, 16, 7), Paint());
      return recorder.endRecording().toImage(16, 7);
    });
    Flame.images.add('pets/teddy_full.png', image!);

    await tester.pumpWidget(app(const RoomDetailsScreen(roomId: 'sala')));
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

  testWidgets('la muerta se queda quieta, callada y no se edita ni completa', (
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

  Habit deadHabit({int rescueDays = 0, String? rescueLastDay}) => testHabit(
    failCount: 3,
    periodStart: daysAgo(9),
    rescueDays: rescueDays,
    rescueLastDay: rescueLastDay,
  );

  VoidCallback? onPressed(WidgetTester tester, String label) =>
      tester
          .widget<ElevatedButton>(find.widgetWithText(ElevatedButton, label))
          .onPressed;

  void expectRevived(HabitPetComponent pet) {
    expect(pet.period.isDead, isFalse);
    expect(visual(pet).current, PetAnim.celebrate);
    expect(pet.children.whereType<SpeechBubbleComponent>(), hasLength(1));
    expect(notificationCalls, contains('zonedSchedule'));
  }

  testWidgets('con la racha 7 se guarda la croqueta con el progreso y avisa', (
    tester,
  ) async {
    datasource.server = () => Completer<void>().future; // sin conexión
    await openRoom(tester, [testHabit(streak: 6)]);
    await tapPet(tester);
    expect(
      find.text('Próxima croqueta especial: falta 1 meta seguida'),
      findsOneWidget,
    );
    await tester.tap(find.text('Completar ahora'));
    await settle(tester);

    expect(datasource.progressWrites, hasLength(1));
    expect(lastWrite()['streak'], 7);
    expect(datasource.earnedBy, ['ana']);
    expect(find.text('¡Ganaste una croqueta especial!'), findsOneWidget);
  });

  testWidgets('completar sin ganar no toca al usuario', (tester) async {
    await openRoom(tester, [testHabit(streak: 3)]);
    await tapPet(tester);
    expect(
      find.text('Próxima croqueta especial: faltan 4 metas seguidas'),
      findsOneWidget,
    );
    await tester.tap(find.text('Completar ahora'));
    await settle(tester);

    expect(datasource.earnedBy, [null]);
    expect(find.text('¡Ganaste una croqueta especial!'), findsNothing);
  });

  testWidgets('con croquetas, un doble toque usa una y revive en la sala', (
    tester,
  ) async {
    users.croquetas['ana'] = Stream.value(2);
    final server = Completer<void>();
    datasource
      ..server = (() => server.future)
      ..stored = deadHabit();
    await openRoom(tester, [deadHabit()]);
    await tapPet(tester);

    expect(find.text('Murió tras 3 periodos sin cumplir.'), findsOneWidget);
    expect(find.text('Croquetas especiales: 2'), findsOneWidget);
    expect(find.text('Marcar hoy'), findsNothing);
    expect(find.text('Cerrar'), findsOneWidget);

    await tester.tap(find.text('Usar croqueta'));
    await tester.tap(find.text('Usar croqueta'));
    await tester.pump();
    expect(find.text('Usar croqueta'), findsNothing);
    expect(onPressed(tester, 'Usando…'), isNull);
    final (uid, fields) = datasource.croquetaUses.single;
    expect(uid, 'ana');
    expect(fields, {
      'progress': 0,
      'streak': 0,
      'lastCompletedDate': Timestamp.fromDate(DateTime(2024, 5, 6, 7)),
      'failCount': 0,
      'periodStart': daysAgo(0),
      'rescueDays': 0,
      'rescueLastDay': null,
    });

    server.complete();
    await settle(tester);
    expect(find.byType(AlertDialog), findsNothing);
    expect(datasource.progressWrites, isEmpty);
    expect(find.text('¡Leer ha revivido!'), findsOneWidget);

    await emit(tester, [testHabit()]);
    expectRevived(pets(tester).single);
  });

  testWidgets('si falla al usar la croqueta avisa y sigue muerta', (
    tester,
  ) async {
    users.croquetas['ana'] = Stream.value(1);
    datasource
      ..server = (() async => throw Exception('unavailable'))
      ..stored = deadHabit();
    await openRoom(tester, [deadHabit()]);
    await tapPet(tester);
    await tester.tap(find.text('Usar croqueta'));
    await settle(tester);

    expect(
      find.text('No se pudo usar la croqueta. Revisa tu conexión.'),
      findsOneWidget,
    );
    expect(find.byType(AlertDialog), findsNothing);
    expect(pets(tester).single.period.isDead, isTrue);
    expect(datasource.progressWrites, isEmpty);
  });

  testWidgets('si ya la revivió otro, no gasta la croqueta', (tester) async {
    users.croquetas['ana'] = Stream.value(1);
    datasource.stored = testHabit();
    await openRoom(tester, [deadHabit()]);
    await tapPet(tester);
    await tester.tap(find.text('Usar croqueta'));
    await settle(tester);

    expect(datasource.croquetaUses, [('ana', null)]);
    expect(
      find.text('No se gastó: ya está viva o no te quedan croquetas.'),
      findsOneWidget,
    );
  });

  testWidgets('sin croquetas se marca la misión una vez al día', (
    tester,
  ) async {
    datasource.server = () => Completer<void>().future; // sin conexión
    await openRoom(tester, [deadHabit()]);
    await tapPet(tester);

    expect(find.text('Croquetas especiales: 0'), findsOneWidget);
    expect(find.text('Usar croqueta'), findsNothing);
    expect(find.text('Día 1 de 3'), findsOneWidget);
    expect(find.text('Vuelve mañana'), findsNothing);

    await tester.tap(find.text('Marcar hoy'));
    await tester.tap(find.text('Marcar hoy'));
    await settle(tester);

    expect(datasource.progressWrites, hasLength(1));
    expect(lastWrite(), {'rescueDays': 1, 'rescueLastDay': daysAgo(0)});
    expect(find.text('¡Leer ha revivido!'), findsNothing);
    expect(find.text('Día 1 de 3'), findsOneWidget);
    expect(find.text('Vuelve mañana'), findsOneWidget);
    expect(onPressed(tester, 'Marcar hoy'), isNull);

    // El eco de Firestore no cambia ni guarda nada.
    await emit(tester, [pets(tester).single.currentHabit]);
    expect(datasource.progressWrites, hasLength(1));
  });

  testWidgets('ya marcado hoy: no se puede marcar, aunque haya croquetas', (
    tester,
  ) async {
    users.croquetas['ana'] = Stream.value(1);
    await openRoom(tester, [
      deadHabit(rescueDays: 2, rescueLastDay: daysAgo(0)),
    ]);
    await tapPet(tester);

    expect(find.text('Día 2 de 3'), findsOneWidget);
    expect(find.text('Vuelve mañana'), findsOneWidget);
    expect(onPressed(tester, 'Marcar hoy'), isNull);
    expect(onPressed(tester, 'Usar croqueta'), isNotNull);
  });

  // Días 2 y 3 marcados con la croqueta aún en curso.
  for (final (rescueDays, revives) in [(1, false), (2, true)]) {
    testWidgets('marcar el día ${rescueDays + 1} con la croqueta en curso', (
      tester,
    ) async {
      users.croquetas['ana'] = Stream.value(1);
      final dead = deadHabit(rescueDays: rescueDays, rescueLastDay: daysAgo(1));
      final server = Completer<void>();
      datasource
        ..server = (() => server.future)
        ..stored = dead;
      await openRoom(tester, [dead]);
      await tapPet(tester);
      await tester.tap(find.text('Usar croqueta'));
      await tester.pump();
      await tester.tap(find.text('Cerrar'));
      await settle(tester);
      await tapPet(tester);
      await tester.tap(find.text('Marcar hoy'));
      await settle(tester);

      expect(datasource.progressWrites, hasLength(1));
      if (revives) {
        expect(lastWrite()['failCount'], 0);
        expect(find.text('¡Leer ha revivido!'), findsOneWidget);
        // Se espera a que se vaya el aviso: la croqueta no debe repetirlo.
        await tester.pump(const Duration(seconds: 5));
        await settle(tester);
      } else {
        expect(lastWrite(), {'rescueDays': 2, 'rescueLastDay': daysAgo(0)});
      }

      server.complete();
      await settle(tester);
      expect(
        find.text('¡Leer ha revivido!'),
        revives ? findsNothing : findsOneWidget,
      );
    });
  }

  testWidgets('el tercer día revive, celebra una vez y vuelve a moverse', (
    tester,
  ) async {
    await openRoom(tester, [
      deadHabit(rescueDays: 2, rescueLastDay: daysAgo(1)),
    ]);
    await tapPet(tester);
    expect(find.text('Día 3 de 3'), findsOneWidget);
    final x = pets(tester).single.position.x;
    await tester.tap(find.text('Marcar hoy'));
    await tester.tap(find.text('Marcar hoy'), warnIfMissed: false);
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 100));

    final pet = pets(tester).single;
    expectRevived(pet);
    expect(datasource.progressWrites, hasLength(1));
    expect(lastWrite(), {
      'progress': 0,
      'streak': 0,
      'lastCompletedDate': Timestamp.fromDate(DateTime(2024, 5, 6, 7)),
      'failCount': 0,
      'periodStart': daysAgo(0),
      'rescueDays': 0,
      'rescueLastDay': null,
    });
    expect(find.text('¡Leer ha revivido!'), findsOneWidget);
    expect(pet.currentHabit.level, 4);
    expect(pet.currentHabit.life, 70);

    for (var i = 0; i < 2; i++) {
      await settle(tester);
    }
    expect(pet.position.x, isNot(x));
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.byType(RoomDetailsScreen), findsOneWidget);

    await emit(tester, [pet.currentHabit]);
    expect(visual(pet).current, isNot(PetAnim.celebrate));
    expect(datasource.progressWrites, hasLength(1));
  });

  testWidgets('revive una sola vez si el cambio llega de otro dispositivo', (
    tester,
  ) async {
    await openRoom(tester, [deadHabit()]);
    await emit(tester, [testHabit()]);
    final pet = pets(tester).single;
    expectRevived(pet);
    expect(find.text('¡Leer ha revivido!'), findsNothing);

    await settle(tester);
    await settle(tester);
    await emit(tester, [testHabit()]);
    expect(visual(pet).current, isNot(PetAnim.celebrate));
    expect(datasource.progressWrites, isEmpty);
  });

  testWidgets('el diálogo avisa si el contador carga o falla', (tester) async {
    final counter = StreamController<int>();
    users.croquetas['ana'] = counter.stream;
    await openRoom(tester, [deadHabit()]);
    await tapPet(tester);

    Finder inDialog(Type type) => find.descendant(
      of: find.byType(AlertDialog),
      matching: find.byType(type),
    );
    expect(
      tester
          .widget<CircularProgressIndicator>(
            inDialog(CircularProgressIndicator),
          )
          .semanticsLabel,
      'Cargando croquetas',
    );
    expect(inDialog(ElevatedButton), findsNothing);

    counter.addError(Exception('permission-denied'));
    await settle(tester);
    expect(
      find.text('No se pudo leer cuántas croquetas tienes.'),
      findsOneWidget,
    );
    expect(inDialog(ElevatedButton), findsNothing);
    expect(find.text('Cerrar'), findsOneWidget);
  });

  testWidgets('editar conserva la misión', (tester) async {
    await tester.pumpWidget(
      app(
        EditHabitScreen(
          habit: deadHabit(rescueDays: 2, rescueLastDay: daysAgo(1)),
        ),
      ),
    );
    await settle(tester);
    await saveForm(tester);

    expect(datasource.fullWrites.single.rescueDays, 2);
    expect(datasource.fullWrites.single.rescueLastDay, daysAgo(1));
  });

  testWidgets('el inventario muestra las croquetas de la cuenta abierta', (
    tester,
  ) async {
    users.croquetas['beto'] = Stream.value(3);
    await tester.pumpWidget(app(const InventaryScreen()));
    await settle(tester);
    expect(find.text('Croquetas especiales'), findsOneWidget);
    expect(find.text('Cantidad: 0'), findsOneWidget);

    auth.events.add(const AuthUser(uid: 'beto', email: 'beto@test.com'));
    await settle(tester);
    expect(find.text('Cantidad: 3'), findsOneWidget);
  });
}
