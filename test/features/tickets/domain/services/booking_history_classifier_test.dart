import 'package:flutter_test/flutter_test.dart';
import 'package:jatra_nova/features/tickets/domain/entities/booking_history_entities.dart';
import 'package:jatra_nova/features/tickets/domain/entities/guest_ticket_entities.dart';
import 'package:jatra_nova/features/tickets/domain/entities/my_ticket_entities.dart';
import 'package:jatra_nova/features/tickets/domain/entities/ticket_details_entities.dart';
import 'package:jatra_nova/features/tickets/domain/services/booking_history_classifier.dart';

void main() {
  final now = DateTime.utc(2026, 12, 16, 12, 0);
  final nowMs = now.millisecondsSinceEpoch;

  GuestTicketLegEntity makeTicketLeg({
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
      operatorName: 'Demo Operator $legOrder',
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

  BookingHistoryLegEntity makeBookingLeg({
    int legOrder = 1,
    required DateTime departureAt,
    required DateTime arrivalAt,
    List<String> seatNumbers = const <String>['A1'],
    String? transferPoint,
    int? bufferMinutes,
  }) {
    return BookingHistoryLegEntity(
      legOrder: legOrder,
      originName: legOrder == 1 ? 'Dhaka' : 'Rangpur',
      destinationName: legOrder == 1 ? 'Rangpur' : 'Bogura',
      operatorName: 'Demo Operator $legOrder',
      busName: 'Demo Bus $legOrder',
      busType: 'non_ac',
      departureAt: departureAt,
      arrivalAt: arrivalAt,
      seatNumbers: seatNumbers,
      transferPoint: transferPoint,
      bufferMinutes: bufferMinutes,
    );
  }

  MyTicketSummaryEntity makeOwnedTicket({
    String ticketNumber = 'TKT-1',
    TicketStatus ticketStatus = TicketStatus.issued,
    BookingStatus bookingStatus = BookingStatus.confirmed,
    BookingType bookingType = BookingType.direct,
    required List<GuestTicketLegEntity> legs,
  }) {
    return MyTicketSummaryEntity(
      ticketNumber: ticketNumber,
      bookingNumber: 'JN-1',
      passengerGroupIndex: 1,
      bookingType: bookingType,
      bookingStatus: bookingStatus,
      ticketStatus: ticketStatus,
      holderName: 'Rahim',
      holderMobile: '+8801712345678',
      originalTicketPriceMinor: 60000,
      issuedAt: now.subtract(const Duration(hours: 1)),
      hasActiveQr: ticketStatus == TicketStatus.issued,
      category: MyTicketCategory.upcoming,
      legs: legs,
    );
  }

  group('BookingHistoryClassifier.classify', () {
    test('classifies upcoming confirmed booking correctly', () {
      final dep = now.add(const Duration(hours: 3));
      final arr = now.add(const Duration(hours: 8));
      final ticketLeg = makeTicketLeg(departureAt: dep, arrivalAt: arr);
      final category = BookingHistoryClassifier.classify(
        bookingStatus: BookingStatus.confirmed,
        ownedTickets: <MyTicketSummaryEntity>[
          makeOwnedTicket(legs: <GuestTicketLegEntity>[ticketLeg]),
        ],
        bookingLegs: <BookingHistoryLegEntity>[
          makeBookingLeg(departureAt: dep, arrivalAt: arr),
        ],
        hasStoredCancellations: false,
        nowUtcMs: nowMs,
      );

      expect(category, BookingHistoryCategory.upcoming);
    });

    test('classifies used and fully boarded bookings as completed', () {
      final dep = now.subtract(const Duration(hours: 8));
      final arr = now.subtract(const Duration(hours: 2));
      final ticketLeg = makeTicketLeg(
        departureAt: dep,
        arrivalAt: arr,
        boardingStatus: TicketLegBoardingStatus.boarded,
      );
      final bookingLegs = <BookingHistoryLegEntity>[
        makeBookingLeg(departureAt: dep, arrivalAt: arr),
      ];

      expect(
        BookingHistoryClassifier.classify(
          bookingStatus: BookingStatus.confirmed,
          ownedTickets: <MyTicketSummaryEntity>[
            makeOwnedTicket(
              ticketStatus: TicketStatus.used,
              legs: <GuestTicketLegEntity>[ticketLeg],
            ),
          ],
          bookingLegs: bookingLegs,
          hasStoredCancellations: false,
          nowUtcMs: nowMs,
        ),
        BookingHistoryCategory.completed,
      );

      expect(
        BookingHistoryClassifier.classify(
          bookingStatus: BookingStatus.confirmed,
          ownedTickets: <MyTicketSummaryEntity>[
            makeOwnedTicket(
              ticketStatus: TicketStatus.issued,
              legs: <GuestTicketLegEntity>[ticketLeg],
            ),
          ],
          bookingLegs: bookingLegs,
          hasStoredCancellations: false,
          nowUtcMs: nowMs,
        ),
        BookingHistoryCategory.completed,
      );
    });

    test('classifies BookingStatus.cancelled as cancelled', () {
      final dep = now.add(const Duration(hours: 5));
      final arr = now.add(const Duration(hours: 9));
      final category = BookingHistoryClassifier.classify(
        bookingStatus: BookingStatus.cancelled,
        ownedTickets: <MyTicketSummaryEntity>[
          makeOwnedTicket(
            ticketStatus: TicketStatus.cancelled,
            bookingStatus: BookingStatus.cancelled,
            legs: <GuestTicketLegEntity>[
              makeTicketLeg(
                departureAt: dep,
                arrivalAt: arr,
                boardingStatus: TicketLegBoardingStatus.cancelled,
              ),
            ],
          ),
        ],
        bookingLegs: <BookingHistoryLegEntity>[
          makeBookingLeg(departureAt: dep, arrivalAt: arr),
        ],
        hasStoredCancellations: true,
        nowUtcMs: nowMs,
      );

      expect(category, BookingHistoryCategory.cancelled);
    });

    test(
      'keeps partially cancelled booking with remaining valid ticket as upcoming',
      () {
        final dep = now.add(const Duration(hours: 5));
        final arr = now.add(const Duration(hours: 9));
        final cancelledTicket = makeOwnedTicket(
          ticketNumber: 'TKT-1',
          ticketStatus: TicketStatus.cancelled,
          bookingStatus: BookingStatus.partiallyCancelled,
          legs: <GuestTicketLegEntity>[
            makeTicketLeg(
              departureAt: dep,
              arrivalAt: arr,
              boardingStatus: TicketLegBoardingStatus.cancelled,
            ),
          ],
        );
        final validRemainingTicket = makeOwnedTicket(
          ticketNumber: 'TKT-2',
          ticketStatus: TicketStatus.issued,
          bookingStatus: BookingStatus.partiallyCancelled,
          legs: <GuestTicketLegEntity>[
            makeTicketLeg(
              departureAt: dep,
              arrivalAt: arr,
              seatNumber: 'A2',
              boardingStatus: TicketLegBoardingStatus.pending,
            ),
          ],
        );

        final category = BookingHistoryClassifier.classify(
          bookingStatus: BookingStatus.partiallyCancelled,
          ownedTickets: <MyTicketSummaryEntity>[
            cancelledTicket,
            validRemainingTicket,
          ],
          bookingLegs: <BookingHistoryLegEntity>[
            makeBookingLeg(
              departureAt: dep,
              arrivalAt: arr,
              seatNumbers: const <String>['A1', 'A2'],
            ),
          ],
          hasStoredCancellations: true,
          nowUtcMs: nowMs,
        );

        expect(category, BookingHistoryCategory.upcoming);
      },
    );

    test(
      'does NOT classify connecting booking as cancelled merely because leg 1 is cancelled while leg 2 remains pending',
      () {
        final dep1 = now.add(const Duration(hours: 2));
        final arr1 = now.add(const Duration(hours: 5));
        final dep2 = now.add(const Duration(hours: 6));
        final arr2 = now.add(const Duration(hours: 9));

        final connectingTicket = makeOwnedTicket(
          bookingType: BookingType.connecting,
          bookingStatus: BookingStatus.confirmed,
          legs: <GuestTicketLegEntity>[
            makeTicketLeg(
              legOrder: 1,
              departureAt: dep1,
              arrivalAt: arr1,
              boardingStatus: TicketLegBoardingStatus.cancelled,
              transferPoint: 'Rangpur',
              bufferMinutes: 60,
            ),
            makeTicketLeg(
              legOrder: 2,
              departureAt: dep2,
              arrivalAt: arr2,
              seatNumber: 'B2',
              boardingStatus: TicketLegBoardingStatus.pending,
              transferPoint: 'Rangpur',
              bufferMinutes: 60,
            ),
          ],
        );

        final category = BookingHistoryClassifier.classify(
          bookingStatus: BookingStatus.confirmed,
          ownedTickets: <MyTicketSummaryEntity>[connectingTicket],
          bookingLegs: <BookingHistoryLegEntity>[
            makeBookingLeg(legOrder: 1, departureAt: dep1, arrivalAt: arr1),
            makeBookingLeg(
              legOrder: 2,
              departureAt: dep2,
              arrivalAt: arr2,
              seatNumbers: const <String>['B2'],
            ),
          ],
          hasStoredCancellations: false,
          nowUtcMs: nowMs,
        );

        expect(category, BookingHistoryCategory.upcoming);
      },
    );

    test(
      'does not mark pending/approved Ticket Flex request as completed exchange without persisted completed status, while revokedExchanged classifies as ticketFlex',
      () {
        final dep = now.add(const Duration(hours: 6));
        final arr = now.add(const Duration(hours: 10));
        final leg = makeTicketLeg(departureAt: dep, arrivalAt: arr);
        final bookingLegs = <BookingHistoryLegEntity>[
          makeBookingLeg(departureAt: dep, arrivalAt: arr),
        ];

        final pendingCategory = BookingHistoryClassifier.classify(
          bookingStatus: BookingStatus.confirmed,
          ownedTickets: <MyTicketSummaryEntity>[
            makeOwnedTicket(
              ticketStatus: TicketStatus.issued,
              legs: <GuestTicketLegEntity>[leg],
            ),
          ],
          bookingLegs: bookingLegs,
          ticketFlexSummary: const BookingHistoryTicketFlexSummaryEntity(
            status: TicketFlexStatus.approved,
            hasCompletedHistory: false,
            isSenderSide: true,
            isReceiverSide: false,
          ),
          hasStoredCancellations: false,
          nowUtcMs: nowMs,
        );
        expect(pendingCategory, BookingHistoryCategory.upcoming);

        final completedSenderCategory = BookingHistoryClassifier.classify(
          bookingStatus: BookingStatus.confirmed,
          ownedTickets: <MyTicketSummaryEntity>[
            makeOwnedTicket(
              ticketStatus: TicketStatus.revokedExchanged,
              legs: <GuestTicketLegEntity>[leg],
            ),
          ],
          bookingLegs: bookingLegs,
          ticketFlexSummary: const BookingHistoryTicketFlexSummaryEntity(
            status: TicketFlexStatus.completed,
            hasCompletedHistory: true,
            isSenderSide: true,
            isReceiverSide: false,
          ),
          hasStoredCancellations: false,
          nowUtcMs: nowMs,
        );
        expect(completedSenderCategory, BookingHistoryCategory.ticketFlex);
      },
    );

    test('fails closed into otherHistory for failed/cancelled payment and empty legs', () {
      expect(
        BookingHistoryClassifier.classify(
          bookingStatus: BookingStatus.paymentFailed,
          ownedTickets: const <MyTicketSummaryEntity>[],
          bookingLegs: const <BookingHistoryLegEntity>[],
          hasStoredCancellations: false,
          nowUtcMs: nowMs,
        ),
        BookingHistoryCategory.otherHistory,
      );

      expect(
        BookingHistoryClassifier.classify(
          bookingStatus: BookingStatus.confirmed,
          ownedTickets: const <MyTicketSummaryEntity>[],
          bookingLegs: const <BookingHistoryLegEntity>[],
          hasStoredCancellations: false,
          nowUtcMs: nowMs,
        ),
        BookingHistoryCategory.otherHistory,
      );
    });
  });

  group('BookingHistoryClassifier.matchesFilter and sortEntries', () {
    BookingHistoryEntryEntity makeEntry({
      required String bookingNumber,
      required BookingHistoryCategory category,
      required DateTime createdAt,
      required DateTime departureAt,
      BookingHistoryTicketFlexSummaryEntity? flex,
    }) {
      return BookingHistoryEntryEntity(
        bookingNumber: bookingNumber,
        ownedTicketCount: 1,
        bookingType: BookingType.direct,
        bookingStatus: category == BookingHistoryCategory.cancelled
            ? BookingStatus.cancelled
            : BookingStatus.confirmed,
        bookingPaymentStatus: BookingPaymentStatus.paid,
        totalAmountMinor: 50000,
        createdAt: createdAt,
        legs: <BookingHistoryLegEntity>[
          makeBookingLeg(
            departureAt: departureAt,
            arrivalAt: departureAt.add(const Duration(hours: 4)),
          ),
        ],
        category: category,
        ticketFlexSummary: flex,
      );
    }

    test('matches all 5 filters accurately including pending Ticket Flex discovery', () {
      final up = makeEntry(
        bookingNumber: 'JN-UP',
        category: BookingHistoryCategory.upcoming,
        createdAt: now,
        departureAt: now.add(const Duration(hours: 5)),
        flex: const BookingHistoryTicketFlexSummaryEntity(
          status: TicketFlexStatus.pending,
          hasCompletedHistory: false,
          isSenderSide: true,
          isReceiverSide: false,
        ),
      );
      final comp = makeEntry(
        bookingNumber: 'JN-COMP',
        category: BookingHistoryCategory.completed,
        createdAt: now.subtract(const Duration(days: 2)),
        departureAt: now.subtract(const Duration(days: 1)),
      );
      final canc = makeEntry(
        bookingNumber: 'JN-CANC',
        category: BookingHistoryCategory.cancelled,
        createdAt: now.subtract(const Duration(days: 3)),
        departureAt: now.subtract(const Duration(days: 2)),
      );
      final flex = makeEntry(
        bookingNumber: 'JN-FLEX',
        category: BookingHistoryCategory.ticketFlex,
        createdAt: now.subtract(const Duration(days: 1)),
        departureAt: now.add(const Duration(days: 1)),
        flex: const BookingHistoryTicketFlexSummaryEntity(
          status: TicketFlexStatus.completed,
          hasCompletedHistory: true,
          isSenderSide: true,
          isReceiverSide: false,
        ),
      );
      final other = makeEntry(
        bookingNumber: 'JN-OTHER',
        category: BookingHistoryCategory.otherHistory,
        createdAt: now.subtract(const Duration(days: 4)),
        departureAt: now.subtract(const Duration(days: 3)),
      );

      final allEntries = <BookingHistoryEntryEntity>[up, comp, canc, flex, other];
      expect(
        allEntries
            .where(
              (e) => BookingHistoryClassifier.matchesFilter(
                entry: e,
                filter: BookingHistoryFilter.all,
              ),
            )
            .length,
        5,
      );
      expect(
        allEntries
            .where(
              (e) => BookingHistoryClassifier.matchesFilter(
                entry: e,
                filter: BookingHistoryFilter.upcoming,
              ),
            )
            .map((e) => e.bookingNumber),
        const <String>['JN-UP'],
      );
      expect(
        allEntries
            .where(
              (e) => BookingHistoryClassifier.matchesFilter(
                entry: e,
                filter: BookingHistoryFilter.completed,
              ),
            )
            .map((e) => e.bookingNumber),
        const <String>['JN-COMP'],
      );
      expect(
        allEntries
            .where(
              (e) => BookingHistoryClassifier.matchesFilter(
                entry: e,
                filter: BookingHistoryFilter.cancelled,
              ),
            )
            .map((e) => e.bookingNumber),
        const <String>['JN-CANC'],
      );
      expect(
        allEntries
            .where(
              (e) => BookingHistoryClassifier.matchesFilter(
                entry: e,
                filter: BookingHistoryFilter.ticketFlex,
              ),
            )
            .map((e) => e.bookingNumber),
        const <String>['JN-UP', 'JN-FLEX'],
      );
    });

    test(
      'Ticket Flex filter includes approved, rejected, cancelled, and declined requests without classifying them as completed, while excluding none/null records',
      () {
        for (final status in const <TicketFlexStatus>[
          TicketFlexStatus.pending,
          TicketFlexStatus.approved,
          TicketFlexStatus.rejected,
          TicketFlexStatus.cancelled,
          TicketFlexStatus.declined,
        ]) {
          final dep = now.add(const Duration(hours: 4));
          final arr = now.add(const Duration(hours: 8));
          final flexSummary = BookingHistoryTicketFlexSummaryEntity(
            status: status,
            hasCompletedHistory: false,
            isSenderSide: true,
            isReceiverSide: false,
          );
          final category = BookingHistoryClassifier.classify(
            bookingStatus: BookingStatus.confirmed,
            ownedTickets: <MyTicketSummaryEntity>[
              makeOwnedTicket(
                ticketStatus: TicketStatus.issued,
                legs: <GuestTicketLegEntity>[
                  makeTicketLeg(departureAt: dep, arrivalAt: arr),
                ],
              ),
            ],
            bookingLegs: <BookingHistoryLegEntity>[
              makeBookingLeg(departureAt: dep, arrivalAt: arr),
            ],
            ticketFlexSummary: flexSummary,
            hasStoredCancellations: false,
            nowUtcMs: nowMs,
          );
          expect(
            category,
            BookingHistoryCategory.upcoming,
            reason: '$status must not be misclassified as completed Ticket Flex',
          );

          final entry = makeEntry(
            bookingNumber: 'JN-${status.name}',
            category: category,
            createdAt: now,
            departureAt: dep,
            flex: flexSummary,
          );
          expect(
            BookingHistoryClassifier.matchesFilter(
              entry: entry,
              filter: BookingHistoryFilter.ticketFlex,
            ),
            isTrue,
          );
          expect(
            BookingHistoryClassifier.matchesFilter(
              entry: entry,
              filter: BookingHistoryFilter.all,
            ),
            isTrue,
          );
        }

        final noneFlexEntry = makeEntry(
          bookingNumber: 'JN-NONE-FLEX',
          category: BookingHistoryCategory.upcoming,
          createdAt: now,
          departureAt: now.add(const Duration(hours: 4)),
          flex: const BookingHistoryTicketFlexSummaryEntity(
            status: TicketFlexStatus.none,
            hasCompletedHistory: false,
            isSenderSide: false,
            isReceiverSide: false,
          ),
        );
        expect(
          BookingHistoryClassifier.matchesFilter(
            entry: noneFlexEntry,
            filter: BookingHistoryFilter.ticketFlex,
          ),
          isFalse,
        );
      },
    );

    test('sorts deterministically with bookingNumber secondary key', () {
      final a = makeEntry(
        bookingNumber: 'JN-B',
        category: BookingHistoryCategory.upcoming,
        createdAt: now,
        departureAt: now.add(const Duration(hours: 2)),
      );
      final b = makeEntry(
        bookingNumber: 'JN-A',
        category: BookingHistoryCategory.upcoming,
        createdAt: now,
        departureAt: now.add(const Duration(hours: 2)),
      );
      final c = makeEntry(
        bookingNumber: 'JN-LATE',
        category: BookingHistoryCategory.upcoming,
        createdAt: now.add(const Duration(minutes: 10)),
        departureAt: now.add(const Duration(hours: 6)),
      );

      final sortedUpcoming = BookingHistoryClassifier.sortEntries(
        entries: <BookingHistoryEntryEntity>[c, a, b],
        filter: BookingHistoryFilter.upcoming,
      );
      expect(
        sortedUpcoming.map((e) => e.bookingNumber).toList(),
        const <String>['JN-A', 'JN-B', 'JN-LATE'],
      );

      final sortedAll = BookingHistoryClassifier.sortEntries(
        entries: <BookingHistoryEntryEntity>[a, b, c],
        filter: BookingHistoryFilter.all,
      );
      expect(
        sortedAll.map((e) => e.bookingNumber).toList(),
        const <String>['JN-LATE', 'JN-A', 'JN-B'],
      );
    });
  });
}
