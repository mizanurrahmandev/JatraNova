import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/saved_passengers/domain/entities/saved_passenger_entity.dart';
import 'package:jatra_nova/features/saved_passengers/domain/usecases/i_add_saved_passenger_usecase.dart';
import 'package:jatra_nova/features/saved_passengers/domain/usecases/i_delete_saved_passenger_usecase.dart';
import 'package:jatra_nova/features/saved_passengers/domain/usecases/i_get_saved_passenger_by_id_usecase.dart';
import 'package:jatra_nova/features/saved_passengers/domain/usecases/i_get_saved_passengers_usecase.dart';
import 'package:jatra_nova/features/saved_passengers/domain/usecases/i_update_saved_passenger_usecase.dart';
import 'package:jatra_nova/features/saved_passengers/presentation/bloc/saved_passengers_bloc.dart';
import 'package:jatra_nova/features/saved_passengers/presentation/bloc/saved_passengers_event.dart';
import 'package:jatra_nova/features/saved_passengers/presentation/bloc/saved_passengers_state.dart';
import 'package:mocktail/mocktail.dart';

class _MockGetSavedPassengersUsecase extends Mock
    implements IGetSavedPassengersUsecase {}

class _MockGetSavedPassengerByIdUsecase extends Mock
    implements IGetSavedPassengerByIdUsecase {}

class _MockAddSavedPassengerUsecase extends Mock
    implements IAddSavedPassengerUsecase {}

class _MockUpdateSavedPassengerUsecase extends Mock
    implements IUpdateSavedPassengerUsecase {}

class _MockDeleteSavedPassengerUsecase extends Mock
    implements IDeleteSavedPassengerUsecase {}

void main() {
  late _MockGetSavedPassengersUsecase getAllUsecase;
  late _MockGetSavedPassengerByIdUsecase getByIdUsecase;
  late _MockAddSavedPassengerUsecase addUsecase;
  late _MockUpdateSavedPassengerUsecase updateUsecase;
  late _MockDeleteSavedPassengerUsecase deleteUsecase;

  final p1 = SavedPassengerEntity(
    id: 'sp-1',
    userId: 'user_rahim',
    fullName: 'Ayesha Begum',
    displayName: 'Ayesha',
    mobile: '01811000011',
    email: 'ayesha@example.com',
    relationshipLabel: 'spouse',
    createdAt: DateTime.utc(2026, 12, 1),
    updatedAt: DateTime.utc(2026, 12, 1),
  );

  final p2 = SavedPassengerEntity(
    id: 'sp-2',
    userId: 'user_rahim',
    fullName: 'Md Tariq Hasan',
    displayName: 'Tariq Bhai',
    mobile: '01911000022',
    email: null,
    relationshipLabel: 'friend',
    createdAt: DateTime.utc(2026, 12, 1, 1),
    updatedAt: DateTime.utc(2026, 12, 1, 1),
  );

  final p1Updated = SavedPassengerEntity(
    id: 'sp-1',
    userId: 'user_rahim',
    fullName: 'Ayesha Rahman',
    displayName: 'Ayesha Apu',
    mobile: '01811000099',
    email: null,
    relationshipLabel: 'sibling',
    createdAt: p1.createdAt,
    updatedAt: DateTime.utc(2026, 12, 2),
  );

  SavedPassengersBloc buildBloc() => SavedPassengersBloc(
    getAllUsecase,
    getByIdUsecase,
    addUsecase,
    updateUsecase,
    deleteUsecase,
  );

  setUp(() {
    getAllUsecase = _MockGetSavedPassengersUsecase();
    getByIdUsecase = _MockGetSavedPassengerByIdUsecase();
    addUsecase = _MockAddSavedPassengerUsecase();
    updateUsecase = _MockUpdateSavedPassengerUsecase();
    deleteUsecase = _MockDeleteSavedPassengerUsecase();
  });

  group('SavedPassengersBloc', () {
    test('initial state and event props contain no arbitrary userId', () {
      final bloc = buildBloc();
      addTearDown(bloc.close);

      expect(bloc.state, const SavedPassengersState.initial());
      expect(bloc.state.status, SavedPassengersStatus.initial);
      expect(bloc.state.passengers, isEmpty);
      expect(bloc.state.selectedPassenger, isNull);
      expect(bloc.state.isLoading, isFalse);
      expect(bloc.state.isEmpty, isFalse);

      expect(const SavedPassengersLoadRequested().props, isEmpty);
      expect(const SavedPassengersRefreshRequested().props, isEmpty);
      expect(const SavedPassengerByIdRequested('sp-1').props, <Object?>[
        'sp-1',
      ]);
      expect(const SavedPassengerDeleteRequested('sp-1').props, <Object?>[
        'sp-1',
      ]);
      expect(
        const SavedPassengerAddRequested(
          fullName: 'Name',
          displayName: 'Nick',
          mobile: '01811000011',
          email: 'a@b.com',
          relationshipLabel: 'friend',
        ).props,
        <Object?>['Name', 'Nick', '01811000011', 'a@b.com', 'friend'],
      );
    });

    test(
      'emits loading then empty state when user has zero passengers',
      () async {
        when(
          () => getAllUsecase(),
        ).thenAnswer((_) async => const Right(<SavedPassengerEntity>[]));

        final bloc = buildBloc();
        addTearDown(bloc.close);

        bloc.add(const SavedPassengersLoadRequested());
        await expectLater(
          bloc.stream,
          emitsInOrder(<SavedPassengersState>[
            const SavedPassengersState(status: SavedPassengersStatus.loading),
            const SavedPassengersState(
              status: SavedPassengersStatus.empty,
              passengers: <SavedPassengerEntity>[],
            ),
          ]),
        );

        expect(bloc.state.isEmpty, isTrue);
        expect(bloc.state.isLoading, isFalse);
      },
    );

    test(
      'emits loading then loaded state for non-empty list and supports refresh',
      () async {
        var callCount = 0;
        when(() => getAllUsecase()).thenAnswer((_) async {
          callCount++;
          if (callCount == 1) {
            return Right<Failure, List<SavedPassengerEntity>>(
              <SavedPassengerEntity>[p1],
            );
          }
          return Right<Failure, List<SavedPassengerEntity>>(
            <SavedPassengerEntity>[p2, p1],
          );
        });

        final bloc = buildBloc();
        addTearDown(bloc.close);

        bloc.add(const SavedPassengersLoadRequested());
        await expectLater(
          bloc.stream,
          emitsInOrder(<SavedPassengersState>[
            const SavedPassengersState(status: SavedPassengersStatus.loading),
            SavedPassengersState(
              status: SavedPassengersStatus.loaded,
              passengers: <SavedPassengerEntity>[p1],
            ),
          ]),
        );

        bloc.add(const SavedPassengersRefreshRequested());
        await expectLater(
          bloc.stream,
          emitsInOrder(<SavedPassengersState>[
            SavedPassengersState(
              status: SavedPassengersStatus.loading,
              passengers: <SavedPassengerEntity>[p1],
            ),
            SavedPassengersState(
              status: SavedPassengersStatus.loaded,
              passengers: <SavedPassengerEntity>[p2, p1],
            ),
          ]),
        );

        verify(() => getAllUsecase()).called(2);
      },
    );

    test('emits unauthorized and database failures accurately', () async {
      when(() => getAllUsecase()).thenAnswer(
        (_) async => const Left<Failure, List<SavedPassengerEntity>>(
          Failure(
            type: FailureType.unauthorized,
            code: 'authentication_required',
          ),
        ),
      );

      final bloc = buildBloc();
      addTearDown(bloc.close);

      bloc.add(const SavedPassengersLoadRequested());
      await expectLater(
        bloc.stream,
        emitsInOrder(<SavedPassengersState>[
          const SavedPassengersState(status: SavedPassengersStatus.loading),
          const SavedPassengersState(
            status: SavedPassengersStatus.failure,
            failureType: FailureType.unauthorized,
            failureCode: 'authentication_required',
          ),
        ]),
      );
      expect(bloc.state.isUnauthorized, isTrue);

      when(() => getAllUsecase()).thenAnswer(
        (_) async => const Left<Failure, List<SavedPassengerEntity>>(
          Failure(type: FailureType.database, code: 'database_error'),
        ),
      );
      bloc.add(const SavedPassengersRefreshRequested());
      await expectLater(
        bloc.stream,
        emitsInOrder(<SavedPassengersState>[
          const SavedPassengersState(status: SavedPassengersStatus.loading),
          const SavedPassengersState(
            status: SavedPassengersStatus.failure,
            failureType: FailureType.database,
            failureCode: 'database_error',
          ),
        ]),
      );
      expect(bloc.state.isDatabaseFailure, isTrue);
    });

    test(
      'loads passenger by ID and maps not-found error while preserving list',
      () async {
        when(() => getAllUsecase()).thenAnswer(
          (_) async => Right<Failure, List<SavedPassengerEntity>>(
            <SavedPassengerEntity>[p1],
          ),
        );
        when(
          () => getByIdUsecase('sp-1'),
        ).thenAnswer((_) async => Right<Failure, SavedPassengerEntity>(p1));
        when(() => getByIdUsecase('missing')).thenAnswer(
          (_) async => const Left<Failure, SavedPassengerEntity>(
            Failure(
              type: FailureType.notFound,
              code: 'saved_passenger_not_found',
            ),
          ),
        );

        final bloc = buildBloc();
        addTearDown(bloc.close);

        bloc.add(const SavedPassengersLoadRequested());
        await expectLater(
          bloc.stream,
          emitsThrough(
            predicate<SavedPassengersState>(
              (s) => s.status == SavedPassengersStatus.loaded,
            ),
          ),
        );

        bloc.add(const SavedPassengerByIdRequested('sp-1'));
        await expectLater(
          bloc.stream,
          emitsInOrder(<SavedPassengersState>[
            SavedPassengersState(
              status: SavedPassengersStatus.loading,
              passengers: <SavedPassengerEntity>[p1],
            ),
            SavedPassengersState(
              status: SavedPassengersStatus.passengerLoaded,
              passengers: <SavedPassengerEntity>[p1],
              selectedPassenger: p1,
            ),
          ]),
        );

        bloc.add(const SavedPassengerByIdRequested('missing'));
        await expectLater(
          bloc.stream,
          emitsInOrder(<SavedPassengersState>[
            SavedPassengersState(
              status: SavedPassengersStatus.loading,
              passengers: <SavedPassengerEntity>[p1],
              selectedPassenger: p1,
            ),
            SavedPassengersState(
              status: SavedPassengersStatus.failure,
              passengers: <SavedPassengerEntity>[p1],
              selectedPassenger: p1,
              failureType: FailureType.notFound,
              failureCode: 'saved_passenger_not_found',
            ),
          ]),
        );
        expect(bloc.state.isNotFound, isTrue);
        expect(bloc.state.passengers, <SavedPassengerEntity>[p1]);
      },
    );

    test(
      'adds passenger successfully and preserves list on duplicate conflict or own-mobile error',
      () async {
        when(() => getAllUsecase()).thenAnswer(
          (_) async => Right<Failure, List<SavedPassengerEntity>>(
            <SavedPassengerEntity>[p1],
          ),
        );
        when(
          () => addUsecase(
            fullName: 'Md Tariq Hasan',
            displayName: 'Tariq Bhai',
            mobile: '01911000022',
            email: null,
            relationshipLabel: 'friend',
          ),
        ).thenAnswer((_) async => Right<Failure, SavedPassengerEntity>(p2));

        final bloc = buildBloc();
        addTearDown(bloc.close);

        bloc.add(const SavedPassengersLoadRequested());
        await expectLater(
          bloc.stream,
          emitsThrough(
            predicate<SavedPassengersState>(
              (s) => s.status == SavedPassengersStatus.loaded,
            ),
          ),
        );

        bloc.add(
          const SavedPassengerAddRequested(
            fullName: 'Md Tariq Hasan',
            displayName: 'Tariq Bhai',
            mobile: '01911000022',
            email: null,
            relationshipLabel: 'friend',
          ),
        );
        await expectLater(
          bloc.stream,
          emitsInOrder(<SavedPassengersState>[
            SavedPassengersState(
              status: SavedPassengersStatus.loading,
              passengers: <SavedPassengerEntity>[p1],
            ),
            SavedPassengersState(
              status: SavedPassengersStatus.addSuccess,
              passengers: <SavedPassengerEntity>[p2, p1],
              selectedPassenger: p2,
            ),
          ]),
        );

        // Duplicate mobile conflict preserves existing [p2, p1].
        when(
          () => addUsecase(
            fullName: 'Duplicate',
            displayName: null,
            mobile: '01911000022',
            email: null,
            relationshipLabel: null,
          ),
        ).thenAnswer(
          (_) async => const Left<Failure, SavedPassengerEntity>(
            Failure(
              type: FailureType.conflict,
              code: 'duplicate_saved_passenger_mobile',
            ),
          ),
        );

        bloc.add(
          const SavedPassengerAddRequested(
            fullName: 'Duplicate',
            mobile: '01911000022',
          ),
        );
        await expectLater(
          bloc.stream,
          emitsInOrder(<SavedPassengersState>[
            SavedPassengersState(
              status: SavedPassengersStatus.loading,
              passengers: <SavedPassengerEntity>[p2, p1],
              selectedPassenger: p2,
            ),
            SavedPassengersState(
              status: SavedPassengersStatus.failure,
              passengers: <SavedPassengerEntity>[p2, p1],
              selectedPassenger: p2,
              failureType: FailureType.conflict,
              failureCode: 'duplicate_saved_passenger_mobile',
            ),
          ]),
        );
        expect(bloc.state.isDuplicateMobileConflict, isTrue);
        expect(bloc.state.passengers, <SavedPassengerEntity>[p2, p1]);

        // Own-account mobile validation error preserves existing [p2, p1].
        when(
          () => addUsecase(
            fullName: 'Self Mobile',
            displayName: null,
            mobile: '01711000001',
            email: null,
            relationshipLabel: null,
          ),
        ).thenAnswer(
          (_) async => const Left<Failure, SavedPassengerEntity>(
            Failure(
              type: FailureType.validation,
              code: 'own_mobile_not_allowed',
            ),
          ),
        );

        bloc.add(
          const SavedPassengerAddRequested(
            fullName: 'Self Mobile',
            mobile: '01711000001',
          ),
        );
        await expectLater(
          bloc.stream,
          emitsInOrder(<SavedPassengersState>[
            SavedPassengersState(
              status: SavedPassengersStatus.loading,
              passengers: <SavedPassengerEntity>[p2, p1],
              selectedPassenger: p2,
            ),
            SavedPassengersState(
              status: SavedPassengersStatus.failure,
              passengers: <SavedPassengerEntity>[p2, p1],
              selectedPassenger: p2,
              failureType: FailureType.validation,
              failureCode: 'own_mobile_not_allowed',
            ),
          ]),
        );
        expect(bloc.state.isOwnMobileValidationError, isTrue);
        expect(bloc.state.passengers, <SavedPassengerEntity>[p2, p1]);
      },
    );

    test(
      'updates passenger cleanly and preserves list when update fails',
      () async {
        when(() => getAllUsecase()).thenAnswer(
          (_) async => Right<Failure, List<SavedPassengerEntity>>(
            <SavedPassengerEntity>[p1, p2],
          ),
        );
        when(
          () => updateUsecase(
            id: 'sp-1',
            fullName: 'Ayesha Rahman',
            displayName: 'Ayesha Apu',
            mobile: '01811000099',
            email: null,
            relationshipLabel: 'sibling',
          ),
        ).thenAnswer(
          (_) async => Right<Failure, SavedPassengerEntity>(p1Updated),
        );

        final bloc = buildBloc();
        addTearDown(bloc.close);

        bloc.add(const SavedPassengersLoadRequested());
        await expectLater(
          bloc.stream,
          emitsThrough(
            predicate<SavedPassengersState>(
              (s) => s.status == SavedPassengersStatus.loaded,
            ),
          ),
        );

        bloc.add(
          const SavedPassengerUpdateRequested(
            id: 'sp-1',
            fullName: 'Ayesha Rahman',
            displayName: 'Ayesha Apu',
            mobile: '01811000099',
            email: null,
            relationshipLabel: 'sibling',
          ),
        );
        await expectLater(
          bloc.stream,
          emitsInOrder(<SavedPassengersState>[
            SavedPassengersState(
              status: SavedPassengersStatus.loading,
              passengers: <SavedPassengerEntity>[p1, p2],
            ),
            SavedPassengersState(
              status: SavedPassengersStatus.updateSuccess,
              passengers: <SavedPassengerEntity>[p1Updated, p2],
              selectedPassenger: p1Updated,
            ),
          ]),
        );

        // Update failure preserves [p1Updated, p2].
        when(
          () => updateUsecase(
            id: 'sp-1',
            fullName: 'Ayesha',
            displayName: null,
            mobile: '01911000022',
            email: null,
            relationshipLabel: null,
          ),
        ).thenAnswer(
          (_) async => const Left<Failure, SavedPassengerEntity>(
            Failure(
              type: FailureType.conflict,
              code: 'duplicate_saved_passenger_mobile',
            ),
          ),
        );

        bloc.add(
          const SavedPassengerUpdateRequested(
            id: 'sp-1',
            fullName: 'Ayesha',
            mobile: '01911000022',
          ),
        );
        await expectLater(
          bloc.stream,
          emitsInOrder(<SavedPassengersState>[
            SavedPassengersState(
              status: SavedPassengersStatus.loading,
              passengers: <SavedPassengerEntity>[p1Updated, p2],
              selectedPassenger: p1Updated,
            ),
            SavedPassengersState(
              status: SavedPassengersStatus.failure,
              passengers: <SavedPassengerEntity>[p1Updated, p2],
              selectedPassenger: p1Updated,
              failureType: FailureType.conflict,
              failureCode: 'duplicate_saved_passenger_mobile',
            ),
          ]),
        );
        expect(bloc.state.passengers, <SavedPassengerEntity>[p1Updated, p2]);
      },
    );

    test(
      'deletes passenger cleanly, clears matching selection, and preserves list on delete failure',
      () async {
        when(() => getAllUsecase()).thenAnswer(
          (_) async => Right<Failure, List<SavedPassengerEntity>>(
            <SavedPassengerEntity>[p1, p2],
          ),
        );
        when(
          () => getByIdUsecase('sp-1'),
        ).thenAnswer((_) async => Right<Failure, SavedPassengerEntity>(p1));
        when(
          () => deleteUsecase('sp-1'),
        ).thenAnswer((_) async => const Right<Failure, Unit>(unit));
        when(() => deleteUsecase('sp-2')).thenAnswer(
          (_) async => const Left<Failure, Unit>(
            Failure(type: FailureType.database, code: 'database_error'),
          ),
        );

        final bloc = buildBloc();
        addTearDown(bloc.close);

        bloc.add(const SavedPassengersLoadRequested());
        await expectLater(
          bloc.stream,
          emitsThrough(
            predicate<SavedPassengersState>(
              (s) => s.status == SavedPassengersStatus.loaded,
            ),
          ),
        );

        bloc.add(const SavedPassengerByIdRequested('sp-1'));
        await expectLater(
          bloc.stream,
          emitsThrough(
            predicate<SavedPassengersState>(
              (s) => s.status == SavedPassengersStatus.passengerLoaded,
            ),
          ),
        );

        // Delete failure on sp-2 preserves [p1, p2].
        bloc.add(const SavedPassengerDeleteRequested('sp-2'));
        await expectLater(
          bloc.stream,
          emitsInOrder(<SavedPassengersState>[
            SavedPassengersState(
              status: SavedPassengersStatus.loading,
              passengers: <SavedPassengerEntity>[p1, p2],
              selectedPassenger: p1,
            ),
            SavedPassengersState(
              status: SavedPassengersStatus.failure,
              passengers: <SavedPassengerEntity>[p1, p2],
              selectedPassenger: p1,
              failureType: FailureType.database,
              failureCode: 'database_error',
            ),
          ]),
        );

        // Delete success on sp-1 removes sp-1 and clears selectedPassenger.
        bloc.add(const SavedPassengerDeleteRequested('sp-1'));
        await expectLater(
          bloc.stream,
          emitsInOrder(<SavedPassengersState>[
            SavedPassengersState(
              status: SavedPassengersStatus.loading,
              passengers: <SavedPassengerEntity>[p1, p2],
              selectedPassenger: p1,
            ),
            SavedPassengersState(
              status: SavedPassengersStatus.deleteSuccess,
              passengers: <SavedPassengerEntity>[p2],
              selectedPassenger: null,
            ),
          ]),
        );
      },
    );

    test(
      'ignores overlapping events while an operation is in flight',
      () async {
        final completer =
            Completer<Either<Failure, List<SavedPassengerEntity>>>();
        when(() => getAllUsecase()).thenAnswer((_) => completer.future);

        final bloc = buildBloc();
        addTearDown(bloc.close);

        bloc
          ..add(const SavedPassengersLoadRequested())
          ..add(const SavedPassengersRefreshRequested())
          ..add(const SavedPassengerDeleteRequested('sp-1'));

        await expectLater(
          bloc.stream,
          emits(
            const SavedPassengersState(status: SavedPassengersStatus.loading),
          ),
        );

        completer.complete(
          Right<Failure, List<SavedPassengerEntity>>(<SavedPassengerEntity>[
            p1,
          ]),
        );
        await expectLater(
          bloc.stream,
          emits(
            SavedPassengersState(
              status: SavedPassengersStatus.loaded,
              passengers: <SavedPassengerEntity>[p1],
            ),
          ),
        );

        verify(() => getAllUsecase()).called(1);
        verifyZeroInteractions(deleteUsecase);
      },
    );
  });
}
