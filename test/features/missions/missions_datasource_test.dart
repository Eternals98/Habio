import 'package:flutter_test/flutter_test.dart';
import 'package:per_habit/features/habit/data/datasources/habit_datasource.dart';
import 'package:per_habit/features/habit/data/habit_repository_impl.dart';
import 'package:per_habit/features/habit/data/mappers/habit_mapper.dart';
import 'package:per_habit/features/missions/data/missions_datasource.dart';
import 'package:per_habit/features/missions/domain/mission.dart';
import 'package:per_habit/features/store/data/datasources/shop_datasource.dart';

import '../fake_firestore.dart';
import '../habit/fake_habit_datasource.dart';

void main() {
  const habitPath = 'rooms/sala/habits/h1';
  const missions = 'users/ana/missions';

  // Jueves con las misiones mark, streak y carry.
  final today = DateTime(2026, 12, 17, 9);
  const dayPath = '$missions/day_2026-12-17';
  const weekPath = '$missions/week_2026-12-14';

  late FakeFirestore db;
  late MissionsDatasource datasource;

  setUp(() {
    db =
        FakeFirestore()
          ..docs[habitPath] = HabitMapper.toModel(testHabit()).toMap()
          ..docs['users/ana'] = {'habipoints': 9, 'croquetasEspeciales': 1};
    datasource = MissionsDatasource(db);
  });

  Mission daily(String id, [DateTime? day]) =>
      dailyMissions(day ?? today).singleWhere((m) => m.id == id);

  /// El primer día desde hoy en que toca la misión [id].
  DateTime dayOf(String id) {
    var day = today;
    while (!dailyMissions(day).any((m) => m.id == id)) {
      day = DateTime(day.year, day.month, day.day + 1, 9);
    }
    return day;
  }

  test('las misiones de hoy son las que usan estas pruebas', () {
    expect(
      [for (final m in dailyMissions(today)) m.id],
      ['mark', 'streak', 'carry'],
    );
  });

  group('marcar', () {
    final habit = testHabit(progress: 1, streak: 3);
    late HabitRepositoryImpl repository;
    setUp(() => repository = HabitRepositoryImpl(HabitDatasourceImpl(db)));

    MissionsDone done() =>
        MissionsDone('ana', missionsOfMark(habit, today), today);

    test('guarda progreso y misiones en un solo lote, sin duplicar', () async {
      await repository.updateProgress(habit, missions: done());
      await repository.updateProgress(habit, missions: done());

      expect(db.batches, hasLength(2));
      expect(
        [for (final (path, _) in db.batches.first) path],
        [habitPath, dayPath, weekPath],
      );
      expect(db.docs[habitPath]!['progress'], 1);
      expect(db.docs[dayPath], {
        'done': ['mark', 'goal', 'early', 'streak'],
      });
      expect(db.docs[weekPath], {
        'goalDays': ['2026-12-17'],
      });
      expect(db.docs['users/ana'], {'habipoints': 9, 'croquetasEspeciales': 1});
    });

    test('sin cumplir la meta no cuenta el día de la semana', () async {
      await repository.updateProgress(
        testHabit(),
        missions: MissionsDone('ana', const ['mark'], today),
      );
      expect(db.docs, isNot(contains(weekPath)));
    });

    test('si falla no queda nada a medias', () async {
      db.error = Exception('permission-denied');
      await expectLater(
        repository.updateProgress(habit, missions: done()),
        throwsException,
      );
      expect(db.docs[habitPath]!['progress'], 0);
      expect(db.docs, isNot(contains(dayPath)));
    });
  });

  group('recoger', () {
    test('da los puntos una vez, aunque lo pidan dos a la vez', () async {
      db.docs[dayPath] = {
        'done': ['mark'],
      };
      final results = await Future.wait([
        datasource.claim('ana', daily('mark'), today),
        datasource.claim('ana', daily('mark'), today),
      ]);

      expect(results, [true, false]);
      expect(await datasource.claim('ana', daily('mark'), today), isFalse);
      expect(db.docs['users/ana']!['habipoints'], 19);
      expect(db.docs[dayPath]!['claimed'], ['mark']);
      expect(db.docs[weekPath], {
        'dailyClaims': ['2026-12-17:mark'],
      });
    });

    test('comprar después no pisa lo recogido', () async {
      db.docs[dayPath] = {
        'done': ['mark'],
      };
      await datasource.claim('ana', daily('mark'), today);
      await ShopDatasourceImpl(db).purchaseHabiPoints('ana', 100);

      expect(db.docs['users/ana'], {
        'habipoints': 119,
        'croquetasEspeciales': 1,
      });
    });

    Future<void> expectNothing(Mission mission, [DateTime? now]) async {
      final before = {
        for (final e in db.docs.entries) e.key: {...e.value},
      };
      expect(await datasource.claim('ana', mission, now ?? today), isFalse);
      expect(db.docs, before);
    }

    test('sin estar hecha no cambia nada', () async {
      await expectNothing(daily('mark'));
      for (final mission in weeklyMissions) {
        await expectNothing(mission);
      }
      db.docs[weekPath] = {
        'goalDays': ['1', '2', '3', '4'],
        'dailyClaims': ['1', '2', '3', '4', '5', '6', '7', '8', '9'],
      };
      for (final mission in weeklyMissions) {
        await expectNothing(mission);
      }
    });

    test('una hecha que hoy no toca no da nada', () async {
      db.docs[dayPath] = {
        'done': ['visit'],
      };
      await expectNothing(daily('visit', dayOf('visit')));
    });

    test('la de ayer y la de la semana pasada se pierden', () async {
      db.docs[dayPath] = {
        'done': ['mark'],
      };
      db.docs[weekPath] = {
        'goalDays': ['1', '2', '3', '4', '5'],
      };
      await expectNothing(daily('mark'), DateTime(2026, 12, 18));
      // Dos días después vuelve a tocar, pero hay que hacerla otra vez.
      await expectNothing(daily('mark'), DateTime(2026, 12, 19));
      await expectNothing(weeklyMissions.first, DateTime(2026, 12, 21));
    });

    test('las semanales dan la croqueta y el giro una sola vez', () async {
      db.docs['users/ana/wheel/meta'] = {'extraSpins': 2, 'totalSpins': 7};
      db.docs[weekPath] = {
        'goalDays': ['1', '2', '3', '4', '5'],
        'dailyClaims': [for (var i = 0; i < 10; i++) '$i'],
      };
      for (final mission in weeklyMissions) {
        expect(await datasource.claim('ana', mission, today), isTrue);
        expect(await datasource.claim('ana', mission, today), isFalse);
      }
      expect(db.docs['users/ana'], {'habipoints': 9, 'croquetasEspeciales': 2});
      expect(db.docs['users/ana/wheel/meta'], {
        'extraSpins': 3,
        'totalSpins': 7,
      });
    });

    test('el giro se da aunque nunca se haya usado la ruleta', () async {
      db.docs[weekPath] = {
        'dailyClaims': [for (var i = 0; i < 10; i++) '$i'],
      };
      expect(await datasource.claim('ana', weeklyMissions.last, today), isTrue);
      expect(db.docs['users/ana/wheel/meta'], {'extraSpins': 1});
    });

    test('all se comprueba con los hábitos guardados', () async {
      final day = dayOf('all');
      final met = testHabit(progress: 1, periodStart: missionDay(day));
      final gone = testHabit(id: 'h2', periodStart: missionDay(day));
      Future<bool> claim() =>
          datasource.claim('ana', daily('all', day), day, habits: [met, gone]);

      // El móvil lo cree cumplido, pero lo guardado dice que no.
      expect(await claim(), isFalse);
      db.docs[habitPath] = HabitMapper.toModel(met).toMap();
      expect(await claim(), isTrue);
      expect(await claim(), isFalse);
      expect(db.docs['users/ana']!['habipoints'], 29);
    });

    test('si falla no da nada y se puede repetir', () async {
      db.docs[dayPath] = {
        'done': ['mark'],
      };
      db.error = Exception('unavailable');
      await expectLater(
        datasource.claim('ana', daily('mark'), today),
        throwsException,
      );
      expect(db.docs['users/ana']!['habipoints'], 9);

      db.error = null;
      expect(await datasource.claim('ana', daily('mark'), today), isTrue);
    });
  });
}
