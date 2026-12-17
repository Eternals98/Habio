import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:per_habit/core/config/providers/config_provider.dart';
import 'package:per_habit/features/auth/domain/entities/auth_user.dart';
import 'package:per_habit/features/auth/domain/repositories/auth_repository.dart';
import 'package:per_habit/features/auth/presentation/controllers/auth_providers.dart';
import 'package:per_habit/features/habit/data/mappers/habit_mapper.dart';
import 'package:per_habit/features/habit/domain/entities/habit.dart';
import 'package:per_habit/features/habit/presentation/controllers/habit_provider.dart';
import 'package:per_habit/features/missions/data/missions_datasource.dart';
import 'package:per_habit/features/missions/domain/mission.dart';
import 'package:per_habit/features/missions/presentation/controllers/missions_provider.dart';
import 'package:per_habit/features/missions/presentation/screens/missions_screen.dart';
import 'package:per_habit/features/missions/presentation/widgets/missions_button.dart';
import 'package:per_habit/features/room/domain/entities/room.dart';
import 'package:per_habit/features/room/presentation/controllers/room_providers.dart';
import 'package:per_habit/features/user/domain/repositories/user_repository.dart';
import 'package:per_habit/features/user/presentation/controllers/user_provider.dart';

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

class _FakeUsers extends Fake implements UserRepository {}

/// Deja elegir qué documento se ve y cuándo falla.
class _Datasource extends MissionsDatasource {
  Stream<MissionLog>? logs;
  _Datasource(super.firestore);

  @override
  Stream<MissionLog> watch(String uid, String docId) =>
      logs ?? super.watch(uid, docId);
}

void main() {
  // Hoy tocan mark, streak y carry.
  const dayPath = 'users/ana/missions/day_2026-12-17';
  const weekPath = 'users/ana/missions/week_2026-12-14';

  late DateTime now;
  late FakeFirestore db;
  late _Datasource datasource;
  late _FakeAuth auth;
  late int wheelReads;
  late Map<String, List<Habit>> habits;

  setUp(() {
    now = DateTime(2026, 12, 17, 9);
    db =
        FakeFirestore()
          ..docs['users/ana'] = {'habipoints': 0, 'croquetasEspeciales': 0};
    datasource = _Datasource(db);
    auth = _FakeAuth();
    wheelReads = 0;
    habits = {};
  });

  Room room(String id, String ownerId) => Room(
    id: id,
    name: id,
    ownerId: ownerId,
    members: const [],
    createdAt: DateTime(2024),
    shared: false,
    order: 0,
  );

  Future<void> open(
    WidgetTester tester, {
    String location = '/missions',
    double textScale = 1,
    bool settle = true,
  }) async {
    final router = GoRouter(
      initialLocation: location,
      routes: [
        GoRoute(
          path: '/',
          builder: (_, __) => const Scaffold(body: MissionsButton()),
        ),
        GoRoute(path: '/missions', builder: (_, __) => const MissionsScreen()),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authRepositoryProvider.overrideWithValue(auth),
          userRepositoryProvider.overrideWithValue(_FakeUsers()),
          missionsDatasourceProvider.overrideWithValue(datasource),
          missionsClockProvider.overrideWithValue(() => now),
          roomStreamProvider.overrideWith(
            (ref, uid) =>
                Stream.value([room('propia', uid), room('ajena', 'otro')]),
          ),
          habitsByRoomProvider.overrideWith(
            (ref, id) => Stream.value(habits[id]!),
          ),
          userWheelMetaProvider.overrideWith((ref, uid) async {
            wheelReads++;
            return {...?db.docs['users/$uid/wheel/meta']};
          }),
        ],
        child: MaterialApp.router(
          routerConfig: router,
          builder:
              (context, child) => MediaQuery(
                data: MediaQuery.of(
                  context,
                ).copyWith(textScaler: TextScaler.linear(textScale)),
                child: child!,
              ),
        ),
      ),
    );
    if (settle) {
      await tester.pumpAndSettle();
    } else {
      await tester.pump();
    }
  }

  Finder cardOf(String text) =>
      find.ancestor(of: find.text(text), matching: find.byType(Card));
  Finder inCard(String card, String text) =>
      find.descendant(of: cardOf(card), matching: find.text(text));

  ElevatedButton button(WidgetTester tester, String card) => tester.widget(
    find.descendant(of: cardOf(card), matching: find.byType(ElevatedButton)),
  );

  Future<void> claim(WidgetTester tester, String card) async {
    await tester.ensureVisible(inCard(card, 'Recoger'));
    await tester.pumpAndSettle();
    await tester.tap(inCard(card, 'Recoger'));
    await tester.pumpAndSettle();
  }

  const mark = 'Marca un hábito';
  const days = 'Cumple alguna meta en 5 días distintos';
  const claims = 'Completa 10 misiones diarias y recoge sus premios';

  void tall(WidgetTester tester) {
    tester.view
      ..physicalSize = const Size(800, 2000)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  testWidgets('muestra las 5 con su premio, su avance y sin poder recoger', (
    tester,
  ) async {
    tall(tester);
    db.docs[weekPath] = {
      'goalDays': ['1', '2', '3'],
    };
    await open(tester);

    expect(find.byType(Card), findsNWidgets(5));
    expect(inCard(mark, 'Premio: 10 HabiPoints'), findsOneWidget);
    expect(inCard(mark, 'Por hacer'), findsOneWidget);
    expect(inCard(days, 'Premio: 1 croqueta que revive'), findsOneWidget);
    expect(inCard(days, '3 de 5 días'), findsOneWidget);
    expect(inCard(claims, 'Premio: 1 giro extra de la ruleta'), findsOneWidget);
    expect(inCard(claims, '0 de 10 misiones'), findsOneWidget);
    expect(find.text('Cambian cada día a las 00:00.'), findsOneWidget);
    expect(find.text('Se reinician el lunes a las 00:00.'), findsOneWidget);
    for (final text in [mark, days, claims]) {
      expect(button(tester, text).onPressed, isNull);
    }
  });

  testWidgets('un doble toque recoge una vez, avisa y queda recogida', (
    tester,
  ) async {
    tall(tester);
    db.docs[dayPath] = {
      'done': ['mark'],
    };
    await open(tester);
    expect(inCard(mark, 'Hecha'), findsOneWidget);

    await tester.tap(inCard(mark, 'Recoger'));
    await tester.tap(inCard(mark, 'Recoger'));
    await tester.pumpAndSettle();

    expect(find.text('¡Premio recogido: 10 HabiPoints!'), findsOneWidget);
    expect(inCard(mark, 'Recogida'), findsOneWidget);
    expect(inCard(mark, 'Recoger'), findsNothing);
    expect(inCard(claims, '1 de 10 misiones'), findsOneWidget);
    expect(db.docs['users/ana']!['habipoints'], 10);
  });

  testWidgets('el giro recogido se ve sin reiniciar la app', (tester) async {
    tall(tester);
    db.docs[weekPath] = {
      'dailyClaims': [for (var i = 0; i < 10; i++) '$i'],
    };
    await open(tester);
    final container = ProviderScope.containerOf(
      tester.element(find.byType(MissionsScreen)),
    );
    final before = await container.read(
      availableSpinsFromMetaProvider('ana').future,
    );

    await claim(tester, claims);
    expect(
      await container.read(availableSpinsFromMetaProvider('ana').future),
      before + 1,
    );
    expect(wheelReads, 2);
  });

  testWidgets('si falla al recoger avisa y se puede repetir', (tester) async {
    tall(tester);
    db.docs[dayPath] = {
      'done': ['mark'],
    };
    await open(tester);
    db.error = Exception('unavailable');
    await claim(tester, mark);

    expect(
      find.text('No se pudo recoger. Revisa tu conexión.'),
      findsOneWidget,
    );
    expect(inCard(mark, 'Recogida'), findsNothing);
    expect(db.docs['users/ana']!['habipoints'], 0);

    db.error = null;
    await claim(tester, mark);
    expect(inCard(mark, 'Recogida'), findsOneWidget);
  });

  testWidgets('carga, y si falla lo dice y deja reintentar', (tester) async {
    final logs = StreamController<MissionLog>.broadcast();
    datasource.logs = logs.stream;
    await open(tester, settle: false);
    expect(find.bySemanticsLabel('Cargando misiones'), findsOneWidget);

    logs.addError(Exception('permission-denied'));
    await tester.pumpAndSettle();
    expect(find.textContaining('No se pudieron cargar'), findsOneWidget);
    expect(find.textContaining('permission-denied'), findsNothing);

    datasource.logs = null;
    await tester.tap(find.text('Reintentar'));
    await tester.pumpAndSettle();
    expect(find.text(mark), findsOneWidget);
  });

  testWidgets('el día de all cuentan solo los hábitos de salas propias', (
    tester,
  ) async {
    tall(tester);
    const all = 'Cumple todas tus metas diarias de hoy';
    while (dailyMissions(now)[1].id != 'all') {
      now = DateTime(now.year, now.month, now.day + 1, 9);
    }
    final met = testHabit(progress: 1, periodStart: missionDay(now));
    habits = {
      'propia': [met],
      'ajena': [testHabit(periodStart: missionDay(now))],
    };
    db.docs['rooms/propia/habits/h1'] = HabitMapper.toModel(met).toMap();
    await open(tester);

    await claim(tester, all);
    expect(inCard(all, 'Recogida'), findsOneWidget);
    expect(db.docs['users/ana']!['habipoints'], 20);
  });

  testWidgets('al pasar la medianoche cambian las de hoy', (tester) async {
    tall(tester);
    db.docs[dayPath] = {
      'done': ['mark'],
    };
    now = DateTime(2026, 12, 17, 23, 59, 30);
    await open(tester);
    expect(find.text(mark), findsOneWidget);

    now = DateTime(2026, 12, 18);
    habits = {'propia': []};
    await tester.pump(const Duration(minutes: 1));
    await tester.pumpAndSettle();
    expect(find.text(mark), findsNothing);
    expect(inCard('Cumple la meta de un hábito', 'Por hacer'), findsOneWidget);
  });

  testWidgets('al cambiar de cuenta se ven las de la nueva', (tester) async {
    tall(tester);
    db.docs[dayPath] = {
      'done': ['mark'],
      'claimed': ['mark'],
    };
    await open(tester);
    expect(inCard(mark, 'Recogida'), findsOneWidget);

    auth.events.add(const AuthUser(uid: 'beto', email: 'beto@test.com'));
    await tester.pump();
    await tester.pump();
    expect(find.text('Recogida'), findsNothing);
    await tester.pumpAndSettle();
    expect(inCard(mark, 'Por hacer'), findsOneWidget);
  });

  testWidgets('el botón del inicio cuenta los premios y abre la pantalla', (
    tester,
  ) async {
    await open(tester, location: '/');
    expect(find.text('0'), findsNothing);

    db
      ..write(dayPath, {
        'done': ['mark', 'visit'],
      })
      ..write(weekPath, {
        'goalDays': ['1', '2', '3', '4', '5'],
      });
    await tester.pumpAndSettle();
    expect(find.text('2'), findsOneWidget);
    expect(
      find.bySemanticsLabel(RegExp('2 premios por recoger')),
      findsOneWidget,
    );

    await tester.tap(find.text('Misiones'));
    await tester.pumpAndSettle();
    expect(find.byType(MissionsScreen), findsOneWidget);
  });

  testWidgets('cabe en una pantalla pequeña con letra grande', (tester) async {
    tester.view
      ..physicalSize = const Size(320, 480)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    db.docs[dayPath] = {
      'done': ['mark'],
    };
    await open(tester, textScale: 2.5);

    await claim(tester, mark);
    expect(inCard(mark, 'Recogida'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5)); // se va el aviso
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Los premios sin recoger se pierden al renovarse.'),
      200,
    );
    expect(tester.takeException(), isNull);
  });
}
