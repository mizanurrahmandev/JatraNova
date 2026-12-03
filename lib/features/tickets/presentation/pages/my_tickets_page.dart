import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:jatra_nova/core/constants/app_constants.dart';
import 'package:jatra_nova/core/constants/app_spacing.dart';
import 'package:jatra_nova/core/di/injection.dart';
import 'package:jatra_nova/core/localization/locale_bloc.dart';
import 'package:jatra_nova/core/route/route_config.dart';
import 'package:jatra_nova/core/utils/session_bloc.dart';
import 'package:jatra_nova/core/widgets/app_bottom_nav_bar.dart';
import 'package:jatra_nova/features/tickets/domain/entities/guest_ticket_entities.dart';
import 'package:jatra_nova/features/tickets/presentation/bloc/tickets_bloc.dart';
import 'package:jatra_nova/features/tickets/presentation/bloc/tickets_event.dart';
import 'package:jatra_nova/features/tickets/presentation/bloc/tickets_state.dart';
import 'package:jatra_nova/l10n/app_localizations.dart';

/// Public My Tickets screen.
///
/// Guests can look up a single ticket using Ticket Number + Mobile Number.
/// Authenticated users see an honest placeholder until signed-in ticket
/// history is implemented in a later phase.
class MyTicketsPage extends StatelessWidget {
  const MyTicketsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider<TicketsBloc>(
      create: (_) => getIt<TicketsBloc>(),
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

  @override
  void dispose() {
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
    final isAuthenticated = context.watch<SessionBloc>().state.isAuthenticated;
    final localeCode = context.watch<LocaleBloc>().state.locale.languageCode;
    final router = GoRouter.maybeOf(context);
    final canPop = router != null
        ? router.canPop()
        : (Navigator.maybeOf(context)?.canPop() ?? false);

    return PopScope(
      canPop: canPop,
      onPopInvokedWithResult: (bool didPop, Object? result) {
        if (didPop) {
          return;
        }
        context.go(isAuthenticated ? RoutePath.home : RoutePath.guestHome);
      },
      child: Scaffold(
        bottomNavigationBar: const AppBottomNavBar(
          selectedIndex: 1,
          navBarKey: Key('my_tickets_bottom_nav'),
        ),
        appBar: AppBar(
          title: Text(l10n.navMyTickets),
          leading: IconButton(
            key: const Key('my_tickets_back_button'),
            icon: const Icon(Icons.arrow_back),
            onPressed: () {
              if (router != null && router.canPop()) {
                router.pop();
              } else {
                context.go(
                  isAuthenticated ? RoutePath.home : RoutePath.guestHome,
                );
              }
            },
          ),
        ),
        body: SafeArea(
          child: isAuthenticated
              ? _AuthenticatedMyTicketsPlaceholder(l10n: l10n, theme: theme)
              : SingleChildScrollView(
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  padding: EdgeInsets.all(AppSpacing.lg.w),
                  child: BlocBuilder<TicketsBloc, TicketsState>(
                    builder: (BuildContext context, TicketsState state) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          Text(
                            l10n.guestTicketLookupTitle,
                            style: theme.textTheme.headlineSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          AppSpacing.verticalXs,
                          Text(
                            l10n.guestTicketLookupSubtitle,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                          AppSpacing.verticalLg,
                          Card(
                            child: Padding(
                              padding: EdgeInsets.all(AppSpacing.lg.w),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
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
                                    onSubmitted: (_) => _submitLookup(context),
                                  ),
                                  AppSpacing.verticalLg,
                                  Row(
                                    children: <Widget>[
                                      Expanded(
                                        child: ElevatedButton(
                                          key: const Key(
                                            'my_tickets_lookup_button',
                                          ),
                                          onPressed: state.isLoading
                                              ? null
                                              : () => _submitLookup(context),
                                          child: Text(l10n.lookupTicketButton),
                                        ),
                                      ),
                                      AppSpacing.horizontalSm,
                                      OutlinedButton(
                                        key: const Key(
                                          'my_tickets_clear_button',
                                        ),
                                        onPressed: state.isLoading
                                            ? null
                                            : () => _resetLookup(context),
                                        child: Text(l10n.clearLookupButton),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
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
    );
  }
}

class _AuthenticatedMyTicketsPlaceholder extends StatelessWidget {
  const _AuthenticatedMyTicketsPlaceholder({
    required this.l10n,
    required this.theme,
  });

  final AppLocalizations l10n;
  final ThemeData theme;

  @override
  Widget build(BuildContext context) {
    return Center(
      key: const Key('my_tickets_authenticated_placeholder'),
      child: Padding(
        padding: EdgeInsets.all(AppSpacing.xl.w),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(
              Icons.confirmation_number_outlined,
              size: 48.sp,
              color: theme.colorScheme.primary,
            ),
            AppSpacing.verticalMd,
            Text(
              l10n.authenticatedMyTicketsTitle,
              textAlign: TextAlign.center,
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            AppSpacing.verticalSm,
            Text(
              l10n.authenticatedMyTicketsSubtitle,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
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
        return Card(
          key: const Key('my_tickets_loading_indicator'),
          child: Padding(
            padding: EdgeInsets.all(AppSpacing.lg.w),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                const CircularProgressIndicator(),
                AppSpacing.horizontalMd,
                Flexible(child: Text(l10n.lookupTicketLoading)),
              ],
            ),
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
    return Card(
      key: cardKey,
      child: Padding(
        padding: EdgeInsets.all(AppSpacing.lg.w),
        child: Row(
          children: <Widget>[
            Icon(icon, color: color),
            AppSpacing.horizontalMd,
            Expanded(
              child: Text(
                message,
                style: Theme.of(
                  context,
                ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w500),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _GuestTicketSummaryCard extends StatelessWidget {
  const _GuestTicketSummaryCard({
    required this.ticket,
    required this.l10n,
    required this.theme,
    required this.localeCode,
  });

  final GuestTicketEntity ticket;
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

  @override
  Widget build(BuildContext context) {
    final journeyTypeLabel = ticket.bookingType == BookingType.connecting
        ? l10n.filterConnecting
        : l10n.filterDirect;

    return Card(
      key: const Key('my_tickets_result_card'),
      child: Padding(
        padding: EdgeInsets.all(AppSpacing.lg.w),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              l10n.ticketSummaryTitle,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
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
            _SummaryRow(
              label: l10n.ticketStatusLabel,
              value: _resolveTicketStatus(ticket.ticketStatus),
            ),
            _SummaryRow(
              label: l10n.passengerNameLabel,
              value: ticket.holderName,
            ),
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
              Text(
                l10n.journeyLegLabel(leg.legOrder),
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              AppSpacing.verticalXs,
              Text(
                '${leg.originName} → ${leg.destinationName}',
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              AppSpacing.verticalXs,
              _SummaryRow(
                label: leg.operatorName,
                value: '${leg.busName} (${leg.busType})',
              ),
              _SummaryRow(label: l10n.seatLabel, value: leg.seatNumber),
              _SummaryRow(
                label: l10n.boardingPointLabel,
                value: leg.boardingPoint,
              ),
              _SummaryRow(
                label: l10n.dropOffPointLabel,
                value: leg.dropOffPoint,
              ),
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
              _SummaryRow(
                label: l10n.ticketStatusLabel,
                value: _resolveLegStatus(leg.boardingStatus),
              ),
            ],
          ],
        ),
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
    final theme = Theme.of(context);
    return Padding(
      padding: EdgeInsets.symmetric(vertical: 3.h),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Expanded(
            flex: 2,
            child: Text(
              label,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          AppSpacing.horizontalSm,
          Expanded(
            flex: 3,
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: theme.textTheme.bodySmall?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
