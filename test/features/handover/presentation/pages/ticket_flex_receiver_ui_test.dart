import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:jatra_nova/core/route/route_config.dart';
import 'package:jatra_nova/core/theme/app_theme.dart';
import 'package:jatra_nova/features/handover/domain/entities/ticket_flex_entities.dart';
import 'package:jatra_nova/features/handover/domain/services/handover_calculator.dart';
import 'package:jatra_nova/features/handover/presentation/bloc/ticket_flex_receiver_bloc.dart';
import 'package:jatra_nova/features/handover/presentation/bloc/ticket_flex_receiver_event.dart';
import 'package:jatra_nova/features/handover/presentation/bloc/ticket_flex_receiver_state.dart';
import 'package:jatra_nova/features/handover/presentation/pages/ticket_flex_incoming_page.dart';
import 'package:jatra_nova/features/tickets/domain/entities/ticket_details_entities.dart';
import 'package:jatra_nova/l10n/app_localizations.dart';
import 'package:mocktail/mocktail.dart';

class _MockTicketFlexReceiverBloc extends Mock
    implements TicketFlexReceiverBloc {}

ReceiverTicketFlexRequestEntity _incomingReq({
  String requestId = 'req-inc-1',
  TicketFlexStatus status = TicketFlexStatus.approved,
  String? replacementTicketNumber,
}) {
  return ReceiverTicketFlexRequestEntity(
    requestId: requestId,
    senderDisplayName: 'Rahim Mia',
    optionalMessage: 'Please take this seat',
    status: status,
    createdAt: DateTime.utc(2026, 12, 16, 8),
    updatedAt: DateTime.utc(2026, 12, 16, 9),
    operatorName: 'Green Line',
    busName: 'GL Coach',
    originName: 'Dhaka',
    destinationName: 'Rajshahi',
    seatNumber: 'B2',
    departureAt: DateTime.utc(2026, 12, 22, 10),
    arrivalAt: DateTime.utc(2026, 12, 22, 16),
    originalTicketPriceMinor: 120000,
    revenueSplitPreview: const TicketFlexRevenueSplit(
      originalTicketPriceMinor: 120000,
      operatorShareMinor: 36000,
      exchangerShareMinor: 60000,
      platformShareMinor: 24000,
    ),
    replacementTicketNumber: replacementTicketNumber,
  );
}

Widget _wrapRouterApp({
  required Widget child,
  required List<String> navigatedPaths,
  ThemeMode themeMode = ThemeMode.light,
  Locale locale = const Locale('en'),
}) {
  final router = GoRouter(
    initialLocation: RoutePath.ticketFlexIncoming,
    routes: <RouteBase>[
      GoRoute(path: RoutePath.ticketFlexIncoming, builder: (_, _) => child),
      GoRoute(
        path: RoutePath.ticketDetails,
        builder: (_, state) {
          final args = state.extra as TicketDetailsArgs?;
          navigatedPaths.add(
            '${RoutePath.ticketDetails}:${args?.ticketNumber}',
          );
          return Scaffold(body: Text('Details:${args?.ticketNumber}'));
        },
      ),
      GoRoute(
        path: RoutePath.myTickets,
        builder: (_, _) {
          navigatedPaths.add(RoutePath.myTickets);
          return const Scaffold(body: Text('My Tickets Destination'));
        },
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
    registerFallbackValue(const TicketFlexReceiverReset());
  });

  testWidgets(
    'TicketFlexIncomingPage confirms accept/decline, guards concurrent actions, shows receiver-only replacement ticket & navigates cleanly',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1125, 2436);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final receiverBloc = _MockTicketFlexReceiverBloc();
      final controller = StreamController<TicketFlexReceiverState>.broadcast();
      final initial = TicketFlexReceiverState(
        status: TicketFlexReceiverStatus.loaded,
        requests: <ReceiverTicketFlexRequestEntity>[_incomingReq()],
      );
      when(() => receiverBloc.stream).thenAnswer((_) => controller.stream);
      when(() => receiverBloc.state).thenReturn(initial);
      when(() => receiverBloc.close()).thenAnswer((_) async {});

      final navigated = <String>[];
      await tester.pumpWidget(
        _wrapRouterApp(
          navigatedPaths: navigated,
          child: TicketFlexIncomingPage(receiverBloc: receiverBloc),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('ticket_flex_incoming_card_req-inc-1')),
        findsOneWidget,
      );
      expect(find.text('Rahim Mia'), findsOneWidget);
      // Strict receiver privacy: no sender payment method or booking total shown
      expect(find.textContaining('Mobile Banking'), findsNothing);
      expect(find.textContaining('token_hash'), findsNothing);

      // Accept opens ConfirmationDialog and dispatches accept
      await tester.tap(find.byKey(const Key('ticket_flex_accept_req-inc-1')));
      await tester.pumpAndSettle();
      expect(find.text('Accept Ticket Flex?'), findsOneWidget);
      await tester.tap(find.text('Accept Ticket').last);
      await tester.pumpAndSettle();

      verify(
        () => receiverBloc.add(
          const TicketFlexReceiverAcceptSubmitted(
            requestId: 'req-inc-1',
            languageCode: 'en',
          ),
        ),
      ).called(1);

      // While mutating, both Accept and Decline buttons are disabled
      final mutatingState = initial.copyWith(
        status: TicketFlexReceiverStatus.submittingAccept,
        activeMutatingRequestIds: const <String>{'req-inc-1'},
      );
      when(() => receiverBloc.state).thenReturn(mutatingState);
      controller.add(mutatingState);
      await tester.pump();
      await tester.pump();

      final acceptBtn = tester.widget<ElevatedButton>(
        find.descendant(
          of: find.byKey(const Key('ticket_flex_accept_req-inc-1')),
          matching: find.byType(ElevatedButton),
        ),
      );
      final declineBtn = tester.widget<OutlinedButton>(
        find.descendant(
          of: find.byKey(const Key('ticket_flex_decline_req-inc-1')),
          matching: find.byType(OutlinedButton),
        ),
      );
      expect(acceptBtn.onPressed, isNull);
      expect(declineBtn.onPressed, isNull);

      // Acceptance success exposes replacementTicketNumber strictly in receiver UI
      final acceptedState = TicketFlexReceiverState(
        status: TicketFlexReceiverStatus.acceptSucceeded,
        requests: <ReceiverTicketFlexRequestEntity>[
          _incomingReq(
            status: TicketFlexStatus.completed,
            replacementTicketNumber: 'JN-REP-777',
          ),
        ],
        acceptResult: ReceiverAcceptTicketFlexResultEntity(
          requestId: 'req-inc-1',
          replacementTicketNumber: 'JN-REP-777',
          bookingNumber: 'BK-777',
          operatorName: 'Green Line',
          busName: 'GL Coach',
          originName: 'Dhaka',
          destinationName: 'Rajshahi',
          seatNumber: 'B2',
          departureAt: DateTime.utc(2026, 12, 22, 10),
          arrivalAt: DateTime.utc(2026, 12, 22, 16),
          originalTicketPriceMinor: 120000,
          revenueSplit: const TicketFlexRevenueSplit(
            originalTicketPriceMinor: 120000,
            operatorShareMinor: 36000,
            exchangerShareMinor: 60000,
            platformShareMinor: 24000,
          ),
          completedAt: DateTime.utc(2026, 12, 16, 12),
        ),
      );
      when(() => receiverBloc.state).thenReturn(acceptedState);
      controller.add(acceptedState);
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('ticket_flex_accept_success_card')),
        findsOneWidget,
      );
      expect(find.text('JN-REP-777'), findsWidgets);

      await tester.tap(
        find.byKey(const Key('ticket_flex_view_new_ticket_button')),
      );
      await tester.pumpAndSettle();
      expect(navigated, contains('${RoutePath.ticketDetails}:JN-REP-777'));

      await controller.close();
    },
  );

  testWidgets(
    'TicketFlexIncomingPage supports Bangla Dark mode compact viewport without overflow',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(960, 1920);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final receiverBloc = _MockTicketFlexReceiverBloc();
      const emptyState = TicketFlexReceiverState(
        status: TicketFlexReceiverStatus.empty,
      );
      when(
        () => receiverBloc.stream,
      ).thenAnswer((_) => const Stream<TicketFlexReceiverState>.empty());
      when(() => receiverBloc.state).thenReturn(emptyState);
      when(() => receiverBloc.close()).thenAnswer((_) async {});

      await tester.pumpWidget(
        _wrapRouterApp(
          navigatedPaths: <String>[],
          themeMode: ThemeMode.dark,
          locale: const Locale('bn'),
          child: TicketFlexIncomingPage(receiverBloc: receiverBloc),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('ticket_flex_incoming_empty_view')),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    },
  );
}
