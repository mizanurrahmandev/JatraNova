import 'package:flutter_test/flutter_test.dart';
import 'package:jatra_nova/features/handover/domain/services/ticket_flex_eligibility_validator.dart';
import 'package:jatra_nova/features/tickets/domain/entities/guest_ticket_entities.dart';

void main() {
  final departureUtcMs = DateTime.utc(2026, 12, 22, 10, 0).millisecondsSinceEpoch;
  const cutoffMinutes = 120;
  final expectedCutoffUtcMs =
      departureUtcMs - (cutoffMinutes * TicketFlexEligibilityValidator.msPerMinute);
  final validNowUtcMs = expectedCutoffUtcMs - 60000;

  TicketFlexEligibilityInput buildInput({
    String actingUserId = 'user_rahim',
    String? ticketOwnerUserId = 'user_rahim',
    String? bookingUserId = 'user_rahim',
    BookingType bookingType = BookingType.direct,
    BookingStatus bookingStatus = BookingStatus.confirmed,
    TicketStatus ticketStatus = TicketStatus.issued,
    bool hasExistingCancellation = false,
    bool isTransferredReplacementTicket = false,
    bool hasActiveFlexRequest = false,
    int legCount = 1,
    int? leg1Order = 1,
    TicketLegBoardingStatus? leg1BoardingStatus =
        TicketLegBoardingStatus.pending,
    bool operatorAllowsExchange = true,
    int exchangeCutoffMinutes = cutoffMinutes,
    int? leg1DepartureAtUtcMs,
    int? nowUtcMs,
  }) {
    return TicketFlexEligibilityInput(
      actingUserId: actingUserId,
      ticketOwnerUserId: ticketOwnerUserId,
      bookingUserId: bookingUserId,
      bookingType: bookingType,
      bookingStatus: bookingStatus,
      ticketStatus: ticketStatus,
      hasExistingCancellation: hasExistingCancellation,
      isTransferredReplacementTicket: isTransferredReplacementTicket,
      hasActiveFlexRequest: hasActiveFlexRequest,
      legCount: legCount,
      leg1Order: leg1Order,
      leg1BoardingStatus: leg1BoardingStatus,
      operatorAllowsExchange: operatorAllowsExchange,
      exchangeCutoffMinutes: exchangeCutoffMinutes,
      leg1DepartureAtUtcMs: leg1DepartureAtUtcMs ?? departureUtcMs,
      nowUtcMs: nowUtcMs ?? validNowUtcMs,
    );
  }

  group('TicketFlexEligibilityValidator.evaluate', () {
    test('approves eligible direct confirmed ticket strictly before cutoff', () {
      final result = TicketFlexEligibilityValidator.evaluate(buildInput());

      expect(result.isEligible, isTrue);
      expect(result.ineligibilityReason, isNull);
      expect(result.cutoffDeadlineUtcMs, expectedCutoffUtcMs);
    });

    test('approves eligible direct ticket under partiallyCancelled booking when target ticket remains valid', () {
      final result = TicketFlexEligibilityValidator.evaluate(
        buildInput(bookingStatus: BookingStatus.partiallyCancelled),
      );

      expect(result.isEligible, isTrue);
      expect(result.ineligibilityReason, isNull);
    });

    test('rejects unauthenticated, blank, foreign-owned, and guest bookings', () {
      expect(
        TicketFlexEligibilityValidator.evaluate(
          buildInput(actingUserId: '  '),
        ).ineligibilityReason,
        TicketFlexIneligibilityReason.unauthenticatedOwner,
      );
      expect(
        TicketFlexEligibilityValidator.evaluate(
          buildInput(ticketOwnerUserId: null),
        ).ineligibilityReason,
        TicketFlexIneligibilityReason.unauthenticatedOwner,
      );
      expect(
        TicketFlexEligibilityValidator.evaluate(
          buildInput(ticketOwnerUserId: 'user_karim'),
        ).ineligibilityReason,
        TicketFlexIneligibilityReason.unauthenticatedOwner,
      );
      expect(
        TicketFlexEligibilityValidator.evaluate(
          buildInput(bookingUserId: null),
        ).ineligibilityReason,
        TicketFlexIneligibilityReason.guestBookingNotAllowed,
      );
    });

    test('excludes connecting journeys regardless of leg states (D5)', () {
      final result = TicketFlexEligibilityValidator.evaluate(
        buildInput(bookingType: BookingType.connecting, legCount: 2),
      );

      expect(result.isEligible, isFalse);
      expect(
        result.ineligibilityReason,
        TicketFlexIneligibilityReason.connectingJourneyExcluded,
      );
    });

    test('rejects cancelled ticket or existing cancellation record', () {
      expect(
        TicketFlexEligibilityValidator.evaluate(
          buildInput(ticketStatus: TicketStatus.cancelled),
        ).ineligibilityReason,
        TicketFlexIneligibilityReason.ticketAlreadyCancelled,
      );
      expect(
        TicketFlexEligibilityValidator.evaluate(
          buildInput(hasExistingCancellation: true),
        ).ineligibilityReason,
        TicketFlexIneligibilityReason.ticketAlreadyCancelled,
      );
    });

    test('rejects transferred replacement tickets permanently (D7B)', () {
      final result = TicketFlexEligibilityValidator.evaluate(
        buildInput(isTransferredReplacementTicket: true),
      );

      expect(result.isEligible, isFalse);
      expect(
        result.ineligibilityReason,
        TicketFlexIneligibilityReason.transferredReplacementTicket,
      );
    });

    test('rejects used, partiallyUsed, expired, revokedExchanged, and invalidated tickets', () {
      for (final status in const <TicketStatus>[
        TicketStatus.used,
        TicketStatus.partiallyUsed,
        TicketStatus.expired,
        TicketStatus.revokedExchanged,
        TicketStatus.invalidated,
      ]) {
        final result = TicketFlexEligibilityValidator.evaluate(
          buildInput(ticketStatus: status),
        );
        expect(result.isEligible, isFalse);
        expect(
          result.ineligibilityReason,
          TicketFlexIneligibilityReason.ticketNotIssued,
        );
      }
    });

    test('rejects inactive booking statuses', () {
      for (final bookingStatus in const <BookingStatus>[
        BookingStatus.pendingPayment,
        BookingStatus.paymentFailed,
        BookingStatus.paymentCancelled,
        BookingStatus.cancelled,
      ]) {
        final result = TicketFlexEligibilityValidator.evaluate(
          buildInput(bookingStatus: bookingStatus),
        );
        expect(result.isEligible, isFalse);
        expect(
          result.ineligibilityReason,
          TicketFlexIneligibilityReason.bookingNotActive,
        );
      }
    });

    test('rejects when an active pending/approved Ticket Flex request exists', () {
      final result = TicketFlexEligibilityValidator.evaluate(
        buildInput(hasActiveFlexRequest: true),
      );

      expect(result.isEligible, isFalse);
      expect(
        result.ineligibilityReason,
        TicketFlexIneligibilityReason.activeRequestAlreadyExists,
      );
    });

    test('rejects missing, duplicate, wrong-order, or non-pending legs', () {
      expect(
        TicketFlexEligibilityValidator.evaluate(
          buildInput(legCount: 0, leg1Order: null, leg1BoardingStatus: null),
        ).ineligibilityReason,
        TicketFlexIneligibilityReason.invalidLegs,
      );
      expect(
        TicketFlexEligibilityValidator.evaluate(
          buildInput(legCount: 2),
        ).ineligibilityReason,
        TicketFlexIneligibilityReason.invalidLegs,
      );
      expect(
        TicketFlexEligibilityValidator.evaluate(
          buildInput(leg1Order: 2),
        ).ineligibilityReason,
        TicketFlexIneligibilityReason.invalidLegs,
      );
      for (final status in const <TicketLegBoardingStatus>[
        TicketLegBoardingStatus.boarded,
        TicketLegBoardingStatus.missed,
        TicketLegBoardingStatus.cancelled,
        TicketLegBoardingStatus.invalidated,
      ]) {
        expect(
          TicketFlexEligibilityValidator.evaluate(
            buildInput(leg1BoardingStatus: status),
          ).ineligibilityReason,
          TicketFlexIneligibilityReason.invalidLegs,
        );
      }
    });

    test('rejects when operator disables Ticket Flex', () {
      final result = TicketFlexEligibilityValidator.evaluate(
        buildInput(operatorAllowsExchange: false),
      );

      expect(result.isEligible, isFalse);
      expect(
        result.ineligibilityReason,
        TicketFlexIneligibilityReason.operatorExchangeDisabled,
      );
    });

    test('enforces strict cutoff boundary: eligible 1ms before, ineligible at and after cutoff', () {
      expect(
        TicketFlexEligibilityValidator.evaluate(
          buildInput(nowUtcMs: expectedCutoffUtcMs - 1),
        ).isEligible,
        isTrue,
      );

      final atCutoff = TicketFlexEligibilityValidator.evaluate(
        buildInput(nowUtcMs: expectedCutoffUtcMs),
      );
      expect(atCutoff.isEligible, isFalse);
      expect(
        atCutoff.ineligibilityReason,
        TicketFlexIneligibilityReason.cutoffPassed,
      );

      final afterCutoff = TicketFlexEligibilityValidator.evaluate(
        buildInput(nowUtcMs: expectedCutoffUtcMs + 1),
      );
      expect(afterCutoff.isEligible, isFalse);
      expect(
        afterCutoff.ineligibilityReason,
        TicketFlexIneligibilityReason.cutoffPassed,
      );
    });

    test('rejects negative cutoff minutes and timestamp overflow safely', () {
      final negative = TicketFlexEligibilityValidator.evaluate(
        buildInput(exchangeCutoffMinutes: -1),
      );
      expect(negative.isEligible, isFalse);
      expect(
        negative.ineligibilityReason,
        TicketFlexIneligibilityReason.invalidCutoffPolicy,
      );
      expect(negative.cutoffDeadlineUtcMs, isNull);

      final overflow = TicketFlexEligibilityValidator.evaluate(
        buildInput(
          exchangeCutoffMinutes:
              TicketFlexEligibilityValidator.maxSupportedCutoffMinutes + 1,
        ),
      );
      expect(overflow.isEligible, isFalse);
      expect(
        overflow.ineligibilityReason,
        TicketFlexIneligibilityReason.invalidCutoffPolicy,
      );
      expect(overflow.cutoffDeadlineUtcMs, isNull);

      final underflow = TicketFlexEligibilityValidator.evaluate(
        buildInput(
          leg1DepartureAtUtcMs: -0x7FFFFFFFFFFFFFFF,
          exchangeCutoffMinutes: 10,
        ),
      );
      expect(underflow.isEligible, isFalse);
      expect(
        underflow.ineligibilityReason,
        TicketFlexIneligibilityReason.invalidCutoffPolicy,
      );
      expect(underflow.cutoffDeadlineUtcMs, isNull);
    });
  });
}
