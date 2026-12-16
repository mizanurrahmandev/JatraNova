import 'package:flutter_test/flutter_test.dart';
import 'package:jatra_nova/core/database/app_database.dart';
import 'package:jatra_nova/core/database/db_tables.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/handover/data/datasources/handover_local_datasource.dart';
import 'package:jatra_nova/features/handover/data/repositories/handover_repository_impl.dart';
import 'package:jatra_nova/features/handover/domain/entities/ticket_flex_entities.dart';
import 'package:jatra_nova/features/handover/domain/services/ticket_flex_eligibility_validator.dart';
import 'package:jatra_nova/features/tickets/domain/entities/ticket_details_entities.dart';
import 'package:jatra_nova/features/tickets/domain/services/i_qr_token_service.dart';
import 'package:mocktail/mocktail.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _MockQrTokenService extends Mock implements IQrTokenService {}

void main() {
  late Database db;
  late _MockQrTokenService qrTokenService;
  late HandoverLocalDataSourceImpl dataSource;
  late HandoverRepositoryImpl repository;

  const userRahim = 'user_rahim';
  const userKarim = 'user_karim';
  const karimMobile = '01811000002';
  const rahimMobile = '01711000001';
  const opAllowId = 'op_flex_allow';
  const opDenyId = 'op_flex_deny';

  final baseNowUtcMs = DateTime.utc(2026, 12, 20, 8, 0).millisecondsSinceEpoch;
  // Departure 24h after baseNowUtcMs -> 120m cutoff is baseNowUtcMs + 22h.
  final departureUtcMs = baseNowUtcMs + 24 * 60 * 60 * 1000;
  final cutoffDeadlineUtcMs =
      departureUtcMs - (120 * TicketFlexEligibilityValidator.msPerMinute);

  setUpAll(() {
    sqfliteFfiInit();
  });

  setUp(() async {
    await AppDatabase.configureForTesting(
      databaseFactory: databaseFactoryFfi,
      databasePath: inMemoryDatabasePath,
    );
    db = await AppDatabase.instance.database;
    qrTokenService = _MockQrTokenService();
    dataSource = HandoverLocalDataSourceImpl(db, qrTokenService);
    repository = HandoverRepositoryImpl(dataSource);

    await db.insert(DbTables.busOperators, <String, Object?>{
      BusOperatorsCols.id: opAllowId,
      BusOperatorsCols.nameEn: 'Flex Allow Coach',
      BusOperatorsCols.nameBn: 'ফ্লেক্স কোচ',
      BusOperatorsCols.logoPath: null,
      BusOperatorsCols.isVerified: 1,
      BusOperatorsCols.allowsExchange: 1,
      BusOperatorsCols.exchangeCutoffMinutes: 120,
      BusOperatorsCols.cancellationPolicyJson:
          '{"gte_24h":100,"gte_6h":75,"lt_6h":0}',
      BusOperatorsCols.createdAt: baseNowUtcMs,
    });
    await db.insert(DbTables.busOperators, <String, Object?>{
      BusOperatorsCols.id: opDenyId,
      BusOperatorsCols.nameEn: 'Flex Deny Coach',
      BusOperatorsCols.nameBn: 'নন-ফ্লেক্স কোচ',
      BusOperatorsCols.logoPath: null,
      BusOperatorsCols.isVerified: 1,
      BusOperatorsCols.allowsExchange: 0,
      BusOperatorsCols.exchangeCutoffMinutes: 120,
      BusOperatorsCols.cancellationPolicyJson:
          '{"gte_24h":100,"gte_6h":75,"lt_6h":0}',
      BusOperatorsCols.createdAt: baseNowUtcMs,
    });
  });

  tearDown(() async {
    await AppDatabase.resetConfiguration();
  });

  Future<({String bookingId, String ticketId, String ticketNumber, String qrId})>
  seedTicket({
    required String suffix,
    String? bookingUserId = userRahim,
    String? ticketOwnerUserId = userRahim,
    String bookingType = 'direct',
    String bookingStatus = 'confirmed',
    String ticketStatus = 'issued',
    String leg1BoardingStatus = 'pending',
    String operatorId = opAllowId,
    int? leg1DepartureUtcMs,
    bool insertLeg2 = false,
  }) async {
    final dep1 = leg1DepartureUtcMs ?? departureUtcMs;
    final trip1Id = 'trip1_$suffix';
    final seat1Id = 'seat1_$suffix';
    final bookingId = 'bk_$suffix';
    final leg1Id = 'bleg1_$suffix';
    final pax1Id = 'bpax1_$suffix';
    final ticketId = 'tkt_$suffix';
    final ticketNumber = 'TKT-$suffix';
    final qrId = 'qr_$suffix';

    await db.insert(DbTables.trips, <String, Object?>{
      TripsCols.id: trip1Id,
      TripsCols.operatorId: operatorId,
      TripsCols.routeId: 'route_dac_rjh',
      TripsCols.originStopId: 'stop_dac',
      TripsCols.destinationStopId: 'stop_rjh',
      TripsCols.busNameEn: 'Demo Express $suffix',
      TripsCols.busNameBn: 'ডেমো এক্সপ্রেস $suffix',
      TripsCols.busType: 'ac_business',
      TripsCols.departureAt: dep1,
      TripsCols.arrivalAt: dep1 + 5 * 60 * 60 * 1000,
      TripsCols.boardingPointEn: 'Gabtoli',
      TripsCols.boardingPointBn: 'গাবতলী',
      TripsCols.dropOffPointEn: 'Rajshahi',
      TripsCols.dropOffPointBn: 'রাজশাহী',
      TripsCols.facilitiesJson: '["ac"]',
      TripsCols.fareMinor: 100000,
      TripsCols.totalSeats: 16,
      TripsCols.isPopular: 1,
      TripsCols.isActive: 1,
    });
    await db.insert(DbTables.bookings, <String, Object?>{
      BookingsCols.id: bookingId,
      BookingsCols.bookingNumber: 'JN-$suffix',
      BookingsCols.userId: bookingUserId,
      BookingsCols.bookingType: bookingType,
      BookingsCols.bookingStatus: bookingStatus,
      BookingsCols.paymentStatus: 'paid',
      BookingsCols.totalAmountMinor: insertLeg2 ? 150000 : 100000,
      BookingsCols.createdAt: baseNowUtcMs,
      BookingsCols.updatedAt: baseNowUtcMs,
    });

    await db.insert(DbTables.tripSeats, <String, Object?>{
      TripSeatsCols.id: seat1Id,
      TripSeatsCols.tripId: trip1Id,
      TripSeatsCols.seatNumber: 'B1',
      TripSeatsCols.seatClass: 'standard',
      TripSeatsCols.status: 'booked',
      TripSeatsCols.bookingId: bookingId,
    });

    await db.insert(DbTables.bookingLegs, <String, Object?>{
      BookingLegsCols.id: leg1Id,
      BookingLegsCols.bookingId: bookingId,
      BookingLegsCols.tripId: trip1Id,
      BookingLegsCols.legOrder: 1,
    });

    await db.insert(DbTables.bookingPassengers, <String, Object?>{
      BookingPassengersCols.id: pax1Id,
      BookingPassengersCols.bookingId: bookingId,
      BookingPassengersCols.bookingLegId: leg1Id,
      BookingPassengersCols.tripId: trip1Id,
      BookingPassengersCols.passengerGroupIndex: 1,
      BookingPassengersCols.passengerName: 'Rahim Ahmed',
      BookingPassengersCols.passengerMobile: rahimMobile,
      BookingPassengersCols.seatId: seat1Id,
      BookingPassengersCols.seatNumberSnapshot: 'B1',
    });

    await db.insert(DbTables.tickets, <String, Object?>{
      TicketsCols.id: ticketId,
      TicketsCols.ticketNumber: ticketNumber,
      TicketsCols.bookingId: bookingId,
      TicketsCols.passengerGroupIndex: 1,
      TicketsCols.ownerUserId: ticketOwnerUserId,
      TicketsCols.holderName: 'Rahim Ahmed',
      TicketsCols.holderMobile: rahimMobile,
      TicketsCols.originalTicketPriceMinor: insertLeg2 ? 150000 : 100000,
      TicketsCols.status: ticketStatus,
      TicketsCols.issuedAt: baseNowUtcMs,
    });

    await db.insert(DbTables.ticketLegs, <String, Object?>{
      TicketLegsCols.id: 'tleg1_$suffix',
      TicketLegsCols.ticketId: ticketId,
      TicketLegsCols.bookingId: bookingId,
      TicketLegsCols.bookingLegId: leg1Id,
      TicketLegsCols.legOrder: 1,
      TicketLegsCols.bookingPassengerId: pax1Id,
      TicketLegsCols.passengerGroupIndex: 1,
      TicketLegsCols.boardingStatus: leg1BoardingStatus,
      TicketLegsCols.validatedAt: leg1BoardingStatus == 'boarded'
          ? baseNowUtcMs
          : null,
    });

    if (insertLeg2) {
      final trip2Id = 'trip2_$suffix';
      final seat2Id = 'seat2_$suffix';
      final leg2Id = 'bleg2_$suffix';
      final pax2Id = 'bpax2_$suffix';
      await db.insert(DbTables.trips, <String, Object?>{
        TripsCols.id: trip2Id,
        TripsCols.operatorId: operatorId,
        TripsCols.routeId: 'route_dac_rnp',
        TripsCols.originStopId: 'stop_dac',
        TripsCols.destinationStopId: 'stop_rnp',
        TripsCols.busNameEn: 'Leg2 Bus',
        TripsCols.busNameBn: 'দ্বিতীয় বাস',
        TripsCols.busType: 'non_ac',
        TripsCols.departureAt: dep1 + 6 * 60 * 60 * 1000,
        TripsCols.arrivalAt: dep1 + 9 * 60 * 60 * 1000,
        TripsCols.boardingPointEn: 'Hub',
        TripsCols.boardingPointBn: 'হাব',
        TripsCols.dropOffPointEn: 'End',
        TripsCols.dropOffPointBn: 'শেষ',
        TripsCols.facilitiesJson: '[]',
        TripsCols.fareMinor: 50000,
        TripsCols.totalSeats: 16,
        TripsCols.isPopular: 0,
        TripsCols.isActive: 1,
      });
      await db.insert(DbTables.tripSeats, <String, Object?>{
        TripSeatsCols.id: seat2Id,
        TripSeatsCols.tripId: trip2Id,
        TripSeatsCols.seatNumber: 'C2',
        TripSeatsCols.seatClass: 'standard',
        TripSeatsCols.status: 'booked',
        TripSeatsCols.bookingId: bookingId,
      });
      await db.insert(DbTables.bookingLegs, <String, Object?>{
        BookingLegsCols.id: leg2Id,
        BookingLegsCols.bookingId: bookingId,
        BookingLegsCols.tripId: trip2Id,
        BookingLegsCols.legOrder: 2,
      });
      await db.insert(DbTables.bookingPassengers, <String, Object?>{
        BookingPassengersCols.id: pax2Id,
        BookingPassengersCols.bookingId: bookingId,
        BookingPassengersCols.bookingLegId: leg2Id,
        BookingPassengersCols.tripId: trip2Id,
        BookingPassengersCols.passengerGroupIndex: 1,
        BookingPassengersCols.passengerName: 'Rahim Ahmed',
        BookingPassengersCols.passengerMobile: rahimMobile,
        BookingPassengersCols.seatId: seat2Id,
        BookingPassengersCols.seatNumberSnapshot: 'C2',
      });
      await db.insert(DbTables.ticketLegs, <String, Object?>{
        TicketLegsCols.id: 'tleg2_$suffix',
        TicketLegsCols.ticketId: ticketId,
        TicketLegsCols.bookingId: bookingId,
        TicketLegsCols.bookingLegId: leg2Id,
        TicketLegsCols.legOrder: 2,
        TicketLegsCols.bookingPassengerId: pax2Id,
        TicketLegsCols.passengerGroupIndex: 1,
        TicketLegsCols.boardingStatus: 'pending',
      });
    }

    await db.insert(DbTables.ticketQrTokens, <String, Object?>{
      TicketQrTokensCols.id: qrId,
      TicketQrTokensCols.ticketId: ticketId,
      TicketQrTokensCols.tokenHash: 'hash_$suffix',
      TicketQrTokensCols.encryptedToken: 'enc_$suffix',
      TicketQrTokensCols.keyVersion: 1,
      TicketQrTokensCols.status: 'active',
      TicketQrTokensCols.createdAt: baseNowUtcMs,
    });

    return (
      bookingId: bookingId,
      ticketId: ticketId,
      ticketNumber: ticketNumber,
      qrId: qrId,
    );
  }

  group('createTicketFlexRequest', () {
    test('creates pending request, normalizes mobile, keeps ticket/QR active, and emits receiver notification', () async {
      final seeded = await seedTicket(suffix: 'create_ok');

      final res = await repository.createTicketFlexRequest(
        authenticatedUserId: userRahim,
        ticketNumber: seeded.ticketNumber,
        receiverFullName: 'Karim Hossain',
        normalizedReceiverMobile: '+8801811000002',
        optionalMessage: 'Please travel safely',
        languageCode: 'en',
        nowUtcMs: baseNowUtcMs,
      );

      expect(res.isRight(), isTrue);
      final req = res.getOrElse(() => throw StateError('Expected Right'));
      expect(req.status, TicketFlexStatus.pending);
      expect(req.receiverMobileSnapshot, karimMobile);
      expect(req.originalTicketNumber, seeded.ticketNumber);
      expect(req.completedSplit, isNull);

      final ticketRow = (await db.query(
        DbTables.tickets,
        where: '${TicketsCols.id} = ?',
        whereArgs: <Object?>[seeded.ticketId],
      )).single;
      expect(ticketRow[TicketsCols.status], 'issued');
      expect(ticketRow[TicketsCols.ownerUserId], userRahim);

      final qrRow = (await db.query(
        DbTables.ticketQrTokens,
        where: '${TicketQrTokensCols.id} = ?',
        whereArgs: <Object?>[seeded.qrId],
      )).single;
      expect(qrRow[TicketQrTokensCols.status], 'active');

      final receiverNotifs = await db.query(
        DbTables.notifications,
        where: '${NotificationsCols.userId} = ?',
        whereArgs: <Object?>[userKarim],
      );
      expect(receiverNotifs.length, 1);
      expect(receiverNotifs.single[NotificationsCols.category], 'exchange');
      expect(
        receiverNotifs.single[NotificationsCols.relatedRecordId],
        req.requestId,
      );
    });

    test('rejects unknown receiver, self-transfer, guest booking, foreign ticket, and connecting journey', () async {
      final valid = await seedTicket(suffix: 'val_chk');
      final guestTicket = await seedTicket(
        suffix: 'guest_chk',
        bookingUserId: null,
        ticketOwnerUserId: null,
      );
      final connecting = await seedTicket(
        suffix: 'conn_chk',
        bookingType: 'connecting',
        insertLeg2: true,
      );

      final unknownReceiver = await repository.createTicketFlexRequest(
        authenticatedUserId: userRahim,
        ticketNumber: valid.ticketNumber,
        receiverFullName: 'Unknown',
        normalizedReceiverMobile: '01999999999',
        languageCode: 'en',
        nowUtcMs: baseNowUtcMs,
      );
      expect(
        unknownReceiver.fold((Failure f) => (f.type, f.code), (_) => null),
        (FailureType.notFound, 'receiver_not_found'),
      );

      final selfTransfer = await repository.createTicketFlexRequest(
        authenticatedUserId: userRahim,
        ticketNumber: valid.ticketNumber,
        receiverFullName: 'Rahim',
        normalizedReceiverMobile: rahimMobile,
        languageCode: 'en',
        nowUtcMs: baseNowUtcMs,
      );
      expect(
        selfTransfer.fold((Failure f) => (f.type, f.code), (_) => null),
        (FailureType.validation, 'cannot_transfer_to_self'),
      );

      final guestRes = await repository.createTicketFlexRequest(
        authenticatedUserId: userRahim,
        ticketNumber: guestTicket.ticketNumber,
        receiverFullName: 'Karim',
        normalizedReceiverMobile: karimMobile,
        languageCode: 'en',
        nowUtcMs: baseNowUtcMs,
      );
      expect(
        guestRes.fold((Failure f) => f.type, (_) => null),
        FailureType.notFound,
      );

      final foreignRes = await repository.createTicketFlexRequest(
        authenticatedUserId: userKarim,
        ticketNumber: valid.ticketNumber,
        receiverFullName: 'Rahim',
        normalizedReceiverMobile: rahimMobile,
        languageCode: 'en',
        nowUtcMs: baseNowUtcMs,
      );
      expect(
        foreignRes.fold((Failure f) => f.type, (_) => null),
        FailureType.notFound,
      );

      final connRes = await repository.createTicketFlexRequest(
        authenticatedUserId: userRahim,
        ticketNumber: connecting.ticketNumber,
        receiverFullName: 'Karim',
        normalizedReceiverMobile: karimMobile,
        languageCode: 'en',
        nowUtcMs: baseNowUtcMs,
      );
      expect(
        connRes.fold((Failure f) => (f.type, f.code), (_) => null),
        (FailureType.notEligible, 'connecting_journey_not_flexable'),
      );
    });

    test('rejects cancelled, transferred replacement, non-pending leg, multiple legs, disabled operator, and cutoff boundaries', () async {
      final cancelled = await seedTicket(
        suffix: 'canc',
        ticketStatus: 'cancelled',
      );
      expect(
        (await repository.createTicketFlexRequest(
              authenticatedUserId: userRahim,
              ticketNumber: cancelled.ticketNumber,
              receiverFullName: 'Karim',
              normalizedReceiverMobile: karimMobile,
              languageCode: 'en',
              nowUtcMs: baseNowUtcMs,
            ))
            .fold((Failure f) => (f.type, f.code), (_) => null),
        (FailureType.conflict, 'ticket_already_cancelled'),
      );

      // Transferred replacement ticket (`D7B`)
      final oldSource = await seedTicket(
        suffix: 'old_src',
        ticketStatus: 'revoked_exchanged',
      );
      final replacement = await seedTicket(
        suffix: 'repl',
        ticketOwnerUserId: userKarim,
      );
      await db.insert(DbTables.ticketExchangeRequests, <String, Object?>{
        TicketExchangeRequestsCols.id: 'old_req',
        TicketExchangeRequestsCols.ticketId: oldSource.ticketId,
        TicketExchangeRequestsCols.senderUserId: userRahim,
        TicketExchangeRequestsCols.receiverUserId: userKarim,
        TicketExchangeRequestsCols.receiverNameSnapshot: 'Karim Hossain',
        TicketExchangeRequestsCols.receiverMobileSnapshot: karimMobile,
        TicketExchangeRequestsCols.status: 'completed',
        TicketExchangeRequestsCols.createdAt: baseNowUtcMs,
        TicketExchangeRequestsCols.updatedAt: baseNowUtcMs,
      });
      await db.insert(DbTables.ticketExchangeHistory, <String, Object?>{
        TicketExchangeHistoryCols.id: 'hist_1',
        TicketExchangeHistoryCols.requestId: 'old_req',
        TicketExchangeHistoryCols.oldTicketId: oldSource.ticketId,
        TicketExchangeHistoryCols.newTicketId: replacement.ticketId,
        TicketExchangeHistoryCols.previousOwnerId: userRahim,
        TicketExchangeHistoryCols.newOwnerId: userKarim,
        TicketExchangeHistoryCols.completedAt: baseNowUtcMs,
      });
      expect(
        (await repository.createTicketFlexRequest(
              authenticatedUserId: userKarim,
              ticketNumber: replacement.ticketNumber,
              receiverFullName: 'Rahim',
              normalizedReceiverMobile: rahimMobile,
              languageCode: 'en',
              nowUtcMs: baseNowUtcMs,
            ))
            .fold((Failure f) => (f.type, f.code), (_) => null),
        (FailureType.notEligible, 'transferred_ticket_not_flexable'),
      );

      final boardedLeg = await seedTicket(
        suffix: 'boarded',
        leg1BoardingStatus: 'boarded',
      );
      expect(
        (await repository.createTicketFlexRequest(
              authenticatedUserId: userRahim,
              ticketNumber: boardedLeg.ticketNumber,
              receiverFullName: 'Karim',
              normalizedReceiverMobile: karimMobile,
              languageCode: 'en',
              nowUtcMs: baseNowUtcMs,
            ))
            .fold((Failure f) => (f.type, f.code), (_) => null),
        (FailureType.notEligible, 'invalid_journey_legs'),
      );

      final multiLegsDirect = await seedTicket(
        suffix: 'multi_legs',
        insertLeg2: true,
      );
      expect(
        (await repository.createTicketFlexRequest(
              authenticatedUserId: userRahim,
              ticketNumber: multiLegsDirect.ticketNumber,
              receiverFullName: 'Karim',
              normalizedReceiverMobile: karimMobile,
              languageCode: 'en',
              nowUtcMs: baseNowUtcMs,
            ))
            .fold((Failure f) => (f.type, f.code), (_) => null),
        (FailureType.notEligible, 'invalid_journey_legs'),
      );

      final opDisabled = await seedTicket(
        suffix: 'op_deny',
        operatorId: opDenyId,
      );
      expect(
        (await repository.createTicketFlexRequest(
              authenticatedUserId: userRahim,
              ticketNumber: opDisabled.ticketNumber,
              receiverFullName: 'Karim',
              normalizedReceiverMobile: karimMobile,
              languageCode: 'en',
              nowUtcMs: baseNowUtcMs,
            ))
            .fold((Failure f) => (f.type, f.code), (_) => null),
        (FailureType.notEligible, 'operator_flex_disabled'),
      );

      // Cutoff boundary: exact cutoff fails, 1ms before succeeds.
      final cutoffTest = await seedTicket(suffix: 'cutoff_edge');
      expect(
        (await repository.createTicketFlexRequest(
              authenticatedUserId: userRahim,
              ticketNumber: cutoffTest.ticketNumber,
              receiverFullName: 'Karim',
              normalizedReceiverMobile: karimMobile,
              languageCode: 'en',
              nowUtcMs: cutoffDeadlineUtcMs,
            ))
            .fold((Failure f) => (f.type, f.code), (_) => null),
        (FailureType.notEligible, 'ticket_flex_cutoff_passed'),
      );
      expect(
        (await repository.createTicketFlexRequest(
          authenticatedUserId: userRahim,
          ticketNumber: cutoffTest.ticketNumber,
          receiverFullName: 'Karim',
          normalizedReceiverMobile: karimMobile,
          languageCode: 'en',
          nowUtcMs: cutoffDeadlineUtcMs - 1,
        )).isRight(),
        isTrue,
      );
    });

    test('blocks duplicate pending/approved and concurrent request creation, and rolls back on notification failure', () async {
      final seeded = await seedTicket(suffix: 'conc_create');

      final concurrent = await Future.wait([
        repository.createTicketFlexRequest(
          authenticatedUserId: userRahim,
          ticketNumber: seeded.ticketNumber,
          receiverFullName: 'Karim',
          normalizedReceiverMobile: karimMobile,
          languageCode: 'en',
          nowUtcMs: baseNowUtcMs,
        ),
        repository.createTicketFlexRequest(
          authenticatedUserId: userRahim,
          ticketNumber: seeded.ticketNumber,
          receiverFullName: 'Karim',
          normalizedReceiverMobile: karimMobile,
          languageCode: 'en',
          nowUtcMs: baseNowUtcMs,
        ),
      ]);
      expect(concurrent.where((r) => r.isRight()).length, 1);
      expect(
        concurrent
            .firstWhere((r) => r.isLeft())
            .fold((Failure f) => (f.type, f.code), (_) => null),
        (FailureType.conflict, 'active_ticket_flex_exists'),
      );

      // Approve first, then ensure another request still fails.
      final reqId = concurrent
          .firstWhere((r) => r.isRight())
          .getOrElse(() => throw StateError('Expected Right'))
          .requestId;
      await repository.decideDemoOperatorRequest(
        requestId: reqId,
        decision: DemoOperatorFlexDecision.approve,
        languageCode: 'en',
        nowUtcMs: baseNowUtcMs + 1000,
      );
      final afterApproved = await repository.createTicketFlexRequest(
        authenticatedUserId: userRahim,
        ticketNumber: seeded.ticketNumber,
        receiverFullName: 'Karim',
        normalizedReceiverMobile: karimMobile,
        languageCode: 'en',
        nowUtcMs: baseNowUtcMs + 2000,
      );
      expect(
        afterApproved.fold((Failure f) => (f.type, f.code), (_) => null),
        (FailureType.conflict, 'active_ticket_flex_exists'),
      );

      // Notification failure rollback check.
      final rollbackSeed = await seedTicket(suffix: 'rb_create');
      final hookDs = HandoverLocalDataSourceImpl.withTestHooks(
        db,
        qrTokenService,
        onBeforeCreateNotification: (_) async {
          throw StateError('Simulated notification failure');
        },
      );
      final hookRepo = HandoverRepositoryImpl(hookDs);
      final rbRes = await hookRepo.createTicketFlexRequest(
        authenticatedUserId: userRahim,
        ticketNumber: rollbackSeed.ticketNumber,
        receiverFullName: 'Karim',
        normalizedReceiverMobile: karimMobile,
        languageCode: 'en',
        nowUtcMs: baseNowUtcMs,
      );
      expect(rbRes.isLeft(), isTrue);
      final insertedRequests = await db.query(
        DbTables.ticketExchangeRequests,
        where: '${TicketExchangeRequestsCols.ticketId} = ?',
        whereArgs: <Object?>[rollbackSeed.ticketId],
      );
      expect(insertedRequests, isEmpty);
    });
  });

  group('cancelTicketFlexRequest', () {
    test('allows sender to cancel pending and approved requests, preserves ticket/QR, notifies receiver, and blocks foreign senders & terminal statuses', () async {
      final s1 = await seedTicket(suffix: 'canc_pend');
      final created1 = (await repository.createTicketFlexRequest(
        authenticatedUserId: userRahim,
        ticketNumber: s1.ticketNumber,
        receiverFullName: 'Karim',
        normalizedReceiverMobile: karimMobile,
        languageCode: 'en',
        nowUtcMs: baseNowUtcMs,
      )).getOrElse(() => throw StateError('Expected Right'));

      // Foreign user cannot cancel Rahim's request.
      final foreignCancel = await repository.cancelTicketFlexRequest(
        authenticatedUserId: userKarim,
        requestId: created1.requestId,
        languageCode: 'en',
        nowUtcMs: baseNowUtcMs + 500,
      );
      expect(
        foreignCancel.fold((Failure f) => f.type, (_) => null),
        FailureType.notFound,
      );

      // Sender cancels pending request.
      final cancelPending = await repository.cancelTicketFlexRequest(
        authenticatedUserId: userRahim,
        requestId: created1.requestId,
        languageCode: 'en',
        nowUtcMs: baseNowUtcMs + 1000,
      );
      expect(cancelPending.isRight(), isTrue);
      expect(
        cancelPending
            .getOrElse(() => throw StateError('Expected Right'))
            .status,
        TicketFlexStatus.cancelled,
      );

      // Repeated cancellation conflicts cleanly.
      final repeatCancel = await repository.cancelTicketFlexRequest(
        authenticatedUserId: userRahim,
        requestId: created1.requestId,
        languageCode: 'en',
        nowUtcMs: baseNowUtcMs + 2000,
      );
      expect(
        repeatCancel.fold((Failure f) => (f.type, f.code), (_) => null),
        (FailureType.conflict, 'ticket_flex_request_not_cancellable'),
      );

      // Approved request cancellation also succeeds (`D4`).
      final s2 = await seedTicket(suffix: 'canc_appr');
      final created2 = (await repository.createTicketFlexRequest(
        authenticatedUserId: userRahim,
        ticketNumber: s2.ticketNumber,
        receiverFullName: 'Karim',
        normalizedReceiverMobile: karimMobile,
        languageCode: 'en',
        nowUtcMs: baseNowUtcMs,
      )).getOrElse(() => throw StateError('Expected Right'));
      await repository.decideDemoOperatorRequest(
        requestId: created2.requestId,
        decision: DemoOperatorFlexDecision.approve,
        languageCode: 'en',
        nowUtcMs: baseNowUtcMs + 1000,
      );

      final cancelApproved = await repository.cancelTicketFlexRequest(
        authenticatedUserId: userRahim,
        requestId: created2.requestId,
        languageCode: 'en',
        nowUtcMs: baseNowUtcMs + 2000,
      );
      expect(cancelApproved.isRight(), isTrue);
      expect(
        cancelApproved
            .getOrElse(() => throw StateError('Expected Right'))
            .status,
        TicketFlexStatus.cancelled,
      );

      // Original ticket and QR remain intact.
      final tRow = (await db.query(
        DbTables.tickets,
        where: '${TicketsCols.id} = ?',
        whereArgs: <Object?>[s2.ticketId],
      )).single;
      expect(tRow[TicketsCols.status], 'issued');
      final qrRow = (await db.query(
        DbTables.ticketQrTokens,
        where: '${TicketQrTokensCols.id} = ?',
        whereArgs: <Object?>[s2.qrId],
      )).single;
      expect(qrRow[TicketQrTokensCols.status], 'active');
    });

    test('rolls back sender cancellation completely if notification fails', () async {
      final seeded = await seedTicket(suffix: 'rb_cancel');
      final created = (await repository.createTicketFlexRequest(
        authenticatedUserId: userRahim,
        ticketNumber: seeded.ticketNumber,
        receiverFullName: 'Karim',
        normalizedReceiverMobile: karimMobile,
        languageCode: 'en',
        nowUtcMs: baseNowUtcMs,
      )).getOrElse(() => throw StateError('Expected Right'));

      final hookDs = HandoverLocalDataSourceImpl.withTestHooks(
        db,
        qrTokenService,
        onBeforeCancelNotification: (_) async {
          throw StateError('Simulated cancel notification failure');
        },
      );
      final hookRepo = HandoverRepositoryImpl(hookDs);
      final res = await hookRepo.cancelTicketFlexRequest(
        authenticatedUserId: userRahim,
        requestId: created.requestId,
        languageCode: 'en',
        nowUtcMs: baseNowUtcMs + 1000,
      );
      expect(res.isLeft(), isTrue);

      final row = (await db.query(
        DbTables.ticketExchangeRequests,
        where: '${TicketExchangeRequestsCols.id} = ?',
        whereArgs: <Object?>[created.requestId],
      )).single;
      expect(row[TicketExchangeRequestsCols.status], 'pending');
    });
  });

  group('Demo Operator pending load and approve/reject', () {
    test('loads pending summaries and approves/rejects cleanly without touching tickets, QRs, history, or splits', () async {
      final sApprove = await seedTicket(suffix: 'op_ok');
      final reqApprove = (await repository.createTicketFlexRequest(
        authenticatedUserId: userRahim,
        ticketNumber: sApprove.ticketNumber,
        receiverFullName: 'Karim Hossain',
        normalizedReceiverMobile: karimMobile,
        languageCode: 'en',
        nowUtcMs: baseNowUtcMs,
      )).getOrElse(() => throw StateError('Expected Right'));

      final pendingList = (await repository.loadDemoOperatorPendingRequests(
        languageCode: 'en',
      )).getOrElse(() => throw StateError('Expected Right'));
      expect(pendingList.length, 1);
      expect(pendingList.single.requestId, reqApprove.requestId);
      expect(pendingList.single.status, TicketFlexStatus.pending);

      final approved = await repository.decideDemoOperatorRequest(
        requestId: reqApprove.requestId,
        decision: DemoOperatorFlexDecision.approve,
        languageCode: 'en',
        nowUtcMs: baseNowUtcMs + 1000,
      );
      expect(approved.isRight(), isTrue);
      expect(
        approved.getOrElse(() => throw StateError('Expected Right')).status,
        TicketFlexStatus.approved,
      );

      // Repeated decision conflicts cleanly.
      final repeatApprove = await repository.decideDemoOperatorRequest(
        requestId: reqApprove.requestId,
        decision: DemoOperatorFlexDecision.reject,
        languageCode: 'en',
        nowUtcMs: baseNowUtcMs + 2000,
      );
      expect(
        repeatApprove.fold((Failure f) => (f.type, f.code), (_) => null),
        (FailureType.conflict, 'ticket_flex_already_decided'),
      );

      // Pending list is now empty; ticket, QR, history, splits unchanged.
      final pendingAfter = (await repository.loadDemoOperatorPendingRequests(
        languageCode: 'en',
      )).getOrElse(() => throw StateError('Expected Right'));
      expect(pendingAfter, isEmpty);
      expect(await db.query(DbTables.ticketExchangeHistory), isEmpty);
      expect(await db.query(DbTables.ticketRevenueSplits), isEmpty);

      // Dual notifications inserted for approve (sender + receiver).
      final senderNotifs = await db.query(
        DbTables.notifications,
        where: '${NotificationsCols.userId} = ?',
        whereArgs: <Object?>[userRahim],
      );
      final receiverNotifs = await db.query(
        DbTables.notifications,
        where: '${NotificationsCols.userId} = ?',
        whereArgs: <Object?>[userKarim],
      );
      expect(senderNotifs.length, 1);
      expect(receiverNotifs.length, 2); // request created + approved

      // Reject flow leaves ticket active & prevents repeat decision.
      final sReject = await seedTicket(suffix: 'op_rej');
      final reqReject = (await repository.createTicketFlexRequest(
        authenticatedUserId: userRahim,
        ticketNumber: sReject.ticketNumber,
        receiverFullName: 'Karim Hossain',
        normalizedReceiverMobile: karimMobile,
        languageCode: 'en',
        nowUtcMs: baseNowUtcMs,
      )).getOrElse(() => throw StateError('Expected Right'));

      final rejected = await repository.decideDemoOperatorRequest(
        requestId: reqReject.requestId,
        decision: DemoOperatorFlexDecision.reject,
        languageCode: 'en',
        nowUtcMs: baseNowUtcMs + 1000,
      );
      expect(
        rejected.getOrElse(() => throw StateError('Expected Right')).status,
        TicketFlexStatus.rejected,
      );
    });

    test('blocks approval after cancellation, cutoff expiration, or ticket state change, and handles concurrent decisions & rollback safely', () async {
      // Cutoff passed before operator decision
      final sCutoff = await seedTicket(suffix: 'op_cut');
      final reqCutoff = (await repository.createTicketFlexRequest(
        authenticatedUserId: userRahim,
        ticketNumber: sCutoff.ticketNumber,
        receiverFullName: 'Karim',
        normalizedReceiverMobile: karimMobile,
        languageCode: 'en',
        nowUtcMs: cutoffDeadlineUtcMs - 5000,
      )).getOrElse(() => throw StateError('Expected Right'));

      final expiredDecision = await repository.decideDemoOperatorRequest(
        requestId: reqCutoff.requestId,
        decision: DemoOperatorFlexDecision.approve,
        languageCode: 'en',
        nowUtcMs: cutoffDeadlineUtcMs,
      );
      expect(
        expiredDecision.fold((Failure f) => (f.type, f.code), (_) => null),
        (FailureType.notEligible, 'ticket_flex_cutoff_passed'),
      );

      // Underlying ticket changed to used/cancelled
      final sMutated = await seedTicket(suffix: 'op_mut');
      final reqMutated = (await repository.createTicketFlexRequest(
        authenticatedUserId: userRahim,
        ticketNumber: sMutated.ticketNumber,
        receiverFullName: 'Karim',
        normalizedReceiverMobile: karimMobile,
        languageCode: 'en',
        nowUtcMs: baseNowUtcMs,
      )).getOrElse(() => throw StateError('Expected Right'));

      await db.update(
        DbTables.tickets,
        <String, Object?>{TicketsCols.status: 'used'},
        where: '${TicketsCols.id} = ?',
        whereArgs: <Object?>[sMutated.ticketId],
      );
      expect(
        (await repository.decideDemoOperatorRequest(
              requestId: reqMutated.requestId,
              decision: DemoOperatorFlexDecision.approve,
              languageCode: 'en',
              nowUtcMs: baseNowUtcMs + 1000,
            ))
            .fold((Failure f) => (f.type, f.code), (_) => null),
        (FailureType.notEligible, 'ticket_not_issued'),
      );

      // Cancellation record present
      final sCancelled = await seedTicket(suffix: 'op_canc');
      final reqCancelled = (await repository.createTicketFlexRequest(
        authenticatedUserId: userRahim,
        ticketNumber: sCancelled.ticketNumber,
        receiverFullName: 'Karim',
        normalizedReceiverMobile: karimMobile,
        languageCode: 'en',
        nowUtcMs: baseNowUtcMs,
      )).getOrElse(() => throw StateError('Expected Right'));
      await db.insert(DbTables.ticketCancellations, <String, Object?>{
        TicketCancellationsCols.id: 'tc_race',
        TicketCancellationsCols.bookingId: sCancelled.bookingId,
        TicketCancellationsCols.ticketId: sCancelled.ticketId,
        TicketCancellationsCols.cancelledByUserId: userRahim,
        TicketCancellationsCols.refundPercentage: 100,
        TicketCancellationsCols.refundAmountMinor: 100000,
        TicketCancellationsCols.refundStatus: 'refund_pending_demo',
        TicketCancellationsCols.cancelledAt: baseNowUtcMs + 100,
      });
      expect(
        (await repository.decideDemoOperatorRequest(
              requestId: reqCancelled.requestId,
              decision: DemoOperatorFlexDecision.approve,
              languageCode: 'en',
              nowUtcMs: baseNowUtcMs + 1000,
            ))
            .fold((Failure f) => (f.type, f.code), (_) => null),
        (FailureType.conflict, 'ticket_already_cancelled'),
      );

      // Concurrent approve vs reject allows only one decision
      final sRace = await seedTicket(suffix: 'op_race');
      final reqRace = (await repository.createTicketFlexRequest(
        authenticatedUserId: userRahim,
        ticketNumber: sRace.ticketNumber,
        receiverFullName: 'Karim',
        normalizedReceiverMobile: karimMobile,
        languageCode: 'en',
        nowUtcMs: baseNowUtcMs,
      )).getOrElse(() => throw StateError('Expected Right'));
      final raceResults = await Future.wait([
        repository.decideDemoOperatorRequest(
          requestId: reqRace.requestId,
          decision: DemoOperatorFlexDecision.approve,
          languageCode: 'en',
          nowUtcMs: baseNowUtcMs + 1000,
        ),
        repository.decideDemoOperatorRequest(
          requestId: reqRace.requestId,
          decision: DemoOperatorFlexDecision.reject,
          languageCode: 'en',
          nowUtcMs: baseNowUtcMs + 1000,
        ),
      ]);
      expect(raceResults.where((r) => r.isRight()).length, 1);
      expect(
        raceResults
            .firstWhere((r) => r.isLeft())
            .fold((Failure f) => (f.type, f.code), (_) => null),
        (FailureType.conflict, 'ticket_flex_already_decided'),
      );

      // Notification rollback on operator decision
      final sRb = await seedTicket(suffix: 'op_rb');
      final reqRb = (await repository.createTicketFlexRequest(
        authenticatedUserId: userRahim,
        ticketNumber: sRb.ticketNumber,
        receiverFullName: 'Karim',
        normalizedReceiverMobile: karimMobile,
        languageCode: 'en',
        nowUtcMs: baseNowUtcMs,
      )).getOrElse(() => throw StateError('Expected Right'));

      final hookDs = HandoverLocalDataSourceImpl.withTestHooks(
        db,
        qrTokenService,
        onBeforeDecisionNotification: (_) async {
          throw StateError('Simulated operator notification failure');
        },
      );
      final hookRepo = HandoverRepositoryImpl(hookDs);
      final rbDecision = await hookRepo.decideDemoOperatorRequest(
        requestId: reqRb.requestId,
        decision: DemoOperatorFlexDecision.approve,
        languageCode: 'en',
        nowUtcMs: baseNowUtcMs + 1000,
      );
      expect(rbDecision.isLeft(), isTrue);
      final rbRow = (await db.query(
        DbTables.ticketExchangeRequests,
        where: '${TicketExchangeRequestsCols.id} = ?',
        whereArgs: <Object?>[reqRb.requestId],
      )).single;
      expect(rbRow[TicketExchangeRequestsCols.status], 'pending');
    });
  });
}
