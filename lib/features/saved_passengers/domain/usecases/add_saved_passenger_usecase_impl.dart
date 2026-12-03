import 'package:dartz/dartz.dart';
import 'package:injectable/injectable.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/core/utils/session_bloc.dart';
import 'package:jatra_nova/features/authentication/domain/repositories/i_auth_repository.dart';
import 'package:jatra_nova/features/saved_passengers/domain/entities/saved_passenger_entity.dart';
import 'package:jatra_nova/features/saved_passengers/domain/repositories/i_saved_passenger_repository.dart';
import 'package:jatra_nova/features/saved_passengers/domain/usecases/i_add_saved_passenger_usecase.dart';
import 'package:jatra_nova/features/saved_passengers/domain/validators/saved_passenger_validator.dart';

@Injectable(as: IAddSavedPassengerUsecase)
class AddSavedPassengerUsecaseImpl implements IAddSavedPassengerUsecase {
  AddSavedPassengerUsecaseImpl(
    this._repository,
    this._authRepository,
    this._sessionBloc,
  );

  final ISavedPassengerRepository _repository;
  final IAuthRepository _authRepository;
  final SessionBloc _sessionBloc;

  @override
  Future<Either<Failure, SavedPassengerEntity>> call({
    required String fullName,
    String? displayName,
    required String mobile,
    String? email,
    String? relationshipLabel,
  }) async {
    final prepared = await SavedPassengerValidator.prepareAuthenticatedWrite(
      sessionBloc: _sessionBloc,
      authRepository: _authRepository,
      fullName: fullName,
      displayName: displayName,
      mobile: mobile,
      email: email,
      relationshipLabel: relationshipLabel,
    );

    return prepared.fold(
      (Failure failure) => Future<Either<Failure, SavedPassengerEntity>>.value(
        Left<Failure, SavedPassengerEntity>(failure),
      ),
      (payload) => _repository.addSavedPassenger(
        userId: payload.userId,
        fullName: payload.input.fullName,
        displayName: payload.input.displayName,
        mobile: payload.input.mobile,
        email: payload.input.email,
        relationshipLabel: payload.input.relationshipLabel,
      ),
    );
  }
}
