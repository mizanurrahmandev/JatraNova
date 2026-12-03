import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/authentication/domain/entities/user_entity.dart';
import 'package:jatra_nova/features/authentication/domain/usecases/i_get_user_by_id_usecase.dart';
import 'package:jatra_nova/features/settings/presentation/bloc/profile_bloc.dart';
import 'package:jatra_nova/features/settings/presentation/bloc/profile_event.dart';
import 'package:jatra_nova/features/settings/presentation/bloc/profile_state.dart';
import 'package:mocktail/mocktail.dart';

class _MockGetUserByIdUsecase extends Mock implements IGetUserByIdUsecase {}

void main() {
  late _MockGetUserByIdUsecase getUserByIdUsecase;

  final rahim = UserEntity(
    id: 'user_rahim',
    fullName: 'Rahim Ahmed',
    mobile: '01711000001',
    email: 'rahim@jatranova.demo',
    avatarKey: 'initials',
    createdAt: DateTime.utc(2026, 11, 29),
    updatedAt: DateTime.utc(2026, 11, 29),
  );

  setUp(() {
    getUserByIdUsecase = _MockGetUserByIdUsecase();
  });

  group('ProfileBloc', () {
    test('initial state is ProfileState.initial()', () {
      final bloc = ProfileBloc(getUserByIdUsecase);
      expect(bloc.state, const ProfileState.initial());
      bloc.close();
    });

    test(
      'emits guest state without calling usecase when userId is null or empty',
      () async {
        final bloc = ProfileBloc(getUserByIdUsecase);
        addTearDown(bloc.close);

        bloc.add(const ProfileLoadRequested(null));
        bloc.add(const ProfileLoadRequested('   '));
        await expectLater(bloc.stream, emits(const ProfileState.guest()));
        verifyNever(() => getUserByIdUsecase(any()));
      },
    );

    test('emits loading then loaded when usecase returns user', () async {
      when(
        () => getUserByIdUsecase('user_rahim'),
      ).thenAnswer((_) async => Right<Failure, UserEntity>(rahim));

      final bloc = ProfileBloc(getUserByIdUsecase);
      addTearDown(bloc.close);

      bloc.add(const ProfileLoadRequested('user_rahim'));
      await expectLater(
        bloc.stream,
        emitsInOrder(<ProfileState>[
          const ProfileState.loading(),
          ProfileState.loaded(rahim),
        ]),
      );
      verify(() => getUserByIdUsecase('user_rahim')).called(1);
    });

    test(
      'emits loading then failure when user is missing or DB errors occur',
      () async {
        when(() => getUserByIdUsecase('missing')).thenAnswer(
          (_) async => const Left<Failure, UserEntity>(
            Failure(type: FailureType.notFound, code: 'user_not_found'),
          ),
        );
        when(() => getUserByIdUsecase('db_fail')).thenAnswer(
          (_) async => const Left<Failure, UserEntity>(
            Failure(type: FailureType.database, code: 'database_error'),
          ),
        );

        final bloc = ProfileBloc(getUserByIdUsecase);
        addTearDown(bloc.close);

        bloc.add(const ProfileLoadRequested('missing'));
        bloc.add(const ProfileLoadRequested('db_fail'));
        await expectLater(
          bloc.stream,
          emitsInOrder(const <ProfileState>[
            ProfileState.loading(),
            ProfileState.failure(FailureType.notFound),
            ProfileState.loading(),
            ProfileState.failure(FailureType.database),
          ]),
        );
      },
    );

    test(
      'emits guest state when ProfileSessionCleared is dispatched',
      () async {
        when(
          () => getUserByIdUsecase('user_rahim'),
        ).thenAnswer((_) async => Right<Failure, UserEntity>(rahim));

        final bloc = ProfileBloc(getUserByIdUsecase);
        addTearDown(bloc.close);

        bloc.add(const ProfileLoadRequested('user_rahim'));
        await expectLater(
          bloc.stream,
          emitsInOrder(<ProfileState>[
            const ProfileState.loading(),
            ProfileState.loaded(rahim),
          ]),
        );

        bloc.add(const ProfileSessionCleared());
        await expectLater(bloc.stream, emits(const ProfileState.guest()));
      },
    );

    test(
      'emits loaded user immediately when ProfileUserUpdated is dispatched',
      () async {
        final updatedRahim = UserEntity(
          id: 'user_rahim',
          fullName: 'Rahim Updated',
          mobile: '01711000001',
          email: 'rahim.new@jatranova.demo',
          avatarKey: 'preset_traveler',
          createdAt: DateTime.utc(2026, 11, 29),
          updatedAt: DateTime.utc(2026, 12, 2),
        );

        final bloc = ProfileBloc(getUserByIdUsecase);
        addTearDown(bloc.close);

        bloc.add(ProfileUserUpdated(updatedRahim));
        await expectLater(
          bloc.stream,
          emits(ProfileState.loaded(updatedRahim)),
        );
      },
    );
  });
}
