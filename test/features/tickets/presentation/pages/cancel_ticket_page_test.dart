import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:jatra_nova/core/di/injection.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/core/route/route_config.dart';
import 'package:jatra_nova/core/theme/app_theme.dart';
import 'package:jatra_nova/core/utils/session_bloc.dart';
import 'package:jatra_nova/core/utils/session_state.dart';
import 'package:jatra_nova/features/tickets/domain/entities/guest_ticket_entities.dart';
import 'package:jatra_nova/features/tickets/domain/entities/ticket_cancellation_entities.dart';
import 'package:jatra_nova/features/tickets/domain/entities/ticket_details_entities.dart';
import 'package:jatra_nova/features/tickets/presentation/bloc/ticket_cancellation_bloc.dart';
import 'package:jatra_nova/features/tickets/presentation/bloc/ticket_cancellation_event.dart';
import 'package:jatra_nova/features/tickets/presentation/bloc/ticket_cancellation_state.dart';
import 'package:jatra_nova/features/tickets/presentation/pages/cancel_ticket_page.dart';
import 'package:jatra_nova/l10n/app_localizations.dart';
import 'package:mocktail/mocktail.dart';

class _MockTicketCancellationBloc extends Mock
    implements TicketCancellationBloc {}

class _MockSessionBloc extends Mock implements SessionBloc {}

CancellationPreviewEntity _buildPreview({
  String ticketNumber = 'TKT-CANC-001',
  BookingType bookingType = BookingType.direct,
  bool isEligible = true,
  CancellationIneligibilityReason? ineligibilityReason,
  int refundPercentage = 100,
  int estimatedRefundAmountMinor = 100000,
  int originalTicketPriceMinor = 100000,
}) {
  final base = DateTime.utc(2026, 12, 20, 8, 0);
  return CancellationPreviewEntity(
    ticketNumber: ticketNumber,
    bookingNumber: 'JN-CANC-001',
    bookingType: bookingType,
    ticketStatus: TicketStatus.issued,
    bookingStatus: BookingStatus.confirmed,
    originalTicketPriceMinor: originalTicketPriceMinor,
    leg1DepartureAt: base.add(const Duration(hours: 30)),
    evaluatedAt: base,
    isEligible: isEligible,
    ineligibilityReason: ineligibilityReason,
    policyConfig: const TicketCancellationPolicyConfig(),
    affectedLegCount: bookingType == BookingType.connecting ? 2 : 1,
    refundPercentage: isEligible ? refundPercentage : null,
    estimatedRefundAmountMinor: isEligible ? estimatedRefundAmountMinor : null,
    initialRefundStatus: !isEligible
        ? null
        : (refundPercentage == 0
              ? TicketRefundStatus.noRefundApplicable
              : TicketRefundStatus.refundPendingDemo),
  );
}

void main() {
  setUpAll(() {
    registerFallbackValue(const TicketCancellationReset());
  });

  late _MockTicketCancellationBloc cancellationBloc;
  late _MockSessionBloc sessionBloc;

  setUp(() async {
    await getIt.reset();
    cancellationBloc = _MockTicketCancellationBloc();
    sessionBloc = _MockSessionBloc();
    getIt.registerFactory<TicketCancellationBloc>(() => cancellationBloc);
    getIt.registerSingleton<SessionBloc>(sessionBloc);

    when(() => cancellationBloc.add(any())).thenReturn(null);
    when(() => cancellationBloc.close()).thenAnswer((_) async {});
    when(() => sessionBloc.state).thenReturn(
      const SessionState.authenticated(userId: 'user-a', isPersistent: false),
    );
    when(
      () => sessionBloc.stream,
    ).thenAnswer((_) => const Stream<SessionState>.empty());
  });

  tearDown(() async {
    await getIt.reset();
  });

  Widget buildApp({
    required TicketCancellationState state,
    Stream<TicketCancellationState>? stream,
    TicketCancellationBloc? injectedBloc,
    String ticketNumber = 'TKT-CANC-001',
    Locale locale = const Locale('en'),
    ThemeMode themeMode = ThemeMode.light,
    bool withParentRoute = false,
  }) {
    final controller = StreamController<TicketCancellationState>.broadcast();
    addTearDown(controller.close);
    when(() => cancellationBloc.state).thenReturn(state);
    when(
      () => cancellationBloc.stream,
    ).thenAnswer((_) => stream ?? controller.stream);

    final router = GoRouter(
      initialLocation: withParentRoute ? '/parent' : RoutePath.cancelTicket,
      routes: <RouteBase>[
        if (withParentRoute)
          GoRoute(
            path: '/parent',
            builder: (BuildContext context, _) => Scaffold(
              body: Center(
                child: ElevatedButton(
                  key: const Key('push_cancel_ticket_trigger'),
                  onPressed: () => context.push<Object?>(
                    RoutePath.cancelTicket,
                    extra: CancelTicketArgs(ticketNumber: ticketNumber),
                  ),
                  child: const Text('Open'),
                ),
              ),
            ),
          ),
        GoRoute(
          path: RoutePath.cancelTicket,
          builder: (_, _) => CancelTicketPage(
            args: CancelTicketArgs(ticketNumber: ticketNumber),
            cancellationBloc: injectedBloc,
          ),
        ),
        GoRoute(
          path: RoutePath.login,
          builder: (_, _) => const Scaffold(body: Text('Login Route')),
        ),
        GoRoute(
          path: RoutePath.refundStatus,
          builder: (_, state) {
            final extra = state.extra as RefundStatusArgs?;
            return Scaffold(
              body: Text('Refund Status: ${extra?.ticketNumber}'),
            );
          },
        ),
      ],
    );
    addTearDown(router.dispose);

    return ScreenUtilInit(
      designSize: const Size(375, 812),
      builder: (_, _) => MaterialApp.router(
        locale: locale,
        theme: AppTheme.light,
        darkTheme: AppTheme.dark,
        themeMode: themeMode,
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        routerConfig: router,
      ),
    );
  }

  testWidgets('displays 100%, 75%, and 0% preview tiers accurately from BLoC', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      buildApp(
        state: TicketCancellationState(
          status: TicketCancellationStatus.previewLoaded,
          ticketNumber: 'TKT-CANC-001',
          preview: _buildPreview(
            refundPercentage: 75,
            estimatedRefundAmountMinor: 75000,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.byKey(const Key('cancel_ticket_estimated_refund_amount')),
      findsOneWidget,
    );
    expect(find.text('75% of original ticket fare'), findsOneWidget);
    expect(find.text('24+ hours before departure: 100% Demo Refund'), findsOneWidget);
    expect(find.text('6–24 hours before departure: 75% Demo Refund'), findsOneWidget);
    expect(
      find.text('Under 6 hours before departure: 0% Demo Refund'),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('cancel_ticket_zero_refund_banner')),
      findsNothing,
    );

    // 0% late cancellation notice
    await tester.pumpWidget(
      buildApp(
        state: TicketCancellationState(
          status: TicketCancellationStatus.previewLoaded,
          ticketNumber: 'TKT-CANC-001',
          preview: _buildPreview(
            refundPercentage: 0,
            estimatedRefundAmountMinor: 0,
            bookingType: BookingType.connecting,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('0% of original ticket fare'), findsOneWidget);
    expect(
      find.byKey(const Key('cancel_ticket_zero_refund_banner')),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('cancel_ticket_connecting_notice')),
      findsOneWidget,
    );
  });

  testWidgets(
    'opens confirmation dialog before submitting and passes optional reason',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildApp(
          state: TicketCancellationState(
            status: TicketCancellationStatus.previewLoaded,
            ticketNumber: 'TKT-CANC-001',
            preview: _buildPreview(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('cancel_ticket_reason_input')),
        '  Schedule changed  ',
      );
      await tester.ensureVisible(
        find.byKey(const Key('cancel_ticket_confirm_button')),
      );
      await tester.tap(find.byKey(const Key('cancel_ticket_confirm_button')));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('confirmation_dialog_title')),
        findsOneWidget,
      );
      // Dismiss first -> must NOT submit.
      await tester.tap(
        find.byKey(const Key('confirmation_dialog_cancel_button')),
      );
      await tester.pumpAndSettle();
      verifyNever(() => cancellationBloc.add(any(that: isA<TicketCancellationSubmitted>())));

      // Confirm -> dispatches trimmed reason.
      await tester.tap(find.byKey(const Key('cancel_ticket_confirm_button')));
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const Key('confirmation_dialog_confirm_button')),
      );
      await tester.pumpAndSettle();

      verify(
        () => cancellationBloc.add(
          const TicketCancellationSubmitted(
            reason: 'Schedule changed',
            languageCode: 'en',
          ),
        ),
      ).called(1);
    },
  );

  testWidgets('disables inputs and back button while submitting', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      buildApp(
        state: TicketCancellationState(
          status: TicketCancellationStatus.submitting,
          ticketNumber: 'TKT-CANC-001',
          preview: _buildPreview(),
        ),
      ),
    );
    await tester.pump();

    final textField = tester.widget<TextField>(
      find.byKey(const Key('cancel_ticket_reason_input')),
    );
    expect(textField.enabled, isFalse);

    final backBtn = tester.widget<IconButton>(
      find.byKey(const Key('cancel_ticket_back_button')),
    );
    expect(backBtn.onPressed, isNull);
  });

  testWidgets('renders loading, ineligible, error retry, and unauthenticated views safely', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      buildApp(
        state: const TicketCancellationState(
          status: TicketCancellationStatus.loadingPreview,
        ),
      ),
    );
    expect(find.byKey(const Key('cancel_ticket_loading_view')), findsOneWidget);

    await tester.pumpWidget(
      buildApp(
        state: TicketCancellationState(
          status: TicketCancellationStatus.previewLoaded,
          ticketNumber: 'TKT-CANC-001',
          preview: _buildPreview(
            isEligible: false,
            ineligibilityReason:
                CancellationIneligibilityReason.activeTicketFlexRequest,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('cancel_ticket_ineligible_view')), findsOneWidget);
    expect(
      find.text(
        'Cancel the active Ticket Flex request for this ticket before cancelling.',
      ),
      findsOneWidget,
    );

    await tester.pumpWidget(
      buildApp(
        state: const TicketCancellationState(
          status: TicketCancellationStatus.failure,
          failureType: FailureType.database,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('cancel_ticket_error_view')), findsOneWidget);
    await tester.tap(find.text('Retry'));
    await tester.pump();
    verify(
      () => cancellationBloc.add(
        const TicketCancellationStarted(
          ticketNumber: 'TKT-CANC-001',
          forceRefresh: true,
        ),
      ),
    ).called(1);

    await tester.pumpWidget(
      buildApp(state: const TicketCancellationState.unauthenticated()),
    );
    await tester.pumpAndSettle();
    expect(
      find.byKey(const Key('cancel_ticket_unauthenticated_view')),
      findsOneWidget,
    );
  });

  testWidgets('pops with refund-status result on cancellation success when routed', (
    WidgetTester tester,
  ) async {
    final controller = StreamController<TicketCancellationState>.broadcast();
    addTearDown(controller.close);

    await tester.pumpWidget(
      buildApp(
        state: TicketCancellationState(
          status: TicketCancellationStatus.previewLoaded,
          ticketNumber: 'TKT-CANC-001',
          preview: _buildPreview(),
        ),
        stream: controller.stream,
        withParentRoute: true,
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('push_cancel_ticket_trigger')));
    await tester.pumpAndSettle();
    expect(find.byType(CancelTicketPage), findsOneWidget);

    controller.add(
      TicketCancellationState(
        status: TicketCancellationStatus.success,
        ticketNumber: 'TKT-CANC-001',
        result: CancelTicketResultEntity(
          ticketNumber: 'TKT-CANC-001',
          bookingNumber: 'JN-CANC-001',
          ticketStatus: TicketStatus.cancelled,
          bookingStatus: BookingStatus.cancelled,
          bookingPaymentStatus: BookingPaymentStatus.paid,
          refundPercentage: 100,
          refundAmountMinor: 100000,
          refundStatus: TicketRefundStatus.refundPendingDemo,
          cancelledAt: DateTime.utc(2026, 12, 20, 8, 0),
          cancelledLegCount: 1,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(CancelTicketPage), findsNothing);
    expect(
      find.byKey(const Key('push_cancel_ticket_trigger')),
      findsOneWidget,
    );
  });

  testWidgets('renders cleanly in Bangla & Dark theme on 320x640 without overflow', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      buildApp(
        state: TicketCancellationState(
          status: TicketCancellationStatus.previewLoaded,
          ticketNumber: 'TKT-CANC-001',
          preview: _buildPreview(bookingType: BookingType.connecting),
        ),
        locale: const Locale('bn'),
        themeMode: ThemeMode.dark,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('টিকিট বাতিল করুন'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
