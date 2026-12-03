import 'package:flutter_test/flutter_test.dart';
import 'package:jatra_nova/core/database/app_database.dart';
import 'package:jatra_nova/core/database/db_tables.dart';
import 'package:jatra_nova/features/authentication/data/datasources/auth_local_datasource.dart';
import 'package:jatra_nova/features/authentication/data/models/user_model.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  late Database db;
  late IAuthLocalDataSource dataSource;

  const nowMs = 1795600000000;

  setUpAll(() {
    sqfliteFfiInit();
  });

  setUp(() async {
    await AppDatabase.configureForTesting(
      databaseFactory: databaseFactoryFfi,
      databasePath: inMemoryDatabasePath,
    );
    db = await AppDatabase.instance.database;
    dataSource = AuthLocalDataSourceImpl(db);
  });

  tearDown(() async {
    await AppDatabase.resetConfiguration();
  });

  UserModel buildUser({
    String id = 'user-1',
    String fullName = 'Test Rahim',
    String mobile = '01755000001',
    String? email = 'rahim@example.com',
  }) {
    return UserModel(
      id: id,
      fullName: fullName,
      mobile: mobile,
      email: email,
      createdAtUtcMs: nowMs,
      updatedAtUtcMs: nowMs,
    );
  }

  group('AuthLocalDataSourceImpl', () {
    test('inserts user and finds by email, mobile, and ID', () async {
      final user = buildUser();
      await dataSource.insertUser(user: user, credentialHash: 'v1\$salt\$hash');

      final byEmail = await dataSource.findUserByEmail('rahim@example.com');
      final byMobile = await dataSource.findUserByMobile('01755000001');
      final byId = await dataSource.findUserById('user-1');

      expect(byEmail?.id, 'user-1');
      expect(byMobile?.id, 'user-1');
      expect(byId?.fullName, 'Test Rahim');

      final authByEmail = await dataSource.findAuthRecordByEmail(
        'rahim@example.com',
      );
      expect(authByEmail?.credentialHash, 'v1\$salt\$hash');

      final authByMobile = await dataSource.findAuthRecordByMobile(
        '01755000001',
      );
      expect(authByMobile?.credentialHash, 'v1\$salt\$hash');
    });

    test('returns null when user is missing', () async {
      expect(await dataSource.findUserByEmail('none@example.com'), isNull);
      expect(await dataSource.findUserByMobile('01799999999'), isNull);
      expect(await dataSource.findUserById('missing-id'), isNull);
    });

    test('enforces UNIQUE constraint on mobile and email', () async {
      await dataSource.insertUser(
        user: buildUser(id: 'u1', mobile: '01755000001', email: 'a@b.com'),
        credentialHash: 'v1\$s1\$h1',
      );

      await expectLater(
        () => dataSource.insertUser(
          user: buildUser(id: 'u2', mobile: '01755000001', email: 'c@d.com'),
          credentialHash: 'v1\$s2\$h2',
        ),
        throwsA(
          predicate<Object>(
            (e) => e is DatabaseException && e.isUniqueConstraintError(),
          ),
        ),
      );

      await expectLater(
        () => dataSource.insertUser(
          user: buildUser(id: 'u3', mobile: '01811000002', email: 'a@b.com'),
          credentialHash: 'v1\$s3\$h3',
        ),
        throwsA(
          predicate<Object>(
            (e) => e is DatabaseException && e.isUniqueConstraintError(),
          ),
        ),
      );
    });

    test('leaves existing seeded catalog tables unaffected', () async {
      final stopsBefore =
          (await db.rawQuery(
                'SELECT COUNT(*) AS cnt FROM ${DbTables.stops}',
              )).first['cnt']!
              as int;
      await dataSource.insertUser(
        user: buildUser(),
        credentialHash: 'v1\$salt\$hash',
      );
      final stopsAfter =
          (await db.rawQuery(
                'SELECT COUNT(*) AS cnt FROM ${DbTables.stops}',
              )).first['cnt']!
              as int;

      expect(stopsAfter, stopsBefore);
      expect(stopsAfter, greaterThan(0));
    });

    test(
      'updateUserProfile updates only full_name, email, avatar_key, and updated_at while preserving mobile, credential_hash, and created_at',
      () async {
        await dataSource.insertUser(
          user: buildUser(id: 'u-edit', mobile: '01755000099'),
          credentialHash: 'v1\$salt\$secret',
        );

        const updatedAtMs = nowMs + 60000;
        final updated = await dataSource.updateUserProfile(
          userId: 'u-edit',
          fullName: 'Updated Rahim',
          email: null,
          avatarKey: 'preset_traveler',
          updatedAtUtcMs: updatedAtMs,
        );

        expect(updated, isNotNull);
        expect(updated!.fullName, 'Updated Rahim');
        expect(updated.email, isNull);
        expect(updated.avatarKey, 'preset_traveler');
        expect(updated.mobile, '01755000099');
        expect(updated.createdAtUtcMs, nowMs);
        expect(updated.updatedAtUtcMs, updatedAtMs);

        final authRecord = await dataSource.findAuthRecordByMobile(
          '01755000099',
        );
        expect(authRecord?.credentialHash, 'v1\$salt\$secret');

        final missing = await dataSource.updateUserProfile(
          userId: 'missing-id',
          fullName: 'Nobody',
          email: 'nobody@example.com',
          avatarKey: 'initials',
          updatedAtUtcMs: updatedAtMs,
        );
        expect(missing, isNull);
      },
    );
  });
}
