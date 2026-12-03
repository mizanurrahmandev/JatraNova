import 'package:dartz/dartz.dart';
import 'package:injectable/injectable.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/authentication/domain/entities/user_entity.dart';
import 'package:jatra_nova/features/authentication/domain/repositories/i_auth_repository.dart';
import 'package:jatra_nova/features/authentication/domain/validators/auth_input_normalizer.dart';
import 'package:jatra_nova/features/settings/domain/entities/profile_avatar_presets.dart';
import 'package:jatra_nova/features/settings/domain/usecases/i_update_profile_usecase.dart';

@Injectable(as: IUpdateProfileUsecase)
class UpdateProfileUsecaseImpl implements IUpdateProfileUsecase {
  UpdateProfileUsecaseImpl(this._authRepository);

  static const int minFullNameLength = 2;
  static const int maxFullNameLength = 80;

  final IAuthRepository _authRepository;

  @override
  Future<Either<Failure, UserEntity>> call({
    required String userId,
    required String fullName,
    String? email,
    required String avatarKey,
  }) async {
    final trimmedUserId = userId.trim();
    if (trimmedUserId.isEmpty) {
      return const Left<Failure, UserEntity>(
        Failure(type: FailureType.validation, code: 'user_id_required'),
      );
    }

    final trimmedName = fullName.trim();
    if (trimmedName.isEmpty) {
      return const Left<Failure, UserEntity>(
        Failure(type: FailureType.validation, code: 'full_name_required'),
      );
    }
    if (trimmedName.length < minFullNameLength) {
      return const Left<Failure, UserEntity>(
        Failure(type: FailureType.validation, code: 'full_name_too_short'),
      );
    }
    if (trimmedName.length > maxFullNameLength) {
      return const Left<Failure, UserEntity>(
        Failure(type: FailureType.validation, code: 'full_name_too_long'),
      );
    }

    final normalizedEmailRaw = email == null
        ? ''
        : AuthInputNormalizer.normalizeEmail(email);
    final String? normalizedEmail = normalizedEmailRaw.isEmpty
        ? null
        : normalizedEmailRaw;
    if (normalizedEmail != null &&
        !AuthInputNormalizer.isValidEmail(normalizedEmail)) {
      return const Left<Failure, UserEntity>(
        Failure(type: FailureType.validation, code: 'email_invalid'),
      );
    }

    final normalizedAvatar = ProfileAvatarPresets.normalize(avatarKey);

    return _authRepository.updateUserProfile(
      userId: trimmedUserId,
      fullName: trimmedName,
      email: normalizedEmail,
      avatarKey: normalizedAvatar,
    );
  }
}
