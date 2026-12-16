import 'package:dartz/dartz.dart';
import 'package:injectable/injectable.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/core/utils/session_bloc.dart';
import 'package:jatra_nova/features/authentication/domain/validators/auth_input_normalizer.dart';
import 'package:jatra_nova/features/tickets/domain/entities/ticket_details_entities.dart';
import 'package:jatra_nova/features/tickets/domain/repositories/i_tickets_repository.dart';
import 'package:jatra_nova/features/tickets/domain/usecases/i_load_ticket_details_usecase.dart';

/// Loads Ticket Details strictly from authoritative SQLite storage.
///
/// Authenticated identity is resolved exclusively from [SessionBloc.state]
/// (never from a UI-supplied owner ID), while guest access requires canonical
/// Bangladesh mobile verification.
@LazySingleton(as: ILoadTicketDetailsUsecase)
class LoadTicketDetailsUsecaseImpl implements ILoadTicketDetailsUsecase {
  LoadTicketDetailsUsecaseImpl(this._ticketsRepository, this._sessionBloc);

  final ITicketsRepository _ticketsRepository;
  final SessionBloc _sessionBloc;

  @override
  Future<Either<Failure, TicketDetailsLoadResult>> call({
    required String ticketNumber,
    String? guestMobile,
    required String languageCode,
  }) async {
    final trimmedTicketNumber = ticketNumber.trim();
    if (trimmedTicketNumber.isEmpty) {
      return const Left<Failure, TicketDetailsLoadResult>(
        Failure(type: FailureType.validation, code: 'ticket_number_required'),
      );
    }

    final session = _sessionBloc.state;
    final trimmedUserId = session.userId?.trim();
    if (session.isAuthenticated &&
        trimmedUserId != null &&
        trimmedUserId.isNotEmpty) {
      return _ticketsRepository.loadAuthenticatedTicketDetails(
        authenticatedUserId: trimmedUserId,
        ticketNumber: trimmedTicketNumber,
        languageCode: languageCode,
      );
    }

    if (guestMobile == null) {
      return const Left<Failure, TicketDetailsLoadResult>(
        Failure(type: FailureType.unauthorized, code: 'auth_required'),
      );
    }

    final trimmedMobile = guestMobile.trim();
    if (trimmedMobile.isEmpty) {
      return const Left<Failure, TicketDetailsLoadResult>(
        Failure(type: FailureType.validation, code: 'mobile_required'),
      );
    }

    final normalizedMobile = AuthInputNormalizer.normalizeBangladeshMobile(
      trimmedMobile,
    );
    if (normalizedMobile == null) {
      return const Left<Failure, TicketDetailsLoadResult>(
        Failure(type: FailureType.validation, code: 'mobile_invalid'),
      );
    }

    return _ticketsRepository.loadGuestTicketDetails(
      ticketNumber: trimmedTicketNumber,
      mobileNumber: normalizedMobile,
      languageCode: languageCode,
    );
  }
}
