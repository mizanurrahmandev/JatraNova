import 'package:dartz/dartz.dart';
import 'package:injectable/injectable.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/core/utils/session_bloc.dart';
import 'package:jatra_nova/features/saved_passengers/domain/entities/saved_passenger_entity.dart';
import 'package:jatra_nova/features/saved_passengers/domain/repositories/i_saved_passenger_repository.dart';
import 'package:jatra_nova/features/saved_passengers/domain/usecases/i_get_saved_passenger_by_id_usecase.dart';
import 'package:jatra_nova/features/saved_passengers/domain/validators/saved_passenger_validator.dart';

@Injectable(as: IGetSavedPassengerByIdUsecase)
class GetSavedPassengerByIdUsecaseImpl
    implements IGetSavedPassengerByIdUsecase {
  GetSavedPassengerByIdUsecaseImpl(this._repository, this._sessionBloc);

  final ISavedPassengerRepository _repository;
  final SessionBloc _sessionBloc;

  @override
  Future<Either<Failure, SavedPassengerEntity>> call(String passengerId) async {
    final authResult = SavedPassengerValidator.requireAuthenticatedUserId(
      _sessionBloc,
    );
    return authResult.fold(
      (Failure failure) => Future<Either<Failure, SavedPassengerEntity>>.value(
        Left<Failure, SavedPassengerEntity>(failure),
      ),
      (String userId) {
        final trimmedId = passengerId.trim();
        if (trimmedId.isEmpty) {
          return Future<Either<Failure, SavedPassengerEntity>>.value(
            const Left<Failure, SavedPassengerEntity>(
              Failure(
                type: FailureType.validation,
                code: 'saved_passenger_id_required',
              ),
            ),
          );
        }
        return _repository.getSavedPassengerById(id: trimmedId, userId: userId);
      },
    );
  }
}
