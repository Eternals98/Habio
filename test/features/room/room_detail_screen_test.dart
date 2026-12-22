import 'dart:async';
import 'dart:ui' as ui;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flame/components.dart';
import 'package:flame/flame.dart';
import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:per_habit/core/config/models/pet_type_model.dart';
import 'package:per_habit/core/config/providers/config_provider.dart';
import 'package:per_habit/features/auth/domain/entities/auth_user.dart';
import 'package:per_habit/features/auth/domain/repositories/auth_repository.dart';
import 'package:per_habit/features/auth/presentation/controllers/auth_providers.dart';
import 'package:per_habit/features/game/components/game_components.dart';
import 'package:per_habit/features/game/components/pet/pet_anim.dart';
import 'package:per_habit/features/game/components/pet/pet_tracker.dart';
import 'package:per_habit/features/game/habio_game.dart';
import 'package:per_habit/features/game/widgets/message_cache.dart';
import 'package:per_habit/features/game/widgets/speech_bubble_component.dart';
import 'package:per_habit/features/habit/data/mappers/habit_mapper.dart';
import 'package:per_habit/features/habit/data/models/habit_model.dart';
import 'package:per_habit/features/habit/domain/entities/habit.dart';
import 'package:per_habit/features/habit/presentation/controllers/habit_provider.dart';
import 'package:per_habit/features/habit/presentation/screens/edit_habit_screen.dart';
import 'package:per_habit/features/inventary/data/models/items_model.dart';
import 'package:per_habit/features/inventary/presentation/screens/inventary_screen.dart';
import 'package:per_habit/features/missions/data/missions_datasource.dart';
import 'package:per_habit/features/missions/domain/mission.dart';
import 'package:per_habit/features/missions/presentation/controllers/missions_provider.dart';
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

import '../fake_firestore.dart';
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

class _FakeRooms extends Fake implements RoomRepository {
  @override
  Stream<List<Room>> watchUserRooms(String userId) => Stream.value([]);

  @override
  Future<Room> getRoomById(String roomId) async {
    await Future.delayed(const Duration(milliseconds: 150)); // la red
    return Room(
      id: roomId,
      name: 'Sala',
      ownerId: 'u1',
      members: const [],
      createdAt: DateTime(2024),
      shared: false,
      order: 0,
    );
  }
}

/// Las frases de la personalidad llegan cuando se completa [arrive].
class _SlowPersonalities extends Fake implements FirebaseFirestore {
  _SlowPersonalities(this.data);
  final Map<String, dynamic> data;
  final arrive = Completer<void>();

  @override
  CollectionReference<Map<String, dynamic>> collection(String path) =>
      _SlowCollection(this);
}

// ignore: subtype_of_sealed_class
class _SlowCollection extends Fake
    implements CollectionReference<Map<String, dynamic>> {
  _SlowCollection(this.db);
  final _SlowPersonalities db;

  @override
  DocumentReference<Map<String, dynamic>> doc([String? path]) => _SlowDoc(db);
}

// ignore: subtype_of_sealed_class
class _SlowDoc extends Fake implements DocumentReference<Map<String, dynamic>> {
  _SlowDoc(this.db);
  final _SlowPersonalities db;

  @override
  Future<DocumentSnapshot<Map<String, dynamic>>> get([
    GetOptions? options,
  ]) async {
    await db.arrive.future;
    return _SlowSnapshot(db.data);
  }
}

// ignore: subtype_of_sealed_class
class _SlowSnapshot extends Fake
    implements DocumentSnapshot<Map<String, dynamic>> {
  _SlowSnapshot(this._data);
  final Map<String, dynamic> _data;

  @override
  Map<String, dynamic>? data() => _data;
}

void main() {
  const channel = MethodChannel('dexterous.com/flutter/local_notifications');
  final notificationCalls = <String>[];
  late FakeHabitDatasource datasource;
  late FakeFirestore db; // solo las misiones
  late _FakeAuth auth;
  late _FakeUsers users;
  late List<String> petTypes;
  late List<(String, int)> inventory;

  setUp(() {
    tzdata.initializeTimeZones();
    tz.setLocalLocation(tz.UTC);
    notificationCalls.clear();
    datasource = FakeHabitDatasource();
    db = FakeFirestore();
    auth = _FakeAuth();
    users = _FakeUsers();
    petTypes = [];
    inventory = [];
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
      missionsDatasourceProvider.overrideWithValue(MissionsDatasource(db)),
      roomRepositoryProvider.overrideWithValue(_FakeRooms()),
      authRepositoryProvider.overrideWithValue(auth),
      userRepositoryProvider.overrideWithValue(users),
      userStreamProvider.overrideWith(
        (ref, uid) => Stream.value(UserProfile.initial(id: uid, email: '')),
      ),
      userInventoryStreamProvider.overrideWith(
        (ref, uid) => Stream.value([
          for (final (id, cantidad) in inventory)
            ItemModel(
              id: id,
              nombre: id,
              descripcion: '',
              icono: '',
              cantidad: cantidad,
              category: 'mascota',
            ),
        ]),
      ),
      petTypesProvider.overrideWith(
        (ref) async => [
          for (final id in petTypes)
            PetTypeModel.fromMap(id, {'name': id, 'image': ''}),
        ],
      ),
      personalitiesProvider.overrideWith((ref) async => []),
    ],
    child: MaterialApp(home: home),
  );

  Habit deadHabit({DateTime? diedAt}) => testHabit(
    failCount: 3,
    periodStart: daysAgo(9),
    diedAt: diedAt ?? DateTime.now().subtract(const Duration(minutes: 50)),
  );

  Future<ui.Image> addImage(WidgetTester tester, String pet) async {
    final image = await tester.runAsync(() {
      final recorder = ui.PictureRecorder();
      Canvas(recorder).drawRect(const Rect.fromLTWH(0, 0, 16, 7), Paint());
      return recorder.endRecording().toImage(16, 7);
    });
    Flame.images.add('pets/${pet}_full.png', image!);
    return image;
  }

  Future<void> openRoom(WidgetTester tester, List<Habit> habits) async {
    await addImage(tester, 'teddy');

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
    await openRoom(tester, [deadHabit()]);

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

  VoidCallback? onPressed(WidgetTester tester, String label) =>
      tester
          .widget<ElevatedButton>(find.widgetWithText(ElevatedButton, label))
          .onPressed;

  String bubble(HabitPetComponent pet) =>
      pet.children.whereType<SpeechBubbleComponent>().single.text;

  void expectRevived(HabitPetComponent pet) {
    expect(pet.period.isDead, isFalse);
    expect(visual(pet).current, PetAnim.celebrate);
    expect(pet.children.whereType<SpeechBubbleComponent>(), hasLength(1));
    expect(notificationCalls, contains('zonedSchedule'));
  }

  String missionsDoc() =>
      'users/ana/missions/${missionDayDoc(DateTime.now())}';

  /// Las misiones anotadas aparte del progreso, una por cada guardado.
  List<String> savedMissions() {
    final done = db.docs[missionsDoc()]?['done'] as List? ?? [];
    return [...done.cast<String>().skip(done.length - db.batches.length)];
  }

  testWidgets('la primera vez saluda con las frases de su personalidad', (
    tester,
  ) async {
    final original = PersonalityMessagesCache.firestore;
    addTearDown(() => PersonalityMessagesCache.firestore = original);
    final slow = _SlowPersonalities({
      'messages': {
        'onEnter': ['frase propia'],
        'onLoad': ['frase propia'],
      },
    });
    PersonalityMessagesCache.firestore = () => slow;

    await openRoom(tester, [testHabit().copyWith(personalityId: 'lenta')]);
    final pet = pets(tester).single;
    expect(pet.children.whereType<SpeechBubbleComponent>(), isEmpty);

    slow.arrive.complete();
    await settle(tester);
    expect(
      pet.children.whereType<SpeechBubbleComponent>().single.text,
      'frase propia',
    );
  });

  testWidgets('si las frases no llegan, saluda con una genérica', (
    tester,
  ) async {
    final original = PersonalityMessagesCache.firestore;
    addTearDown(() => PersonalityMessagesCache.firestore = original);
    PersonalityMessagesCache.firestore = () => _SlowPersonalities({});

    await openRoom(tester, [testHabit().copyWith(personalityId: 'sinred')]);
    expect(
      pets(tester).single.children.whereType<SpeechBubbleComponent>(),
      isEmpty,
    );
    for (var i = 0; i < 3; i++) {
      await settle(tester);
    }
    expect(
      pets(tester).single.children.whereType<SpeechBubbleComponent>(),
      hasLength(1),
    );
  });

  testWidgets('marcar manda las misiones con el progreso', (tester) async {
    datasource.server = () => Completer<void>().future; // sin conexión
    await openRoom(tester, [testHabit(streak: 2)]);
    await complete(tester);
    await settle(tester);

    expect(datasource.progressWrites, hasLength(1));
    final missions = datasource.missions.single!;
    expect(missions.uid, 'ana');
    expect(missions.ids, containsAll(['mark', 'goal', 'streak']));
    // Van en el lote del progreso: aparte solo se anotan las de la sala.
    expect(savedMissions(), ['visit', 'pet']);
    expect(find.textContaining('croqueta'), findsNothing);
  });

  testWidgets('lo que ya está anotado hoy no se guarda otra vez', (
    tester,
  ) async {
    db.docs[missionsDoc()] = {
      'done': ['mark', 'visit'],
    };
    await openRoom(tester, [testHabit(frequencyCount: 3)]);
    await complete(tester);
    await settle(tester);

    expect(datasource.progressWrites, hasLength(1));
    expect(datasource.missions, [null]);

    await tapPet(tester);
    await tester.tap(find.text('Cerrar'));
    await settle(tester);
    expect(savedMissions(), ['pet']);
  });

  testWidgets('arrastrar cuenta una vez, y solo si la mascota vive', (
    tester,
  ) async {
    Future<void> drag() async {
      final origin = tester.getTopLeft(find.byType(GameWidget<HabioGame>));
      final position = pets(tester).single.position;
      await tester.timedDragFrom(
        origin + Offset(position.x, position.y),
        const Offset(60, -60),
        const Duration(milliseconds: 300),
      );
      await settle(tester);
    }

    await openRoom(tester, [deadHabit()]);
    await drag();
    expect(savedMissions(), ['visit']);

    await emit(tester, [testHabit()]);
    await drag();
    await drag();
    expect(savedMissions(), ['visit', 'carry']);
  });

  testWidgets('tocar a una muerta cuenta, y un fallo al anotar no molesta', (
    tester,
  ) async {
    await openRoom(tester, [deadHabit()]);
    db.error = Exception('permission-denied');
    await tapPet(tester);
    expect(find.byType(SnackBar), findsNothing);
    await tester.tap(find.text('Cerrar'));
    await settle(tester);

    db.error = null;
    await tapPet(tester);
    expect(savedMissions(), ['visit', 'pet']);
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
    expect(find.textContaining('Te quedan 23 h'), findsOneWidget);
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
      'diedAt': null,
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

  testWidgets('sin croquetas dice cuánto queda y cómo ganar una', (
    tester,
  ) async {
    await openRoom(tester, [deadHabit()]);
    await tapPet(tester);

    expect(find.text('Murió tras 3 periodos sin cumplir.'), findsOneWidget);
    // 50 min y unos segundos desde la muerte.
    expect(find.text('Te quedan 23 h 9 min para revivirla.'), findsOneWidget);
    expect(find.text('Croquetas especiales: 0'), findsOneWidget);
    expect(
      find.text(
        'Para ganar una, cumple alguna meta en 5 días distintos de la misma '
        'semana y recógela en Misiones.',
      ),
      findsOneWidget,
    );
    expect(find.byType(ElevatedButton), findsNothing);
  });

  testWidgets('si el plazo vence con el diálogo abierto, no gasta y lo dice', (
    tester,
  ) async {
    users.croquetas['ana'] = Stream.value(1);
    await openRoom(tester, [deadHabit()]);
    await tapPet(tester);
    datasource.stored = deadHabit(diedAt: hoursAgo(24));
    await emit(tester, [datasource.stored!]);
    await tester.tap(find.text('Usar croqueta'));
    await settle(tester);

    expect(datasource.croquetaUses, [('ana', null)]);
    expect(
      find.text('No se gastó: se acabó el plazo para revivirla.'),
      findsOneWidget,
    );
    expect(pets(tester).single.period.isDead, isTrue);
  });

  testWidgets('una muerta antigua recibe la fecha y no se guarda en bucle', (
    tester,
  ) async {
    final old = testHabit(failCount: 3, periodStart: daysAgo(9));
    datasource.server = () async {
      if (datasource.progressWrites.length > 3) return; // corta el bucle
      datasource.emit([old]);
      throw Exception('permission-denied');
    };
    await openRoom(tester, [old]);

    expect(datasource.progressWrites, hasLength(1));
    expect(lastWrite().keys, ['diedAt']);
    expect(lastWrite()['diedAt'], isA<Timestamp>());
  });

  testWidgets('si falla al guardar la muerte no reintenta en bucle', (
    tester,
  ) async {
    final old = testHabit(periodStart: daysAgo(3));
    datasource.server = () async {
      if (datasource.progressWrites.length > 3) return; // corta el bucle
      datasource.emit([old]);
      throw Exception('permission-denied');
    };
    await openRoom(tester, [old]);

    expect(datasource.progressWrites, hasLength(1));
    expect(lastWrite()['failCount'], 3);
    expect(lastWrite()['diedAt'], isA<Timestamp>());
  });

  testWidgets('pasado el plazo, un doble toque adopta una vez y se ve la '
      'mascota nueva', (tester) async {
    users.croquetas['ana'] = Stream.value(2);
    petTypes = ['teddy', 'ducky', 'penguin'];
    inventory = [('ducky', 1), ('penguin', 0)];
    final duckyImage = await addImage(tester, 'ducky');
    final server = Completer<void>();
    final lost = deadHabit(diedAt: hoursAgo(24));
    datasource
      ..server = (() => server.future)
      ..stored = lost;
    await openRoom(tester, [lost]);
    await tapPet(tester);

    expect(
      find.text('Se fue para siempre: pasaron las 24 horas para revivirla.'),
      findsOneWidget,
    );
    expect(find.text('Usar croqueta'), findsNothing);
    await tester.tap(find.text('Adoptar otra mascota'));
    await settle(tester);

    // Solo las que permite el formulario: las del inventario y teddy.
    expect(find.byType(ChoiceChip), findsNWidgets(2));
    expect(find.text('penguin'), findsNothing);
    expect(onPressed(tester, 'Adoptar'), isNull);
    await tester.tap(find.text('ducky'));
    await tester.pump();
    await tester.tap(find.text('Adoptar'));
    await tester.tap(find.text('Adoptar'));
    await tester.pump();
    expect(onPressed(tester, 'Adoptando…'), isNull);

    final fields = datasource.adoptions.single!;
    expect(fields['petType'], 'ducky');
    expect(fields['failCount'], 0);
    server.complete();
    await settle(tester);
    expect(find.byType(AlertDialog), findsNothing);
    expect(datasource.croquetaUses, isEmpty);

    final pet = pets(tester).single;
    await emit(tester, [
      HabitMapper.toEntity(
        HabitModel.fromMap('h1', {
          ...HabitMapper.toModel(lost).toMap(),
          ...fields,
        }),
      ),
    ]);
    expect(pets(tester), [pet]);
    expectRevived(pet);
    expect(visual(pet).animation!.frames.first.sprite.image, duckyImage);
    expect(pet.level, 1);
    expect(datasource.progressWrites, isEmpty);
  });

  testWidgets('adoptar el mismo tipo saluda como mascota nueva', (
    tester,
  ) async {
    await openRoom(tester, [deadHabit(diedAt: hoursAgo(24))]);
    await emit(tester, [testHabit()]);

    final pet = pets(tester).single;
    expectRevived(pet);
    expect(bubble(pet), '¡Hola! ¿list@ para avanzar?');
  });

  testWidgets('si falla al adoptar avisa y no cambia nada', (tester) async {
    petTypes = ['teddy'];
    final lost = deadHabit(diedAt: hoursAgo(24));
    datasource
      ..server = (() async => throw Exception('unavailable'))
      ..stored = lost;
    await openRoom(tester, [lost]);
    await tapPet(tester);
    await tester.tap(find.text('Adoptar otra mascota'));
    await settle(tester);
    await tester.tap(find.text('teddy'));
    await tester.pump();
    await tester.tap(find.text('Adoptar'));
    await settle(tester);

    expect(
      find.text('No se pudo adoptar. Revisa tu conexión.'),
      findsOneWidget,
    );
    expect(pets(tester).single.period.isDead, isTrue);
  });

  testWidgets('si otro ya adoptó, no cambia nada y lo dice', (tester) async {
    petTypes = ['teddy'];
    datasource.stored = testHabit();
    await openRoom(tester, [deadHabit(diedAt: hoursAgo(24))]);
    await tapPet(tester);
    await tester.tap(find.text('Adoptar otra mascota'));
    await settle(tester);
    await tester.tap(find.text('teddy'));
    await tester.pump();
    await tester.tap(find.text('Adoptar'));
    await settle(tester);

    expect(datasource.adoptions, [null]);
    expect(
      find.text('No se cambió nada: esta mascota ya no está perdida.'),
      findsOneWidget,
    );
  });

  testWidgets('revive una sola vez si el cambio llega de otro dispositivo', (
    tester,
  ) async {
    await openRoom(tester, [deadHabit()]);
    final pet = pets(tester).single;
    final x = pet.position.x;
    await emit(tester, [testHabit()]);
    expectRevived(pet);
    expect(bubble(pet), '¡He vuelto! Gracias por rescatarme 💛');
    expect(find.text('¡Leer ha revivido!'), findsNothing);

    await settle(tester);
    await settle(tester);
    expect(pet.position.x, isNot(x));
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

  testWidgets('editar conserva la fecha de la muerte', (tester) async {
    final diedAt = hoursAgo(1);
    await tester.pumpWidget(
      app(EditHabitScreen(habit: deadHabit(diedAt: diedAt))),
    );
    await settle(tester);
    await saveForm(tester);

    expect(datasource.fullWrites.single.diedAt, diedAt);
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
