import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/tickets/domain/entities/guest_ticket_entities.dart';
import 'package:jatra_nova/features/tickets/domain/usecases/i_lookup_guest_ticket_usecase.dart';
import 'package:jatra_nova/features/tickets/presentation/bloc/tickets_bloc.dart';
import 'package:jatra_nova/features/tickets/presentation/bloc/tickets_event.dart';
import 'package:jatra_nova/features/tickets/presentation/bloc/tickets_state.dart';
import 'package:mocktail/mocktail.dart';

class _MockLookupGuestTicketUsecase extends Mock
    implements ILookupGuestTicketUsecase {}

void main() {
  late _MockLookupGuestTicketUsecase usecase;

  final sampleTicket = GuestTicketEntity(
    ticketNumber: 'JTN-2026-0001',
    bookingNumber: 'BKG-01',
    bookingType: BookingType.direct,
    bookingStatus: BookingStatus.confirmed,
    ticketStatus: TicketStatus.issued,
    holderName: 'Tariq Mahmud',
    holderMobile: '01711223344',
    originalTicketPriceMinor: 75000,
    issuedAt: DateTime(2026, 11, 30, 10, 0),
    hasActiveQrToken: true,
    legs: <GuestTicketLegEntity>[
      GuestTicketLegEntity(
        legOrder: 1,
        busName: 'Demo Express',
        busType: 'AC',
        operatorName: 'Green Line Demo',
        originName: 'Dhaka',
        destinationName: 'Chattogram',
        boardingPoint: 'Gabtoli',
        dropOffPoint: 'Dampara',
        departureAt: DateTime(2026, 12, 1, 8, 0),
        arrivalAt: DateTime(2026, 12, 1, 14, 0),
        seatNumber: 'A1',
        boardingStatus: TicketLegBoardingStatus.pending,
      ),
    ],
  );

  setUp(() {
    usecase = _MockLookupGuestTicketUsecase();
  });

  group('TicketsBloc', () {
    test('initial state is TicketsState.initial()', () {
      final bloc = TicketsBloc(usecase);
      addTearDown(bloc.close);
      expect(bloc.state, const TicketsState.initial());
    });

    test(
      'emits [loading, found] when lookup succeeds with valid ticket',
      () async {
        when(
          () => usecase(
            ticketNumber: 'JTN-2026-0001',
            mobileNumber: '01711223344',
            languageCode: 'en',
          ),
        ).thenAnswer(
          (_) async => Right<Failure, GuestTicketLookupResult>(
            GuestTicketLookupResult.found(sampleTicket),
          ),
        );

        final bloc = TicketsBloc(usecase);
        addTearDown(bloc.close);

        bloc.add(
          const GuestTicketLookupSubmitted(
            ticketNumber: 'JTN-2026-0001',
            mobileNumber: '01711223344',
            languageCode: 'en',
          ),
        );

        await expectLater(
          bloc.stream,
          emitsInOrder(<TicketsState>[
            const TicketsState.loading(),
            TicketsState.found(sampleTicket),
          ]),
        );

        verify(
          () => usecase(
            ticketNumber: 'JTN-2026-0001',
            mobileNumber: '01711223344',
            languageCode: 'en',
          ),
        ).called(1);
      },
    );

    test('emits [loading, notFound] when ticket is not found', () async {
      when(
        () => usecase(
          ticketNumber: 'JTN-UNKNOWN',
          mobileNumber: '01711223344',
          languageCode: 'en',
        ),
      ).thenAnswer(
        (_) async => const Right<Failure, GuestTicketLookupResult>(
          GuestTicketLookupResult.notFound(),
        ),
      );

      final bloc = TicketsBloc(usecase);
      addTearDown(bloc.close);

      bloc.add(
        const GuestTicketLookupSubmitted(
          ticketNumber: 'JTN-UNKNOWN',
          mobileNumber: '01711223344',
          languageCode: 'en',
        ),
      );

      await expectLater(
        bloc.stream,
        emitsInOrder(<TicketsState>[
          const TicketsState.loading(),
          const TicketsState.notFound(),
        ]),
      );
    });

    test(
      'emits [loading, revokedExchanged] when ticket was exchanged',
      () async {
        when(
          () => usecase(
            ticketNumber: 'JTN-EXCH',
            mobileNumber: '01711223344',
            languageCode: 'en',
          ),
        ).thenAnswer(
          (_) async => const Right<Failure, GuestTicketLookupResult>(
            GuestTicketLookupResult.revokedExchanged(),
          ),
        );

        final bloc = TicketsBloc(usecase);
        addTearDown(bloc.close);

        bloc.add(
          const GuestTicketLookupSubmitted(
            ticketNumber: 'JTN-EXCH',
            mobileNumber: '01711223344',
            languageCode: 'en',
          ),
        );

        await expectLater(
          bloc.stream,
          emitsInOrder(<TicketsState>[
            const TicketsState.loading(),
            const TicketsState.revokedExchanged(),
          ]),
        );
      },
    );

    test('maps validation failures for ticket number and mobile', () async {
      when(
        () => usecase(
          ticketNumber: '',
          mobileNumber: '01711223344',
          languageCode: 'en',
        ),
      ).thenAnswer(
        (_) async => const Left<Failure, GuestTicketLookupResult>(
          Failure(type: FailureType.validation, code: 'ticket_number_required'),
        ),
      );
      when(
        () => usecase(
          ticketNumber: 'JTN-1',
          mobileNumber: '01211',
          languageCode: 'en',
        ),
      ).thenAnswer(
        (_) async => const Left<Failure, GuestTicketLookupResult>(
          Failure(type: FailureType.validation, code: 'mobile_invalid'),
        ),
      );

      final bloc = TicketsBloc(usecase);
      addTearDown(bloc.close);

      bloc.add(
        const GuestTicketLookupSubmitted(
          ticketNumber: '',
          mobileNumber: '01711223344',
          languageCode: 'en',
        ),
      );
      await expectLater(
        bloc.stream,
        emitsInOrder(<TicketsState>[
          const TicketsState.loading(),
          const TicketsState.validationError(
            ticketNumberError: TicketNumberValidationError.required,
          ),
        ]),
      );

      bloc.add(
        const GuestTicketLookupSubmitted(
          ticketNumber: 'JTN-1',
          mobileNumber: '01211',
          languageCode: 'en',
        ),
      );
      await expectLater(
        bloc.stream,
        emitsInOrder(<TicketsState>[
          const TicketsState.loading(),
          const TicketsState.validationError(
            mobileError: TicketMobileValidationError.invalid,
          ),
        ]),
      );
    });

    test(
      'emits [loading, failure] on repository/database failure and resets on GuestTicketLookupReset',
      () async {
        when(
          () => usecase(
            ticketNumber: 'JTN-1',
            mobileNumber: '01711223344',
            languageCode: 'en',
          ),
        ).thenAnswer(
          (_) async => const Left<Failure, GuestTicketLookupResult>(
            Failure(type: FailureType.database, code: 'database_error'),
          ),
        );

        final bloc = TicketsBloc(usecase);
        addTearDown(bloc.close);

        bloc.add(
          const GuestTicketLookupSubmitted(
            ticketNumber: 'JTN-1',
            mobileNumber: '01711223344',
            languageCode: 'en',
          ),
        );
        await expectLater(
          bloc.stream,
          emitsInOrder(<TicketsState>[
            const TicketsState.loading(),
            const TicketsState.failure(),
          ]),
        );

        bloc.add(const GuestTicketLookupReset());
        await expectLater(bloc.stream, emits(const TicketsState.initial()));
      },
    );

    test('prevents duplicate submissions while lookup is loading', () async {
      final completer = Completer<Either<Failure, GuestTicketLookupResult>>();
      when(
        () => usecase(
          ticketNumber: 'JTN-1',
          mobileNumber: '01711223344',
          languageCode: 'en',
        ),
      ).thenAnswer((_) => completer.future);

      final bloc = TicketsBloc(usecase);
      addTearDown(bloc.close);

      bloc.add(
        const GuestTicketLookupSubmitted(
          ticketNumber: 'JTN-1',
          mobileNumber: '01711223344',
          languageCode: 'en',
        ),
      );
      bloc.add(
        const GuestTicketLookupSubmitted(
          ticketNumber: 'JTN-1',
          mobileNumber: '01711223344',
          languageCode: 'en',
        ),
      );

      await Future<void>.delayed(Duration.zero);
      expect(bloc.state, const TicketsState.loading());

      completer.complete(
        Right<Failure, GuestTicketLookupResult>(
          GuestTicketLookupResult.found(sampleTicket),
        ),
      );
      await Future<void>.delayed(Duration.zero);

      expect(bloc.state, TicketsState.found(sampleTicket));
      verify(
        () => usecase(
          ticketNumber: 'JTN-1',
          mobileNumber: '01711223344',
          languageCode: 'en',
        ),
      ).called(1);
    });

    test(
      'refreshes found ticket on GuestTicketLocaleRefreshed only when locale changes',
      () async {
        final bnTicket = GuestTicketEntity(
          ticketNumber: sampleTicket.ticketNumber,
          bookingNumber: sampleTicket.bookingNumber,
          bookingType: sampleTicket.bookingType,
          bookingStatus: sampleTicket.bookingStatus,
          ticketStatus: sampleTicket.ticketStatus,
          holderName: sampleTicket.holderName,
          holderMobile: sampleTicket.holderMobile,
          originalTicketPriceMinor: sampleTicket.originalTicketPriceMinor,
          issuedAt: sampleTicket.issuedAt,
          hasActiveQrToken: sampleTicket.hasActiveQrToken,
          legs: <GuestTicketLegEntity>[
            GuestTicketLegEntity(
              legOrder: 1,
              busName: 'ডেমো এক্সপ্রেস',
              busType: 'ac_business',
              operatorName: 'গ্রিন লাইন ডেমো',
              originName: 'ঢাকা',
              destinationName: 'চট্টগ্রাম',
              boardingPoint: 'গাবতলী',
              dropOffPoint: 'দামপাড়া',
              departureAt: sampleTicket.legs.first.departureAt,
              arrivalAt: sampleTicket.legs.first.arrivalAt,
              seatNumber: 'A1',
              boardingStatus: TicketLegBoardingStatus.pending,
            ),
          ],
        );

        when(
          () => usecase(
            ticketNumber: 'JTN-2026-0001',
            mobileNumber: '01711223344',
            languageCode: 'en',
          ),
        ).thenAnswer(
          (_) async => Right<Failure, GuestTicketLookupResult>(
            GuestTicketLookupResult.found(sampleTicket),
          ),
        );
        when(
          () => usecase(
            ticketNumber: 'JTN-2026-0001',
            mobileNumber: '01711223344',
            languageCode: 'bn',
          ),
        ).thenAnswer(
          (_) async => Right<Failure, GuestTicketLookupResult>(
            GuestTicketLookupResult.found(bnTicket),
          ),
        );

        final bloc = TicketsBloc(usecase);
        addTearDown(bloc.close);

        // No-op when initial (no lookup yet).
        bloc.add(const GuestTicketLocaleRefreshed('bn'));
        await Future<void>.delayed(Duration.zero);
        verifyNever(
          () => usecase(
            ticketNumber: any(named: 'ticketNumber'),
            mobileNumber: any(named: 'mobileNumber'),
            languageCode: any(named: 'languageCode'),
          ),
        );

        bloc.add(
          const GuestTicketLookupSubmitted(
            ticketNumber: 'JTN-2026-0001',
            mobileNumber: '01711223344',
            languageCode: 'en',
          ),
        );
        await expectLater(
          bloc.stream,
          emitsInOrder(<TicketsState>[
            const TicketsState.loading(),
            TicketsState.found(sampleTicket),
          ]),
        );

        // Same language refresh is a no-op.
        bloc.add(const GuestTicketLocaleRefreshed('en'));
        await Future<void>.delayed(Duration.zero);
        verify(
          () => usecase(
            ticketNumber: 'JTN-2026-0001',
            mobileNumber: '01711223344',
            languageCode: 'en',
          ),
        ).called(1);

        // Switching to Bangla refreshes once and preserves coordinates.
        bloc.add(const GuestTicketLocaleRefreshed('bn'));
        await expectLater(
          bloc.stream,
          emitsInOrder(<TicketsState>[
            const TicketsState.loading(),
            TicketsState.found(bnTicket),
          ]),
        );
        verify(
          () => usecase(
            ticketNumber: 'JTN-2026-0001',
            mobileNumber: '01711223344',
            languageCode: 'bn',
          ),
        ).called(1);
      },
    );
  });
}
