import 'package:dartz/dartz.dart';
import 'package:injectable/injectable.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/core/utils/session_bloc.dart';
import 'package:jatra_nova/features/handover/domain/entities/ticket_flex_entities.dart';
import 'package:jatra_nova/features/handover/domain/repositories/i_handover_repository.dart';
import 'package:jatra_nova/features/handover/domain/usecases/handover_auth_guard.dart';
import 'package:jatra_nova/features/handover/domain/usecases/i_load_receiver_ticket_flex_requests_usecase.dart';

@LazySingleton(as: ILoadReceiverTicketFlexRequestsUsecase)
class LoadReceiverTicketFlexRequestsUsecaseImpl
    implements ILoadReceiverTicketFlexRequestsUsecase {
  LoadReceiverTicketFlexRequestsUsecaseImpl(
    this._handoverRepository,
    this._sessionBloc,
  );

  final IHandoverRepository _handoverRepository;
  final SessionBloc _sessionBloc;

  @override
  Future<Either<Failure, List<ReceiverTicketFlexRequestEntity>>> call({
    required String languageCode,
  }) async {
    return resolveHandoverAuthenticatedUser(_sessionBloc).fold(
      (Failure failure) async =>
          Left<Failure, List<ReceiverTicketFlexRequestEntity>>(failure),
      (String userId) => _handoverRepository.loadReceiverTicketFlexRequests(
        authenticatedUserId: userId,
        languageCode: normalizeHandoverLanguageCode(languageCode),
      ),
    );
  }
}
