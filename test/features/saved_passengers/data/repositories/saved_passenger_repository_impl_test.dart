import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jatra_nova/core/database/app_database.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/authentication/data/datasources/auth_local_datasource.dart';
import 'package:jatra_nova/features/authentication/data/repositories/auth_repository_impl.dart';
import 'package:jatra_nova/features/authentication/data/services/salted_sha256_password_hasher.dart';
import 'package:jatra_nova/features/authentication/domain/entities/user_entity.dart';
import 'package:jatra_nova/features/authentication/domain/repositories/i_auth_repository.dart';
import 'package:jatra_nova/features/saved_passengers/data/datasources/saved_passenger_local_datasource.dart';
import 'package:jatra_nova/features/saved_passengers/data/models/saved_passenger_model.dart';
import 'package:jatra_nova/features/saved_passengers/data/repositories/saved_passenger_repository_impl.dart';
import 'package:jatra_nova/features/saved_passengers/domain/repositories/i_saved_passenger_repository.dart';
import 'package:mocktail/mocktail.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _MockSavedPassengerDataSource extends Mock
    implements ISavedPassengerLocalDataSource {}

class _MockAuthRepository extends Mock implements IAuthRepository {}

class _FakeUniqueDatabaseException extends Fake implements DatabaseException {
  @override
  bool isUniqueConstraintError([String? columnName]) => true;
}

class _FakeGenericDatabaseException extends Fake implements DatabaseException {
  @override
  bool isUniqueConstraintError([String? columnName]) => false;
}

void main() {
  late Database db;
  late ISavedPassengerLocalDataSource localDataSource;
  late IAuthRepository authRepository;
  late ISavedPassengerRepository repository;

  setUpAll(() {
    sqfliteFfiInit();
    registerFallbackValue(
      const SavedPassengerModel(
        id: 'fallback',
        userId: 'user_rahim',
        displayName: 'Fallback',
        fullName: 'Fallback',
        mobile: '01822000000',
        createdAtUtcMs: 0,
        updatedAtUtcMs: 0,
      ),
    );
  });

  setUp(() async {
    await AppDatabase.configureForTesting(
      databaseFactory: databaseFactoryFfi,
      databasePath: inMemoryDatabasePath,
    );
    db = await AppDatabase.instance.database;
    localDataSource = SavedPassengerLocalDataSourceImpl(db);
    authRepository = AuthRepositoryImpl(
      AuthLocalDataSourceImpl(db),
      SaltedSha256PasswordHasher(),
    );
    repository = SavedPassengerRepositoryImpl(localDataSource, authRepository);
  });

  tearDown(() async {
    await AppDatabase.resetConfiguration();
  });

  group('SavedPassengerRepositoryImpl - SQLite integration', () {
    test(
      'adds, retrieves, updates, and deletes saved passenger scoped to owner',
      () async {
        final addRes = await repository.addSavedPassenger(
          userId: 'user_rahim',
          fullName: 'Md Karim Uddin',
          displayName: '',
          mobile: '+8801911000011',
          email: '  Friend@Example.COM ',
          relationshipLabel: 'friend',
        );

        expect(addRes.isRight(), isTrue);
        final created = addRes.getOrElse(
          () => throw StateError('Expected Right'),
        );
        expect(created.id, isNotEmpty);
        expect(created.userId, 'user_rahim');
        expect(created.displayName, 'Md Karim Uddin');
        expect(created.mobile, '01911000011');
        expect(created.email, 'friend@example.com');
        expect(created.relationshipLabel, 'friend');

        // Ownership isolation: karim cannot read, update, or delete rahim's record.
        final karimGet = await repository.getSavedPassengerById(
          id: created.id,
          userId: 'user_karim',
        );
        expect(karimGet.fold((f) => f.type, (_) => null), FailureType.notFound);

        final karimUpdate = await repository.updateSavedPassenger(
          id: created.id,
          userId: 'user_karim',
          fullName: 'Tamper',
          mobile: '01911000022',
        );
        expect(
          karimUpdate.fold((f) => f.type, (_) => null),
          FailureType.notFound,
        );

        final karimDelete = await repository.deleteSavedPassenger(
          id: created.id,
          userId: 'user_karim',
        );
        expect(
          karimDelete.fold((f) => f.type, (_) => null),
          FailureType.notFound,
        );

        // Owner updates custom displayName and clears optional fields.
        final updatedRes = await repository.updateSavedPassenger(
          id: created.id,
          userId: 'user_rahim',
          fullName: 'Md Karim Uddin',
          displayName: 'Karim Bhai',
          mobile: '8801911000011',
          email: '',
          relationshipLabel: 'spouse',
        );
        final updated = updatedRes.getOrElse(
          () => throw StateError('Expected Right'),
        );
        expect(updated.displayName, 'Karim Bhai');
        expect(updated.email, isNull);
        expect(updated.relationshipLabel, 'spouse');
        expect(updated.createdAt, created.createdAt);

        final delRes = await repository.deleteSavedPassenger(
          id: created.id,
          userId: 'user_rahim',
        );
        expect(delRes, const Right<Failure, Unit>(unit));
        expect(
          (await repository.getSavedPassengers(
            userId: 'user_rahim',
          )).getOrElse(() => throw StateError('Expected list')),
          isEmpty,
        );
      },
    );

    test(
      'maps duplicate canonical mobile to FailureType.conflict and rejects own account mobile',
      () async {
        // Own account mobile (user_rahim has 01711000001) rejected in repo too.
        final ownRes = await repository.addSavedPassenger(
          userId: 'user_rahim',
          fullName: 'Self Duplicate',
          mobile: '+8801711000001',
        );
        expect(ownRes.fold((f) => f.type, (_) => null), FailureType.validation);
        expect(
          ownRes.fold((f) => f.code, (_) => null),
          'own_mobile_not_allowed',
        );

        final first = await repository.addSavedPassenger(
          userId: 'user_rahim',
          fullName: 'First Passenger',
          mobile: '01911000011',
        );
        expect(first.isRight(), isTrue);

        final second = await repository.addSavedPassenger(
          userId: 'user_rahim',
          fullName: 'Second Passenger',
          mobile: '+8801911000011',
        );
        expect(second.fold((f) => f.type, (_) => null), FailureType.conflict);
        expect(
          second.fold((f) => f.code, (_) => null),
          'duplicate_saved_passenger_mobile',
        );
      },
    );
  });

  group('SavedPassengerRepositoryImpl - exception mapping', () {
    test(
      'maps DatabaseException unique conflict and generic DB errors',
      () async {
        final mockDs = _MockSavedPassengerDataSource();
        final mockAuth = _MockAuthRepository();
        final repo = SavedPassengerRepositoryImpl(mockDs, mockAuth);

        when(() => mockAuth.getUserById('user_rahim')).thenAnswer(
          (_) async => Right<Failure, UserEntity>(
            UserEntity(
              id: 'user_rahim',
              fullName: 'Rahim Ahmed',
              mobile: '01711000001',
              createdAt: DateTime.utc(2026, 11, 25),
              updatedAt: DateTime.utc(2026, 11, 25),
            ),
          ),
        );
        when(
          () => mockDs.findByUserIdAndMobile(
            userId: 'user_rahim',
            mobile: '01911000011',
          ),
        ).thenAnswer((_) async => null);
        when(
          () => mockDs.insertSavedPassenger(any()),
        ).thenThrow(_FakeUniqueDatabaseException());

        final conflictRes = await repo.addSavedPassenger(
          userId: 'user_rahim',
          fullName: 'Race Duplicate',
          mobile: '01911000011',
        );
        expect(
          conflictRes.fold((f) => f.type, (_) => null),
          FailureType.conflict,
        );

        when(
          () => mockDs.getAllByUserId('user_rahim'),
        ).thenThrow(_FakeGenericDatabaseException());
        final dbErrorRes = await repo.getSavedPassengers(userId: 'user_rahim');
        expect(
          dbErrorRes.fold((f) => f.type, (_) => null),
          FailureType.database,
        );
      },
    );
  });
}
