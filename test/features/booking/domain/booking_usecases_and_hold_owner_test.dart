import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/core/utils/session_bloc.dart';
import 'package:jatra_nova/core/utils/session_state.dart';
import 'package:jatra_nova/features/authentication/domain/entities/user_entity.dart';
import 'package:jatra_nova/features/authentication/domain/repositories/i_auth_repository.dart';
import 'package:jatra_nova/features/booking/data/services/booking_hold_owner_provider_impl.dart';
import 'package:jatra_nova/features/booking/data/services/guest_session_store_impl.dart';
import 'package:jatra_nova/features/booking/domain/entities/seat_hold_owner.dart';
import 'package:jatra_nova/features/booking/domain/entities/trip_seat_entity.dart';
import 'package:jatra_nova/features/booking/domain/repositories/i_booking_repository.dart';
import 'package:jatra_nova/features/booking/domain/services/i_booking_hold_owner_provider.dart';
import 'package:jatra_nova/features/booking/domain/usecases/acquire_connecting_seat_hold_usecase_impl.dart';
import 'package:jatra_nova/features/booking/domain/usecases/acquire_direct_seat_hold_usecase_impl.dart';
import 'package:jatra_nova/features/booking/domain/usecases/get_connection_details_usecase_impl.dart';
import 'package:jatra_nova/features/booking/domain/usecases/get_trip_details_usecase_impl.dart';
import 'package:jatra_nova/features/booking/domain/usecases/release_seat_holds_usecase_impl.dart';
import 'package:jatra_nova/features/booking/domain/usecases/verify_seat_holds_usecase_impl.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _MockSessionBloc extends Mock implements SessionBloc {}

class _MockAuthRepository extends Mock implements IAuthRepository {}

class _MockBookingRepository extends Mock implements IBookingRepository {}

class _MockHoldOwnerProvider extends Mock
    implements IBookingHoldOwnerProvider {}

void main() {
  setUpAll(() {
    registerFallbackValue(const SeatHoldOwner.guest('fallback'));
  });

  group('BookingHoldOwnerProviderImpl', () {
    late _MockSessionBloc sessionBloc;
    late _MockAuthRepository authRepository;
    late StreamController<SessionState> sessionController;
    late GuestSessionStoreImpl guestSessionStore;

    setUp(() async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final prefs = await SharedPreferences.getInstance();
      guestSessionStore = GuestSessionStoreImpl(prefs);
      sessionBloc = _MockSessionBloc();
      authRepository = _MockAuthRepository();
      sessionController = StreamController<SessionState>.broadcast();
      when(
        () => sessionBloc.stream,
      ).thenAnswer((_) => sessionController.stream);
    });

    tearDown(() async {
      await sessionController.close();
    });

    test(
      'derives authenticated owner cleanly from SessionBloc + IAuthRepository and rejects stale user ID without guest fallback',
      () async {
        when(() => sessionBloc.state).thenReturn(
          const SessionState.authenticated(
            userId: 'user_rahim',
            isPersistent: false,
          ),
        );
        when(() => authRepository.getUserById('user_rahim')).thenAnswer(
          (_) async => Right<Failure, UserEntity>(
            UserEntity(
              id: 'user_rahim',
              fullName: 'Rahim Ahmed',
              mobile: '01711000001',
              createdAt: DateTime.utc(2026, 12, 1),
              updatedAt: DateTime.utc(2026, 12, 1),
            ),
          ),
        );

        final provider = BookingHoldOwnerProviderImpl(
          sessionBloc,
          authRepository,
          guestSessionStore,
        );
        addTearDown(provider.dispose);

        expect(
          provider.resolveOwnerForRead(),
          const SeatHoldOwner.authenticated('user_rahim'),
        );
        final validWrite = await provider.resolveOwnerForWrite();
        expect(
          validWrite,
          const Right<Failure, SeatHoldOwner>(
            SeatHoldOwner.authenticated('user_rahim'),
          ),
        );

        // Simulate deleted/stale account in SQLite -> unauthorized, NO guest fallback
        when(() => authRepository.getUserById('user_rahim')).thenAnswer(
          (_) async => const Left<Failure, UserEntity>(
            Failure(type: FailureType.notFound, code: 'user_not_found'),
          ),
        );
        final staleWrite = await provider.resolveOwnerForWrite();
        staleWrite.fold(
          (Failure f) => expect(f.type, FailureType.unauthorized),
          (_) => fail('Stale authenticated user must fail with unauthorized'),
        );
      },
    );

    test(
      'provisions consistent guest session UUID and rotates/clears identity when authenticated session logs out or expires',
      () async {
        when(() => sessionBloc.state).thenReturn(const SessionState.guest());
        final provider = BookingHoldOwnerProviderImpl(
          sessionBloc,
          authRepository,
          guestSessionStore,
        );
        addTearDown(provider.dispose);

        expect(provider.resolveOwnerForRead(), isNull);
        final firstGuest = await provider.resolveOwnerForWrite();
        final secondGuest = await provider.resolveOwnerForWrite();
        final firstId = firstGuest
            .getOrElse(() => throw StateError('fail'))
            .guestSessionId;
        expect(firstId, isNotNull);
        expect(
          secondGuest.getOrElse(() => throw StateError('fail')).guestSessionId,
          firstId,
        );

        // User logs in -> authenticated owner takes precedence
        const authState = SessionState.authenticated(
          userId: 'user_rahim',
          isPersistent: true,
        );
        when(() => sessionBloc.state).thenReturn(authState);
        sessionController.add(authState);
        await Future<void>.delayed(Duration.zero);

        expect(
          provider.resolveOwnerForRead(),
          const SeatHoldOwner.authenticated('user_rahim'),
        );

        // User logs out / session expires -> previously cached guest UUID cleared, new guest gets a fresh UUID
        const loggedOutState = SessionState.guest(
          showSessionExpiredNotice: true,
        );
        when(() => sessionBloc.state).thenReturn(loggedOutState);
        sessionController.add(loggedOutState);
        await Future<void>.delayed(Duration.zero);

        expect(provider.resolveOwnerForRead(), isNull);
        final newGuest = await provider.resolveOwnerForWrite();
        final newId = newGuest
            .getOrElse(() => throw StateError('fail'))
            .guestSessionId;
        expect(newId, isNotNull);
        expect(newId, isNot(equals(firstId)));
      },
    );
  });

  group('Booking Usecase Input Validation', () {
    late _MockBookingRepository repo;
    late _MockHoldOwnerProvider ownerProvider;

    setUp(() {
      repo = _MockBookingRepository();
      ownerProvider = _MockHoldOwnerProvider();
    });

    test(
      'validates direct & connecting hold seat counts and duplicate/empty IDs',
      () async {
        final getTrip = GetTripDetailsUsecaseImpl(repo);
        final getConn = GetConnectionDetailsUsecaseImpl(repo);
        final acquireDirect = AcquireDirectSeatHoldUsecaseImpl(
          repo,
          ownerProvider,
        );
        final acquireConn = AcquireConnectingSeatHoldUsecaseImpl(
          repo,
          ownerProvider,
        );
        final releaseHolds = ReleaseSeatHoldsUsecaseImpl(repo, ownerProvider);
        final verifyHolds = VerifySeatHoldsUsecaseImpl(repo, ownerProvider);

        expect(
          (await getTrip(tripId: '  ', languageCode: 'en')).isLeft(),
          isTrue,
        );
        expect(
          (await getConn(
            leg1TripId: 't1',
            leg2TripId: 't1',
            languageCode: 'en',
          )).isLeft(),
          isTrue,
        );

        expect(
          (await acquireDirect(
            tripId: 't1',
            seatIds: const <String>[],
          )).isLeft(),
          isTrue,
        );
        expect(
          (await acquireDirect(
            tripId: 't1',
            seatIds: const <String>['s1', 's1'],
          )).isLeft(),
          isTrue,
        );
        expect(
          (await acquireDirect(
            tripId: 't1',
            seatIds: const <String>['s1', 's2', 's3', 's4', 's5'],
          )).fold((f) => f.code, (_) => null),
          'max_seats_exceeded',
        );

        expect(
          (await acquireConn(
            leg1TripId: 't1',
            leg1SeatIds: const <String>['s1', 's2'],
            leg2TripId: 't2',
            leg2SeatIds: const <String>['s3'],
          )).fold((f) => f.code, (_) => null),
          'connecting_seat_count_mismatch',
        );

        when(() => ownerProvider.resolveOwnerForRead()).thenReturn(null);
        final verifyNoOwner = await verifyHolds(
          seatsByTrip: const <String, List<String>>{
            't1': <String>['s1'],
          },
        );
        verifyNoOwner.fold(
          (f) => expect(f.type, FailureType.holdExpired),
          (_) =>
              fail('Expected holdExpired when no active caller owner exists'),
        );

        // Releasing empty target list is a no-op success
        expect(
          (await releaseHolds(
            targets: const <SeatHoldReleaseTarget>[],
          )).isRight(),
          isTrue,
        );
        verifyNever(
          () => repo.acquireDirectSeatHolds(
            tripId: any(named: 'tripId'),
            seatIds: any(named: 'seatIds'),
            owner: any(named: 'owner'),
          ),
        );
      },
    );
  });
}
