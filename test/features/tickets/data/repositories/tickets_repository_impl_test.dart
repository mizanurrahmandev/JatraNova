import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jatra_nova/core/database/app_database.dart';
import 'package:jatra_nova/core/database/db_tables.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/payment/domain/entities/demo_payment_entities.dart';
import 'package:jatra_nova/features/tickets/data/datasources/tickets_local_datasource.dart';
import 'package:jatra_nova/features/tickets/data/models/guest_ticket_model.dart';
import 'package:jatra_nova/features/tickets/data/models/my_ticket_model.dart';
import 'package:jatra_nova/features/tickets/data/repositories/tickets_repository_impl.dart';
import 'package:jatra_nova/features/tickets/domain/entities/e_ticket_entities.dart';
import 'package:jatra_nova/features/tickets/domain/entities/guest_ticket_entities.dart';
import 'package:jatra_nova/features/tickets/domain/entities/my_ticket_entities.dart';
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
    when(
      () => qrTokenService.recoverAndVerify(
        ticketId: any(named: 'ticketId'),
        encryptedToken: any(named: 'encryptedToken'),
        keyVersion: any(named: 'keyVersion'),
        expectedTokenHash: any(named: 'expectedTokenHash'),
      ),
    ).thenAnswer(
      (_) async => const Right<Failure, String>(
        'AbCdEfGhIjKlMnOpQrStUvWxYz0123456789_-AbCdE',
      ),
    );
  });

  tearDown(() async {
    await AppDatabase.resetConfiguration();
  });

  Future<void> insertGuestTicketFixture({
    required String suffix,
    required String ticketNumber,
    required String holderName,
    required String holderMobile,
    String? ownerUserId,
    String ticketStatus = 'issued',
    String qrStatus = 'active',
    String legBoardingStatus = 'pending',
    int seatOffset = 0,
  }) async {
    final seatRows = await db.query(
      DbTables.tripSeats,
      where: "${TripSeatsCols.status} = 'available'",
      limit: 1,
      offset: seatOffset,
    );
    final seatRow = seatRows.first;
    final seatId = seatRow[TripSeatsCols.id]! as String;
    final tripId = seatRow[TripSeatsCols.tripId]! as String;
    final seatNumber = seatRow[TripSeatsCols.seatNumber]! as String;

    final nowMs = DateTime.now().toUtc().millisecondsSinceEpoch;
    final bookingId = 'booking-$suffix';
    final bookingLegId = 'bleg-$suffix';
    final passengerId = 'bpass-$suffix';
    final ticketId = 'ticket-$suffix';
    final ticketLegId = 'tleg-$suffix';

    await db.insert(DbTables.bookings, <String, Object?>{
      BookingsCols.id: bookingId,
      BookingsCols.bookingNumber: 'BKG-$suffix',
      BookingsCols.userId: ownerUserId,
      BookingsCols.bookingType: 'direct',
      BookingsCols.bookingStatus: ticketStatus == 'cancelled'
          ? 'cancelled'
          : 'confirmed',
      BookingsCols.paymentStatus: ticketStatus == 'cancelled'
          ? 'refunded_demo'
          : 'paid',
      BookingsCols.totalAmountMinor: 75000,
      BookingsCols.createdAt: nowMs,
      BookingsCols.updatedAt: nowMs,
    });

    await db.insert(DbTables.bookingLegs, <String, Object?>{
      BookingLegsCols.id: bookingLegId,
      BookingLegsCols.bookingId: bookingId,
      BookingLegsCols.tripId: tripId,
      BookingLegsCols.legOrder: 1,
      BookingLegsCols.demoDelayMinutes: 0,
    });

    await db.insert(DbTables.bookingPassengers, <String, Object?>{
      BookingPassengersCols.id: passengerId,
      BookingPassengersCols.bookingId: bookingId,
      BookingPassengersCols.bookingLegId: bookingLegId,
      BookingPassengersCols.tripId: tripId,
      BookingPassengersCols.savedPassengerId: null,
      BookingPassengersCols.passengerGroupIndex: 1,
      BookingPassengersCols.passengerName: holderName,
      BookingPassengersCols.passengerMobile: holderMobile,
      BookingPassengersCols.passengerEmail: null,
      BookingPassengersCols.seatId: seatId,
      BookingPassengersCols.seatNumberSnapshot: seatNumber,
    });

    await db.insert(DbTables.tickets, <String, Object?>{
      TicketsCols.id: ticketId,
      TicketsCols.ticketNumber: ticketNumber,
      TicketsCols.bookingId: bookingId,
      TicketsCols.passengerGroupIndex: 1,
      TicketsCols.ownerUserId: ownerUserId,
      TicketsCols.holderName: holderName,
      TicketsCols.holderMobile: holderMobile,
      TicketsCols.holderEmail: null,
      TicketsCols.originalTicketPriceMinor: 75000,
      TicketsCols.status: ticketStatus,
      TicketsCols.issuedAt: nowMs,
    });

    await db.insert(DbTables.ticketLegs, <String, Object?>{
      TicketLegsCols.id: ticketLegId,
      TicketLegsCols.ticketId: ticketId,
      TicketLegsCols.bookingId: bookingId,
      TicketLegsCols.bookingLegId: bookingLegId,
      TicketLegsCols.legOrder: 1,
      TicketLegsCols.bookingPassengerId: passengerId,
      TicketLegsCols.passengerGroupIndex: 1,
      TicketLegsCols.boardingStatus: legBoardingStatus,
      TicketLegsCols.validatedAt: null,
      TicketLegsCols.missedAt: null,
      TicketLegsCols.validatedByDemoContext: null,
    });

    await db.insert(DbTables.ticketQrTokens, <String, Object?>{
      TicketQrTokensCols.id: 'qr-$suffix',
      TicketQrTokensCols.ticketId: ticketId,
      TicketQrTokensCols.tokenHash: 'opaque-secret-token-$suffix',
      TicketQrTokensCols.status: qrStatus,
      TicketQrTokensCols.createdAt: nowMs,
      TicketQrTokensCols.revokedAt: qrStatus == 'revoked' ? nowMs : null,
    });
  }

  group('TicketsRepositoryImpl - SQLite integration', () {
    test(
      'finds ticket with matching Ticket Number + normalized Mobile without exposing token_hash',
      () async {
        await insertGuestTicketFixture(
          suffix: '01',
          ticketNumber: 'JTN-2026-0001',
          holderName: 'Tariq Mahmud',
          holderMobile: '01711223344',
        );

        for (final mobileInput in <String>[
          '01711223344',
          '+8801711223344',
          '8801711223344',
        ]) {
          final result = await repository.lookupGuestTicket(
            ticketNumber: '  JTN-2026-0001  ',
            mobileNumber: mobileInput,
            languageCode: 'en',
          );

          final lookup = result.getOrElse(
            () => throw StateError('Expected Right'),
          );
          expect(lookup.status, GuestTicketLookupStatus.found);
          final ticket = lookup.ticket!;
          expect(ticket.ticketNumber, 'JTN-2026-0001');
          expect(ticket.bookingNumber, 'BKG-01');
          expect(ticket.holderName, 'Tariq Mahmud');
          expect(ticket.holderMobile, '01711223344');
          expect(ticket.ticketStatus, TicketStatus.issued);
          expect(ticket.hasActiveQrToken, isTrue);
          expect(ticket.legs.length, 1);
          expect(ticket.legs.first.busName, isNotEmpty);
          expect(ticket.legs.first.operatorName, isNotEmpty);
          expect(ticket.toString(), isNot(contains('opaque-secret-token-01')));
        }
      },
    );

    test(
      'returns notFound on wrong mobile, wrong ticket number, or mismatched pair across tickets',
      () async {
        await insertGuestTicketFixture(
          suffix: 'a',
          ticketNumber: 'JTN-TICKET-A',
          holderName: 'Passenger A',
          holderMobile: '01711111111',
          seatOffset: 0,
        );
        await insertGuestTicketFixture(
          suffix: 'b',
          ticketNumber: 'JTN-TICKET-B',
          holderName: 'Passenger B',
          holderMobile: '01822222222',
          seatOffset: 1,
        );

        final wrongMobile = await repository.lookupGuestTicket(
          ticketNumber: 'JTN-TICKET-A',
          mobileNumber: '01999999999',
          languageCode: 'en',
        );
        final wrongTicket = await repository.lookupGuestTicket(
          ticketNumber: 'JTN-UNKNOWN',
          mobileNumber: '01711111111',
          languageCode: 'en',
        );
        final swappedPair = await repository.lookupGuestTicket(
          ticketNumber: 'JTN-TICKET-A',
          mobileNumber: '01822222222',
          languageCode: 'en',
        );

        expect(
          wrongMobile.fold((_) => null, (r) => r),
          const GuestTicketLookupResult.notFound(),
        );
        expect(
          wrongTicket.fold((_) => null, (r) => r),
          const GuestTicketLookupResult.notFound(),
        );
        expect(
          swappedPair.fold((_) => null, (r) => r),
          const GuestTicketLookupResult.notFound(),
        );
      },
    );

    test(
      'R-04 Option A: revoked_exchanged returns neutral revoked status with zero holder PII or QR',
      () async {
        await insertGuestTicketFixture(
          suffix: 'revoked',
          ticketNumber: 'JTN-EXCH-100',
          holderName: 'New Receiver Secret Name',
          holderMobile: '01755555555',
          ticketStatus: 'revoked_exchanged',
          qrStatus: 'revoked',
          legBoardingStatus: 'invalidated',
        );

        final result = await repository.lookupGuestTicket(
          ticketNumber: 'JTN-EXCH-100',
          mobileNumber: '+8801755555555',
          languageCode: 'en',
        );

        final lookup = result.getOrElse(
          () => throw StateError('Expected Right'),
        );
        expect(lookup.status, GuestTicketLookupStatus.revokedExchanged);
        expect(lookup.ticket, isNull);
        expect(lookup.toString(), isNot(contains('New Receiver Secret Name')));
      },
    );

    test(
      'cancelled ticket reports cancelled status with hasActiveQrToken false and lookup is read-only',
      () async {
        await insertGuestTicketFixture(
          suffix: 'cancelled',
          ticketNumber: 'JTN-CANC-200',
          holderName: 'Cancelled Holder',
          holderMobile: '01611223344',
          ticketStatus: 'cancelled',
          qrStatus: 'revoked',
          legBoardingStatus: 'cancelled',
        );

        final beforeCount = (await db.query(DbTables.tickets)).length;

        final result = await repository.lookupGuestTicket(
          ticketNumber: 'JTN-CANC-200',
          mobileNumber: '01611223344',
          languageCode: 'bn',
        );

        final afterCount = (await db.query(DbTables.tickets)).length;
        expect(afterCount, beforeCount);

        final lookup = result.getOrElse(
          () => throw StateError('Expected Right'),
        );
        expect(lookup.status, GuestTicketLookupStatus.found);
        expect(lookup.ticket?.ticketStatus, TicketStatus.cancelled);
        expect(lookup.ticket?.hasActiveQrToken, isFalse);
      },
    );

    test(
      'invalid mobile does not query data source and DatabaseException maps to FailureType.database',
      () async {
        final mockDs = _MockTicketsLocalDataSource();
        final repoWithMock = TicketsRepositoryImpl(mockDs, qrTokenService);

        final invalidResult = await repoWithMock.lookupGuestTicket(
          ticketNumber: 'JTN-2026-0001',
          mobileNumber: '01100000000',
          languageCode: 'en',
        );
        expect(
          invalidResult.fold((f) => f.type, (_) => null),
          FailureType.validation,
        );
        verifyNever(
          () => mockDs.lookupTicketByNumberAndMobile(
            ticketNumber: any(named: 'ticketNumber'),
            normalizedMobile: any(named: 'normalizedMobile'),
            languageCode: any(named: 'languageCode'),
          ),
        );

        when(
          () => mockDs.lookupTicketByNumberAndMobile(
            ticketNumber: any(named: 'ticketNumber'),
            normalizedMobile: any(named: 'normalizedMobile'),
            languageCode: any(named: 'languageCode'),
          ),
        ).thenThrow(_FakeDatabaseException());

        final dbFailureResult = await repoWithMock.lookupGuestTicket(
          ticketNumber: 'JTN-2026-0001',
          mobileNumber: '01711223344',
          languageCode: 'en',
        );
        expect(
          dbFailureResult.fold((f) => f.type, (_) => null),
          FailureType.database,
        );
      },
    );

    test(
      'loadETicket enforces authenticated ownership, guest mobile match, QR recovery without generation, and invalid status rules',
      () async {
        // Seed authenticated user and encrypted QR record cleanly.
        final nowMs = DateTime.utc(2026, 12, 16, 10, 0).millisecondsSinceEpoch;
        await db.insert(DbTables.users, <String, Object?>{
          UsersCols.id: 'owner_user_1',
          UsersCols.fullName: 'Owner One',
          UsersCols.mobile: '+8801711111111',
          UsersCols.email: 'owner1@example.com',
          UsersCols.credentialHash: 'h',
          UsersCols.avatarKey: 'initials',
          UsersCols.createdAt: nowMs,
          UsersCols.updatedAt: nowMs,
        });

        await insertGuestTicketFixture(
          suffix: 'auth1',
          ticketNumber: 'TKT-AUTH-1',
          holderName: 'Owner One',
          holderMobile: '+8801711111111',
          ownerUserId: 'owner_user_1',
          ticketStatus: 'issued',
          qrStatus: 'active',
        );
        await db.update(
          DbTables.ticketQrTokens,
          <String, Object?>{
            TicketQrTokensCols.encryptedToken: 'enc_blob_1',
            TicketQrTokensCols.keyVersion: 1,
          },
          where: '${TicketQrTokensCols.ticketId} = ?',
          whereArgs: const <Object?>['ticket-auth1'],
        );

        // 1. Authenticated owner succeeds and recovers valid QR without generating a new token.
        final ownerRes = await repository.loadETicket(
          ticketNumber: 'TKT-AUTH-1',
          authenticatedUserId: 'owner_user_1',
          languageCode: 'en',
        );
        final ownerLoad = ownerRes.getOrElse(() => throw StateError('Expected Right'));
        expect(ownerLoad.status, ETicketLoadStatus.found);
        expect(ownerLoad.ticket?.qrState, ETicketQrState.valid);
        expect(ownerLoad.ticket?.qrMatrix, isNotNull);
        verifyNever(() => qrTokenService.generateAndEncrypt(ticketId: any(named: 'ticketId')));

        // 2. Different authenticated user is denied access.
        final otherUserRes = await repository.loadETicket(
          ticketNumber: 'TKT-AUTH-1',
          authenticatedUserId: 'other_user_2',
          languageCode: 'en',
        );
        expect(
          otherUserRes.getOrElse(() => throw StateError('Expected Right')).status,
          ETicketLoadStatus.accessDenied,
        );

        // 3. Guest omitting mobile is denied; wrong mobile returns notFound without leaking existence.
        final missingGuestMobile = await repository.loadETicket(
          ticketNumber: 'TKT-AUTH-1',
          guestMobile: null,
          languageCode: 'en',
        );
        expect(
          missingGuestMobile.getOrElse(() => throw StateError('Expected Right')).status,
          ETicketLoadStatus.accessDenied,
        );
        final wrongGuestMobile = await repository.loadETicket(
          ticketNumber: 'TKT-AUTH-1',
          guestMobile: '01799999999',
          languageCode: 'en',
        );
        expect(
          wrongGuestMobile.getOrElse(() => throw StateError('Expected Right')).status,
          ETicketLoadStatus.notFound,
        );

        // 4. Decryption failure never generates a fallback QR token.
        when(
          () => qrTokenService.recoverAndVerify(
            ticketId: any(named: 'ticketId'),
            encryptedToken: any(named: 'encryptedToken'),
            keyVersion: any(named: 'keyVersion'),
            expectedTokenHash: any(named: 'expectedTokenHash'),
          ),
        ).thenAnswer(
          (_) async => const Left<Failure, String>(
            Failure(type: FailureType.database, code: 'qr_decrypt_failed'),
          ),
        );
        final decryptFailRes = await repository.loadETicket(
          ticketNumber: 'TKT-AUTH-1',
          authenticatedUserId: 'owner_user_1',
          languageCode: 'en',
        );
        final decryptFailTicket =
            decryptFailRes.getOrElse(() => throw StateError('Expected Right')).ticket!;
        expect(decryptFailTicket.qrState, ETicketQrState.decryptionFailed);
        expect(decryptFailTicket.qrMatrix, isNull);
        verifyNever(() => qrTokenService.generateAndEncrypt(ticketId: any(named: 'ticketId')));

        // 5. Cancelled ticket cannot show active QR even if token row exists.
        await db.update(
          DbTables.tickets,
          <String, Object?>{TicketsCols.status: 'cancelled'},
          where: '${TicketsCols.id} = ?',
          whereArgs: const <Object?>['ticket-auth1'],
        );
        final cancelledRes = await repository.loadETicket(
          ticketNumber: 'TKT-AUTH-1',
          authenticatedUserId: 'owner_user_1',
          languageCode: 'en',
        );
        final cancelledTicket =
            cancelledRes.getOrElse(() => throw StateError('Expected Right')).ticket!;
        expect(cancelledTicket.ticketStatus, TicketStatus.cancelled);
        expect(cancelledTicket.qrState, ETicketQrState.notEligibleStatus);
        expect(cancelledTicket.qrMatrix, isNull);
      },
    );
  });

  group('TicketsRepositoryImpl - Authenticated My Tickets (Phase 2.5 Step 2.1)', () {
    Future<void> seedUser(String id, String name, String mobile) async {
      final nowMs = DateTime.utc(2026, 12, 16, 8, 0).millisecondsSinceEpoch;
      await db.insert(DbTables.users, <String, Object?>{
        UsersCols.id: id,
        UsersCols.fullName: name,
        UsersCols.mobile: mobile,
        UsersCols.email: '$id@example.com',
        UsersCols.credentialHash: 'salt:hash',
        UsersCols.avatarKey: 'initials',
        UsersCols.createdAt: nowMs,
        UsersCols.updatedAt: nowMs,
      });
    }

    Future<String> createCustomTrip({
      required String tripId,
      required String originStopId,
      required String destinationStopId,
      required int departureAtMs,
      required int arrivalAtMs,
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
        TripsCols.operatorId: 'op_demo_jatranova',
        TripsCols.routeId: routeId,
        TripsCols.originStopId: originStopId,
        TripsCols.destinationStopId: destinationStopId,
        TripsCols.busNameEn: 'Express $tripId',
        TripsCols.busNameBn: 'এক্সপ্রেস $tripId',
        TripsCols.busType: 'ac_business',
        TripsCols.departureAt: departureAtMs,
        TripsCols.arrivalAt: arrivalAtMs,
        TripsCols.fareMinor: 90000,
        TripsCols.totalSeats: 4,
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

    Future<void> insertOwnedTicket({
      required String suffix,
      required String ticketNumber,
      String? ownerUserId,
      required String trip1Id,
      String? trip2Id,
      required String seat1Number,
      String? seat2Number,
      String ticketStatus = 'issued',
      String bookingStatus = 'confirmed',
      String leg1Status = 'pending',
      String? leg2Status,
      String qrStatus = 'active',
      required int issuedAtMs,
      String? holderEmail,
      String? transferPointEn,
      String? transferPointBn,
      int? bufferMinutes,
    }) async {
      final bookingId = 'my-bkg-$suffix';
      final isConnecting = trip2Id != null;
      await db.insert(DbTables.bookings, <String, Object?>{
        BookingsCols.id: bookingId,
        BookingsCols.bookingNumber: 'JN-$suffix',
        BookingsCols.userId: ownerUserId,
        BookingsCols.bookingType: isConnecting ? 'connecting' : 'direct',
        BookingsCols.bookingStatus: bookingStatus,
        BookingsCols.paymentStatus: bookingStatus == 'cancelled'
            ? 'refunded_demo'
            : 'paid',
        BookingsCols.totalAmountMinor: isConnecting ? 180000 : 90000,
        BookingsCols.createdAt: issuedAtMs,
        BookingsCols.updatedAt: issuedAtMs,
      });

      final seat1Id = 'seat-$suffix-1';
      await db.insert(DbTables.tripSeats, <String, Object?>{
        TripSeatsCols.id: seat1Id,
        TripSeatsCols.tripId: trip1Id,
        TripSeatsCols.seatNumber: seat1Number,
        TripSeatsCols.status: 'booked',
        TripSeatsCols.bookingId: bookingId,
      });
      final bLeg1Id = 'bleg-$suffix-1';
      await db.insert(DbTables.bookingLegs, <String, Object?>{
        BookingLegsCols.id: bLeg1Id,
        BookingLegsCols.bookingId: bookingId,
        BookingLegsCols.tripId: trip1Id,
        BookingLegsCols.legOrder: 1,
        BookingLegsCols.transferPointEn: transferPointEn,
        BookingLegsCols.transferPointBn: transferPointBn,
        BookingLegsCols.bufferMinutes: bufferMinutes,
        BookingLegsCols.demoDelayMinutes: 0,
      });
      final bPass1Id = 'bpass-$suffix-1';
      await db.insert(DbTables.bookingPassengers, <String, Object?>{
        BookingPassengersCols.id: bPass1Id,
        BookingPassengersCols.bookingId: bookingId,
        BookingPassengersCols.bookingLegId: bLeg1Id,
        BookingPassengersCols.tripId: trip1Id,
        BookingPassengersCols.savedPassengerId: null,
        BookingPassengersCols.passengerGroupIndex: 1,
        BookingPassengersCols.passengerName: 'Passenger $suffix',
        BookingPassengersCols.passengerMobile: '01711000001',
        BookingPassengersCols.passengerEmail: holderEmail,
        BookingPassengersCols.seatId: seat1Id,
        BookingPassengersCols.seatNumberSnapshot: seat1Number,
      });

      final ticketId = 'my-tkt-$suffix';
      await db.insert(DbTables.tickets, <String, Object?>{
        TicketsCols.id: ticketId,
        TicketsCols.ticketNumber: ticketNumber,
        TicketsCols.bookingId: bookingId,
        TicketsCols.passengerGroupIndex: 1,
        TicketsCols.ownerUserId: ownerUserId,
        TicketsCols.holderName: 'Holder $suffix',
        TicketsCols.holderMobile: '01711000001',
        TicketsCols.holderEmail: holderEmail,
        TicketsCols.originalTicketPriceMinor: isConnecting ? 180000 : 90000,
        TicketsCols.status: ticketStatus,
        TicketsCols.issuedAt: issuedAtMs,
      });

      await db.insert(DbTables.ticketLegs, <String, Object?>{
        TicketLegsCols.id: 'tleg-$suffix-1',
        TicketLegsCols.ticketId: ticketId,
        TicketLegsCols.bookingId: bookingId,
        TicketLegsCols.bookingLegId: bLeg1Id,
        TicketLegsCols.legOrder: 1,
        TicketLegsCols.bookingPassengerId: bPass1Id,
        TicketLegsCols.passengerGroupIndex: 1,
        TicketLegsCols.boardingStatus: leg1Status,
        TicketLegsCols.validatedAt: leg1Status == 'boarded' ? issuedAtMs : null,
        TicketLegsCols.missedAt: leg1Status == 'missed' ? issuedAtMs : null,
      });

      if (isConnecting) {
        final seat2Id = 'seat-$suffix-2';
        await db.insert(DbTables.tripSeats, <String, Object?>{
          TripSeatsCols.id: seat2Id,
          TripSeatsCols.tripId: trip2Id,
          TripSeatsCols.seatNumber: seat2Number ?? 'B3',
          TripSeatsCols.status: 'booked',
          TripSeatsCols.bookingId: bookingId,
        });
        final bLeg2Id = 'bleg-$suffix-2';
        await db.insert(DbTables.bookingLegs, <String, Object?>{
          BookingLegsCols.id: bLeg2Id,
          BookingLegsCols.bookingId: bookingId,
          BookingLegsCols.tripId: trip2Id,
          BookingLegsCols.legOrder: 2,
          BookingLegsCols.transferPointEn: transferPointEn,
          BookingLegsCols.transferPointBn: transferPointBn,
          BookingLegsCols.bufferMinutes: bufferMinutes,
          BookingLegsCols.demoDelayMinutes: 0,
        });
        final bPass2Id = 'bpass-$suffix-2';
        await db.insert(DbTables.bookingPassengers, <String, Object?>{
          BookingPassengersCols.id: bPass2Id,
          BookingPassengersCols.bookingId: bookingId,
          BookingPassengersCols.bookingLegId: bLeg2Id,
          BookingPassengersCols.tripId: trip2Id,
          BookingPassengersCols.savedPassengerId: null,
          BookingPassengersCols.passengerGroupIndex: 1,
          BookingPassengersCols.passengerName: 'Passenger $suffix',
          BookingPassengersCols.passengerMobile: '01711000001',
          BookingPassengersCols.passengerEmail: holderEmail,
          BookingPassengersCols.seatId: seat2Id,
          BookingPassengersCols.seatNumberSnapshot: seat2Number ?? 'B3',
        });
        await db.insert(DbTables.ticketLegs, <String, Object?>{
          TicketLegsCols.id: 'tleg-$suffix-2',
          TicketLegsCols.ticketId: ticketId,
          TicketLegsCols.bookingId: bookingId,
          TicketLegsCols.bookingLegId: bLeg2Id,
          TicketLegsCols.legOrder: 2,
          TicketLegsCols.bookingPassengerId: bPass2Id,
          TicketLegsCols.passengerGroupIndex: 1,
          TicketLegsCols.boardingStatus: leg2Status ?? 'pending',
          TicketLegsCols.validatedAt:
              (leg2Status ?? 'pending') == 'boarded' ? issuedAtMs : null,
          TicketLegsCols.missedAt:
              (leg2Status ?? 'pending') == 'missed' ? issuedAtMs : null,
        });
      }

      await db.insert(DbTables.ticketQrTokens, <String, Object?>{
        TicketQrTokensCols.id: 'qr-$suffix',
        TicketQrTokensCols.ticketId: ticketId,
        TicketQrTokensCols.tokenHash: 'secret-token-hash-$suffix',
        TicketQrTokensCols.encryptedToken: 'secret-enc-blob-$suffix',
        TicketQrTokensCols.keyVersion: 1,
        TicketQrTokensCols.status: qrStatus,
        TicketQrTokensCols.createdAt: issuedAtMs,
        TicketQrTokensCols.revokedAt: qrStatus == 'revoked' ? issuedAtMs : null,
      });
    }

    test(
      'enforces strict owner_user_id isolation, excludes guest tickets, handles empty user, and blocks blank userId',
      () async {
        await seedUser('user_a', 'User A', '+8801711000011');
        await seedUser('user_b', 'User B', '+8801711000022');
        await seedUser('user_empty', 'User Empty', '+8801711000033');

        final nowUtc = DateTime.utc(2026, 12, 16, 12, 0);
        final nowMs = nowUtc.millisecondsSinceEpoch;

        final futureTrip = await createCustomTrip(
          tripId: 'trip_iso_1',
          originStopId: 'stop_dac',
          destinationStopId: 'stop_cgp',
          departureAtMs: nowUtc.add(const Duration(hours: 6)).millisecondsSinceEpoch,
          arrivalAtMs: nowUtc.add(const Duration(hours: 11)).millisecondsSinceEpoch,
        );

        await insertOwnedTicket(
          suffix: 'iso-a',
          ticketNumber: 'TKT-USER-A',
          ownerUserId: 'user_a',
          trip1Id: futureTrip,
          seat1Number: 'A1',
          issuedAtMs: nowMs,
        );
        await insertOwnedTicket(
          suffix: 'iso-b',
          ticketNumber: 'TKT-USER-B',
          ownerUserId: 'user_b',
          trip1Id: futureTrip,
          seat1Number: 'A2',
          issuedAtMs: nowMs,
        );
        await insertOwnedTicket(
          suffix: 'iso-guest',
          ticketNumber: 'TKT-GUEST-ONLY',
          ownerUserId: null,
          trip1Id: futureTrip,
          seat1Number: 'A3',
          issuedAtMs: nowMs,
        );

        final resA = (await repository.loadAuthenticatedTickets(
          authenticatedUserId: 'user_a',
          filter: MyTicketsFilter.upcoming,
          languageCode: 'en',
          nowUtcMs: nowMs,
        )).getOrElse(() => throw StateError('Expected Right for A'));
        expect(resA.totalOwnedCount, 1);
        expect(resA.tickets.map((e) => e.ticketNumber).toList(), <String>['TKT-USER-A']);
        expect(resA.tickets.first.toString(), isNot(contains('secret-token-hash-iso-a')));
        expect(resA.tickets.first.toString(), isNot(contains('secret-enc-blob-iso-a')));
        expect(resA.tickets.first.toString(), isNot(contains('my-tkt-iso-a')));

        final resB = (await repository.loadAuthenticatedTickets(
          authenticatedUserId: 'user_b',
          filter: MyTicketsFilter.upcoming,
          languageCode: 'en',
          nowUtcMs: nowMs,
        )).getOrElse(() => throw StateError('Expected Right for B'));
        expect(resB.totalOwnedCount, 1);
        expect(resB.tickets.map((e) => e.ticketNumber).toList(), <String>['TKT-USER-B']);

        final resEmpty = (await repository.loadAuthenticatedTickets(
          authenticatedUserId: 'user_empty',
          filter: MyTicketsFilter.upcoming,
          languageCode: 'en',
          nowUtcMs: nowMs,
        )).getOrElse(() => throw StateError('Expected Right for empty user'));
        expect(resEmpty.isEmpty, isTrue);
        expect(resEmpty.hasAnyOwnedTickets, isFalse);
        expect(resEmpty.totalOwnedCount, 0);

        final blankRes = await repository.loadAuthenticatedTickets(
          authenticatedUserId: '   ',
          filter: MyTicketsFilter.upcoming,
          languageCode: 'en',
          nowUtcMs: nowMs,
        );
        expect(
          blankRes.fold((f) => f.type, (_) => null),
          FailureType.unauthorized,
        );
      },
    );

    test(
      'classifies Upcoming, Completed, and History accurately across direct/connecting, overdue issued, partiallyUsed, cancelled, expired, invalidated, and Ticket Flex revoked tickets',
      () async {
        await seedUser('user_cls', 'Classifier User', '+8801711000044');
        final nowUtc = DateTime.utc(2026, 12, 16, 12, 0);
        final nowMs = nowUtc.millisecondsSinceEpoch;

        final futureLeg1 = await createCustomTrip(
          tripId: 'trip_cls_f1',
          originStopId: 'stop_dac',
          destinationStopId: 'stop_rnp',
          departureAtMs: nowUtc.add(const Duration(hours: 2)).millisecondsSinceEpoch,
          arrivalAtMs: nowUtc.add(const Duration(hours: 7)).millisecondsSinceEpoch,
        );
        final futureLeg2 = await createCustomTrip(
          tripId: 'trip_cls_f2',
          originStopId: 'stop_rnp',
          destinationStopId: 'stop_bgr',
          departureAtMs: nowUtc.add(const Duration(hours: 8)).millisecondsSinceEpoch,
          arrivalAtMs: nowUtc.add(const Duration(hours: 10)).millisecondsSinceEpoch,
        );
        final pastTrip = await createCustomTrip(
          tripId: 'trip_cls_past',
          originStopId: 'stop_dac',
          destinationStopId: 'stop_zyl',
          departureAtMs: nowUtc.subtract(const Duration(hours: 12)).millisecondsSinceEpoch,
          arrivalAtMs: nowUtc.subtract(const Duration(hours: 6)).millisecondsSinceEpoch,
        );

        // 1. Direct Upcoming (no email, no transfer optional fields)
        await insertOwnedTicket(
          suffix: 'up-dir',
          ticketNumber: 'TKT-UP-DIRECT',
          ownerUserId: 'user_cls',
          trip1Id: futureLeg1,
          seat1Number: 'A1',
          issuedAtMs: nowMs - 5000,
          holderEmail: null,
        );

        // 2. Connecting Upcoming (Leg 1 boarded, Leg 2 pending in future, distinct seats)
        await insertOwnedTicket(
          suffix: 'up-conn',
          ticketNumber: 'TKT-UP-CONN',
          ownerUserId: 'user_cls',
          trip1Id: futureLeg1,
          trip2Id: futureLeg2,
          seat1Number: 'C1',
          seat2Number: 'D4',
          leg1Status: 'boarded',
          leg2Status: 'pending',
          bookingStatus: 'partially_cancelled',
          issuedAtMs: nowMs - 4000,
          transferPointEn: 'Rangpur',
          transferPointBn: 'রংপুর',
          bufferMinutes: 60,
        );

        // 3. Past-arrival unboarded `issued` -> History (NOT Upcoming, NOT Completed)
        await insertOwnedTicket(
          suffix: 'past-issued',
          ticketNumber: 'TKT-PAST-ISSUED',
          ownerUserId: 'user_cls',
          trip1Id: pastTrip,
          seat1Number: 'A2',
          ticketStatus: 'issued',
          leg1Status: 'pending',
          issuedAtMs: nowMs - 30000,
        );

        // 4. Completed (`used`)
        await insertOwnedTicket(
          suffix: 'used',
          ticketNumber: 'TKT-USED',
          ownerUserId: 'user_cls',
          trip1Id: pastTrip,
          seat1Number: 'A3',
          ticketStatus: 'used',
          leg1Status: 'boarded',
          qrStatus: 'revoked',
          issuedAtMs: nowMs - 20000,
        );

        // 5. Completed (`partially_used` connecting)
        await insertOwnedTicket(
          suffix: 'part-used',
          ticketNumber: 'TKT-PART-USED',
          ownerUserId: 'user_cls',
          trip1Id: pastTrip,
          trip2Id: futureLeg2,
          seat1Number: 'B1',
          seat2Number: 'B2',
          ticketStatus: 'partially_used',
          leg1Status: 'boarded',
          leg2Status: 'missed',
          qrStatus: 'revoked',
          issuedAtMs: nowMs - 15000,
          transferPointEn: 'Rangpur',
          transferPointBn: 'রংপুর',
          bufferMinutes: 45,
        );

        // 6. History: cancelled, expired, invalidated, revoked_exchanged (Ticket Flex)
        await insertOwnedTicket(
          suffix: 'canc',
          ticketNumber: 'TKT-CANCELLED',
          ownerUserId: 'user_cls',
          trip1Id: futureLeg1,
          seat1Number: 'B3',
          ticketStatus: 'cancelled',
          bookingStatus: 'cancelled',
          leg1Status: 'cancelled',
          qrStatus: 'revoked',
          issuedAtMs: nowMs - 10000,
        );
        await insertOwnedTicket(
          suffix: 'exp',
          ticketNumber: 'TKT-EXPIRED',
          ownerUserId: 'user_cls',
          trip1Id: pastTrip,
          seat1Number: 'B4',
          ticketStatus: 'expired',
          leg1Status: 'missed',
          qrStatus: 'revoked',
          issuedAtMs: nowMs - 9000,
        );
        await insertOwnedTicket(
          suffix: 'inv',
          ticketNumber: 'TKT-INVALIDATED',
          ownerUserId: 'user_cls',
          trip1Id: futureLeg1,
          seat1Number: 'C2',
          ticketStatus: 'invalidated',
          leg1Status: 'invalidated',
          qrStatus: 'revoked',
          issuedAtMs: nowMs - 8000,
        );
        await insertOwnedTicket(
          suffix: 'flex-rev',
          ticketNumber: 'TKT-FLEX-REVOKED',
          ownerUserId: 'user_cls',
          trip1Id: futureLeg1,
          seat1Number: 'C3',
          ticketStatus: 'revoked_exchanged',
          leg1Status: 'invalidated',
          qrStatus: 'active', // even if stale active QR row exists, must NEVER expose active QR!
          issuedAtMs: nowMs - 7000,
        );

        final upRes = (await repository.loadAuthenticatedTickets(
          authenticatedUserId: 'user_cls',
          filter: MyTicketsFilter.upcoming,
          languageCode: 'bn',
          nowUtcMs: nowMs,
        )).getOrElse(() => throw StateError('Expected upcoming'));

        expect(upRes.totalOwnedCount, 9);
        expect(
          upRes.tickets.map((e) => e.ticketNumber).toList(),
          <String>['TKT-UP-CONN', 'TKT-UP-DIRECT'],
        );
        final conn = upRes.tickets.first;
        expect(conn.isConnecting, isTrue);
        expect(conn.legs.length, 2);
        expect(conn.legs[0].legOrder, 1);
        expect(conn.legs[0].seatNumber, 'C1');
        expect(conn.legs[0].boardingStatus, TicketLegBoardingStatus.boarded);
        expect(conn.legs[1].legOrder, 2);
        expect(conn.legs[1].seatNumber, 'D4');
        expect(conn.legs[1].boardingStatus, TicketLegBoardingStatus.pending);
        expect(conn.legs[0].transferPoint, 'রংপুর');
        expect(conn.legs[0].bufferMinutes, 60);
        expect(conn.seatNumbersSummary, 'C1, D4');
        expect(conn.hasActiveQr, isTrue);
        expect(upRes.tickets.last.hasActiveQr, isTrue);
        expect(upRes.tickets.last.holderEmail, isNull);

        final compRes = (await repository.loadAuthenticatedTickets(
          authenticatedUserId: 'user_cls',
          filter: MyTicketsFilter.completed,
          languageCode: 'en',
          nowUtcMs: nowMs,
        )).getOrElse(() => throw StateError('Expected completed'));
        expect(
          compRes.tickets.map((e) => e.ticketNumber).toList(),
          <String>['TKT-PART-USED', 'TKT-USED'],
        );
        expect(compRes.tickets.every((t) => !t.hasActiveQr), isTrue);

        final histRes = (await repository.loadAuthenticatedTickets(
          authenticatedUserId: 'user_cls',
          filter: MyTicketsFilter.history,
          languageCode: 'en',
          nowUtcMs: nowMs,
        )).getOrElse(() => throw StateError('Expected history'));
        expect(
          histRes.tickets.map((e) => e.ticketNumber).toList(),
          <String>[
            'TKT-FLEX-REVOKED',
            'TKT-INVALIDATED',
            'TKT-EXPIRED',
            'TKT-CANCELLED',
            'TKT-PART-USED',
            'TKT-USED',
            'TKT-PAST-ISSUED',
          ],
        );
        final flexRevoked = histRes.tickets.first;
        expect(flexRevoked.isRevokedFromTicketFlex, isTrue);
        expect(flexRevoked.hasActiveQr, isFalse);
      },
    );

    test(
      'fails safely on unknown/corrupted DB statuses and DatabaseException without misclassifying',
      () async {
        final mockDs = _MockTicketsLocalDataSource();
        final repoWithMock = TicketsRepositoryImpl(mockDs, qrTokenService);

        when(
          () => mockDs.loadTicketsForOwner(
            authenticatedUserId: 'user_err',
            languageCode: 'en',
          ),
        ).thenThrow(_FakeDatabaseException());

        final dbFail = await repoWithMock.loadAuthenticatedTickets(
          authenticatedUserId: 'user_err',
          filter: MyTicketsFilter.upcoming,
          languageCode: 'en',
        );
        expect(
          dbFail.fold((f) => f.type, (_) => null),
          FailureType.database,
        );

        when(
          () => mockDs.loadTicketsForOwner(
            authenticatedUserId: 'user_corrupt',
            languageCode: 'en',
          ),
        ).thenAnswer((_) async {
          MyTicketModel.fromMap(
            <String, Object?>{
              TicketsCols.ticketNumber: 'TKT-BAD',
              BookingsCols.bookingNumber: 'JN-BAD',
              TicketsCols.passengerGroupIndex: 1,
              BookingsCols.bookingType: 'direct',
              BookingsCols.bookingStatus: 'confirmed',
              TicketsCols.status: 'unknown_corrupted_status',
              TicketsCols.holderName: 'Bad',
              TicketsCols.holderMobile: '01711000001',
              TicketsCols.originalTicketPriceMinor: 10000,
              TicketsCols.issuedAt: 1797400000000,
            },
            hasActiveQrRow: false,
            legs: const <GuestTicketLegModel>[],
          );
          return const <MyTicketModel>[];
        });

        final corruptFail = await repoWithMock.loadAuthenticatedTickets(
          authenticatedUserId: 'user_corrupt',
          filter: MyTicketsFilter.upcoming,
          languageCode: 'en',
        );
        expect(
          corruptFail.fold((f) => f.type, (_) => null),
          FailureType.unknown,
        );
      },
    );
  });

  group(
    'TicketsRepositoryImpl - Partial Cancellation QR Consistency (Phase 2.5 Step 2.2)',
    () {
      test(
        'keeps My Tickets, Guest Lookup, and E-Ticket Viewer aligned for confirmed and partially cancelled bookings',
        () async {
          final nowUtc = DateTime.utc(2026, 12, 16, 12, 0);
          final nowMs = nowUtc.millisecondsSinceEpoch;

          await db.insert(DbTables.users, <String, Object?>{
            UsersCols.id: 'user_pc_owner',
            UsersCols.fullName: 'Owner PC',
            UsersCols.mobile: '+8801711888999',
            UsersCols.email: 'pc_owner@example.com',
            UsersCols.credentialHash: 'h',
            UsersCols.avatarKey: 'initials',
            UsersCols.createdAt: nowMs,
            UsersCols.updatedAt: nowMs,
          });
          await db.insert(DbTables.users, <String, Object?>{
            UsersCols.id: 'user_pc_other',
            UsersCols.fullName: 'Other PC',
            UsersCols.mobile: '+8801711888000',
            UsersCols.email: 'pc_other@example.com',
            UsersCols.credentialHash: 'h',
            UsersCols.avatarKey: 'initials',
            UsersCols.createdAt: nowMs,
            UsersCols.updatedAt: nowMs,
          });

          // Create future trip for consistent upcoming classification.
          final tripId = 'trip_pc_future';
          await db.insert(DbTables.trips, <String, Object?>{
            TripsCols.id: tripId,
            TripsCols.operatorId: 'op_demo_jatranova',
            TripsCols.routeId: 'route_dac_cgp',
            TripsCols.originStopId: 'stop_dac',
            TripsCols.destinationStopId: 'stop_cgp',
            TripsCols.busNameEn: 'Demo Express PC',
            TripsCols.busNameBn: 'ডেমো এক্সপ্রেস পিসি',
            TripsCols.busType: 'ac_business',
            TripsCols.departureAt:
                nowUtc.add(const Duration(hours: 10)).millisecondsSinceEpoch,
            TripsCols.arrivalAt:
                nowUtc.add(const Duration(hours: 16)).millisecondsSinceEpoch,
            TripsCols.fareMinor: 110000,
            TripsCols.totalSeats: 16,
            TripsCols.boardingPointEn: 'Sayedabad',
            TripsCols.boardingPointBn: 'সায়েদাবাদ',
            TripsCols.dropOffPointEn: 'Dampara',
            TripsCols.dropOffPointBn: 'দামপাড়া',
            TripsCols.facilitiesJson: '["ac","wifi"]',
            TripsCols.isPopular: 0,
            TripsCols.isActive: 1,
          });

          // 1. Confirmed booking controls: valid issued ticket & invalidated ticket.
          Future<void> addConfirmedControl({
            required String suffix,
            required String ticketNumber,
            required String seatNumber,
            required String ticketStatus,
            required String legStatus,
            required String qrStatus,
          }) async {
            final bId = 'booking-$suffix';
            final legId = 'bleg-$suffix';
            final bpId = 'bpass-$suffix';
            final tId = 'ticket-$suffix';
            final sId = 'seat-$suffix';
            await db.insert(DbTables.bookings, <String, Object?>{
              BookingsCols.id: bId,
              BookingsCols.bookingNumber: 'BKG-$suffix',
              BookingsCols.userId: 'user_pc_owner',
              BookingsCols.bookingType: 'direct',
              BookingsCols.bookingStatus: 'confirmed',
              BookingsCols.paymentStatus: 'paid',
              BookingsCols.totalAmountMinor: 110000,
              BookingsCols.createdAt: nowMs,
              BookingsCols.updatedAt: nowMs,
            });
            await db.insert(DbTables.bookingLegs, <String, Object?>{
              BookingLegsCols.id: legId,
              BookingLegsCols.bookingId: bId,
              BookingLegsCols.tripId: tripId,
              BookingLegsCols.legOrder: 1,
              BookingLegsCols.demoDelayMinutes: 0,
            });
            await db.insert(DbTables.tripSeats, <String, Object?>{
              TripSeatsCols.id: sId,
              TripSeatsCols.tripId: tripId,
              TripSeatsCols.seatNumber: seatNumber,
              TripSeatsCols.status: 'booked',
              TripSeatsCols.bookingId: bId,
            });
            await db.insert(DbTables.bookingPassengers, <String, Object?>{
              BookingPassengersCols.id: bpId,
              BookingPassengersCols.bookingId: bId,
              BookingPassengersCols.bookingLegId: legId,
              BookingPassengersCols.tripId: tripId,
              BookingPassengersCols.savedPassengerId: null,
              BookingPassengersCols.passengerGroupIndex: 1,
              BookingPassengersCols.passengerName: 'Owner PC',
              BookingPassengersCols.passengerMobile: '01711888999',
              BookingPassengersCols.passengerEmail: null,
              BookingPassengersCols.seatId: sId,
              BookingPassengersCols.seatNumberSnapshot: seatNumber,
            });
            await db.insert(DbTables.tickets, <String, Object?>{
              TicketsCols.id: tId,
              TicketsCols.ticketNumber: ticketNumber,
              TicketsCols.bookingId: bId,
              TicketsCols.passengerGroupIndex: 1,
              TicketsCols.ownerUserId: 'user_pc_owner',
              TicketsCols.holderName: 'Owner PC',
              TicketsCols.holderMobile: '01711888999',
              TicketsCols.holderEmail: null,
              TicketsCols.originalTicketPriceMinor: 110000,
              TicketsCols.status: ticketStatus,
              TicketsCols.issuedAt: nowMs,
            });
            await db.insert(DbTables.ticketLegs, <String, Object?>{
              TicketLegsCols.id: 'tleg-$suffix',
              TicketLegsCols.ticketId: tId,
              TicketLegsCols.bookingId: bId,
              TicketLegsCols.bookingLegId: legId,
              TicketLegsCols.legOrder: 1,
              TicketLegsCols.bookingPassengerId: bpId,
              TicketLegsCols.passengerGroupIndex: 1,
              TicketLegsCols.boardingStatus: legStatus,
              TicketLegsCols.validatedAt: null,
              TicketLegsCols.missedAt: null,
            });
            await db.insert(DbTables.ticketQrTokens, <String, Object?>{
              TicketQrTokensCols.id: 'qr-$suffix',
              TicketQrTokensCols.ticketId: tId,
              TicketQrTokensCols.tokenHash: 'secret-$suffix-hash',
              TicketQrTokensCols.encryptedToken:
                  qrStatus == 'active' ? 'secret-$suffix-enc' : null,
              TicketQrTokensCols.keyVersion: qrStatus == 'active' ? 1 : null,
              TicketQrTokensCols.status: qrStatus,
              TicketQrTokensCols.createdAt: nowMs,
              TicketQrTokensCols.revokedAt: qrStatus == 'revoked' ? nowMs : null,
            });
          }

          await addConfirmedControl(
            suffix: 'conf-valid',
            ticketNumber: 'TKT-CONF-VALID',
            seatNumber: 'A1',
            ticketStatus: 'issued',
            legStatus: 'pending',
            qrStatus: 'active',
          );
          await addConfirmedControl(
            suffix: 'conf-inv',
            ticketNumber: 'TKT-CONF-INV',
            seatNumber: 'A2',
            ticketStatus: 'invalidated',
            legStatus: 'invalidated',
            qrStatus: 'revoked',
          );

          // 2. Partially cancelled booking sharing one booking_id across 4 passengers.
          const pcBookingId = 'booking-pc-shared';
          await db.insert(DbTables.bookings, <String, Object?>{
            BookingsCols.id: pcBookingId,
            BookingsCols.bookingNumber: 'JN-PC-2026',
            BookingsCols.userId: 'user_pc_owner',
            BookingsCols.bookingType: 'direct',
            BookingsCols.bookingStatus: 'partially_cancelled',
            BookingsCols.paymentStatus: 'partially_refunded_demo',
            BookingsCols.totalAmountMinor: 440000,
            BookingsCols.createdAt: nowMs,
            BookingsCols.updatedAt: nowMs,
          });
          await db.insert(DbTables.bookingLegs, <String, Object?>{
            BookingLegsCols.id: 'bleg-pc-1',
            BookingLegsCols.bookingId: pcBookingId,
            BookingLegsCols.tripId: tripId,
            BookingLegsCols.legOrder: 1,
            BookingLegsCols.demoDelayMinutes: 0,
          });

          Future<void> addPcPassenger({
            required int groupIndex,
            required String ticketNumber,
            required String seatNumber,
            required String ticketStatus,
            required String legStatus,
            required String qrStatus,
            bool insertCancellation = false,
          }) async {
            final seatId = 'seat-pc-$groupIndex';
            await db.insert(DbTables.tripSeats, <String, Object?>{
              TripSeatsCols.id: seatId,
              TripSeatsCols.tripId: tripId,
              TripSeatsCols.seatNumber: seatNumber,
              TripSeatsCols.status:
                  ticketStatus == 'cancelled' ? 'available' : 'booked',
              TripSeatsCols.bookingId:
                  ticketStatus == 'cancelled' ? null : pcBookingId,
            });
            final bpId = 'bpass-pc-$groupIndex';
            await db.insert(DbTables.bookingPassengers, <String, Object?>{
              BookingPassengersCols.id: bpId,
              BookingPassengersCols.bookingId: pcBookingId,
              BookingPassengersCols.bookingLegId: 'bleg-pc-1',
              BookingPassengersCols.tripId: tripId,
              BookingPassengersCols.savedPassengerId: null,
              BookingPassengersCols.passengerGroupIndex: groupIndex,
              BookingPassengersCols.passengerName: 'Pax $groupIndex',
              BookingPassengersCols.passengerMobile: '01711888999',
              BookingPassengersCols.passengerEmail: null,
              BookingPassengersCols.seatId: seatId,
              BookingPassengersCols.seatNumberSnapshot: seatNumber,
            });
            final ticketId = 'ticket-pc-$groupIndex';
            await db.insert(DbTables.tickets, <String, Object?>{
              TicketsCols.id: ticketId,
              TicketsCols.ticketNumber: ticketNumber,
              TicketsCols.bookingId: pcBookingId,
              TicketsCols.passengerGroupIndex: groupIndex,
              TicketsCols.ownerUserId: 'user_pc_owner',
              TicketsCols.holderName: 'Pax $groupIndex',
              TicketsCols.holderMobile: '01711888999',
              TicketsCols.holderEmail: null,
              TicketsCols.originalTicketPriceMinor: 110000,
              TicketsCols.status: ticketStatus,
              TicketsCols.issuedAt: nowMs - groupIndex * 1000,
            });
            await db.insert(DbTables.ticketLegs, <String, Object?>{
              TicketLegsCols.id: 'tleg-pc-$groupIndex',
              TicketLegsCols.ticketId: ticketId,
              TicketLegsCols.bookingId: pcBookingId,
              TicketLegsCols.bookingLegId: 'bleg-pc-1',
              TicketLegsCols.legOrder: 1,
              TicketLegsCols.bookingPassengerId: bpId,
              TicketLegsCols.passengerGroupIndex: groupIndex,
              TicketLegsCols.boardingStatus: legStatus,
              TicketLegsCols.validatedAt: null,
              TicketLegsCols.missedAt: null,
            });
            await db.insert(DbTables.ticketQrTokens, <String, Object?>{
              TicketQrTokensCols.id: 'qr-pc-$groupIndex',
              TicketQrTokensCols.ticketId: ticketId,
              TicketQrTokensCols.tokenHash: 'secret-pc-hash-$groupIndex',
              TicketQrTokensCols.encryptedToken:
                  qrStatus == 'active' ? 'secret-pc-enc-$groupIndex' : null,
              TicketQrTokensCols.keyVersion: qrStatus == 'active' ? 1 : null,
              TicketQrTokensCols.status: qrStatus,
              TicketQrTokensCols.createdAt: nowMs,
              TicketQrTokensCols.revokedAt: qrStatus == 'revoked' ? nowMs : null,
            });
            if (insertCancellation) {
              await db.insert(DbTables.ticketCancellations, <String, Object?>{
                TicketCancellationsCols.id: 'tcan-pc-$groupIndex',
                TicketCancellationsCols.bookingId: pcBookingId,
                TicketCancellationsCols.ticketId: ticketId,
                TicketCancellationsCols.cancelledByUserId: 'user_pc_owner',
                TicketCancellationsCols.reason: 'Demo test partial cancellation',
                TicketCancellationsCols.refundPercentage: 100,
                TicketCancellationsCols.refundAmountMinor: 110000,
                TicketCancellationsCols.refundStatus: 'refund_completed_demo',
                TicketCancellationsCols.cancelledAt: nowMs,
              });
            }
          }

          await addPcPassenger(
            groupIndex: 1,
            ticketNumber: 'TKT-PC-VALID',
            seatNumber: 'B1',
            ticketStatus: 'issued',
            legStatus: 'pending',
            qrStatus: 'active',
          );
          await addPcPassenger(
            groupIndex: 2,
            ticketNumber: 'TKT-PC-CANCEL',
            seatNumber: 'B2',
            ticketStatus: 'cancelled',
            legStatus: 'cancelled',
            qrStatus: 'revoked',
            insertCancellation: true,
          );
          await addPcPassenger(
            groupIndex: 3,
            ticketNumber: 'TKT-PC-FLEX',
            seatNumber: 'B3',
            ticketStatus: 'revoked_exchanged',
            legStatus: 'invalidated',
            qrStatus: 'revoked',
          );
          await addPcPassenger(
            groupIndex: 4,
            ticketNumber: 'TKT-PC-NOQR',
            seatNumber: 'B4',
            ticketStatus: 'issued',
            legStatus: 'pending',
            qrStatus: 'revoked',
          );

          // Load My Tickets (Upcoming + History) for owner.
          final upcomingRes = (await repository.loadAuthenticatedTickets(
            authenticatedUserId: 'user_pc_owner',
            filter: MyTicketsFilter.upcoming,
            languageCode: 'en',
            nowUtcMs: nowMs,
          )).getOrElse(() => throw StateError('Expected Right upcoming'));
          final historyRes = (await repository.loadAuthenticatedTickets(
            authenticatedUserId: 'user_pc_owner',
            filter: MyTicketsFilter.history,
            languageCode: 'en',
            nowUtcMs: nowMs,
          )).getOrElse(() => throw StateError('Expected Right history'));

          final allOwned = <String, MyTicketSummaryEntity>{
            for (final t in <MyTicketSummaryEntity>[
              ...upcomingRes.tickets,
              ...historyRes.tickets,
            ])
              t.ticketNumber: t,
          };

          // Ensure no raw QR secrets/hashes leak into summary entities.
          for (final summary in allOwned.values) {
            expect(summary.toString(), isNot(contains('secret-pc-hash')));
            expect(summary.toString(), isNot(contains('secret-pc-enc')));
          }

          // Confirmed valid -> My Tickets, Guest Lookup, and E-Ticket Viewer all report active QR.
          expect(allOwned['TKT-CONF-VALID']?.hasActiveQr, isTrue);
          final eConfValid = (await repository.loadETicket(
            ticketNumber: 'TKT-CONF-VALID',
            authenticatedUserId: 'user_pc_owner',
            languageCode: 'en',
          )).getOrElse(() => throw StateError('Expected Right'));
          expect(eConfValid.ticket?.qrState, ETicketQrState.valid);
          expect(eConfValid.ticket?.hasValidQr, isTrue);
          final gConfValid = (await repository.lookupGuestTicket(
            ticketNumber: 'TKT-CONF-VALID',
            mobileNumber: '01711888999',
            languageCode: 'en',
          )).getOrElse(() => throw StateError('Expected Right'));
          expect(gConfValid.ticket?.hasActiveQrToken, isTrue);

          // Confirmed invalidated -> all layers deny active QR.
          expect(allOwned['TKT-CONF-INV']?.hasActiveQr, isFalse);
          final eConfInv = (await repository.loadETicket(
            ticketNumber: 'TKT-CONF-INV',
            authenticatedUserId: 'user_pc_owner',
            languageCode: 'en',
          )).getOrElse(() => throw StateError('Expected Right'));
          expect(eConfInv.ticket?.qrState, ETicketQrState.notEligibleStatus);
          expect(eConfInv.ticket?.hasValidQr, isFalse);

          // Partially cancelled: Pax 1 (remaining valid issued + active token) -> ALL report active QR.
          expect(allOwned['TKT-PC-VALID']?.hasActiveQr, isTrue);
          final ePcValid = (await repository.loadETicket(
            ticketNumber: 'TKT-PC-VALID',
            authenticatedUserId: 'user_pc_owner',
            languageCode: 'en',
          )).getOrElse(() => throw StateError('Expected Right'));
          expect(ePcValid.status, ETicketLoadStatus.found);
          expect(ePcValid.ticket?.bookingStatus, BookingStatus.partiallyCancelled);
          expect(ePcValid.ticket?.qrState, ETicketQrState.valid);
          expect(ePcValid.ticket?.hasValidQr, isTrue);
          expect(ePcValid.ticket?.qrMatrix, isNotNull);
          final gPcValid = (await repository.lookupGuestTicket(
            ticketNumber: 'TKT-PC-VALID',
            mobileNumber: '+8801711888999',
            languageCode: 'en',
          )).getOrElse(() => throw StateError('Expected Right'));
          expect(gPcValid.ticket?.hasActiveQrToken, isTrue);

          // Partially cancelled: Pax 2 (cancelled passenger) -> ALL deny active QR.
          expect(allOwned['TKT-PC-CANCEL']?.hasActiveQr, isFalse);
          final ePcCancel = (await repository.loadETicket(
            ticketNumber: 'TKT-PC-CANCEL',
            authenticatedUserId: 'user_pc_owner',
            languageCode: 'en',
          )).getOrElse(() => throw StateError('Expected Right'));
          expect(ePcCancel.ticket?.qrState, ETicketQrState.notEligibleStatus);
          expect(ePcCancel.ticket?.hasValidQr, isFalse);
          expect(ePcCancel.ticket?.qrMatrix, isNull);
          final gPcCancel = (await repository.lookupGuestTicket(
            ticketNumber: 'TKT-PC-CANCEL',
            mobileNumber: '01711888999',
            languageCode: 'en',
          )).getOrElse(() => throw StateError('Expected Right'));
          expect(gPcCancel.ticket?.hasActiveQrToken, isFalse);

          // Partially cancelled: Pax 3 (revoked_exchanged via Ticket Flex) -> ALL deny active QR.
          expect(allOwned['TKT-PC-FLEX']?.hasActiveQr, isFalse);
          expect(allOwned['TKT-PC-FLEX']?.isRevokedFromTicketFlex, isTrue);
          final ePcFlex = (await repository.loadETicket(
            ticketNumber: 'TKT-PC-FLEX',
            authenticatedUserId: 'user_pc_owner',
            languageCode: 'en',
          )).getOrElse(() => throw StateError('Expected Right'));
          expect(ePcFlex.status, ETicketLoadStatus.revokedExchanged);
          expect(ePcFlex.ticket, isNull);
          final gPcFlex = (await repository.lookupGuestTicket(
            ticketNumber: 'TKT-PC-FLEX',
            mobileNumber: '01711888999',
            languageCode: 'en',
          )).getOrElse(() => throw StateError('Expected Right'));
          expect(gPcFlex.status, GuestTicketLookupStatus.revokedExchanged);

          // Partially cancelled: Pax 4 (issued status but missing/revoked active QR token) -> revokedOrMissing, hasActiveQr == false.
          expect(allOwned['TKT-PC-NOQR']?.hasActiveQr, isFalse);
          final ePcNoQr = (await repository.loadETicket(
            ticketNumber: 'TKT-PC-NOQR',
            authenticatedUserId: 'user_pc_owner',
            languageCode: 'en',
          )).getOrElse(() => throw StateError('Expected Right'));
          expect(ePcNoQr.ticket?.qrState, ETicketQrState.revokedOrMissing);
          expect(ePcNoQr.ticket?.hasValidQr, isFalse);
          expect(ePcNoQr.ticket?.qrMatrix, isNull);
          final gPcNoQr = (await repository.lookupGuestTicket(
            ticketNumber: 'TKT-PC-NOQR',
            mobileNumber: '01711888999',
            languageCode: 'en',
          )).getOrElse(() => throw StateError('Expected Right'));
          expect(gPcNoQr.ticket?.hasActiveQrToken, isFalse);

          // Ownership & guest verification guards remain intact.
          final otherUserRes = (await repository.loadAuthenticatedTickets(
            authenticatedUserId: 'user_pc_other',
            filter: MyTicketsFilter.upcoming,
            languageCode: 'en',
            nowUtcMs: nowMs,
          )).getOrElse(() => throw StateError('Expected Right'));
          expect(otherUserRes.tickets, isEmpty);

          final deniedETicket = (await repository.loadETicket(
            ticketNumber: 'TKT-PC-VALID',
            authenticatedUserId: 'user_pc_other',
            languageCode: 'en',
          )).getOrElse(() => throw StateError('Expected Right'));
          expect(deniedETicket.status, ETicketLoadStatus.accessDenied);

          final wrongMobileGuest = (await repository.lookupGuestTicket(
            ticketNumber: 'TKT-PC-VALID',
            mobileNumber: '01711000000',
            languageCode: 'en',
          )).getOrElse(() => throw StateError('Expected Right'));
          expect(wrongMobileGuest.status, GuestTicketLookupStatus.notFound);
        },
      );
    },
  );

  group(
    'TicketsRepositoryImpl - Ticket Details (Phase 2.5 Step 2.5)',
    () {
      test(
        'enforces ownership and guest rules, preserves connecting legs, stored payment/cancellation minor units, and hides QR/Ticket Flex PII',
        () async {
          final nowUtc = DateTime.utc(2026, 12, 16, 12, 0);
          final nowMs = nowUtc.millisecondsSinceEpoch;

          Future<void> addUser(String id, String mobile) async {
            await db.insert(DbTables.users, <String, Object?>{
              UsersCols.id: id,
              UsersCols.fullName: 'User $id',
              UsersCols.mobile: mobile,
              UsersCols.email: '$id@example.com',
              UsersCols.credentialHash: 'h',
              UsersCols.avatarKey: 'initials',
              UsersCols.createdAt: nowMs,
              UsersCols.updatedAt: nowMs,
            });
          }

          await addUser('td_user_a', '+8801711700001');
          await addUser('td_user_b', '+8801711700002');
          await addUser('td_user_recv', '+8801999999999');

          // Ensure route_dac_rnp & route_rnp_bgr exist in seeded DB and insert trips.
          final dep1 = nowUtc.add(const Duration(hours: 8)).millisecondsSinceEpoch;
          final arr1 = nowUtc.add(const Duration(hours: 12)).millisecondsSinceEpoch;
          final dep2 = nowUtc.add(const Duration(hours: 13)).millisecondsSinceEpoch;
          final arr2 = nowUtc.add(const Duration(hours: 16)).millisecondsSinceEpoch;

          await db.insert(DbTables.trips, <String, Object?>{
            TripsCols.id: 'td-trip-1',
            TripsCols.operatorId: 'op_demo_jatranova',
            TripsCols.routeId: 'route_dac_rnp',
            TripsCols.originStopId: 'stop_dac',
            TripsCols.destinationStopId: 'stop_rnp',
            TripsCols.busNameEn: 'Jatra One',
            TripsCols.busNameBn: 'যাত্রা ১',
            TripsCols.busType: 'ac_business',
            TripsCols.departureAt: dep1,
            TripsCols.arrivalAt: arr1,
            TripsCols.boardingPointEn: 'Kallyanpur',
            TripsCols.boardingPointBn: 'কল্যাণপুর',
            TripsCols.dropOffPointEn: 'Rangpur Counter',
            TripsCols.dropOffPointBn: 'রংপুর কাউন্টার',
            TripsCols.facilitiesJson: '["ac"]',
            TripsCols.fareMinor: 90000,
            TripsCols.totalSeats: 16,
            TripsCols.isPopular: 0,
            TripsCols.isActive: 1,
          });
          await db.insert(DbTables.trips, <String, Object?>{
            TripsCols.id: 'td-trip-2',
            TripsCols.operatorId: 'op_demo_jatranova',
            TripsCols.routeId: 'route_rnp_bgr',
            TripsCols.originStopId: 'stop_rnp',
            TripsCols.destinationStopId: 'stop_bgr',
            TripsCols.busNameEn: 'Jatra Two',
            TripsCols.busNameBn: 'যাত্রা ২',
            TripsCols.busType: 'non_ac',
            TripsCols.departureAt: dep2,
            TripsCols.arrivalAt: arr2,
            TripsCols.boardingPointEn: 'Rangpur Counter',
            TripsCols.boardingPointBn: 'রংপুর কাউন্টার',
            TripsCols.dropOffPointEn: 'Bogura Sadar',
            TripsCols.dropOffPointBn: 'বগুড়া সদর',
            TripsCols.facilitiesJson: '[]',
            TripsCols.fareMinor: 45000,
            TripsCols.totalSeats: 16,
            TripsCols.isPopular: 0,
            TripsCols.isActive: 1,
          });

          // 1. Connecting booking owned by td_user_a with 2 passengers in same booking,
          // failed + success payment attempts, pending Ticket Flex request, and Pax 2 cancelled.
          const connBookingId = 'td-bkg-conn';
          await db.insert(DbTables.bookings, <String, Object?>{
            BookingsCols.id: connBookingId,
            BookingsCols.bookingNumber: 'JN-TD-CONN',
            BookingsCols.userId: 'td_user_a',
            BookingsCols.bookingType: 'connecting',
            BookingsCols.bookingStatus: 'partially_cancelled',
            BookingsCols.paymentStatus: 'partially_refunded_demo',
            BookingsCols.totalAmountMinor: 270000,
            BookingsCols.createdAt: nowMs - 60000,
            BookingsCols.updatedAt: nowMs,
          });

          // Older failed payment + winning success payment attempt.
          await db.insert(DbTables.demoPayments, <String, Object?>{
            DemoPaymentsCols.id: 'td-pay-fail',
            DemoPaymentsCols.bookingId: connBookingId,
            DemoPaymentsCols.idempotencyKey: 'idem-secret-fail',
            DemoPaymentsCols.method: 'card',
            DemoPaymentsCols.status: 'failed',
            DemoPaymentsCols.amountMinor: 270000,
            DemoPaymentsCols.createdAt: nowMs - 55000,
            DemoPaymentsCols.completedAt: nowMs - 54000,
          });
          await db.insert(DbTables.demoPayments, <String, Object?>{
            DemoPaymentsCols.id: 'td-pay-ok',
            DemoPaymentsCols.bookingId: connBookingId,
            DemoPaymentsCols.idempotencyKey: 'idem-secret-ok',
            DemoPaymentsCols.method: 'mobile_banking',
            DemoPaymentsCols.status: 'success',
            DemoPaymentsCols.amountMinor: 270000,
            DemoPaymentsCols.createdAt: nowMs - 50000,
            DemoPaymentsCols.completedAt: nowMs - 49000,
          });

          await db.insert(DbTables.bookingLegs, <String, Object?>{
            BookingLegsCols.id: 'td-bleg-1',
            BookingLegsCols.bookingId: connBookingId,
            BookingLegsCols.tripId: 'td-trip-1',
            BookingLegsCols.legOrder: 1,
            BookingLegsCols.transferPointEn: 'Rangpur Hub',
            BookingLegsCols.transferPointBn: 'রংপুর হাব',
            BookingLegsCols.bufferMinutes: 60,
            BookingLegsCols.demoDelayMinutes: 0,
          });
          await db.insert(DbTables.bookingLegs, <String, Object?>{
            BookingLegsCols.id: 'td-bleg-2',
            BookingLegsCols.bookingId: connBookingId,
            BookingLegsCols.tripId: 'td-trip-2',
            BookingLegsCols.legOrder: 2,
            BookingLegsCols.transferPointEn: 'Rangpur Hub',
            BookingLegsCols.transferPointBn: 'রংপুর হাব',
            BookingLegsCols.bufferMinutes: 60,
            BookingLegsCols.demoDelayMinutes: 0,
          });

          // Seats & passengers for Group 1 (valid) and Group 2 (cancelled).
          for (final g in const <int>[1, 2]) {
            final s1 = 'td-seat-1-$g';
            final s2 = 'td-seat-2-$g';
            await db.insert(DbTables.tripSeats, <String, Object?>{
              TripSeatsCols.id: s1,
              TripSeatsCols.tripId: 'td-trip-1',
              TripSeatsCols.seatNumber: g == 1 ? 'C1' : 'C2',
              TripSeatsCols.status: g == 2 ? 'available' : 'booked',
              TripSeatsCols.bookingId: g == 2 ? null : connBookingId,
            });
            await db.insert(DbTables.tripSeats, <String, Object?>{
              TripSeatsCols.id: s2,
              TripSeatsCols.tripId: 'td-trip-2',
              TripSeatsCols.seatNumber: g == 1 ? 'D4' : 'D3',
              TripSeatsCols.status: g == 2 ? 'available' : 'booked',
              TripSeatsCols.bookingId: g == 2 ? null : connBookingId,
            });
            final bp1 = 'td-bp-1-$g';
            final bp2 = 'td-bp-2-$g';
            await db.insert(DbTables.bookingPassengers, <String, Object?>{
              BookingPassengersCols.id: bp1,
              BookingPassengersCols.bookingId: connBookingId,
              BookingPassengersCols.bookingLegId: 'td-bleg-1',
              BookingPassengersCols.tripId: 'td-trip-1',
              BookingPassengersCols.savedPassengerId: null,
              BookingPassengersCols.passengerGroupIndex: g,
              BookingPassengersCols.passengerName:
                  g == 1 ? 'Alice Owner' : 'Bob Secret Other',
              BookingPassengersCols.passengerMobile:
                  g == 1 ? '+8801711700001' : '+8801888888888',
              BookingPassengersCols.passengerEmail:
                  g == 1 ? 'alice@example.com' : 'bob@secret.com',
              BookingPassengersCols.seatId: s1,
              BookingPassengersCols.seatNumberSnapshot: g == 1 ? 'C1' : 'C2',
            });
            await db.insert(DbTables.bookingPassengers, <String, Object?>{
              BookingPassengersCols.id: bp2,
              BookingPassengersCols.bookingId: connBookingId,
              BookingPassengersCols.bookingLegId: 'td-bleg-2',
              BookingPassengersCols.tripId: 'td-trip-2',
              BookingPassengersCols.savedPassengerId: null,
              BookingPassengersCols.passengerGroupIndex: g,
              BookingPassengersCols.passengerName:
                  g == 1 ? 'Alice Owner' : 'Bob Secret Other',
              BookingPassengersCols.passengerMobile:
                  g == 1 ? '+8801711700001' : '+8801888888888',
              BookingPassengersCols.passengerEmail:
                  g == 1 ? 'alice@example.com' : 'bob@secret.com',
              BookingPassengersCols.seatId: s2,
              BookingPassengersCols.seatNumberSnapshot: g == 1 ? 'D4' : 'D3',
            });

            final tktId = 'td-tkt-conn-$g';
            await db.insert(DbTables.tickets, <String, Object?>{
              TicketsCols.id: tktId,
              TicketsCols.ticketNumber: 'TKT-TD-CONN-$g',
              TicketsCols.bookingId: connBookingId,
              TicketsCols.passengerGroupIndex: g,
              TicketsCols.ownerUserId: 'td_user_a',
              TicketsCols.holderName:
                  g == 1 ? 'Alice Owner' : 'Bob Secret Other',
              TicketsCols.holderMobile:
                  g == 1 ? '+8801711700001' : '+8801888888888',
              TicketsCols.holderEmail:
                  g == 1 ? 'alice@example.com' : 'bob@secret.com',
              TicketsCols.originalTicketPriceMinor: 135000,
              TicketsCols.status: g == 1 ? 'issued' : 'cancelled',
              TicketsCols.issuedAt: nowMs - 48000,
            });
            await db.insert(DbTables.ticketLegs, <String, Object?>{
              TicketLegsCols.id: 'td-tleg-1-$g',
              TicketLegsCols.ticketId: tktId,
              TicketLegsCols.bookingId: connBookingId,
              TicketLegsCols.bookingLegId: 'td-bleg-1',
              TicketLegsCols.legOrder: 1,
              TicketLegsCols.bookingPassengerId: bp1,
              TicketLegsCols.passengerGroupIndex: g,
              TicketLegsCols.boardingStatus: g == 1 ? 'pending' : 'cancelled',
            });
            await db.insert(DbTables.ticketLegs, <String, Object?>{
              TicketLegsCols.id: 'td-tleg-2-$g',
              TicketLegsCols.ticketId: tktId,
              TicketLegsCols.bookingId: connBookingId,
              TicketLegsCols.bookingLegId: 'td-bleg-2',
              TicketLegsCols.legOrder: 2,
              TicketLegsCols.bookingPassengerId: bp2,
              TicketLegsCols.passengerGroupIndex: g,
              TicketLegsCols.boardingStatus: g == 1 ? 'pending' : 'cancelled',
            });
            await db.insert(DbTables.ticketQrTokens, <String, Object?>{
              TicketQrTokensCols.id: 'td-qr-$g',
              TicketQrTokensCols.ticketId: tktId,
              TicketQrTokensCols.tokenHash: 'secret-td-hash-$g',
              TicketQrTokensCols.encryptedToken:
                  g == 1 ? 'secret-td-enc-$g' : null,
              TicketQrTokensCols.keyVersion: g == 1 ? 1 : null,
              TicketQrTokensCols.status: g == 1 ? 'active' : 'revoked',
              TicketQrTokensCols.createdAt: nowMs - 48000,
              TicketQrTokensCols.revokedAt: g == 2 ? nowMs : null,
            });
          }

          await db.insert(DbTables.ticketCancellations, <String, Object?>{
            TicketCancellationsCols.id: 'td-cancel-2',
            TicketCancellationsCols.bookingId: connBookingId,
            TicketCancellationsCols.ticketId: 'td-tkt-conn-2',
            TicketCancellationsCols.cancelledByUserId: 'td_user_a',
            TicketCancellationsCols.reason: 'Schedule conflict',
            TicketCancellationsCols.refundPercentage: 75,
            TicketCancellationsCols.refundAmountMinor: 101250,
            TicketCancellationsCols.refundStatus: 'refund_pending_demo',
            TicketCancellationsCols.cancelledAt: nowMs - 10000,
          });

          // Pending Ticket Flex request on TKT-TD-CONN-1 with receiver PII that MUST stay hidden.
          await db.insert(DbTables.ticketExchangeRequests, <String, Object?>{
            TicketExchangeRequestsCols.id: 'td-flex-1',
            TicketExchangeRequestsCols.ticketId: 'td-tkt-conn-1',
            TicketExchangeRequestsCols.senderUserId: 'td_user_a',
            TicketExchangeRequestsCols.receiverUserId: 'td_user_recv',
            TicketExchangeRequestsCols.receiverNameSnapshot:
                'Receiver Secret Name',
            TicketExchangeRequestsCols.receiverMobileSnapshot: '+8801999999999',
            TicketExchangeRequestsCols.optionalMessage: 'Secret note',
            TicketExchangeRequestsCols.status: 'pending',
            TicketExchangeRequestsCols.createdAt: nowMs - 5000,
            TicketExchangeRequestsCols.updatedAt: nowMs - 4000,
          });

          // Direct guest ticket without payment row (missing optional fields) + direct revoked Ticket Flex.
          await insertGuestTicketFixture(
            suffix: 'td-guest',
            ticketNumber: 'TKT-TD-GUEST',
            holderName: 'Guest Owner',
            holderMobile: '01711700099',
            ownerUserId: null,
            ticketStatus: 'issued',
            qrStatus: 'active',
            seatOffset: 0,
          );
          await db.update(
            DbTables.tickets,
            <String, Object?>{TicketsCols.holderEmail: 'guest_secret@example.com'},
            where: '${TicketsCols.ticketNumber} = ?',
            whereArgs: const <Object?>['TKT-TD-GUEST'],
          );
          await insertGuestTicketFixture(
            suffix: 'td-revoked',
            ticketNumber: 'TKT-TD-REVOKED',
            holderName: 'Revoked Owner',
            holderMobile: '01711700001',
            ownerUserId: 'td_user_a',
            ticketStatus: 'revoked_exchanged',
            qrStatus: 'revoked',
            seatOffset: 1,
          );

          // A. Authenticated owner loads connecting Ticket 1 cleanly.
          final ownerRes = (await repository.loadAuthenticatedTicketDetails(
            authenticatedUserId: 'td_user_a',
            ticketNumber: 'TKT-TD-CONN-1',
            languageCode: 'en',
          )).getOrElse(() => throw StateError('Expected Right'));
          expect(ownerRes.status, TicketDetailsLoadStatus.found);
          final details1 = ownerRes.details!;
          expect(details1.ticketNumber, 'TKT-TD-CONN-1');
          expect(details1.bookingNumber, 'JN-TD-CONN');
          expect(details1.isConnecting, isTrue);
          expect(details1.legs.length, 2);
          expect(details1.legs[0].legOrder, 1);
          expect(details1.legs[0].seatNumber, 'C1');
          expect(details1.legs[0].busName, 'Jatra One');
          expect(details1.legs[1].legOrder, 2);
          expect(details1.legs[1].seatNumber, 'D4');
          expect(details1.legs[1].busName, 'Jatra Two');
          expect(details1.transferPoint, 'Rangpur Hub');
          expect(details1.bufferMinutes, 60);
          expect(details1.holderEmail, 'alice@example.com');
          expect(details1.originalTicketPriceMinor, 135000);
          expect(details1.bookingTotalAmountMinor, 270000);
          expect(
            details1.bookingPaymentStatus,
            BookingPaymentStatus.partiallyRefundedDemo,
          );
          expect(details1.paymentSummary?.method, DemoPaymentMethod.mobileBanking);
          expect(
            details1.paymentSummary?.attemptStatus,
            DemoPaymentAttemptStatus.success,
          );
          expect(details1.paymentSummary?.amountMinor, 270000);
          expect(details1.cancellationSummary, isNull);
          expect(details1.hasActiveQr, isTrue);
          expect(details1.canOpenETicket, isTrue);
          expect(details1.canExportPdf, isTrue);
          expect(details1.ticketFlexStatus, TicketFlexStatus.pending);
          expect(details1.toString(), isNot(contains('secret-td-hash')));
          expect(details1.toString(), isNot(contains('secret-td-enc')));
          expect(details1.toString(), isNot(contains('idem-secret')));
          expect(details1.toString(), isNot(contains('Receiver Secret Name')));
          expect(details1.toString(), isNot(contains('01999999999')));
          expect(details1.toString(), isNot(contains('Bob Secret Other')));

          // B. Cancelled passenger ticket in same partially_cancelled booking includes stored cancellation row & disables QR.
          final cancelRes = (await repository.loadAuthenticatedTicketDetails(
            authenticatedUserId: 'td_user_a',
            ticketNumber: 'TKT-TD-CONN-2',
            languageCode: 'en',
          )).getOrElse(() => throw StateError('Expected Right'));
          expect(cancelRes.status, TicketDetailsLoadStatus.found);
          final details2 = cancelRes.details!;
          expect(details2.ticketStatus, TicketStatus.cancelled);
          expect(details2.hasActiveQr, isFalse);
          expect(details2.cancellationSummary?.refundPercentage, 75);
          expect(details2.cancellationSummary?.refundAmountMinor, 101250);
          expect(
            details2.cancellationSummary?.refundStatus,
            TicketRefundStatus.refundPendingDemo,
          );
          expect(details2.cancellationSummary?.reason, 'Schedule conflict');

          // C. Another user OR guest ticket in authenticated mode returns the same notFound as nonexistent ticket.
          final otherUserRes = (await repository.loadAuthenticatedTicketDetails(
            authenticatedUserId: 'td_user_b',
            ticketNumber: 'TKT-TD-CONN-1',
            languageCode: 'en',
          )).getOrElse(() => throw StateError('Expected Right'));
          final guestInAuthRes = (await repository.loadAuthenticatedTicketDetails(
            authenticatedUserId: 'td_user_a',
            ticketNumber: 'TKT-TD-GUEST',
            languageCode: 'en',
          )).getOrElse(() => throw StateError('Expected Right'));
          final missingRes = (await repository.loadAuthenticatedTicketDetails(
            authenticatedUserId: 'td_user_a',
            ticketNumber: 'TKT-DOES-NOT-EXIST',
            languageCode: 'en',
          )).getOrElse(() => throw StateError('Expected Right'));
          expect(otherUserRes, const TicketDetailsLoadResult.notFound());
          expect(guestInAuthRes, const TicketDetailsLoadResult.notFound());
          expect(missingRes, const TicketDetailsLoadResult.notFound());

          // D. Guest lookup returns direct journey with missing optional payment/cancellation safely & omits holderEmail.
          final guestDetailsRes = (await repository.loadGuestTicketDetails(
            ticketNumber: 'TKT-TD-GUEST',
            mobileNumber: '+8801711700099',
            languageCode: 'en',
          )).getOrElse(() => throw StateError('Expected Right'));
          expect(guestDetailsRes.status, TicketDetailsLoadStatus.found);
          final guestDetails = guestDetailsRes.details!;
          expect(guestDetails.isConnecting, isFalse);
          expect(guestDetails.transferPoint, isNull);
          expect(guestDetails.bufferMinutes, isNull);
          expect(guestDetails.paymentSummary, isNull);
          expect(guestDetails.cancellationSummary, isNull);
          expect(guestDetails.holderEmail, isNull);

          // Wrong mobile in guest mode -> notFound.
          final wrongGuestMobile = (await repository.loadGuestTicketDetails(
            ticketNumber: 'TKT-TD-GUEST',
            mobileNumber: '01711000000',
            languageCode: 'en',
          )).getOrElse(() => throw StateError('Expected Right'));
          expect(wrongGuestMobile, const TicketDetailsLoadResult.notFound());

          // E. Revoked Ticket Flex preserves neutral revokedExchanged response in both auth & guest modes.
          final authRevoked = (await repository.loadAuthenticatedTicketDetails(
            authenticatedUserId: 'td_user_a',
            ticketNumber: 'TKT-TD-REVOKED',
            languageCode: 'en',
          )).getOrElse(() => throw StateError('Expected Right'));
          final guestRevoked = (await repository.loadGuestTicketDetails(
            ticketNumber: 'TKT-TD-REVOKED',
            mobileNumber: '01711700001',
            languageCode: 'en',
          )).getOrElse(() => throw StateError('Expected Right'));
          expect(authRevoked, const TicketDetailsLoadResult.revokedExchanged());
          expect(guestRevoked, const TicketDetailsLoadResult.revokedExchanged());
        },
      );
    },
  );
}
