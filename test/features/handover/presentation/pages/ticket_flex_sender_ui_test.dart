import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:jatra_nova/core/di/injection.dart';
import 'package:jatra_nova/core/theme/app_theme.dart';
import 'package:jatra_nova/core/utils/session_bloc.dart';
import 'package:jatra_nova/core/utils/session_state.dart';
import 'package:jatra_nova/features/handover/domain/entities/ticket_flex_entities.dart';
import 'package:jatra_nova/features/handover/domain/entities/ticket_flex_route_args.dart';
import 'package:jatra_nova/features/handover/domain/services/handover_calculator.dart';
import 'package:jatra_nova/features/handover/domain/services/ticket_flex_eligibility_validator.dart';
import 'package:jatra_nova/features/handover/presentation/bloc/ticket_flex_receiver_bloc.dart';
import 'package:jatra_nova/features/handover/presentation/bloc/ticket_flex_receiver_event.dart';
import 'package:jatra_nova/features/handover/presentation/bloc/ticket_flex_receiver_state.dart';
import 'package:jatra_nova/features/handover/presentation/bloc/ticket_flex_sender_bloc.dart';
import 'package:jatra_nova/features/handover/presentation/bloc/ticket_flex_sender_event.dart';
import 'package:jatra_nova/features/handover/presentation/bloc/ticket_flex_sender_state.dart';
import 'package:jatra_nova/features/handover/presentation/pages/ticket_flex_create_page.dart';
import 'package:jatra_nova/features/handover/presentation/pages/ticket_flex_hub_page.dart';
import 'package:jatra_nova/features/tickets/domain/entities/guest_ticket_entities.dart';
import 'package:jatra_nova/features/tickets/domain/entities/ticket_details_entities.dart';
import 'package:jatra_nova/features/tickets/presentation/bloc/ticket_details_bloc.dart';
import 'package:jatra_nova/features/tickets/presentation/bloc/ticket_details_pdf_bloc.dart';
import 'package:jatra_nova/features/tickets/presentation/bloc/ticket_details_pdf_state.dart';
import 'package:jatra_nova/features/tickets/presentation/bloc/ticket_details_state.dart';
import 'package:jatra_nova/features/tickets/presentation/pages/ticket_details_page.dart';
import 'package:jatra_nova/l10n/app_localizations.dart';
import 'package:mocktail/mocktail.dart';

class _MockTicketFlexSenderBloc extends Mock implements TicketFlexSenderBloc {}

class _MockTicketFlexReceiverBloc extends Mock
    implements TicketFlexReceiverBloc {}

class _MockTicketDetailsBloc extends Mock implements TicketDetailsBloc {}

class _MockTicketDetailsPdfBloc extends Mock implements TicketDetailsPdfBloc {}

class _MockSessionBloc extends Mock implements SessionBloc {}

TicketFlexEligibilityEntity _makeEligibility({
  String ticketNumber = 'TKT-FLEX-1',
  bool isEligible = true,
  TicketFlexIneligibilityReason? reason,
  TicketFlexStatus? activeStatus,
}) {
  return TicketFlexEligibilityEntity(
    ticketNumber: ticketNumber,
    bookingNumber: 'BK-FLEX-1',
    bookingType: BookingType.direct,
    ticketStatus: TicketStatus.issued,
    bookingStatus: BookingStatus.confirmed,
    isEligible: isEligible,
    originalTicketPriceMinor: 100000,
    operatorName: 'Green Line',
    busName: 'GL Business',
    originName: 'Dhaka',
    destinationName: 'Rajshahi',
    seatNumber: 'A1',
    departureAt: DateTime.utc(2026, 12, 22, 10),
    exchangeCutoffMinutes: 120,
    cutoffDeadlineAt: DateTime.utc(2026, 12, 22, 8),
    revenueSplitPreview: const TicketFlexRevenueSplit(
      originalTicketPriceMinor: 100000,
      operatorShareMinor: 30000,
      exchangerShareMinor: 50000,
      platformShareMinor: 20000,
    ),
    ineligibilityReason: reason,
    activeRequestStatus: activeStatus,
  );
}

SenderTicketFlexRequestEntity _makeSenderRequest({
  String requestId = 'req-s-1',
  TicketFlexStatus status = TicketFlexStatus.pending,
}) {
  return SenderTicketFlexRequestEntity(
    requestId: requestId,
    originalTicketNumber: 'TKT-FLEX-1',
    bookingNumber: 'BK-FLEX-1',
    receiverNameSnapshot: 'Karim Ahmed',
    receiverMobileSnapshot: '+8801722222222',
    optionalMessage: 'Travel safely',
    status: status,
    createdAt: DateTime.utc(2026, 12, 16, 10),
    updatedAt: DateTime.utc(2026, 12, 16, 10),
    operatorName: 'Green Line',
    busName: 'GL Business',
    originName: 'Dhaka',
    destinationName: 'Rajshahi',
    seatNumber: 'A1',
    departureAt: DateTime.utc(2026, 12, 22, 10),
    originalTicketPriceMinor: 100000,
    completedSplit: status == TicketFlexStatus.completed
        ? const TicketFlexRevenueSplit(
            originalTicketPriceMinor: 100000,
            operatorShareMinor: 30000,
            exchangerShareMinor: 50000,
            platformShareMinor: 20000,
          )
        : null,
  );
}

Widget _wrapTestApp({
  required Widget child,
  Locale locale = const Locale('en'),
  ThemeMode themeMode = ThemeMode.light,
}) {
  final router = GoRouter(
    initialLocation: '/root',
    routes: <RouteBase>[
      GoRoute(path: '/root', builder: (_, _) => child),
      GoRoute(
        path: '/exchange',
        builder: (_, _) => const Scaffold(body: Text('Hub Destination')),
      ),
      GoRoute(
        path: '/login',
        builder: (_, _) => const Scaffold(body: Text('Login Destination')),
      ),
    ],
  );

  return ScreenUtilInit(
    designSize: const Size(375, 812),
    builder: (_, _) => MaterialApp.router(
      locale: locale,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: themeMode,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      routerConfig: router,
    ),
  );
}

void main() {
  setUpAll(() {
    registerFallbackValue(const TicketFlexSenderReset());
    registerFallbackValue(const TicketFlexReceiverReset());
  });

  testWidgets(
    'TicketFlexCreatePage validates form inputs, 250-char limit, confirmation dialog, and duplicate submission prevention',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1125, 2436);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final senderBloc = _MockTicketFlexSenderBloc();
      final controller = StreamController<TicketFlexSenderState>.broadcast();
      final loadedState = TicketFlexSenderState(
        status: TicketFlexSenderStatus.loaded,
        activeTicketNumber: 'TKT-FLEX-1',
        eligibility: _makeEligibility(),
      );
      when(() => senderBloc.stream).thenAnswer((_) => controller.stream);
      when(() => senderBloc.state).thenReturn(loadedState);
      when(() => senderBloc.close()).thenAnswer((_) async {});

      await tester.pumpWidget(
        _wrapTestApp(
          child: TicketFlexCreatePage(
            args: const TicketFlexCreateArgs(ticketNumber: 'TKT-FLEX-1'),
            senderBloc: senderBloc,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('ticket_flex_create_ticket_card')),
        findsOneWidget,
      );
      expect(find.textContaining('Demo Revenue Split'), findsOneWidget);

      // Empty submission triggers validation errors and never opens dialog
      await tester.ensureVisible(
        find.byKey(const Key('ticket_flex_submit_button')),
      );
      await tester.tap(find.byKey(const Key('ticket_flex_submit_button')));
      await tester.pumpAndSettle();
      expect(find.text('Receiver full name is required.'), findsOneWidget);
      verifyNever(
        () => senderBloc.add(any(that: isA<TicketFlexSenderCreateSubmitted>())),
      );

      // Invalid BD mobile + >250 char message validation
      await tester.enterText(
        find.byKey(const Key('ticket_flex_receiver_name_field')),
        'Karim Ahmed',
      );
      await tester.enterText(
        find.byKey(const Key('ticket_flex_receiver_mobile_field')),
        '12345',
      );
      await tester.enterText(
        find.byKey(const Key('ticket_flex_optional_message_field')),
        'A' * 251,
      );
      await tester.ensureVisible(
        find.byKey(const Key('ticket_flex_submit_button')),
      );
      await tester.tap(find.byKey(const Key('ticket_flex_submit_button')));
      await tester.pumpAndSettle();
      expect(
        find.text('Optional message cannot exceed 250 characters.'),
        findsOneWidget,
      );

      // Valid inputs -> opens ConfirmationDialog -> confirms -> dispatches once
      await tester.enterText(
        find.byKey(const Key('ticket_flex_receiver_mobile_field')),
        '01722222222',
      );
      await tester.enterText(
        find.byKey(const Key('ticket_flex_optional_message_field')),
        'Enjoy the trip',
      );
      await tester.ensureVisible(
        find.byKey(const Key('ticket_flex_submit_button')),
      );
      await tester.tap(find.byKey(const Key('ticket_flex_submit_button')));
      await tester.pumpAndSettle();

      expect(find.text('Submit Ticket Flex Request?'), findsOneWidget);
      await tester.tap(find.text('Send Ticket Flex Request').last);
      await tester.pumpAndSettle();

      verify(
        () => senderBloc.add(
          const TicketFlexSenderCreateSubmitted(
            ticketNumber: 'TKT-FLEX-1',
            receiverFullName: 'Karim Ahmed',
            receiverMobile: '01722222222',
            optionalMessage: 'Enjoy the trip',
            languageCode: 'en',
          ),
        ),
      ).called(1);

      // Busy creating state disables button
      final submittingState = loadedState.copyWith(
        status: TicketFlexSenderStatus.submittingCreate,
        isCreating: true,
      );
      when(() => senderBloc.state).thenReturn(submittingState);
      controller.add(submittingState);
      await tester.pump();
      await tester.pump();
      final button = tester.widget<ElevatedButton>(
        find.descendant(
          of: find.byKey(const Key('ticket_flex_submit_button')),
          matching: find.byType(ElevatedButton),
        ),
      );
      expect(button.onPressed, isNull);

      await controller.close();
    },
  );

  testWidgets(
    'TicketFlexHubPage Outgoing tab cancels active request via ConfirmationDialog and enforces D7A sender privacy on completed split',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(960, 1920);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final senderBloc = _MockTicketFlexSenderBloc();
      final receiverBloc = _MockTicketFlexReceiverBloc();
      final senderState = TicketFlexSenderState(
        status: TicketFlexSenderStatus.loaded,
        requests: <SenderTicketFlexRequestEntity>[
          _makeSenderRequest(
            requestId: 'req-pend',
            status: TicketFlexStatus.pending,
          ),
          _makeSenderRequest(
            requestId: 'req-done',
            status: TicketFlexStatus.completed,
          ),
        ],
      );
      const receiverState = TicketFlexReceiverState(
        status: TicketFlexReceiverStatus.empty,
      );
      when(
        () => senderBloc.stream,
      ).thenAnswer((_) => const Stream<TicketFlexSenderState>.empty());
      when(() => senderBloc.state).thenReturn(senderState);
      when(() => senderBloc.close()).thenAnswer((_) async {});
      when(
        () => receiverBloc.stream,
      ).thenAnswer((_) => const Stream<TicketFlexReceiverState>.empty());
      when(() => receiverBloc.state).thenReturn(receiverState);
      when(() => receiverBloc.close()).thenAnswer((_) async {});

      await tester.pumpWidget(
        _wrapTestApp(
          themeMode: ThemeMode.dark,
          locale: const Locale('bn'),
          child: TicketFlexHubPage(
            args: const TicketFlexHubArgs(
              initialTab: TicketFlexHubTab.outgoing,
            ),
            senderBloc: senderBloc,
            receiverBloc: receiverBloc,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('ticket_flex_outgoing_card_req-pend')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('ticket_flex_cancel_request_req-pend')),
        findsOneWidget,
      );
      // D7A: no replacement ticket number/QR shown to sender
      expect(find.textContaining('Replacement Ticket Number'), findsNothing);
      expect(tester.takeException(), isNull);

      await tester.scrollUntilVisible(
        find.byKey(const Key('ticket_flex_outgoing_card_req-done')),
        200.0,
        scrollable: find.byType(Scrollable),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('ticket_flex_outgoing_card_req-done')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('ticket_flex_cancel_request_req-done')),
        findsNothing,
      );
      expect(find.textContaining('Replacement Ticket Number'), findsNothing);

      await tester.scrollUntilVisible(
        find.byKey(const Key('ticket_flex_cancel_request_req-pend')),
        -200.0,
        scrollable: find.byType(Scrollable),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const Key('ticket_flex_cancel_request_req-pend')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('অনুরোধ বাতিল করুন').last);
      await tester.pumpAndSettle();

      verify(
        () => senderBloc.add(
          const TicketFlexSenderCancelSubmitted(
            requestId: 'req-pend',
            languageCode: 'bn',
          ),
        ),
      ).called(1);
    },
  );

  testWidgets(
    'TicketDetailsPage displays Start Ticket Flex CTA only when BLoC eligibility permits and hides for connecting/transferred',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1125, 2436);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final detailsBloc = _MockTicketDetailsBloc();
      final pdfBloc = _MockTicketDetailsPdfBloc();
      final sessionBloc = _MockSessionBloc();
      const authSession = SessionState.authenticated(
        userId: 'user_rahim',
        isPersistent: true,
      );
      when(
        () => sessionBloc.stream,
      ).thenAnswer((_) => const Stream<SessionState>.empty());
      when(() => sessionBloc.state).thenReturn(authSession);
      when(() => pdfBloc.state).thenReturn(const TicketDetailsPdfState());
      when(
        () => pdfBloc.stream,
      ).thenAnswer((_) => const Stream<TicketDetailsPdfState>.empty());

      final now = DateTime.utc(2026, 12, 22, 10);
      final eligibleDetails = TicketDetailsEntity(
        ticketNumber: 'TKT-FLEX-1',
        bookingNumber: 'BK-FLEX-1',
        passengerGroupIndex: 1,
        ticketStatus: TicketStatus.issued,
        bookingStatus: BookingStatus.confirmed,
        bookingType: BookingType.direct,
        bookingPaymentStatus: BookingPaymentStatus.paid,
        originalTicketPriceMinor: 100000,
        bookingTotalAmountMinor: 100000,
        issuedAt: now,
        bookingCreatedAt: now,
        holderName: 'Rahim',
        holderMobile: '01711111111',
        legs: <GuestTicketLegEntity>[
          GuestTicketLegEntity(
            legOrder: 1,
            busName: 'GL Business',
            busType: 'ac_business',
            operatorName: 'Green Line',
            originName: 'Dhaka',
            destinationName: 'Rajshahi',
            boardingPoint: 'Gabtoli',
            dropOffPoint: 'Rajshahi',
            departureAt: now,
            arrivalAt: now.add(const Duration(hours: 6)),
            seatNumber: 'A1',
            boardingStatus: TicketLegBoardingStatus.pending,
          ),
        ],
        hasActiveQr: true,
        canOpenETicket: true,
        canExportPdf: true,
      );

      final controller = StreamController<TicketDetailsState>.broadcast();
      final eligibleState = TicketDetailsState(
        status: TicketDetailsStatus.loaded,
        ticketNumber: 'TKT-FLEX-1',
        details: eligibleDetails,
        ticketFlexEligibility: _makeEligibility(isEligible: true),
      );
      when(() => detailsBloc.stream).thenAnswer((_) => controller.stream);
      when(() => detailsBloc.state).thenReturn(eligibleState);
      when(() => detailsBloc.close()).thenAnswer((_) async {});
      when(() => pdfBloc.close()).thenAnswer((_) async {});

      await getIt.reset();
      getIt.registerSingleton<SessionBloc>(sessionBloc);
      getIt.registerFactory<TicketDetailsBloc>(() => detailsBloc);
      getIt.registerFactory<TicketDetailsPdfBloc>(() => pdfBloc);
      addTearDown(getIt.reset);

      await tester.pumpWidget(
        BlocProvider<SessionBloc>.value(
          value: sessionBloc,
          child: _wrapTestApp(
            child: const TicketDetailsPage(
              args: TicketDetailsArgs(ticketNumber: 'TKT-FLEX-1'),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('ticket_details_start_ticket_flex_button')),
        findsOneWidget,
      );

      // Connecting journey or ineligible -> CTA hidden
      final ineligibleState = TicketDetailsState(
        status: TicketDetailsStatus.loaded,
        ticketNumber: 'TKT-FLEX-1',
        details: eligibleDetails,
        ticketFlexEligibility: _makeEligibility(
          isEligible: false,
          reason: TicketFlexIneligibilityReason.cutoffPassed,
        ),
      );
      when(() => detailsBloc.state).thenReturn(ineligibleState);
      controller.add(ineligibleState);
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('ticket_details_start_ticket_flex_button')),
        findsNothing,
      );
      await controller.close();
    },
  );
}
