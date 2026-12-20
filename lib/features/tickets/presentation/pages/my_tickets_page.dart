import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:jatra_nova/core/constants/app_constants.dart';
import 'package:jatra_nova/core/constants/app_spacing.dart';
import 'package:jatra_nova/core/di/injection.dart';
import 'package:jatra_nova/core/localization/bus_type_l10n.dart';
import 'package:jatra_nova/core/localization/locale_bloc.dart';
import 'package:jatra_nova/core/localization/locale_state.dart';
import 'package:jatra_nova/core/route/route_config.dart';
import 'package:jatra_nova/core/theme/app_text_styles.dart';
import 'package:jatra_nova/core/utils/session_bloc.dart';
import 'package:jatra_nova/core/utils/session_state.dart';
import 'package:jatra_nova/core/utils/ticket_mutation_signal.dart';
import 'package:jatra_nova/core/widgets/app_card.dart';
import 'package:jatra_nova/core/widgets/app_primary_button.dart';
import 'package:jatra_nova/core/widgets/app_secondary_button.dart';
import 'package:jatra_nova/core/widgets/app_status_badge.dart';
import 'package:jatra_nova/features/journey_tracking/domain/entities/journey_tracking_route_args.dart';
import 'package:jatra_nova/features/tickets/domain/entities/e_ticket_entities.dart';
import 'package:jatra_nova/features/tickets/domain/entities/guest_ticket_entities.dart';
import 'package:jatra_nova/features/tickets/domain/entities/ticket_details_entities.dart';
import 'package:jatra_nova/features/tickets/presentation/bloc/my_tickets_bloc.dart';
import 'package:jatra_nova/features/tickets/presentation/bloc/my_tickets_event.dart';
import 'package:jatra_nova/features/tickets/presentation/bloc/my_tickets_state.dart';
import 'package:jatra_nova/features/tickets/presentation/bloc/tickets_bloc.dart';
import 'package:jatra_nova/features/tickets/presentation/bloc/tickets_event.dart';
import 'package:jatra_nova/features/tickets/presentation/bloc/tickets_state.dart';
import 'package:jatra_nova/features/tickets/presentation/widgets/authenticated_my_tickets_body.dart';
import 'package:jatra_nova/l10n/app_localizations.dart';

/// Shared My Tickets screen for both Guest and Authenticated users.
///
/// Guests look up a single ticket via Ticket Number + canonical mobile number
/// (`TicketsBloc`), while signed-in passengers manage their Upcoming,
/// Completed, and History tickets through [MyTicketsBloc].
class MyTicketsPage extends StatelessWidget {
  const MyTicketsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final languageCode = context.read<LocaleBloc>().state.locale.languageCode;
    return MultiBlocProvider(
      providers: <BlocProvider<dynamic>>[
        BlocProvider<TicketsBloc>(create: (_) => getIt<TicketsBloc>()),
        BlocProvider<MyTicketsBloc>(
          create: (_) =>
              getIt<MyTicketsBloc>()
                ..add(MyTicketsStarted(languageCode: languageCode)),
        ),
      ],
      child: const _MyTicketsView(),
    );
  }
}

class _MyTicketsView extends StatefulWidget {
  const _MyTicketsView();

  @override
  State<_MyTicketsView> createState() => _MyTicketsViewState();
}

class _MyTicketsViewState extends State<_MyTicketsView> {
  final TextEditingController _ticketNumberController = TextEditingController();
  final TextEditingController _mobileController = TextEditingController();
  final FocusNode _mobileFocusNode = FocusNode();
  TicketMutationSignal? _mutationSignal;

  @override
  void initState() {
    super.initState();
    if (getIt.isRegistered<TicketMutationSignal>()) {
      _mutationSignal = getIt<TicketMutationSignal>()
        ..addListener(_onTicketsMutated);
    }
  }

  void _onTicketsMutated() {
    if (!mounted) {
      return;
    }
    if (context.read<SessionBloc>().state.isAuthenticated) {
      final localeCode = context.read<LocaleBloc>().state.locale.languageCode;
      context.read<MyTicketsBloc>().add(
        MyTicketsRefreshRequested(languageCode: localeCode),
      );
    }
  }

  @override
  void dispose() {
    _mutationSignal?.removeListener(_onTicketsMutated);
    _ticketNumberController.dispose();
    _mobileController.dispose();
    _mobileFocusNode.dispose();
    super.dispose();
  }

  void _submitLookup(BuildContext context) {
    final languageCode = context.read<LocaleBloc>().state.locale.languageCode;
    context.read<TicketsBloc>().add(
      GuestTicketLookupSubmitted(
        ticketNumber: _ticketNumberController.text,
        mobileNumber: _mobileController.text,
        languageCode: languageCode,
      ),
    );
  }

  void _resetLookup(BuildContext context) {
    _ticketNumberController.clear();
    _mobileController.clear();
    context.read<TicketsBloc>().add(const GuestTicketLookupReset());
  }

  String? _resolveTicketNumberError(
    AppLocalizations l10n,
    TicketNumberValidationError? error,
  ) {
    switch (error) {
      case TicketNumberValidationError.required:
        return l10n.ticketNumberRequiredError;
      case null:
        return null;
    }
  }

  String? _resolveMobileError(
    AppLocalizations l10n,
    TicketMobileValidationError? error,
  ) {
    switch (error) {
      case TicketMobileValidationError.required:
        return l10n.phoneRequiredError;
      case TicketMobileValidationError.invalid:
        return l10n.phoneInvalidError;
      case null:
        return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isAuthenticated = context.watch<SessionBloc>().state.isAuthenticated;
    final localeCode = context.watch<LocaleBloc>().state.locale.languageCode;

    return MultiBlocListener(
      listeners: <BlocListener<dynamic, dynamic>>[
        BlocListener<SessionBloc, SessionState>(
          listenWhen: (SessionState prev, SessionState curr) {
            final prevIsAuth = prev.isAuthenticated;
            final currIsAuth = curr.isAuthenticated;
            final prevUser = prev.userId?.trim();
            final currUser = curr.userId?.trim();
            return (prevIsAuth || currIsAuth) &&
                (prevIsAuth != currIsAuth || prevUser != currUser);
          },
          listener: (BuildContext context, SessionState _) {
            _ticketNumberController.clear();
            _mobileController.clear();
            if (_mobileFocusNode.hasFocus) {
              _mobileFocusNode.unfocus();
            }
          },
        ),
        BlocListener<LocaleBloc, LocaleState>(
          listenWhen: (LocaleState prev, LocaleState curr) =>
              prev.locale.languageCode != curr.locale.languageCode,
          listener: (BuildContext context, LocaleState localeState) {
            final nextLang = localeState.locale.languageCode;
            if (context.read<SessionBloc>().state.isAuthenticated) {
              context.read<MyTicketsBloc>().add(
                MyTicketsLocaleRefreshed(nextLang),
              );
              return;
            }
            final ticketsBloc = context.read<TicketsBloc>();
            if (ticketsBloc.state.status == TicketsLookupStatus.found) {
              ticketsBloc.add(GuestTicketLocaleRefreshed(nextLang));
            }
          },
        ),
      ],
      child: Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: false,
          title: Text(l10n.navMyTickets),
          actions: <Widget>[
            if (isAuthenticated) ...<Widget>[
              IconButton(
                key: const Key('my_tickets_booking_history_button'),
                icon: const Icon(Icons.history_rounded),
                tooltip: l10n.bookingHistoryTitle,
                onPressed: () =>
                    GoRouter.maybeOf(context)?.push(RoutePath.myBookings),
              ),
              BlocSelector<MyTicketsBloc, MyTicketsState, bool>(
                selector: (MyTicketsState s) => s.isLoading,
                builder: (BuildContext context, bool isLoading) {
                  return IconButton(
                    key: const Key('my_tickets_refresh_icon_button'),
                    icon: const Icon(Icons.refresh_rounded),
                    tooltip: l10n.myTicketsRefreshTooltip,
                    onPressed: isLoading
                        ? null
                        : () => context.read<MyTicketsBloc>().add(
                            MyTicketsRefreshRequested(languageCode: localeCode),
                          ),
                  );
                },
              ),
            ],
          ],
        ),
        body: SafeArea(
          child: isAuthenticated
              ? AuthenticatedMyTicketsBody(localeCode: localeCode)
              : SingleChildScrollView(
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  padding: EdgeInsets.all(AppSpacing.lg.w),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 680.0),
                      child: BlocBuilder<TicketsBloc, TicketsState>(
                        builder: (BuildContext context, TicketsState state) {
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: <Widget>[
                              Text(
                                l10n.guestTicketLookupTitle,
                                style: AppTextStyles.headline(context),
                              ),
                              AppSpacing.verticalXs,
                              Text(
                                l10n.guestTicketLookupSubtitle,
                                style: AppTextStyles.bodyMedium(
                                  context,
                                ).copyWith(color: colorScheme.onSurfaceVariant),
                              ),
                              AppSpacing.verticalLg,
                              AppCard(
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: <Widget>[
                                    TextField(
                                      key: const Key(
                                        'my_tickets_ticket_number_field',
                                      ),
                                      controller: _ticketNumberController,
                                      enabled: !state.isLoading,
                                      textInputAction: TextInputAction.next,
                                      decoration: InputDecoration(
                                        labelText: l10n.ticketNumberLabel,
                                        hintText: l10n.ticketNumberHint,
                                        prefixIcon: const Icon(
                                          Icons.confirmation_number_outlined,
                                        ),
                                        errorText: _resolveTicketNumberError(
                                          l10n,
                                          state.ticketNumberError,
                                        ),
                                      ),
                                      onSubmitted: (_) =>
                                          _mobileFocusNode.requestFocus(),
                                    ),
                                    AppSpacing.verticalMd,
                                    TextField(
                                      key: const Key('my_tickets_mobile_field'),
                                      controller: _mobileController,
                                      focusNode: _mobileFocusNode,
                                      enabled: !state.isLoading,
                                      keyboardType: TextInputType.phone,
                                      textInputAction: TextInputAction.done,
                                      decoration: InputDecoration(
                                        labelText: l10n.phoneHint,
                                        hintText: l10n.phoneHint,
                                        prefixIcon: const Icon(
                                          Icons.phone_rounded,
                                        ),
                                        errorText: _resolveMobileError(
                                          l10n,
                                          state.mobileError,
                                        ),
                                      ),
                                      onSubmitted: (_) =>
                                          _submitLookup(context),
                                    ),
                                    AppSpacing.verticalLg,
                                    Row(
                                      children: <Widget>[
                                        Expanded(
                                          child: AppPrimaryButton(
                                            key: const Key(
                                              'my_tickets_lookup_button',
                                            ),
                                            label: l10n.lookupTicketButton,
                                            onPressed: state.isLoading
                                                ? null
                                                : () => _submitLookup(context),
                                          ),
                                        ),
                                        AppSpacing.horizontalSm,
                                        AppSecondaryButton(
                                          key: const Key(
                                            'my_tickets_clear_button',
                                          ),
                                          label: l10n.clearLookupButton,
                                          expand: false,
                                          onPressed: state.isLoading
                                              ? null
                                              : () => _resetLookup(context),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              AppSpacing.verticalLg,
                              _GuestLookupResultArea(
                                state: state,
                                l10n: l10n,
                                theme: theme,
                                localeCode: localeCode,
                              ),
                            ],
                          );
                        },
                      ),
                    ),
                  ),
                ),
        ),
      ),
    );
  }
}

class _GuestLookupResultArea extends StatelessWidget {
  const _GuestLookupResultArea({
    required this.state,
    required this.l10n,
    required this.theme,
    required this.localeCode,
  });

  final TicketsState state;
  final AppLocalizations l10n;
  final ThemeData theme;
  final String localeCode;

  @override
  Widget build(BuildContext context) {
    switch (state.status) {
      case TicketsLookupStatus.initial:
      case TicketsLookupStatus.validationError:
        return const SizedBox.shrink();
      case TicketsLookupStatus.loading:
        return AppCard(
          key: const Key('my_tickets_loading_indicator'),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              CircularProgressIndicator(color: theme.colorScheme.primary),
              AppSpacing.horizontalMd,
              Flexible(
                child: Text(
                  l10n.lookupTicketLoading,
                  style: AppTextStyles.bodyMedium(
                    context,
                  ).copyWith(color: theme.colorScheme.onSurface),
                ),
              ),
            ],
          ),
        );
      case TicketsLookupStatus.notFound:
        return _NoticeCard(
          cardKey: const Key('my_tickets_not_found_banner'),
          icon: Icons.search_off_rounded,
          message: l10n.ticketNotFoundError,
          color: theme.colorScheme.error,
        );
      case TicketsLookupStatus.revokedExchanged:
        return _NoticeCard(
          cardKey: const Key('my_tickets_revoked_banner'),
          icon: Icons.swap_horiz_rounded,
          message: l10n.ticketRevokedExchangedNotice,
          color: theme.colorScheme.tertiary,
        );
      case TicketsLookupStatus.failure:
        return _NoticeCard(
          cardKey: const Key('my_tickets_error_banner'),
          icon: Icons.error_outline_rounded,
          message: l10n.errorGeneric,
          color: theme.colorScheme.error,
        );
      case TicketsLookupStatus.found:
        final ticket = state.ticket;
        if (ticket == null) {
          return const SizedBox.shrink();
        }
        return _GuestTicketSummaryCard(
          ticket: ticket,
          isTrackingEligible: state.isTrackingEligible,
          l10n: l10n,
          theme: theme,
          localeCode: localeCode,
        );
    }
  }
}

class _NoticeCard extends StatelessWidget {
  const _NoticeCard({
    required this.cardKey,
    required this.icon,
    required this.message,
    required this.color,
  });

  final Key cardKey;
  final IconData icon;
  final String message;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return AppCard(
      key: cardKey,
      borderColor: color.withValues(alpha: 0.45),
      child: Row(
        children: <Widget>[
          Icon(icon, color: color),
          AppSpacing.horizontalMd,
          Expanded(
            child: Text(
              message,
              style: AppTextStyles.bodyMedium(context).copyWith(
                color: colorScheme.onSurface,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _GuestTicketSummaryCard extends StatelessWidget {
  const _GuestTicketSummaryCard({
    required this.ticket,
    required this.isTrackingEligible,
    required this.l10n,
    required this.theme,
    required this.localeCode,
  });

  final GuestTicketEntity ticket;
  final bool isTrackingEligible;
  final AppLocalizations l10n;
  final ThemeData theme;
  final String localeCode;

  String _formatBdt(int minor) {
    final taka = minor ~/ AppConstants.poishaPerTaka;
    return NumberFormat.currency(
      locale: localeCode,
      symbol: '৳',
      decimalDigits: 0,
    ).format(taka);
  }

  String _formatDateTime(DateTime dateTime) {
    return DateFormat.yMMMd(localeCode).add_jm().format(dateTime);
  }

  String _resolveTicketStatus(TicketStatus status) {
    return switch (status) {
      TicketStatus.issued => l10n.ticketStatusIssued,
      TicketStatus.used => l10n.ticketStatusUsed,
      TicketStatus.partiallyUsed => l10n.ticketStatusPartiallyUsed,
      TicketStatus.expired => l10n.ticketStatusExpired,
      TicketStatus.revokedExchanged => l10n.ticketStatusRevokedExchanged,
      TicketStatus.cancelled => l10n.ticketStatusCancelled,
      TicketStatus.invalidated => l10n.ticketStatusInvalidated,
    };
  }

  String _resolveLegStatus(TicketLegBoardingStatus status) {
    return switch (status) {
      TicketLegBoardingStatus.pending => l10n.legStatusPending,
      TicketLegBoardingStatus.boarded => l10n.legStatusBoarded,
      TicketLegBoardingStatus.missed => l10n.legStatusMissed,
      TicketLegBoardingStatus.cancelled => l10n.legStatusCancelled,
      TicketLegBoardingStatus.invalidated => l10n.legStatusInvalidated,
    };
  }

  AppBadgeTone _resolveTicketTone(TicketStatus status) {
    return switch (status) {
      TicketStatus.issued => AppBadgeTone.success,
      TicketStatus.used => AppBadgeTone.info,
      TicketStatus.partiallyUsed ||
      TicketStatus.expired => AppBadgeTone.warning,
      TicketStatus.revokedExchanged ||
      TicketStatus.cancelled ||
      TicketStatus.invalidated => AppBadgeTone.error,
    };
  }

  AppBadgeTone _resolveLegTone(TicketLegBoardingStatus status) {
    return switch (status) {
      TicketLegBoardingStatus.pending => AppBadgeTone.info,
      TicketLegBoardingStatus.boarded => AppBadgeTone.success,
      TicketLegBoardingStatus.missed => AppBadgeTone.warning,
      TicketLegBoardingStatus.cancelled ||
      TicketLegBoardingStatus.invalidated => AppBadgeTone.error,
    };
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = theme.colorScheme;
    final journeyTypeLabel = ticket.bookingType == BookingType.connecting
        ? l10n.filterConnecting
        : l10n.filterDirect;

    return AppCard(
      key: const Key('my_tickets_result_card'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  l10n.ticketSummaryTitle,
                  style: AppTextStyles.cardTitle(context),
                ),
              ),
              AppSpacing.horizontalSm,
              AppStatusBadge(
                label: _resolveTicketStatus(ticket.ticketStatus),
                tone: _resolveTicketTone(ticket.ticketStatus),
              ),
            ],
          ),
          AppSpacing.verticalMd,
          _SummaryRow(
            label: l10n.ticketNumberLabel,
            value: ticket.ticketNumber,
          ),
          _SummaryRow(
            label: l10n.bookingNumberLabel,
            value: ticket.bookingNumber,
          ),
          _SummaryRow(label: l10n.journeyTypeLabel, value: journeyTypeLabel),
          _SummaryRow(label: l10n.passengerNameLabel, value: ticket.holderName),
          _SummaryRow(label: l10n.phoneHint, value: ticket.holderMobile),
          _SummaryRow(
            label: l10n.ticketPriceLabel,
            value: _formatBdt(ticket.originalTicketPriceMinor),
          ),
          _SummaryRow(
            label: l10n.issuedAtLabel,
            value: _formatDateTime(ticket.issuedAt),
          ),
          for (final leg in ticket.legs) ...<Widget>[
            AppSpacing.verticalMd,
            const Divider(),
            AppSpacing.verticalSm,
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    l10n.journeyLegLabel(leg.legOrder),
                    style: AppTextStyles.cardTitle(
                      context,
                    ).copyWith(fontSize: 14.sp),
                  ),
                ),
                AppSpacing.horizontalSm,
                AppStatusBadge(
                  label: _resolveLegStatus(leg.boardingStatus),
                  tone: _resolveLegTone(leg.boardingStatus),
                ),
              ],
            ),
            AppSpacing.verticalXs,
            Text(
              '${leg.originName} → ${leg.destinationName}',
              style: AppTextStyles.bodyLarge(
                context,
              ).copyWith(fontSize: 14.sp, color: colorScheme.onSurface),
            ),
            AppSpacing.verticalXs,
            _SummaryRow(
              label: leg.operatorName,
              value:
                  '${leg.busName} (${BusTypeL10n.resolve(l10n, leg.busType)})',
            ),
            _SummaryRow(label: l10n.seatLabel, value: leg.seatNumber),
            _SummaryRow(
              label: l10n.boardingPointLabel,
              value: leg.boardingPoint,
            ),
            _SummaryRow(label: l10n.dropOffPointLabel, value: leg.dropOffPoint),
            _SummaryRow(
              label: l10n.departureLabel,
              value: _formatDateTime(leg.departureAt),
            ),
            _SummaryRow(
              label: l10n.arrivalLabel,
              value: _formatDateTime(leg.arrivalAt),
            ),
            if (leg.transferPoint != null)
              _SummaryRow(
                label: l10n.transferPointLabel,
                value: leg.transferPoint!,
              ),
          ],
          if (ticket.ticketStatus != TicketStatus.revokedExchanged) ...<Widget>[
            AppSpacing.verticalMd,
            AppPrimaryButton(
              key: const Key('my_tickets_view_e_ticket_button'),
              label: l10n.viewETicketButton,
              leadingIcon: Icons.qr_code_2_rounded,
              onPressed: () {
                GoRouter.maybeOf(context)?.push(
                  RoutePath.eTicket,
                  extra: ETicketViewerArgs(
                    ticketNumber: ticket.ticketNumber,
                    guestMobile: ticket.holderMobile,
                    bookingNumberHint: ticket.bookingNumber,
                  ),
                );
              },
            ),
            AppSpacing.verticalSm,
            AppSecondaryButton(
              key: const Key('my_tickets_guest_view_details_button'),
              label: l10n.ticketDetailsViewDetailsButton,
              leadingIcon: Icons.receipt_long_outlined,
              onPressed: () {
                GoRouter.maybeOf(context)?.push(
                  RoutePath.ticketDetails,
                  extra: TicketDetailsArgs(
                    ticketNumber: ticket.ticketNumber,
                    guestMobile: ticket.holderMobile,
                  ),
                );
              },
            ),
            if (isTrackingEligible) ...<Widget>[
              AppSpacing.verticalSm,
              AppSecondaryButton(
                key: const Key('my_tickets_guest_track_journey_button'),
                label: l10n.trackJourneyButton,
                leadingIcon: Icons.alt_route_rounded,
                onPressed: () {
                  GoRouter.maybeOf(context)?.push(
                    RoutePath.journeyTracking,
                    extra: JourneyTrackingArgs(
                      ticketNumber: ticket.ticketNumber,
                      guestMobile: ticket.holderMobile,
                    ),
                  );
                },
              ),
            ],
          ],
        ],
      ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Padding(
      padding: EdgeInsets.symmetric(vertical: 3.h),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Expanded(
            flex: 2,
            child: Text(
              label,
              style: AppTextStyles.bodySmall(
                context,
              ).copyWith(color: colorScheme.onSurfaceVariant),
            ),
          ),
          AppSpacing.horizontalSm,
          Expanded(
            flex: 3,
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: AppTextStyles.bodySmall(context).copyWith(
                color: colorScheme.onSurface,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
