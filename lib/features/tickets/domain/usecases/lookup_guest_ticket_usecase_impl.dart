import 'package:dartz/dartz.dart';
import 'package:injectable/injectable.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/authentication/domain/validators/auth_input_normalizer.dart';
import 'package:jatra_nova/features/tickets/domain/entities/guest_ticket_entities.dart';
import 'package:jatra_nova/features/tickets/domain/repositories/i_tickets_repository.dart';
import 'package:jatra_nova/features/tickets/domain/usecases/i_lookup_guest_ticket_usecase.dart';

@Injectable(as: ILookupGuestTicketUsecase)
class LookupGuestTicketUsecaseImpl implements ILookupGuestTicketUsecase {
  LookupGuestTicketUsecaseImpl(this._repository);

  final ITicketsRepository _repository;

  @override
  Future<Either<Failure, GuestTicketLookupResult>> call({
    required String ticketNumber,
    required String mobileNumber,
    required String languageCode,
  }) async {
    final trimmedTicketNumber = ticketNumber.trim();
    if (trimmedTicketNumber.isEmpty) {
      return const Left<Failure, GuestTicketLookupResult>(
        Failure(type: FailureType.validation, code: 'ticket_number_required'),
      );
    }

    final trimmedMobile = mobileNumber.trim();
    if (trimmedMobile.isEmpty) {
      return const Left<Failure, GuestTicketLookupResult>(
        Failure(type: FailureType.validation, code: 'mobile_required'),
      );
    }

    final normalizedMobile = AuthInputNormalizer.normalizeBangladeshMobile(
      trimmedMobile,
    );
    if (normalizedMobile == null) {
      return const Left<Failure, GuestTicketLookupResult>(
        Failure(type: FailureType.validation, code: 'mobile_invalid'),
      );
    }

    return _repository.lookupGuestTicket(
      ticketNumber: trimmedTicketNumber,
      mobileNumber: normalizedMobile,
      languageCode: languageCode,
    );
  }
}
