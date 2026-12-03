import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/tickets/domain/entities/guest_ticket_entities.dart';
import 'package:jatra_nova/features/tickets/domain/repositories/i_tickets_repository.dart';
import 'package:jatra_nova/features/tickets/domain/usecases/lookup_guest_ticket_usecase_impl.dart';
import 'package:mocktail/mocktail.dart';

class _MockTicketsRepository extends Mock implements ITicketsRepository {}

void main() {
  late _MockTicketsRepository repository;
  late LookupGuestTicketUsecaseImpl usecase;

  final sampleTicket = GuestTicketEntity(
    ticketNumber: 'JTN-9A8B7C',
    bookingNumber: 'BKG-112233',
    bookingType: BookingType.direct,
    bookingStatus: BookingStatus.confirmed,
    ticketStatus: TicketStatus.issued,
    holderName: 'Guest Passenger',
    holderMobile: '01711000001',
    originalTicketPriceMinor: 85000,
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
    repository = _MockTicketsRepository();
    usecase = LookupGuestTicketUsecaseImpl(repository);
  });

  group('LookupGuestTicketUsecaseImpl', () {
    test(
      'trims ticketNumber, normalizes +880 mobile, and returns found result',
      () async {
        when(
          () => repository.lookupGuestTicket(
            ticketNumber: 'JTN-9A8B7C',
            mobileNumber: '01711000001',
            languageCode: 'en',
          ),
        ).thenAnswer(
          (_) async => Right<Failure, GuestTicketLookupResult>(
            GuestTicketLookupResult.found(sampleTicket),
          ),
        );

        final result = await usecase(
          ticketNumber: '  JTN-9A8B7C  ',
          mobileNumber: '  +8801711000001 ',
          languageCode: 'en',
        );

        expect(
          result,
          Right<Failure, GuestTicketLookupResult>(
            GuestTicketLookupResult.found(sampleTicket),
          ),
        );
        verify(
          () => repository.lookupGuestTicket(
            ticketNumber: 'JTN-9A8B7C',
            mobileNumber: '01711000001',
            languageCode: 'en',
          ),
        ).called(1);
      },
    );

    test('forwards notFound and revokedExchanged results cleanly', () async {
      when(
        () => repository.lookupGuestTicket(
          ticketNumber: 'JTN-MISSING',
          mobileNumber: '01711000001',
          languageCode: 'en',
        ),
      ).thenAnswer(
        (_) async => const Right<Failure, GuestTicketLookupResult>(
          GuestTicketLookupResult.notFound(),
        ),
      );

      final notFoundResult = await usecase(
        ticketNumber: 'JTN-MISSING',
        mobileNumber: '8801711000001',
        languageCode: 'en',
      );
      expect(
        notFoundResult.fold((_) => null, (r) => r.status),
        GuestTicketLookupStatus.notFound,
      );

      when(
        () => repository.lookupGuestTicket(
          ticketNumber: 'JTN-EXCHANGED',
          mobileNumber: '01711000001',
          languageCode: 'en',
        ),
      ).thenAnswer(
        (_) async => const Right<Failure, GuestTicketLookupResult>(
          GuestTicketLookupResult.revokedExchanged(),
        ),
      );

      final revokedResult = await usecase(
        ticketNumber: 'JTN-EXCHANGED',
        mobileNumber: '01711000001',
        languageCode: 'en',
      );
      expect(
        revokedResult.fold((_) => null, (r) => r.status),
        GuestTicketLookupStatus.revokedExchanged,
      );
      expect(revokedResult.fold((_) => null, (r) => r.ticket), isNull);
    });

    test(
      'rejects empty ticketNumber or invalid mobile without calling repository',
      () async {
        final emptyTicket = await usecase(
          ticketNumber: '   ',
          mobileNumber: '01711000001',
          languageCode: 'en',
        );
        expect(
          emptyTicket.fold((f) => f.type, (_) => null),
          FailureType.validation,
        );

        final emptyMobile = await usecase(
          ticketNumber: 'JTN-9A8B7C',
          mobileNumber: '  ',
          languageCode: 'en',
        );
        expect(
          emptyMobile.fold((f) => f.type, (_) => null),
          FailureType.validation,
        );

        final invalidMobile = await usecase(
          ticketNumber: 'JTN-9A8B7C',
          mobileNumber: '01211000001',
          languageCode: 'en',
        );
        expect(
          invalidMobile.fold((f) => f.type, (_) => null),
          FailureType.validation,
        );

        verifyNever(
          () => repository.lookupGuestTicket(
            ticketNumber: any(named: 'ticketNumber'),
            mobileNumber: any(named: 'mobileNumber'),
            languageCode: any(named: 'languageCode'),
          ),
        );
      },
    );
  });
}
