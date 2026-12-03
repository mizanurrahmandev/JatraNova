import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/authentication/domain/entities/user_entity.dart';
import 'package:jatra_nova/features/authentication/domain/usecases/i_get_user_by_id_usecase.dart';
import 'package:jatra_nova/features/settings/domain/entities/profile_avatar_presets.dart';
import 'package:jatra_nova/features/settings/domain/usecases/i_update_profile_usecase.dart';
import 'package:jatra_nova/features/settings/presentation/bloc/edit_profile_bloc.dart';
import 'package:jatra_nova/features/settings/presentation/bloc/edit_profile_event.dart';
import 'package:jatra_nova/features/settings/presentation/bloc/edit_profile_state.dart';
import 'package:mocktail/mocktail.dart';

class _MockGetUserByIdUsecase extends Mock implements IGetUserByIdUsecase {}

class _MockUpdateProfileUsecase extends Mock implements IUpdateProfileUsecase {}

void main() {
  late _MockGetUserByIdUsecase getUserByIdUsecase;
  late _MockUpdateProfileUsecase updateProfileUsecase;

  final rahim = UserEntity(
    id: 'user_rahim',
    fullName: 'Rahim Ahmed',
    mobile: '01711000001',
    email: 'rahim@jatranova.demo',
    avatarKey: ProfileAvatarPresets.initials,
    createdAt: DateTime.utc(2026, 11, 29),
    updatedAt: DateTime.utc(2026, 11, 29),
  );

  final updatedRahim = UserEntity(
    id: 'user_rahim',
    fullName: 'Rahim Updated',
    mobile: '01711000001',
    email: 'rahim.new@jatranova.demo',
    avatarKey: ProfileAvatarPresets.traveler,
    createdAt: DateTime.utc(2026, 11, 29),
    updatedAt: DateTime.utc(2026, 12, 2),
  );

  setUp(() {
    getUserByIdUsecase = _MockGetUserByIdUsecase();
    updateProfileUsecase = _MockUpdateProfileUsecase();
  });

  group('EditProfileBloc', () {
    test('loads initial user data into ready state', () async {
      when(
        () => getUserByIdUsecase('user_rahim'),
      ).thenAnswer((_) async => Right<Failure, UserEntity>(rahim));

      final bloc = EditProfileBloc(getUserByIdUsecase, updateProfileUsecase);
      addTearDown(bloc.close);

      bloc.add(const EditProfileStarted('user_rahim'));
      await expectLater(
        bloc.stream,
        emitsInOrder(<EditProfileState>[
          const EditProfileState(loadStatus: EditProfileLoadStatus.loading),
          EditProfileState(
            loadStatus: EditProfileLoadStatus.ready,
            user: rahim,
            fullName: rahim.fullName,
            email: rahim.email!,
            mobile: rahim.mobile,
            avatarKey: rahim.avatarKey,
          ),
        ]),
      );
    });

    test(
      'emits field validation errors without calling update usecase',
      () async {
        when(
          () => getUserByIdUsecase('user_rahim'),
        ).thenAnswer((_) async => Right<Failure, UserEntity>(rahim));

        final bloc = EditProfileBloc(getUserByIdUsecase, updateProfileUsecase);
        addTearDown(bloc.close);

        bloc.add(const EditProfileStarted('user_rahim'));
        await expectLater(
          bloc.stream,
          emitsThrough(
            predicate<EditProfileState>(
              (s) => s.loadStatus == EditProfileLoadStatus.ready,
            ),
          ),
        );

        bloc
          ..add(const EditProfileFullNameChanged('  '))
          ..add(const EditProfileEmailChanged('bad-email'))
          ..add(const EditProfileSubmitted());

        await expectLater(
          bloc.stream,
          emitsThrough(
            predicate<EditProfileState>(
              (s) =>
                  s.fullNameError == EditProfileFullNameError.required &&
                  s.emailError == EditProfileEmailError.invalid,
            ),
          ),
        );

        verifyNever(
          () => updateProfileUsecase(
            userId: any(named: 'userId'),
            fullName: any(named: 'fullName'),
            email: any(named: 'email'),
            avatarKey: any(named: 'avatarKey'),
          ),
        );
      },
    );

    test(
      'updates user profile and prevents duplicate submissions while submitting',
      () async {
        when(
          () => getUserByIdUsecase('user_rahim'),
        ).thenAnswer((_) async => Right<Failure, UserEntity>(rahim));

        final completer = Completer<Either<Failure, UserEntity>>();
        when(
          () => updateProfileUsecase(
            userId: 'user_rahim',
            fullName: 'Rahim Updated',
            email: 'rahim.new@jatranova.demo',
            avatarKey: ProfileAvatarPresets.traveler,
          ),
        ).thenAnswer((_) => completer.future);

        final bloc = EditProfileBloc(getUserByIdUsecase, updateProfileUsecase);
        addTearDown(bloc.close);

        bloc.add(const EditProfileStarted('user_rahim'));
        await expectLater(
          bloc.stream,
          emitsThrough(
            predicate<EditProfileState>(
              (s) => s.loadStatus == EditProfileLoadStatus.ready,
            ),
          ),
        );

        bloc
          ..add(const EditProfileFullNameChanged('  Rahim Updated '))
          ..add(const EditProfileEmailChanged('RAHIM.NEW@JATRANOVA.DEMO'))
          ..add(const EditProfileAvatarSelected(ProfileAvatarPresets.traveler))
          ..add(const EditProfileSubmitted())
          ..add(const EditProfileSubmitted());

        await expectLater(
          bloc.stream,
          emitsThrough(
            predicate<EditProfileState>(
              (s) => s.submitStatus == EditProfileSubmitStatus.submitting,
            ),
          ),
        );

        completer.complete(Right<Failure, UserEntity>(updatedRahim));

        await expectLater(
          bloc.stream,
          emits(
            predicate<EditProfileState>(
              (s) =>
                  s.submitStatus == EditProfileSubmitStatus.success &&
                  s.user == updatedRahim &&
                  s.fullName == 'Rahim Updated' &&
                  s.email == 'rahim.new@jatranova.demo' &&
                  s.avatarKey == ProfileAvatarPresets.traveler,
            ),
          ),
        );

        verify(
          () => updateProfileUsecase(
            userId: 'user_rahim',
            fullName: 'Rahim Updated',
            email: 'rahim.new@jatranova.demo',
            avatarKey: ProfileAvatarPresets.traveler,
          ),
        ).called(1);
      },
    );

    test(
      'emits failure state when repository returns conflict or database error',
      () async {
        when(
          () => getUserByIdUsecase('user_rahim'),
        ).thenAnswer((_) async => Right<Failure, UserEntity>(rahim));
        when(
          () => updateProfileUsecase(
            userId: 'user_rahim',
            fullName: 'Rahim Ahmed',
            email: 'karim@jatranova.demo',
            avatarKey: ProfileAvatarPresets.initials,
          ),
        ).thenAnswer(
          (_) async => const Left<Failure, UserEntity>(
            Failure(type: FailureType.conflict, code: 'email_already_exists'),
          ),
        );

        final bloc = EditProfileBloc(getUserByIdUsecase, updateProfileUsecase);
        addTearDown(bloc.close);

        bloc.add(const EditProfileStarted('user_rahim'));
        await expectLater(
          bloc.stream,
          emitsThrough(
            predicate<EditProfileState>(
              (s) => s.loadStatus == EditProfileLoadStatus.ready,
            ),
          ),
        );

        bloc
          ..add(const EditProfileEmailChanged('karim@jatranova.demo'))
          ..add(const EditProfileSubmitted());

        await expectLater(
          bloc.stream,
          emitsThrough(
            predicate<EditProfileState>(
              (s) =>
                  s.submitStatus == EditProfileSubmitStatus.failure &&
                  s.failureType == FailureType.conflict &&
                  s.failureCode == 'email_already_exists',
            ),
          ),
        );
      },
    );
  });
}
