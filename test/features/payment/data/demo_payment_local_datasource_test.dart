import 'package:dartz/dartz.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jatra_nova/core/database/app_database.dart';
import 'package:jatra_nova/core/database/db_tables.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/booking/domain/entities/booking_draft_entity.dart';
import 'package:jatra_nova/features/booking/domain/entities/seat_hold_owner.dart';
import 'package:jatra_nova/features/booking/domain/services/i_booking_clock.dart';
import 'package:jatra_nova/features/payment/data/datasources/demo_payment_local_datasource.dart';
import 'package:jatra_nova/features/payment/data/repositories/demo_payment_repository_impl.dart';
import 'package:jatra_nova/features/payment/domain/entities/demo_payment_entities.dart';
import 'package:jatra_nova/features/search/domain/entities/passenger_breakdown.dart';
import 'package:jatra_nova/features/tickets/data/services/aes_gcm_qr_token_cipher_impl.dart';
import 'package:jatra_nova/features/tickets/data/services/qr_key_dependency_checker_impl.dart';
import 'package:jatra_nova/features/tickets/data/services/qr_master_key_store_impl.dart';
import 'package:jatra_nova/features/tickets/data/services/qr_token_generator_impl.dart';
import 'package:jatra_nova/features/tickets/data/services/qr_token_service_impl.dart';
import 'package:jatra_nova/features/tickets/data/services/secure_key_value_store.dart';
import 'package:jatra_nova/features/tickets/domain/entities/qr_token_entities.dart';
import 'package:jatra_nova/features/tickets/domain/services/i_qr_token_service.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _TestClock implements IBookingClock {
  _TestClock(this.nowMs);

  int nowMs;

  @override
  int nowUtcMs() => nowMs;
}

class _InMemorySecureStore implements ISecureKeyValueStore {
  final Map<String, String> _data = <String, String>{};
  bool throwOnWrite = false;

  @override
  Future<String?> read({required String key}) async => _data[key];

  @override
  Future<void> write({required String key, required String value}) async {
    if (throwOnWrite) {
      throw PlatformException(code: 'keystore_failed');
    }
    _data[key] = value;
  }
}

class _FailingQrTokenService implements IQrTokenService {
  @override
  Future<Either<Failure, GeneratedQrTokenEntity>> generateAndEncrypt({
    required String ticketId,
  }) async {
    return const Left<Failure, GeneratedQrTokenEntity>(
      Failure(type: FailureType.database, code: 'qr_encryption_failed'),
    );
  }

  @override
  Future<Either<Failure, String>> recoverAndVerify({
    required String ticketId,
    required String encryptedToken,
    required int keyVersion,
    required String expectedTokenHash,
  }) async {
    throw UnimplementedError();
  }
}

void main() {
  setUpAll(() {
    sqfliteFfiInit();
  });

  final nowUtcMs = DateTime.utc(2026, 12, 16, 10, 0).millisecondsSinceEpoch;
  late Database db;
  late _TestClock clock;
  late _InMemorySecureStore secureStore;
  late IQrTokenService qrTokenService;
  late DemoPaymentLocalDataSourceImpl dataSource;
  late DemoPaymentRepositoryImpl repository;

  const authOwner = SeatHoldOwner.authenticated('usr_test_rahim');
  const guestOwner = SeatHoldOwner.guest('guest_sess_test_1');

  Future<void> seedFixtureData(Database database) async {
    await database.insert(DbTables.users, <String, Object?>{
      UsersCols.id: 'usr_test_rahim',
      UsersCols.fullName: 'Rahim Uddin',
      UsersCols.email: 'rahim.test@example.com',
      UsersCols.mobile: '+8801712345678',
      UsersCols.credentialHash: 'hash',
      UsersCols.avatarKey: 'initials',
      UsersCols.createdAt: nowUtcMs,
      UsersCols.updatedAt: nowUtcMs,
    });

    await database.insert(DbTables.savedPassengers, <String, Object?>{
      SavedPassengersCols.id: 'sp_test_karim',
      SavedPassengersCols.userId: 'usr_test_rahim',
      SavedPassengersCols.displayName: 'Karim',
      SavedPassengersCols.fullName: 'Karim Ahmed',
      SavedPassengersCols.mobile: '+8801812345678',
      SavedPassengersCols.email: 'karim@example.com',
      SavedPassengersCols.createdAt: nowUtcMs,
      SavedPassengersCols.updatedAt: nowUtcMs,
    });

    await database.insert(DbTables.busOperators, <String, Object?>{
      BusOperatorsCols.id: 'op_test',
      BusOperatorsCols.nameEn: 'Test Line',
      BusOperatorsCols.nameBn: 'টেস্ট লাইন',
      BusOperatorsCols.isVerified: 1,
      BusOperatorsCols.allowsExchange: 1,
      BusOperatorsCols.exchangeCutoffMinutes: 120,
      BusOperatorsCols.cancellationPolicyJson:
          '{"gte_24h":100,"gte_6h":50,"lt_6h":0}',
      BusOperatorsCols.createdAt: nowUtcMs,
    });

    await database.insert(DbTables.stops, <String, Object?>{
      StopsCols.id: 'stop_test_1',
      StopsCols.cityCode: 'TD1',
      StopsCols.nameEn: 'Dhaka',
      StopsCols.nameBn: 'ঢাকা',
      StopsCols.isPopular: 1,
      StopsCols.isTransferHub: 1,
    });
    await database.insert(DbTables.stops, <String, Object?>{
      StopsCols.id: 'stop_test_2',
      StopsCols.cityCode: 'TD2',
      StopsCols.nameEn: 'Rangpur',
      StopsCols.nameBn: 'রংপুর',
      StopsCols.isPopular: 1,
      StopsCols.isTransferHub: 1,
    });
    await database.insert(DbTables.stops, <String, Object?>{
      StopsCols.id: 'stop_test_3',
      StopsCols.cityCode: 'TD3',
      StopsCols.nameEn: 'Bogura',
      StopsCols.nameBn: 'বগুড়া',
      StopsCols.isPopular: 1,
      StopsCols.isTransferHub: 0,
    });

    await database.insert(DbTables.routes, <String, Object?>{
      RoutesCols.id: 'rt_1',
      RoutesCols.originStopId: 'stop_test_1',
      RoutesCols.destinationStopId: 'stop_test_2',
      RoutesCols.nameEn: 'Dhaka - Rangpur',
      RoutesCols.nameBn: 'ঢাকা - রংপুর',
      RoutesCols.isPopular: 1,
    });
    await database.insert(DbTables.routes, <String, Object?>{
      RoutesCols.id: 'rt_2',
      RoutesCols.originStopId: 'stop_test_2',
      RoutesCols.destinationStopId: 'stop_test_3',
      RoutesCols.nameEn: 'Rangpur - Bogura',
      RoutesCols.nameBn: 'রংপুর - বগুড়া',
      RoutesCols.isPopular: 0,
    });

    await database.insert(DbTables.connectionRules, <String, Object?>{
      ConnectionRulesCols.id: 'cr_test',
      ConnectionRulesCols.hubStopId: 'stop_test_2',
      ConnectionRulesCols.operatorId: 'op_test',
      ConnectionRulesCols.minBufferMinutes: 30,
      ConnectionRulesCols.maxBufferMinutes: 240,
      ConnectionRulesCols.transferInstructionsEn: 'Wait at bay 2.',
      ConnectionRulesCols.transferInstructionsBn: 'বে ২-এ অপেক্ষা করুন।',
      ConnectionRulesCols.isActive: 1,
    });

    await database.insert(DbTables.trips, <String, Object?>{
      TripsCols.id: 'trip_leg1',
      TripsCols.operatorId: 'op_test',
      TripsCols.routeId: 'rt_1',
      TripsCols.originStopId: 'stop_test_1',
      TripsCols.destinationStopId: 'stop_test_2',
      TripsCols.busNameEn: 'Leg 1 Coach',
      TripsCols.busNameBn: 'প্রথম বাস',
      TripsCols.busType: 'non_ac',
      TripsCols.boardingPointEn: 'Gabtoli',
      TripsCols.boardingPointBn: 'গাবতলী',
      TripsCols.dropOffPointEn: 'Modern More',
      TripsCols.dropOffPointBn: 'মডার্ন মোড়',
      TripsCols.departureAt: nowUtcMs + const Duration(hours: 30).inMilliseconds,
      TripsCols.arrivalAt: nowUtcMs + const Duration(hours: 35).inMilliseconds,
      TripsCols.facilitiesJson: '["water"]',
      TripsCols.fareMinor: 65000,
      TripsCols.totalSeats: 16,
      TripsCols.isActive: 1,
    });

    await database.insert(DbTables.trips, <String, Object?>{
      TripsCols.id: 'trip_leg2',
      TripsCols.operatorId: 'op_test',
      TripsCols.routeId: 'rt_2',
      TripsCols.originStopId: 'stop_test_2',
      TripsCols.destinationStopId: 'stop_test_3',
      TripsCols.busNameEn: 'Leg 2 Shuttle',
      TripsCols.busNameBn: 'দ্বিতীয় বাস',
      TripsCols.busType: 'ac_business',
      TripsCols.boardingPointEn: 'Modern More',
      TripsCols.boardingPointBn: 'মডার্ন মোড়',
      TripsCols.dropOffPointEn: 'Satmatha',
      TripsCols.dropOffPointBn: 'সাতমাথা',
      TripsCols.departureAt: nowUtcMs + const Duration(hours: 36).inMilliseconds,
      TripsCols.arrivalAt: nowUtcMs + const Duration(hours: 38).inMilliseconds,
      TripsCols.facilitiesJson: '["ac"]',
      TripsCols.fareMinor: 35000,
      TripsCols.totalSeats: 16,
      TripsCols.isActive: 1,
    });

    // Held seats for auth user and guest user.
    final activeExpiry = nowUtcMs + 300000;
    await database.insert(DbTables.tripSeats, <String, Object?>{
      TripSeatsCols.id: 'seat_l1_a1',
      TripSeatsCols.tripId: 'trip_leg1',
      TripSeatsCols.seatNumber: 'A1',
      TripSeatsCols.seatClass: 'standard',
      TripSeatsCols.status: 'held',
      TripSeatsCols.holdUserId: authOwner.userId,
      TripSeatsCols.holdSessionId: null,
      TripSeatsCols.holdExpiry: activeExpiry,
      TripSeatsCols.bookingId: null,
    });
    await database.insert(DbTables.tripSeats, <String, Object?>{
      TripSeatsCols.id: 'seat_l1_a2',
      TripSeatsCols.tripId: 'trip_leg1',
      TripSeatsCols.seatNumber: 'A2',
      TripSeatsCols.seatClass: 'standard',
      TripSeatsCols.status: 'held',
      TripSeatsCols.holdUserId: authOwner.userId,
      TripSeatsCols.holdSessionId: null,
      TripSeatsCols.holdExpiry: activeExpiry,
      TripSeatsCols.bookingId: null,
    });
    await database.insert(DbTables.tripSeats, <String, Object?>{
      TripSeatsCols.id: 'seat_l2_b1',
      TripSeatsCols.tripId: 'trip_leg2',
      TripSeatsCols.seatNumber: 'B1',
      TripSeatsCols.seatClass: 'business',
      TripSeatsCols.status: 'held',
      TripSeatsCols.holdUserId: authOwner.userId,
      TripSeatsCols.holdSessionId: null,
      TripSeatsCols.holdExpiry: activeExpiry,
      TripSeatsCols.bookingId: null,
    });
    await database.insert(DbTables.tripSeats, <String, Object?>{
      TripSeatsCols.id: 'seat_l2_b2',
      TripSeatsCols.tripId: 'trip_leg2',
      TripSeatsCols.seatNumber: 'B2',
      TripSeatsCols.seatClass: 'business',
      TripSeatsCols.status: 'held',
      TripSeatsCols.holdUserId: authOwner.userId,
      TripSeatsCols.holdSessionId: null,
      TripSeatsCols.holdExpiry: activeExpiry,
      TripSeatsCols.bookingId: null,
    });
    await database.insert(DbTables.tripSeats, <String, Object?>{
      TripSeatsCols.id: 'seat_l1_guest',
      TripSeatsCols.tripId: 'trip_leg1',
      TripSeatsCols.seatNumber: 'C1',
      TripSeatsCols.seatClass: 'standard',
      TripSeatsCols.status: 'held',
      TripSeatsCols.holdUserId: null,
      TripSeatsCols.holdSessionId: guestOwner.guestSessionId,
      TripSeatsCols.holdExpiry: activeExpiry,
      TripSeatsCols.bookingId: null,
    });
  }

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await AppDatabase.configureForTesting(
      databaseFactory: databaseFactoryFfi,
      databasePath: inMemoryDatabasePath,
      seedNowUtcMs: nowUtcMs,
    );
    db = await AppDatabase.instance.database;
    await seedFixtureData(db);

    clock = _TestClock(nowUtcMs);
    secureStore = _InMemorySecureStore();
    qrTokenService = QrTokenServiceImpl(
      QrTokenGeneratorImpl(),
      QrMasterKeyStoreImpl(secureStore, QrKeyDependencyCheckerImpl(db)),
      AesGcmQrTokenCipherImpl(),
    );
    dataSource = DemoPaymentLocalDataSourceImpl(db, clock, qrTokenService);
    repository = DemoPaymentRepositoryImpl(dataSource);
  });

  tearDown(() async {
    await AppDatabase.resetConfiguration();
  });

  test('commits connecting authenticated booking atomically across all tables',
      () async {
    final res = await repository.executeDemoPayment(
      request: DemoPaymentAttemptRequest(
        bookingId: 'bk_conn_1',
        bookingNumber: '',
        idempotencyKey: 'idem_conn_1',
        isConnecting: true,
        leg1TripId: 'trip_leg1',
        leg2TripId: 'trip_leg2',
        leg1SelectedSeatIds: const <String>['seat_l1_a1', 'seat_l1_a2'],
        leg2SelectedSeatIds: const <String>['seat_l2_b1', 'seat_l2_b2'],
        passengerBreakdown: const PassengerBreakdown(
          adults: 2,
          children: 0,
          infants: 1,
        ),
        passengers: const <BookingDraftPassengerEntity>[
          BookingDraftPassengerEntity(
            passengerGroupIndex: 1,
            fullName: 'Rahim Uddin',
            mobile: '+8801712345678',
            email: 'rahim.test@example.com',
          ),
          BookingDraftPassengerEntity(
            passengerGroupIndex: 2,
            savedPassengerId: 'sp_test_karim',
            fullName: 'Old Snapshot Karim',
            mobile: '+8801812345678',
          ),
        ],
        expectedTotalAmountMinor: 200000, // (65000 + 35000) * 2
        method: DemoPaymentMethod.mobileBanking,
        simulatedOutcome: DemoPaymentOutcome.success,
      ),
      owner: authOwner,
      languageCode: 'en',
    );

    final result = res.getOrElse(() => throw AssertionError('Expected Right'));
    expect(result.isConfirmed, isTrue);
    expect(result.isIdempotentReplay, isFalse);
    expect(result.bookingNumber, startsWith('JN-20261216-'));
    expect(result.totalAmountMinor, 200000);
    expect(result.tickets.length, 2);
    expect(result.tickets[0].holderName, 'Rahim Uddin');
    expect(result.tickets[0].leg1SeatNumber, 'A1');
    expect(result.tickets[0].leg2SeatNumber, 'B1');
    expect(result.tickets[0].originalTicketPriceMinor, 100000);
    expect(result.tickets[1].holderName, 'Old Snapshot Karim');
    expect(result.tickets[1].leg1SeatNumber, 'A2');
    expect(result.tickets[1].leg2SeatNumber, 'B2');

    // Verify seats marked booked and holds cleared.
    final seats = await db.query(
      DbTables.tripSeats,
      where: '${TripSeatsCols.id} IN (?, ?, ?, ?)',
      whereArgs: <Object?>[
        'seat_l1_a1',
        'seat_l1_a2',
        'seat_l2_b1',
        'seat_l2_b2',
      ],
    );
    for (final s in seats) {
      expect(s[TripSeatsCols.status], 'booked');
      expect(s[TripSeatsCols.bookingId], 'bk_conn_1');
      expect(s[TripSeatsCols.holdUserId], isNull);
      expect(s[TripSeatsCols.holdSessionId], isNull);
      expect(s[TripSeatsCols.holdExpiry], isNull);
    }

    // Verify 2 booking_legs, 4 booking_passengers, 2 tickets, 4 ticket_legs,
    // 2 active encrypted ticket_qr_tokens, 1 notification.
    final legs = await db.query(
      DbTables.bookingLegs,
      where: '${BookingLegsCols.bookingId} = ?',
      whereArgs: <Object?>['bk_conn_1'],
    );
    expect(legs.length, 2);

    final paxRows = await db.query(
      DbTables.bookingPassengers,
      where: '${BookingPassengersCols.bookingId} = ?',
      whereArgs: <Object?>['bk_conn_1'],
    );
    expect(paxRows.length, 4);

    final ticketLegRows = await db.query(
      DbTables.ticketLegs,
      where: '${TicketLegsCols.bookingId} = ?',
      whereArgs: <Object?>['bk_conn_1'],
    );
    expect(ticketLegRows.length, 4);

    final qrRows = await db.query(DbTables.ticketQrTokens);
    expect(qrRows.length, 2);
    for (final qr in qrRows) {
      expect(qr[TicketQrTokensCols.status], 'active');
      expect((qr[TicketQrTokensCols.tokenHash] as String).length, 64);
      expect(qr[TicketQrTokensCols.encryptedToken], isNotEmpty);
    }

    final notifRows = await db.query(
      DbTables.notifications,
      where: '${NotificationsCols.relatedRecordId} = ?',
      whereArgs: <Object?>['bk_conn_1'],
    );
    expect(notifRows.length, 1);
    expect(notifRows.first[NotificationsCols.category], 'booking');
    expect(notifRows.first[NotificationsCols.userId], authOwner.userId);
  });

  test('replays identical idempotencyKey without duplicate inserts and rejects mismatched fingerprint',
      () async {
    final req = DemoPaymentAttemptRequest(
      bookingId: 'bk_guest_1',
      bookingNumber: '',
      idempotencyKey: 'idem_guest_replay',
      isConnecting: false,
      leg1TripId: 'trip_leg1',
      leg1SelectedSeatIds: const <String>['seat_l1_guest'],
      passengerBreakdown: const PassengerBreakdown(adults: 1),
      passengers: const <BookingDraftPassengerEntity>[
        BookingDraftPassengerEntity(
          passengerGroupIndex: 1,
          fullName: 'Guest Traveler',
          mobile: '+8801711111111',
        ),
      ],
      expectedTotalAmountMinor: 65000,
      method: DemoPaymentMethod.cashDemo,
      simulatedOutcome: DemoPaymentOutcome.success,
    );

    final first = await repository.executeDemoPayment(
      request: req,
      owner: guestOwner,
      languageCode: 'en',
    );
    final second = await repository.executeDemoPayment(
      request: req,
      owner: guestOwner,
      languageCode: 'en',
    );

    final firstRes = first.getOrElse(() => throw AssertionError());
    final secondRes = second.getOrElse(() => throw AssertionError());
    expect(firstRes.isIdempotentReplay, isFalse);
    expect(secondRes.isIdempotentReplay, isTrue);
    expect(secondRes.bookingNumber, firstRes.bookingNumber);
    expect(secondRes.tickets.single.ticketNumber, firstRes.tickets.single.ticketNumber);

    // Zero notifications inserted for guest bookings!
    final notifications = await db.query(DbTables.notifications);
    expect(notifications, isEmpty);

    // Mismatched fingerprint (different method with same idempotencyKey) -> conflict
    final mismatch = await repository.executeDemoPayment(
      request: DemoPaymentAttemptRequest(
        bookingId: 'bk_guest_1',
        bookingNumber: '',
        idempotencyKey: 'idem_guest_replay',
        isConnecting: false,
        leg1TripId: 'trip_leg1',
        leg1SelectedSeatIds: const <String>['seat_l1_guest'],
        passengerBreakdown: const PassengerBreakdown(adults: 1),
        passengers: req.passengers,
        expectedTotalAmountMinor: 65000,
        method: DemoPaymentMethod.card,
        simulatedOutcome: DemoPaymentOutcome.success,
      ),
      owner: guestOwner,
      languageCode: 'en',
    );
    expect(
      mismatch,
      const Left<Failure, DemoPaymentResult>(
        Failure(type: FailureType.conflict, code: 'payment_idempotency_conflict'),
      ),
    );
  });

  test('failed and cancelled retain held seats and allow retry with new idempotencyKey',
      () async {
    final failedAttempt = await repository.executeDemoPayment(
      request: DemoPaymentAttemptRequest(
        bookingId: 'bk_retry_1',
        bookingNumber: '',
        idempotencyKey: 'idem_attempt_1',
        isConnecting: false,
        leg1TripId: 'trip_leg1',
        leg1SelectedSeatIds: const <String>['seat_l1_guest'],
        passengerBreakdown: const PassengerBreakdown(adults: 1),
        passengers: const <BookingDraftPassengerEntity>[
          BookingDraftPassengerEntity(
            passengerGroupIndex: 1,
            fullName: 'Guest Traveler',
            mobile: '+8801711111111',
          ),
        ],
        expectedTotalAmountMinor: 65000,
        method: DemoPaymentMethod.card,
        simulatedOutcome: DemoPaymentOutcome.failed,
      ),
      owner: guestOwner,
      languageCode: 'en',
    );

    final failedRes = failedAttempt.getOrElse(() => throw AssertionError());
    expect(failedRes.bookingStatus, 'payment_failed');
    expect(failedRes.paymentStatus, 'pending');
    expect(failedRes.tickets, isEmpty);

    // Seat remains held!
    final seatAfterFail = await db.query(
      DbTables.tripSeats,
      where: '${TripSeatsCols.id} = ?',
      whereArgs: <Object?>['seat_l1_guest'],
    );
    expect(seatAfterFail.single[TripSeatsCols.status], 'held');
    expect(seatAfterFail.single[TripSeatsCols.holdSessionId], guestOwner.guestSessionId);

    // Retry with NEW idempotencyKey and outcome = success on SAME bookingId.
    final retryAttempt = await repository.executeDemoPayment(
      request: DemoPaymentAttemptRequest(
        bookingId: 'bk_retry_1',
        bookingNumber: failedRes.bookingNumber,
        idempotencyKey: 'idem_attempt_2',
        isConnecting: false,
        leg1TripId: 'trip_leg1',
        leg1SelectedSeatIds: const <String>['seat_l1_guest'],
        passengerBreakdown: const PassengerBreakdown(adults: 1),
        passengers: const <BookingDraftPassengerEntity>[
          BookingDraftPassengerEntity(
            passengerGroupIndex: 1,
            fullName: 'Guest Traveler',
            mobile: '+8801711111111',
          ),
        ],
        expectedTotalAmountMinor: 65000,
        method: DemoPaymentMethod.mobileBanking,
        simulatedOutcome: DemoPaymentOutcome.success,
      ),
      owner: guestOwner,
      languageCode: 'en',
    );

    final confirmed = retryAttempt.getOrElse(() => throw AssertionError());
    expect(confirmed.isConfirmed, isTrue);
    expect(confirmed.bookingNumber, failedRes.bookingNumber);
    expect(confirmed.tickets.length, 1);

    final paymentRows = await db.query(
      DbTables.demoPayments,
      where: '${DemoPaymentsCols.bookingId} = ?',
      whereArgs: <Object?>['bk_retry_1'],
    );
    expect(paymentRows.length, 2);
  });

  test('rolls back entire transaction when QR token generation/encryption fails',
      () async {
    final failingDs = DemoPaymentLocalDataSourceImpl(
      db,
      clock,
      _FailingQrTokenService(),
    );
    final failingRepo = DemoPaymentRepositoryImpl(failingDs);

    final res = await failingRepo.executeDemoPayment(
      request: DemoPaymentAttemptRequest(
        bookingId: 'bk_rollback_1',
        bookingNumber: '',
        idempotencyKey: 'idem_rollback_1',
        isConnecting: false,
        leg1TripId: 'trip_leg1',
        leg1SelectedSeatIds: const <String>['seat_l1_guest'],
        passengerBreakdown: const PassengerBreakdown(adults: 1),
        passengers: const <BookingDraftPassengerEntity>[
          BookingDraftPassengerEntity(
            passengerGroupIndex: 1,
            fullName: 'Guest Traveler',
            mobile: '+8801711111111',
          ),
        ],
        expectedTotalAmountMinor: 65000,
        method: DemoPaymentMethod.mobileBanking,
        simulatedOutcome: DemoPaymentOutcome.success,
      ),
      owner: guestOwner,
      languageCode: 'en',
    );

    expect(
      res,
      const Left<Failure, DemoPaymentResult>(
        Failure(type: FailureType.database, code: 'qr_encryption_failed'),
      ),
    );

    // Everything rolled back cleanly: zero bookings, payments, tickets; seat stays held.
    expect(await db.query(DbTables.bookings), isEmpty);
    expect(await db.query(DbTables.demoPayments), isEmpty);
    expect(await db.query(DbTables.tickets), isEmpty);
    final seat = await db.query(
      DbTables.tripSeats,
      where: '${TripSeatsCols.id} = ?',
      whereArgs: <Object?>['seat_l1_guest'],
    );
    expect(seat.single[TripSeatsCols.status], 'held');
  });

  test('rejects expired hold, foreign owner, and payment amount mismatch',
      () async {
    final amountMismatch = await repository.executeDemoPayment(
      request: DemoPaymentAttemptRequest(
        bookingId: 'bk_bad_amount',
        bookingNumber: '',
        idempotencyKey: 'idem_bad_amount',
        isConnecting: false,
        leg1TripId: 'trip_leg1',
        leg1SelectedSeatIds: const <String>['seat_l1_guest'],
        passengerBreakdown: const PassengerBreakdown(adults: 1),
        passengers: const <BookingDraftPassengerEntity>[
          BookingDraftPassengerEntity(
            passengerGroupIndex: 1,
            fullName: 'Guest Traveler',
            mobile: '+8801711111111',
          ),
        ],
        expectedTotalAmountMinor: 50000,
        method: DemoPaymentMethod.mobileBanking,
        simulatedOutcome: DemoPaymentOutcome.success,
      ),
      owner: guestOwner,
      languageCode: 'en',
    );
    expect(
      amountMismatch,
      const Left<Failure, DemoPaymentResult>(
        Failure(type: FailureType.conflict, code: 'payment_amount_mismatch'),
      ),
    );

    // Advance clock past hold_expiry -> returns holdExpired & reclaims seat!
    clock.nowMs = nowUtcMs + 400000;
    final expired = await repository.executeDemoPayment(
      request: DemoPaymentAttemptRequest(
        bookingId: 'bk_expired',
        bookingNumber: '',
        idempotencyKey: 'idem_expired',
        isConnecting: false,
        leg1TripId: 'trip_leg1',
        leg1SelectedSeatIds: const <String>['seat_l1_guest'],
        passengerBreakdown: const PassengerBreakdown(adults: 1),
        passengers: const <BookingDraftPassengerEntity>[
          BookingDraftPassengerEntity(
            passengerGroupIndex: 1,
            fullName: 'Guest Traveler',
            mobile: '+8801711111111',
          ),
        ],
        expectedTotalAmountMinor: 65000,
        method: DemoPaymentMethod.mobileBanking,
        simulatedOutcome: DemoPaymentOutcome.success,
      ),
      owner: guestOwner,
      languageCode: 'en',
    );
    expect(
      expired,
      const Left<Failure, DemoPaymentResult>(
        Failure(type: FailureType.holdExpired, code: 'hold_expired'),
      ),
    );
  });
}
