import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jatra_nova/core/theme/app_theme.dart';
import 'package:jatra_nova/features/handover/domain/entities/ticket_flex_entities.dart';
import 'package:jatra_nova/features/settings/presentation/bloc/demo_operator_flex_bloc.dart';
import 'package:jatra_nova/features/settings/presentation/bloc/demo_operator_flex_event.dart';
import 'package:jatra_nova/features/settings/presentation/bloc/demo_operator_flex_state.dart';
import 'package:jatra_nova/features/settings/presentation/pages/demo_operator_page.dart';
import 'package:jatra_nova/features/tickets/domain/entities/ticket_details_entities.dart';
import 'package:jatra_nova/l10n/app_localizations.dart';
import 'package:mocktail/mocktail.dart';

class _MockDemoOperatorFlexBloc extends Mock implements DemoOperatorFlexBloc {}

DemoOperatorFlexRequestEntity _pendingOp({String id = 'req-op-1'}) {
  return DemoOperatorFlexRequestEntity(
    requestId: id,
    originalTicketNumber: 'TKT-OP-1',
    senderDisplayName: 'Rahim Mia',
    receiverNameSnapshot: 'Karim Ahmed',
    receiverMobileSnapshot: '+8801722222222',
    optionalMessage: 'Work conflict',
    operatorName: 'Green Line',
    busName: 'GL Coach',
    originName: 'Dhaka',
    destinationName: 'Rajshahi',
    seatNumber: 'A1',
    departureAt: DateTime.utc(2026, 12, 22, 10),
    cutoffDeadlineAt: DateTime.utc(2026, 12, 22, 8),
    originalTicketPriceMinor: 100000,
    status: TicketFlexStatus.pending,
    createdAt: DateTime.utc(2026, 12, 16, 8),
    updatedAt: DateTime.utc(2026, 12, 16, 8),
  );
}

Widget _wrapApp({
  required Widget child,
  ThemeMode themeMode = ThemeMode.light,
  Locale locale = const Locale('en'),
}) {
  return ScreenUtilInit(
    designSize: const Size(375, 812),
    builder: (_, _) => MaterialApp(
      locale: locale,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: themeMode,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: child,
    ),
  );
}

void main() {
  setUpAll(() {
    registerFallbackValue(const DemoOperatorFlexReset());
  });

  testWidgets(
    'DemoOperatorPage renders pending reviews, confirms Approve/Reject, prevents duplicate decisions, and omits sensitive fields',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1125, 2436);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final bloc = _MockDemoOperatorFlexBloc();
      final controller = StreamController<DemoOperatorFlexState>.broadcast();
      final loaded = DemoOperatorFlexState(
        status: DemoOperatorFlexStatus.loaded,
        requests: <DemoOperatorFlexRequestEntity>[_pendingOp()],
      );
      when(() => bloc.stream).thenAnswer((_) => controller.stream);
      when(() => bloc.state).thenReturn(loaded);
      when(() => bloc.close()).thenAnswer((_) async {});

      await tester.pumpWidget(
        _wrapApp(child: DemoOperatorPage(operatorBloc: bloc)),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('demo_operator_card_req-op-1')),
        findsOneWidget,
      );
      expect(find.textContaining('Simulated Demo Operator'), findsOneWidget);
      expect(find.textContaining('credential_hash'), findsNothing);
      expect(find.textContaining('token_hash'), findsNothing);

      await tester.tap(find.byKey(const Key('demo_operator_approve_req-op-1')));
      await tester.pumpAndSettle();
      expect(find.text('Approve Ticket Flex Request?'), findsOneWidget);
      await tester.tap(find.text('Approve').last);
      await tester.pumpAndSettle();

      verify(
        () => bloc.add(
          const DemoOperatorFlexDecisionSubmitted(
            requestId: 'req-op-1',
            decision: DemoOperatorFlexDecision.approve,
            languageCode: 'en',
          ),
        ),
      ).called(1);

      // While deciding, both Approve and Reject buttons are disabled
      final deciding = loaded.copyWith(
        status: DemoOperatorFlexStatus.submittingDecision,
        decidingRequestIds: const <String>{'req-op-1'},
      );
      when(() => bloc.state).thenReturn(deciding);
      controller.add(deciding);
      await tester.pump();
      await tester.pump();

      final approveBtn = tester.widget<ElevatedButton>(
        find.descendant(
          of: find.byKey(const Key('demo_operator_approve_req-op-1')),
          matching: find.byType(ElevatedButton),
        ),
      );
      final rejectBtn = tester.widget<OutlinedButton>(
        find.descendant(
          of: find.byKey(const Key('demo_operator_reject_req-op-1')),
          matching: find.byType(OutlinedButton),
        ),
      );
      expect(approveBtn.onPressed, isNull);
      expect(rejectBtn.onPressed, isNull);

      await controller.close();
    },
  );

  testWidgets(
    'DemoOperatorPage renders Bangla empty state cleanly in Dark theme',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(960, 1920);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final bloc = _MockDemoOperatorFlexBloc();
      const emptyState = DemoOperatorFlexState(
        status: DemoOperatorFlexStatus.empty,
      );
      when(
        () => bloc.stream,
      ).thenAnswer((_) => const Stream<DemoOperatorFlexState>.empty());
      when(() => bloc.state).thenReturn(emptyState);
      when(() => bloc.close()).thenAnswer((_) async {});

      await tester.pumpWidget(
        _wrapApp(
          themeMode: ThemeMode.dark,
          locale: const Locale('bn'),
          child: DemoOperatorPage(operatorBloc: bloc),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('demo_operator_empty_view')), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
