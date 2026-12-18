import 'package:flutter_test/flutter_test.dart';
import 'package:jatra_nova/features/journey_tracking/domain/entities/journey_tracking_entities.dart';
import 'package:jatra_nova/features/journey_tracking/domain/entities/tracking_stage.dart';
import 'package:jatra_nova/features/journey_tracking/domain/services/journey_tracking_eligibility_policy.dart';
import 'package:jatra_nova/features/tickets/domain/entities/guest_ticket_entities.dart';

void main() {
  final baseDepUtcMs = DateTime.utc(2026, 12, 18, 2, 0).millisecondsSinceEpoch;
  final baseArrUtcMs = DateTime.utc(2026, 12, 18, 8, 0).millisecondsSinceEpoch;
  final leg2DepUtcMs = DateTime.utc(2026, 12, 18, 9, 0).millisecondsSinceEpoch;
  final leg2ArrUtcMs = DateTime.utc(
    2026,
    12,
    18,
    11,
    30,
  ).millisecondsSinceEpoch;

  JourneyTrackingLegInput makeLeg({
    int legOrder = 1,
    String operatorId = 'op_demo_jatranova',
    TicketLegBoardingStatus boardingStatus = TicketLegBoardingStatus.pending,
    String? transferPoint,
    int? bufferMinutes,
    int? departureAtUtcMs,
    int? arrivalAtUtcMs,
    String? demoTrackingStageRaw = 'scheduled',
    int demoDelayMinutes = 0,
  }) {
    return JourneyTrackingLegInput(
      legOrder: legOrder,
      operatorId: operatorId,
      operatorName: 'JatraNova Demo Coach',
      busName: legOrder == 1 ? 'Demo Northbound Leg 1' : 'Demo Hub Shuttle Leg 2',
      busType: 'ac_business',
      originName: legOrder == 1 ? 'Dhaka' : 'Rangpur',
      destinationName: legOrder == 1
          ? (transferPoint != null ? 'Rangpur' : 'Rajshahi')
          : 'Bogura',
      boardingPoint: legOrder == 1 ? 'Kallyanpur Demo' : 'Rangpur Hub Bay 2',
      dropOffPoint: legOrder == 1 ? 'Rangpur Hub' : 'Satmatha Demo Stand',
      seatNumber: legOrder == 1 ? 'B1' : 'C1',
      boardingStatus: boardingStatus,
      departureAtUtcMs:
          departureAtUtcMs ?? (legOrder == 1 ? baseDepUtcMs : leg2DepUtcMs),
      arrivalAtUtcMs:
          arrivalAtUtcMs ?? (legOrder == 1 ? baseArrUtcMs : leg2ArrUtcMs),
      demoTrackingStageRaw: demoTrackingStageRaw,
      demoDelayMinutes: demoDelayMinutes,
      transferPoint: transferPoint,
      bufferMinutes: bufferMinutes,
    );
  }

  JourneyTrackingTicketSnapshot makeSnapshot({
    TicketStatus ticketStatus = TicketStatus.issued,
    BookingStatus bookingStatus = BookingStatus.confirmed,
    BookingType bookingType = BookingType.direct,
    String? ticketOwnerUserId = 'user_rahim',
    String? bookingUserId = 'user_rahim',
    String holderMobile = '01711000001',
    bool isReplacement = false,
    List<JourneyTrackingLegInput>? legs,
  }) {
    return JourneyTrackingTicketSnapshot(
      ticketNumber: 'TKT-20261217-TEST1',
      bookingNumber: 'JN-20261217-TEST1',
      ticketStatus: ticketStatus,
      bookingStatus: bookingStatus,
      bookingType: bookingType,
      ticketOwnerUserId: ticketOwnerUserId,
      bookingUserId: bookingUserId,
      ticketHolderMobileCanonical: holderMobile,
      isTransferredReplacementTicket: isReplacement,
      legs:
          legs ??
          (bookingType == BookingType.direct
              ? <JourneyTrackingLegInput>[makeLeg()]
              : <JourneyTrackingLegInput>[
                  makeLeg(
                    legOrder: 1,
                    transferPoint: 'Rangpur',
                    bufferMinutes: 60,
                  ),
                  makeLeg(
                    legOrder: 2,
                    transferPoint: 'Rangpur',
                    bufferMinutes: 60,
                  ),
                ]),
    );
  }

  group('JourneyTrackingEligibilityPolicy', () {
    test('allows valid Direct issued ticket for authenticated owner', () {
      final result = JourneyTrackingEligibilityPolicy.evaluate(
        snapshot: makeSnapshot(),
        authenticatedUserId: 'user_rahim',
      );

      expect(result.isEligible, isTrue);
      expect(result.isGuestReadOnly, isFalse);
      expect(result.canMutateDemoControls, isTrue);
      expect(result.ineligibilityReason, isNull);
    });

    test('allows valid two-leg same-operator Transit issued ticket', () {
      final result = JourneyTrackingEligibilityPolicy.evaluate(
        snapshot: makeSnapshot(bookingType: BookingType.connecting),
        authenticatedUserId: 'user_rahim',
      );

      expect(result.isEligible, isTrue);
      expect(result.canMutateDemoControls, isTrue);
    });

    test(
      'allows verified guest read-only tracking and forbids guest mutation',
      () {
        final guestSnapshot = makeSnapshot(
          ticketOwnerUserId: null,
          bookingUserId: null,
          holderMobile: '01766666666',
        );

        final readResult = JourneyTrackingEligibilityPolicy.evaluate(
          snapshot: guestSnapshot,
          guestNormalizedMobile: '+8801766666666',
        );
        expect(readResult.isEligible, isTrue);
        expect(readResult.isGuestReadOnly, isTrue);
        expect(readResult.canMutateDemoControls, isFalse);

        final mutateResult = JourneyTrackingEligibilityPolicy.evaluate(
          snapshot: guestSnapshot,
          guestNormalizedMobile: '01766666666',
          requireMutationAccess: true,
        );
        expect(mutateResult.isEligible, isFalse);
        expect(
          mutateResult.ineligibilityReason,
          TrackingIneligibilityReason.guestMutationForbidden,
        );
      },
    );

    test('rejects cancelled ticket even when booking is partiallyCancelled', () {
      final result = JourneyTrackingEligibilityPolicy.evaluate(
        snapshot: makeSnapshot(
          ticketStatus: TicketStatus.cancelled,
          bookingStatus: BookingStatus.partiallyCancelled,
          legs: <JourneyTrackingLegInput>[
            makeLeg(boardingStatus: TicketLegBoardingStatus.cancelled),
          ],
        ),
        authenticatedUserId: 'user_rahim',
      );

      expect(result.isEligible, isFalse);
      expect(
        result.ineligibilityReason,
        TrackingIneligibilityReason.ticketCancelled,
      );
    });

    test(
      'keeps sibling issued ticket eligible under partiallyCancelled booking',
      () {
        final result = JourneyTrackingEligibilityPolicy.evaluate(
          snapshot: makeSnapshot(
            bookingType: BookingType.connecting,
            bookingStatus: BookingStatus.partiallyCancelled,
          ),
          authenticatedUserId: 'user_rahim',
        );

        expect(result.isEligible, isTrue);
      },
    );

    test('rejects revokedExchanged ticket neutrally', () {
      final result = JourneyTrackingEligibilityPolicy.evaluate(
        snapshot: makeSnapshot(ticketStatus: TicketStatus.revokedExchanged),
        authenticatedUserId: 'user_rahim',
      );

      expect(result.isEligible, isFalse);
      expect(
        result.ineligibilityReason,
        TrackingIneligibilityReason.ticketRevokedExchanged,
      );
    });

    test('rejects invalidated, expired, and used tickets', () {
      for (final pair in <(TicketStatus, TrackingIneligibilityReason)>[
        (
          TicketStatus.invalidated,
          TrackingIneligibilityReason.ticketInvalidated,
        ),
        (TicketStatus.expired, TrackingIneligibilityReason.ticketExpired),
        (TicketStatus.used, TrackingIneligibilityReason.ticketAlreadyUsed),
        (
          TicketStatus.partiallyUsed,
          TrackingIneligibilityReason.ticketAlreadyUsed,
        ),
      ]) {
        final result = JourneyTrackingEligibilityPolicy.evaluate(
          snapshot: makeSnapshot(ticketStatus: pair.$1),
          authenticatedUserId: 'user_rahim',
        );
        expect(result.isEligible, isFalse);
        expect(result.ineligibilityReason, pair.$2);
      }
    });

    test('rejects unconfirmed booking statuses', () {
      for (final status in <BookingStatus>[
        BookingStatus.pendingPayment,
        BookingStatus.paymentFailed,
        BookingStatus.paymentCancelled,
        BookingStatus.cancelled,
      ]) {
        final result = JourneyTrackingEligibilityPolicy.evaluate(
          snapshot: makeSnapshot(bookingStatus: status),
          authenticatedUserId: 'user_rahim',
        );
        expect(result.isEligible, isFalse);
        expect(
          result.ineligibilityReason,
          TrackingIneligibilityReason.bookingNotConfirmed,
        );
      }
    });

    test('rejects unauthorized authenticated user and invalid guest lookup', () {
      final wrongUser = JourneyTrackingEligibilityPolicy.evaluate(
        snapshot: makeSnapshot(ticketOwnerUserId: 'user_rahim'),
        authenticatedUserId: 'user_karim',
      );
      expect(wrongUser.isEligible, isFalse);
      expect(
        wrongUser.ineligibilityReason,
        TrackingIneligibilityReason.unauthorizedAccess,
      );

      final wrongGuest = JourneyTrackingEligibilityPolicy.evaluate(
        snapshot: makeSnapshot(holderMobile: '01766666666'),
        guestNormalizedMobile: '01799999999',
      );
      expect(wrongGuest.isEligible, isFalse);
      expect(
        wrongGuest.ineligibilityReason,
        TrackingIneligibilityReason.invalidGuestLookup,
      );
    });

    test(
      'allows receiver replacement ticket for receiver but rejects old sender',
      () {
        final replacement = makeSnapshot(
          ticketOwnerUserId: 'user_karim',
          bookingUserId: 'user_rahim',
          isReplacement: true,
        );

        final receiverResult = JourneyTrackingEligibilityPolicy.evaluate(
          snapshot: replacement,
          authenticatedUserId: 'user_karim',
        );
        expect(receiverResult.isEligible, isTrue);

        final oldSenderResult = JourneyTrackingEligibilityPolicy.evaluate(
          snapshot: replacement,
          authenticatedUserId: 'user_rahim',
        );
        expect(oldSenderResult.isEligible, isFalse);
        expect(
          oldSenderResult.ineligibilityReason,
          TrackingIneligibilityReason.unauthorizedAccess,
        );
      },
    );

    test('rejects mixed-operator Transit legs or missing schedule timestamps', () {
      final mixedOp = JourneyTrackingEligibilityPolicy.evaluate(
        snapshot: makeSnapshot(
          bookingType: BookingType.connecting,
          legs: <JourneyTrackingLegInput>[
            makeLeg(
              legOrder: 1,
              operatorId: 'op_demo_jatranova',
              transferPoint: 'Rangpur',
              bufferMinutes: 60,
            ),
            makeLeg(
              legOrder: 2,
              operatorId: 'op_demo_padma',
              transferPoint: 'Rangpur',
              bufferMinutes: 60,
            ),
          ],
        ),
        authenticatedUserId: 'user_rahim',
      );
      expect(mixedOp.isEligible, isFalse);
      expect(
        mixedOp.ineligibilityReason,
        TrackingIneligibilityReason.invalidJourneyLegs,
      );

      final badTimes = JourneyTrackingEligibilityPolicy.evaluate(
        snapshot: makeSnapshot(
          legs: <JourneyTrackingLegInput>[
            makeLeg(departureAtUtcMs: baseDepUtcMs, arrivalAtUtcMs: baseDepUtcMs),
          ],
        ),
        authenticatedUserId: 'user_rahim',
      );
      expect(badTimes.isEligible, isFalse);
      expect(
        badTimes.ineligibilityReason,
        TrackingIneligibilityReason.missingScheduleData,
      );
    });
  });
}
