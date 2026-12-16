import 'package:flutter_test/flutter_test.dart';
import 'package:jatra_nova/features/tickets/domain/entities/guest_ticket_entities.dart';
import 'package:jatra_nova/features/tickets/domain/entities/my_ticket_entities.dart';
import 'package:jatra_nova/features/tickets/domain/services/my_ticket_classifier.dart';

void main() {
  final now = DateTime.utc(2026, 12, 16, 12, 0);
  final nowMs = now.millisecondsSinceEpoch;

  GuestTicketLegEntity makeLeg({
    int legOrder = 1,
    required DateTime departureAt,
    required DateTime arrivalAt,
    String seatNumber = 'A1',
    TicketLegBoardingStatus boardingStatus = TicketLegBoardingStatus.pending,
    String? transferPoint,
    int? bufferMinutes,
  }) {
    return GuestTicketLegEntity(
      legOrder: legOrder,
      busName: 'Demo Bus $legOrder',
      busType: 'non_ac',
      operatorName: 'Demo Line',
      originName: legOrder == 1 ? 'Dhaka' : 'Rangpur',
      destinationName: legOrder == 1 ? 'Rangpur' : 'Bogura',
      boardingPoint: 'Terminal A',
      dropOffPoint: 'Terminal B',
      departureAt: departureAt,
      arrivalAt: arrivalAt,
      seatNumber: seatNumber,
      boardingStatus: boardingStatus,
      transferPoint: transferPoint,
      bufferMinutes: bufferMinutes,
    );
  }

  group('MyTicketClassifier.classify', () {
    test('classifies active future issued ticket as upcoming', () {
      final category = MyTicketClassifier.classify(
        ticketStatus: TicketStatus.issued,
        bookingStatus: BookingStatus.confirmed,
        legs: <GuestTicketLegEntity>[
          makeLeg(
            departureAt: now.add(const Duration(hours: 2)),
            arrivalAt: now.add(const Duration(hours: 6)),
          ),
        ],
        nowUtcMs: nowMs,
      );
      expect(category, MyTicketCategory.upcoming);
    });

    test('classifies connecting issued ticket with leg 1 boarded and leg 2 pending in future as upcoming', () {
      final category = MyTicketClassifier.classify(
        ticketStatus: TicketStatus.issued,
        bookingStatus: BookingStatus.partiallyCancelled,
        legs: <GuestTicketLegEntity>[
          makeLeg(
            legOrder: 1,
            departureAt: now.subtract(const Duration(hours: 4)),
            arrivalAt: now.subtract(const Duration(hours: 1)),
            boardingStatus: TicketLegBoardingStatus.boarded,
            transferPoint: 'Rangpur',
            bufferMinutes: 60,
          ),
          makeLeg(
            legOrder: 2,
            departureAt: now,
            arrivalAt: now.add(const Duration(hours: 3)),
            seatNumber: 'B2',
            boardingStatus: TicketLegBoardingStatus.pending,
            transferPoint: 'Rangpur',
            bufferMinutes: 60,
          ),
        ],
        nowUtcMs: nowMs,
      );
      expect(category, MyTicketCategory.upcoming);
    });

    test('classifies past-arrival unboarded issued ticket as history (not upcoming)', () {
      final category = MyTicketClassifier.classify(
        ticketStatus: TicketStatus.issued,
        bookingStatus: BookingStatus.confirmed,
        legs: <GuestTicketLegEntity>[
          makeLeg(
            departureAt: now.subtract(const Duration(hours: 8)),
            arrivalAt: now.subtract(const Duration(hours: 1)),
            boardingStatus: TicketLegBoardingStatus.pending,
          ),
        ],
        nowUtcMs: nowMs,
      );
      expect(category, MyTicketCategory.history);
    });

    test('classifies used and partiallyUsed tickets as completed', () {
      for (final status in <TicketStatus>[
        TicketStatus.used,
        TicketStatus.partiallyUsed,
      ]) {
        final category = MyTicketClassifier.classify(
          ticketStatus: status,
          bookingStatus: BookingStatus.confirmed,
          legs: <GuestTicketLegEntity>[
            makeLeg(
              departureAt: now.subtract(const Duration(hours: 5)),
              arrivalAt: now.subtract(const Duration(hours: 1)),
              boardingStatus: TicketLegBoardingStatus.boarded,
            ),
          ],
          nowUtcMs: nowMs,
        );
        expect(category, MyTicketCategory.completed);
      }
    });

    test('classifies issued ticket whose legs are all boarded or boarded+missed as completed', () {
      final category = MyTicketClassifier.classify(
        ticketStatus: TicketStatus.issued,
        bookingStatus: BookingStatus.confirmed,
        legs: <GuestTicketLegEntity>[
          makeLeg(
            legOrder: 1,
            departureAt: now.subtract(const Duration(hours: 5)),
            arrivalAt: now.subtract(const Duration(hours: 3)),
            boardingStatus: TicketLegBoardingStatus.boarded,
          ),
          makeLeg(
            legOrder: 2,
            departureAt: now.subtract(const Duration(hours: 2)),
            arrivalAt: now.subtract(const Duration(minutes: 30)),
            boardingStatus: TicketLegBoardingStatus.missed,
          ),
        ],
        nowUtcMs: nowMs,
      );
      expect(category, MyTicketCategory.completed);
    });

    test('classifies cancelled, expired, invalidated, revokedExchanged, and non-confirmed bookings as history', () {
      for (final status in <TicketStatus>[
        TicketStatus.cancelled,
        TicketStatus.expired,
        TicketStatus.invalidated,
        TicketStatus.revokedExchanged,
      ]) {
        expect(
          MyTicketClassifier.classify(
            ticketStatus: status,
            bookingStatus: BookingStatus.confirmed,
            legs: <GuestTicketLegEntity>[
              makeLeg(
                departureAt: now.add(const Duration(hours: 5)),
                arrivalAt: now.add(const Duration(hours: 9)),
              ),
            ],
            nowUtcMs: nowMs,
          ),
          MyTicketCategory.history,
        );
      }

      for (final bookingStatus in <BookingStatus>[
        BookingStatus.cancelled,
        BookingStatus.pendingPayment,
        BookingStatus.paymentFailed,
        BookingStatus.paymentCancelled,
      ]) {
        expect(
          MyTicketClassifier.classify(
            ticketStatus: TicketStatus.issued,
            bookingStatus: bookingStatus,
            legs: <GuestTicketLegEntity>[
              makeLeg(
                departureAt: now.add(const Duration(hours: 5)),
                arrivalAt: now.add(const Duration(hours: 9)),
              ),
            ],
            nowUtcMs: nowMs,
          ),
          MyTicketCategory.history,
        );
      }

      expect(
        MyTicketClassifier.classify(
          ticketStatus: TicketStatus.issued,
          bookingStatus: BookingStatus.confirmed,
          legs: const <GuestTicketLegEntity>[],
          nowUtcMs: nowMs,
        ),
        MyTicketCategory.history,
      );
    });
  });

  group('MyTicketClassifier.matchesFilter & sortTickets', () {
    test('matches upcoming, completed, and history filters accurately', () {
      expect(
        MyTicketClassifier.matchesFilter(
          category: MyTicketCategory.upcoming,
          filter: MyTicketsFilter.upcoming,
        ),
        isTrue,
      );
      expect(
        MyTicketClassifier.matchesFilter(
          category: MyTicketCategory.completed,
          filter: MyTicketsFilter.upcoming,
        ),
        isFalse,
      );
      expect(
        MyTicketClassifier.matchesFilter(
          category: MyTicketCategory.completed,
          filter: MyTicketsFilter.completed,
        ),
        isTrue,
      );
      expect(
        MyTicketClassifier.matchesFilter(
          category: MyTicketCategory.history,
          filter: MyTicketsFilter.completed,
        ),
        isFalse,
      );
      expect(
        MyTicketClassifier.matchesFilter(
          category: MyTicketCategory.upcoming,
          filter: MyTicketsFilter.history,
        ),
        isFalse,
      );
      expect(
        MyTicketClassifier.matchesFilter(
          category: MyTicketCategory.completed,
          filter: MyTicketsFilter.history,
        ),
        isTrue,
      );
      expect(
        MyTicketClassifier.matchesFilter(
          category: MyTicketCategory.history,
          filter: MyTicketsFilter.history,
        ),
        isTrue,
      );
    });

    test('sorts upcoming soonest-departure first and history newest-issued first deterministically', () {
      MyTicketSummaryEntity makeTicket({
        required String number,
        required DateTime departureAt,
        required DateTime issuedAt,
        required MyTicketCategory category,
      }) {
        return MyTicketSummaryEntity(
          ticketNumber: number,
          bookingNumber: 'JN-$number',
          passengerGroupIndex: 1,
          bookingType: BookingType.direct,
          bookingStatus: BookingStatus.confirmed,
          ticketStatus: TicketStatus.issued,
          holderName: 'Holder',
          holderMobile: '01711000001',
          originalTicketPriceMinor: 50000,
          issuedAt: issuedAt,
          hasActiveQr: category == MyTicketCategory.upcoming,
          category: category,
          legs: <GuestTicketLegEntity>[
            makeLeg(
              departureAt: departureAt,
              arrivalAt: departureAt.add(const Duration(hours: 4)),
            ),
          ],
        );
      }

      final tLater = makeTicket(
        number: 'TKT-2',
        departureAt: now.add(const Duration(days: 3)),
        issuedAt: now.subtract(const Duration(hours: 1)),
        category: MyTicketCategory.upcoming,
      );
      final tSooner = makeTicket(
        number: 'TKT-1',
        departureAt: now.add(const Duration(days: 1)),
        issuedAt: now.subtract(const Duration(hours: 5)),
        category: MyTicketCategory.upcoming,
      );

      final sortedUpcoming = MyTicketClassifier.sortTickets(
        tickets: <MyTicketSummaryEntity>[tLater, tSooner],
        filter: MyTicketsFilter.upcoming,
      );
      expect(
        sortedUpcoming.map((e) => e.ticketNumber).toList(),
        <String>['TKT-1', 'TKT-2'],
      );

      final sortedHistory = MyTicketClassifier.sortTickets(
        tickets: <MyTicketSummaryEntity>[tSooner, tLater],
        filter: MyTicketsFilter.history,
      );
      expect(
        sortedHistory.map((e) => e.ticketNumber).toList(),
        <String>['TKT-2', 'TKT-1'],
      );
    });
  });

  group('MyTicketClassifier QR eligibility rules (Phase 2.5 Step 2.2)', () {
    final pendingLeg = makeLeg(
      departureAt: now.add(const Duration(hours: 2)),
      arrivalAt: now.add(const Duration(hours: 6)),
      boardingStatus: TicketLegBoardingStatus.pending,
    );
    final cancelledLeg = makeLeg(
      departureAt: now.add(const Duration(hours: 2)),
      arrivalAt: now.add(const Duration(hours: 6)),
      boardingStatus: TicketLegBoardingStatus.cancelled,
    );
    final invalidatedLeg = makeLeg(
      departureAt: now.add(const Duration(hours: 2)),
      arrivalAt: now.add(const Duration(hours: 6)),
      boardingStatus: TicketLegBoardingStatus.invalidated,
    );

    test('allows active QR for confirmed issued ticket with active token', () {
      expect(
        MyTicketClassifier.isEligibleForActiveQr(
          ticketStatus: TicketStatus.issued,
          bookingStatus: BookingStatus.confirmed,
          hasActiveQrTokenRow: true,
          legs: <GuestTicketLegEntity>[pendingLeg],
        ),
        isTrue,
      );
    });

    test(
      'allows active QR for valid issued ticket under partiallyCancelled booking',
      () {
        expect(
          MyTicketClassifier.isEligibleForActiveQr(
            ticketStatus: TicketStatus.issued,
            bookingStatus: BookingStatus.partiallyCancelled,
            hasActiveQrTokenRow: true,
            legs: <GuestTicketLegEntity>[pendingLeg],
          ),
          isTrue,
        );
      },
    );

    test(
      'denies active QR for non-issued individual ticket even under confirmed or partiallyCancelled booking',
      () {
        for (final bookingStatus in <BookingStatus>[
          BookingStatus.confirmed,
          BookingStatus.partiallyCancelled,
        ]) {
          for (final ticketStatus in <TicketStatus>[
            TicketStatus.cancelled,
            TicketStatus.revokedExchanged,
            TicketStatus.invalidated,
            TicketStatus.expired,
            TicketStatus.used,
            TicketStatus.partiallyUsed,
          ]) {
            expect(
              MyTicketClassifier.isEligibleForActiveQr(
                ticketStatus: ticketStatus,
                bookingStatus: bookingStatus,
                hasActiveQrTokenRow: true,
                legs: <GuestTicketLegEntity>[pendingLeg],
              ),
              isFalse,
              reason:
                  '$ticketStatus under $bookingStatus must never expose active QR',
            );
          }
        }
      },
    );

    test('denies active QR when booking status itself is inactive or cancelled', () {
      for (final bookingStatus in <BookingStatus>[
        BookingStatus.pendingPayment,
        BookingStatus.paymentFailed,
        BookingStatus.paymentCancelled,
        BookingStatus.cancelled,
      ]) {
        expect(
          MyTicketClassifier.isEligibleForActiveQr(
            ticketStatus: TicketStatus.issued,
            bookingStatus: bookingStatus,
            hasActiveQrTokenRow: true,
            legs: <GuestTicketLegEntity>[pendingLeg],
          ),
          isFalse,
          reason: '$bookingStatus booking must not expose active QR',
        );
      }
    });

    test('denies active QR when all ticket legs are cancelled or invalidated', () {
      expect(
        MyTicketClassifier.isEligibleForActiveQr(
          ticketStatus: TicketStatus.issued,
          bookingStatus: BookingStatus.partiallyCancelled,
          hasActiveQrTokenRow: true,
          legs: <GuestTicketLegEntity>[cancelledLeg],
        ),
        isFalse,
      );
      expect(
        MyTicketClassifier.isEligibleForActiveQr(
          ticketStatus: TicketStatus.issued,
          bookingStatus: BookingStatus.confirmed,
          hasActiveQrTokenRow: true,
          legs: <GuestTicketLegEntity>[cancelledLeg, invalidatedLeg],
        ),
        isFalse,
      );
    });

    test('denies active QR when active QR token row is absent or revoked', () {
      expect(
        MyTicketClassifier.isEligibleForActiveQr(
          ticketStatus: TicketStatus.issued,
          bookingStatus: BookingStatus.partiallyCancelled,
          hasActiveQrTokenRow: false,
          legs: <GuestTicketLegEntity>[pendingLeg],
        ),
        isFalse,
      );
      expect(
        MyTicketClassifier.isTicketStatusEligibleForActiveQr(
          ticketStatus: TicketStatus.issued,
          bookingStatus: BookingStatus.partiallyCancelled,
          legs: <GuestTicketLegEntity>[pendingLeg],
        ),
        isTrue,
      );
    });
  });
}
