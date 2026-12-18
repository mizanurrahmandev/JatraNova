import 'package:dartz/dartz.dart';
import 'package:injectable/injectable.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/journey_tracking/data/datasources/journey_tracking_local_datasource.dart';
import 'package:jatra_nova/features/journey_tracking/domain/entities/journey_tracking_entities.dart';
import 'package:jatra_nova/features/journey_tracking/domain/entities/tracking_stage.dart';
import 'package:jatra_nova/features/journey_tracking/domain/repositories/i_journey_tracking_repository.dart';
import 'package:jatra_nova/features/journey_tracking/domain/services/journey_tracking_eligibility_policy.dart';
import 'package:jatra_nova/features/journey_tracking/domain/services/journey_tracking_eta_calculator.dart';
import 'package:jatra_nova/features/journey_tracking/domain/services/journey_tracking_state_machine.dart';
import 'package:sqflite/sqflite.dart';

@LazySingleton(as: IJourneyTrackingRepository)
class JourneyTrackingRepositoryImpl implements IJourneyTrackingRepository {
  JourneyTrackingRepositoryImpl(this._localDataSource);

  final IJourneyTrackingLocalDataSource _localDataSource;

  @override
  Future<Either<Failure, JourneyTrackingEligibilityResult>>
  checkAuthenticatedEligibility({
    required String authenticatedUserId,
    required String ticketNumber,
  }) async {
    try {
      final record = await _localDataSource.fetchAuthenticatedRecord(
        authenticatedUserId: authenticatedUserId,
        ticketNumber: ticketNumber,
        languageCode: 'en',
      );
      if (record == null) {
        return const Right<Failure, JourneyTrackingEligibilityResult>(
          JourneyTrackingEligibilityResult.ineligible(
            TrackingIneligibilityReason.ticketNotFound,
          ),
        );
      }
      return Right<Failure, JourneyTrackingEligibilityResult>(
        JourneyTrackingEligibilityPolicy.evaluate(
          snapshot: record.snapshot,
          authenticatedUserId: authenticatedUserId,
        ),
      );
    } on JourneyTrackingLocalException catch (e) {
      return Left<Failure, JourneyTrackingEligibilityResult>(e.failure);
    } on DatabaseException {
      return const Left<Failure, JourneyTrackingEligibilityResult>(
        Failure(type: FailureType.database, code: 'database_error'),
      );
    } catch (_) {
      return const Left<Failure, JourneyTrackingEligibilityResult>(
        Failure(type: FailureType.unknown, code: 'tracking_eligibility_failed'),
      );
    }
  }

  @override
  Future<Either<Failure, JourneyTrackingEligibilityResult>>
  checkGuestEligibility({
    required String ticketNumber,
    required String normalizedGuestMobile,
  }) async {
    try {
      final record = await _localDataSource.fetchGuestRecord(
        ticketNumber: ticketNumber,
        normalizedGuestMobile: normalizedGuestMobile,
        languageCode: 'en',
      );
      if (record == null) {
        return const Right<Failure, JourneyTrackingEligibilityResult>(
          JourneyTrackingEligibilityResult.ineligible(
            TrackingIneligibilityReason.ticketNotFound,
            isGuestReadOnly: true,
          ),
        );
      }
      return Right<Failure, JourneyTrackingEligibilityResult>(
        JourneyTrackingEligibilityPolicy.evaluate(
          snapshot: record.snapshot,
          guestNormalizedMobile: normalizedGuestMobile,
        ),
      );
    } on JourneyTrackingLocalException catch (e) {
      return Left<Failure, JourneyTrackingEligibilityResult>(e.failure);
    } on DatabaseException {
      return const Left<Failure, JourneyTrackingEligibilityResult>(
        Failure(type: FailureType.database, code: 'database_error'),
      );
    } catch (_) {
      return const Left<Failure, JourneyTrackingEligibilityResult>(
        Failure(type: FailureType.unknown, code: 'tracking_eligibility_failed'),
      );
    }
  }

  @override
  Future<Either<Failure, JourneyTrackingLoadResult>> loadAuthenticatedTracking({
    required String authenticatedUserId,
    required String ticketNumber,
    required String languageCode,
    required int nowUtcMs,
  }) async {
    try {
      final record = await _localDataSource.fetchAuthenticatedRecord(
        authenticatedUserId: authenticatedUserId,
        ticketNumber: ticketNumber,
        languageCode: languageCode,
      );
      if (record == null) {
        return const Right<Failure, JourneyTrackingLoadResult>(
          JourneyTrackingLoadResult.notFound(),
        );
      }
      final eligibility = JourneyTrackingEligibilityPolicy.evaluate(
        snapshot: record.snapshot,
        authenticatedUserId: authenticatedUserId,
      );
      if (!eligibility.isEligible) {
        if (eligibility.ineligibilityReason ==
            TrackingIneligibilityReason.ticketRevokedExchanged) {
          return const Right<Failure, JourneyTrackingLoadResult>(
            JourneyTrackingLoadResult.revokedExchanged(),
          );
        }
        return Right<Failure, JourneyTrackingLoadResult>(
          JourneyTrackingLoadResult.ineligible(
            eligibility.ineligibilityReason ??
                TrackingIneligibilityReason.invalidJourneyLegs,
          ),
        );
      }
      return Right<Failure, JourneyTrackingLoadResult>(
        JourneyTrackingLoadResult.found(
          JourneyTrackingEtaCalculator.buildTrackingEntity(
            snapshot: record.snapshot,
            isReadOnly: false,
            nowUtcMs: nowUtcMs,
          ),
        ),
      );
    } on JourneyTrackingLocalException catch (e) {
      return Left<Failure, JourneyTrackingLoadResult>(e.failure);
    } on DatabaseException {
      return const Left<Failure, JourneyTrackingLoadResult>(
        Failure(type: FailureType.database, code: 'database_error'),
      );
    } catch (_) {
      return const Left<Failure, JourneyTrackingLoadResult>(
        Failure(type: FailureType.unknown, code: 'load_tracking_failed'),
      );
    }
  }

  @override
  Future<Either<Failure, JourneyTrackingLoadResult>> loadGuestTracking({
    required String ticketNumber,
    required String normalizedGuestMobile,
    required String languageCode,
    required int nowUtcMs,
  }) async {
    try {
      final record = await _localDataSource.fetchGuestRecord(
        ticketNumber: ticketNumber,
        normalizedGuestMobile: normalizedGuestMobile,
        languageCode: languageCode,
      );
      if (record == null) {
        return const Right<Failure, JourneyTrackingLoadResult>(
          JourneyTrackingLoadResult.notFound(),
        );
      }
      final eligibility = JourneyTrackingEligibilityPolicy.evaluate(
        snapshot: record.snapshot,
        guestNormalizedMobile: normalizedGuestMobile,
      );
      if (!eligibility.isEligible) {
        if (eligibility.ineligibilityReason ==
            TrackingIneligibilityReason.ticketRevokedExchanged) {
          return const Right<Failure, JourneyTrackingLoadResult>(
            JourneyTrackingLoadResult.revokedExchanged(),
          );
        }
        return Right<Failure, JourneyTrackingLoadResult>(
          JourneyTrackingLoadResult.ineligible(
            eligibility.ineligibilityReason ??
                TrackingIneligibilityReason.invalidJourneyLegs,
          ),
        );
      }
      return Right<Failure, JourneyTrackingLoadResult>(
        JourneyTrackingLoadResult.found(
          JourneyTrackingEtaCalculator.buildTrackingEntity(
            snapshot: record.snapshot,
            isReadOnly: true,
            nowUtcMs: nowUtcMs,
          ),
        ),
      );
    } on JourneyTrackingLocalException catch (e) {
      return Left<Failure, JourneyTrackingLoadResult>(e.failure);
    } on DatabaseException {
      return const Left<Failure, JourneyTrackingLoadResult>(
        Failure(type: FailureType.database, code: 'database_error'),
      );
    } catch (_) {
      return const Left<Failure, JourneyTrackingLoadResult>(
        Failure(type: FailureType.unknown, code: 'load_tracking_failed'),
      );
    }
  }

  @override
  Future<Either<Failure, JourneyTrackingEntity>> advanceDemoTrackingStage({
    required String authenticatedUserId,
    required String ticketNumber,
    required String languageCode,
    required int nowUtcMs,
    DemoTrackingStage? expectedStage,
  }) => _runMutation(
    authenticatedUserId: authenticatedUserId,
    ticketNumber: ticketNumber,
    languageCode: languageCode,
    nowUtcMs: nowUtcMs,
    mutate: (JourneyTrackingEntity current) =>
        JourneyTrackingStateMachine.advance(
          current: current,
          expectedStage: expectedStage,
        ),
  );

  @override
  Future<Either<Failure, JourneyTrackingEntity>> simulateTrackingDelay({
    required String authenticatedUserId,
    required String ticketNumber,
    required String languageCode,
    required int nowUtcMs,
    DemoTrackingStage? expectedStage,
    int? expectedTotalDelayMinutes,
  }) => _runMutation(
    authenticatedUserId: authenticatedUserId,
    ticketNumber: ticketNumber,
    languageCode: languageCode,
    nowUtcMs: nowUtcMs,
    mutate: (JourneyTrackingEntity current) =>
        JourneyTrackingStateMachine.simulateDelay(
          current: current,
          expectedStage: expectedStage,
          expectedTotalDelayMinutes: expectedTotalDelayMinutes,
        ),
  );

  @override
  Future<Either<Failure, JourneyTrackingEntity>> resetDemoTracking({
    required String authenticatedUserId,
    required String ticketNumber,
    required String languageCode,
    required int nowUtcMs,
  }) => _runMutation(
    authenticatedUserId: authenticatedUserId,
    ticketNumber: ticketNumber,
    languageCode: languageCode,
    nowUtcMs: nowUtcMs,
    mutate: (JourneyTrackingEntity current) =>
        JourneyTrackingStateMachine.reset(current: current),
  );

  Future<Either<Failure, JourneyTrackingEntity>> _runMutation({
    required String authenticatedUserId,
    required String ticketNumber,
    required String languageCode,
    required int nowUtcMs,
    required Either<Failure, JourneyTrackingTransitionOutcome> Function(
      JourneyTrackingEntity current,
    )
    mutate,
  }) async {
    try {
      Failure? transitionFailure;
      final entity = await _localDataSource.mutateBookingTrackingInTransaction(
        authenticatedUserId: authenticatedUserId,
        ticketNumber: ticketNumber,
        languageCode: languageCode,
        nowUtcMs: nowUtcMs,
        transitionBuilder: (JourneyTrackingEntity current) {
          return mutate(current).fold((Failure failure) {
            transitionFailure = failure;
            return null;
          }, (JourneyTrackingTransitionOutcome outcome) => outcome);
        },
      );
      if (transitionFailure != null) {
        return Left<Failure, JourneyTrackingEntity>(transitionFailure!);
      }
      return Right<Failure, JourneyTrackingEntity>(entity);
    } on JourneyTrackingLocalException catch (e) {
      return Left<Failure, JourneyTrackingEntity>(e.failure);
    } on DatabaseException {
      return const Left<Failure, JourneyTrackingEntity>(
        Failure(type: FailureType.database, code: 'database_error'),
      );
    } catch (_) {
      return const Left<Failure, JourneyTrackingEntity>(
        Failure(type: FailureType.unknown, code: 'tracking_mutation_failed'),
      );
    }
  }
}
