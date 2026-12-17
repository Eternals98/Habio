import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:per_habit/features/habit/application/habit.services.dart';
import 'package:per_habit/features/habit/data/datasources/habit_datasource.dart';
import 'package:per_habit/features/habit/data/habit_repository_impl.dart';
import 'package:per_habit/features/habit/data/mappers/habit_mapper.dart';
import 'package:per_habit/features/user/data/mappers/user_profile_mapper.dart';
import 'package:per_habit/features/user/domain/entities/user_profile.dart';

import '../fake_firestore.dart';
import 'fake_habit_datasource.dart';

void main() {
  const habitPath = 'rooms/sala/habits/h1';
  final dead = testHabit(
    failCount: 3,
    streak: 2,
    periodStart: daysAgo(9),
    diedAt: hoursAgo(23),
  );
  late FakeFirestore db;
  late HabitRepositoryImpl repository;

  setUp(() {
    db =
        FakeFirestore()
          ..docs[habitPath] = HabitMapper.toModel(dead).toMap()
          ..docs['users/ana'] = {'croquetasEspeciales': 1, 'habipoints': 9};
    repository = HabitRepositoryImpl(HabitDatasourceImpl(db));
  });

  test('sin misiones no hay lote ni se toca al usuario', () async {
    await repository.updateProgress(dead.copyWith(progress: 1));

    expect(db.batches, isEmpty);
    expect(db.docs[habitPath]!['progress'], 1);
    expect(db.docs['users/ana'], {'croquetasEspeciales': 1, 'habipoints': 9});
  });

  test('usar revive y resta una; repetir no gasta otra', () async {
    db.docs['users/ana']!['croquetasEspeciales'] = 2;
    final before = {...db.docs[habitPath]!};
    final use = UseCroquetaUseCase(repository);

    expect(await use(dead, 'ana'), isTrue);
    expect(await use(dead, 'ana'), isFalse);

    expect(db.docs['users/ana'], {'croquetasEspeciales': 1, 'habipoints': 9});
    expect(db.docs[habitPath], {
      ...before,
      'progress': 0,
      'streak': 0,
      'failCount': 0,
      'periodStart': daysAgo(0),
      'diedAt': null,
    });
  });

  test('fuera de plazo no gasta ni revive', () async {
    final diedAt = Timestamp.fromDate(hoursAgo(24));
    db.docs[habitPath]!['diedAt'] = diedAt;

    // El móvil aún la cree dentro de plazo: manda la fecha del servidor.
    expect(await UseCroquetaUseCase(repository)(dead, 'ana'), isFalse);
    expect(db.docs['users/ana']!['croquetasEspeciales'], 1);
    expect(db.docs[habitPath]!['failCount'], 3);
    expect(db.docs[habitPath]!['diedAt'], diedAt);
  });

  test('una fecha de muerte que llega tarde no mata a la revivida', () async {
    expect(await UseCroquetaUseCase(repository)(dead, 'ana'), isTrue);
    final revived = {...db.docs[habitPath]!};

    await repository.updateProgress(dead, diedAtOnly: true);

    expect(db.docs[habitPath], {
      ...revived,
      'diedAt': Timestamp.fromDate(dead.diedAt!),
    });
    expect(db.docs[habitPath]!['failCount'], 0);
  });

  group('adoptar', () {
    test('con el plazo vencido cambia solo la mascota', () async {
      db.docs[habitPath]!['diedAt'] = Timestamp.fromDate(hoursAgo(24));
      final before = {...db.docs[habitPath]!};
      final adopt = AdoptPetUseCase(repository);

      expect(await adopt(dead, 'ducky'), isTrue);
      expect(await adopt(dead, 'penguin'), isFalse);

      expect(db.docs[habitPath], {
        ...before,
        'petType': 'ducky',
        'level': 1,
        'experience': 0,
        'life': 100,
        'progress': 0,
        'streak': 0,
        'failCount': 0,
        'periodStart': daysAgo(0),
        'diedAt': null,
      });
      expect(db.docs['users/ana']!['croquetasEspeciales'], 1);
    });

    for (final (name, stored) in [
      ('dentro del plazo', dead),
      ('muerta sin fecha', testHabit(failCount: 3)),
      ('ya viva', testHabit()),
    ]) {
      test('$name no cambia nada', () async {
        db.docs[habitPath] = HabitMapper.toModel(stored).toMap();
        final before = {...db.docs[habitPath]!};

        expect(await AdoptPetUseCase(repository)(dead, 'ducky'), isFalse);
        expect(db.docs[habitPath], before);
      });
    }

    test('si el hábito ya no existe no cambia nada', () async {
      db.docs.remove(habitPath);

      expect(await AdoptPetUseCase(repository)(dead, 'ducky'), isFalse);
    });
  });

  for (final user in [
    <String, dynamic>{'croquetasEspeciales': 0},
    <String, dynamic>{},
    null,
  ]) {
    test('sin croquetas ($user) no cambia nada', () async {
      db.docs.remove('users/ana');
      if (user != null) db.docs['users/ana'] = {...user};

      expect(await UseCroquetaUseCase(repository)(dead, 'ana'), isFalse);
      expect(db.docs['users/ana'], user);
      expect(db.docs[habitPath]!['failCount'], 3);
    });
  }

  test('guardar el perfil no incluye las croquetas', () {
    final profile = UserProfile.initial(id: 'ana', email: 'ana@test.com');

    expect(
      UserProfileMapper.toModel(profile).toMap(),
      isNot(contains('croquetasEspeciales')),
    );
  });
}
