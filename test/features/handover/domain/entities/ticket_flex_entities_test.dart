import 'package:flutter_test/flutter_test.dart';
import 'package:jatra_nova/features/handover/domain/entities/notification_entities.dart';
import 'package:jatra_nova/features/handover/domain/entities/ticket_flex_entities.dart';
import 'package:jatra_nova/features/handover/domain/services/handover_calculator.dart';
import 'package:jatra_nova/features/tickets/domain/entities/guest_ticket_entities.dart';
import 'package:jatra_nova/features/tickets/domain/entities/ticket_details_entities.dart';

void main() {
  final ts = DateTime.utc(2026, 12, 22, 8, 0);
  const split = TicketFlexRevenueSplit(
    originalTicketPriceMinor: 100000,
    operatorShareMinor: 30000,
    exchangerShareMinor: 50000,
    platformShareMinor: 20000,
  );

  group('Ticket Flex domain entities', () {
    test('role-safe sender and receiver projections support value equality and preserve privacy invariants', () {
      final senderA = SenderTicketFlexRequestEntity(
        requestId: 'req-1',
        originalTicketNumber: 'TKT-ORIG-1',
        bookingNumber: 'JN-001',
        receiverNameSnapshot: 'Karim Hossain',
        receiverMobileSnapshot: '01811000002',
        status: TicketFlexStatus.completed,
        createdAt: ts,
        updatedAt: ts,
        operatorName: 'JatraNova Demo Coach',
        busName: 'Demo Express AC',
        originName: 'Dhaka',
        destinationName: 'Rajshahi',
        seatNumber: 'A2',
        departureAt: ts.add(const Duration(days: 1)),
        originalTicketPriceMinor: 100000,
        completedSplit: split,
        completedAt: ts.add(const Duration(hours: 2)),
      );
      final senderB = SenderTicketFlexRequestEntity(
        requestId: 'req-1',
        originalTicketNumber: 'TKT-ORIG-1',
        bookingNumber: 'JN-001',
        receiverNameSnapshot: 'Karim Hossain',
        receiverMobileSnapshot: '01811000002',
        status: TicketFlexStatus.completed,
        createdAt: ts,
        updatedAt: ts,
        operatorName: 'JatraNova Demo Coach',
        busName: 'Demo Express AC',
        originName: 'Dhaka',
        destinationName: 'Rajshahi',
        seatNumber: 'A2',
        departureAt: ts.add(const Duration(days: 1)),
        originalTicketPriceMinor: 100000,
        completedSplit: split,
        completedAt: ts.add(const Duration(hours: 2)),
      );

      expect(senderA, senderB);
      expect(senderA.routeSummary, 'Dhaka → Rajshahi');
      expect(senderA.canSenderCancel, isFalse);

      final pendingSender = SenderTicketFlexRequestEntity(
        requestId: 'req-2',
        originalTicketNumber: 'TKT-ORIG-2',
        bookingNumber: 'JN-002',
        receiverNameSnapshot: 'Karim Hossain',
        receiverMobileSnapshot: '01811000002',
        status: TicketFlexStatus.pending,
        createdAt: ts,
        updatedAt: ts,
        operatorName: 'JatraNova Demo Coach',
        busName: 'Demo Express AC',
        originName: 'Dhaka',
        destinationName: 'Rajshahi',
        seatNumber: 'B1',
        departureAt: ts.add(const Duration(days: 1)),
        originalTicketPriceMinor: 100000,
      );
      expect(pendingSender.canSenderCancel, isTrue);

      final receiverApproved = ReceiverTicketFlexRequestEntity(
        requestId: 'req-1',
        senderDisplayName: 'Rahim Ahmed',
        status: TicketFlexStatus.approved,
        createdAt: ts,
        updatedAt: ts,
        operatorName: 'JatraNova Demo Coach',
        busName: 'Demo Express AC',
        originName: 'Dhaka',
        destinationName: 'Rajshahi',
        seatNumber: 'A2',
        departureAt: ts.add(const Duration(days: 1)),
        arrivalAt: ts.add(const Duration(days: 1, hours: 6)),
        originalTicketPriceMinor: 100000,
        revenueSplitPreview: split,
      );
      expect(receiverApproved.canReceiverRespond, isTrue);
      expect(receiverApproved.replacementTicketNumber, isNull);

      final acceptResult = ReceiverAcceptTicketFlexResultEntity(
        requestId: 'req-1',
        replacementTicketNumber: 'TKT-NEW-999',
        bookingNumber: 'JN-001',
        operatorName: 'JatraNova Demo Coach',
        busName: 'Demo Express AC',
        originName: 'Dhaka',
        destinationName: 'Rajshahi',
        seatNumber: 'A2',
        departureAt: ts.add(const Duration(days: 1)),
        arrivalAt: ts.add(const Duration(days: 1, hours: 6)),
        originalTicketPriceMinor: 100000,
        revenueSplit: split,
        completedAt: ts.add(const Duration(hours: 2)),
      );
      expect(acceptResult.canCancelOrTransferAgain, isFalse);
      expect(acceptResult.replacementTicketNumber, 'TKT-NEW-999');
    });

    test('eligibility and notification entities maintain equality and copyWith semantics', () {
      final elig1 = TicketFlexEligibilityEntity(
        ticketNumber: 'TKT-001',
        bookingNumber: 'JN-001',
        bookingType: BookingType.direct,
        ticketStatus: TicketStatus.issued,
        bookingStatus: BookingStatus.confirmed,
        isEligible: true,
        originalTicketPriceMinor: 100000,
        operatorName: 'JatraNova Demo Coach',
        busName: 'Demo Express AC',
        originName: 'Dhaka',
        destinationName: 'Rajshahi',
        seatNumber: 'A2',
        departureAt: ts.add(const Duration(days: 1)),
        exchangeCutoffMinutes: 120,
        cutoffDeadlineAt: ts.add(const Duration(hours: 22)),
        revenueSplitPreview: split,
      );
      expect(elig1.routeSummary, 'Dhaka → Rajshahi');

      final notification = NotificationEntity(
        id: 'n-1',
        title: 'Ticket Flex Approved',
        message: 'Awaiting receiver response',
        category: NotificationCategory.exchange,
        isRead: false,
        createdAt: ts,
        relatedRecordType: 'ticket_exchange_request',
        relatedRecordId: 'req-1',
      );
      final read = notification.copyWith(isRead: true);
      expect(notification.isRead, isFalse);
      expect(read.isRead, isTrue);
      expect(read.relatedRecordId, 'req-1');
    });
  });
}
