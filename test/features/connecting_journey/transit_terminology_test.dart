import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jatra_nova/core/constants/app_constants.dart';
import 'package:jatra_nova/core/database/app_database.dart';
import 'package:jatra_nova/core/di/injection.dart';
import 'package:jatra_nova/core/localization/locale_bloc.dart';
import 'package:jatra_nova/core/localization/locale_event.dart';
import 'package:jatra_nova/core/theme/app_theme.dart';
import 'package:jatra_nova/core/utils/session_bloc.dart';
import 'package:jatra_nova/core/utils/session_event.dart';
import 'package:jatra_nova/features/booking/domain/entities/booking_route_args.dart';
import 'package:jatra_nova/features/booking/presentation/pages/connection_details_page.dart';
import 'package:jatra_nova/features/home/domain/entities/home_entities.dart';
import 'package:jatra_nova/features/home/presentation/pages/home_page.dart';
import 'package:jatra_nova/features/search/domain/entities/passenger_breakdown.dart';
import 'package:jatra_nova/features/search/domain/entities/search_criteria.dart';
import 'package:jatra_nova/features/search/presentation/bloc/search_bloc.dart';
import 'package:jatra_nova/features/search/presentation/pages/search_results_page.dart';
import 'package:jatra_nova/l10n/app_localizations.dart';
import 'package:jatra_nova/l10n/app_localizations_bn.dart';
import 'package:jatra_nova/l10n/app_localizations_en.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
  });

  group('Transit Terminology Synchronization — ARB & L10n Parity', () {
    test('intl_en.arb and intl_bn.arb maintain strict key parity', () {
      final enMap =
          jsonDecode(File('lib/l10n/intl_en.arb').readAsStringSync())
              as Map<String, dynamic>;
      final bnMap =
          jsonDecode(File('lib/l10n/intl_bn.arb').readAsStringSync())
              as Map<String, dynamic>;

      final enKeys =
          enMap.keys.where((String k) => !k.startsWith('@')).toSet();
      final bnKeys =
          bnMap.keys.where((String k) => !k.startsWith('@')).toSet();

      expect(enKeys.difference(bnKeys), isEmpty);
      expect(bnKeys.difference(enKeys), isEmpty);
    });

    test(
      'English and Bangla localizations use approved Transit terminology with zero legacy product labels',
      () {
        final en = AppLocalizationsEn();
        final bn = AppLocalizationsBn();

        expect(en.connectingJourney, 'Transit\nJourney');
        expect(en.connectingJourneyDesc, 'Same-operator transfer point');
        expect(en.filterConnecting, 'Transit');
        expect(en.connectingJourneyBadge, 'Transit');
        expect(en.connectionDetailsTitle, 'Transit Details');
        expect(en.transferPointTitle, 'Transfer Point & Rules');
        expect(en.transferPointLabel, 'Transfer Point');
        expect(en.transferHubLabel('Rangpur'), 'Transfer Point: Rangpur');
        expect(
          en.layoverWaitLabel('1h 0m', 30, 240),
          'Transit waiting time: 1h 0m (allowed 30–240 min)',
        );
        expect(
          en.ticketDetailsTransferSummary('Rangpur'),
          'Transfer Point: Rangpur',
        );
        expect(en.connectingNonExchangeableNotice, contains('Transit Journey'));
        expect(en.cancelTicketConnectingNotice, contains('Transit Journey'));
        expect(en.ticketFlexIneligibleConnecting, contains('Transit journeys'));
        expect(en.bookingReviewConnectingNotice, contains('Transit legs'));
        expect(en.nextLegSelectionButton, 'Next: Leg 2');

        expect(bn.connectingJourney, 'ট্রানজিট\nযাত্রা');
        expect(bn.connectingJourneyDesc, contains('ট্রান্সফার পয়েন্ট'));
        expect(bn.filterConnecting, 'ট্রানজিট');
        expect(bn.connectingJourneyBadge, 'ট্রানজিট');
        expect(bn.connectionDetailsTitle, 'ট্রানজিট বিবরণ');
        expect(bn.transferPointTitle, 'ট্রান্সফার পয়েন্ট ও নিয়মাবলী');
        expect(bn.transferPointLabel, 'ট্রান্সফার পয়েন্ট');
        expect(bn.transferHubLabel('রংপুর'), 'ট্রান্সফার পয়েন্ট: রংপুর');
        expect(bn.layoverWaitLabel('১ঘ ০মি', 30, 240), contains('অপেক্ষার সময়'));
        expect(
          bn.ticketDetailsTransferSummary('রংপুর'),
          'ট্রান্সফার পয়েন্ট: রংপুর',
        );
        expect(bn.connectingNonExchangeableNotice, contains('ট্রানজিট যাত্রার'));
        expect(bn.cancelTicketConnectingNotice, contains('ট্রানজিট যাত্রার'));
        expect(bn.ticketFlexIneligibleConnecting, contains('ট্রানজিট যাত্রার'));
        expect(bn.bookingReviewConnectingNotice, contains('ট্রানজিট ধাপের'));
        expect(bn.nextLegSelectionButton, 'পরবর্তী: ধাপ ২');

        final legacyEnChecks = <String>[
          en.connectingJourney,
          en.connectingJourneyDesc,
          en.connectingJourneyPlaceholderTitle,
          en.filterConnecting,
          en.connectingJourneyBadge,
          en.connectionDetailsTitle,
          en.transferPointTitle,
          en.transferPointLabel,
          en.transferHubLabel('Rangpur'),
          en.connectingNonExchangeableNotice,
          en.bookingReviewConnectingNotice,
          en.ticketDetailsTransferSummary('Rangpur'),
          en.cancelTicketConnectingNotice,
          en.ticketFlexIneligibleConnecting,
        ];
        for (final text in legacyEnChecks) {
          expect(text.toLowerCase(), isNot(contains('connecting')));
          expect(text.toLowerCase(), isNot(contains('connection')));
        }

        final legacyBnChecks = <String>[
          bn.connectingJourney,
          bn.connectingJourneyDesc,
          bn.connectingJourneyPlaceholderTitle,
          bn.filterConnecting,
          bn.connectingJourneyBadge,
          bn.connectionDetailsTitle,
          bn.transferPointTitle,
          bn.transferPointLabel,
          bn.transferHubLabel('রংপুর'),
          bn.connectingNonExchangeableNotice,
          bn.bookingReviewConnectingNotice,
          bn.ticketDetailsTransferSummary('রংপুর'),
          bn.cancelTicketConnectingNotice,
          bn.ticketFlexIneligibleConnecting,
        ];
        for (final text in legacyBnChecks) {
          expect(text, isNot(contains('সংযুক্ত যাত্রা')));
          expect(text, isNot(contains('সংযোগ যাত্রা')));
        }
      },
    );
  });

  group('Transit Terminology — UI Screens (EN/BN & Light/Dark)', () {
    setUp(() async {
      await getIt.reset();
      await AppDatabase.configureForTesting(
        databaseFactory: databaseFactoryFfi,
        databasePath: inMemoryDatabasePath,
      );
      SharedPreferences.setMockInitialValues(<String, Object>{});
      await configureInjection();
      getIt<LocaleBloc>().add(const LocaleInitialized());
      getIt<SessionBloc>().add(const SessionRestored());
    });

    tearDown(() async {
      await getIt.reset();
      await AppDatabase.resetConfiguration();
    });

    testWidgets(
      'HomePage hides Transit shortcut while empty direct SearchResultsPage displays localized Transit discovery CTA in EN and BN',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(1125, 2436);
        tester.view.devicePixelRatio = 3.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        Widget buildHome(Locale locale, ThemeData theme) {
          return MultiBlocProvider(
            providers: <BlocProvider<dynamic>>[
              BlocProvider<LocaleBloc>.value(value: getIt<LocaleBloc>()),
              BlocProvider<SessionBloc>.value(value: getIt<SessionBloc>()),
              BlocProvider<SearchBloc>.value(value: getIt<SearchBloc>()),
            ],
            child: ScreenUtilInit(
              designSize: const Size(
                AppConstants.designWidth,
                AppConstants.designHeight,
              ),
              builder: (_, _) => MaterialApp(
                theme: theme,
                locale: locale,
                supportedLocales: AppLocalizations.supportedLocales,
                localizationsDelegates: AppLocalizations.localizationsDelegates,
                home: const Scaffold(body: HomePage()),
              ),
            ),
          );
        }

        await tester.pumpWidget(buildHome(const Locale('en'), AppTheme.light));
        await tester.pump();
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 250)),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('home_connecting_journey_card')),
          findsNothing,
        );
        expect(find.text('Transit\nJourney'), findsNothing);

        final noDirectCriteria = SearchCriteria(
          originStop: const StopEntity(
            id: 'stop_dac',
            cityCode: 'DAC',
            name: 'Dhaka',
            isPopular: true,
            isTransferHub: false,
          ),
          destinationStop: const StopEntity(
            id: 'stop_bgr',
            cityCode: 'BGR',
            name: 'Bogura',
            isPopular: false,
            isTransferHub: false,
          ),
          journeyDate: DateTime.now().add(const Duration(days: 1)),
        );

        Widget buildResults(Locale locale, ThemeData theme) {
          return MultiBlocProvider(
            providers: <BlocProvider<dynamic>>[
              BlocProvider<LocaleBloc>.value(value: getIt<LocaleBloc>()),
              BlocProvider<SessionBloc>.value(value: getIt<SessionBloc>()),
            ],
            child: ScreenUtilInit(
              designSize: const Size(
                AppConstants.designWidth,
                AppConstants.designHeight,
              ),
              builder: (_, _) => MaterialApp(
                theme: theme,
                locale: locale,
                supportedLocales: AppLocalizations.supportedLocales,
                localizationsDelegates: AppLocalizations.localizationsDelegates,
                home: SearchResultsPage(criteria: noDirectCriteria),
              ),
            ),
          );
        }

        await tester.pumpWidget(buildResults(const Locale('en'), AppTheme.light));
        await tester.pump();
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 250)),
        );
        await tester.pumpAndSettle();

        expect(find.text('No Direct Buses Available'), findsOneWidget);
        expect(find.text('Find Transit Journey'), findsOneWidget);

        getIt<LocaleBloc>().add(const LocaleChanged('bn'));
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 100)),
        );
        await tester.pumpWidget(buildResults(const Locale('bn'), AppTheme.dark));
        for (var i = 0; i < 3; i++) {
          await tester.pump();
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 300)),
          );
        }
        await tester.pumpAndSettle();

        expect(find.text('কোনো সরাসরি বাস পাওয়া যায়নি'), findsOneWidget);
        expect(find.text('ট্রানজিট যাত্রা খুঁজুন'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'ConnectionDetailsPage displays Transit Details, Transfer Point & Rules, and Transit waiting time',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(1125, 2436);
        tester.view.devicePixelRatio = 3.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final criteria = SearchCriteria(
          originStop: const StopEntity(
            id: 'stop_dac',
            cityCode: 'DAC',
            name: 'Dhaka',
            isPopular: true,
            isTransferHub: false,
          ),
          destinationStop: const StopEntity(
            id: 'stop_bgr',
            cityCode: 'BGR',
            name: 'Bogura',
            isPopular: false,
            isTransferHub: false,
          ),
          journeyDate: DateTime.now().add(const Duration(days: 1)),
          passengers: const PassengerBreakdown(adults: 1),
        );

        await tester.pumpWidget(
          MultiBlocProvider(
            providers: <BlocProvider<dynamic>>[
              BlocProvider<LocaleBloc>.value(value: getIt<LocaleBloc>()),
              BlocProvider<SessionBloc>.value(value: getIt<SessionBloc>()),
            ],
            child: ScreenUtilInit(
              designSize: const Size(
                AppConstants.designWidth,
                AppConstants.designHeight,
              ),
              builder: (_, _) => MaterialApp(
                theme: AppTheme.light,
                locale: const Locale('en'),
                supportedLocales: AppLocalizations.supportedLocales,
                localizationsDelegates: AppLocalizations.localizationsDelegates,
                home: ConnectionDetailsPage(
                  args: ConnectionDetailsArgs(
                    leg1TripId: 'trip_dac_rnp_d0',
                    leg2TripId: 'trip_rnp_bgr_d0',
                    criteria: criteria,
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 250)),
        );
        await tester.pumpAndSettle();

        expect(find.text('Transit Details'), findsOneWidget);
        expect(find.text('Transfer Point & Rules'), findsOneWidget);
        expect(find.text('Transfer Point: Rangpur'), findsOneWidget);
        expect(find.textContaining('Transit waiting time:'), findsOneWidget);
        expect(
          find.text('Transit Journey tickets cannot use Ticket Flex in this demo.'),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      },
    );
  });
}
