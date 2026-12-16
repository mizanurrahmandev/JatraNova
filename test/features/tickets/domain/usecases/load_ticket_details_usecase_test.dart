import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/core/utils/session_bloc.dart';
import 'package:jatra_nova/core/utils/session_state.dart';
import 'package:jatra_nova/features/tickets/domain/entities/guest_ticket_entities.dart';
import 'package:jatra_nova/features/tickets/domain/entities/ticket_details_entities.dart';
import 'package:jatra_nova/features/tickets/domain/repositories/i_tickets_repository.dart';
import 'package:jatra_nova/features/tickets/domain/usecases/load_ticket_details_usecase_impl.dart';
import 'package:mocktail/mocktail.dart';

class _MockTicketsRepository extends Mock implements ITicketsRepository {}

class _MockSessionBloc extends Mock implements SessionBloc {}

void main() {
  late _MockTicketsRepository repository;
  late _MockSessionBloc sessionBloc;
  late LoadTicketDetailsUsecaseImpl usecase;

  setUp(() {
    repository = _MockTicketsRepository();
    sessionBloc = _MockSessionBloc();
    usecase = LoadTicketDetailsUsecaseImpl(repository, sessionBloc);
  });

  group('LoadTicketDetailsUsecaseImpl', () {
    test('rejects blank ticketNumber with validation failure before reading repository', () async {
      when(() => sessionBloc.state).thenReturn(
        const SessionState.authenticated(userId: 'user_a', isPersistent: false),
      );

      final result = await usecase(
        ticketNumber: '   ',
        languageCode: 'en',
      );

      expect(
        result.fold((f) => (f.type, f.code), (_) => null),
        (FailureType.validation, 'ticket_number_required'),
      );
      verifyNoMoreInteractions(repository);
    });

    test('resolves authenticated userId strictly from SessionBloc.state and ignores guestMobile', () async {
      when(() => sessionBloc.state).thenReturn(
        const SessionState.authenticated(
          userId: '  user_a  ',
          isPersistent: true,
        ),
      );
      when(
        () => repository.loadAuthenticatedTicketDetails(
          authenticatedUserId: 'user_a',
          ticketNumber: 'TKT-2026-100',
          languageCode: 'bn',
        ),
      ).thenAnswer(
        (_) async => const Right<Failure, TicketDetailsLoadResult>(
          TicketDetailsLoadResult.notFound(),
        ),
      );

      final result = await usecase(
        ticketNumber: '  TKT-2026-100  ',
        guestMobile: '01711000001',
        languageCode: 'bn',
      );

      expect(
        result.getOrElse(() => throw StateError('Expected Right')),
        const TicketDetailsLoadResult.notFound(),
      );
      verify(
        () => repository.loadAuthenticatedTicketDetails(
          authenticatedUserId: 'user_a',
          ticketNumber: 'TKT-2026-100',
          languageCode: 'bn',
        ),
      ).called(1);
      verifyNoMoreInteractions(repository);
    });

    test('fails closed with unauthorized when unauthenticated and guestMobile is omitted', () async {
      when(() => sessionBloc.state).thenReturn(const SessionState.guest());

      final result = await usecase(
        ticketNumber: 'TKT-2026-100',
        languageCode: 'en',
      );

      expect(
        result.fold((f) => (f.type, f.code), (_) => null),
        (FailureType.unauthorized, 'auth_required'),
      );
      verifyNoMoreInteractions(repository);
    });

    test('fails closed with unauthorized when authenticated session has blank userId and no guestMobile', () async {
      when(() => sessionBloc.state).thenReturn(
        const SessionState.authenticated(userId: '   ', isPersistent: false),
      );

      final result = await usecase(
        ticketNumber: 'TKT-2026-100',
        languageCode: 'en',
      );

      expect(
        result.fold((f) => (f.type, f.code), (_) => null),
        (FailureType.unauthorized, 'auth_required'),
      );
      verifyNoMoreInteractions(repository);
    });

    test('validates and canonicalizes Bangladesh mobile for guest Ticket Details lookup', () async {
      when(() => sessionBloc.state).thenReturn(const SessionState.guest());
      when(
        () => repository.loadGuestTicketDetails(
          ticketNumber: 'TKT-GUEST-1',
          mobileNumber: '01711223344',
          languageCode: 'en',
        ),
      ).thenAnswer(
        (_) async => Right<Failure, TicketDetailsLoadResult>(
          TicketDetailsLoadResult.found(
            TicketDetailsEntity(
              ticketNumber: 'TKT-GUEST-1',
              bookingNumber: 'JN-G-1',
              passengerGroupIndex: 1,
              ticketStatus: TicketStatus.issued,
              bookingStatus: BookingStatus.confirmed,
              bookingType: BookingType.direct,
              bookingPaymentStatus: BookingPaymentStatus.paid,
              originalTicketPriceMinor: 75000,
              bookingTotalAmountMinor: 75000,
              issuedAt: DateTime.utc(2026, 12, 16),
              bookingCreatedAt: DateTime.utc(2026, 12, 16),
              holderName: 'Guest',
              holderMobile: '01711223344',
              legs: const <GuestTicketLegEntity>[],
              hasActiveQr: false,
              canOpenETicket: true,
              canExportPdf: true,
            ),
          ),
        ),
      );

      final emptyMob = await usecase(
        ticketNumber: 'TKT-GUEST-1',
        guestMobile: '  ',
        languageCode: 'en',
      );
      expect(
        emptyMob.fold((f) => (f.type, f.code), (_) => null),
        (FailureType.validation, 'mobile_required'),
      );

      final badMob = await usecase(
        ticketNumber: 'TKT-GUEST-1',
        guestMobile: '012000',
        languageCode: 'en',
      );
      expect(
        badMob.fold((f) => (f.type, f.code), (_) => null),
        (FailureType.validation, 'mobile_invalid'),
      );

      final okRes = await usecase(
        ticketNumber: '  TKT-GUEST-1  ',
        guestMobile: '+8801711223344',
        languageCode: 'en',
      );
      expect(
        okRes.getOrElse(() => throw StateError('Expected Right')).status,
        TicketDetailsLoadStatus.found,
      );
      verify(
        () => repository.loadGuestTicketDetails(
          ticketNumber: 'TKT-GUEST-1',
          mobileNumber: '01711223344',
          languageCode: 'en',
        ),
      ).called(1);
    });
  });
}
