import 'package:flutter_test/flutter_test.dart';
import 'package:jatra_nova/core/database/app_database.dart';
import 'package:jatra_nova/core/database/db_tables.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/authentication/data/datasources/auth_local_datasource.dart';
import 'package:jatra_nova/features/authentication/data/repositories/auth_repository_impl.dart';
import 'package:jatra_nova/features/authentication/data/services/salted_sha256_password_hasher.dart';
import 'package:jatra_nova/features/authentication/domain/repositories/i_auth_repository.dart';
import 'package:jatra_nova/features/authentication/domain/services/i_password_hasher.dart';
import 'package:mocktail/mocktail.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _MockAuthLocalDataSource extends Mock implements IAuthLocalDataSource {}

class _FakeDatabaseException extends Fake implements DatabaseException {
  @override
  bool isUniqueConstraintError([String? columnName]) => false;
}

void main() {
  late Database db;
  late IAuthLocalDataSource localDataSource;
  late IPasswordHasher passwordHasher;
  late IAuthRepository repository;

  setUpAll(() {
    sqfliteFfiInit();
  });

  setUp(() async {
    await AppDatabase.configureForTesting(
      databaseFactory: databaseFactoryFfi,
      databasePath: inMemoryDatabasePath,
    );
    db = await AppDatabase.instance.database;
    localDataSource = AuthLocalDataSourceImpl(db);
    passwordHasher = SaltedSha256PasswordHasher();
    repository = AuthRepositoryImpl(localDataSource, passwordHasher);
  });

  tearDown(() async {
    await AppDatabase.resetConfiguration();
  });

  group('AuthRepositoryImpl - integration with SQLite', () {
    test(
      'registers user, stores salted hash in DB, and never leaks credentials',
      () async {
        const rawPassword = 'MySecretPassword123';
        final result = await repository.register(
          fullName: '  Rahim Uddin  ',
          email: '  Rahim@Example.COM ',
          mobile: '+8801755000001',
          password: rawPassword,
        );

        expect(result.isRight(), isTrue);
        final user = result.getOrElse(() => throw StateError('Expected Right'));
        expect(user.fullName, 'Rahim Uddin');
        expect(user.email, 'rahim@example.com');
        expect(user.mobile, '01755000001');
        expect(user.id, isNotEmpty);

        final rows = await db.query(
          DbTables.users,
          where: '${UsersCols.id} = ?',
          whereArgs: <Object?>[user.id],
        );
        expect(rows.length, 1);
        final storedHash = rows.first[UsersCols.credentialHash]! as String;
        expect(storedHash.startsWith('v1\$'), isTrue);
        expect(storedHash.contains(rawPassword), isFalse);
        expect(passwordHasher.verifyPassword(rawPassword, storedHash), isTrue);
      },
    );

    test(
      'maps duplicate email and duplicate mobile to FailureType.conflict',
      () async {
        await repository.register(
          fullName: 'Rahim',
          email: 'rahim@example.com',
          mobile: '01755000001',
          password: 'Password123',
        );

        final dupEmail = await repository.register(
          fullName: 'Karim',
          email: 'RAHIM@example.com',
          mobile: '01855000002',
          password: 'Password123',
        );
        expect(dupEmail.fold((f) => f.type, (_) => null), FailureType.conflict);

        final dupMobile = await repository.register(
          fullName: 'Karim',
          email: 'karim@example.com',
          mobile: '+8801755000001',
          password: 'Password123',
        );
        expect(
          dupMobile.fold((f) => f.type, (_) => null),
          FailureType.conflict,
        );
      },
    );

    test(
      'login succeeds with normalized email or BD mobile and correct password',
      () async {
        await repository.register(
          fullName: 'Rahim',
          email: 'rahim@example.com',
          mobile: '01755000001',
          password: 'Password123',
        );

        final byEmail = await repository.login(
          identifier: '  RAHIM@EXAMPLE.COM ',
          password: 'Password123',
        );
        expect(byEmail.isRight(), isTrue);

        final byMobile = await repository.login(
          identifier: '8801755000001',
          password: 'Password123',
        );
        expect(byMobile.isRight(), isTrue);
      },
    );

    test(
      'login returns neutral FailureType.unauthorized for wrong password or unknown user',
      () async {
        await repository.register(
          fullName: 'Rahim',
          email: 'rahim@example.com',
          mobile: '01755000001',
          password: 'Password123',
        );

        final wrongPass = await repository.login(
          identifier: 'rahim@example.com',
          password: 'WrongPassword',
        );
        final unknownUser = await repository.login(
          identifier: 'unknown@example.com',
          password: 'Password123',
        );

        final wrongFailure = wrongPass.fold((f) => f, (_) => null);
        final unknownFailure = unknownUser.fold((f) => f, (_) => null);

        expect(wrongFailure?.type, FailureType.unauthorized);
        expect(unknownFailure?.type, FailureType.unauthorized);
        expect(wrongFailure?.code, unknownFailure?.code);
      },
    );

    test(
      'getUserById returns user when present and notFound when absent',
      () async {
        final created = (await repository.register(
          fullName: 'Rahim',
          email: 'rahim@example.com',
          mobile: '01755000001',
          password: 'Password123',
        )).getOrElse(() => throw StateError('Expected Right'));

        final found = await repository.getUserById(created.id);
        expect(found.isRight(), isTrue);

        final missing = await repository.getUserById('non-existent-id');
        expect(missing.fold((f) => f.type, (_) => null), FailureType.notFound);
      },
    );

    test(
      'updateUserProfile updates editable fields, preserves immutable columns, handles email conflicts, and persists',
      () async {
        final created = (await repository.register(
          fullName: 'Rahim',
          email: 'rahim.orig@example.com',
          mobile: '01755000011',
          password: 'Password123',
        )).getOrElse(() => throw StateError('Expected Right'));

        await repository.register(
          fullName: 'Karim',
          email: 'karim.other@example.com',
          mobile: '01855000022',
          password: 'Password123',
        );

        final beforeRows = await db.query(
          DbTables.users,
          where: '${UsersCols.id} = ?',
          whereArgs: <Object?>[created.id],
        );
        final originalHash =
            beforeRows.first[UsersCols.credentialHash]! as String;
        final originalCreatedAt = beforeRows.first[UsersCols.createdAt]! as int;

        // Duplicate email conflict with another user
        final conflict = await repository.updateUserProfile(
          userId: created.id,
          fullName: 'Rahim Updated',
          email: 'KARIM.OTHER@example.com',
          avatarKey: 'preset_explorer',
        );
        expect(conflict.fold((f) => f.type, (_) => null), FailureType.conflict);

        // Missing user -> notFound
        final notFound = await repository.updateUserProfile(
          userId: 'missing-user',
          fullName: 'Rahim Updated',
          email: 'unique@example.com',
          avatarKey: 'initials',
        );
        expect(notFound.fold((f) => f.type, (_) => null), FailureType.notFound);

        // Successful update (preserving internal spaces, normalizing email, updating avatar)
        final updatedResult = await repository.updateUserProfile(
          userId: created.id,
          fullName: '  Rahim   Ahmed  ',
          email: '  RAHIM.NEW@Example.COM ',
          avatarKey: 'preset_commuter',
        );
        expect(updatedResult.isRight(), isTrue);
        final updated = updatedResult.getOrElse(
          () => throw StateError('Expected Right'),
        );
        expect(updated.fullName, 'Rahim   Ahmed');
        expect(updated.email, 'rahim.new@example.com');
        expect(updated.avatarKey, 'preset_commuter');
        expect(updated.mobile, '01755000011');

        final afterRows = await db.query(
          DbTables.users,
          where: '${UsersCols.id} = ?',
          whereArgs: <Object?>[created.id],
        );
        expect(afterRows.first[UsersCols.credentialHash], originalHash);
        expect(afterRows.first[UsersCols.createdAt], originalCreatedAt);
        expect(afterRows.first[UsersCols.mobile], '01755000011');
        expect(
          (afterRows.first[UsersCols.updatedAt]! as int) >= originalCreatedAt,
          isTrue,
        );

        // Clearing optional email succeeds
        final clearedEmail = await repository.updateUserProfile(
          userId: created.id,
          fullName: 'Rahim Ahmed',
          email: '',
          avatarKey: 'initials',
        );
        expect(clearedEmail.fold((_) => 'err', (u) => u.email), isNull);

        // Re-read via fresh AuthLocalDataSourceImpl on DB to confirm persistence
        final freshRepo = AuthRepositoryImpl(
          AuthLocalDataSourceImpl(db),
          passwordHasher,
        );
        final reloaded = await freshRepo.getUserById(created.id);
        expect(reloaded.fold((_) => null, (u) => u.fullName), 'Rahim Ahmed');
        expect(reloaded.fold((_) => 'x', (u) => u.email), isNull);
        expect(reloaded.fold((_) => null, (u) => u.avatarKey), 'initials');
      },
    );
  });

  group('Seeded demo users authentication compatibility', () {
    test(
      'Rahim and Karim authenticate via email and mobile, and reject wrong password',
      () async {
        const demoPass = 'Demo@1234';

        final rahimEmail = await repository.login(
          identifier: 'rahim@jatranova.demo',
          password: demoPass,
        );
        expect(rahimEmail.fold((_) => null, (u) => u.id), 'user_rahim');

        final rahimMobile = await repository.login(
          identifier: '01711000001',
          password: demoPass,
        );
        expect(rahimMobile.fold((_) => null, (u) => u.id), 'user_rahim');

        final karimEmail = await repository.login(
          identifier: 'karim@jatranova.demo',
          password: demoPass,
        );
        expect(karimEmail.fold((_) => null, (u) => u.id), 'user_karim');

        final karimMobile = await repository.login(
          identifier: '01811000002',
          password: demoPass,
        );
        expect(karimMobile.fold((_) => null, (u) => u.id), 'user_karim');

        final wrongPass = await repository.login(
          identifier: 'rahim@jatranova.demo',
          password: 'WrongPassword1',
        );
        expect(
          wrongPass.fold((f) => f.type, (_) => null),
          FailureType.unauthorized,
        );
      },
    );
  });

  group('AuthRepositoryImpl - database error mapping', () {
    test('maps DatabaseException to FailureType.database', () async {
      final mockDs = _MockAuthLocalDataSource();
      when(
        () => mockDs.findAuthRecordByEmail(any()),
      ).thenThrow(_FakeDatabaseException());
      final repoWithMock = AuthRepositoryImpl(mockDs, passwordHasher);

      final result = await repoWithMock.login(
        identifier: 'rahim@example.com',
        password: 'Password123',
      );

      expect(result.fold((f) => f.type, (_) => null), FailureType.database);
    });
  });
}
