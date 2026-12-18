import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jatra_nova/core/database/app_database.dart';
import 'package:jatra_nova/core/database/db_tables.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/core/utils/preferences_service.dart';
import 'package:jatra_nova/core/utils/session_bloc.dart';
import 'package:jatra_nova/core/utils/session_event.dart';
import 'package:jatra_nova/features/authentication/domain/entities/user_entity.dart';
import 'package:jatra_nova/features/authentication/domain/usecases/i_get_user_by_id_usecase.dart';
import 'package:jatra_nova/features/booking/domain/services/i_booking_clock.dart';
import 'package:jatra_nova/features/journey_tracking/data/datasources/journey_tracking_local_datasource.dart';
import 'package:jatra_nova/features/journey_tracking/data/repositories/journey_tracking_repository_impl.dart';
import 'package:jatra_nova/features/journey_tracking/domain/entities/tracking_stage.dart';
import 'package:jatra_nova/features/journey_tracking/domain/usecases/advance_demo_tracking_stage_usecase_impl.dart';
import 'package:jatra_nova/features/journey_tracking/domain/usecases/check_tracking_eligibility_usecase_impl.dart';
import 'package:jatra_nova/features/journey_tracking/domain/usecases/load_journey_tracking_usecase_impl.dart';
import 'package:jatra_nova/features/journey_tracking/domain/usecases/reset_demo_tracking_usecase_impl.dart';
import 'package:jatra_nova/features/journey_tracking/domain/usecases/simulate_tracking_delay_usecase_impl.dart';
import 'package:jatra_nova/features/tickets/data/datasources/tickets_local_datasource.dart';
import 'package:jatra_nova/features/tickets/data/repositories/tickets_repository_impl.dart';
import 'package:jatra_nova/features/tickets/data/services/aes_gcm_qr_token_cipher_impl.dart';
import 'package:jatra_nova/features/tickets/data/services/qr_master_key_store_impl.dart';
import 'package:jatra_nova/features/tickets/data/services/qr_token_generator_impl.dart';
import 'package:jatra_nova/features/tickets/data/services/qr_token_service_impl.dart';
import 'package:jatra_nova/features/tickets/data/services/secure_key_value_store.dart';
import 'package:jatra_nova/features/tickets/domain/services/i_qr_key_dependency_checker.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _FakeBookingClock implements IBookingClock {
  _FakeBookingClock(this._nowUtcMs);

  final int _nowUtcMs;

  @override
  int nowUtcMs() => _nowUtcMs;
}

class _InMemorySecureStore implements ISecureKeyValueStore {
  final Map<String, String> _values = <String, String>{};

  @override
  Future<String?> read({required String key}) async => _values[key];

  @override
  Future<void> write({required String key, required String value}) async {
    _values[key] = value;
  }
}

class _FakeQrKeyDependencyChecker implements IQrKeyDependencyChecker {
  @override
  Future<Either<Failure, bool>> hasDependentEncryptedTokens(
    int keyVersion,
  ) async => const Right<Failure, bool>(false);
}

class _MockGetUserByIdUsecase extends Mock implements IGetUserByIdUsecase {}

void main() {
  late Database db;
  late JourneyTrackingRepositoryImpl repository;
  late TicketsRepositoryImpl ticketsRepository;
  late SessionBloc sessionBloc;
  late _FakeBookingClock clock;
  late CheckTrackingEligibilityUsecaseImpl checkEligibility;
  late LoadJourneyTrackingUsecaseImpl loadTracking;
  late AdvanceDemoTrackingStageUsecaseImpl advanceStage;
  late SimulateTrackingDelayUsecaseImpl simulateDelay;
  late ResetDemoTrackingUsecaseImpl resetTracking;

  final baseNowUtcMs = DateTime.utc(2026, 12, 16, 8, 0).millisecondsSinceEpoch;

  setUpAll(() {
    sqfliteFfiInit();
  });

  setUp(() async {
    await AppDatabase.configureForTesting(
      databaseFactory: databaseFactoryFfi,
      databasePath: inMemoryDatabasePath,
      seedOnCreate: true,
      seedNowUtcMs: baseNowUtcMs,
    );
    db = await AppDatabase.instance.database;

    final dataSource = JourneyTrackingLocalDataSourceImpl(db);
    repository = JourneyTrackingRepositoryImpl(dataSource);
    clock = _FakeBookingClock(baseNowUtcMs);
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final prefs = await SharedPreferences.getInstance();
    final prefsService = PreferencesServiceImpl(prefs);
    final mockGetUser = _MockGetUserByIdUsecase();
    when(() => mockGetUser(any())).thenAnswer(
      (_) async => const Left<Failure, UserEntity>(
        Failure(type: FailureType.notFound),
      ),
    );
    sessionBloc = SessionBloc(prefsService, mockGetUser);

    final qrService = QrTokenServiceImpl(
      QrTokenGeneratorImpl(),
      QrMasterKeyStoreImpl(
        _InMemorySecureStore(),
        _FakeQrKeyDependencyChecker(),
      ),
      AesGcmQrTokenCipherImpl(),
    );
    ticketsRepository = TicketsRepositoryImpl(
      TicketsLocalDataSourceImpl(db),
      qrService,
    );

    checkEligibility = CheckTrackingEligibilityUsecaseImpl(
      repository,
      sessionBloc,
    );
    loadTracking = LoadJourneyTrackingUsecaseImpl(
      repository,
      sessionBloc,
      clock,
    );
    advanceStage = AdvanceDemoTrackingStageUsecaseImpl(
      repository,
      sessionBloc,
      clock,
    );
    simulateDelay = SimulateTrackingDelayUsecaseImpl(
      repository,
      sessionBloc,
      clock,
    );
    resetTracking = ResetDemoTrackingUsecaseImpl(
      repository,
      sessionBloc,
      clock,
    );
  });

  tearDown(() async {
    await sessionBloc.close();
    await AppDatabase.resetConfiguration();
  });

  Future<void> seedTransitBookingWithTwoPassengers({
    required String bookingId,
    required String bookingNumber,
    required String? ownerUserId,
    required String ticket1Number,
    required String ticket2Number,
    String passenger1Mobile = '01711000001',
    String passenger2Mobile = '01822000099',
  }) async {
    final now = baseNowUtcMs;
    await db.transaction((Transaction txn) async {
      await txn.insert(DbTables.bookings, <String, Object?>{
        BookingsCols.id: bookingId,
        BookingsCols.bookingNumber: bookingNumber,
        BookingsCols.userId: ownerUserId,
        BookingsCols.bookingType: 'connecting',
        BookingsCols.bookingStatus: 'confirmed',
        BookingsCols.paymentStatus: 'paid',
        BookingsCols.totalAmountMinor: 270000,
        BookingsCols.createdAt: now,
        BookingsCols.updatedAt: now,
      });

      final leg1Id = '${bookingId}_leg1';
      final leg2Id = '${bookingId}_leg2';
      await txn.insert(DbTables.bookingLegs, <String, Object?>{
        BookingLegsCols.id: leg1Id,
        BookingLegsCols.bookingId: bookingId,
        BookingLegsCols.tripId: 'trip_dac_rnp_d0',
        BookingLegsCols.legOrder: 1,
        BookingLegsCols.transferPointEn: 'Rangpur',
        BookingLegsCols.transferPointBn: 'রংপুর',
        BookingLegsCols.bufferMinutes: 60,
        BookingLegsCols.demoTrackingStage: 'scheduled',
        BookingLegsCols.demoDelayMinutes: 0,
      });
      await txn.insert(DbTables.bookingLegs, <String, Object?>{
        BookingLegsCols.id: leg2Id,
        BookingLegsCols.bookingId: bookingId,
        BookingLegsCols.tripId: 'trip_rnp_bgr_d0',
        BookingLegsCols.legOrder: 2,
        BookingLegsCols.transferPointEn: 'Rangpur',
        BookingLegsCols.transferPointBn: 'রংপুর',
        BookingLegsCols.bufferMinutes: 60,
        BookingLegsCols.demoTrackingStage: 'scheduled',
        BookingLegsCols.demoDelayMinutes: 0,
      });

      for (var p = 1; p <= 2; p++) {
        final seat1 = p == 1 ? 'B1' : 'C1';
        final seat2 = p == 1 ? 'B1' : 'C1';
        final bp1Id = '${bookingId}_bp1_$p';
        final bp2Id = '${bookingId}_bp2_$p';

        await txn.update(
          DbTables.tripSeats,
          <String, Object?>{
            TripSeatsCols.status: 'booked',
            TripSeatsCols.bookingId: bookingId,
          },
          where: '${TripSeatsCols.id} = ?',
          whereArgs: <Object?>['trip_dac_rnp_d0_seat_$seat1'],
        );
        await txn.update(
          DbTables.tripSeats,
          <String, Object?>{
            TripSeatsCols.status: 'booked',
            TripSeatsCols.bookingId: bookingId,
          },
          where: '${TripSeatsCols.id} = ?',
          whereArgs: <Object?>['trip_rnp_bgr_d0_seat_$seat2'],
        );

        await txn.insert(DbTables.bookingPassengers, <String, Object?>{
          BookingPassengersCols.id: bp1Id,
          BookingPassengersCols.bookingId: bookingId,
          BookingPassengersCols.bookingLegId: leg1Id,
          BookingPassengersCols.tripId: 'trip_dac_rnp_d0',
          BookingPassengersCols.passengerGroupIndex: p,
          BookingPassengersCols.passengerName: p == 1 ? 'Rahim Ahmed' : 'Karim',
          BookingPassengersCols.passengerMobile:
              p == 1 ? passenger1Mobile : passenger2Mobile,
          BookingPassengersCols.seatId: 'trip_dac_rnp_d0_seat_$seat1',
          BookingPassengersCols.seatNumberSnapshot: seat1,
        });
        await txn.insert(DbTables.bookingPassengers, <String, Object?>{
          BookingPassengersCols.id: bp2Id,
          BookingPassengersCols.bookingId: bookingId,
          BookingPassengersCols.bookingLegId: leg2Id,
          BookingPassengersCols.tripId: 'trip_rnp_bgr_d0',
          BookingPassengersCols.passengerGroupIndex: p,
          BookingPassengersCols.passengerName: p == 1 ? 'Rahim Ahmed' : 'Karim',
          BookingPassengersCols.passengerMobile:
              p == 1 ? passenger1Mobile : passenger2Mobile,
          BookingPassengersCols.seatId: 'trip_rnp_bgr_d0_seat_$seat2',
          BookingPassengersCols.seatNumberSnapshot: seat2,
        });

        final ticketId = '${bookingId}_tkt_$p';
        final ticketNumber = p == 1 ? ticket1Number : ticket2Number;
        await txn.insert(DbTables.tickets, <String, Object?>{
          TicketsCols.id: ticketId,
          TicketsCols.ticketNumber: ticketNumber,
          TicketsCols.bookingId: bookingId,
          TicketsCols.passengerGroupIndex: p,
          TicketsCols.ownerUserId: ownerUserId,
          TicketsCols.holderName: p == 1 ? 'Rahim Ahmed' : 'Karim',
          TicketsCols.holderMobile:
              p == 1 ? passenger1Mobile : passenger2Mobile,
          TicketsCols.originalTicketPriceMinor: 135000,
          TicketsCols.status: 'issued',
          TicketsCols.issuedAt: now,
        });

        await txn.insert(DbTables.ticketLegs, <String, Object?>{
          TicketLegsCols.id: '${ticketId}_tl1',
          TicketLegsCols.ticketId: ticketId,
          TicketLegsCols.bookingId: bookingId,
          TicketLegsCols.bookingLegId: leg1Id,
          TicketLegsCols.legOrder: 1,
          TicketLegsCols.bookingPassengerId: bp1Id,
          TicketLegsCols.passengerGroupIndex: p,
          TicketLegsCols.boardingStatus: 'pending',
        });
        await txn.insert(DbTables.ticketLegs, <String, Object?>{
          TicketLegsCols.id: '${ticketId}_tl2',
          TicketLegsCols.ticketId: ticketId,
          TicketLegsCols.bookingId: bookingId,
          TicketLegsCols.bookingLegId: leg2Id,
          TicketLegsCols.legOrder: 2,
          TicketLegsCols.bookingPassengerId: bp2Id,
          TicketLegsCols.passengerGroupIndex: p,
          TicketLegsCols.boardingStatus: 'pending',
        });

        await txn.insert(DbTables.ticketQrTokens, <String, Object?>{
          TicketQrTokensCols.id: '${ticketId}_qr',
          TicketQrTokensCols.ticketId: ticketId,
          TicketQrTokensCols.tokenHash: 'hash_$ticketId',
          TicketQrTokensCols.status: 'active',
          TicketQrTokensCols.createdAt: now,
        });
      }
    });
  }

  Future<void> seedDirectBooking({
    required String bookingId,
    required String bookingNumber,
    required String? ownerUserId,
    required String ticketNumber,
    String holderMobile = '01811000002',
    String seat = 'D2',
  }) async {
    final now = baseNowUtcMs;
    await db.transaction((Transaction txn) async {
      await txn.insert(DbTables.bookings, <String, Object?>{
        BookingsCols.id: bookingId,
        BookingsCols.bookingNumber: bookingNumber,
        BookingsCols.userId: ownerUserId,
        BookingsCols.bookingType: 'direct',
        BookingsCols.bookingStatus: 'confirmed',
        BookingsCols.paymentStatus: 'paid',
        BookingsCols.totalAmountMinor: 100000,
        BookingsCols.createdAt: now,
        BookingsCols.updatedAt: now,
      });

      final leg1Id = '${bookingId}_leg1';
      await txn.insert(DbTables.bookingLegs, <String, Object?>{
        BookingLegsCols.id: leg1Id,
        BookingLegsCols.bookingId: bookingId,
        BookingLegsCols.tripId: 'trip_dac_rjh_d1',
        BookingLegsCols.legOrder: 1,
        BookingLegsCols.demoTrackingStage: 'scheduled',
        BookingLegsCols.demoDelayMinutes: 0,
      });

      final bpId = '${bookingId}_bp1';
      await txn.update(
        DbTables.tripSeats,
        <String, Object?>{
          TripSeatsCols.status: 'booked',
          TripSeatsCols.bookingId: bookingId,
        },
        where: '${TripSeatsCols.id} = ?',
        whereArgs: <Object?>['trip_dac_rjh_d1_seat_$seat'],
      );

      await txn.insert(DbTables.bookingPassengers, <String, Object?>{
        BookingPassengersCols.id: bpId,
        BookingPassengersCols.bookingId: bookingId,
        BookingPassengersCols.bookingLegId: leg1Id,
        BookingPassengersCols.tripId: 'trip_dac_rjh_d1',
        BookingPassengersCols.passengerGroupIndex: 1,
        BookingPassengersCols.passengerName: 'Karim Hossain',
        BookingPassengersCols.passengerMobile: holderMobile,
        BookingPassengersCols.seatId: 'trip_dac_rjh_d1_seat_$seat',
        BookingPassengersCols.seatNumberSnapshot: seat,
      });

      final ticketId = '${bookingId}_tkt_1';
      await txn.insert(DbTables.tickets, <String, Object?>{
        TicketsCols.id: ticketId,
        TicketsCols.ticketNumber: ticketNumber,
        TicketsCols.bookingId: bookingId,
        TicketsCols.passengerGroupIndex: 1,
        TicketsCols.ownerUserId: ownerUserId,
        TicketsCols.holderName: 'Karim Hossain',
        TicketsCols.holderMobile: holderMobile,
        TicketsCols.originalTicketPriceMinor: 100000,
        TicketsCols.status: 'issued',
        TicketsCols.issuedAt: now,
      });

      await txn.insert(DbTables.ticketLegs, <String, Object?>{
        TicketLegsCols.id: '${ticketId}_tl1',
        TicketLegsCols.ticketId: ticketId,
        TicketLegsCols.bookingId: bookingId,
        TicketLegsCols.bookingLegId: leg1Id,
        TicketLegsCols.legOrder: 1,
        TicketLegsCols.bookingPassengerId: bpId,
        TicketLegsCols.passengerGroupIndex: 1,
        TicketLegsCols.boardingStatus: 'pending',
      });
    });
  }

  group('Booking-Level Isolation & Persistence', () {
    test(
      'two tickets in same booking share progress while separate booking stays isolated',
      () async {
        await seedTransitBookingWithTwoPassengers(
          bookingId: 'bk_shared_1',
          bookingNumber: 'JN-SHARED-1',
          ownerUserId: 'user_rahim',
          ticket1Number: 'TKT-P1',
          ticket2Number: 'TKT-P2',
        );
        await seedDirectBooking(
          bookingId: 'bk_other_2',
          bookingNumber: 'JN-OTHER-2',
          ownerUserId: 'user_rahim',
          ticketNumber: 'TKT-OTHER',
        );

        sessionBloc.add(const SessionStarted(userId: 'user_rahim', rememberMe: false));
        await Future<void>.delayed(Duration.zero);

        await advanceStage(ticketNumber: 'TKT-P1', languageCode: 'en');
        await simulateDelay(ticketNumber: 'TKT-P1', languageCode: 'en');

        final siblingLoad = (await loadTracking(
          ticketNumber: 'TKT-P2',
          languageCode: 'en',
        )).getOrElse(() => throw StateError('expected right'));
        expect(siblingLoad.status, JourneyTrackingLoadStatus.found);
        expect(siblingLoad.tracking!.stage, DemoTrackingStage.delayed);
        expect(
          siblingLoad.tracking!.underlyingActiveStage,
          DemoTrackingStage.boarding,
        );
        expect(siblingLoad.tracking!.etaSummary.leg1DelayMinutes, 15);

        final otherBookingLoad = (await loadTracking(
          ticketNumber: 'TKT-OTHER',
          languageCode: 'en',
        )).getOrElse(() => throw StateError('expected right'));
        expect(otherBookingLoad.tracking!.stage, DemoTrackingStage.scheduled);
        expect(otherBookingLoad.tracking!.etaSummary.leg1DelayMinutes, 0);
      },
    );

    test(
      'cancelling one passenger ticket makes it unavailable while sibling tracking continues',
      () async {
        await seedTransitBookingWithTwoPassengers(
          bookingId: 'bk_partial_1',
          bookingNumber: 'JN-PARTIAL-1',
          ownerUserId: 'user_rahim',
          ticket1Number: 'TKT-CANCEL-1',
          ticket2Number: 'TKT-SIBLING-2',
        );

        sessionBloc.add(const SessionStarted(userId: 'user_rahim', rememberMe: false));
        await Future<void>.delayed(Duration.zero);

        // Advance shared bus to departed first.
        await advanceStage(ticketNumber: 'TKT-CANCEL-1', languageCode: 'en');
        await advanceStage(ticketNumber: 'TKT-CANCEL-1', languageCode: 'en');

        // Cancel passenger 1 via authoritative cancellation repository.
        final cancelRes = await ticketsRepository.cancelAuthenticatedTicket(
          authenticatedUserId: 'user_rahim',
          ticketNumber: 'TKT-CANCEL-1',
          languageCode: 'en',
          nowUtcMs: baseNowUtcMs,
        );
        expect(cancelRes.isRight(), isTrue);

        // Cancelled passenger ticket cannot track.
        final cancelledElig = (await checkEligibility(
          ticketNumber: 'TKT-CANCEL-1',
        )).getOrElse(() => throw StateError('expected right'));
        expect(cancelledElig.isEligible, isFalse);
        expect(
          cancelledElig.ineligibilityReason,
          TrackingIneligibilityReason.ticketCancelled,
        );

        final cancelledLoad = (await loadTracking(
          ticketNumber: 'TKT-CANCEL-1',
          languageCode: 'en',
        )).getOrElse(() => throw StateError('expected right'));
        expect(cancelledLoad.status, JourneyTrackingLoadStatus.ineligible);

        // Sibling ticket under partially_cancelled booking retains departed progress.
        final siblingLoad = (await loadTracking(
          ticketNumber: 'TKT-SIBLING-2',
          languageCode: 'en',
        )).getOrElse(() => throw StateError('expected right'));
        expect(siblingLoad.status, JourneyTrackingLoadStatus.found);
        expect(siblingLoad.tracking!.stage, DemoTrackingStage.departed);
      },
    );

    test('guest can load read-only tracking but cannot mutate state', () async {
      await seedDirectBooking(
        bookingId: 'bk_guest_1',
        bookingNumber: 'JN-GUEST-1',
        ownerUserId: null,
        ticketNumber: 'TKT-GUEST-1',
        holderMobile: '01766666666',
      );

      // Simulate pre-existing boarding progress from SQLite.
      await db.update(
        DbTables.bookingLegs,
        <String, Object?>{
          BookingLegsCols.demoTrackingStage: 'boarding',
          BookingLegsCols.demoDelayMinutes: 15,
        },
        where: '${BookingLegsCols.bookingId} = ?',
        whereArgs: <Object?>['bk_guest_1'],
      );

      final loadRes = (await loadTracking(
        ticketNumber: 'TKT-GUEST-1',
        guestMobile: '+8801766666666',
        languageCode: 'en',
      )).getOrElse(() => throw StateError('expected right'));
      expect(loadRes.status, JourneyTrackingLoadStatus.found);
      expect(loadRes.tracking!.isReadOnly, isTrue);
      expect(loadRes.tracking!.canAdvanceStage, isFalse);
      expect(loadRes.tracking!.canSimulateDelay, isFalse);
      expect(loadRes.tracking!.canResetTracking, isFalse);
      expect(loadRes.tracking!.stage, DemoTrackingStage.boarding);
      expect(loadRes.tracking!.etaSummary.leg1DelayMinutes, 15);

      final advRes = await advanceStage(
        ticketNumber: 'TKT-GUEST-1',
        languageCode: 'en',
      );
      expect(
        advRes.fold((Failure f) => f.type, (_) => null),
        FailureType.unauthorized,
      );

      final delayRes = await simulateDelay(
        ticketNumber: 'TKT-GUEST-1',
        languageCode: 'en',
      );
      expect(
        delayRes.fold((Failure f) => f.type, (_) => null),
        FailureType.unauthorized,
      );

      final resetRes = await resetTracking(
        ticketNumber: 'TKT-GUEST-1',
        languageCode: 'en',
      );
      expect(
        resetRes.fold((Failure f) => f.type, (_) => null),
        FailureType.unauthorized,
      );
    });

    test(
      'authenticated non-owner cannot load, check, or mutate another user ticket',
      () async {
        await seedDirectBooking(
          bookingId: 'bk_rahim_1',
          bookingNumber: 'JN-RAHIM-1',
          ownerUserId: 'user_rahim',
          ticketNumber: 'TKT-RAHIM-1',
          holderMobile: '01711000001',
        );

        sessionBloc.add(const SessionStarted(userId: 'user_karim', rememberMe: false));
        await Future<void>.delayed(Duration.zero);

        final loadRes = (await loadTracking(
          ticketNumber: 'TKT-RAHIM-1',
          languageCode: 'en',
        )).getOrElse(() => throw StateError('expected right'));
        expect(loadRes.status, JourneyTrackingLoadStatus.notFound);

        final mutRes = await advanceStage(
          ticketNumber: 'TKT-RAHIM-1',
          languageCode: 'en',
        );
        expect(
          mutRes.fold((Failure f) => f.type, (_) => null),
          FailureType.notFound,
        );
      },
    );

    test(
      'reset restores scheduled and zero delay without altering booking/payment/tickets',
      () async {
        await seedDirectBooking(
          bookingId: 'bk_reset_1',
          bookingNumber: 'JN-RESET-1',
          ownerUserId: 'user_rahim',
          ticketNumber: 'TKT-RESET-1',
          holderMobile: '01711000001',
        );

        sessionBloc.add(const SessionStarted(userId: 'user_rahim', rememberMe: false));
        await Future<void>.delayed(Duration.zero);

        await advanceStage(ticketNumber: 'TKT-RESET-1', languageCode: 'en');
        await simulateDelay(ticketNumber: 'TKT-RESET-1', languageCode: 'en');

        final resetEntity = (await resetTracking(
          ticketNumber: 'TKT-RESET-1',
          languageCode: 'en',
        )).getOrElse(() => throw StateError('expected right'));
        expect(resetEntity.stage, DemoTrackingStage.scheduled);
        expect(resetEntity.etaSummary.totalEffectiveDelayMinutes, 0);
        expect(resetEntity.canResetTracking, isFalse);

        final ticketRows = await db.query(
          DbTables.tickets,
          where: '${TicketsCols.ticketNumber} = ?',
          whereArgs: <Object?>['TKT-RESET-1'],
        );
        expect(ticketRows.single[TicketsCols.status], 'issued');

        final bookingRows = await db.query(
          DbTables.bookings,
          where: '${BookingsCols.id} = ?',
          whereArgs: <Object?>['bk_reset_1'],
        );
        expect(bookingRows.single[BookingsCols.bookingStatus], 'confirmed');
        expect(bookingRows.single[BookingsCols.paymentStatus], 'paid');
      },
    );

    test(
      'Transit transferWaiting delay persists without advancing Leg 2, stays available, avoids double counting on leg2Boarding, and resets cleanly',
      () async {
        await seedTransitBookingWithTwoPassengers(
          bookingId: 'bk_hub_delay_1',
          bookingNumber: 'JN-HUB-DELAY-1',
          ownerUserId: 'user_rahim',
          ticket1Number: 'TKT-HUB-P1',
          ticket2Number: 'TKT-HUB-P2',
        );

        sessionBloc.add(
          const SessionStarted(userId: 'user_rahim', rememberMe: false),
        );
        await Future<void>.delayed(Duration.zero);

        // Advance Transit Leg 1 through transferWaiting (6 steps).
        for (var i = 0; i < 6; i++) {
          final step = await advanceStage(
            ticketNumber: 'TKT-HUB-P1',
            languageCode: 'en',
          );
          expect(step.isRight(), isTrue);
        }

        final atHub = (await loadTracking(
          ticketNumber: 'TKT-HUB-P1',
          languageCode: 'en',
        )).getOrElse(() => throw StateError('expected right'));
        expect(atHub.tracking!.stage, DemoTrackingStage.transferWaiting);

        // Simulate +15m delay while waiting at transfer hub.
        final delayed = (await simulateDelay(
          ticketNumber: 'TKT-HUB-P1',
          languageCode: 'en',
        )).getOrElse(() => throw StateError('expected right'));
        expect(delayed.stage, DemoTrackingStage.delayed);
        expect(delayed.isUnavailable, isFalse);
        expect(
          delayed.underlyingActiveStage,
          DemoTrackingStage.transferWaiting,
        );
        expect(delayed.legs[1].legStage, TrackingLegStage.scheduled);
        expect(delayed.etaSummary.totalEffectiveDelayMinutes, 15);
        expect(delayed.etaSummary.remainingTransferBufferMinutes, 75);

        // Verify SQLite keeps Leg 2 demo_tracking_stage = 'scheduled'.
        final hubLegRows = await db.query(
          DbTables.bookingLegs,
          where: '${BookingLegsCols.bookingId} = ?',
          whereArgs: <Object?>['bk_hub_delay_1'],
          orderBy: '${BookingLegsCols.legOrder} ASC',
        );
        expect(
          hubLegRows[0][BookingLegsCols.demoTrackingStage],
          'delayed|transfer_waiting',
        );
        expect(hubLegRows[1][BookingLegsCols.demoTrackingStage], 'scheduled');
        expect(hubLegRows[1][BookingLegsCols.demoDelayMinutes], 15);

        // Sibling ticket sees exact same delayed transferWaiting state.
        final siblingHub = (await loadTracking(
          ticketNumber: 'TKT-HUB-P2',
          languageCode: 'en',
        )).getOrElse(() => throw StateError('expected right'));
        expect(siblingHub.tracking!.stage, DemoTrackingStage.delayed);
        expect(siblingHub.tracking!.legs[1].legStage, TrackingLegStage.scheduled);
        expect(siblingHub.tracking!.etaSummary.totalEffectiveDelayMinutes, 15);

        // Advance from transferWaiting delay -> leg2Boarding: no double count!
        final boardedLeg2 = (await advanceStage(
          ticketNumber: 'TKT-HUB-P1',
          languageCode: 'en',
        )).getOrElse(() => throw StateError('expected right'));
        expect(boardedLeg2.stage, DemoTrackingStage.leg2Boarding);
        expect(boardedLeg2.legs[0].isCompleted, isTrue);
        expect(boardedLeg2.legs[1].legStage, TrackingLegStage.boarding);
        expect(boardedLeg2.etaSummary.totalEffectiveDelayMinutes, 15);

        // Reset restores scheduled + 0 delay on both legs.
        final reset = (await resetTracking(
          ticketNumber: 'TKT-HUB-P1',
          languageCode: 'en',
        )).getOrElse(() => throw StateError('expected right'));
        expect(reset.stage, DemoTrackingStage.scheduled);
        expect(reset.etaSummary.leg1DelayMinutes, 0);
        expect(reset.etaSummary.leg2DelayMinutes, 0);
      },
    );
  });
}
