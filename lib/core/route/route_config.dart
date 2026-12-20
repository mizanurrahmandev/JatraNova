import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:injectable/injectable.dart';
import 'package:jatra_nova/core/constants/app_spacing.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/core/utils/session_bloc.dart';
import 'package:jatra_nova/core/utils/session_state.dart';
import 'package:jatra_nova/core/widgets/error_view.dart';
import 'package:jatra_nova/core/widgets/main_shell_page.dart';
import 'package:jatra_nova/features/authentication/presentation/pages/forgot_password_page.dart';
import 'package:jatra_nova/features/authentication/presentation/pages/login_page.dart';
import 'package:jatra_nova/features/authentication/presentation/pages/register_page.dart';
import 'package:jatra_nova/features/authentication/presentation/pages/welcome_page.dart';
import 'package:jatra_nova/features/booking/domain/entities/booking_route_args.dart';
import 'package:jatra_nova/features/booking/presentation/pages/booking_review_page.dart';
import 'package:jatra_nova/features/booking/presentation/pages/bus_details_page.dart';
import 'package:jatra_nova/features/booking/presentation/pages/connection_details_page.dart';
import 'package:jatra_nova/features/booking/presentation/pages/passenger_information_page.dart';
import 'package:jatra_nova/features/booking/presentation/pages/seat_selection_page.dart';
import 'package:jatra_nova/features/connecting_journey/presentation/pages/transit_page.dart';
import 'package:jatra_nova/features/handover/domain/entities/ticket_flex_route_args.dart';
import 'package:jatra_nova/features/handover/presentation/pages/notifications_page.dart';
import 'package:jatra_nova/features/handover/presentation/pages/ticket_flex_create_page.dart';
import 'package:jatra_nova/features/handover/presentation/pages/ticket_flex_hub_page.dart';
import 'package:jatra_nova/features/handover/presentation/pages/ticket_flex_incoming_page.dart';
import 'package:jatra_nova/features/home/presentation/pages/home_page.dart';
import 'package:jatra_nova/features/journey_tracking/domain/entities/journey_tracking_route_args.dart';
import 'package:jatra_nova/features/journey_tracking/presentation/pages/journey_tracking_page.dart';
import 'package:jatra_nova/features/onboarding/presentation/pages/language_selection_page.dart';
import 'package:jatra_nova/features/onboarding/presentation/pages/onboarding_page.dart';
import 'package:jatra_nova/features/onboarding/presentation/pages/splash_page.dart';
import 'package:jatra_nova/features/payment/domain/entities/demo_payment_args.dart';
import 'package:jatra_nova/features/payment/presentation/pages/demo_payment_page.dart';
import 'package:jatra_nova/features/saved_passengers/presentation/pages/add_saved_passenger_page.dart';
import 'package:jatra_nova/features/saved_passengers/presentation/pages/edit_saved_passenger_page.dart';
import 'package:jatra_nova/features/saved_passengers/presentation/pages/saved_passengers_page.dart';
import 'package:jatra_nova/features/search/domain/entities/passenger_breakdown.dart';
import 'package:jatra_nova/features/search/domain/entities/search_criteria.dart';
import 'package:jatra_nova/features/search/domain/entities/search_filter_options.dart';
import 'package:jatra_nova/features/search/presentation/pages/filter_sort_page.dart';
import 'package:jatra_nova/features/search/presentation/pages/passengers_page.dart';
import 'package:jatra_nova/features/search/presentation/pages/search_buses_page.dart';
import 'package:jatra_nova/features/search/presentation/pages/search_results_page.dart';
import 'package:jatra_nova/features/search/presentation/pages/select_date_page.dart';
import 'package:jatra_nova/features/search/presentation/pages/select_location_page.dart';
import 'package:jatra_nova/features/settings/presentation/pages/demo_operator_page.dart';
import 'package:jatra_nova/features/settings/presentation/pages/edit_profile_page.dart';
import 'package:jatra_nova/features/settings/presentation/pages/personal_information_page.dart';
import 'package:jatra_nova/features/settings/presentation/pages/profile_page.dart';
import 'package:jatra_nova/features/tickets/domain/entities/e_ticket_entities.dart';
import 'package:jatra_nova/features/tickets/domain/entities/ticket_cancellation_entities.dart';
import 'package:jatra_nova/features/tickets/domain/entities/ticket_details_entities.dart';
import 'package:jatra_nova/features/tickets/presentation/pages/booking_history_page.dart';
import 'package:jatra_nova/features/tickets/presentation/pages/cancel_ticket_page.dart';
import 'package:jatra_nova/features/tickets/presentation/pages/e_ticket_page.dart';
import 'package:jatra_nova/features/tickets/presentation/pages/my_tickets_page.dart';
import 'package:jatra_nova/features/tickets/presentation/pages/refund_status_page.dart';
import 'package:jatra_nova/features/tickets/presentation/pages/ticket_details_page.dart';
import 'package:jatra_nova/l10n/app_localizations.dart';

/// Foundation route configuration using `go_router`.
///
/// Hosts the 3 primary tabs (Home, My Tickets, Profile) inside
/// [StatefulShellRoute.indexedStack] owned by [MainShellPage], while secondary
/// flows render above the shell on [_rootNavigatorKey].
@singleton
class AppRoute {
  AppRoute(
    this._sessionBloc, [
    RouteObserver<PageRoute<dynamic>>? pageRouteObserver,
  ]) : _refreshListenable = _BlocRefreshListenable(_sessionBloc.stream),
       _pageRouteObserver = pageRouteObserver {
    GoRouter.optionURLReflectsImperativeAPIs = true;
    _scopedRouteObserver = _ScopedRouteArgsObserver(
      trackedRoutes: <String, VoidCallback>{
        RoutePath.ticketDetails: _ticketDetailsArgsHolder.clear,
        RoutePath.journeyTracking: _journeyTrackingArgsHolder.clear,
      },
      onRouteRemoved: _scheduleScopedArgsCleanup,
    );
    router = GoRouter(
      navigatorKey: _rootNavigatorKey,
      initialLocation: RoutePath.splash,
      refreshListenable: _refreshListenable,
      observers: <NavigatorObserver>[
        _scopedRouteObserver,
        if (_pageRouteObserver != null) _pageRouteObserver,
      ],
      redirect: (BuildContext context, GoRouterState state) {
        final sessionState = _sessionBloc.state;
        final location = state.matchedLocation;

        if (sessionState.status == SessionStatus.initial) {
          return null;
        }

        if (!sessionState.isAuthenticated &&
            _protectedRoutes.contains(location)) {
          return RoutePath.login;
        }

        if (sessionState.isAuthenticated && location == RoutePath.guestHome) {
          return RoutePath.home;
        }

        return null;
      },
      routes: <RouteBase>[
        GoRoute(
          parentNavigatorKey: _rootNavigatorKey,
          path: RoutePath.splash,
          builder: (_, _) => const SplashPage(),
        ),
        GoRoute(
          parentNavigatorKey: _rootNavigatorKey,
          path: RoutePath.onboarding,
          builder: (_, _) => const OnboardingPage(),
        ),
        GoRoute(
          parentNavigatorKey: _rootNavigatorKey,
          path: RoutePath.onboardingStep2,
          builder: (_, _) => const OnboardingPage(initialPage: 1),
        ),
        GoRoute(
          parentNavigatorKey: _rootNavigatorKey,
          path: RoutePath.onboardingStep3,
          builder: (_, _) => const OnboardingPage(initialPage: 2),
        ),
        GoRoute(
          parentNavigatorKey: _rootNavigatorKey,
          path: RoutePath.languageSelection,
          builder: (_, _) => const LanguageSelectionPage(),
        ),
        GoRoute(
          parentNavigatorKey: _rootNavigatorKey,
          path: RoutePath.welcome,
          builder: (_, _) => const WelcomePage(),
        ),
        GoRoute(
          parentNavigatorKey: _rootNavigatorKey,
          path: RoutePath.login,
          builder: (_, _) => const LoginPage(),
        ),
        GoRoute(
          parentNavigatorKey: _rootNavigatorKey,
          path: RoutePath.forgotPassword,
          builder: (_, _) => const ForgotPasswordPage(),
        ),
        GoRoute(
          parentNavigatorKey: _rootNavigatorKey,
          path: RoutePath.register,
          builder: (_, _) => const RegisterPage(),
        ),
        StatefulShellRoute.indexedStack(
          parentNavigatorKey: _rootNavigatorKey,
          builder:
              (
                BuildContext context,
                GoRouterState state,
                StatefulNavigationShell navigationShell,
              ) => MainShellPage(navigationShell: navigationShell),
          branches: <StatefulShellBranch>[
            StatefulShellBranch(
              initialLocation: RoutePath.guestHome,
              routes: <RouteBase>[
                GoRoute(
                  path: RoutePath.guestHome,
                  builder: (_, _) => const HomePage(),
                ),
                GoRoute(
                  path: RoutePath.home,
                  builder: (_, _) => const HomePage(),
                ),
              ],
            ),
            StatefulShellBranch(
              initialLocation: RoutePath.myTickets,
              routes: <RouteBase>[
                GoRoute(
                  path: RoutePath.myTickets,
                  builder: (BuildContext context, _) => const MyTicketsPage(),
                ),
              ],
            ),
            StatefulShellBranch(
              initialLocation: RoutePath.profile,
              routes: <RouteBase>[
                GoRoute(
                  path: RoutePath.profile,
                  builder: (BuildContext context, _) => const ProfilePage(),
                ),
              ],
            ),
          ],
        ),
        GoRoute(
          parentNavigatorKey: _rootNavigatorKey,
          path: RoutePath.search,
          builder: (_, GoRouterState state) => SearchBusesPage(
            initialCriteria: state.extra is SearchCriteria
                ? state.extra! as SearchCriteria
                : null,
          ),
        ),
        GoRoute(
          parentNavigatorKey: _rootNavigatorKey,
          path: RoutePath.selectLocation,
          builder: (_, GoRouterState state) => SelectLocationPage(
            args: state.extra is SelectLocationArgs
                ? state.extra! as SelectLocationArgs
                : const SelectLocationArgs(field: SelectLocationField.from),
          ),
        ),
        GoRoute(
          parentNavigatorKey: _rootNavigatorKey,
          path: RoutePath.selectDate,
          builder: (_, GoRouterState state) => SelectDatePage(
            initialDate: state.extra is DateTime
                ? state.extra! as DateTime
                : null,
          ),
        ),
        GoRoute(
          parentNavigatorKey: _rootNavigatorKey,
          path: RoutePath.passengers,
          builder: (_, GoRouterState state) => PassengersPage(
            initialBreakdown: state.extra is PassengerBreakdown
                ? state.extra! as PassengerBreakdown
                : const PassengerBreakdown(),
          ),
        ),
        GoRoute(
          parentNavigatorKey: _rootNavigatorKey,
          path: RoutePath.searchResults,
          builder: (BuildContext context, GoRouterState state) {
            if (state.extra is SearchResultsArgs) {
              final args = state.extra! as SearchResultsArgs;
              return SearchResultsPage(
                criteria: args.criteria,
                initialFilter: args.initialFilter,
              );
            }
            if (state.extra is SearchCriteria) {
              return SearchResultsPage(
                criteria: state.extra! as SearchCriteria,
              );
            }
            return _TemporaryDestinationPage(
              title: AppLocalizations.of(
                context,
              )!.searchResultsPlaceholderTitle,
            );
          },
        ),
        GoRoute(
          parentNavigatorKey: _rootNavigatorKey,
          path: RoutePath.searchFilter,
          builder: (_, GoRouterState state) => FilterSortPage(
            args: state.extra is SearchFilterArgs
                ? state.extra! as SearchFilterArgs
                : const SearchFilterArgs(options: SearchFilterOptions()),
          ),
        ),
        GoRoute(
          parentNavigatorKey: _rootNavigatorKey,
          path: RoutePath.busDetails,
          builder: (BuildContext context, GoRouterState state) {
            if (state.extra is BusDetailsArgs) {
              return BusDetailsPage(args: state.extra! as BusDetailsArgs);
            }
            return _TemporaryDestinationPage(
              title: AppLocalizations.of(context)!.busDetailsTitle,
            );
          },
        ),
        GoRoute(
          parentNavigatorKey: _rootNavigatorKey,
          path: RoutePath.connectionDetails,
          builder: (BuildContext context, GoRouterState state) {
            if (state.extra is ConnectionDetailsArgs) {
              return ConnectionDetailsPage(
                args: state.extra! as ConnectionDetailsArgs,
              );
            }
            return _TemporaryDestinationPage(
              title: AppLocalizations.of(context)!.connectionDetailsTitle,
            );
          },
        ),
        GoRoute(
          parentNavigatorKey: _rootNavigatorKey,
          path: RoutePath.seatSelection,
          builder: (BuildContext context, GoRouterState state) {
            if (state.extra is SeatSelectionArgs) {
              return SeatSelectionPage(args: state.extra! as SeatSelectionArgs);
            }
            return _TemporaryDestinationPage(
              title: AppLocalizations.of(context)!.seatSelectionTitle,
            );
          },
        ),
        GoRoute(
          parentNavigatorKey: _rootNavigatorKey,
          path: RoutePath.passengerInfo,
          builder: (BuildContext context, GoRouterState state) {
            final l10n = AppLocalizations.of(context)!;
            final extra = state.extra;
            if (extra is PassengerInfoArgs && extra.isValid) {
              return PassengerInformationPage(args: extra);
            }
            return _InvalidRouteArgsPage(title: l10n.passengerDetailsTitle);
          },
        ),
        GoRoute(
          parentNavigatorKey: _rootNavigatorKey,
          path: RoutePath.bookingReview,
          builder: (BuildContext context, GoRouterState state) {
            final l10n = AppLocalizations.of(context)!;
            final extra = state.extra;
            if (extra is BookingReviewArgs && extra.isValid) {
              return BookingReviewPage(args: extra);
            }
            return _InvalidRouteArgsPage(title: l10n.bookingReviewTitle);
          },
        ),
        GoRoute(
          parentNavigatorKey: _rootNavigatorKey,
          path: RoutePath.demoPayment,
          builder: (BuildContext context, GoRouterState state) {
            final l10n = AppLocalizations.of(context)!;
            final extra = state.extra;
            if (extra is DemoPaymentArgs && extra.isValid) {
              return DemoPaymentPage(args: extra);
            }
            return _InvalidRouteArgsPage(title: l10n.demoPaymentTitle);
          },
        ),
        GoRoute(
          parentNavigatorKey: _rootNavigatorKey,
          path: RoutePath.eTicket,
          builder: (BuildContext context, GoRouterState state) {
            final l10n = AppLocalizations.of(context)!;
            final extra = state.extra;
            if (extra is ETicketViewerArgs && extra.isValid) {
              return ETicketPage(args: extra);
            }
            return _InvalidRouteArgsPage(title: l10n.eTicketTitle);
          },
        ),
        GoRoute(
          parentNavigatorKey: _rootNavigatorKey,
          path: RoutePath.ticketDetails,
          pageBuilder: (BuildContext context, GoRouterState state) {
            final l10n = AppLocalizations.of(context)!;
            final resolvedArgs = _resolveScopedArgs<TicketDetailsArgs>(
              holder: _ticketDetailsArgsHolder,
              routePath: RoutePath.ticketDetails,
              state: state,
              isValid: (TicketDetailsArgs args) => args.isValid,
              sanitizeForAuth: (TicketDetailsArgs args) =>
                  TicketDetailsArgs(ticketNumber: args.ticketNumber),
            );
            if (resolvedArgs != null) {
              return MaterialPage<void>(
                key: state.pageKey,
                name: RoutePath.ticketDetails,
                child: TicketDetailsPage(args: resolvedArgs),
              );
            }
            return MaterialPage<void>(
              key: state.pageKey,
              name: _invalidTicketDetailsRouteName,
              child: _InvalidRouteArgsPage(title: l10n.ticketDetailsTitle),
            );
          },
        ),
        GoRoute(
          parentNavigatorKey: _rootNavigatorKey,
          path: RoutePath.cancelTicket,
          builder: (BuildContext context, GoRouterState state) {
            final l10n = AppLocalizations.of(context)!;
            final extra = state.extra;
            if (extra is CancelTicketArgs && extra.isValid) {
              return CancelTicketPage(args: extra);
            }
            return _InvalidRouteArgsPage(title: l10n.cancelTicketTitle);
          },
        ),
        GoRoute(
          parentNavigatorKey: _rootNavigatorKey,
          path: RoutePath.refundStatus,
          builder: (BuildContext context, GoRouterState state) {
            final l10n = AppLocalizations.of(context)!;
            final extra = state.extra;
            if (extra is RefundStatusArgs && extra.isValid) {
              return RefundStatusPage(args: extra);
            }
            return _InvalidRouteArgsPage(title: l10n.refundStatusTitle);
          },
        ),
        GoRoute(
          parentNavigatorKey: _rootNavigatorKey,
          path: RoutePath.journeyTracking,
          pageBuilder: (BuildContext context, GoRouterState state) {
            final l10n = AppLocalizations.of(context)!;
            final resolvedArgs = _resolveScopedArgs<JourneyTrackingArgs>(
              holder: _journeyTrackingArgsHolder,
              routePath: RoutePath.journeyTracking,
              state: state,
              isValid: (JourneyTrackingArgs args) => args.isValid,
              sanitizeForAuth: (JourneyTrackingArgs args) =>
                  JourneyTrackingArgs(ticketNumber: args.ticketNumber),
            );
            if (resolvedArgs != null) {
              return MaterialPage<void>(
                key: state.pageKey,
                name: RoutePath.journeyTracking,
                child: JourneyTrackingPage(args: resolvedArgs),
              );
            }
            return MaterialPage<void>(
              key: state.pageKey,
              name: _invalidJourneyTrackingRouteName,
              child: _InvalidRouteArgsPage(title: l10n.journeyTrackingTitle),
            );
          },
        ),
        GoRoute(
          parentNavigatorKey: _rootNavigatorKey,
          path: RoutePath.editProfile,
          builder: (BuildContext context, _) => const EditProfilePage(),
        ),
        GoRoute(
          parentNavigatorKey: _rootNavigatorKey,
          path: RoutePath.personalInfo,
          builder: (BuildContext context, _) => const PersonalInformationPage(),
        ),
        GoRoute(
          parentNavigatorKey: _rootNavigatorKey,
          path: RoutePath.savedPassengers,
          builder: (BuildContext context, _) => const SavedPassengersPage(),
        ),
        GoRoute(
          parentNavigatorKey: _rootNavigatorKey,
          path: RoutePath.addSavedPassenger,
          builder: (BuildContext context, _) => const AddSavedPassengerPage(),
        ),
        GoRoute(
          parentNavigatorKey: _rootNavigatorKey,
          path: RoutePath.editSavedPassenger,
          builder: (BuildContext context, GoRouterState state) =>
              EditSavedPassengerPage(
                passengerId: state.extra is String
                    ? state.extra! as String
                    : '',
              ),
        ),
        GoRoute(
          parentNavigatorKey: _rootNavigatorKey,
          path: RoutePath.myBookings,
          builder: (BuildContext context, _) => const BookingHistoryPage(),
        ),
        GoRoute(
          parentNavigatorKey: _rootNavigatorKey,
          path: RoutePath.notificationPreferences,
          builder: (BuildContext context, _) => _TemporaryDestinationPage(
            title: AppLocalizations.of(context)!.notificationPreferencesTitle,
          ),
        ),
        GoRoute(
          parentNavigatorKey: _rootNavigatorKey,
          path: RoutePath.accountManagement,
          builder: (BuildContext context, _) => _TemporaryDestinationPage(
            title: AppLocalizations.of(context)!.accountManagementTitle,
          ),
        ),
        GoRoute(
          parentNavigatorKey: _rootNavigatorKey,
          path: RoutePath.helpSupport,
          builder: (BuildContext context, _) => _TemporaryDestinationPage(
            title: AppLocalizations.of(context)!.helpAndSupportTitle,
          ),
        ),
        GoRoute(
          parentNavigatorKey: _rootNavigatorKey,
          path: RoutePath.about,
          builder: (BuildContext context, _) => _TemporaryDestinationPage(
            title: AppLocalizations.of(context)!.aboutJatraNovaTitle,
          ),
        ),
        GoRoute(
          parentNavigatorKey: _rootNavigatorKey,
          path: RoutePath.privacyPolicy,
          builder: (BuildContext context, _) => _TemporaryDestinationPage(
            title: AppLocalizations.of(context)!.privacyPolicyTitle,
          ),
        ),
        GoRoute(
          parentNavigatorKey: _rootNavigatorKey,
          path: RoutePath.termsConditions,
          builder: (BuildContext context, _) => _TemporaryDestinationPage(
            title: AppLocalizations.of(context)!.termsAndConditions,
          ),
        ),
        GoRoute(
          parentNavigatorKey: _rootNavigatorKey,
          path: RoutePath.notifications,
          builder: (BuildContext context, _) => const NotificationsPage(),
        ),
        GoRoute(
          parentNavigatorKey: _rootNavigatorKey,
          path: RoutePath.connectingJourney,
          builder: (BuildContext context, GoRouterState state) => TransitPage(
            initialCriteria: state.extra is SearchCriteria
                ? state.extra! as SearchCriteria
                : null,
          ),
        ),
        GoRoute(
          parentNavigatorKey: _rootNavigatorKey,
          path: RoutePath.exchange,
          builder: (BuildContext context, GoRouterState state) {
            final extra = state.extra;
            return TicketFlexHubPage(
              args: extra is TicketFlexHubArgs
                  ? extra
                  : const TicketFlexHubArgs(),
            );
          },
        ),
        GoRoute(
          parentNavigatorKey: _rootNavigatorKey,
          path: RoutePath.ticketFlexCreate,
          builder: (BuildContext context, GoRouterState state) {
            final l10n = AppLocalizations.of(context)!;
            final extra = state.extra;
            if (extra is TicketFlexCreateArgs && extra.isValid) {
              return TicketFlexCreatePage(args: extra);
            }
            return _InvalidRouteArgsPage(title: l10n.ticketFlexCreateTitle);
          },
        ),
        GoRoute(
          parentNavigatorKey: _rootNavigatorKey,
          path: RoutePath.ticketFlexIncoming,
          builder: (BuildContext context, GoRouterState state) {
            final extra = state.extra;
            return TicketFlexIncomingPage(
              args: extra is TicketFlexIncomingArgs
                  ? extra
                  : const TicketFlexIncomingArgs(),
            );
          },
        ),
        GoRoute(
          parentNavigatorKey: _rootNavigatorKey,
          path: RoutePath.demoOperator,
          builder: (BuildContext context, _) => const DemoOperatorPage(),
        ),
      ],
    );
  }

  static const String _invalidJourneyTrackingRouteName =
      '${RoutePath.journeyTracking}/invalid-args';
  static const String _invalidTicketDetailsRouteName =
      '${RoutePath.ticketDetails}/invalid-args';

  final GlobalKey<NavigatorState> _rootNavigatorKey = GlobalKey<NavigatorState>(
    debugLabel: 'root',
  );
  final SessionBloc _sessionBloc;
  final RouteObserver<PageRoute<dynamic>>? _pageRouteObserver;
  final _BlocRefreshListenable _refreshListenable;
  final _ScopedRouteArgsHolder<TicketDetailsArgs> _ticketDetailsArgsHolder =
      _ScopedRouteArgsHolder<TicketDetailsArgs>();
  final _ScopedRouteArgsHolder<JourneyTrackingArgs> _journeyTrackingArgsHolder =
      _ScopedRouteArgsHolder<JourneyTrackingArgs>();
  late final _ScopedRouteArgsObserver _scopedRouteObserver;
  late final GoRouter router;
  bool _isDisposed = false;

  T? _resolveScopedArgs<T>({
    required _ScopedRouteArgsHolder<T> holder,
    required String routePath,
    required GoRouterState state,
    required bool Function(T args) isValid,
    required T Function(T args) sanitizeForAuth,
  }) {
    final matches = router.routerDelegate.currentConfiguration.matches;
    final matchCount = matches
        .where((RouteMatchBase match) => match.matchedLocation == routePath)
        .length;
    return holder.resolve(
      extra: state.extra,
      isAuthenticated: _sessionBloc.state.isAuthenticated,
      isStackedDuplicatePushWithoutExtra:
          state.extra == null && matchCount > 1,
      isValid: isValid,
      sanitizeForAuth: sanitizeForAuth,
    );
  }

  void _scheduleScopedArgsCleanup(String routeName) {
    scheduleMicrotask(() {
      if (_isDisposed) {
        return;
      }
      if (!_scopedRouteObserver.hasActiveRoutesFor(routeName)) {
        if (routeName == RoutePath.ticketDetails) {
          _ticketDetailsArgsHolder.clear();
        } else if (routeName == RoutePath.journeyTracking) {
          _journeyTrackingArgsHolder.clear();
        }
      }
    });
  }

  static const Set<String> _protectedRoutes = <String>{
    RoutePath.home,
    RoutePath.notifications,
    RoutePath.exchange,
    RoutePath.ticketFlexCreate,
    RoutePath.ticketFlexIncoming,
    RoutePath.demoOperator,
    RoutePath.editProfile,
    RoutePath.personalInfo,
    RoutePath.savedPassengers,
    RoutePath.addSavedPassenger,
    RoutePath.editSavedPassenger,
    RoutePath.myBookings,
    RoutePath.cancelTicket,
    RoutePath.refundStatus,
    RoutePath.notificationPreferences,
    RoutePath.accountManagement,
  };

  @disposeMethod
  void dispose() {
    _isDisposed = true;
    _ticketDetailsArgsHolder.clear();
    _journeyTrackingArgsHolder.clear();
    _scopedRouteObserver.clear();
    _refreshListenable.dispose();
    router.dispose();
  }
}

class _ScopedRouteArgsHolder<T> {
  T? _activeArgs;
  bool _isRouteActive = false;

  T? resolve({
    required Object? extra,
    required bool isAuthenticated,
    required bool isStackedDuplicatePushWithoutExtra,
    required bool Function(T args) isValid,
    required T Function(T args) sanitizeForAuth,
  }) {
    if (extra != null) {
      if (extra is T && isValid(extra as T)) {
        final typed = extra as T;
        final sanitized = isAuthenticated ? sanitizeForAuth(typed) : typed;
        _activeArgs = sanitized;
        _isRouteActive = true;
        return sanitized;
      }
      clear();
      return null;
    }

    if (isStackedDuplicatePushWithoutExtra) {
      return null;
    }

    if (_isRouteActive && _activeArgs != null && isValid(_activeArgs as T)) {
      final current = _activeArgs as T;
      final sanitized = isAuthenticated ? sanitizeForAuth(current) : current;
      _activeArgs = sanitized;
      return sanitized;
    }
    return null;
  }

  void clear() {
    _activeArgs = null;
    _isRouteActive = false;
  }
}

class _ScopedRouteArgsObserver extends NavigatorObserver {
  _ScopedRouteArgsObserver({
    required this.trackedRoutes,
    required this.onRouteRemoved,
  });

  final Map<String, VoidCallback> trackedRoutes;
  final ValueChanged<String> onRouteRemoved;
  final Map<String, Set<Route<dynamic>>> _activeRoutesByName =
      <String, Set<Route<dynamic>>>{};

  bool hasActiveRoutesFor(String routeName) =>
      _activeRoutesByName[routeName]?.isNotEmpty ?? false;

  void clear() {
    _activeRoutesByName.clear();
  }

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    final name = route.settings.name;
    if (name != null && trackedRoutes.containsKey(name)) {
      _activeRoutesByName.putIfAbsent(name, () => <Route<dynamic>>{}).add(route);
    }
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    final name = route.settings.name;
    if (name == null || !trackedRoutes.containsKey(name)) {
      return;
    }
    final active = _activeRoutesByName[name];
    if (active != null && active.remove(route) && active.isEmpty) {
      trackedRoutes[name]!();
    }
  }

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) {
    final name = route.settings.name;
    if (name == null || !trackedRoutes.containsKey(name)) {
      return;
    }
    final active = _activeRoutesByName[name];
    if (active != null && active.remove(route) && active.isEmpty) {
      onRouteRemoved(name);
    }
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    final oldName = oldRoute?.settings.name;
    if (oldName != null && trackedRoutes.containsKey(oldName)) {
      _activeRoutesByName[oldName]?.remove(oldRoute);
    }
    final newName = newRoute?.settings.name;
    if (newName != null && trackedRoutes.containsKey(newName)) {
      _activeRoutesByName
          .putIfAbsent(newName, () => <Route<dynamic>>{})
          .add(newRoute!);
    }
    for (final entry in trackedRoutes.entries) {
      if (!hasActiveRoutesFor(entry.key)) {
        entry.value();
      }
    }
  }
}

class _TemporaryDestinationPage extends StatelessWidget {
  const _TemporaryDestinationPage({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: Text(title),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () {
            final router = GoRouter.maybeOf(context);
            if (router != null && router.canPop()) {
              router.pop();
            } else {
              router?.go(RoutePath.profile);
            }
          },
        ),
      ),
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.xl),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Container(
                  width: 64,
                  height: 64,
                  decoration: BoxDecoration(
                    color: colorScheme.primaryContainer,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.upcoming_outlined,
                    size: 30,
                    color: colorScheme.primary,
                  ),
                ),
                AppSpacing.verticalLg,
                Text(
                  title,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.headlineSmall?.copyWith(
                    color: colorScheme.onSurface,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                AppSpacing.verticalSm,
                Text(
                  l10n.comingSoonSubtitle,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _InvalidRouteArgsPage extends StatelessWidget {
  const _InvalidRouteArgsPage({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Scaffold(
      appBar: AppBar(
        title: Text(title),
        leading: IconButton(
          key: const Key('invalid_route_args_back_button'),
          icon: const Icon(Icons.arrow_back),
          onPressed: () {
            final router = GoRouter.maybeOf(context);
            if (router != null && router.canPop()) {
              router.pop();
            } else {
              router?.go(RoutePath.guestHome);
            }
          },
        ),
      ),
      body: ErrorView(
        key: const Key('invalid_route_args_error_view'),
        failureType: FailureType.validation,
        message: l10n.errorValidation,
      ),
    );
  }
}

class _BlocRefreshListenable extends ChangeNotifier {
  _BlocRefreshListenable(Stream<dynamic> stream) {
    _subscription = stream.asBroadcastStream().listen((_) => notifyListeners());
  }

  late final StreamSubscription<dynamic> _subscription;

  @override
  void dispose() {
    _subscription.cancel();
    super.dispose();
  }
}

/// Route path constants for the application.
abstract final class RoutePath {
  static const String splash = '/';
  static const String onboarding = '/onboarding';
  static const String onboardingStep2 = '/onboarding/step-2';
  static const String onboardingStep3 = '/onboarding/step-3';
  static const String languageSelection = '/language-selection';
  static const String welcome = '/welcome';
  static const String login = '/login';
  static const String forgotPassword = '/forgot-password';
  static const String register = '/register';
  static const String guestHome = '/guest-home';
  static const String home = '/home';
  static const String search = '/search';
  static const String selectLocation = '/search/location';
  static const String selectDate = '/search/date';
  static const String passengers = '/search/passengers';
  static const String searchResults = '/search-results';
  static const String searchFilter = '/search-results/filter';
  static const String busDetails = '/bus-details';
  static const String connectionDetails = '/connection-details';
  static const String seatSelection = '/seat-selection';
  static const String passengerInfo = '/passenger-info';
  static const String bookingReview = '/booking-review';
  static const String demoPayment = '/demo-payment';
  static const String eTicket = '/e-ticket';
  static const String ticketDetails = '/ticket-details';
  static const String cancelTicket = '/cancel-ticket';
  static const String refundStatus = '/refund-status';
  static const String journeyTracking = '/journey-tracking';
  static const String myTickets = '/my-tickets';
  static const String profile = '/profile';
  static const String editProfile = '/profile/edit';
  static const String personalInfo = '/profile/personal-info';
  static const String savedPassengers = '/saved-passengers';
  static const String addSavedPassenger = '/saved-passengers/add';
  static const String editSavedPassenger = '/saved-passengers/edit';
  static const String myBookings = '/my-bookings';
  static const String notificationPreferences =
      '/profile/notification-preferences';
  static const String accountManagement = '/profile/account-management';
  static const String helpSupport = '/help-support';
  static const String about = '/about';
  static const String privacyPolicy = '/privacy-policy';
  static const String termsConditions = '/terms-conditions';
  static const String notifications = '/notifications';
  static const String connectingJourney = '/connecting-journey';
  static const String exchange = '/exchange';
  static const String ticketFlexCreate = '/ticket-flex/create';
  static const String ticketFlexIncoming = '/ticket-flex/incoming';
  static const String demoOperator = '/settings/demo-operator';
}
