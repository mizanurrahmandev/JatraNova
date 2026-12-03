import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/authentication/domain/entities/user_entity.dart';
import 'package:jatra_nova/features/authentication/domain/repositories/i_auth_repository.dart';
import 'package:jatra_nova/features/settings/domain/entities/profile_avatar_presets.dart';
import 'package:jatra_nova/features/settings/domain/usecases/update_profile_usecase_impl.dart';
import 'package:mocktail/mocktail.dart';

class _MockAuthRepository extends Mock implements IAuthRepository {}

void main() {
  late _MockAuthRepository repository;
  late UpdateProfileUsecaseImpl usecase;

  final updatedUser = UserEntity(
    id: 'user_rahim',
    fullName: 'Rahim   Ahmed',
    mobile: '01711000001',
    email: 'rahim@example.com',
    avatarKey: ProfileAvatarPresets.traveler,
    createdAt: DateTime.utc(2026, 11, 29),
    updatedAt: DateTime.utc(2026, 12, 2),
  );

  setUp(() {
    repository = _MockAuthRepository();
    usecase = UpdateProfileUsecaseImpl(repository);
  });

  group('UpdateProfileUsecaseImpl', () {
    test(
      'trims name preserving internal spaces, normalizes email, and delegates to repository',
      () async {
        when(
          () => repository.updateUserProfile(
            userId: 'user_rahim',
            fullName: 'Rahim   Ahmed',
            email: 'rahim@example.com',
            avatarKey: ProfileAvatarPresets.traveler,
          ),
        ).thenAnswer((_) async => Right<Failure, UserEntity>(updatedUser));

        final result = await usecase(
          userId: ' user_rahim ',
          fullName: '  Rahim   Ahmed  ',
          email: '  RAHIM@Example.COM ',
          avatarKey: ProfileAvatarPresets.traveler,
        );

        expect(result, Right<Failure, UserEntity>(updatedUser));
        verify(
          () => repository.updateUserProfile(
            userId: 'user_rahim',
            fullName: 'Rahim   Ahmed',
            email: 'rahim@example.com',
            avatarKey: ProfileAvatarPresets.traveler,
          ),
        ).called(1);
      },
    );

    test(
      'passes null email when optional email is empty and falls back invalid avatarKey to initials',
      () async {
        when(
          () => repository.updateUserProfile(
            userId: 'user_rahim',
            fullName: 'Rahim Ahmed',
            email: null,
            avatarKey: ProfileAvatarPresets.initials,
          ),
        ).thenAnswer((_) async => Right<Failure, UserEntity>(updatedUser));

        final result = await usecase(
          userId: 'user_rahim',
          fullName: 'Rahim Ahmed',
          email: '   ',
          avatarKey: 'unsupported_key',
        );

        expect(result.isRight(), isTrue);
        verify(
          () => repository.updateUserProfile(
            userId: 'user_rahim',
            fullName: 'Rahim Ahmed',
            email: null,
            avatarKey: ProfileAvatarPresets.initials,
          ),
        ).called(1);
      },
    );

    test(
      'rejects invalid full name and invalid non-empty email without calling repository',
      () async {
        final emptyName = await usecase(
          userId: 'user_rahim',
          fullName: '   ',
          email: null,
          avatarKey: ProfileAvatarPresets.initials,
        );
        expect(
          emptyName.fold((f) => f.code, (_) => null),
          'full_name_required',
        );

        final shortName = await usecase(
          userId: 'user_rahim',
          fullName: 'A',
          email: null,
          avatarKey: ProfileAvatarPresets.initials,
        );
        expect(
          shortName.fold((f) => f.code, (_) => null),
          'full_name_too_short',
        );

        final longName = await usecase(
          userId: 'user_rahim',
          fullName: 'A' * 81,
          email: null,
          avatarKey: ProfileAvatarPresets.initials,
        );
        expect(longName.fold((f) => f.code, (_) => null), 'full_name_too_long');

        final badEmail = await usecase(
          userId: 'user_rahim',
          fullName: 'Rahim Ahmed',
          email: 'not-an-email',
          avatarKey: ProfileAvatarPresets.initials,
        );
        expect(badEmail.fold((f) => f.code, (_) => null), 'email_invalid');

        verifyNever(
          () => repository.updateUserProfile(
            userId: any(named: 'userId'),
            fullName: any(named: 'fullName'),
            email: any(named: 'email'),
            avatarKey: any(named: 'avatarKey'),
          ),
        );
      },
    );

    test(
      'propagates duplicate email conflict and missing user failures',
      () async {
        when(
          () => repository.updateUserProfile(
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

        final conflictResult = await usecase(
          userId: 'user_rahim',
          fullName: 'Rahim Ahmed',
          email: 'karim@jatranova.demo',
          avatarKey: ProfileAvatarPresets.initials,
        );
        expect(
          conflictResult.fold((f) => f.type, (_) => null),
          FailureType.conflict,
        );

        when(
          () => repository.updateUserProfile(
            userId: 'missing',
            fullName: 'Rahim Ahmed',
            email: null,
            avatarKey: ProfileAvatarPresets.initials,
          ),
        ).thenAnswer(
          (_) async => const Left<Failure, UserEntity>(
            Failure(type: FailureType.notFound, code: 'user_not_found'),
          ),
        );

        final missingResult = await usecase(
          userId: 'missing',
          fullName: 'Rahim Ahmed',
          email: null,
          avatarKey: ProfileAvatarPresets.initials,
        );
        expect(
          missingResult.fold((f) => f.type, (_) => null),
          FailureType.notFound,
        );
      },
    );
  });
}
