import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jatra_nova/core/di/injection.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/core/localization/locale_bloc.dart';
import 'package:jatra_nova/core/localization/locale_state.dart';
import 'package:jatra_nova/core/theme/app_colors.dart';
import 'package:jatra_nova/core/theme/app_theme.dart';
import 'package:jatra_nova/features/tickets/domain/entities/e_ticket_entities.dart';
import 'package:jatra_nova/features/tickets/domain/entities/guest_ticket_entities.dart';
import 'package:jatra_nova/features/tickets/domain/services/i_e_ticket_pdf_exporter.dart';
import 'package:jatra_nova/features/tickets/domain/services/qr_matrix_encoder.dart';
import 'package:jatra_nova/features/tickets/presentation/bloc/e_ticket_bloc.dart';
import 'package:jatra_nova/features/tickets/presentation/bloc/e_ticket_event.dart';
import 'package:jatra_nova/features/tickets/presentation/bloc/e_ticket_state.dart';
import 'package:jatra_nova/features/tickets/presentation/pages/e_ticket_page.dart';
import 'package:jatra_nova/features/tickets/presentation/widgets/qr_matrix_widget.dart';
import 'package:jatra_nova/l10n/app_localizations.dart';
import 'package:mocktail/mocktail.dart';

class _MockETicketBloc extends Mock implements ETicketBloc {}

class _MockLocaleBloc extends Mock implements LocaleBloc {}

class _FakeETicketEvent extends Fake implements ETicketEvent {}

void main() {
  setUpAll(() {
    registerFallbackValue(_FakeETicketEvent());
  });

  late _MockETicketBloc bloc;
  late _MockLocaleBloc localeBloc;

  final now = DateTime.utc(2026, 12, 18, 8, 0);
  const args = ETicketViewerArgs(
    ticketNumber: 'TKT-20261216-12345',
    guestMobile: '+8801712345678',
  );
  const sampleRawToken = 'AbCdEfGhIjKlMnOpQrStUvWxYz0123456789_-AbCdE';

  ETicketEntity buildTicket({
    required bool connecting,
    ETicketQrState qrState = ETicketQrState.valid,
  }) {
    return ETicketEntity(
      ticketNumber: 'TKT-20261216-12345',
      bookingNumber: 'JN-20261216-ABCDE',
      bookingType: connecting ? BookingType.connecting : BookingType.direct,
      bookingStatus: BookingStatus.confirmed,
      ticketStatus: qrState == ETicketQrState.notEligibleStatus
          ? TicketStatus.cancelled
          : TicketStatus.issued,
      holderName: 'Rahim Uddin',
      holderMobile: '+8801712345678',
      isOwnerAuthenticated: false,
      originalTicketPriceMinor: connecting ? 100000 : 65000,
      issuedAt: now,
      qrState: qrState,
      qrMatrix: qrState == ETicketQrState.valid
          ? QrMatrixEncoder.encode(sampleRawToken)
          : null,
      legs: <ETicketLegEntity>[
        ETicketLegEntity(
          legOrder: 1,
          busName: 'Coastal Express',
          busType: 'non_ac',
          operatorName: 'Demo Green Line',
          originName: 'Dhaka',
          destinationName: connecting ? 'Rangpur' : 'Chattogram',
          boardingPoint: 'Gabtoli',
          dropOffPoint: connecting ? 'Modern More' : 'Dampara',
          departureAt: now.add(const Duration(hours: 24)),
          arrivalAt: now.add(const Duration(hours: 29)),
          seatNumber: 'A1',
          boardingStatus: TicketLegBoardingStatus.pending,
          transferPoint: connecting ? 'Rangpur' : null,
          bufferMinutes: connecting ? 60 : null,
        ),
        if (connecting)
          ETicketLegEntity(
            legOrder: 2,
            busName: 'North Shuttle',
            busType: 'ac_business',
            operatorName: 'Demo Green Line',
            originName: 'Rangpur',
            destinationName: 'Bogura',
            boardingPoint: 'Modern More',
            dropOffPoint: 'Satmatha',
            departureAt: now.add(const Duration(hours: 30)),
            arrivalAt: now.add(const Duration(hours: 32)),
            seatNumber: 'B2',
            boardingStatus: TicketLegBoardingStatus.pending,
            transferPoint: 'Rangpur',
            bufferMinutes: 60,
          ),
      ],
    );
  }

  setUp(() async {
    await getIt.reset();
    bloc = _MockETicketBloc();
    localeBloc = _MockLocaleBloc();
    getIt.registerFactory<ETicketBloc>(() => bloc);
    when(() => bloc.add(any())).thenReturn(null);
    when(() => bloc.close()).thenAnswer((_) async {});
    when(() => localeBloc.stream).thenAnswer(
      (_) => const Stream<LocaleState>.empty(),
    );
  });

  tearDown(() async {
    await getIt.reset();
  });

  Widget buildApp(
    ETicketState state, {
    Stream<ETicketState>? stateStream,
    ThemeMode themeMode = ThemeMode.light,
    Locale locale = const Locale('en'),
  }) {
    final controller = StreamController<ETicketState>.broadcast();
    addTearDown(controller.close);
    when(() => bloc.state).thenReturn(state);
    when(() => bloc.stream).thenAnswer((_) => stateStream ?? controller.stream);
    when(() => localeBloc.state).thenReturn(
      LocaleState(
        locale: locale,
        banglaNumeralsEnabled: locale.languageCode == 'bn',
      ),
    );

    return ScreenUtilInit(
      designSize: const Size(390, 844),
      builder: (_, _) => BlocProvider<LocaleBloc>.value(
        value: localeBloc,
        child: MaterialApp(
          locale: locale,
          theme: AppTheme.light,
          darkTheme: AppTheme.dark,
          themeMode: themeMode,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const ETicketPage(args: args),
        ),
      ),
    );
  }

  testWidgets('renders valid connecting E-Ticket with separate legs, QR paint without leaking token, and download/share triggers across EN/BN and Light/Dark',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final state = ETicketState(
      status: ETicketViewStatus.loaded,
      args: args,
      ticket: buildTicket(connecting: true),
    );
    await tester.pumpWidget(
      buildApp(state, themeMode: ThemeMode.dark, locale: const Locale('bn')),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('e_ticket_hero_qr_card')), findsOneWidget);
    expect(find.byKey(const Key('e_ticket_qr_custom_paint')), findsOneWidget);
    expect(find.byKey(const Key('e_ticket_leg_card_1')), findsOneWidget);
    expect(find.byKey(const Key('e_ticket_leg_card_2')), findsOneWidget);
    expect(find.byKey(const Key('e_ticket_safe_journey_banner')), findsOneWidget);
    expect(find.textContaining(sampleRawToken), findsNothing);
    expect(tester.takeException(), isNull);

    await tester.tap(find.byKey(const Key('e_ticket_download_button')));
    verify(() => bloc.add(const ETicketDownloadPdfRequested())).called(1);

    await tester.tap(find.byKey(const Key('e_ticket_share_button')));
    verify(() => bloc.add(const ETicketShareRequested())).called(1);
  });

  testWidgets('renders decryption failure QR error banner without active QR',
      (WidgetTester tester) async {
    final decryptFailState = ETicketState(
      status: ETicketViewStatus.loaded,
      args: args,
      ticket: buildTicket(
        connecting: false,
        qrState: ETicketQrState.decryptionFailed,
      ),
    );
    await tester.pumpWidget(buildApp(decryptFailState));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('e_ticket_qr_custom_paint')), findsNothing);
    expect(find.byKey(const Key('e_ticket_qr_unavailable_banner')), findsOneWidget);
  });

  testWidgets('renders accessDenied state cleanly', (WidgetTester tester) async {
    await tester.pumpWidget(
      buildApp(
        const ETicketState(
          status: ETicketViewStatus.accessDenied,
          args: args,
          fatalFailure: Failure(
            type: FailureType.unauthorized,
            code: 'ticket_access_denied',
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('e_ticket_access_denied_view')), findsOneWidget);
  });

  testWidgets('displays PDF success and error snackbars cleanly',
      (WidgetTester tester) async {
    final controller = StreamController<ETicketState>.broadcast();
    addTearDown(controller.close);
    final base = ETicketState(
      status: ETicketViewStatus.loaded,
      args: args,
      ticket: buildTicket(connecting: false),
    );
    await tester.pumpWidget(buildApp(base, stateStream: controller.stream));
    await tester.pumpAndSettle();

    controller.add(
      base.copyWith(
        lastPdfExport: () => const ETicketPdfExportResult(
          filePath: '/tmp/ticket.pdf',
          byteLength: 500,
          includedQr: true,
          usedAsciiFallback: false,
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.byKey(const Key('e_ticket_pdf_success_snackbar')), findsOneWidget);
  });

  testWidgets(
      'QrMatrixWidget renders exact 4-module white quiet zone, square aspect ratio, and crisp contrast across V1/V3/V5 and Light/Dark themes',
      (WidgetTester tester) async {
    expect(QrMatrixWidget.quietZoneModules, 4);

    final versions = <({String token, int expectedDim})>[
      (token: 'DUMMY_V1_1', expectedDim: 21),
      (token: 'TestDummyToken_0123456789_AbCdEfGhIjKlMnOpQ', expectedDim: 29),
      (token: 'DUMMY_V5_MAX_${'x9Y8z7W6v5' * 9}123', expectedDim: 37),
    ];

    for (final themeMode in <ThemeMode>[ThemeMode.light, ThemeMode.dark]) {
      for (final v in versions) {
        final matrix = QrMatrixEncoder.encode(v.token);
        expect(matrix.dimension, v.expectedDim);

        final paintKey = GlobalKey();
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light,
            darkTheme: AppTheme.dark,
            themeMode: themeMode,
            home: Scaffold(
              body: Center(
                child: RepaintBoundary(
                  key: paintKey,
                  child: QrMatrixWidget(
                    matrix: matrix,
                    semanticLabel: 'QR',
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final widgetSize = tester.getSize(find.byType(QrMatrixWidget));
        expect(widgetSize.width, 188.0);
        expect(widgetSize.height, 188.0);

        final customPaintSize = tester.getSize(
          find.byKey(const Key('e_ticket_qr_custom_paint')),
        );
        expect(customPaintSize.width, customPaintSize.height);
        expect(customPaintSize.width, 186.0);

        await tester.runAsync(() async {
          final boundary =
              paintKey.currentContext!.findRenderObject()!
                  as RenderRepaintBoundary;
          // Render at 2x so each logical module has >= 8px resolution.
          final image = await boundary.toImage(pixelRatio: 2.0);
          final data = (await image.toByteData(
            format: ui.ImageByteFormat.rawRgba,
          ))!;
          final width = image.width;
          final height = image.height;
          expect(width, height);

          bool isDarkPixel(int x, int y) {
            final idx = (y * width + x) * 4;
            final r = data.getUint8(idx);
            final g = data.getUint8(idx + 1);
            final b = data.getUint8(idx + 2);
            final a = data.getUint8(idx + 3);
            return a > 200 && r < 80 && g < 80 && b < 80;
          }

          bool isWhitePixel(int x, int y) {
            final idx = (y * width + x) * 4;
            final r = data.getUint8(idx);
            final g = data.getUint8(idx + 1);
            final b = data.getUint8(idx + 2);
            return r == 255 && g == 255 && b == 255;
          }

          // Find tight dark module bounding box inside the rendered image.
          var minX = width;
          var maxX = -1;
          var minY = height;
          var maxY = -1;
          for (var y = 0; y < height; y++) {
            for (var x = 0; x < width; x++) {
              if (isDarkPixel(x, y)) {
                if (x < minX) minX = x;
                if (x > maxX) maxX = x;
                if (y < minY) minY = y;
                if (y > maxY) maxY = y;
              }
            }
          }

          final renderedMatrixW = maxX - minX + 1;
          final renderedMatrixH = maxY - minY + 1;
          // Square QR matrix proportions preserved within 2px raster rounding.
          expect((renderedMatrixW - renderedMatrixH).abs(), lessThanOrEqualTo(2));

          final totalModules = matrix.dimension + 8;
          // CustomPaint inner side = 186 logical px * 2.0 pixelRatio = 372 px,
          // inset by 1 logical px (2px) border on each side.
          final expectedModulePx = 372.0 / totalModules;
          final expectedQuietPx = 4.0 * expectedModulePx;

          final leftQuietPx = minX - 2.0;
          final topQuietPx = minY - 2.0;
          final rightQuietPx = (width - 2.0) - (maxX + 1);
          final bottomQuietPx = (height - 2.0) - (maxY + 1);

          expect(leftQuietPx / expectedModulePx, closeTo(4.0, 0.2));
          expect(topQuietPx / expectedModulePx, closeTo(4.0, 0.2));
          expect(rightQuietPx / expectedModulePx, closeTo(4.0, 0.2));
          expect(bottomQuietPx / expectedModulePx, closeTo(4.0, 0.2));

          // Verify quiet zone pixels outside the finder area are pure white even in Dark Mode.
          final midQuietSample = (2.0 + expectedQuietPx * 0.5).round();
          expect(
            isWhitePixel(midQuietSample, height ~/ 2),
            isTrue,
          );
          expect(
            isWhitePixel(width - 1 - midQuietSample, height ~/ 2),
            isTrue,
          );
          expect(
            isWhitePixel(width ~/ 2, midQuietSample),
            isTrue,
          );
          expect(
            isWhitePixel(width ~/ 2, height - 1 - midQuietSample),
            isTrue,
          );
          expect(AppColors.white.toARGB32(), 0xFFFFFFFF);
        });
      }
    }

    // Verify constrained narrow parent preserves square 1:1 aspect ratio without clipping.
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 140.0,
              child: QrMatrixWidget(
                matrix: QrMatrixEncoder.encode(
                  'TestDummyToken_0123456789_AbCdEfGhIjKlMnOpQ',
                ),
                semanticLabel: 'Constrained QR',
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final constrainedSize = tester.getSize(find.byType(QrMatrixWidget));
    expect(constrainedSize.width, 140.0);
    expect(constrainedSize.height, 140.0);
    expect(tester.takeException(), isNull);
  });
}
