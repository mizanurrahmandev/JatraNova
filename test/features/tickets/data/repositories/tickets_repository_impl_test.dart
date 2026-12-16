import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jatra_nova/core/database/app_database.dart';
import 'package:jatra_nova/core/database/db_tables.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/tickets/data/datasources/tickets_local_datasource.dart';
import 'package:jatra_nova/features/tickets/data/repositories/tickets_repository_impl.dart';
import 'package:jatra_nova/features/tickets/domain/entities/e_ticket_entities.dart';
import 'package:jatra_nova/features/tickets/domain/entities/guest_ticket_entities.dart';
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
}
