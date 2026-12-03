import 'package:dartz/dartz.dart';
import 'package:injectable/injectable.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/core/utils/session_bloc.dart';
import 'package:jatra_nova/features/saved_passengers/domain/entities/saved_passenger_entity.dart';
import 'package:jatra_nova/features/saved_passengers/domain/repositories/i_saved_passenger_repository.dart';
import 'package:jatra_nova/features/saved_passengers/domain/usecases/i_get_saved_passengers_usecase.dart';
import 'package:jatra_nova/features/saved_passengers/domain/validators/saved_passenger_validator.dart';

@Injectable(as: IGetSavedPassengersUsecase)
class GetSavedPassengersUsecaseImpl implements IGetSavedPassengersUsecase {
  GetSavedPassengersUsecaseImpl(this._repository, this._sessionBloc);

  final ISavedPassengerRepository _repository;
  final SessionBloc _sessionBloc;

  @override
  Future<Either<Failure, List<SavedPassengerEntity>>> call() async {
    final authResult = SavedPassengerValidator.requireAuthenticatedUserId(
      _sessionBloc,
    );
    return authResult.fold(
      (Failure failure) =>
          Future<Either<Failure, List<SavedPassengerEntity>>>.value(
            Left<Failure, List<SavedPassengerEntity>>(failure),
          ),
      (String userId) => _repository.getSavedPassengers(userId: userId),
    );
  }
}
