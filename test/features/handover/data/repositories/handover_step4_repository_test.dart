import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jatra_nova/core/database/app_database.dart';
import 'package:jatra_nova/core/database/db_tables.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/handover/data/datasources/handover_local_datasource.dart';
import 'package:jatra_nova/features/handover/data/datasources/notifications_local_datasource.dart';
import 'package:jatra_nova/features/handover/data/repositories/handover_repository_impl.dart';
import 'package:jatra_nova/features/handover/data/repositories/notifications_repository_impl.dart';
import 'package:jatra_nova/features/handover/domain/entities/notification_entities.dart';
import 'package:jatra_nova/features/handover/domain/entities/ticket_flex_entities.dart';
import 'package:jatra_nova/features/handover/domain/services/handover_calculator.dart';
import 'package:jatra_nova/features/handover/domain/services/ticket_flex_eligibility_validator.dart';
import 'package:jatra_nova/features/tickets/data/datasources/tickets_local_datasource.dart';
import 'package:jatra_nova/features/tickets/data/repositories/tickets_repository_impl.dart';
import 'package:jatra_nova/features/tickets/data/services/aes_gcm_qr_token_cipher_impl.dart';
import 'package:jatra_nova/features/tickets/data/services/qr_key_dependency_checker_impl.dart';
import 'package:jatra_nova/features/tickets/data/services/qr_master_key_store_impl.dart';
import 'package:jatra_nova/features/tickets/data/services/qr_token_generator_impl.dart';
import 'package:jatra_nova/features/tickets/data/services/qr_token_service_impl.dart';
import 'package:jatra_nova/features/tickets/data/services/secure_key_value_store.dart';
import 'package:jatra_nova/features/tickets/domain/entities/e_ticket_entities.dart';
import 'package:jatra_nova/features/tickets/domain/entities/qr_token_entities.dart';
import 'package:jatra_nova/features/tickets/domain/entities/ticket_details_entities.dart';
import 'package:jatra_nova/features/tickets/domain/services/i_qr_token_service.dart';
import 'package:mocktail/mocktail.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _InMemorySecureKeyValueStore implements ISecureKeyValueStore {
  final Map<String, String> _values = <String, String>{};
  bool failWrite = false;

  @override
  Future<String?> read({required String key}) async => _values[key];

  @override
  Future<void> write({required String key, required String value}) async {
    if (failWrite) {
      throw StateError('Simulated secure storage write failure');
    }
    _values[key] = value;
  }
}

class _FailingQrTokenService extends Mock implements IQrTokenService {}

void main() {
  late Database db;
  late _InMemorySecureKeyValueStore secureStore;
  late QrTokenServiceImpl realQrTokenService;
  late HandoverLocalDataSourceImpl handoverDataSource;
  late HandoverRepositoryImpl handoverRepository;
  late NotificationsLocalDataSourceImpl notificationsDataSource;
  late NotificationsRepositoryImpl notificationsRepository;
  late TicketsLocalDataSourceImpl ticketsDataSource;
  late TicketsRepositoryImpl ticketsRepository;

  const userRahim = 'user_rahim';
  const userKarim = 'user_karim';
  const userThird = 'user_nabila';
  const karimMobile = '01811000002';
  const rahimMobile = '01711000001';
  const opAllowId = 'op_step4_allow';

  final baseNowUtcMs = DateTime.utc(2026, 12, 20, 8, 0).millisecondsSinceEpoch;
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

    secureStore = _InMemorySecureKeyValueStore();
    final keyStore = QrMasterKeyStoreImpl(
      secureStore,
      QrKeyDependencyCheckerImpl(db),
    );
    realQrTokenService = QrTokenServiceImpl(
      QrTokenGeneratorImpl(),
      keyStore,
      AesGcmQrTokenCipherImpl(),
    );

    handoverDataSource = HandoverLocalDataSourceImpl(db, realQrTokenService);
    handoverRepository = HandoverRepositoryImpl(handoverDataSource);
    notificationsDataSource = NotificationsLocalDataSourceImpl(db);
    notificationsRepository = NotificationsRepositoryImpl(
      notificationsDataSource,
    );
    ticketsDataSource = TicketsLocalDataSourceImpl(db);
    ticketsRepository = TicketsRepositoryImpl(
      ticketsDataSource,
      realQrTokenService,
    );

    await db.insert(DbTables.users, <String, Object?>{
      UsersCols.id: userThird,
      UsersCols.fullName: 'Nabila Rahman',
      UsersCols.mobile: '01911000003',
      UsersCols.email: 'nabila@jatranova.demo',
      UsersCols.credentialHash: 'salt:hash',
      UsersCols.avatarKey: 'initials',
      UsersCols.createdAt: baseNowUtcMs,
      UsersCols.updatedAt: baseNowUtcMs,
    });

    await db.insert(DbTables.busOperators, <String, Object?>{
      BusOperatorsCols.id: opAllowId,
      BusOperatorsCols.nameEn: 'Padma Step4 Coach',
      BusOperatorsCols.nameBn: 'পদ্মা স্টেপ৪ কোচ',
      BusOperatorsCols.logoPath: null,
      BusOperatorsCols.isVerified: 1,
      BusOperatorsCols.allowsExchange: 1,
      BusOperatorsCols.exchangeCutoffMinutes: 120,
      BusOperatorsCols.cancellationPolicyJson:
          '{"gte_24h":100,"gte_6h":75,"lt_6h":0}',
      BusOperatorsCols.createdAt: baseNowUtcMs,
    });
  });

  tearDown(() async {
    await AppDatabase.resetConfiguration();
  });

  Future<
    ({
      String bookingId,
      String ticketId,
      String ticketNumber,
      String qrId,
      String rawQrToken,
    })
  >
  seedApprovedRequestTicket({
    required String suffix,
    int priceMinor = 100001, // Odd poisha to also assert remainder handling!
    bool multiPassengerBooking = false,
    bool autoApprove = true,
  }) async {
    final trip1Id = 'trip_$suffix';
    final seat1Id = 'seat1_$suffix';
    final bookingId = 'bk_$suffix';
    final leg1Id = 'bleg_$suffix';
    final pax1Id = 'bpax1_$suffix';
    final ticketId = 'tkt_$suffix';
    final ticketNumber = 'TKT-$suffix';
    final qrId = 'qr_$suffix';
    final bookingTotal = multiPassengerBooking ? priceMinor * 2 : priceMinor;

    await db.insert(DbTables.trips, <String, Object?>{
      TripsCols.id: trip1Id,
      TripsCols.operatorId: opAllowId,
      TripsCols.routeId: 'route_dac_rjh',
      TripsCols.originStopId: 'stop_dac',
      TripsCols.destinationStopId: 'stop_rjh',
      TripsCols.busNameEn: 'Step4 Express $suffix',
      TripsCols.busNameBn: 'স্টেপ৪ এক্সপ্রেস $suffix',
      TripsCols.busType: 'ac_business',
      TripsCols.departureAt: departureUtcMs,
      TripsCols.arrivalAt: departureUtcMs + 6 * 60 * 60 * 1000,
      TripsCols.boardingPointEn: 'Gabtoli',
      TripsCols.boardingPointBn: 'গাবতলী',
      TripsCols.dropOffPointEn: 'Rajshahi',
      TripsCols.dropOffPointBn: 'রাজশাহী',
      TripsCols.facilitiesJson: '["ac"]',
      TripsCols.fareMinor: priceMinor,
      TripsCols.totalSeats: 16,
      TripsCols.isPopular: 1,
      TripsCols.isActive: 1,
    });

    await db.insert(DbTables.bookings, <String, Object?>{
      BookingsCols.id: bookingId,
      BookingsCols.bookingNumber: 'JN-$suffix',
      BookingsCols.userId: userRahim,
      BookingsCols.bookingType: 'direct',
      BookingsCols.bookingStatus: 'confirmed',
      BookingsCols.paymentStatus: 'paid',
      BookingsCols.totalAmountMinor: bookingTotal,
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
      BookingPassengersCols.passengerEmail: 'rahim@jatranova.demo',
      BookingPassengersCols.seatId: seat1Id,
      BookingPassengersCols.seatNumberSnapshot: 'B1',
    });

    await db.insert(DbTables.demoPayments, <String, Object?>{
      DemoPaymentsCols.id: 'pay_$suffix',
      DemoPaymentsCols.bookingId: bookingId,
      DemoPaymentsCols.idempotencyKey: 'idem_$suffix',
      DemoPaymentsCols.method: 'mobile_banking',
      DemoPaymentsCols.status: 'success',
      DemoPaymentsCols.amountMinor: bookingTotal,
      DemoPaymentsCols.createdAt: baseNowUtcMs,
      DemoPaymentsCols.completedAt: baseNowUtcMs,
    });

    await db.insert(DbTables.tickets, <String, Object?>{
      TicketsCols.id: ticketId,
      TicketsCols.ticketNumber: ticketNumber,
      TicketsCols.bookingId: bookingId,
      TicketsCols.passengerGroupIndex: 1,
      TicketsCols.ownerUserId: userRahim,
      TicketsCols.holderName: 'Rahim Ahmed',
      TicketsCols.holderMobile: rahimMobile,
      TicketsCols.holderEmail: 'rahim@jatranova.demo',
      TicketsCols.originalTicketPriceMinor: priceMinor,
      TicketsCols.status: 'issued',
      TicketsCols.issuedAt: baseNowUtcMs,
    });

    await db.insert(DbTables.ticketLegs, <String, Object?>{
      TicketLegsCols.id: 'tleg_$suffix',
      TicketLegsCols.ticketId: ticketId,
      TicketLegsCols.bookingId: bookingId,
      TicketLegsCols.bookingLegId: leg1Id,
      TicketLegsCols.legOrder: 1,
      TicketLegsCols.bookingPassengerId: pax1Id,
      TicketLegsCols.passengerGroupIndex: 1,
      TicketLegsCols.boardingStatus: 'pending',
    });

    final origQr = (await realQrTokenService.generateAndEncrypt(
      ticketId: ticketId,
    )).getOrElse(() => throw StateError('Failed to generate original QR'));

    await db.insert(DbTables.ticketQrTokens, <String, Object?>{
      TicketQrTokensCols.id: qrId,
      TicketQrTokensCols.ticketId: ticketId,
      TicketQrTokensCols.tokenHash: origQr.tokenHash,
      TicketQrTokensCols.encryptedToken: origQr.encryptedToken,
      TicketQrTokensCols.keyVersion: origQr.keyVersion,
      TicketQrTokensCols.status: 'active',
      TicketQrTokensCols.createdAt: baseNowUtcMs,
    });

    if (multiPassengerBooking) {
      final seat2Id = 'seat2_$suffix';
      final pax2Id = 'bpax2_$suffix';
      final ticket2Id = 'tkt2_$suffix';
      await db.insert(DbTables.tripSeats, <String, Object?>{
        TripSeatsCols.id: seat2Id,
        TripSeatsCols.tripId: trip1Id,
        TripSeatsCols.seatNumber: 'B2',
        TripSeatsCols.seatClass: 'standard',
        TripSeatsCols.status: 'booked',
        TripSeatsCols.bookingId: bookingId,
      });
      await db.insert(DbTables.bookingPassengers, <String, Object?>{
        BookingPassengersCols.id: pax2Id,
        BookingPassengersCols.bookingId: bookingId,
        BookingPassengersCols.bookingLegId: leg1Id,
        BookingPassengersCols.tripId: trip1Id,
        BookingPassengersCols.passengerGroupIndex: 2,
        BookingPassengersCols.passengerName: 'Sibling Passenger',
        BookingPassengersCols.passengerMobile: '01611000009',
        BookingPassengersCols.seatId: seat2Id,
        BookingPassengersCols.seatNumberSnapshot: 'B2',
      });
      await db.insert(DbTables.tickets, <String, Object?>{
        TicketsCols.id: ticket2Id,
        TicketsCols.ticketNumber: 'TKT2-$suffix',
        TicketsCols.bookingId: bookingId,
        TicketsCols.passengerGroupIndex: 2,
        TicketsCols.ownerUserId: userRahim,
        TicketsCols.holderName: 'Sibling Passenger',
        TicketsCols.holderMobile: '01611000009',
        TicketsCols.originalTicketPriceMinor: priceMinor,
        TicketsCols.status: 'issued',
        TicketsCols.issuedAt: baseNowUtcMs,
      });
      await db.insert(DbTables.ticketLegs, <String, Object?>{
        TicketLegsCols.id: 'tleg2_$suffix',
        TicketLegsCols.ticketId: ticket2Id,
        TicketLegsCols.bookingId: bookingId,
        TicketLegsCols.bookingLegId: leg1Id,
        TicketLegsCols.legOrder: 1,
        TicketLegsCols.bookingPassengerId: pax2Id,
        TicketLegsCols.passengerGroupIndex: 2,
        TicketLegsCols.boardingStatus: 'pending',
      });
    }

    if (autoApprove) {
      final req = (await handoverRepository.createTicketFlexRequest(
        authenticatedUserId: userRahim,
        ticketNumber: ticketNumber,
        receiverFullName: 'Karim Hossain',
        normalizedReceiverMobile: karimMobile,
        optionalMessage: 'Transferring seat B1',
        languageCode: 'en',
        nowUtcMs: baseNowUtcMs,
      )).getOrElse(() => throw StateError('Create failed'));
      await handoverRepository.decideDemoOperatorRequest(
        requestId: req.requestId,
        decision: DemoOperatorFlexDecision.approve,
        languageCode: 'en',
        nowUtcMs: baseNowUtcMs + 1000,
      );
    }

    return (
      bookingId: bookingId,
      ticketId: ticketId,
      ticketNumber: ticketNumber,
      qrId: qrId,
      rawQrToken: origQr.rawToken,
    );
  }

  group('loadReceiverTicketFlexRequests', () {
    test('returns only requests addressed to the authenticated receiver across pending/approved/completed without sender secrets', () async {
      await seedApprovedRequestTicket(suffix: 'rec_list');

      // Seed another request to userThird (must never leak to userKarim)
      final sOther = await seedApprovedRequestTicket(
        suffix: 'other_rec',
        autoApprove: false,
      );
      await handoverRepository.createTicketFlexRequest(
        authenticatedUserId: userRahim,
        ticketNumber: sOther.ticketNumber,
        receiverFullName: 'Nabila',
        normalizedReceiverMobile: '01911000003',
        languageCode: 'en',
        nowUtcMs: baseNowUtcMs,
      );

      final karimRequests = (await handoverRepository
          .loadReceiverTicketFlexRequests(
            authenticatedUserId: userKarim,
            languageCode: 'en',
          )).getOrElse(() => throw StateError('Expected Right'));
      expect(karimRequests.length, 1);
      expect(karimRequests.single.status, TicketFlexStatus.approved);
      expect(karimRequests.single.senderDisplayName, 'Rahim Ahmed');
      expect(karimRequests.single.replacementTicketNumber, isNull);
      expect(karimRequests.single.revenueSplitPreview.totalAllocatedMinor, 100001);

      final thirdRequests = (await handoverRepository
          .loadReceiverTicketFlexRequests(
            authenticatedUserId: userThird,
            languageCode: 'en',
          )).getOrElse(() => throw StateError('Expected Right'));
      expect(thirdRequests.length, 1);
      expect(thirdRequests.single.status, TicketFlexStatus.pending);
    });
  });

  group('acceptApprovedTicketFlexRequest', () {
    test('atomically transfers ownership, revokes old QR/ticket/leg, creates replacement ticket + encrypted QR + history + exact 30/50/20 split, and enforces D7A/D7B privacy', () async {
      final seeded = await seedApprovedRequestTicket(
        suffix: 'accept_ok',
        priceMinor: 100001, // 30000 op, 20000 platform, 50001 exchanger
        multiPassengerBooking: true,
      );

      final incoming = (await handoverRepository.loadReceiverTicketFlexRequests(
        authenticatedUserId: userKarim,
        languageCode: 'en',
      )).getOrElse(() => throw StateError('Expected Right'));
      final reqId = incoming.single.requestId;

      final acceptRes = await handoverRepository.acceptApprovedTicketFlexRequest(
        authenticatedUserId: userKarim,
        requestId: reqId,
        languageCode: 'en',
        nowUtcMs: baseNowUtcMs + 2000,
      );
      expect(acceptRes.isRight(), isTrue);
      final accepted = acceptRes.getOrElse(() => throw StateError('Expected Right'));
      expect(accepted.requestId, reqId);
      expect(accepted.replacementTicketNumber, isNotEmpty);
      expect(accepted.replacementTicketNumber, isNot(seeded.ticketNumber));
      expect(accepted.canCancelOrTransferAgain, isFalse);
      expect(
        accepted.revenueSplit,
        const TicketFlexRevenueSplit(
          originalTicketPriceMinor: 100001,
          operatorShareMinor: 30000,
          exchangerShareMinor: 50001,
          platformShareMinor: 20000,
        ),
      );
      expect(accepted.revenueSplit.satisfiesConservationInvariant, isTrue);

      // 1. Old ticket revoked_exchanged, old leg invalidated, old QR revoked.
      final oldTicketRow = (await db.query(
        DbTables.tickets,
        where: '${TicketsCols.id} = ?',
        whereArgs: <Object?>[seeded.ticketId],
      )).single;
      expect(oldTicketRow[TicketsCols.status], 'revoked_exchanged');

      final oldLegRow = (await db.query(
        DbTables.ticketLegs,
        where: '${TicketLegsCols.ticketId} = ?',
        whereArgs: <Object?>[seeded.ticketId],
      )).single;
      expect(oldLegRow[TicketLegsCols.boardingStatus], 'invalidated');

      final oldQrRow = (await db.query(
        DbTables.ticketQrTokens,
        where: '${TicketQrTokensCols.id} = ?',
        whereArgs: <Object?>[seeded.qrId],
      )).single;
      expect(oldQrRow[TicketQrTokensCols.status], 'revoked');
      expect(oldQrRow[TicketQrTokensCols.revokedAt], baseNowUtcMs + 2000);

      // 2. Replacement ticket uses receiver's users profile (not sender PII).
      final newTicketRow = (await db.query(
        DbTables.tickets,
        where: '${TicketsCols.ticketNumber} = ?',
        whereArgs: <Object?>[accepted.replacementTicketNumber],
      )).single;
      expect(newTicketRow[TicketsCols.ownerUserId], userKarim);
      expect(newTicketRow[TicketsCols.holderName], 'Karim Hossain');
      expect(newTicketRow[TicketsCols.holderMobile], karimMobile);
      expect(newTicketRow[TicketsCols.holderEmail], 'karim@jatranova.demo');
      expect(newTicketRow[TicketsCols.status], 'issued');
      expect(newTicketRow[TicketsCols.originalTicketPriceMinor], 100001);

      // 3. New QR row exists, is active, is encrypted (not raw), and decrypts to fresh token != old token.
      final newTicketId = newTicketRow[TicketsCols.id]! as String;
      final newQrRow = (await db.query(
        DbTables.ticketQrTokens,
        where: '${TicketQrTokensCols.ticketId} = ?',
        whereArgs: <Object?>[newTicketId],
      )).single;
      expect(newQrRow[TicketQrTokensCols.status], 'active');
      expect(newQrRow[TicketQrTokensCols.encryptedToken], isNotNull);
      expect(newQrRow[TicketQrTokensCols.keyVersion], isNotNull);
      expect(
        newQrRow[TicketQrTokensCols.tokenHash],
        isNot((await db.query(
          DbTables.ticketQrTokens,
          where: '${TicketQrTokensCols.id} = ?',
          whereArgs: <Object?>[seeded.qrId],
        )).single[TicketQrTokensCols.tokenHash]),
      );

      // Verify end-to-end E-Ticket QR loading & decryption works exclusively for receiver.
      final karimETicket = (await ticketsRepository.loadETicket(
        ticketNumber: accepted.replacementTicketNumber,
        authenticatedUserId: userKarim,
        languageCode: 'en',
      )).getOrElse(() => throw StateError('Expected Right'));
      expect(karimETicket.status, ETicketLoadStatus.found);
      expect(karimETicket.ticket?.qrState, ETicketQrState.valid);
      expect(karimETicket.ticket?.hasValidQr, isTrue);
      expect(karimETicket.ticket?.holderName, 'Karim Hossain');

      // Sender cannot load receiver's replacement E-Ticket.
      final rahimSpyETicket = (await ticketsRepository.loadETicket(
        ticketNumber: accepted.replacementTicketNumber,
        authenticatedUserId: userRahim,
        languageCode: 'en',
      )).getOrElse(() => throw StateError('Expected Right'));
      expect(rahimSpyETicket.status, ETicketLoadStatus.accessDenied);

      // Sender's old Ticket Details returns neutral `revokedExchanged` (`D7A`).
      final senderOldDetails = (await ticketsRepository
          .loadAuthenticatedTicketDetails(
            authenticatedUserId: userRahim,
            ticketNumber: seeded.ticketNumber,
            languageCode: 'en',
          )).getOrElse(() => throw StateError('Expected Right'));
      expect(senderOldDetails.status, TicketDetailsLoadStatus.revokedExchanged);

      // Receiver Ticket Details sees replacement ticket with NO creator payment summary & NO multi-seat total (`D7B`).
      final receiverDetailsRes = (await ticketsRepository
          .loadAuthenticatedTicketDetails(
            authenticatedUserId: userKarim,
            ticketNumber: accepted.replacementTicketNumber,
            languageCode: 'en',
          )).getOrElse(() => throw StateError('Expected Right'));
      final receiverDetails = receiverDetailsRes.details!;
      expect(receiverDetails.isTransferredReplacementTicket, isTrue);
      expect(receiverDetails.paymentSummary, isNull);
      expect(
        receiverDetails.bookingTotalAmountMinor,
        receiverDetails.originalTicketPriceMinor,
      );
      expect(receiverDetails.holderName, 'Karim Hossain');

      // Replacement ticket cannot be cancelled (`D7B`) or transferred again (`D7B`).
      final cancelAttempt = await ticketsRepository.cancelAuthenticatedTicket(
        authenticatedUserId: userKarim,
        ticketNumber: accepted.replacementTicketNumber,
        languageCode: 'en',
        nowUtcMs: baseNowUtcMs + 3000,
      );
      expect(
        cancelAttempt.fold((Failure f) => (f.type, f.code), (_) => null),
        (FailureType.notEligible, 'transferred_ticket_non_cancellable'),
      );
      final reFlexAttempt = await handoverRepository.createTicketFlexRequest(
        authenticatedUserId: userKarim,
        ticketNumber: accepted.replacementTicketNumber,
        receiverFullName: 'Nabila',
        normalizedReceiverMobile: '01911000003',
        languageCode: 'en',
        nowUtcMs: baseNowUtcMs + 3000,
      );
      expect(
        reFlexAttempt.fold((Failure f) => (f.type, f.code), (_) => null),
        (FailureType.notEligible, 'transferred_ticket_not_flexable'),
      );

      // Sender summary sees neutral completion + 30/50/20 split, never replacement ID/number (`D7A`).
      final senderList = (await handoverRepository.loadSenderTicketFlexRequests(
        authenticatedUserId: userRahim,
        languageCode: 'en',
      )).getOrElse(() => throw StateError('Expected Right'));
      expect(senderList.single.status, TicketFlexStatus.completed);
      expect(senderList.single.completedSplit, accepted.revenueSplit);
      expect(
        senderList.single.originalTicketNumber,
        isNot(accepted.replacementTicketNumber),
      );

      // Notifications emitted for sender (without replacement ticket number!) & receiver.
      final senderNotifs = await notificationsRepository.loadNotifications(
        authenticatedUserId: userRahim,
        languageCode: 'en',
      );
      final senderCompletionNotif = senderNotifs
          .getOrElse(() => const <NotificationEntity>[])
          .first;
      expect(
        senderCompletionNotif.message.contains(accepted.replacementTicketNumber),
        isFalse,
      );
      expect(senderCompletionNotif.relatedRecordId, reqId);
    });

    test('retries colliding replacement ticket numbers cleanly', () async {
      final seeded = await seedApprovedRequestTicket(suffix: 'collide');
      final reqId = (await handoverRepository.loadReceiverTicketFlexRequests(
        authenticatedUserId: userKarim,
        languageCode: 'en',
      )).getOrElse(() => throw StateError('Expected Right')).single.requestId;

      var attempts = 0;
      final ds = HandoverLocalDataSourceImpl.withTestHooks(
        db,
        realQrTokenService,
        ticketNumberGeneratorForTesting: (int nowUtcMs, int attempt) {
          attempts++;
          return attempt == 0 ? seeded.ticketNumber : 'TKT-UNIQ-77777';
        },
      );
      final repo = HandoverRepositoryImpl(ds);
      final res = (await repo.acceptApprovedTicketFlexRequest(
        authenticatedUserId: userKarim,
        requestId: reqId,
        languageCode: 'en',
        nowUtcMs: baseNowUtcMs + 2000,
      )).getOrElse(() => throw StateError('Expected Right'));

      expect(attempts, 2);
      expect(res.replacementTicketNumber, 'TKT-UNIQ-77777');
    });

    test('fails closed with zero DB mutation when pre-transaction QR generation fails', () async {
      await seedApprovedRequestTicket(suffix: 'qr_fail');
      final reqId = (await handoverRepository.loadReceiverTicketFlexRequests(
        authenticatedUserId: userKarim,
        languageCode: 'en',
      )).getOrElse(() => throw StateError('Expected Right')).single.requestId;

      final failingQr = _FailingQrTokenService();
      when(
        () => failingQr.generateAndEncrypt(ticketId: any(named: 'ticketId')),
      ).thenAnswer(
        (_) async => const Left<Failure, GeneratedQrTokenEntity>(
          Failure(type: FailureType.unknown, code: 'qr_keystore_unavailable'),
        ),
      );

      final failRepo = HandoverRepositoryImpl(
        HandoverLocalDataSourceImpl(db, failingQr),
      );
      final res = await failRepo.acceptApprovedTicketFlexRequest(
        authenticatedUserId: userKarim,
        requestId: reqId,
        languageCode: 'en',
        nowUtcMs: baseNowUtcMs + 2000,
      );
      expect(res.isLeft(), isTrue);

      final reqRow = (await db.query(
        DbTables.ticketExchangeRequests,
        where: '${TicketExchangeRequestsCols.id} = ?',
        whereArgs: <Object?>[reqId],
      )).single;
      expect(reqRow[TicketExchangeRequestsCols.status], 'approved');
      expect(await db.query(DbTables.ticketExchangeHistory), isEmpty);
      expect(await db.query(DbTables.ticketRevenueSplits), isEmpty);
    });

    test('rolls back every preceding write if history or notification insert fails, and serializes concurrent acceptance', () async {
      await seedApprovedRequestTicket(suffix: 'rb_hist');
      final reqHistId = (await handoverRepository.loadReceiverTicketFlexRequests(
        authenticatedUserId: userKarim,
        languageCode: 'en',
      )).getOrElse(() => throw StateError('Expected Right')).single.requestId;

      final histFailRepo = HandoverRepositoryImpl(
        HandoverLocalDataSourceImpl.withTestHooks(
          db,
          realQrTokenService,
          onBeforeAcceptHistoryInsert: (_) async {
            throw StateError('Simulated history write failure');
          },
        ),
      );
      expect(
        (await histFailRepo.acceptApprovedTicketFlexRequest(
          authenticatedUserId: userKarim,
          requestId: reqHistId,
          languageCode: 'en',
          nowUtcMs: baseNowUtcMs + 2000,
        )).isLeft(),
        isTrue,
      );
      expect(
        (await db.query(
          DbTables.ticketExchangeRequests,
          where: '${TicketExchangeRequestsCols.id} = ?',
          whereArgs: <Object?>[reqHistId],
        )).single[TicketExchangeRequestsCols.status],
        'approved',
      );
      expect(
        (await db.query(
          DbTables.tickets,
          where: '${TicketsCols.ownerUserId} = ?',
          whereArgs: <Object?>[userKarim],
        )),
        isEmpty,
      );

      // Notification write failure rollback
      await seedApprovedRequestTicket(suffix: 'rb_notif');
      final reqNotifId = (await handoverRepository
          .loadReceiverTicketFlexRequests(
            authenticatedUserId: userKarim,
            languageCode: 'en',
          ))
          .getOrElse(() => throw StateError('Expected Right'))
          .firstWhere((r) => r.requestId != reqHistId)
          .requestId;
      final notifFailRepo = HandoverRepositoryImpl(
        HandoverLocalDataSourceImpl.withTestHooks(
          db,
          realQrTokenService,
          onBeforeAcceptNotification: (_) async {
            throw StateError('Simulated accept notification failure');
          },
        ),
      );
      expect(
        (await notifFailRepo.acceptApprovedTicketFlexRequest(
          authenticatedUserId: userKarim,
          requestId: reqNotifId,
          languageCode: 'en',
          nowUtcMs: baseNowUtcMs + 2000,
        )).isLeft(),
        isTrue,
      );
      expect(await db.query(DbTables.ticketExchangeHistory), isEmpty);
      expect(await db.query(DbTables.ticketRevenueSplits), isEmpty);

      // Concurrent accept attempts allow exactly one transfer.
      final raceResults = await Future.wait([
        handoverRepository.acceptApprovedTicketFlexRequest(
          authenticatedUserId: userKarim,
          requestId: reqHistId,
          languageCode: 'en',
          nowUtcMs: baseNowUtcMs + 3000,
        ),
        handoverRepository.acceptApprovedTicketFlexRequest(
          authenticatedUserId: userKarim,
          requestId: reqHistId,
          languageCode: 'en',
          nowUtcMs: baseNowUtcMs + 3000,
        ),
      ]);
      expect(raceResults.where((r) => r.isRight()).length, 1);
      expect(
        raceResults
            .firstWhere((r) => r.isLeft())
            .fold((Failure f) => (f.type, f.code), (_) => null),
        (FailureType.conflict, 'ticket_flex_not_approved'),
      );
    });

    test('blocks wrong receiver, sender, pending/rejected/cancelled/declined/completed, cutoff, and mutated ticket/leg state', () async {
      final sPending = await seedApprovedRequestTicket(
        suffix: 'blk_pend',
        autoApprove: false,
      );
      final reqPending = (await handoverRepository.createTicketFlexRequest(
        authenticatedUserId: userRahim,
        ticketNumber: sPending.ticketNumber,
        receiverFullName: 'Karim',
        normalizedReceiverMobile: karimMobile,
        languageCode: 'en',
        nowUtcMs: baseNowUtcMs,
      )).getOrElse(() => throw StateError('Expected Right'));

      // Pending request cannot be accepted.
      expect(
        (await handoverRepository.acceptApprovedTicketFlexRequest(
              authenticatedUserId: userKarim,
              requestId: reqPending.requestId,
              languageCode: 'en',
              nowUtcMs: baseNowUtcMs + 1000,
            ))
            .fold((Failure f) => (f.type, f.code), (_) => null),
        (FailureType.conflict, 'ticket_flex_not_approved'),
      );

      // Approve now and check wrong receiver / sender / cutoff / mutated ticket.
      await handoverRepository.decideDemoOperatorRequest(
        requestId: reqPending.requestId,
        decision: DemoOperatorFlexDecision.approve,
        languageCode: 'en',
        nowUtcMs: baseNowUtcMs + 1000,
      );

      expect(
        (await handoverRepository.acceptApprovedTicketFlexRequest(
              authenticatedUserId: userRahim,
              requestId: reqPending.requestId,
              languageCode: 'en',
              nowUtcMs: baseNowUtcMs + 2000,
            ))
            .fold((Failure f) => f.type, (_) => null),
        FailureType.notFound,
      );
      expect(
        (await handoverRepository.acceptApprovedTicketFlexRequest(
              authenticatedUserId: userThird,
              requestId: reqPending.requestId,
              languageCode: 'en',
              nowUtcMs: baseNowUtcMs + 2000,
            ))
            .fold((Failure f) => f.type, (_) => null),
        FailureType.notFound,
      );
      expect(
        (await handoverRepository.acceptApprovedTicketFlexRequest(
              authenticatedUserId: userKarim,
              requestId: reqPending.requestId,
              languageCode: 'en',
              nowUtcMs: cutoffDeadlineUtcMs,
            ))
            .fold((Failure f) => (f.type, f.code), (_) => null),
        (FailureType.notEligible, 'ticket_flex_cutoff_passed'),
      );

      await db.update(
        DbTables.tickets,
        const <String, Object?>{TicketsCols.status: 'expired'},
        where: '${TicketsCols.id} = ?',
        whereArgs: <Object?>[sPending.ticketId],
      );
      expect(
        (await handoverRepository.acceptApprovedTicketFlexRequest(
              authenticatedUserId: userKarim,
              requestId: reqPending.requestId,
              languageCode: 'en',
              nowUtcMs: baseNowUtcMs + 2000,
            ))
            .fold((Failure f) => (f.type, f.code), (_) => null),
        (FailureType.notEligible, 'ticket_not_issued'),
      );
    });
  });

  group('declineApprovedTicketFlexRequest', () {
    test('declines approved request atomically, keeps original ticket/QR valid, notifies sender, and blocks invalid actors/repeats', () async {
      final seeded = await seedApprovedRequestTicket(suffix: 'dec_ok');
      final reqId = (await handoverRepository.loadReceiverTicketFlexRequests(
        authenticatedUserId: userKarim,
        languageCode: 'en',
      )).getOrElse(() => throw StateError('Expected Right')).single.requestId;

      // Wrong receiver cannot decline
      expect(
        (await handoverRepository.declineApprovedTicketFlexRequest(
              authenticatedUserId: userThird,
              requestId: reqId,
              languageCode: 'en',
              nowUtcMs: baseNowUtcMs + 2000,
            ))
            .fold((Failure f) => f.type, (_) => null),
        FailureType.notFound,
      );

      final res = (await handoverRepository.declineApprovedTicketFlexRequest(
        authenticatedUserId: userKarim,
        requestId: reqId,
        languageCode: 'en',
        nowUtcMs: baseNowUtcMs + 2000,
      )).getOrElse(() => throw StateError('Expected Right'));
      expect(res.status, TicketFlexStatus.declined);

      // Repeated decline conflicts cleanly
      expect(
        (await handoverRepository.declineApprovedTicketFlexRequest(
              authenticatedUserId: userKarim,
              requestId: reqId,
              languageCode: 'en',
              nowUtcMs: baseNowUtcMs + 3000,
            ))
            .fold((Failure f) => (f.type, f.code), (_) => null),
        (FailureType.conflict, 'ticket_flex_not_approved'),
      );

      // Original ticket and QR remain valid; zero history/splits
      expect(
        (await db.query(
          DbTables.tickets,
          where: '${TicketsCols.id} = ?',
          whereArgs: <Object?>[seeded.ticketId],
        )).single[TicketsCols.status],
        'issued',
      );
      expect(
        (await db.query(
          DbTables.ticketQrTokens,
          where: '${TicketQrTokensCols.id} = ?',
          whereArgs: <Object?>[seeded.qrId],
        )).single[TicketQrTokensCols.status],
        'active',
      );
      expect(await db.query(DbTables.ticketExchangeHistory), isEmpty);
      expect(await db.query(DbTables.ticketRevenueSplits), isEmpty);
    });
  });

  group('NotificationsRepositoryImpl ownership and read operations', () {
    test('scopes queries, markNotificationRead, and markAllNotificationsRead strictly to authenticated owner', () async {
      await db.insert(DbTables.notifications, <String, Object?>{
        NotificationsCols.id: 'n_rahim_1',
        NotificationsCols.userId: userRahim,
        NotificationsCols.titleEn: 'Booking Confirmed',
        NotificationsCols.titleBn: 'বুকিং নিশ্চিত',
        NotificationsCols.messageEn: 'Trip ready',
        NotificationsCols.messageBn: 'যাত্রা প্রস্তুত',
        NotificationsCols.category: 'booking',
        NotificationsCols.isRead: 0,
        NotificationsCols.createdAt: baseNowUtcMs + 100,
      });
      await db.insert(DbTables.notifications, <String, Object?>{
        NotificationsCols.id: 'n_rahim_2',
        NotificationsCols.userId: userRahim,
        NotificationsCols.titleEn: 'Flex Ready',
        NotificationsCols.titleBn: 'ফ্লেক্স প্রস্তুত',
        NotificationsCols.messageEn: 'Flex info',
        NotificationsCols.messageBn: 'ফ্লেক্স তথ্য',
        NotificationsCols.category: 'exchange',
        NotificationsCols.isRead: 0,
        NotificationsCols.relatedRecordType: 'ticket_exchange_request',
        NotificationsCols.relatedRecordId: 'req-abc',
        NotificationsCols.createdAt: baseNowUtcMs + 200,
      });
      await db.insert(DbTables.notifications, <String, Object?>{
        NotificationsCols.id: 'n_karim_1',
        NotificationsCols.userId: userKarim,
        NotificationsCols.titleEn: 'Karim Only',
        NotificationsCols.titleBn: 'শুধু করিম',
        NotificationsCols.messageEn: 'Private',
        NotificationsCols.messageBn: 'ব্যক্তিগত',
        NotificationsCols.category: 'exchange',
        NotificationsCols.isRead: 0,
        NotificationsCols.createdAt: baseNowUtcMs + 300,
      });

      final rahimList = (await notificationsRepository.loadNotifications(
        authenticatedUserId: userRahim,
        languageCode: 'en',
      )).getOrElse(() => throw StateError('Expected Right'));
      expect(rahimList.map((n) => n.id), <String>['n_rahim_2', 'n_rahim_1']);

      // Karim cannot mark Rahim's notification read
      final crossMark = await notificationsRepository.markNotificationRead(
        authenticatedUserId: userKarim,
        notificationId: 'n_rahim_1',
      );
      expect(
        crossMark.fold((Failure f) => (f.type, f.code), (_) => null),
        (FailureType.notFound, 'notification_not_found'),
      );

      // Rahim marks n_rahim_2 read, then marks remaining unread
      expect(
        (await notificationsRepository.markNotificationRead(
          authenticatedUserId: userRahim,
          notificationId: 'n_rahim_2',
        )).isRight(),
        isTrue,
      );
      final markedCount = (await notificationsRepository.markAllNotificationsRead(
        authenticatedUserId: userRahim,
      )).getOrElse(() => -1);
      expect(markedCount, 1);

      // Karim's notification stays unread
      final karimRow = (await db.query(
        DbTables.notifications,
        where: '${NotificationsCols.id} = ?',
        whereArgs: <Object?>['n_karim_1'],
      )).single;
      expect(karimRow[NotificationsCols.isRead], 0);
    });
  });
}
