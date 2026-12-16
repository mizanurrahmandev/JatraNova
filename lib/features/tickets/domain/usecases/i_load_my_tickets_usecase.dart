import 'package:dartz/dartz.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/tickets/domain/entities/my_ticket_entities.dart';

/// Use case contract for loading the currently authenticated passenger's
/// My Tickets listing from SQLite.
///
/// The owner identity is resolved strictly from the active session context,
/// never from a caller-supplied user ID.
abstract class ILoadMyTicketsUsecase {
  Future<Either<Failure, MyTicketsLoadResult>> call({
    required MyTicketsFilter filter,
    required String languageCode,
  });
}
