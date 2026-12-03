import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:cryptography/cryptography.dart';
import 'package:dartz/dartz.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jatra_nova/core/database/app_database.dart';
import 'package:jatra_nova/core/database/db_tables.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/tickets/data/services/aes_gcm_qr_token_cipher_impl.dart';
import 'package:jatra_nova/features/tickets/data/services/qr_key_dependency_checker_impl.dart';
import 'package:jatra_nova/features/tickets/data/services/qr_master_key_store_impl.dart';
import 'package:jatra_nova/features/tickets/data/services/qr_token_generator_impl.dart';
import 'package:jatra_nova/features/tickets/data/services/qr_token_service_impl.dart';
import 'package:jatra_nova/features/tickets/data/services/secure_key_value_store.dart';
import 'package:jatra_nova/features/tickets/domain/entities/qr_token_entities.dart';
import 'package:jatra_nova/features/tickets/domain/services/i_qr_master_key_store.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _InMemoryFakeSecureStore implements ISecureKeyValueStore {
  _InMemoryFakeSecureStore([Map<String, String>? initialValues])
    : storage = Map<String, String>.from(initialValues ?? <String, String>{});

  final Map<String, String> storage;
  bool throwOnRead = false;
  bool throwOnWrite = false;
  int readCount = 0;
  int writeCount = 0;

  @override
  Future<String?> read({required String key}) async {
    readCount++;
    if (throwOnRead) {
      throw PlatformException(
        code: 'keystore_read_error',
        message: 'Simulated Android Keystore failure',
      );
    }
    return storage[key];
  }

  @override
  Future<void> write({required String key, required String value}) async {
    writeCount++;
    if (throwOnWrite) {
      throw PlatformException(
        code: 'keystore_write_error',
        message: 'Simulated Android Keystore write failure',
      );
    }
    storage[key] = value;
  }
}

class _FixedByteRandom implements Random {
  _FixedByteRandom(this.fillByte);

  final int fillByte;

  @override
  bool nextBool() => fillByte.isOdd;

  @override
  double nextDouble() => fillByte / 256.0;

  @override
  int nextInt(int max) => fillByte % max;
}

void main() {
  const int nowMs = 1795600000000;
  const String sampleTicketId = 'tkt-sample-001';

  setUpAll(() {
    sqfliteFfiInit();
  });

  setUp(() async {
    await AppDatabase.configureForTesting(
      databaseFactory: databaseFactoryFfi,
      databasePath: inMemoryDatabasePath,
    );
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  tearDown(() async {
    await AppDatabase.resetConfiguration();
  });

  List<int> decodeUnpaddedBase64Url(String value) {
    final remainder = value.length % 4;
    final padded = remainder == 0 ? value : '$value${'=' * (4 - remainder)}';
    return base64Url.decode(padded);
  }

  Future<void> insertTicketAndQrRow(
    Database db, {
    required String suffix,
    required String tokenHash,
    String? encryptedToken,
    int? keyVersion,
    String status = 'active',
  }) async {
    final trips = await db.query(DbTables.trips, limit: 1);
    final tripId = trips.first[TripsCols.id]! as String;
    final seats = await db.query(
      DbTables.tripSeats,
      where: '${TripSeatsCols.tripId} = ? AND ${TripSeatsCols.status} = ?',
      whereArgs: <Object?>[tripId, 'available'],
      limit: 1,
    );
    final seat = seats.first;
    final seatId = seat[TripSeatsCols.id]! as String;
    final seatNumber = seat[TripSeatsCols.seatNumber]! as String;

    final bookingId = 'bk-$suffix';
    final legId = 'leg-$suffix';
    final passengerId = 'bp-$suffix';
    final ticketId = 'tkt-$suffix';

    await db.insert(DbTables.bookings, <String, Object?>{
      BookingsCols.id: bookingId,
      BookingsCols.bookingNumber: 'JN-$suffix',
      BookingsCols.userId: 'user_rahim',
      BookingsCols.bookingType: 'direct',
      BookingsCols.bookingStatus: 'confirmed',
      BookingsCols.paymentStatus: 'paid',
      BookingsCols.totalAmountMinor: 100000,
      BookingsCols.createdAt: nowMs,
      BookingsCols.updatedAt: nowMs,
    });
    await db.insert(DbTables.bookingLegs, <String, Object?>{
      BookingLegsCols.id: legId,
      BookingLegsCols.bookingId: bookingId,
      BookingLegsCols.tripId: tripId,
      BookingLegsCols.legOrder: 1,
    });
    await db.insert(DbTables.bookingPassengers, <String, Object?>{
      BookingPassengersCols.id: passengerId,
      BookingPassengersCols.bookingId: bookingId,
      BookingPassengersCols.bookingLegId: legId,
      BookingPassengersCols.tripId: tripId,
      BookingPassengersCols.savedPassengerId: null,
      BookingPassengersCols.passengerGroupIndex: 1,
      BookingPassengersCols.passengerName: 'Md Rahim',
      BookingPassengersCols.passengerMobile: '01711000001',
      BookingPassengersCols.passengerEmail: null,
      BookingPassengersCols.seatId: seatId,
      BookingPassengersCols.seatNumberSnapshot: seatNumber,
    });
    await db.update(
      DbTables.tripSeats,
      <String, Object?>{
        TripSeatsCols.status: 'booked',
        TripSeatsCols.bookingId: bookingId,
      },
      where: '${TripSeatsCols.id} = ?',
      whereArgs: <Object?>[seatId],
    );
    await db.insert(DbTables.tickets, <String, Object?>{
      TicketsCols.id: ticketId,
      TicketsCols.ticketNumber: 'TKT-$suffix',
      TicketsCols.bookingId: bookingId,
      TicketsCols.passengerGroupIndex: 1,
      TicketsCols.ownerUserId: 'user_rahim',
      TicketsCols.holderName: 'Md Rahim',
      TicketsCols.holderMobile: '01711000001',
      TicketsCols.holderEmail: null,
      TicketsCols.originalTicketPriceMinor: 100000,
      TicketsCols.status: 'issued',
      TicketsCols.issuedAt: nowMs,
    });
    await db.insert(DbTables.ticketLegs, <String, Object?>{
      TicketLegsCols.id: 'tl-$suffix',
      TicketLegsCols.ticketId: ticketId,
      TicketLegsCols.bookingId: bookingId,
      TicketLegsCols.bookingLegId: legId,
      TicketLegsCols.legOrder: 1,
      TicketLegsCols.bookingPassengerId: passengerId,
      TicketLegsCols.passengerGroupIndex: 1,
      TicketLegsCols.boardingStatus: 'pending',
    });
    await db.insert(DbTables.ticketQrTokens, <String, Object?>{
      TicketQrTokensCols.id: 'qr-$suffix',
      TicketQrTokensCols.ticketId: ticketId,
      TicketQrTokensCols.tokenHash: tokenHash,
      TicketQrTokensCols.encryptedToken: encryptedToken,
      TicketQrTokensCols.keyVersion: keyVersion,
      TicketQrTokensCols.status: status,
      TicketQrTokensCols.createdAt: nowMs,
      TicketQrTokensCols.revokedAt: null,
    });
  }

  group('QrTokenGeneratorImpl', () {
    test('generates 32-byte unpadded URL-safe Base64 token (43 chars)', () {
      final generator = QrTokenGeneratorImpl();
      final pair = generator.generate();

      expect(pair.rawToken.length, 43);
      expect(pair.rawToken, isNot(contains('=')));
      expect(RegExp(r'^[A-Za-z0-9_-]{43}$').hasMatch(pair.rawToken), isTrue);
      expect(decodeUnpaddedBase64Url(pair.rawToken).length, 32);
      expect(generator.isValidRawTokenFormat(pair.rawToken), isTrue);
    });

    test('repeated token generation yields distinct high-entropy values', () {
      final generator = QrTokenGeneratorImpl();
      final tokens = <String>{};
      final hashes = <String>{};

      for (var i = 0; i < 100; i++) {
        final pair = generator.generate();
        tokens.add(pair.rawToken);
        hashes.add(pair.tokenHash);
      }

      expect(tokens.length, 100);
      expect(hashes.length, 100);
    });

    test('tokenHash is lowercase 64-hex SHA-256 over UTF-8 rawToken bytes', () {
      final generator = QrTokenGeneratorImpl();
      final pair = generator.generate();
      final expected = sha256.convert(utf8.encode(pair.rawToken)).toString();

      expect(pair.tokenHash.length, 64);
      expect(RegExp(r'^[0-9a-f]{64}$').hasMatch(pair.tokenHash), isTrue);
      expect(pair.tokenHash, expected);
      expect(
        generator.constantTimeHashEquals(pair.tokenHash, expected),
        isTrue,
      );
    });

    test('opaque token contains zero PII, UUIDs, ticket numbers, or hash', () {
      final generator = QrTokenGeneratorImpl.withRandom(_FixedByteRandom(0xAB));
      final pair = generator.generate();

      expect(pair.rawToken, 'q6urq6urq6urq6urq6urq6urq6urq6urq6urq6urq6s');
      expect(pair.rawToken, isNot(contains('Rahim')));
      expect(pair.rawToken, isNot(contains('01711')));
      expect(pair.rawToken, isNot(contains('tkt-')));
      expect(pair.rawToken, isNot(contains('TKT-')));
      expect(pair.rawToken, isNot(contains(pair.tokenHash)));
    });

    test('format and constant-time hash helpers reject invalid inputs', () {
      final generator = QrTokenGeneratorImpl();
      final valid = generator.generate();

      expect(generator.isValidRawTokenFormat(''), isFalse);
      expect(generator.isValidRawTokenFormat('${valid.rawToken}='), isFalse);
      expect(generator.isValidRawTokenFormat('short'), isFalse);
      expect(
        generator.isValidRawTokenFormat('${valid.rawToken.substring(0, 42)}!'),
        isFalse,
      );
      expect(
        generator.constantTimeHashEquals(
          valid.tokenHash,
          valid.tokenHash.toUpperCase(),
        ),
        isFalse,
      );
      expect(
        generator.constantTimeHashEquals(valid.tokenHash, '${'0' * 63}1'),
        isFalse,
      );
    });
  });

  group('AesGcmQrTokenCipherImpl', () {
    final List<int> keyA = List<int>.generate(32, (int i) => i + 1);
    final List<int> keyB = List<int>.generate(32, (int i) => 255 - i);
    final cipher = AesGcmQrTokenCipherImpl();
    final generator = QrTokenGeneratorImpl();

    test(
      'encrypts with distinct nonces/ciphertexts, 12B nonce + cipherText + 16B MAC, no rawToken leak',
      () async {
        final pair = generator.generate();
        final r1 = await cipher.encrypt(
          rawToken: pair.rawToken,
          keyBytes: keyA,
          ticketId: sampleTicketId,
          keyVersion: 1,
        );
        final r2 = await cipher.encrypt(
          rawToken: pair.rawToken,
          keyBytes: keyA,
          ticketId: sampleTicketId,
          keyVersion: 1,
        );

        final e1 = r1.getOrElse(() => fail('Expected Right'));
        final e2 = r2.getOrElse(() => fail('Expected Right'));

        expect(e1, isNot(e2));
        expect(e1, isNot(contains(pair.rawToken)));
        expect(e2, isNot(contains(pair.rawToken)));

        final b1 = base64Decode(e1);
        final b2 = base64Decode(e2);
        // 12-byte nonce + 43-byte token + 16-byte GCM MAC = 71 bytes
        expect(b1.length, 12 + pair.rawToken.length + 16);
        expect(b2.length, 12 + pair.rawToken.length + 16);

        final box1 = SecretBox.fromConcatenation(
          b1,
          nonceLength: 12,
          macLength: 16,
        );
        final box2 = SecretBox.fromConcatenation(
          b2,
          nonceLength: 12,
          macLength: 16,
        );
        expect(box1.nonce.length, 12);
        expect(box1.mac.bytes.length, 16);
        expect(box1.cipherText.length, pair.rawToken.length);
        expect(box1.nonce, isNot(equals(box2.nonce)));
      },
    );

    test(
      'decrypts exact original rawToken with matching key and AAD',
      () async {
        final pair = generator.generate();
        final encrypted = (await cipher.encrypt(
          rawToken: pair.rawToken,
          keyBytes: keyA,
          ticketId: sampleTicketId,
          keyVersion: 1,
        )).getOrElse(() => fail('Expected encryption success'));

        final decrypted = await cipher.decrypt(
          encryptedToken: encrypted,
          keyBytes: keyA,
          ticketId: sampleTicketId,
          keyVersion: 1,
        );

        expect(decrypted, Right<Failure, String>(pair.rawToken));
      },
    );

    test(
      'rejects wrong key, corrupted nonce/ciphertext/MAC, and wrong AAD',
      () async {
        final pair = generator.generate();
        final encrypted = (await cipher.encrypt(
          rawToken: pair.rawToken,
          keyBytes: keyA,
          ticketId: sampleTicketId,
          keyVersion: 1,
        )).getOrElse(() => fail('Expected encryption success'));
        final rawBytes = base64Decode(encrypted);

        // 1. Wrong key
        final wrongKeyRes = await cipher.decrypt(
          encryptedToken: encrypted,
          keyBytes: keyB,
          ticketId: sampleTicketId,
          keyVersion: 1,
        );
        expect(
          wrongKeyRes,
          const Left<Failure, String>(
            Failure(
              type: FailureType.unauthorized,
              code: 'qr_token_auth_failed',
            ),
          ),
        );

        // 2. Corrupted nonce (byte 0)
        final badNonceBytes = Uint8List.fromList(rawBytes)..[0] ^= 0xFF;
        final badNonceRes = await cipher.decrypt(
          encryptedToken: base64Encode(badNonceBytes),
          keyBytes: keyA,
          ticketId: sampleTicketId,
          keyVersion: 1,
        );
        expect(
          badNonceRes.fold((Failure f) => f.code, (_) => null),
          'qr_token_auth_failed',
        );

        // 3. Corrupted ciphertext (byte 20 inside ciphertext range 12..54)
        final badCipherBytes = Uint8List.fromList(rawBytes)..[20] ^= 0xFF;
        final badCipherRes = await cipher.decrypt(
          encryptedToken: base64Encode(badCipherBytes),
          keyBytes: keyA,
          ticketId: sampleTicketId,
          keyVersion: 1,
        );
        expect(
          badCipherRes.fold((Failure f) => f.code, (_) => null),
          'qr_token_auth_failed',
        );

        // 4. Corrupted MAC tag (last byte)
        final badMacBytes = Uint8List.fromList(rawBytes)
          ..[rawBytes.length - 1] ^= 0xFF;
        final badMacRes = await cipher.decrypt(
          encryptedToken: base64Encode(badMacBytes),
          keyBytes: keyA,
          ticketId: sampleTicketId,
          keyVersion: 1,
        );
        expect(
          badMacRes.fold((Failure f) => f.code, (_) => null),
          'qr_token_auth_failed',
        );

        // 5. Wrong ticketId AAD
        final wrongTicketRes = await cipher.decrypt(
          encryptedToken: encrypted,
          keyBytes: keyA,
          ticketId: 'tkt-other-999',
          keyVersion: 1,
        );
        expect(
          wrongTicketRes.fold((Failure f) => f.code, (_) => null),
          'qr_token_auth_failed',
        );

        // 6. Wrong keyVersion AAD
        final wrongVersionRes = await cipher.decrypt(
          encryptedToken: encrypted,
          keyBytes: keyA,
          ticketId: sampleTicketId,
          keyVersion: 2,
        );
        expect(
          wrongVersionRes.fold((Failure f) => f.code, (_) => null),
          'qr_token_auth_failed',
        );
      },
    );
  });

  group('QrMasterKeyStoreImpl & FlutterSecureKeyValueStoreImpl', () {
    test(
      'first-time key init writes 32-byte key via FlutterSecureStorage and subsequent calls reuse it',
      () async {
        final db = await AppDatabase.instance.database;
        final backingMap = <String, String>{};
        FlutterSecureStorage.setMockInitialValues(backingMap);

        const secureStorage = FlutterSecureStorage(
          aOptions: AndroidOptions(
            resetOnError: false,
            migrateWithBackup: false,
          ),
        );
        final keyStore = QrMasterKeyStoreImpl(
          FlutterSecureKeyValueStoreImpl(secureStorage),
          QrKeyDependencyCheckerImpl(db),
        );

        final first = (await keyStore.getOrCreateActiveKey()).getOrElse(
          () => fail('Expected key creation to succeed'),
        );
        expect(first.keyVersion, IQrMasterKeyStore.currentActiveKeyVersion);
        expect(first.keyBytes.length, 32);
        expect(first.toString(), isNot(contains(base64Encode(first.keyBytes))));
        expect(backingMap.containsKey('jatranova_qr_master_key_v1'), isTrue);

        final second = (await keyStore.getOrCreateActiveKey()).getOrElse(
          () => fail('Expected key reuse to succeed'),
        );
        expect(second.keyBytes, equals(first.keyBytes));
        expect(
          backingMap['jatranova_qr_master_key_v1'],
          base64Encode(first.keyBytes),
        );
      },
    );

    test(
      'simulated app restart retrieves same key through fresh FlutterSecureStorage and service instances',
      () async {
        final db = await AppDatabase.instance.database;
        final backingMap = <String, String>{};
        FlutterSecureStorage.setMockInitialValues(backingMap);

        // Session 1: generate and encrypt token.
        final generator1 = QrTokenGeneratorImpl();
        final cipher1 = AesGcmQrTokenCipherImpl();
        final service1 = QrTokenServiceImpl(
          generator1,
          QrMasterKeyStoreImpl(
            FlutterSecureKeyValueStoreImpl(
              const FlutterSecureStorage(
                aOptions: AndroidOptions(
                  resetOnError: false,
                  migrateWithBackup: false,
                ),
              ),
            ),
            QrKeyDependencyCheckerImpl(db),
          ),
          cipher1,
        );

        final created = (await service1.generateAndEncrypt(
          ticketId: sampleTicketId,
        )).getOrElse(() => fail('Expected generateAndEncrypt to succeed'));

        // Session 2: brand new service/keyStore/storage wrapper instances, same persisted platform map.
        FlutterSecureStorage.setMockInitialValues(
          Map<String, String>.from(backingMap),
        );
        final service2 = QrTokenServiceImpl(
          QrTokenGeneratorImpl(),
          QrMasterKeyStoreImpl(
            FlutterSecureKeyValueStoreImpl(
              const FlutterSecureStorage(
                aOptions: AndroidOptions(
                  resetOnError: false,
                  migrateWithBackup: false,
                ),
              ),
            ),
            QrKeyDependencyCheckerImpl(db),
          ),
          AesGcmQrTokenCipherImpl(),
        );

        final recovered = await service2.recoverAndVerify(
          ticketId: sampleTicketId,
          encryptedToken: created.encryptedToken,
          keyVersion: created.keyVersion,
          expectedTokenHash: created.tokenHash,
        );

        expect(recovered, Right<Failure, String>(created.rawToken));
      },
    );

    test(
      'rejects unsupported key versions without reading or creating keys',
      () async {
        final db = await AppDatabase.instance.database;
        final fakeStore = _InMemoryFakeSecureStore();
        final keyStore = QrMasterKeyStoreImpl(
          fakeStore,
          QrKeyDependencyCheckerImpl(db),
        );

        for (final version in <int>[-1, 0, 2, 99]) {
          final res = await keyStore.getKeyForVersion(version);
          expect(
            res,
            const Left<Failure, QrMasterKeyMaterial>(
              Failure(
                type: FailureType.validation,
                code: 'unsupported_qr_key_version',
              ),
            ),
          );
        }
        expect(fakeStore.readCount, 0);
        expect(fakeStore.writeCount, 0);
      },
    );

    test(
      'creates key safely when ticket_qr_tokens only has legacy NULL encrypted columns',
      () async {
        final db = await AppDatabase.instance.database;
        await insertTicketAndQrRow(
          db,
          suffix: 'legacy-null',
          tokenHash: 'a' * 64,
          encryptedToken: null,
          keyVersion: null,
        );

        final fakeStore = _InMemoryFakeSecureStore();
        final keyStore = QrMasterKeyStoreImpl(
          fakeStore,
          QrKeyDependencyCheckerImpl(db),
        );

        final res = await keyStore.getOrCreateActiveKey();
        expect(res.isRight(), isTrue);
        expect(fakeStore.writeCount, 1);
      },
    );

    test(
      'fails closed when key is missing and SQLite has dependent encrypted row (never creates silent replacement key)',
      () async {
        final db = await AppDatabase.instance.database;
        await insertTicketAndQrRow(
          db,
          suffix: 'dependent-v1',
          tokenHash: 'b' * 64,
          encryptedToken: 'cipher-payload-placeholder',
          keyVersion: 1,
        );

        final fakeStore = _InMemoryFakeSecureStore();
        final keyStore = QrMasterKeyStoreImpl(
          fakeStore,
          QrKeyDependencyCheckerImpl(db),
        );

        final createResult = await keyStore.getOrCreateActiveKey();
        final getResult = await keyStore.getKeyForVersion(1);

        expect(
          createResult,
          const Left<Failure, QrMasterKeyMaterial>(
            Failure(type: FailureType.unauthorized, code: 'qr_key_unavailable'),
          ),
        );
        expect(
          getResult,
          const Left<Failure, QrMasterKeyMaterial>(
            Failure(type: FailureType.unauthorized, code: 'qr_key_unavailable'),
          ),
        );
        expect(fakeStore.writeCount, 0);
        expect(fakeStore.storage, isEmpty);
      },
    );

    test(
      'secure storage read exception fails closed and never writes replacement key',
      () async {
        final db = await AppDatabase.instance.database;
        final fakeStore = _InMemoryFakeSecureStore()..throwOnRead = true;
        final keyStore = QrMasterKeyStoreImpl(
          fakeStore,
          QrKeyDependencyCheckerImpl(db),
        );

        final createRes = await keyStore.getOrCreateActiveKey();
        final readRes = await keyStore.getKeyForVersion(1);

        expect(
          createRes,
          const Left<Failure, QrMasterKeyMaterial>(
            Failure(
              type: FailureType.database,
              code: 'qr_secure_storage_read_failed',
            ),
          ),
        );
        expect(
          readRes,
          const Left<Failure, QrMasterKeyMaterial>(
            Failure(
              type: FailureType.database,
              code: 'qr_secure_storage_read_failed',
            ),
          ),
        );
        expect(fakeStore.writeCount, 0);
      },
    );

    test('malformed stored key and write failures fail closed', () async {
      final db = await AppDatabase.instance.database;
      final malformedStore = _InMemoryFakeSecureStore(<String, String>{
        'jatranova_qr_master_key_v1': base64Encode(<int>[1, 2, 3]),
      });
      final malformedKeyStore = QrMasterKeyStoreImpl(
        malformedStore,
        QrKeyDependencyCheckerImpl(db),
      );

      expect(
        await malformedKeyStore.getOrCreateActiveKey(),
        const Left<Failure, QrMasterKeyMaterial>(
          Failure(type: FailureType.unauthorized, code: 'qr_key_corrupted'),
        ),
      );
      expect(
        await malformedKeyStore.getKeyForVersion(1),
        const Left<Failure, QrMasterKeyMaterial>(
          Failure(type: FailureType.unauthorized, code: 'qr_key_corrupted'),
        ),
      );
      expect(malformedStore.writeCount, 0);

      final writeFailStore = _InMemoryFakeSecureStore()..throwOnWrite = true;
      final writeFailKeyStore = QrMasterKeyStoreImpl(
        writeFailStore,
        QrKeyDependencyCheckerImpl(db),
      );
      expect(
        await writeFailKeyStore.getOrCreateActiveKey(),
        const Left<Failure, QrMasterKeyMaterial>(
          Failure(
            type: FailureType.database,
            code: 'qr_secure_storage_write_failed',
          ),
        ),
      );
    });
  });

  group('QrTokenServiceImpl End-to-End & Fail-Closed', () {
    test(
      'generateAndEncrypt performs zero DB writes and returns valid GeneratedQrTokenEntity',
      () async {
        final db = await AppDatabase.instance.database;
        final fakeStore = _InMemoryFakeSecureStore();
        final service = QrTokenServiceImpl(
          QrTokenGeneratorImpl(),
          QrMasterKeyStoreImpl(fakeStore, QrKeyDependencyCheckerImpl(db)),
          AesGcmQrTokenCipherImpl(),
        );

        final res = await service.generateAndEncrypt(ticketId: sampleTicketId);
        final entity = res.getOrElse(() => fail('Expected generation success'));

        expect(entity.rawToken.length, 43);
        expect(entity.tokenHash.length, 64);
        expect(entity.keyVersion, 1);
        expect(entity.encryptedToken, isNot(contains(entity.rawToken)));
        expect(entity.toString(), isNot(contains(entity.rawToken)));
        expect(entity.toString(), isNot(contains(entity.encryptedToken)));

        final ticketCount = Sqflite.firstIntValue(
          await db.rawQuery('SELECT COUNT(*) FROM ${DbTables.tickets}'),
        );
        final qrCount = Sqflite.firstIntValue(
          await db.rawQuery('SELECT COUNT(*) FROM ${DbTables.ticketQrTokens}'),
        );
        expect(ticketCount, 0);
        expect(qrCount, 0);
      },
    );

    test(
      'persisted SQLite ticket_qr_tokens recovery after simulated restart matches original rawToken and leaves no secrets in DB or SharedPreferences',
      () async {
        final db = await AppDatabase.instance.database;
        final backingMap = <String, String>{};
        FlutterSecureStorage.setMockInitialValues(backingMap);

        final service1 = QrTokenServiceImpl(
          QrTokenGeneratorImpl(),
          QrMasterKeyStoreImpl(
            FlutterSecureKeyValueStoreImpl(
              const FlutterSecureStorage(
                aOptions: AndroidOptions(
                  resetOnError: false,
                  migrateWithBackup: false,
                ),
              ),
            ),
            QrKeyDependencyCheckerImpl(db),
          ),
          AesGcmQrTokenCipherImpl(),
        );

        const ticketId = 'tkt-persist-01';
        final generated = (await service1.generateAndEncrypt(
          ticketId: ticketId,
        )).getOrElse(() => fail('Expected success'));

        // Caller (future ticket issuance transaction) persists only hash + ciphertext + key_version.
        await insertTicketAndQrRow(
          db,
          suffix: 'persist-01',
          tokenHash: generated.tokenHash,
          encryptedToken: generated.encryptedToken,
          keyVersion: generated.keyVersion,
        );

        // Simulated restart with fresh service & FlutterSecureStorage instance.
        FlutterSecureStorage.setMockInitialValues(
          Map<String, String>.from(backingMap),
        );
        final service2 = QrTokenServiceImpl(
          QrTokenGeneratorImpl(),
          QrMasterKeyStoreImpl(
            FlutterSecureKeyValueStoreImpl(
              const FlutterSecureStorage(
                aOptions: AndroidOptions(
                  resetOnError: false,
                  migrateWithBackup: false,
                ),
              ),
            ),
            QrKeyDependencyCheckerImpl(db),
          ),
          AesGcmQrTokenCipherImpl(),
        );

        final rows = await db.query(
          DbTables.ticketQrTokens,
          where: '${TicketQrTokensCols.ticketId} = ?',
          whereArgs: <Object?>[ticketId],
        );
        expect(rows.length, 1);
        final row = rows.single;

        final recovered = (await service2.recoverAndVerify(
          ticketId: ticketId,
          encryptedToken: row[TicketQrTokensCols.encryptedToken]! as String,
          keyVersion: row[TicketQrTokensCols.keyVersion]! as int,
          expectedTokenHash: row[TicketQrTokensCols.tokenHash]! as String,
        )).getOrElse(() => fail('Expected recovery success'));

        expect(recovered, generated.rawToken);
        expect(
          sha256.convert(utf8.encode(recovered)).toString(),
          row[TicketQrTokensCols.tokenHash],
        );

        // Verify encryption key & plaintext rawToken never appear in SQLite or SharedPreferences.
        final storedMasterKeyBase64 = backingMap['jatranova_qr_master_key_v1']!;
        final prefs = await SharedPreferences.getInstance();
        expect(prefs.getKeys(), isEmpty);
        expect(row.values.join('|'), isNot(contains(generated.rawToken)));
        expect(row.values.join('|'), isNot(contains(storedMasterKeyBase64)));
      },
    );

    test(
      'recoverAndVerify rejects hash mismatch, malformed Base64, missing key, invalid ticketId, and failed auth without returning plaintext',
      () async {
        final db = await AppDatabase.instance.database;
        final fakeStore = _InMemoryFakeSecureStore();
        final service = QrTokenServiceImpl(
          QrTokenGeneratorImpl(),
          QrMasterKeyStoreImpl(fakeStore, QrKeyDependencyCheckerImpl(db)),
          AesGcmQrTokenCipherImpl(),
        );

        final generated = (await service.generateAndEncrypt(
          ticketId: sampleTicketId,
        )).getOrElse(() => fail('Expected success'));

        // Empty / invalid ticketId
        expect(
          await service.generateAndEncrypt(ticketId: '   '),
          const Left<Failure, GeneratedQrTokenEntity>(
            Failure(type: FailureType.validation, code: 'invalid_ticket_id'),
          ),
        );
        expect(
          await service.recoverAndVerify(
            ticketId: '',
            encryptedToken: generated.encryptedToken,
            keyVersion: 1,
            expectedTokenHash: generated.tokenHash,
          ),
          const Left<Failure, String>(
            Failure(type: FailureType.validation, code: 'invalid_ticket_id'),
          ),
        );

        // Hash mismatch (valid ciphertext & MAC, wrong expectedTokenHash)
        final wrongHash =
            '${generated.tokenHash.substring(0, 63)}'
            '${generated.tokenHash.endsWith('0') ? '1' : '0'}';
        final mismatchRes = await service.recoverAndVerify(
          ticketId: sampleTicketId,
          encryptedToken: generated.encryptedToken,
          keyVersion: 1,
          expectedTokenHash: wrongHash,
        );
        expect(
          mismatchRes,
          const Left<Failure, String>(
            Failure(
              type: FailureType.validation,
              code: 'qr_token_hash_mismatch',
            ),
          ),
        );
        expect(mismatchRes.isLeft(), isTrue);

        // Malformed Base64
        final badB64Res = await service.recoverAndVerify(
          ticketId: sampleTicketId,
          encryptedToken: 'not-valid-base64!!!',
          keyVersion: 1,
          expectedTokenHash: generated.tokenHash,
        );
        expect(
          badB64Res,
          const Left<Failure, String>(
            Failure(type: FailureType.validation, code: 'qr_token_corrupted'),
          ),
        );

        // Failed MAC / different ticketId AAD returns Left & zero token data
        final authFailRes = await service.recoverAndVerify(
          ticketId: 'tkt-wrong-ticket',
          encryptedToken: generated.encryptedToken,
          keyVersion: 1,
          expectedTokenHash: generated.tokenHash,
        );
        expect(
          authFailRes,
          const Left<Failure, String>(
            Failure(
              type: FailureType.unauthorized,
              code: 'qr_token_auth_failed',
            ),
          ),
        );

        // Missing key fails closed
        fakeStore.storage.clear();
        final missingKeyRes = await service.recoverAndVerify(
          ticketId: sampleTicketId,
          encryptedToken: generated.encryptedToken,
          keyVersion: 1,
          expectedTokenHash: generated.tokenHash,
        );
        expect(
          missingKeyRes,
          const Left<Failure, String>(
            Failure(type: FailureType.unauthorized, code: 'qr_key_unavailable'),
          ),
        );
      },
    );
  });
}
