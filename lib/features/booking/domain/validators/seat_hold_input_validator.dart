import 'package:dartz/dartz.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/search/domain/entities/passenger_breakdown.dart';

/// Shared pure domain validation for seat hold requests (`PD-B04`, `BK-01`).
abstract final class SeatHoldInputValidator {
  static Either<Failure, List<String>> normalizeAndValidateSeatIds(
    List<String> rawSeatIds,
  ) {
    if (rawSeatIds.isEmpty) {
      return const Left<Failure, List<String>>(
        Failure(type: FailureType.validation, code: 'invalid_seat'),
      );
    }

    final normalized = <String>[];
    final seen = <String>{};
    for (final rawId in rawSeatIds) {
      final trimmed = rawId.trim();
      if (trimmed.isEmpty || !seen.add(trimmed)) {
        return const Left<Failure, List<String>>(
          Failure(type: FailureType.validation, code: 'invalid_seat'),
        );
      }
      normalized.add(trimmed);
    }

    if (normalized.length > PassengerSeatPolicy.maxSeatOccupyingPassengers) {
      return const Left<Failure, List<String>>(
        Failure(type: FailureType.validation, code: 'max_seats_exceeded'),
      );
    }

    return Right<Failure, List<String>>(List<String>.unmodifiable(normalized));
  }
}
