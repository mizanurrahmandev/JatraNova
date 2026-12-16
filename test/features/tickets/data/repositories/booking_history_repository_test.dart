import 'package:flutter_test/flutter_test.dart';
import 'package:jatra_nova/core/database/app_database.dart';
import 'package:jatra_nova/core/database/db_tables.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/payment/domain/entities/demo_payment_entities.dart';
import 'package:jatra_nova/features/tickets/data/datasources/tickets_local_datasource.dart';
import 'package:jatra_nova/features/tickets/data/models/booking_history_model.dart';
import 'package:jatra_nova/features/tickets/data/models/my_ticket_model.dart';
import 'package:jatra_nova/features/tickets/data/repositories/tickets_repository_impl.dart';
import 'package:jatra_nova/features/tickets/domain/entities/booking_history_entities.dart';
import 'package:jatra_nova/features/tickets/domain/entities/ticket_details_entities.dart';
import 'package:jatra_nova/features/tickets/domain/services/i_qr_token_service.dart';
import 'package:mocktail/mocktail.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _MockTicketsLocalDataSource extends Mock
    implements ITicketsLocalDataSource {}

class _MockQrTokenService extends Mock implements IQrTokenService {}

class _FakeDatabaseException extends Fake implements DatabaseException {}

void main() {
  late Database db;
  late TicketsLocalDataSourceImpl dataSource;
  late _MockQrTokenService qrTokenService;
  late TicketsRepositoryImpl repository;

  setUpAll(() {
    sqfliteFfiInit();
  });

  setUp(() async {
    await AppDatabase.configureForTesting(
      databaseFactory: databaseFactoryFfi,
      databasePath: inMemoryDatabasePath,
    );
    db = await AppDatabase.instance.database;
    dataSource = TicketsLocalDataSourceImpl(db);
    qrTokenService = _MockQrTokenService();
    repository = TicketsRepositoryImpl(dataSource, qrTokenService);
  });

  tearDown(() async {
    await AppDatabase.resetConfiguration();
  });

  Future<void> seedUser(String id, String name, String mobile) async {
    final nowMs = DateTime.now().toUtc().millisecondsSinceEpoch;
    await db.insert(DbTables.users, <String, Object?>{
      UsersCols.id: id,
      UsersCols.fullName: name,
      UsersCols.email: '$id@jatranova.demo',
      UsersCols.mobile: mobile,
      UsersCols.credentialHash: 'v1:salt:hash',
      UsersCols.avatarKey: 'initials',
      UsersCols.createdAt: nowMs,
      UsersCols.updatedAt: nowMs,
    });
  }

  Future<String> createTrip({
    required String tripId,
    required String originStopId,
    required String destinationStopId,
    required int departureAtMs,
    required int arrivalAtMs,
    String operatorId = 'op_demo_jatranova',
    String busNameEn = 'Green Coach',
    String busNameBn = 'গ্রিন কোচ',
  }) async {
    final existingRoutes = await db.query(
      DbTables.routes,
      where:
          '${RoutesCols.originStopId} = ? AND ${RoutesCols.destinationStopId} = ?',
      whereArgs: <Object?>[originStopId, destinationStopId],
      limit: 1,
    );
    final String routeId;
    if (existingRoutes.isNotEmpty) {
      routeId = existingRoutes.first[RoutesCols.id]! as String;
    } else {
      routeId = 'rt-$tripId';
      await db.insert(DbTables.routes, <String, Object?>{
        RoutesCols.id: routeId,
        RoutesCols.originStopId: originStopId,
        RoutesCols.destinationStopId: destinationStopId,
        RoutesCols.nameEn: 'Route $tripId',
        RoutesCols.nameBn: 'রুট $tripId',
        RoutesCols.isPopular: 0,
      });
    }

    await db.insert(DbTables.trips, <String, Object?>{
      TripsCols.id: tripId,
      TripsCols.operatorId: operatorId,
      TripsCols.routeId: routeId,
      TripsCols.originStopId: originStopId,
      TripsCols.destinationStopId: destinationStopId,
      TripsCols.busNameEn: busNameEn,
      TripsCols.busNameBn: busNameBn,
      TripsCols.busType: 'ac_business',
      TripsCols.departureAt: departureAtMs,
      TripsCols.arrivalAt: arrivalAtMs,
      TripsCols.fareMinor: 90000,
      TripsCols.totalSeats: 16,
      TripsCols.boardingPointEn: 'Gabtoli',
      TripsCols.boardingPointBn: 'গাবতলী',
      TripsCols.dropOffPointEn: 'Dampara',
      TripsCols.dropOffPointBn: 'দামপাড়া',
      TripsCols.facilitiesJson: '["ac","wifi"]',
      TripsCols.isPopular: 0,
      TripsCols.isActive: 1,
    });
    return tripId;
  }

  group('TicketsRepositoryImpl.loadAuthenticatedBookingHistory', () {
    test(
      'enforces strict user ownership, excludes guest bookings, and avoids leaking cross-user or Ticket Flex receiver PII',
      () async {
        await seedUser('user_a', 'Alice User', '+8801711000001');
        await seedUser('user_b', 'Bob User', '+8801711000002');
        await seedUser('user_empty', 'Empty User', '+8801711000003');

        final nowUtc = DateTime.utc(2026, 12, 16, 12, 0);
        final nowMs = nowUtc.millisecondsSinceEpoch;
        final tripId = await createTrip(
          tripId: 'trip_iso_bh',
          originStopId: 'stop_dac',
          destinationStopId: 'stop_zyl',
          departureAtMs: nowUtc.add(const Duration(hours: 6)).millisecondsSinceEpoch,
          arrivalAtMs: nowUtc.add(const Duration(hours: 11)).millisecondsSinceEpoch,
        );

        // 1. User A's 2-passenger booking where Passenger 2 was transferred to User B via Ticket Flex
        const bookingAId = 'bh-bkg-a';
        await db.insert(DbTables.bookings, <String, Object?>{
          BookingsCols.id: bookingAId,
          BookingsCols.bookingNumber: 'JN-BH-ALICE',
          BookingsCols.userId: 'user_a',
          BookingsCols.bookingType: 'direct',
          BookingsCols.bookingStatus: 'confirmed',
          BookingsCols.paymentStatus: 'paid',
          BookingsCols.totalAmountMinor: 180000,
          BookingsCols.createdAt: nowMs - 2000,
          BookingsCols.updatedAt: nowMs - 2000,
        });
        await db.insert(DbTables.demoPayments, <String, Object?>{
          DemoPaymentsCols.id: 'dp-bh-a',
          DemoPaymentsCols.bookingId: bookingAId,
          DemoPaymentsCols.idempotencyKey: 'secret-idempotency-alice',
          DemoPaymentsCols.method: 'mobile_banking',
          DemoPaymentsCols.status: 'success',
          DemoPaymentsCols.amountMinor: 180000,
          DemoPaymentsCols.createdAt: nowMs - 2000,
          DemoPaymentsCols.completedAt: nowMs - 1900,
        });
        await db.insert(DbTables.bookingLegs, <String, Object?>{
          BookingLegsCols.id: 'bh-bleg-a',
          BookingLegsCols.bookingId: bookingAId,
          BookingLegsCols.tripId: tripId,
          BookingLegsCols.legOrder: 1,
          BookingLegsCols.demoDelayMinutes: 0,
        });
        await db.insert(DbTables.tripSeats, <String, Object?>{
          TripSeatsCols.id: 'bh-seat-a1',
          TripSeatsCols.tripId: tripId,
          TripSeatsCols.seatNumber: 'A1',
          TripSeatsCols.status: 'booked',
          TripSeatsCols.bookingId: bookingAId,
        });
        await db.insert(DbTables.tripSeats, <String, Object?>{
          TripSeatsCols.id: 'bh-seat-a2',
          TripSeatsCols.tripId: tripId,
          TripSeatsCols.seatNumber: 'A2',
          TripSeatsCols.status: 'booked',
          TripSeatsCols.bookingId: bookingAId,
        });
        await db.insert(DbTables.bookingPassengers, <String, Object?>{
          BookingPassengersCols.id: 'bh-bp-a1',
          BookingPassengersCols.bookingId: bookingAId,
          BookingPassengersCols.bookingLegId: 'bh-bleg-a',
          BookingPassengersCols.tripId: tripId,
          BookingPassengersCols.passengerGroupIndex: 1,
          BookingPassengersCols.passengerName: 'Alice P1',
          BookingPassengersCols.passengerMobile: '+8801711000001',
          BookingPassengersCols.seatId: 'bh-seat-a1',
          BookingPassengersCols.seatNumberSnapshot: 'A1',
        });
        await db.insert(DbTables.bookingPassengers, <String, Object?>{
          BookingPassengersCols.id: 'bh-bp-a2',
          BookingPassengersCols.bookingId: bookingAId,
          BookingPassengersCols.bookingLegId: 'bh-bleg-a',
          BookingPassengersCols.tripId: tripId,
          BookingPassengersCols.passengerGroupIndex: 2,
          BookingPassengersCols.passengerName: 'Alice P2',
          BookingPassengersCols.passengerMobile: '+8801711000099',
          BookingPassengersCols.seatId: 'bh-seat-a2',
          BookingPassengersCols.seatNumberSnapshot: 'A2',
        });

        // Ticket 1 remains Alice's active ticket
        await db.insert(DbTables.tickets, <String, Object?>{
          TicketsCols.id: 'bh-tkt-a1',
          TicketsCols.ticketNumber: 'TKT-BH-ALICE-1',
          TicketsCols.bookingId: bookingAId,
          TicketsCols.passengerGroupIndex: 1,
          TicketsCols.ownerUserId: 'user_a',
          TicketsCols.holderName: 'Alice User',
          TicketsCols.holderMobile: '+8801711000001',
          TicketsCols.originalTicketPriceMinor: 90000,
          TicketsCols.status: 'issued',
          TicketsCols.issuedAt: nowMs - 1800,
        });
        // Ticket 2 old revoked ticket for Alice
        await db.insert(DbTables.tickets, <String, Object?>{
          TicketsCols.id: 'bh-tkt-a2-old',
          TicketsCols.ticketNumber: 'TKT-BH-ALICE-2-REV',
          TicketsCols.bookingId: bookingAId,
          TicketsCols.passengerGroupIndex: 2,
          TicketsCols.ownerUserId: 'user_a',
          TicketsCols.holderName: 'Alice P2',
          TicketsCols.holderMobile: '+8801711000099',
          TicketsCols.originalTicketPriceMinor: 90000,
          TicketsCols.status: 'revoked_exchanged',
          TicketsCols.issuedAt: nowMs - 1800,
        });
        // Replacement ticket for Bob
        await db.insert(DbTables.tickets, <String, Object?>{
          TicketsCols.id: 'bh-tkt-b2-new',
          TicketsCols.ticketNumber: 'TKT-BH-BOB-2',
          TicketsCols.bookingId: bookingAId,
          TicketsCols.passengerGroupIndex: 2,
          TicketsCols.ownerUserId: 'user_b',
          TicketsCols.holderName: 'Bob Receiver',
          TicketsCols.holderMobile: '+8801711000002',
          TicketsCols.originalTicketPriceMinor: 90000,
          TicketsCols.status: 'issued',
          TicketsCols.issuedAt: nowMs - 1200,
        });
        await db.insert(DbTables.ticketLegs, <String, Object?>{
          TicketLegsCols.id: 'bh-tl-a1',
          TicketLegsCols.ticketId: 'bh-tkt-a1',
          TicketLegsCols.bookingId: bookingAId,
          TicketLegsCols.bookingLegId: 'bh-bleg-a',
          TicketLegsCols.legOrder: 1,
          TicketLegsCols.bookingPassengerId: 'bh-bp-a1',
          TicketLegsCols.passengerGroupIndex: 1,
          TicketLegsCols.boardingStatus: 'pending',
        });
        await db.insert(DbTables.ticketLegs, <String, Object?>{
          TicketLegsCols.id: 'bh-tl-a2-old',
          TicketLegsCols.ticketId: 'bh-tkt-a2-old',
          TicketLegsCols.bookingId: bookingAId,
          TicketLegsCols.bookingLegId: 'bh-bleg-a',
          TicketLegsCols.legOrder: 1,
          TicketLegsCols.bookingPassengerId: 'bh-bp-a2',
          TicketLegsCols.passengerGroupIndex: 2,
          TicketLegsCols.boardingStatus: 'invalidated',
        });
        await db.insert(DbTables.ticketLegs, <String, Object?>{
          TicketLegsCols.id: 'bh-tl-b2',
          TicketLegsCols.ticketId: 'bh-tkt-b2-new',
          TicketLegsCols.bookingId: bookingAId,
          TicketLegsCols.bookingLegId: 'bh-bleg-a',
          TicketLegsCols.legOrder: 1,
          TicketLegsCols.bookingPassengerId: 'bh-bp-a2',
          TicketLegsCols.passengerGroupIndex: 2,
          TicketLegsCols.boardingStatus: 'pending',
        });
        await db.insert(DbTables.ticketExchangeRequests, <String, Object?>{
          TicketExchangeRequestsCols.id: 'ter-secret-uuid',
          TicketExchangeRequestsCols.ticketId: 'bh-tkt-a2-old',
          TicketExchangeRequestsCols.senderUserId: 'user_a',
          TicketExchangeRequestsCols.receiverUserId: 'user_b',
          TicketExchangeRequestsCols.receiverNameSnapshot: 'SECRET_BOB_NAME',
          TicketExchangeRequestsCols.receiverMobileSnapshot: '+8801999888777',
          TicketExchangeRequestsCols.optionalMessage: 'SECRET_HANDOVER_NOTE',
          TicketExchangeRequestsCols.status: 'completed',
          TicketExchangeRequestsCols.createdAt: nowMs - 1500,
          TicketExchangeRequestsCols.updatedAt: nowMs - 1200,
        });
        await db.insert(DbTables.ticketExchangeHistory, <String, Object?>{
          TicketExchangeHistoryCols.id: 'teh-secret-uuid',
          TicketExchangeHistoryCols.requestId: 'ter-secret-uuid',
          TicketExchangeHistoryCols.oldTicketId: 'bh-tkt-a2-old',
          TicketExchangeHistoryCols.newTicketId: 'bh-tkt-b2-new',
          TicketExchangeHistoryCols.previousOwnerId: 'user_a',
          TicketExchangeHistoryCols.newOwnerId: 'user_b',
          TicketExchangeHistoryCols.completedAt: nowMs - 1200,
        });

        // 2. Guest booking (`user_id IS NULL`) must be excluded everywhere
        await db.insert(DbTables.bookings, <String, Object?>{
          BookingsCols.id: 'bh-bkg-guest',
          BookingsCols.bookingNumber: 'JN-BH-GUEST',
          BookingsCols.userId: null,
          BookingsCols.bookingType: 'direct',
          BookingsCols.bookingStatus: 'confirmed',
          BookingsCols.paymentStatus: 'paid',
          BookingsCols.totalAmountMinor: 70000,
          BookingsCols.createdAt: nowMs - 1000,
          BookingsCols.updatedAt: nowMs - 1000,
        });
        await db.insert(DbTables.bookingLegs, <String, Object?>{
          BookingLegsCols.id: 'bh-bleg-guest',
          BookingLegsCols.bookingId: 'bh-bkg-guest',
          BookingLegsCols.tripId: tripId,
          BookingLegsCols.legOrder: 1,
          BookingLegsCols.demoDelayMinutes: 0,
        });

        // Assert Alice's view: ONE booking card, keeps active primaryTicketNumber, no Bob PII
        final aliceRes = (await repository.loadAuthenticatedBookingHistory(
          authenticatedUserId: 'user_a',
          filter: BookingHistoryFilter.all,
          languageCode: 'en',
          nowUtcMs: nowMs,
        )).getOrElse(() => throw StateError('Expected Right for Alice'));
        expect(aliceRes.entries.length, 1);
        final aliceEntry = aliceRes.entries.single;
        expect(aliceEntry.bookingNumber, 'JN-BH-ALICE');
        expect(aliceEntry.primaryTicketNumber, 'TKT-BH-ALICE-1');
        expect(aliceEntry.totalAmountMinor, 180000);
        expect(aliceEntry.paymentMethod, DemoPaymentMethod.mobileBanking);
        expect(aliceEntry.paymentAttemptStatus, DemoPaymentAttemptStatus.success);
        expect(aliceEntry.category, BookingHistoryCategory.upcoming);
        expect(aliceEntry.ticketFlexSummary?.status, TicketFlexStatus.completed);
        expect(aliceEntry.ticketFlexSummary?.isSenderSide, isTrue);
        final aliceString = aliceEntry.toString();
        expect(aliceString, isNot(contains('SECRET_BOB_NAME')));
        expect(aliceString, isNot(contains('+8801999888777')));
        expect(aliceString, isNot(contains('SECRET_HANDOVER_NOTE')));
        expect(aliceString, isNot(contains('secret-idempotency-alice')));
        expect(aliceString, isNot(contains('ter-secret-uuid')));
        expect(aliceString, isNot(contains('bh-bkg-a')));
        expect(aliceString, isNot(contains('TKT-BH-BOB-2')));

        // Assert Bob's view: sees only received ticket price (90000), only seat A2, no Alice payment/total spend
        final bobRes = (await repository.loadAuthenticatedBookingHistory(
          authenticatedUserId: 'user_b',
          filter: BookingHistoryFilter.all,
          languageCode: 'en',
          nowUtcMs: nowMs,
        )).getOrElse(() => throw StateError('Expected Right for Bob'));
        expect(bobRes.entries.length, 1);
        final bobEntry = bobRes.entries.single;
        expect(bobEntry.bookingNumber, 'JN-BH-ALICE');
        expect(bobEntry.primaryTicketNumber, 'TKT-BH-BOB-2');
        expect(bobEntry.ownedTicketCount, 1);
        expect(bobEntry.totalAmountMinor, 90000);
        expect(bobEntry.paymentMethod, isNull);
        expect(bobEntry.paymentAttemptStatus, isNull);
        expect(bobEntry.seatSummary, 'A2');
        expect(bobEntry.ticketFlexSummary?.isReceiverSide, isTrue);
        expect(bobEntry.toString(), isNot(contains('TKT-BH-ALICE-1')));

        // Assert Empty User
        final emptyRes = (await repository.loadAuthenticatedBookingHistory(
          authenticatedUserId: 'user_empty',
          filter: BookingHistoryFilter.all,
          languageCode: 'en',
          nowUtcMs: nowMs,
        )).getOrElse(() => throw StateError('Expected Right for empty'));
        expect(emptyRes.isEmpty, isTrue);
        expect(emptyRes.hasAnyBookings, isFalse);
      },
    );

    test(
      'handles connecting journeys (single booking card, independent leg data), partially cancelled bookings, failed payments, Bangla localization, and deterministic sorting across all filters',
      () async {
        await seedUser('user_hist', 'History User', '+8801711000011');
        final nowUtc = DateTime.utc(2026, 12, 16, 12, 0);
        final nowMs = nowUtc.millisecondsSinceEpoch;

        final leg1Future = await createTrip(
          tripId: 'trip_hist_c1',
          originStopId: 'stop_dac',
          destinationStopId: 'stop_rnp',
          departureAtMs: nowUtc.add(const Duration(hours: 2)).millisecondsSinceEpoch,
          arrivalAtMs: nowUtc.add(const Duration(hours: 6)).millisecondsSinceEpoch,
          busNameEn: 'Coach Leg 1',
          busNameBn: 'কোচ ধাপ ১',
        );
        final leg2Future = await createTrip(
          tripId: 'trip_hist_c2',
          originStopId: 'stop_rnp',
          destinationStopId: 'stop_bgr',
          departureAtMs: nowUtc.add(const Duration(hours: 7)).millisecondsSinceEpoch,
          arrivalAtMs: nowUtc.add(const Duration(hours: 9)).millisecondsSinceEpoch,
          busNameEn: 'Coach Leg 2',
          busNameBn: 'কোচ ধাপ ২',
        );
        final pastTrip = await createTrip(
          tripId: 'trip_hist_past',
          originStopId: 'stop_dac',
          destinationStopId: 'stop_zyl',
          departureAtMs: nowUtc.subtract(const Duration(hours: 12)).millisecondsSinceEpoch,
          arrivalAtMs: nowUtc.subtract(const Duration(hours: 6)).millisecondsSinceEpoch,
        );

        // 1. Connecting partially_cancelled booking where Passenger 1 cancelled & Passenger 2 valid (stays upcoming!)
        const connBkg = 'bh-conn';
        await db.insert(DbTables.bookings, <String, Object?>{
          BookingsCols.id: connBkg,
          BookingsCols.bookingNumber: 'JN-CONN-01',
          BookingsCols.userId: 'user_hist',
          BookingsCols.bookingType: 'connecting',
          BookingsCols.bookingStatus: 'partially_cancelled',
          BookingsCols.paymentStatus: 'partially_refunded_demo',
          BookingsCols.totalAmountMinor: 300000,
          BookingsCols.createdAt: nowMs - 1000,
          BookingsCols.updatedAt: nowMs - 500,
        });
        await db.insert(DbTables.bookingLegs, <String, Object?>{
          BookingLegsCols.id: 'bh-conn-l1',
          BookingLegsCols.bookingId: connBkg,
          BookingLegsCols.tripId: leg1Future,
          BookingLegsCols.legOrder: 1,
          BookingLegsCols.transferPointEn: 'Rangpur',
          BookingLegsCols.transferPointBn: 'রংপুর',
          BookingLegsCols.bufferMinutes: 60,
          BookingLegsCols.demoDelayMinutes: 0,
        });
        await db.insert(DbTables.bookingLegs, <String, Object?>{
          BookingLegsCols.id: 'bh-conn-l2',
          BookingLegsCols.bookingId: connBkg,
          BookingLegsCols.tripId: leg2Future,
          BookingLegsCols.legOrder: 2,
          BookingLegsCols.transferPointEn: 'Rangpur',
          BookingLegsCols.transferPointBn: 'রংপুর',
          BookingLegsCols.bufferMinutes: 60,
          BookingLegsCols.demoDelayMinutes: 0,
        });
        await db.insert(DbTables.tripSeats, <String, Object?>{
          TripSeatsCols.id: 'bh-cs-1',
          TripSeatsCols.tripId: leg1Future,
          TripSeatsCols.seatNumber: 'C1',
          TripSeatsCols.status: 'booked',
          TripSeatsCols.bookingId: connBkg,
        });
        await db.insert(DbTables.tripSeats, <String, Object?>{
          TripSeatsCols.id: 'bh-cs-2',
          TripSeatsCols.tripId: leg2Future,
          TripSeatsCols.seatNumber: 'D2',
          TripSeatsCols.status: 'booked',
          TripSeatsCols.bookingId: connBkg,
        });
        await db.insert(DbTables.bookingPassengers, <String, Object?>{
          BookingPassengersCols.id: 'bh-cp-1',
          BookingPassengersCols.bookingId: connBkg,
          BookingPassengersCols.bookingLegId: 'bh-conn-l1',
          BookingPassengersCols.tripId: leg1Future,
          BookingPassengersCols.passengerGroupIndex: 2,
          BookingPassengersCols.passengerName: 'History Co-Passenger',
          BookingPassengersCols.passengerMobile: '+8801711000012',
          BookingPassengersCols.seatId: 'bh-cs-1',
          BookingPassengersCols.seatNumberSnapshot: 'C1',
        });
        await db.insert(DbTables.bookingPassengers, <String, Object?>{
          BookingPassengersCols.id: 'bh-cp-2',
          BookingPassengersCols.bookingId: connBkg,
          BookingPassengersCols.bookingLegId: 'bh-conn-l2',
          BookingPassengersCols.tripId: leg2Future,
          BookingPassengersCols.passengerGroupIndex: 2,
          BookingPassengersCols.passengerName: 'History Co-Passenger',
          BookingPassengersCols.passengerMobile: '+8801711000012',
          BookingPassengersCols.seatId: 'bh-cs-2',
          BookingPassengersCols.seatNumberSnapshot: 'D2',
        });
        await db.insert(DbTables.tickets, <String, Object?>{
          TicketsCols.id: 'bh-ct-1',
          TicketsCols.ticketNumber: 'TKT-CONN-CANC',
          TicketsCols.bookingId: connBkg,
          TicketsCols.passengerGroupIndex: 1,
          TicketsCols.ownerUserId: 'user_hist',
          TicketsCols.holderName: 'History User',
          TicketsCols.holderMobile: '+8801711000011',
          TicketsCols.originalTicketPriceMinor: 150000,
          TicketsCols.status: 'cancelled',
          TicketsCols.issuedAt: nowMs - 1000,
        });
        await db.insert(DbTables.tickets, <String, Object?>{
          TicketsCols.id: 'bh-ct-2',
          TicketsCols.ticketNumber: 'TKT-CONN-VALID',
          TicketsCols.bookingId: connBkg,
          TicketsCols.passengerGroupIndex: 2,
          TicketsCols.ownerUserId: 'user_hist',
          TicketsCols.holderName: 'History Co-Passenger',
          TicketsCols.holderMobile: '+8801711000012',
          TicketsCols.originalTicketPriceMinor: 150000,
          TicketsCols.status: 'issued',
          TicketsCols.issuedAt: nowMs - 1000,
        });
        await db.insert(DbTables.ticketLegs, <String, Object?>{
          TicketLegsCols.id: 'bh-ctl-1',
          TicketLegsCols.ticketId: 'bh-ct-2',
          TicketLegsCols.bookingId: connBkg,
          TicketLegsCols.bookingLegId: 'bh-conn-l1',
          TicketLegsCols.legOrder: 1,
          TicketLegsCols.bookingPassengerId: 'bh-cp-1',
          TicketLegsCols.passengerGroupIndex: 2,
          TicketLegsCols.boardingStatus: 'pending',
        });
        await db.insert(DbTables.ticketLegs, <String, Object?>{
          TicketLegsCols.id: 'bh-ctl-2',
          TicketLegsCols.ticketId: 'bh-ct-2',
          TicketLegsCols.bookingId: connBkg,
          TicketLegsCols.bookingLegId: 'bh-conn-l2',
          TicketLegsCols.legOrder: 2,
          TicketLegsCols.bookingPassengerId: 'bh-cp-2',
          TicketLegsCols.passengerGroupIndex: 2,
          TicketLegsCols.boardingStatus: 'pending',
        });
        await db.insert(DbTables.ticketCancellations, <String, Object?>{
          TicketCancellationsCols.id: 'bh-tc-conn',
          TicketCancellationsCols.bookingId: connBkg,
          TicketCancellationsCols.ticketId: 'bh-ct-1',
          TicketCancellationsCols.cancelledByUserId: 'user_hist',
          TicketCancellationsCols.refundPercentage: 75,
          TicketCancellationsCols.refundAmountMinor: 112500,
          TicketCancellationsCols.refundStatus: 'refund_completed_demo',
          TicketCancellationsCols.cancelledAt: nowMs - 500,
        });

        // 2. Completed booking
        const compBkg = 'bh-comp';
        await db.insert(DbTables.bookings, <String, Object?>{
          BookingsCols.id: compBkg,
          BookingsCols.bookingNumber: 'JN-COMP-01',
          BookingsCols.userId: 'user_hist',
          BookingsCols.bookingType: 'direct',
          BookingsCols.bookingStatus: 'confirmed',
          BookingsCols.paymentStatus: 'paid',
          BookingsCols.totalAmountMinor: 85000,
          BookingsCols.createdAt: nowMs - 5000,
          BookingsCols.updatedAt: nowMs - 5000,
        });
        await db.insert(DbTables.bookingLegs, <String, Object?>{
          BookingLegsCols.id: 'bh-comp-l1',
          BookingLegsCols.bookingId: compBkg,
          BookingLegsCols.tripId: pastTrip,
          BookingLegsCols.legOrder: 1,
          BookingLegsCols.demoDelayMinutes: 0,
        });
        await db.insert(DbTables.tickets, <String, Object?>{
          TicketsCols.id: 'bh-comp-t1',
          TicketsCols.ticketNumber: 'TKT-COMP-01',
          TicketsCols.bookingId: compBkg,
          TicketsCols.passengerGroupIndex: 1,
          TicketsCols.ownerUserId: 'user_hist',
          TicketsCols.holderName: 'History User',
          TicketsCols.holderMobile: '+8801711000011',
          TicketsCols.originalTicketPriceMinor: 85000,
          TicketsCols.status: 'used',
          TicketsCols.issuedAt: nowMs - 5000,
        });

        // 3. Failed payment booking with zero tickets
        const failBkg = 'bh-fail';
        await db.insert(DbTables.bookings, <String, Object?>{
          BookingsCols.id: failBkg,
          BookingsCols.bookingNumber: 'JN-FAIL-01',
          BookingsCols.userId: 'user_hist',
          BookingsCols.bookingType: 'direct',
          BookingsCols.bookingStatus: 'payment_failed',
          BookingsCols.paymentStatus: 'pending',
          BookingsCols.totalAmountMinor: 65000,
          BookingsCols.createdAt: nowMs - 3000,
          BookingsCols.updatedAt: nowMs - 3000,
        });
        await db.insert(DbTables.demoPayments, <String, Object?>{
          DemoPaymentsCols.id: 'dp-fail-01',
          DemoPaymentsCols.bookingId: failBkg,
          DemoPaymentsCols.idempotencyKey: 'idem-fail-01',
          DemoPaymentsCols.method: 'card',
          DemoPaymentsCols.status: 'failed',
          DemoPaymentsCols.amountMinor: 65000,
          DemoPaymentsCols.createdAt: nowMs - 3000,
        });
        await db.insert(DbTables.bookingLegs, <String, Object?>{
          BookingLegsCols.id: 'bh-fail-l1',
          BookingLegsCols.bookingId: failBkg,
          BookingLegsCols.tripId: leg1Future,
          BookingLegsCols.legOrder: 1,
          BookingLegsCols.demoDelayMinutes: 0,
        });

        // All filter -> sorted createdAt DESC (`JN-CONN-01` -> `JN-FAIL-01` -> `JN-COMP-01`)
        final allBn = (await repository.loadAuthenticatedBookingHistory(
          authenticatedUserId: 'user_hist',
          filter: BookingHistoryFilter.all,
          languageCode: 'bn',
          nowUtcMs: nowMs,
        )).getOrElse(() => throw StateError('Expected Right'));
        expect(allBn.totalBookingCount, 3);
        expect(
          allBn.entries.map((e) => e.bookingNumber).toList(),
          const <String>['JN-CONN-01', 'JN-FAIL-01', 'JN-COMP-01'],
        );

        final connEntry = allBn.entries.first;
        expect(connEntry.legs.length, 2);
        expect(connEntry.coachSummary, 'কোচ ধাপ ১ • কোচ ধাপ ২');
        expect(connEntry.seatSummary, 'L1: C1 • L2: D2');
        expect(connEntry.transferPoint, 'রংপুর');
        expect(connEntry.bufferMinutes, 60);
        expect(connEntry.primaryTicketNumber, 'TKT-CONN-VALID');
        expect(connEntry.category, BookingHistoryCategory.upcoming);
        expect(connEntry.cancellationSummary?.totalRefundAmountMinor, 112500);

        final failEntry = allBn.entries[1];
        expect(failEntry.primaryTicketNumber, isNull);
        expect(failEntry.category, BookingHistoryCategory.otherHistory);
        expect(failEntry.paymentMethod, DemoPaymentMethod.card);
        expect(failEntry.paymentAttemptStatus, DemoPaymentAttemptStatus.failed);
        expect(failEntry.cancellationSummary, isNull);

        // Upcoming filter preserves partially cancelled connecting booking
        final upcomingRes = (await repository.loadAuthenticatedBookingHistory(
          authenticatedUserId: 'user_hist',
          filter: BookingHistoryFilter.upcoming,
          languageCode: 'en',
          nowUtcMs: nowMs,
        )).getOrElse(() => throw StateError('Expected Right'));
        expect(
          upcomingRes.entries.map((e) => e.bookingNumber).toList(),
          const <String>['JN-CONN-01'],
        );

        // Completed filter returns JN-COMP-01 only
        final completedRes = (await repository.loadAuthenticatedBookingHistory(
          authenticatedUserId: 'user_hist',
          filter: BookingHistoryFilter.completed,
          languageCode: 'en',
          nowUtcMs: nowMs,
        )).getOrElse(() => throw StateError('Expected Right'));
        expect(
          completedRes.entries.map((e) => e.bookingNumber).toList(),
          const <String>['JN-COMP-01'],
        );

        // Cancelled filter excludes partial cancellation when valid ticket remains
        final cancelledRes = (await repository.loadAuthenticatedBookingHistory(
          authenticatedUserId: 'user_hist',
          filter: BookingHistoryFilter.cancelled,
          languageCode: 'en',
          nowUtcMs: nowMs,
        )).getOrElse(() => throw StateError('Expected Right'));
        expect(cancelledRes.isEmpty, isTrue);
      },
    );

    test(
      'fails safely on DatabaseException and unknown corrupted SQLite booking status',
      () async {
        final mockDs = _MockTicketsLocalDataSource();
        final repoWithMock = TicketsRepositoryImpl(mockDs, qrTokenService);

        when(
          () => mockDs.loadBookingHistoryForUser(
            authenticatedUserId: 'user_err',
            languageCode: 'en',
          ),
        ).thenThrow(_FakeDatabaseException());

        final dbFail = await repoWithMock.loadAuthenticatedBookingHistory(
          authenticatedUserId: 'user_err',
          filter: BookingHistoryFilter.all,
          languageCode: 'en',
        );
        expect(dbFail.fold((f) => f.type, (_) => null), FailureType.database);

        when(
          () => mockDs.loadBookingHistoryForUser(
            authenticatedUserId: 'user_bad_status',
            languageCode: 'en',
          ),
        ).thenAnswer((_) async {
          BookingHistoryModel.fromRows(
            bookingRow: <String, Object?>{
              BookingsCols.bookingNumber: 'JN-CORRUPT',
              BookingsCols.bookingType: 'direct',
              BookingsCols.bookingStatus: 'corrupted_status',
              BookingsCols.paymentStatus: 'paid',
              BookingsCols.totalAmountMinor: 10000,
              BookingsCols.createdAt: 1797400000000,
            },
            isBookingCreator: true,
            legs: const <BookingHistoryLegModel>[],
            ownedTickets: const <MyTicketModel>[],
          );
          return const <BookingHistoryModel>[];
        });

        final statusFail = await repoWithMock.loadAuthenticatedBookingHistory(
          authenticatedUserId: 'user_bad_status',
          filter: BookingHistoryFilter.all,
          languageCode: 'en',
        );
        expect(
          statusFail.fold((f) => f.type, (_) => null),
          FailureType.unknown,
        );
      },
    );

    test(
      'Ticket Flex filter surfaces pending, approved, rejected, cancelled, declined, and completed SQLite requests without misclassifying incomplete ones or leaking other users records',
      () async {
        await seedUser('user_flex_owner', 'Flex Owner', '+8801711000021');
        await seedUser('user_flex_target', 'Flex Target', '+8801711000022');
        await seedUser('user_flex_other', 'Third User', '+8801711000023');

        final nowUtc = DateTime.utc(2026, 12, 16, 12, 0);
        final nowMs = nowUtc.millisecondsSinceEpoch;
        final futureTrip = await createTrip(
          tripId: 'trip_flex_filter',
          originStopId: 'stop_dac',
          destinationStopId: 'stop_zyl',
          departureAtMs: nowUtc.add(const Duration(hours: 8)).millisecondsSinceEpoch,
          arrivalAtMs: nowUtc.add(const Duration(hours: 13)).millisecondsSinceEpoch,
        );

        Future<void> insertBookingWithOptionalFlex({
          required String suffix,
          required int createdAtOffsetMs,
          String? flexStatus,
          bool completedRevoked = false,
        }) async {
          final bkgId = 'bh-fx-bkg-$suffix';
          final legId = 'bh-fx-leg-$suffix';
          final seatId = 'bh-fx-seat-$suffix';
          final passId = 'bh-fx-pass-$suffix';
          final tktId = 'bh-fx-tkt-$suffix';

          await db.insert(DbTables.bookings, <String, Object?>{
            BookingsCols.id: bkgId,
            BookingsCols.bookingNumber: 'JN-FX-$suffix',
            BookingsCols.userId: 'user_flex_owner',
            BookingsCols.bookingType: 'direct',
            BookingsCols.bookingStatus: 'confirmed',
            BookingsCols.paymentStatus: 'paid',
            BookingsCols.totalAmountMinor: 90000,
            BookingsCols.createdAt: nowMs - createdAtOffsetMs,
            BookingsCols.updatedAt: nowMs - createdAtOffsetMs,
          });
          await db.insert(DbTables.bookingLegs, <String, Object?>{
            BookingLegsCols.id: legId,
            BookingLegsCols.bookingId: bkgId,
            BookingLegsCols.tripId: futureTrip,
            BookingLegsCols.legOrder: 1,
            BookingLegsCols.demoDelayMinutes: 0,
          });
          await db.insert(DbTables.tripSeats, <String, Object?>{
            TripSeatsCols.id: seatId,
            TripSeatsCols.tripId: futureTrip,
            TripSeatsCols.seatNumber: 'F$suffix',
            TripSeatsCols.status: 'booked',
            TripSeatsCols.bookingId: bkgId,
          });
          await db.insert(DbTables.bookingPassengers, <String, Object?>{
            BookingPassengersCols.id: passId,
            BookingPassengersCols.bookingId: bkgId,
            BookingPassengersCols.bookingLegId: legId,
            BookingPassengersCols.tripId: futureTrip,
            BookingPassengersCols.passengerGroupIndex: 1,
            BookingPassengersCols.passengerName: 'Flex Owner',
            BookingPassengersCols.passengerMobile: '+8801711000021',
            BookingPassengersCols.seatId: seatId,
            BookingPassengersCols.seatNumberSnapshot: 'F$suffix',
          });
          await db.insert(DbTables.tickets, <String, Object?>{
            TicketsCols.id: tktId,
            TicketsCols.ticketNumber: 'TKT-FX-$suffix',
            TicketsCols.bookingId: bkgId,
            TicketsCols.passengerGroupIndex: 1,
            TicketsCols.ownerUserId: 'user_flex_owner',
            TicketsCols.holderName: 'Flex Owner',
            TicketsCols.holderMobile: '+8801711000021',
            TicketsCols.originalTicketPriceMinor: 90000,
            TicketsCols.status: completedRevoked ? 'revoked_exchanged' : 'issued',
            TicketsCols.issuedAt: nowMs - createdAtOffsetMs,
          });
          await db.insert(DbTables.ticketLegs, <String, Object?>{
            TicketLegsCols.id: 'bh-fx-tl-$suffix',
            TicketLegsCols.ticketId: tktId,
            TicketLegsCols.bookingId: bkgId,
            TicketLegsCols.bookingLegId: legId,
            TicketLegsCols.legOrder: 1,
            TicketLegsCols.bookingPassengerId: passId,
            TicketLegsCols.passengerGroupIndex: 1,
            TicketLegsCols.boardingStatus: completedRevoked
                ? 'invalidated'
                : 'pending',
          });

          if (flexStatus != null) {
            final reqId = 'ter-fx-secret-$suffix';
            await db.insert(DbTables.ticketExchangeRequests, <String, Object?>{
              TicketExchangeRequestsCols.id: reqId,
              TicketExchangeRequestsCols.ticketId: tktId,
              TicketExchangeRequestsCols.senderUserId: 'user_flex_owner',
              TicketExchangeRequestsCols.receiverUserId: 'user_flex_target',
              TicketExchangeRequestsCols.receiverNameSnapshot:
                  'TARGET_PRIVATE_NAME',
              TicketExchangeRequestsCols.receiverMobileSnapshot:
                  '+8801888777666',
              TicketExchangeRequestsCols.status: flexStatus,
              TicketExchangeRequestsCols.createdAt: nowMs - createdAtOffsetMs,
              TicketExchangeRequestsCols.updatedAt: nowMs - createdAtOffsetMs,
            });
            if (flexStatus == 'completed') {
              await db.insert(DbTables.tickets, <String, Object?>{
                TicketsCols.id: 'bh-fx-new-$suffix',
                TicketsCols.ticketNumber: 'TKT-FX-NEW-$suffix',
                TicketsCols.bookingId: bkgId,
                TicketsCols.passengerGroupIndex: 2,
                TicketsCols.ownerUserId: 'user_flex_target',
                TicketsCols.holderName: 'Flex Target',
                TicketsCols.holderMobile: '+8801711000022',
                TicketsCols.originalTicketPriceMinor: 90000,
                TicketsCols.status: 'issued',
                TicketsCols.issuedAt: nowMs,
              });
              await db.insert(DbTables.ticketExchangeHistory, <String, Object?>{
                TicketExchangeHistoryCols.id: 'teh-fx-$suffix',
                TicketExchangeHistoryCols.requestId: reqId,
                TicketExchangeHistoryCols.oldTicketId: tktId,
                TicketExchangeHistoryCols.newTicketId: 'bh-fx-new-$suffix',
                TicketExchangeHistoryCols.previousOwnerId: 'user_flex_owner',
                TicketExchangeHistoryCols.newOwnerId: 'user_flex_target',
                TicketExchangeHistoryCols.completedAt: nowMs,
              });
            }
          }
        }

        await insertBookingWithOptionalFlex(
          suffix: '1-NONE',
          createdAtOffsetMs: 7000,
        );
        await insertBookingWithOptionalFlex(
          suffix: '2-PEND',
          createdAtOffsetMs: 6000,
          flexStatus: 'pending',
        );
        await insertBookingWithOptionalFlex(
          suffix: '3-APPR',
          createdAtOffsetMs: 5000,
          flexStatus: 'approved',
        );
        await insertBookingWithOptionalFlex(
          suffix: '4-REJ',
          createdAtOffsetMs: 4000,
          flexStatus: 'rejected',
        );
        await insertBookingWithOptionalFlex(
          suffix: '5-CANC',
          createdAtOffsetMs: 3000,
          flexStatus: 'cancelled',
        );
        await insertBookingWithOptionalFlex(
          suffix: '6-DECL',
          createdAtOffsetMs: 2000,
          flexStatus: 'declined',
        );
        await insertBookingWithOptionalFlex(
          suffix: '7-COMP',
          createdAtOffsetMs: 1000,
          flexStatus: 'completed',
          completedRevoked: true,
        );

        final allOwner = (await repository.loadAuthenticatedBookingHistory(
          authenticatedUserId: 'user_flex_owner',
          filter: BookingHistoryFilter.all,
          languageCode: 'en',
          nowUtcMs: nowMs,
        )).getOrElse(() => throw StateError('Expected Right for all'));
        expect(allOwner.totalBookingCount, 7);

        final flexOwner = (await repository.loadAuthenticatedBookingHistory(
          authenticatedUserId: 'user_flex_owner',
          filter: BookingHistoryFilter.ticketFlex,
          languageCode: 'en',
          nowUtcMs: nowMs,
        )).getOrElse(() => throw StateError('Expected Right for ticketFlex'));
        expect(
          flexOwner.entries.map((e) => e.bookingNumber).toList(),
          const <String>[
            'JN-FX-7-COMP',
            'JN-FX-6-DECL',
            'JN-FX-5-CANC',
            'JN-FX-4-REJ',
            'JN-FX-3-APPR',
            'JN-FX-2-PEND',
          ],
        );
        // Only JN-FX-7-COMP receives BookingHistoryCategory.ticketFlex; all
        // pending/approved/rejected/cancelled/declined remain upcoming.
        expect(
          flexOwner.entries.first.category,
          BookingHistoryCategory.ticketFlex,
        );
        for (final entry in flexOwner.entries.skip(1)) {
          expect(entry.category, BookingHistoryCategory.upcoming);
          expect(
            entry.toString(),
            isNot(contains('TARGET_PRIVATE_NAME')),
          );
          expect(entry.toString(), isNot(contains('+8801888777666')));
          expect(entry.toString(), isNot(contains('ter-fx-secret')));
        }

        // Unrelated third user sees zero records.
        final thirdUserRes = (await repository.loadAuthenticatedBookingHistory(
          authenticatedUserId: 'user_flex_other',
          filter: BookingHistoryFilter.ticketFlex,
          languageCode: 'en',
          nowUtcMs: nowMs,
        )).getOrElse(() => throw StateError('Expected Right for third user'));
        expect(thirdUserRes.isEmpty, isTrue);

        // Receiver user sees ONLY completed received booking, NEVER sender's
        // pending/approved/rejected/cancelled/declined requests!
        final targetUserRes = (await repository.loadAuthenticatedBookingHistory(
          authenticatedUserId: 'user_flex_target',
          filter: BookingHistoryFilter.ticketFlex,
          languageCode: 'en',
          nowUtcMs: nowMs,
        )).getOrElse(() => throw StateError('Expected Right for target'));
        expect(
          targetUserRes.entries.map((e) => e.bookingNumber).toList(),
          const <String>['JN-FX-7-COMP'],
        );
      },
    );
  });
}
