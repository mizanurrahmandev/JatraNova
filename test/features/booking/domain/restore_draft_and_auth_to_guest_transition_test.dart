import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jatra_nova/core/constants/preference_keys.dart';
import 'package:jatra_nova/core/database/app_database.dart';
import 'package:jatra_nova/core/database/db_tables.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/core/utils/session_bloc.dart';
import 'package:jatra_nova/core/utils/session_state.dart';
import 'package:jatra_nova/features/authentication/domain/entities/user_entity.dart';
import 'package:jatra_nova/features/authentication/domain/repositories/i_auth_repository.dart';
import 'package:jatra_nova/features/booking/data/datasources/booking_draft_local_datasource.dart';
import 'package:jatra_nova/features/booking/data/datasources/booking_local_datasource.dart';
import 'package:jatra_nova/features/booking/data/repositories/booking_draft_repository_impl.dart';
import 'package:jatra_nova/features/booking/data/repositories/booking_repository_impl.dart';
import 'package:jatra_nova/features/booking/data/services/booking_hold_owner_provider_impl.dart';
import 'package:jatra_nova/features/booking/data/services/guest_session_store_impl.dart';
import 'package:jatra_nova/features/booking/domain/entities/booking_draft_entity.dart';
import 'package:jatra_nova/features/booking/domain/entities/trip_seat_entity.dart';
import 'package:jatra_nova/features/booking/domain/repositories/i_booking_repository.dart';
import 'package:jatra_nova/features/booking/domain/services/i_booking_clock.dart';
import 'package:jatra_nova/features/booking/domain/usecases/acquire_connecting_seat_hold_usecase_impl.dart';
import 'package:jatra_nova/features/booking/domain/usecases/acquire_direct_seat_hold_usecase_impl.dart';
import 'package:jatra_nova/features/booking/domain/usecases/handle_booking_auth_to_guest_transition_usecase_impl.dart';
import 'package:jatra_nova/features/booking/domain/usecases/i_release_seat_holds_usecase.dart';
import 'package:jatra_nova/features/booking/domain/usecases/release_seat_holds_usecase_impl.dart';
import 'package:jatra_nova/features/booking/domain/usecases/restore_booking_draft_usecase_impl.dart';
import 'package:jatra_nova/features/booking/domain/usecases/verify_seat_holds_usecase_impl.dart';
import 'package:jatra_nova/features/search/domain/entities/passenger_breakdown.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _ControllableClock implements IBookingClock {
  _ControllableClock(this.currentUtcMs);

  int currentUtcMs;

  @override
  int nowUtcMs() => currentUtcMs;

  DateTime get nowUtc =>
      DateTime.fromMillisecondsSinceEpoch(currentUtcMs, isUtc: true);
}

class _MockSessionBloc extends Mock implements SessionBloc {}

class _MockAuthRepository extends Mock implements IAuthRepository {}

class _FailingReleaseUsecase implements IReleaseSeatHoldsUsecase {
  @override
  Future<Either<Failure, Unit>> call({
    required List<SeatHoldReleaseTarget> targets,
  }) async {
    return const Left<Failure, Unit>(
      Failure(type: FailureType.database, code: 'simulated_release_error'),
    );
  }

  @override
  Future<Either<Failure, Unit>> releaseAuthenticatedHoldsOnTransition({
    required List<SeatHoldReleaseTarget> targets,
    required String previousUserId,
  }) async {
    return const Left<Failure, Unit>(
      Failure(type: FailureType.database, code: 'simulated_release_error'),
    );
  }
}

void main() {
  const String directTripId = 'trip_dac_rjh_d0';
  const String leg1TripId = 'trip_dac_rnp_d0';
  const String leg2TripId = 'trip_rnp_bgr_d0';

  setUpAll(() {
    sqfliteFfiInit();
  });

  late Database db;
  late _ControllableClock clock;
  late _MockSessionBloc sessionBloc;
  late _MockAuthRepository authRepository;
  late StreamController<SessionState> sessionController;
  late SharedPreferences prefs;
  late BookingRepositoryImpl bookingRepository;
  late GuestSessionStoreImpl guestStore;
  late BookingHoldOwnerProviderImpl ownerProvider;
  late BookingDraftRepositoryImpl draftRepository;
  late AcquireDirectSeatHoldUsecaseImpl acquireDirectHold;
  late AcquireConnectingSeatHoldUsecaseImpl acquireConnectingHold;
  late ReleaseSeatHoldsUsecaseImpl releaseSeatHolds;
  late VerifySeatHoldsUsecaseImpl verifySeatHolds;
  late HandleBookingAuthToGuestTransitionUsecaseImpl authToGuestTransition;
  late RestoreBookingDraftUsecaseImpl restoreDraft;

  Future<void> wireServicesWithSharedPreferences(
    Map<String, Object> initialPrefs,
    SessionState initialSession,
  ) async {
    SharedPreferences.setMockInitialValues(initialPrefs);
    prefs = await SharedPreferences.getInstance();
    when(() => sessionBloc.state).thenReturn(initialSession);
    guestStore = GuestSessionStoreImpl(prefs);
    ownerProvider = BookingHoldOwnerProviderImpl(
      sessionBloc,
      authRepository,
      guestStore,
    );
    draftRepository = BookingDraftRepositoryImpl(
      BookingDraftLocalDataSourceImpl(prefs),
    );
    acquireDirectHold = AcquireDirectSeatHoldUsecaseImpl(
      bookingRepository,
      ownerProvider,
    );
    acquireConnectingHold = AcquireConnectingSeatHoldUsecaseImpl(
      bookingRepository,
      ownerProvider,
    );
    releaseSeatHolds = ReleaseSeatHoldsUsecaseImpl(
      bookingRepository,
      ownerProvider,
    );
    verifySeatHolds = VerifySeatHoldsUsecaseImpl(
      bookingRepository,
      ownerProvider,
    );
    authToGuestTransition = HandleBookingAuthToGuestTransitionUsecaseImpl(
      releaseSeatHolds,
      ownerProvider,
      draftRepository,
      clock,
    );
    restoreDraft = RestoreBookingDraftUsecaseImpl(
      draftRepository,
      ownerProvider,
      verifySeatHolds,
      authToGuestTransition,
      clock,
    );
  }

  Future<List<String>> firstAvailableSeatIds(String tripId, int count) async {
    final rows = await db.query(
      DbTables.tripSeats,
      columns: <String>[TripSeatsCols.id],
      where: '${TripSeatsCols.tripId} = ? AND ${TripSeatsCols.status} = ?',
      whereArgs: <Object?>[tripId, 'available'],
      orderBy: '${TripSeatsCols.seatNumber} ASC',
      limit: count,
    );
    return rows
        .map((Map<String, Object?> r) => r[TripSeatsCols.id]! as String)
        .toList();
  }

  setUp(() async {
    await AppDatabase.configureForTesting(
      databaseFactory: databaseFactoryFfi,
      databasePath: inMemoryDatabasePath,
    );
    db = await AppDatabase.instance.database;
    clock = _ControllableClock(DateTime.now().toUtc().millisecondsSinceEpoch);
    bookingRepository = BookingRepositoryImpl(
      BookingLocalDataSourceImpl(db, clock),
    );
    sessionBloc = _MockSessionBloc();
    authRepository = _MockAuthRepository();
    sessionController = StreamController<SessionState>.broadcast();
    when(() => sessionBloc.stream).thenAnswer((_) => sessionController.stream);
    when(() => authRepository.getUserById('user_rahim')).thenAnswer(
      (_) async => Right<Failure, UserEntity>(
        UserEntity(
          id: 'user_rahim',
          fullName: 'Md Rahim',
          mobile: '01711000001',
          createdAt: DateTime.utc(2026, 12, 1),
          updatedAt: DateTime.utc(2026, 12, 1),
        ),
      ),
    );
    await wireServicesWithSharedPreferences(
      <String, Object>{},
      const SessionState.guest(),
    );
  });

  tearDown(() async {
    ownerProvider.dispose();
    await sessionController.close();
    await AppDatabase.resetConfiguration();
  });

  group('RestoreBookingDraftUsecaseImpl (SQLite Authoritative Validation)', () {
    test(
      'restores valid guest holds across simulated restart and uses SQLite expiry rather than cached SharedPreferences expiry',
      () async {
        final seatIds = await firstAvailableSeatIds(directTripId, 2);
        final holdResult = (await acquireDirectHold(
          tripId: directTripId,
          seatIds: seatIds,
        )).getOrElse(() => fail('Expected hold acquisition'));
        final sqliteExpiry = holdResult.activeHoldExpiry!;
        final guestOwner = ownerProvider.resolveOwnerForRead()!;

        // Save draft with an intentionally bogus cachedHoldExpiry far in the future.
        final bogusCachedExpiry = sqliteExpiry.add(const Duration(hours: 2));
        await draftRepository.saveDraft(
          BookingDraftEntity(
            journeyType: BookingJourneyType.direct,
            leg1TripId: directTripId,
            passengerBreakdown: const PassengerBreakdown(
              adults: 1,
              children: 1,
              infants: 1,
            ),
            leg1SelectedSeatIds: seatIds,
            passengers: const <BookingDraftPassengerEntity>[
              BookingDraftPassengerEntity(
                passengerGroupIndex: 1,
                fullName: 'Guest Lead',
                mobile: '01711000001',
              ),
              BookingDraftPassengerEntity(
                passengerGroupIndex: 2,
                fullName: 'Guest Child',
                mobile: '01711000001',
              ),
            ],
            cachedHoldExpiry: bogusCachedExpiry,
            ownerContext: BookingDraftOwnerContext.fromSeatHoldOwner(
              guestOwner,
            ),
            updatedAt: clock.nowUtc,
          ),
        );

        // Capture persisted SharedPreferences map and simulate restart after 60 seconds.
        final persistedMap = <String, Object>{
          PreferenceKeys.guestBookingSessionId: prefs.getString(
            PreferenceKeys.guestBookingSessionId,
          )!,
          PreferenceKeys.bookingDraftJson: prefs.getString(
            PreferenceKeys.bookingDraftJson,
          )!,
        };
        clock.currentUtcMs += 60000;
        ownerProvider.dispose();
        await wireServicesWithSharedPreferences(
          persistedMap,
          const SessionState.guest(),
        );

        final restored = (await restoreDraft()).getOrElse(
          () => fail('Expected restore success'),
        );
        expect(
          restored.status,
          BookingDraftRestoreStatus.restoredWithActiveHolds,
        );
        expect(restored.hasValidHolds, isTrue);
        expect(restored.authoritativeHoldExpiry, sqliteExpiry.toUtc());
        expect(restored.draft!.cachedHoldExpiry, sqliteExpiry.toUtc());
        expect(restored.draft!.leg1SelectedSeatIds, seatIds);
        expect(restored.draft!.passengers.length, 2);
        expect(restored.draft!.infantCount, 1);
      },
    );

    test(
      'rejects expired holds, preserves journey and passenger info, and clears seats even if cachedHoldExpiry appears valid',
      () async {
        final seatIds = await firstAvailableSeatIds(directTripId, 1);
        await acquireDirectHold(tripId: directTripId, seatIds: seatIds);
        final owner = ownerProvider.resolveOwnerForRead()!;

        // Deliberately write a bogus future cached expiry while advancing SQLite clock past 5-min TTL.
        await draftRepository.saveDraft(
          BookingDraftEntity(
            journeyType: BookingJourneyType.direct,
            leg1TripId: directTripId,
            passengerBreakdown: const PassengerBreakdown(adults: 1, infants: 1),
            leg1SelectedSeatIds: seatIds,
            passengers: const <BookingDraftPassengerEntity>[
              BookingDraftPassengerEntity(
                passengerGroupIndex: 1,
                fullName: 'Preserved Name',
                mobile: '01711000001',
                email: 'preserved@example.com',
              ),
            ],
            cachedHoldExpiry: clock.nowUtc.add(const Duration(hours: 3)),
            ownerContext: BookingDraftOwnerContext.fromSeatHoldOwner(owner),
            updatedAt: clock.nowUtc,
          ),
        );

        clock.currentUtcMs += IBookingRepository.holdDurationMs + 1000;

        final restored = (await restoreDraft()).getOrElse(
          () => fail('Expected safe restore'),
        );
        expect(restored.status, BookingDraftRestoreStatus.restoredWithoutHolds);
        expect(restored.hasValidHolds, isFalse);
        expect(restored.holdValidationFailure?.type, FailureType.holdExpired);
        expect(restored.draft!.leg1SelectedSeatIds, isEmpty);
        expect(restored.draft!.cachedHoldExpiry, isNull);
        expect(restored.draft!.passengers.single.fullName, 'Preserved Name');
        expect(restored.draft!.infantCount, 1);
      },
    );

    test(
      'rejects foreign-owned holds and booked/blocked seats while preserving passenger info',
      () async {
        final seatIds = await firstAvailableSeatIds(directTripId, 2);
        final s1 = seatIds[0];
        final s2 = seatIds[1];

        await acquireDirectHold(tripId: directTripId, seatIds: <String>[s1]);
        final owner = ownerProvider.resolveOwnerForRead()!;

        // 1. Foreign hold on s1
        await db.update(
          DbTables.tripSeats,
          <String, Object?>{
            TripSeatsCols.holdSessionId: 'foreign-guest-uuid',
            TripSeatsCols.holdUserId: null,
          },
          where: '${TripSeatsCols.id} = ?',
          whereArgs: <Object?>[s1],
        );

        await draftRepository.saveDraft(
          BookingDraftEntity(
            journeyType: BookingJourneyType.direct,
            leg1TripId: directTripId,
            passengerBreakdown: const PassengerBreakdown(adults: 1),
            leg1SelectedSeatIds: <String>[s1],
            passengers: const <BookingDraftPassengerEntity>[
              BookingDraftPassengerEntity(
                passengerGroupIndex: 1,
                fullName: 'Guest Foreign Test',
                mobile: '01711000001',
              ),
            ],
            ownerContext: BookingDraftOwnerContext.fromSeatHoldOwner(owner),
            updatedAt: clock.nowUtc,
          ),
        );

        final foreignRes = (await restoreDraft()).getOrElse(
          () => fail('Expected restore result'),
        );
        expect(
          foreignRes.status,
          BookingDraftRestoreStatus.restoredWithoutHolds,
        );
        expect(foreignRes.holdValidationFailure?.type, FailureType.conflict);
        expect(foreignRes.draft!.leg1SelectedSeatIds, isEmpty);
        expect(
          foreignRes.draft!.passengers.single.fullName,
          'Guest Foreign Test',
        );

        // 2. Booked / blocked seat s2 -> rejected, passenger info preserved
        await db.update(
          DbTables.tripSeats,
          <String, Object?>{
            TripSeatsCols.status: 'blocked',
            TripSeatsCols.holdSessionId: null,
            TripSeatsCols.holdUserId: null,
            TripSeatsCols.holdExpiry: null,
          },
          where: '${TripSeatsCols.id} = ?',
          whereArgs: <Object?>[s2],
        );

        await draftRepository.saveDraft(
          BookingDraftEntity(
            journeyType: BookingJourneyType.direct,
            leg1TripId: directTripId,
            passengerBreakdown: const PassengerBreakdown(adults: 1),
            leg1SelectedSeatIds: <String>[s2],
            passengers: const <BookingDraftPassengerEntity>[
              BookingDraftPassengerEntity(
                passengerGroupIndex: 1,
                fullName: 'Blocked Seat Test',
                mobile: '01711000001',
              ),
            ],
            ownerContext: BookingDraftOwnerContext.fromSeatHoldOwner(owner),
            updatedAt: clock.nowUtc,
          ),
        );

        final blockedRes = (await restoreDraft()).getOrElse(
          () => fail('Expected restore result'),
        );
        expect(
          blockedRes.status,
          BookingDraftRestoreStatus.restoredWithoutHolds,
        );
        expect(blockedRes.holdValidationFailure?.type, FailureType.conflict);
        expect(blockedRes.draft!.leg1SelectedSeatIds, isEmpty);
        expect(
          blockedRes.draft!.passengers.single.fullName,
          'Blocked Seat Test',
        );
      },
    );

    test(
      'treats connecting journey holds atomically: invalid leg 2 clears BOTH leg 1 and leg 2 seat selections',
      () async {
        final leg1Seats = await firstAvailableSeatIds(leg1TripId, 2);
        final leg2Seats = await firstAvailableSeatIds(leg2TripId, 2);
        await acquireConnectingHold(
          leg1TripId: leg1TripId,
          leg1SeatIds: leg1Seats,
          leg2TripId: leg2TripId,
          leg2SeatIds: leg2Seats,
        );
        final owner = ownerProvider.resolveOwnerForRead()!;

        await draftRepository.saveDraft(
          BookingDraftEntity(
            journeyType: BookingJourneyType.connecting,
            leg1TripId: leg1TripId,
            leg2TripId: leg2TripId,
            passengerBreakdown: const PassengerBreakdown(adults: 2),
            leg1SelectedSeatIds: leg1Seats,
            leg2SelectedSeatIds: leg2Seats,
            passengers: const <BookingDraftPassengerEntity>[
              BookingDraftPassengerEntity(
                passengerGroupIndex: 1,
                fullName: 'P1',
                mobile: '01711000001',
              ),
              BookingDraftPassengerEntity(
                passengerGroupIndex: 2,
                fullName: 'P2',
                mobile: '01711000002',
              ),
            ],
            ownerContext: BookingDraftOwnerContext.fromSeatHoldOwner(owner),
            updatedAt: clock.nowUtc,
          ),
        );

        // Expire only leg 2 seat while leg 1 remains active.
        await db.update(
          DbTables.tripSeats,
          <String, Object?>{TripSeatsCols.holdExpiry: clock.nowUtcMs() - 1000},
          where: '${TripSeatsCols.id} = ?',
          whereArgs: <Object?>[leg2Seats.first],
        );

        final res = (await restoreDraft()).getOrElse(
          () => fail('Expected atomic failure handling'),
        );
        expect(res.status, BookingDraftRestoreStatus.restoredWithoutHolds);
        expect(res.holdValidationFailure?.type, FailureType.holdExpired);
        expect(res.draft!.leg1SelectedSeatIds, isEmpty);
        expect(res.draft!.leg2SelectedSeatIds, isEmpty);
        expect(res.draft!.passengers.length, 2);
      },
    );
  });

  group('Auth-to-Guest Transition Foundation (Decision 2)', () {
    test(
      'logout/session expiry releases authenticated holds, preserves passenger info, clears seats, switches to persistent guest owner, and requires fresh guest holds',
      () async {
        // Start authenticated as user_rahim and acquire connecting holds.
        const authState = SessionState.authenticated(
          userId: 'user_rahim',
          isPersistent: false,
        );
        when(() => sessionBloc.state).thenReturn(authState);
        sessionController.add(authState);
        await Future<void>.delayed(Duration.zero);

        final leg1Seats = await firstAvailableSeatIds(leg1TripId, 2);
        final leg2Seats = await firstAvailableSeatIds(leg2TripId, 2);
        await acquireConnectingHold(
          leg1TripId: leg1TripId,
          leg1SeatIds: leg1Seats,
          leg2TripId: leg2TripId,
          leg2SeatIds: leg2Seats,
        );

        await draftRepository.saveDraft(
          BookingDraftEntity(
            journeyType: BookingJourneyType.connecting,
            leg1TripId: leg1TripId,
            leg2TripId: leg2TripId,
            passengerBreakdown: const PassengerBreakdown(adults: 2, infants: 1),
            leg1SelectedSeatIds: leg1Seats,
            leg2SelectedSeatIds: leg2Seats,
            passengers: const <BookingDraftPassengerEntity>[
              BookingDraftPassengerEntity(
                passengerGroupIndex: 1,
                fullName: 'Md Rahim',
                mobile: '01711000001',
                email: 'rahim@example.com',
              ),
              BookingDraftPassengerEntity(
                passengerGroupIndex: 2,
                fullName: 'Family Member',
                mobile: '01711000009',
                savedPassengerId: 'sp_family_1',
              ),
            ],
            cachedHoldExpiry: clock.nowUtc.add(const Duration(minutes: 5)),
            ownerContext: const BookingDraftOwnerContext.authenticated(
              'user_rahim',
            ),
            updatedAt: clock.nowUtc,
          ),
        );

        // Simulate session logout / expiry.
        const guestState = SessionState.guest(showSessionExpiredNotice: true);
        when(() => sessionBloc.state).thenReturn(guestState);
        sessionController.add(guestState);
        await Future<void>.delayed(Duration.zero);

        final restored = (await restoreDraft()).getOrElse(
          () => fail('Expected auth-to-guest transition'),
        );
        expect(
          restored.status,
          BookingDraftRestoreStatus.transitionedToGuestRequiresSeatSelection,
        );
        expect(restored.releasedPreviousHolds, isTrue);
        expect(restored.releaseFailure, isNull);

        final updatedDraft = restored.draft!;
        expect(updatedDraft.leg1SelectedSeatIds, isEmpty);
        expect(updatedDraft.leg2SelectedSeatIds, isEmpty);
        expect(updatedDraft.cachedHoldExpiry, isNull);
        expect(updatedDraft.ownerContext?.isGuest, isTrue);
        expect(updatedDraft.ownerContext?.userId, isNull);
        expect(updatedDraft.ownerContext?.guestSessionId, isNotNull);

        // Passenger details preserved, Saved Passenger link stripped for guest safety.
        expect(updatedDraft.passengers.length, 2);
        expect(updatedDraft.passengers[0].fullName, 'Md Rahim');
        expect(updatedDraft.passengers[1].fullName, 'Family Member');
        expect(updatedDraft.passengers[1].savedPassengerId, isNull);
        expect(updatedDraft.infantCount, 1);

        // Old authenticated seats are now free (available) in SQLite.
        final seatRows = await db.query(
          DbTables.tripSeats,
          where: '${TripSeatsCols.id} IN (?, ?, ?, ?)',
          whereArgs: <Object?>[...leg1Seats, ...leg2Seats],
        );
        for (final row in seatRows) {
          expect(row[TripSeatsCols.status], 'available');
          expect(row[TripSeatsCols.holdUserId], isNull);
          expect(row[TripSeatsCols.holdSessionId], isNull);
        }

        // Acquiring fresh holds now uses persistent hold_session_id, NOT hold_user_id.
        await acquireConnectingHold(
          leg1TripId: leg1TripId,
          leg1SeatIds: leg1Seats,
          leg2TripId: leg2TripId,
          leg2SeatIds: leg2Seats,
        );
        final reHeldRows = await db.query(
          DbTables.tripSeats,
          where: '${TripSeatsCols.id} IN (?, ?)',
          whereArgs: <Object?>[leg1Seats.first, leg2Seats.first],
        );
        for (final row in reHeldRows) {
          expect(row[TripSeatsCols.status], 'held');
          expect(row[TripSeatsCols.holdUserId], isNull);
          expect(
            row[TripSeatsCols.holdSessionId],
            updatedDraft.ownerContext!.guestSessionId,
          );
        }
      },
    );

    test(
      'when authenticated hold release fails, transition reports failure, clears seats/ownership safely, preserves draft, and prevents guest reuse of old holds',
      () async {
        const authState = SessionState.authenticated(
          userId: 'user_rahim',
          isPersistent: false,
        );
        when(() => sessionBloc.state).thenReturn(authState);
        sessionController.add(authState);
        await Future<void>.delayed(Duration.zero);

        final seatIds = await firstAvailableSeatIds(directTripId, 1);
        await acquireDirectHold(tripId: directTripId, seatIds: seatIds);

        final originalDraft = BookingDraftEntity(
          journeyType: BookingJourneyType.direct,
          leg1TripId: directTripId,
          passengerBreakdown: const PassengerBreakdown(adults: 1),
          leg1SelectedSeatIds: seatIds,
          passengers: const <BookingDraftPassengerEntity>[
            BookingDraftPassengerEntity(
              passengerGroupIndex: 1,
              fullName: 'Md Rahim',
              mobile: '01711000001',
            ),
          ],
          cachedHoldExpiry: clock.nowUtc.add(const Duration(minutes: 5)),
          ownerContext: const BookingDraftOwnerContext.authenticated(
            'user_rahim',
          ),
          updatedAt: clock.nowUtc,
        );
        await draftRepository.saveDraft(originalDraft);

        // Logout while release dependency fails.
        const guestState = SessionState.guest();
        when(() => sessionBloc.state).thenReturn(guestState);
        sessionController.add(guestState);
        await Future<void>.delayed(Duration.zero);

        final failingTransitionUsecase =
            HandleBookingAuthToGuestTransitionUsecaseImpl(
              _FailingReleaseUsecase(),
              ownerProvider,
              draftRepository,
              clock,
            );

        final transition = (await failingTransitionUsecase(
          draft: originalDraft,
          previousAuthenticatedUserId: 'user_rahim',
        )).getOrElse(() => fail('Expected safe transition'));

        expect(transition.releasedAuthenticatedHolds, isFalse);
        expect(transition.releaseFailure?.code, 'simulated_release_error');
        expect(transition.draft.leg1SelectedSeatIds, isEmpty);
        expect(transition.draft.cachedHoldExpiry, isNull);
        expect(transition.draft.ownerContext?.isGuest, isTrue);
        expect(transition.draft.passengers.single.fullName, 'Md Rahim');

        // Old authenticated hold CANNOT be verified or confirmed as guest!
        final verifyAttempt = await verifySeatHolds(
          seatsByTrip: <String, List<String>>{directTripId: seatIds},
        );
        verifyAttempt.fold(
          (Failure f) => expect(f.type, FailureType.conflict),
          (_) => fail('Guest must never verify old authenticated holds'),
        );

        // Lazy expiry cleans up the unreleased authenticated hold after 5 minutes.
        clock.currentUtcMs += IBookingRepository.holdDurationMs + 1000;
        final seatMap = (await bookingRepository.getTripSeatMap(
          tripId: directTripId,
          callerOwner: transition.guestOwner,
        )).getOrElse(() => fail('Expected seat map'));
        final releasedSeat = seatMap.seats.firstWhere(
          (TripSeatEntity s) => s.id == seatIds.first,
        );
        expect(releasedSeat.status, SeatAvailabilityStatus.available);
      },
    );
  });
}
