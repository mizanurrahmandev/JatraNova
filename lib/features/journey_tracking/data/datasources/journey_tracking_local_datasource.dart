import 'package:injectable/injectable.dart';
import 'package:jatra_nova/core/database/db_tables.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/journey_tracking/data/models/journey_tracking_model.dart';
import 'package:jatra_nova/features/journey_tracking/domain/entities/journey_tracking_entities.dart';
import 'package:jatra_nova/features/journey_tracking/domain/services/journey_tracking_eligibility_policy.dart';
import 'package:jatra_nova/features/journey_tracking/domain/services/journey_tracking_eta_calculator.dart';
import 'package:jatra_nova/features/tickets/domain/entities/guest_ticket_entities.dart';
import 'package:sqflite/sqflite.dart';

class JourneyTrackingLocalException implements Exception {
  const JourneyTrackingLocalException(this.failure);

  final Failure failure;
}

abstract class IJourneyTrackingLocalDataSource {
  Future<JourneyTrackingRecordModel?> fetchAuthenticatedRecord({
    required String authenticatedUserId,
    required String ticketNumber,
    required String languageCode,
  });

  Future<JourneyTrackingRecordModel?> fetchGuestRecord({
    required String ticketNumber,
    required String normalizedGuestMobile,
    required String languageCode,
  });

  Future<JourneyTrackingEntity> mutateBookingTrackingInTransaction({
    required String authenticatedUserId,
    required String ticketNumber,
    required String languageCode,
    required int nowUtcMs,
    required JourneyTrackingTransitionOutcome? Function(
      JourneyTrackingEntity current,
    )
    transitionBuilder,
  });
}

@LazySingleton(as: IJourneyTrackingLocalDataSource)
class JourneyTrackingLocalDataSourceImpl
    implements IJourneyTrackingLocalDataSource {
  JourneyTrackingLocalDataSourceImpl(this._database);

  final Database _database;

  @override
  Future<JourneyTrackingRecordModel?> fetchAuthenticatedRecord({
    required String authenticatedUserId,
    required String ticketNumber,
    required String languageCode,
  }) => _queryRecord(
    executor: _database,
    ticketNumber: ticketNumber,
    authenticatedUserId: authenticatedUserId,
    languageCode: languageCode,
  );

  @override
  Future<JourneyTrackingRecordModel?> fetchGuestRecord({
    required String ticketNumber,
    required String normalizedGuestMobile,
    required String languageCode,
  }) => _queryRecord(
    executor: _database,
    ticketNumber: ticketNumber,
    normalizedGuestMobile: normalizedGuestMobile,
    languageCode: languageCode,
  );

  @override
  Future<JourneyTrackingEntity> mutateBookingTrackingInTransaction({
    required String authenticatedUserId,
    required String ticketNumber,
    required String languageCode,
    required int nowUtcMs,
    required JourneyTrackingTransitionOutcome? Function(
      JourneyTrackingEntity current,
    )
    transitionBuilder,
  }) {
    return _database.transaction<JourneyTrackingEntity>((Transaction txn) async {
      final record = await _queryRecord(
        executor: txn,
        ticketNumber: ticketNumber,
        authenticatedUserId: authenticatedUserId,
        languageCode: languageCode,
      );

      if (record == null) {
        throw const JourneyTrackingLocalException(
          Failure(type: FailureType.notFound, code: 'ticket_not_found'),
        );
      }

      final eligibility = JourneyTrackingEligibilityPolicy.evaluate(
        snapshot: record.snapshot,
        authenticatedUserId: authenticatedUserId,
        requireMutationAccess: true,
      );
      if (!eligibility.isEligible) {
        throw JourneyTrackingLocalException(
          Failure(
            type: FailureType.notEligible,
            code: eligibility.ineligibilityReason?.name ?? 'tracking_ineligible',
          ),
        );
      }

      final currentEntity = JourneyTrackingEtaCalculator.buildTrackingEntity(
        snapshot: record.snapshot,
        isReadOnly: false,
        nowUtcMs: nowUtcMs,
      );

      final outcome = transitionBuilder(currentEntity);
      if (outcome == null) {
        throw const JourneyTrackingLocalException(
          Failure(
            type: FailureType.notEligible,
            code: 'invalid_tracking_transition',
          ),
        );
      }

      if (outcome.wasChanged) {
        await _persistBookingLegUpdates(
          txn: txn,
          bookingId: record.bookingId,
          bookingType: record.snapshot.bookingType,
          outcome: outcome,
        );
      }

      final refreshed = await _queryRecord(
        executor: txn,
        ticketNumber: ticketNumber,
        authenticatedUserId: authenticatedUserId,
        languageCode: languageCode,
      );
      if (refreshed == null) {
        throw const JourneyTrackingLocalException(
          Failure(type: FailureType.notFound, code: 'ticket_not_found'),
        );
      }

      return JourneyTrackingEtaCalculator.buildTrackingEntity(
        snapshot: refreshed.snapshot,
        isReadOnly: false,
        nowUtcMs: nowUtcMs,
      );
    });
  }

  Future<void> _persistBookingLegUpdates({
    required Transaction txn,
    required String bookingId,
    required BookingType bookingType,
    required JourneyTrackingTransitionOutcome outcome,
  }) async {
    final leg1Updated = await txn.update(
      DbTables.bookingLegs,
      <String, Object?>{
        BookingLegsCols.demoTrackingStage: outcome.leg1EncodedStage,
        BookingLegsCols.demoDelayMinutes: outcome.leg1DelayMinutes,
      },
      where:
          '${BookingLegsCols.bookingId} = ? AND ${BookingLegsCols.legOrder} = ?',
      whereArgs: <Object?>[bookingId, 1],
    );
    if (leg1Updated != 1) {
      throw const JourneyTrackingLocalException(
        Failure(type: FailureType.database, code: 'booking_leg_update_failed'),
      );
    }

    if (bookingType == BookingType.connecting &&
        outcome.leg2EncodedStage != null &&
        outcome.leg2DelayMinutes != null) {
      final leg2Updated = await txn.update(
        DbTables.bookingLegs,
        <String, Object?>{
          BookingLegsCols.demoTrackingStage: outcome.leg2EncodedStage,
          BookingLegsCols.demoDelayMinutes: outcome.leg2DelayMinutes,
        },
        where:
            '${BookingLegsCols.bookingId} = ? AND ${BookingLegsCols.legOrder} = ?',
        whereArgs: <Object?>[bookingId, 2],
      );
      if (leg2Updated != 1) {
        throw const JourneyTrackingLocalException(
          Failure(
            type: FailureType.database,
            code: 'booking_leg_update_failed',
          ),
        );
      }
    }
  }

  Future<JourneyTrackingRecordModel?> _queryRecord({
    required DatabaseExecutor executor,
    required String ticketNumber,
    String? authenticatedUserId,
    String? normalizedGuestMobile,
    required String languageCode,
  }) async {
    final whereClauses = <String>['t.${TicketsCols.ticketNumber} = ?'];
    final whereArgs = <Object?>[ticketNumber];

    if (authenticatedUserId != null) {
      whereClauses.add('t.${TicketsCols.ownerUserId} = ?');
      whereArgs.add(authenticatedUserId);
    } else if (normalizedGuestMobile != null) {
      whereClauses.add('t.${TicketsCols.holderMobile} = ?');
      whereArgs.add(normalizedGuestMobile);
    } else {
      return null;
    }

    final ticketRows = await executor.rawQuery(
      '''
      SELECT
        t.${TicketsCols.id} AS ticket_id,
        t.${TicketsCols.ticketNumber},
        t.${TicketsCols.bookingId} AS booking_id,
        t.${TicketsCols.ownerUserId},
        t.${TicketsCols.holderMobile},
        t.${TicketsCols.status},
        b.${BookingsCols.userId} AS booking_user_id,
        b.${BookingsCols.bookingNumber},
        b.${BookingsCols.bookingType},
        b.${BookingsCols.bookingStatus},
        (
          SELECT COUNT(*)
          FROM ${DbTables.ticketExchangeHistory} eh
          WHERE eh.${TicketExchangeHistoryCols.newTicketId} = t.${TicketsCols.id}
        ) AS is_replacement_ticket
      FROM ${DbTables.tickets} t
      INNER JOIN ${DbTables.bookings} b
        ON b.${BookingsCols.id} = t.${TicketsCols.bookingId}
      WHERE ${whereClauses.join(' AND ')}
      LIMIT 1
      ''',
      whereArgs,
    );

    if (ticketRows.isEmpty) {
      return null;
    }

    final ticketRow = ticketRows.first;
    final ticketId = ticketRow['ticket_id']! as String;

    final legRows = await executor.rawQuery(
      '''
      SELECT
        tl.${TicketLegsCols.legOrder},
        tl.${TicketLegsCols.boardingStatus},
        bl.${BookingLegsCols.transferPointEn},
        bl.${BookingLegsCols.transferPointBn},
        bl.${BookingLegsCols.bufferMinutes},
        bl.${BookingLegsCols.demoTrackingStage},
        bl.${BookingLegsCols.demoDelayMinutes},
        bp.${BookingPassengersCols.seatNumberSnapshot},
        tr.${TripsCols.operatorId} AS operator_id,
        tr.${TripsCols.busNameEn},
        tr.${TripsCols.busNameBn},
        tr.${TripsCols.busType},
        tr.${TripsCols.departureAt},
        tr.${TripsCols.arrivalAt},
        tr.${TripsCols.boardingPointEn},
        tr.${TripsCols.boardingPointBn},
        tr.${TripsCols.dropOffPointEn},
        tr.${TripsCols.dropOffPointBn},
        op.${BusOperatorsCols.nameEn} AS operator_name_en,
        op.${BusOperatorsCols.nameBn} AS operator_name_bn,
        orig.${StopsCols.nameEn} AS origin_name_en,
        orig.${StopsCols.nameBn} AS origin_name_bn,
        dest.${StopsCols.nameEn} AS destination_name_en,
        dest.${StopsCols.nameBn} AS destination_name_bn
      FROM ${DbTables.ticketLegs} tl
      INNER JOIN ${DbTables.bookingLegs} bl
        ON bl.${BookingLegsCols.id} = tl.${TicketLegsCols.bookingLegId}
      INNER JOIN ${DbTables.bookingPassengers} bp
        ON bp.${BookingPassengersCols.id} = tl.${TicketLegsCols.bookingPassengerId}
      INNER JOIN ${DbTables.trips} tr
        ON tr.${TripsCols.id} = bl.${BookingLegsCols.tripId}
      INNER JOIN ${DbTables.busOperators} op
        ON op.${BusOperatorsCols.id} = tr.${TripsCols.operatorId}
      INNER JOIN ${DbTables.stops} orig
        ON orig.${StopsCols.id} = tr.${TripsCols.originStopId}
      INNER JOIN ${DbTables.stops} dest
        ON dest.${StopsCols.id} = tr.${TripsCols.destinationStopId}
      WHERE tl.${TicketLegsCols.ticketId} = ?
      ORDER BY tl.${TicketLegsCols.legOrder} ASC
      ''',
      <Object?>[ticketId],
    );

    return JourneyTrackingRecordModel.fromRows(
      ticketRow: ticketRow,
      legRows: legRows,
      languageCode: languageCode,
    );
  }
}
