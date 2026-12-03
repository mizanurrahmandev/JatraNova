import 'package:dartz/dartz.dart';
import 'package:injectable/injectable.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/core/utils/session_bloc.dart';
import 'package:jatra_nova/features/saved_passengers/domain/repositories/i_saved_passenger_repository.dart';
import 'package:jatra_nova/features/saved_passengers/domain/usecases/i_delete_saved_passenger_usecase.dart';
import 'package:jatra_nova/features/saved_passengers/domain/validators/saved_passenger_validator.dart';

@Injectable(as: IDeleteSavedPassengerUsecase)
class DeleteSavedPassengerUsecaseImpl implements IDeleteSavedPassengerUsecase {
  DeleteSavedPassengerUsecaseImpl(this._repository, this._sessionBloc);

  final ISavedPassengerRepository _repository;
  final SessionBloc _sessionBloc;

  @override
  Future<Either<Failure, Unit>> call(String passengerId) async {
    final authResult = SavedPassengerValidator.requireAuthenticatedUserId(
      _sessionBloc,
    );
    return authResult.fold(
      (Failure failure) =>
          Future<Either<Failure, Unit>>.value(Left<Failure, Unit>(failure)),
      (String userId) {
        final trimmedId = passengerId.trim();
        if (trimmedId.isEmpty) {
          return Future<Either<Failure, Unit>>.value(
            const Left<Failure, Unit>(
              Failure(
                type: FailureType.validation,
                code: 'saved_passenger_id_required',
              ),
            ),
          );
        }
        return _repository.deleteSavedPassenger(id: trimmedId, userId: userId);
      },
    );
  }
}
