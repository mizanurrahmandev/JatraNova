import 'package:dartz/dartz.dart';
import 'package:injectable/injectable.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/core/utils/session_bloc.dart';
import 'package:jatra_nova/features/authentication/domain/validators/auth_input_normalizer.dart';
import 'package:jatra_nova/features/booking/domain/services/i_booking_clock.dart';
import 'package:jatra_nova/features/handover/domain/entities/ticket_flex_entities.dart';
import 'package:jatra_nova/features/handover/domain/repositories/i_handover_repository.dart';
import 'package:jatra_nova/features/handover/domain/usecases/handover_auth_guard.dart';
import 'package:jatra_nova/features/handover/domain/usecases/i_create_ticket_flex_request_usecase.dart';
import 'package:jatra_nova/features/tickets/domain/usecases/authenticated_ticket_usecase_guard.dart';

@LazySingleton(as: ICreateTicketFlexRequestUsecase)
class CreateTicketFlexRequestUsecaseImpl
    implements ICreateTicketFlexRequestUsecase {
  CreateTicketFlexRequestUsecaseImpl(
    this._handoverRepository,
    this._sessionBloc,
    this._clock,
  );

  static const int maxOptionalMessageLength = 250;

  final IHandoverRepository _handoverRepository;
  final SessionBloc _sessionBloc;
  final IBookingClock _clock;

  @override
  Future<Either<Failure, SenderTicketFlexRequestEntity>> call({
    required String ticketNumber,
    required String receiverFullName,
    required String receiverMobile,
    String? optionalMessage,
    required String languageCode,
  }) async {
    final guard = resolveAuthenticatedTicketCommand(
      sessionBloc: _sessionBloc,
      ticketNumber: ticketNumber,
    );
    return guard.fold(
      (Failure failure) async =>
          Left<Failure, SenderTicketFlexRequestEntity>(failure),
      (AuthenticatedTicketCommandContext ctx) {
        final trimmedName = receiverFullName.trim();
        if (trimmedName.isEmpty) {
          return Future<Either<Failure, SenderTicketFlexRequestEntity>>.value(
            const Left<Failure, SenderTicketFlexRequestEntity>(
              Failure(
                type: FailureType.validation,
                code: 'receiver_name_required',
              ),
            ),
          );
        }

        final trimmedMobile = receiverMobile.trim();
        if (trimmedMobile.isEmpty) {
          return Future<Either<Failure, SenderTicketFlexRequestEntity>>.value(
            const Left<Failure, SenderTicketFlexRequestEntity>(
              Failure(
                type: FailureType.validation,
                code: 'receiver_mobile_required',
              ),
            ),
          );
        }

        final normalizedMobile = AuthInputNormalizer.normalizeBangladeshMobile(
          trimmedMobile,
        );
        if (normalizedMobile == null) {
          return Future<Either<Failure, SenderTicketFlexRequestEntity>>.value(
            const Left<Failure, SenderTicketFlexRequestEntity>(
              Failure(
                type: FailureType.validation,
                code: 'receiver_mobile_invalid',
              ),
            ),
          );
        }

        final trimmedMessage = optionalMessage?.trim();
        final normalizedMessage =
            (trimmedMessage == null || trimmedMessage.isEmpty)
            ? null
            : trimmedMessage;
        if (normalizedMessage != null &&
            normalizedMessage.length > maxOptionalMessageLength) {
          return Future<Either<Failure, SenderTicketFlexRequestEntity>>.value(
            const Left<Failure, SenderTicketFlexRequestEntity>(
              Failure(
                type: FailureType.validation,
                code: 'flex_message_too_long',
              ),
            ),
          );
        }

        return _handoverRepository.createTicketFlexRequest(
          authenticatedUserId: ctx.authenticatedUserId,
          ticketNumber: ctx.ticketNumber,
          receiverFullName: trimmedName,
          normalizedReceiverMobile: normalizedMobile,
          optionalMessage: normalizedMessage,
          languageCode: normalizeHandoverLanguageCode(languageCode),
          nowUtcMs: _clock.nowUtcMs(),
        );
      },
    );
  }
}
