import 'package:dartz/dartz.dart';
import 'package:injectable/injectable.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/authentication/domain/validators/auth_input_normalizer.dart';
import 'package:jatra_nova/features/tickets/data/datasources/tickets_local_datasource.dart';
import 'package:jatra_nova/features/tickets/domain/entities/guest_ticket_entities.dart';
import 'package:jatra_nova/features/tickets/domain/repositories/i_tickets_repository.dart';
import 'package:sqflite/sqflite.dart';

@LazySingleton(as: ITicketsRepository)
class TicketsRepositoryImpl implements ITicketsRepository {
  TicketsRepositoryImpl(this._localDataSource);

  final ITicketsLocalDataSource _localDataSource;

  @override
  Future<Either<Failure, GuestTicketLookupResult>> lookupGuestTicket({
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

    final normalizedMobile = AuthInputNormalizer.normalizeBangladeshMobile(
      mobileNumber,
    );
    if (normalizedMobile == null) {
      return const Left<Failure, GuestTicketLookupResult>(
        Failure(type: FailureType.validation, code: 'mobile_invalid'),
      );
    }

    try {
      final record = await _localDataSource.lookupTicketByNumberAndMobile(
        ticketNumber: trimmedTicketNumber,
        normalizedMobile: normalizedMobile,
        languageCode: languageCode,
      );

      if (record == null) {
        return const Right<Failure, GuestTicketLookupResult>(
          GuestTicketLookupResult.notFound(),
        );
      }

      if (record.isRevokedExchanged) {
        return const Right<Failure, GuestTicketLookupResult>(
          GuestTicketLookupResult.revokedExchanged(),
        );
      }

      return Right<Failure, GuestTicketLookupResult>(
        GuestTicketLookupResult.found(record.ticket!.toEntity()),
      );
    } on DatabaseException {
      return const Left<Failure, GuestTicketLookupResult>(
        Failure(type: FailureType.database, code: 'database_error'),
      );
    } catch (_) {
      return const Left<Failure, GuestTicketLookupResult>(
        Failure(type: FailureType.unknown, code: 'ticket_lookup_failed'),
      );
    }
  }
}
