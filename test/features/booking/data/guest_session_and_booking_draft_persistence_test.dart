import 'dart:async';
import 'dart:convert';

import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jatra_nova/core/constants/preference_keys.dart';
import 'package:jatra_nova/core/database/app_database.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/core/utils/session_bloc.dart';
import 'package:jatra_nova/core/utils/session_state.dart';
import 'package:jatra_nova/features/authentication/domain/entities/user_entity.dart';
import 'package:jatra_nova/features/authentication/domain/repositories/i_auth_repository.dart';
import 'package:jatra_nova/features/booking/data/datasources/booking_draft_local_datasource.dart';
import 'package:jatra_nova/features/booking/data/models/booking_draft_model.dart';
import 'package:jatra_nova/features/booking/data/repositories/booking_draft_repository_impl.dart';
import 'package:jatra_nova/features/booking/data/services/booking_hold_owner_provider_impl.dart';
import 'package:jatra_nova/features/booking/data/services/guest_session_store_impl.dart';
import 'package:jatra_nova/features/booking/domain/entities/booking_draft_entity.dart';
import 'package:jatra_nova/features/booking/domain/entities/seat_hold_owner.dart';
import 'package:jatra_nova/features/search/domain/entities/passenger_breakdown.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:uuid/uuid.dart';

class _MockSessionBloc extends Mock implements SessionBloc {}

class _MockAuthRepository extends Mock implements IAuthRepository {}

void main() {
  setUpAll(() {
    sqfliteFfiInit();
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await AppDatabase.configureForTesting(
      databaseFactory: databaseFactoryFfi,
      databasePath: inMemoryDatabasePath,
    );
  });

  tearDown(() async {
    await AppDatabase.resetConfiguration();
  });

  group('GuestSessionStoreImpl & Persistent BookingHoldOwnerProviderImpl', () {
    test(
      'first guest request creates and persists UUID v4, repeated calls return same ID, and simulated restart restores exact same ID',
      () async {
        final prefs1 = await SharedPreferences.getInstance();
        final store1 = GuestSessionStoreImpl(prefs1);

        expect(store1.getCurrentGuestSessionId(), isNull);
        final firstId = (await store1.getOrCreateGuestSessionId()).getOrElse(
          () => fail('Expected guest session ID creation'),
        );
        expect(Uuid.isValidUUID(fromString: firstId), isTrue);
        expect(store1.getCurrentGuestSessionId(), firstId);

        final secondId = (await store1.getOrCreateGuestSessionId()).getOrElse(
          () => fail('Expected repeated call to return same ID'),
        );
        expect(secondId, firstId);
        expect(prefs1.getString(PreferenceKeys.guestBookingSessionId), firstId);

        // Simulated app restart with fresh SharedPreferences + store instance over persisted key/value map.
        SharedPreferences.setMockInitialValues(<String, Object>{
          PreferenceKeys.guestBookingSessionId: firstId,
        });
        final prefs2 = await SharedPreferences.getInstance();
        final store2 = GuestSessionStoreImpl(prefs2);

        expect(store2.getCurrentGuestSessionId(), firstId);
        final restoredId = (await store2.getOrCreateGuestSessionId()).getOrElse(
          () => fail('Expected restored guest ID'),
        );
        expect(restoredId, firstId);
      },
    );

    test('explicit rotation generates and persists a different UUID', () async {
      final prefs = await SharedPreferences.getInstance();
      final store = GuestSessionStoreImpl(prefs);

      final initialId = (await store.getOrCreateGuestSessionId()).getOrElse(
        () => fail('Expected creation'),
      );
      final rotatedId = (await store.rotateGuestSessionId()).getOrElse(
        () => fail('Expected rotation'),
      );

      expect(Uuid.isValidUUID(fromString: rotatedId), isTrue);
      expect(rotatedId, isNot(equals(initialId)));
      expect(store.getCurrentGuestSessionId(), rotatedId);
      expect(prefs.getString(PreferenceKeys.guestBookingSessionId), rotatedId);
    });

    test(
      'BookingHoldOwnerProviderImpl persists guest hold_session_id across restarts and keeps authenticated hold_user_id isolated',
      () async {
        final sessionBloc = _MockSessionBloc();
        final authRepository = _MockAuthRepository();
        final controller = StreamController<SessionState>.broadcast();
        addTearDown(controller.close);
        when(() => sessionBloc.stream).thenAnswer((_) => controller.stream);
        when(() => sessionBloc.state).thenReturn(const SessionState.guest());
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

        final prefs1 = await SharedPreferences.getInstance();
        final provider1 = BookingHoldOwnerProviderImpl(
          sessionBloc,
          authRepository,
          GuestSessionStoreImpl(prefs1),
        );
        addTearDown(provider1.dispose);

        final guestWrite = (await provider1.resolveOwnerForWrite()).getOrElse(
          () => fail('Expected guest owner'),
        );
        expect(guestWrite.isGuest, isTrue);
        expect(guestWrite.userId, isNull);
        final persistedGuestId = guestWrite.guestSessionId!;

        // Simulated restart in guest mode -> same persistent guest owner is restored for reads & writes.
        final sessionBlocRestart = _MockSessionBloc();
        final restartController = StreamController<SessionState>.broadcast();
        addTearDown(restartController.close);
        when(
          () => sessionBlocRestart.stream,
        ).thenAnswer((_) => restartController.stream);
        when(
          () => sessionBlocRestart.state,
        ).thenReturn(const SessionState.initial());

        SharedPreferences.setMockInitialValues(<String, Object>{
          PreferenceKeys.guestBookingSessionId: persistedGuestId,
        });
        final prefs2 = await SharedPreferences.getInstance();
        final provider2 = BookingHoldOwnerProviderImpl(
          sessionBlocRestart,
          authRepository,
          GuestSessionStoreImpl(prefs2),
        );
        addTearDown(provider2.dispose);

        // SessionRestored emits guest (initial -> guest is not an auth logout!)
        when(
          () => sessionBlocRestart.state,
        ).thenReturn(const SessionState.guest());
        restartController.add(const SessionState.guest());
        await Future<void>.delayed(Duration.zero);

        expect(
          provider2.resolveOwnerForRead(),
          SeatHoldOwner.guest(persistedGuestId),
        );

        // Switch to authenticated -> uses hold_user_id and never uses guest ID as user ID.
        const authState = SessionState.authenticated(
          userId: 'user_rahim',
          isPersistent: true,
        );
        when(() => sessionBlocRestart.state).thenReturn(authState);
        restartController.add(authState);
        await Future<void>.delayed(Duration.zero);

        final authOwner = (await provider2.resolveOwnerForWrite()).getOrElse(
          () => fail('Expected auth owner'),
        );
        expect(authOwner, const SeatHoldOwner.authenticated('user_rahim'));
        expect(authOwner.guestSessionId, isNull);
      },
    );
  });

  group('BookingDraftRepositoryImpl & BookingDraftLocalDataSourceImpl', () {
    test('saves and restores direct journey draft across restart', () async {
      final prefs1 = await SharedPreferences.getInstance();
      final repo1 = BookingDraftRepositoryImpl(
        BookingDraftLocalDataSourceImpl(prefs1),
      );

      final draft = BookingDraftEntity(
        journeyType: BookingJourneyType.direct,
        leg1TripId: 'trip_dac_rjh_d0',
        passengerBreakdown: const PassengerBreakdown(
          adults: 2,
          children: 1,
          infants: 1,
        ),
        leg1SelectedSeatIds: const <String>['seat_1', 'seat_2', 'seat_3'],
        passengers: const <BookingDraftPassengerEntity>[
          BookingDraftPassengerEntity(
            passengerGroupIndex: 1,
            fullName: 'Md Rahim',
            mobile: '01711000001',
            email: 'rahim@example.com',
          ),
          BookingDraftPassengerEntity(
            passengerGroupIndex: 2,
            fullName: 'Fatema Akter',
            mobile: '01711000002',
            savedPassengerId: 'sp_1',
          ),
          BookingDraftPassengerEntity(
            passengerGroupIndex: 3,
            fullName: 'Rafiq Junior',
            mobile: '01711000002',
            savedPassengerId: 'sp_2',
          ),
        ],
        cachedHoldExpiry: DateTime.utc(2026, 12, 2, 12, 5),
        ownerContext: const BookingDraftOwnerContext.authenticated(
          'user_rahim',
        ),
        updatedAt: DateTime.utc(2026, 12, 2, 12, 0),
      );

      expect((await repo1.saveDraft(draft)).isRight(), isTrue);
      final rawJson = prefs1.getString(PreferenceKeys.bookingDraftJson)!;
      final decoded = jsonDecode(rawJson) as Map<String, dynamic>;
      expect(decoded['seat_count'], 3);
      expect(decoded['infant_count'], 1);
      final passengerMaps = decoded['passengers'] as List<dynamic>;
      expect(passengerMaps.length, 3);
      expect(
        (passengerMaps.first as Map<String, dynamic>)['full_name'],
        'Md Rahim',
      );
      expect(
        (passengerMaps.first as Map<String, dynamic>).containsKey(
          'display_name',
        ),
        isFalse,
      );

      // Simulated restart over persisted JSON string
      SharedPreferences.setMockInitialValues(<String, Object>{
        PreferenceKeys.bookingDraftJson: rawJson,
      });
      final prefs2 = await SharedPreferences.getInstance();
      final repo2 = BookingDraftRepositoryImpl(
        BookingDraftLocalDataSourceImpl(prefs2),
      );

      final restored = (await repo2.getDraft()).getOrElse(
        () => fail('Expected draft restoration'),
      );
      expect(restored, draft);
      expect(restored!.seatCount, 3);
      expect(restored.infantCount, 1);
    });

    test(
      'saves and restores connecting journey draft with single shared passenger list across both legs',
      () async {
        final prefs = await SharedPreferences.getInstance();
        final repo = BookingDraftRepositoryImpl(
          BookingDraftLocalDataSourceImpl(prefs),
        );

        final draft = BookingDraftEntity(
          journeyType: BookingJourneyType.connecting,
          leg1TripId: 'trip_dac_rnp_d0',
          leg2TripId: 'trip_rnp_bgr_d0',
          passengerBreakdown: const PassengerBreakdown(
            adults: 1,
            children: 1,
            infants: 1,
          ),
          leg1SelectedSeatIds: const <String>['leg1_s1', 'leg1_s2'],
          leg2SelectedSeatIds: const <String>['leg2_s1', 'leg2_s2'],
          passengers: const <BookingDraftPassengerEntity>[
            BookingDraftPassengerEntity(
              passengerGroupIndex: 1,
              fullName: 'Guest Traveler',
              mobile: '01811000001',
            ),
            BookingDraftPassengerEntity(
              passengerGroupIndex: 2,
              fullName: 'Child Traveler',
              mobile: '01811000001',
            ),
          ],
          cachedHoldExpiry: DateTime.utc(2026, 12, 2, 12, 5),
          ownerContext: const BookingDraftOwnerContext.guest('guest-uuid-123'),
          updatedAt: DateTime.utc(2026, 12, 2, 12, 0),
        );

        await repo.saveDraft(draft);
        final restored = (await repo.getDraft()).getOrElse(
          () => fail('Expected connecting draft'),
        );
        expect(restored, draft);
        expect(restored!.isConnecting, isTrue);
        expect(restored.seatCount, 2);
        expect(restored.infantCount, 1);
        expect(restored.passengers.length, 2);
      },
    );

    test(
      'handles missing draft, malformed/incompatible JSON safely, and explicit clearDraft',
      () async {
        final prefs = await SharedPreferences.getInstance();
        final repo = BookingDraftRepositoryImpl(
          BookingDraftLocalDataSourceImpl(prefs),
        );

        // Missing draft
        expect(
          await repo.getDraft(),
          const Right<Failure, BookingDraftEntity?>(null),
        );

        // Malformed JSON
        await prefs.setString(
          PreferenceKeys.bookingDraftJson,
          '{not-valid-json',
        );
        expect(
          await repo.getDraft(),
          const Left<Failure, BookingDraftEntity?>(
            Failure(
              type: FailureType.validation,
              code: 'booking_draft_corrupted',
            ),
          ),
        );

        // Incompatible schema version / mismatched seat_count vs passenger_breakdown
        final badVersionMap = BookingDraftModel.toMap(
          BookingDraftEntity(
            journeyType: BookingJourneyType.direct,
            leg1TripId: 'trip_dac_rjh_d0',
            passengerBreakdown: const PassengerBreakdown(adults: 1),
            updatedAt: DateTime.utc(2026, 12, 2, 12, 0),
          ),
        )..['schema_version'] = 99;
        await prefs.setString(
          PreferenceKeys.bookingDraftJson,
          jsonEncode(badVersionMap),
        );
        expect(
          await repo.getDraft(),
          const Left<Failure, BookingDraftEntity?>(
            Failure(
              type: FailureType.validation,
              code: 'booking_draft_corrupted',
            ),
          ),
        );

        // Clear removes draft
        await repo.clearDraft();
        expect(
          await repo.getDraft(),
          const Right<Failure, BookingDraftEntity?>(null),
        );
      },
    );

    test(
      'creates zero SQLite booking_drafts table and stores zero encryption keys or QR raw tokens in SharedPreferences',
      () async {
        final db = await AppDatabase.instance.database;
        final tables = await db.rawQuery(
          "SELECT name FROM sqlite_master WHERE type = 'table' AND name = 'booking_drafts'",
        );
        expect(tables, isEmpty);

        final prefs = await SharedPreferences.getInstance();
        final store = GuestSessionStoreImpl(prefs);
        final guestId = (await store.getOrCreateGuestSessionId()).getOrElse(
          () => fail('Expected guest id'),
        );
        final repo = BookingDraftRepositoryImpl(
          BookingDraftLocalDataSourceImpl(prefs),
        );
        await repo.saveDraft(
          BookingDraftEntity(
            journeyType: BookingJourneyType.direct,
            leg1TripId: 'trip_dac_rjh_d0',
            passengerBreakdown: const PassengerBreakdown(adults: 1),
            ownerContext: BookingDraftOwnerContext.guest(guestId),
            updatedAt: DateTime.utc(2026, 12, 2, 12, 0),
          ),
        );

        for (final key in prefs.getKeys()) {
          expect(key, isNot(contains('qr_master_key')));
          expect(key, isNot(contains('qr_token')));
          expect(key, isNot(contains('password')));
        }
        final rawDraft = prefs.getString(PreferenceKeys.bookingDraftJson)!;
        expect(rawDraft, isNot(contains('encrypted_token')));
        expect(rawDraft, isNot(contains('raw_token')));
        expect(rawDraft, isNot(contains('token_hash')));
        expect(rawDraft, isNot(contains('jatranova_qr_master_key')));
      },
    );
  });
}
