import 'package:dartz/dartz.dart';
import 'package:injectable/injectable.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/authentication/domain/entities/user_entity.dart';
import 'package:jatra_nova/features/authentication/domain/repositories/i_auth_repository.dart';
import 'package:jatra_nova/features/authentication/domain/usecases/i_get_user_by_id_usecase.dart';

@Injectable(as: IGetUserByIdUsecase)
class GetUserByIdUsecaseImpl implements IGetUserByIdUsecase {
  GetUserByIdUsecaseImpl(this._repository);

  final IAuthRepository _repository;

  @override
  Future<Either<Failure, UserEntity>> call(String userId) async {
    final trimmed = userId.trim();
    if (trimmed.isEmpty) {
      return const Left<Failure, UserEntity>(
        Failure(type: FailureType.validation, code: 'user_id_required'),
      );
    }
    return _repository.getUserById(trimmed);
  }
}
