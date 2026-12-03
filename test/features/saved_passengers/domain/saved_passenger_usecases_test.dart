import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/core/utils/session_bloc.dart';
import 'package:jatra_nova/core/utils/session_state.dart';
import 'package:jatra_nova/features/authentication/domain/entities/user_entity.dart';
import 'package:jatra_nova/features/authentication/domain/repositories/i_auth_repository.dart';
import 'package:jatra_nova/features/saved_passengers/domain/entities/saved_passenger_entity.dart';
import 'package:jatra_nova/features/saved_passengers/domain/entities/saved_passenger_relationship.dart';
import 'package:jatra_nova/features/saved_passengers/domain/repositories/i_saved_passenger_repository.dart';
import 'package:jatra_nova/features/saved_passengers/domain/usecases/add_saved_passenger_usecase_impl.dart';
import 'package:jatra_nova/features/saved_passengers/domain/usecases/delete_saved_passenger_usecase_impl.dart';
import 'package:jatra_nova/features/saved_passengers/domain/usecases/get_saved_passenger_by_id_usecase_impl.dart';
import 'package:jatra_nova/features/saved_passengers/domain/usecases/get_saved_passengers_usecase_impl.dart';
import 'package:jatra_nova/features/saved_passengers/domain/usecases/update_saved_passenger_usecase_impl.dart';
import 'package:mocktail/mocktail.dart';

class _MockSavedPassengerRepository extends Mock
    implements ISavedPassengerRepository {}

class _MockAuthRepository extends Mock implements IAuthRepository {}

class _MockSessionBloc extends Mock implements SessionBloc {}

void main() {
  late _MockSavedPassengerRepository savedRepository;
  late _MockAuthRepository authRepository;
  late _MockSessionBloc sessionBloc;

  late GetSavedPassengersUsecaseImpl getAllUsecase;
  late GetSavedPassengerByIdUsecaseImpl getByIdUsecase;
  late AddSavedPassengerUsecaseImpl addUsecase;
  late UpdateSavedPassengerUsecaseImpl updateUsecase;
  late DeleteSavedPassengerUsecaseImpl deleteUsecase;

  final accountHolder = UserEntity(
    id: 'user_rahim',
    fullName: 'Rahim Ahmed',
    mobile: '01711000001',
    email: 'rahim@jatranova.demo',
    createdAt: DateTime.utc(2026, 11, 25),
    updatedAt: DateTime.utc(2026, 11, 25),
  );

  SavedPassengerEntity buildPassenger({
    String id = 'sp-1',
    String fullName = 'Md Karim Uddin',
    String displayName = 'Karim Bhai',
    String mobile = '01822000011',
    String? email = 'karim.friend@example.com',
    String? relationshipLabel = 'friend',
  }) {
    return SavedPassengerEntity(
      id: id,
      userId: 'user_rahim',
      fullName: fullName,
      displayName: displayName,
      mobile: mobile,
      email: email,
      relationshipLabel: relationshipLabel,
      createdAt: DateTime.utc(2026, 12, 1),
      updatedAt: DateTime.utc(2026, 12, 2),
    );
  }

  setUp(() {
    savedRepository = _MockSavedPassengerRepository();
    authRepository = _MockAuthRepository();
    sessionBloc = _MockSessionBloc();

    getAllUsecase = GetSavedPassengersUsecaseImpl(savedRepository, sessionBloc);
    getByIdUsecase = GetSavedPassengerByIdUsecaseImpl(
      savedRepository,
      sessionBloc,
    );
    addUsecase = AddSavedPassengerUsecaseImpl(
      savedRepository,
      authRepository,
      sessionBloc,
    );
    updateUsecase = UpdateSavedPassengerUsecaseImpl(
      savedRepository,
      authRepository,
      sessionBloc,
    );
    deleteUsecase = DeleteSavedPassengerUsecaseImpl(
      savedRepository,
      sessionBloc,
    );

    when(() => sessionBloc.state).thenReturn(
      const SessionState.authenticated(
        userId: 'user_rahim',
        isPersistent: true,
      ),
    );
    when(
      () => authRepository.getUserById('user_rahim'),
    ).thenAnswer((_) async => Right<Failure, UserEntity>(accountHolder));
  });

  group('Session ownership enforcement', () {
    test(
      'rejects unauthenticated/guest sessions across all use cases',
      () async {
        when(() => sessionBloc.state).thenReturn(const SessionState.guest());

        final getAll = await getAllUsecase();
        final getById = await getByIdUsecase('sp-1');
        final add = await addUsecase(
          fullName: 'Friend Name',
          mobile: '01822000011',
        );
        final update = await updateUsecase(
          id: 'sp-1',
          fullName: 'Friend Name',
          mobile: '01822000011',
        );
        final delete = await deleteUsecase('sp-1');

        for (final res in <Either<Failure, Object?>>[
          getAll,
          getById,
          add,
          update,
          delete,
        ]) {
          expect(
            res.fold((f) => f.type, (_) => null),
            FailureType.unauthorized,
          );
        }

        verifyZeroInteractions(savedRepository);
        verifyZeroInteractions(authRepository);
      },
    );
  });

  group('Add & Update validation rules (SP-01 to SP-06)', () {
    test(
      'validates Full Name required, min 2, max 80 after trimming',
      () async {
        final emptyRes = await addUsecase(
          fullName: '   ',
          mobile: '01822000011',
        );
        expect(emptyRes.fold((f) => f.code, (_) => null), 'full_name_required');

        final shortRes = await addUsecase(
          fullName: ' A ',
          mobile: '01822000011',
        );
        expect(
          shortRes.fold((f) => f.code, (_) => null),
          'full_name_too_short',
        );

        final longRes = await addUsecase(
          fullName: 'A' * 81,
          mobile: '01822000011',
        );
        expect(longRes.fold((f) => f.code, (_) => null), 'full_name_too_long');

        verifyZeroInteractions(savedRepository);
      },
    );

    test(
      'SP-01: derives Display Name from trimmed Full Name when blank or null',
      () async {
        final expected = buildPassenger(
          fullName: 'Ayesha   Begum',
          displayName: 'Ayesha   Begum',
          email: null,
          relationshipLabel: null,
        );
        when(
          () => savedRepository.addSavedPassenger(
            userId: 'user_rahim',
            fullName: 'Ayesha   Begum',
            displayName: 'Ayesha   Begum',
            mobile: '01822000011',
            email: null,
            relationshipLabel: null,
          ),
        ).thenAnswer(
          (_) async => Right<Failure, SavedPassengerEntity>(expected),
        );

        final result = await addUsecase(
          fullName: '  Ayesha   Begum  ',
          displayName: '   ',
          mobile: '+8801822000011',
          email: '   ',
          relationshipLabel: '   ',
        );

        expect(result.isRight(), isTrue);
        verify(
          () => savedRepository.addSavedPassenger(
            userId: 'user_rahim',
            fullName: 'Ayesha   Begum',
            displayName: 'Ayesha   Begum',
            mobile: '01822000011',
            email: null,
            relationshipLabel: null,
          ),
        ).called(1);
      },
    );

    test(
      'SP-01: preserves and trims custom Display Name separately from Full Name',
      () async {
        final expected = buildPassenger(
          fullName: 'Md Rahim Uddin',
          displayName: 'Rahim Bhai',
        );
        when(
          () => savedRepository.addSavedPassenger(
            userId: 'user_rahim',
            fullName: 'Md Rahim Uddin',
            displayName: 'Rahim Bhai',
            mobile: '01822000011',
            email: 'friend@example.com',
            relationshipLabel: 'friend',
          ),
        ).thenAnswer(
          (_) async => Right<Failure, SavedPassengerEntity>(expected),
        );

        final result = await addUsecase(
          fullName: '  Md Rahim Uddin  ',
          displayName: '  Rahim Bhai  ',
          mobile: '8801822000011',
          email: '  FRIEND@Example.COM ',
          relationshipLabel: 'friend',
        );

        expect(result, Right<Failure, SavedPassengerEntity>(expected));
      },
    );

    test(
      'SP-05: accepts all 6 approved stable relationship keys and rejects invalid/free-text keys',
      () async {
        for (final key in SavedPassengerRelationships.allKeys) {
          final entity = buildPassenger(relationshipLabel: key);
          when(
            () => savedRepository.addSavedPassenger(
              userId: 'user_rahim',
              fullName: 'Relative Name',
              displayName: 'Relative Name',
              mobile: '01822000011',
              email: null,
              relationshipLabel: key,
            ),
          ).thenAnswer(
            (_) async => Right<Failure, SavedPassengerEntity>(entity),
          );

          final res = await addUsecase(
            fullName: 'Relative Name',
            mobile: '01822000011',
            relationshipLabel: ' ${key.toUpperCase()} ',
          );
          expect(res.isRight(), isTrue, reason: 'Key $key should be accepted');
        }

        final invalidRel = await addUsecase(
          fullName: 'Relative Name',
          mobile: '01822000011',
          relationshipLabel: 'uncle',
        );
        expect(
          invalidRel.fold((f) => f.type, (_) => null),
          FailureType.validation,
        );
        expect(
          invalidRel.fold((f) => f.code, (_) => null),
          'relationship_invalid',
        );
      },
    );

    test('validates invalid mobile and invalid non-empty email', () async {
      final badMobile = await addUsecase(
        fullName: 'Test Passenger',
        mobile: '12345',
      );
      expect(badMobile.fold((f) => f.code, (_) => null), 'mobile_invalid');

      final badEmail = await addUsecase(
        fullName: 'Test Passenger',
        mobile: '01822000011',
        email: 'bad-email',
      );
      expect(badEmail.fold((f) => f.code, (_) => null), 'email_invalid');

      verifyZeroInteractions(savedRepository);
    });

    test(
      'SP-03: rejects saving authenticated user own canonical mobile on add and update',
      () async {
        for (final ownVariant in const <String>[
          '01711000001',
          '+8801711000001',
          '8801711000001',
        ]) {
          final addRes = await addUsecase(
            fullName: 'Rahim Duplicate',
            mobile: ownVariant,
          );
          expect(
            addRes.fold((f) => f.type, (_) => null),
            FailureType.validation,
          );
          expect(
            addRes.fold((f) => f.code, (_) => null),
            'own_mobile_not_allowed',
          );

          final updateRes = await updateUsecase(
            id: 'sp-1',
            fullName: 'Rahim Duplicate',
            mobile: ownVariant,
          );
          expect(
            updateRes.fold((f) => f.type, (_) => null),
            FailureType.validation,
          );
          expect(
            updateRes.fold((f) => f.code, (_) => null),
            'own_mobile_not_allowed',
          );
        }

        verifyZeroInteractions(savedRepository);
      },
    );

    test(
      'SP-02: propagates repository duplicate conflict failure cleanly',
      () async {
        when(
          () => savedRepository.addSavedPassenger(
            userId: 'user_rahim',
            fullName: 'Another Friend',
            displayName: 'Another Friend',
            mobile: '01822000011',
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

        final res = await addUsecase(
          fullName: 'Another Friend',
          mobile: '+8801822000011',
        );
        expect(res.fold((f) => f.type, (_) => null), FailureType.conflict);
        expect(
          res.fold((f) => f.code, (_) => null),
          'duplicate_saved_passenger_mobile',
        );
      },
    );

    test(
      'SP-06: imposes no artificial maximum passenger limit on getSavedPassengers',
      () async {
        final list = List<SavedPassengerEntity>.generate(
          25,
          (int i) => buildPassenger(
            id: 'sp-$i',
            fullName: 'Passenger $i',
            mobile: '018220000${i.toString().padLeft(2, '0')}',
          ),
        );
        when(
          () => savedRepository.getSavedPassengers(userId: 'user_rahim'),
        ).thenAnswer(
          (_) async => Right<Failure, List<SavedPassengerEntity>>(list),
        );

        final res = await getAllUsecase();
        expect(
          res.getOrElse(() => throw StateError('Expected list')).length,
          25,
        );
      },
    );

    test(
      'validates empty passengerId on getById, update, and delete',
      () async {
        final getRes = await getByIdUsecase('   ');
        final updateRes = await updateUsecase(
          id: '  ',
          fullName: 'Name',
          mobile: '01822000011',
        );
        final delRes = await deleteUsecase('');

        expect(getRes.fold((f) => f.type, (_) => null), FailureType.validation);
        expect(
          updateRes.fold((f) => f.type, (_) => null),
          FailureType.validation,
        );
        expect(delRes.fold((f) => f.type, (_) => null), FailureType.validation);
        verifyZeroInteractions(savedRepository);
      },
    );
  });
}
