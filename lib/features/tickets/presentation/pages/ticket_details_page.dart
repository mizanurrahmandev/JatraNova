import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:jatra_nova/core/constants/app_spacing.dart';
import 'package:jatra_nova/core/di/injection.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/core/localization/locale_bloc.dart';
import 'package:jatra_nova/core/localization/locale_state.dart';
import 'package:jatra_nova/core/route/route_config.dart';
import 'package:jatra_nova/core/theme/app_colors.dart';
import 'package:jatra_nova/core/utils/session_bloc.dart';
import 'package:jatra_nova/core/widgets/app_card.dart';
import 'package:jatra_nova/core/widgets/app_primary_button.dart';
import 'package:jatra_nova/core/widgets/empty_view.dart';
import 'package:jatra_nova/core/widgets/error_view.dart';
import 'package:jatra_nova/core/widgets/loading_view.dart';
import 'package:jatra_nova/features/handover/domain/entities/ticket_flex_route_args.dart';
import 'package:jatra_nova/features/journey_tracking/domain/entities/journey_tracking_route_args.dart';
import 'package:jatra_nova/features/tickets/domain/entities/e_ticket_entities.dart';
import 'package:jatra_nova/features/tickets/domain/entities/guest_ticket_entities.dart';
import 'package:jatra_nova/features/tickets/domain/entities/ticket_cancellation_entities.dart';
import 'package:jatra_nova/features/tickets/domain/entities/ticket_details_entities.dart';
import 'package:jatra_nova/features/tickets/presentation/bloc/ticket_details_bloc.dart';
import 'package:jatra_nova/features/tickets/presentation/bloc/ticket_details_event.dart';
import 'package:jatra_nova/features/tickets/presentation/bloc/ticket_details_pdf_bloc.dart';
import 'package:jatra_nova/features/tickets/presentation/bloc/ticket_details_pdf_event.dart';
import 'package:jatra_nova/features/tickets/presentation/bloc/ticket_details_pdf_state.dart';
import 'package:jatra_nova/features/tickets/presentation/bloc/ticket_details_state.dart';
import 'package:jatra_nova/features/tickets/presentation/pages/cancel_ticket_page.dart';
import 'package:jatra_nova/features/tickets/presentation/widgets/ticket_details_actions.dart';
import 'package:jatra_nova/features/tickets/presentation/widgets/ticket_details_fare_section.dart';
import 'package:jatra_nova/features/tickets/presentation/widgets/ticket_details_header.dart';
import 'package:jatra_nova/features/tickets/presentation/widgets/ticket_details_journey_section.dart';
import 'package:jatra_nova/features/tickets/presentation/widgets/ticket_details_passenger_section.dart';
import 'package:jatra_nova/features/tickets/presentation/widgets/ticket_details_route_section.dart';
import 'package:jatra_nova/l10n/app_localizations.dart';

/// Displays authoritative SQLite details for a single passenger ticket using
/// [TicketDetailsBloc] and delegates local PDF export to [TicketDetailsPdfBloc].
class TicketDetailsPage extends StatelessWidget {
  const TicketDetailsPage({super.key, required this.args});

  final TicketDetailsArgs args;

  @override
  Widget build(BuildContext context) {
    final languageCode =
        _readLocaleBloc(context)?.state.locale.languageCode ??
        Localizations.localeOf(context).languageCode;
    return MultiBlocProvider(
      providers: <BlocProvider<dynamic>>[
        BlocProvider<TicketDetailsBloc>(
          create: (_) => getIt<TicketDetailsBloc>()
            ..add(
              TicketDetailsStarted(
                ticketNumber: args.ticketNumber,
                guestMobile: args.guestMobile,
                languageCode: languageCode,
              ),
            ),
        ),
        BlocProvider<TicketDetailsPdfBloc>(
          create: (_) => getIt<TicketDetailsPdfBloc>(),
        ),
      ],
      child: _TicketDetailsView(args: args),
    );
  }
}

LocaleBloc? _readLocaleBloc(BuildContext context) {
  try {
    return BlocProvider.of<LocaleBloc>(context, listen: false);
  } catch (_) {
    return null;
  }
}

LocaleBloc? _watchLocaleBloc(BuildContext context) {
  try {
    return BlocProvider.of<LocaleBloc>(context, listen: true);
  } catch (_) {
    return null;
  }
}

SessionBloc? _readSessionBloc(BuildContext context) {
  try {
    return BlocProvider.of<SessionBloc>(context, listen: false);
  } catch (_) {
    if (getIt.isRegistered<SessionBloc>()) {
      return getIt<SessionBloc>();
    }
    return null;
  }
}

class _TicketDetailsView extends StatefulWidget {
  const _TicketDetailsView({required this.args});

  final TicketDetailsArgs args;

  @override
  State<_TicketDetailsView> createState() => _TicketDetailsViewState();
}

class _TicketDetailsViewState extends State<_TicketDetailsView> {
  bool _didMutateTicket = false;

  void _navigateBack(BuildContext context) {
    final result = _didMutateTicket ? true : null;
    final router = GoRouter.maybeOf(context);
    if (router != null && router.canPop()) {
      router.pop(result);
      return;
    }
    if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop(result);
      return;
    }
    router?.go(RoutePath.guestHome);
  }

  bool _isAuthenticatedOwner(BuildContext context) {
    final isAuthenticated =
        _readSessionBloc(context)?.state.isAuthenticated ?? false;
    return isAuthenticated && widget.args.guestMobile == null;
  }

  bool _canCancelTicket(BuildContext context, TicketDetailsEntity details) {
    if (!_isAuthenticatedOwner(context)) {
      return false;
    }
    if (details.ticketStatus != TicketStatus.issued) {
      return false;
    }
    if (details.bookingStatus != BookingStatus.confirmed &&
        details.bookingStatus != BookingStatus.partiallyCancelled) {
      return false;
    }
    if (details.isTransferredReplacementTicket ||
        details.cancellationSummary != null) {
      return false;
    }
    if (details.ticketFlexStatus == TicketFlexStatus.pending ||
        details.ticketFlexStatus == TicketFlexStatus.approved) {
      return false;
    }
    return true;
  }

  bool _canViewRefundStatus(BuildContext context, TicketDetailsEntity details) {
    return _isAuthenticatedOwner(context) &&
        details.cancellationSummary != null;
  }

  bool _canStartTicketFlex(
    BuildContext context,
    TicketDetailsState state,
    TicketDetailsEntity details,
  ) {
    if (!_isAuthenticatedOwner(context)) {
      return false;
    }
    if (details.ticketStatus != TicketStatus.issued ||
        details.isConnecting ||
        details.isTransferredReplacementTicket ||
        details.cancellationSummary != null) {
      return false;
    }
    final eligibility = state.ticketFlexEligibility;
    if (eligibility == null ||
        eligibility.ticketNumber != details.ticketNumber) {
      return false;
    }
    return eligibility.isEligible;
  }

  bool _showManageTicketFlex(
    BuildContext context,
    TicketDetailsEntity details,
  ) {
    if (!_isAuthenticatedOwner(context)) {
      return false;
    }
    return details.ticketFlexStatus == TicketFlexStatus.pending ||
        details.ticketFlexStatus == TicketFlexStatus.approved;
  }

  Future<void> _openTicketFlexCreate(
    BuildContext context,
    String ticketNumber,
    String localeCode,
  ) async {
    final router = GoRouter.maybeOf(context);
    if (router == null) {
      return;
    }
    final result = await router.push<Object?>(
      RoutePath.ticketFlexCreate,
      extra: TicketFlexCreateArgs(ticketNumber: ticketNumber),
    );
    if (!context.mounted) {
      return;
    }
    if (result == true) {
      _didMutateTicket = true;
      context.read<TicketDetailsBloc>().add(
        TicketDetailsRefreshRequested(languageCode: localeCode),
      );
    }
  }

  Future<void> _openManageTicketFlex(
    BuildContext context,
    String localeCode,
  ) async {
    final router = GoRouter.maybeOf(context);
    if (router == null) {
      return;
    }
    await router.push<Object?>(
      RoutePath.exchange,
      extra: const TicketFlexHubArgs(initialTab: TicketFlexHubTab.outgoing),
    );
    if (!context.mounted) {
      return;
    }
    _didMutateTicket = true;
    context.read<TicketDetailsBloc>().add(
      TicketDetailsRefreshRequested(languageCode: localeCode),
    );
  }

  Future<void> _openRefundStatus(
    BuildContext context,
    String ticketNumber,
    String localeCode,
  ) async {
    final router = GoRouter.maybeOf(context);
    if (router == null) {
      return;
    }
    final result = await router.push<Object?>(
      RoutePath.refundStatus,
      extra: RefundStatusArgs(ticketNumber: ticketNumber),
    );
    if (!context.mounted) {
      return;
    }
    if (result == true) {
      _didMutateTicket = true;
      context.read<TicketDetailsBloc>().add(
        TicketDetailsRefreshRequested(languageCode: localeCode),
      );
    }
  }

  Future<void> _openCancelTicket(
    BuildContext context,
    TicketDetailsEntity details,
    String localeCode,
  ) async {
    final router = GoRouter.maybeOf(context);
    if (router == null) {
      return;
    }
    final result = await router.push<Object?>(
      RoutePath.cancelTicket,
      extra: CancelTicketArgs(ticketNumber: details.ticketNumber),
    );
    if (!context.mounted) {
      return;
    }
    if (result == kCancelTicketOpenRefundResult || result == true) {
      _didMutateTicket = true;
      context.read<TicketDetailsBloc>().add(
        TicketDetailsRefreshRequested(languageCode: localeCode),
      );
      if (result == kCancelTicketOpenRefundResult) {
        await _openRefundStatus(context, details.ticketNumber, localeCode);
      }
    }
  }

  void _showSnackBar(BuildContext context, Key key, String message) {
    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(SnackBar(key: key, content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final watchedLocaleBloc = _watchLocaleBloc(context);
    final localeCode =
        watchedLocaleBloc?.state.locale.languageCode ??
        Localizations.localeOf(context).languageCode;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (bool didPop, Object? result) {
        if (didPop) {
          return;
        }
        _navigateBack(context);
      },
      child: MultiBlocListener(
        listeners: <BlocListener<dynamic, dynamic>>[
          if (watchedLocaleBloc != null)
            BlocListener<LocaleBloc, LocaleState>(
              listenWhen: (LocaleState prev, LocaleState curr) =>
                  prev.locale.languageCode != curr.locale.languageCode,
              listener: (BuildContext context, LocaleState curr) {
                context.read<TicketDetailsBloc>().add(
                  TicketDetailsLocaleChanged(curr.locale.languageCode),
                );
              },
            ),
          BlocListener<TicketDetailsPdfBloc, TicketDetailsPdfState>(
            listenWhen:
                (TicketDetailsPdfState prev, TicketDetailsPdfState curr) =>
                    curr.lastPdfExport != null || curr.failure != null,
            listener: (BuildContext context, TicketDetailsPdfState pdfState) {
              if (pdfState.failure != null) {
                _showSnackBar(
                  context,
                  const Key('ticket_details_pdf_error_snackbar'),
                  l10n.pdfExportFailedError,
                );
              } else if (pdfState.lastPdfExport != null) {
                final export = pdfState.lastPdfExport!;
                final message = pdfState.isShareNotice
                    ? l10n.pdfShareUnavailableNotice(export.filePath)
                    : l10n.pdfExportSuccessNotice(export.filePath);
                _showSnackBar(
                  context,
                  const Key('ticket_details_pdf_success_snackbar'),
                  message,
                );
              }
              context.read<TicketDetailsPdfBloc>().add(
                const TicketDetailsPdfNoticeAcknowledged(),
              );
            },
          ),
        ],
        child: BlocBuilder<TicketDetailsBloc, TicketDetailsState>(
          builder: (BuildContext context, TicketDetailsState state) {
            final loadedDetails = state.status == TicketDetailsStatus.loaded
                ? state.details
                : null;
            final canSharePdf =
                loadedDetails != null &&
                loadedDetails.canExportPdf &&
                !loadedDetails.isRevokedFromTicketFlex;

            return BlocBuilder<TicketDetailsPdfBloc, TicketDetailsPdfState>(
              builder: (BuildContext context, TicketDetailsPdfState pdfState) {
                return Scaffold(
                  backgroundColor: theme.scaffoldBackgroundColor,
                  appBar: AppBar(
                    leading: IconButton(
                      key: const Key('ticket_details_back_button'),
                      tooltip: MaterialLocalizations.of(
                        context,
                      ).backButtonTooltip,
                      onPressed: () => _navigateBack(context),
                      icon: const Icon(Icons.arrow_back_ios_new_rounded),
                    ),
                    title: Text(l10n.ticketDetailsTitle),
                    actions: <Widget>[
                      if (canSharePdf)
                        IconButton(
                          key: const Key('ticket_details_share_button'),
                          tooltip: l10n.ticketDetailsShareSemantic,
                          onPressed: pdfState.isExporting
                              ? null
                              : () => context.read<TicketDetailsPdfBloc>().add(
                                  TicketDetailsPdfExportRequested(
                                    ticketNumber: loadedDetails.ticketNumber,
                                    guestMobile: widget.args.guestMobile,
                                    languageCode: localeCode,
                                    isShare: true,
                                  ),
                                ),
                          icon: const Icon(Icons.share_outlined),
                        ),
                    ],
                  ),
                  body: SafeArea(
                    child: _buildBody(
                      context: context,
                      state: state,
                      pdfState: pdfState,
                      l10n: l10n,
                      localeCode: localeCode,
                    ),
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }

  Widget _buildBody({
    required BuildContext context,
    required TicketDetailsState state,
    required TicketDetailsPdfState pdfState,
    required AppLocalizations l10n,
    required String localeCode,
  }) {
    switch (state.status) {
      case TicketDetailsStatus.initial:
      case TicketDetailsStatus.loading:
        return LoadingView(
          key: const Key('ticket_details_loading_view'),
          message: l10n.loading,
        );
      case TicketDetailsStatus.unauthenticated:
        return Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480.0),
              child: EmptyView(
                key: const Key('ticket_details_unauthenticated_view'),
                icon: Icons.lock_outline_rounded,
                title: l10n.loginRequiredBadge,
                subtitle: l10n.ticketDetailsSignInRequiredSubtitle,
                actionLabel: l10n.login,
                onAction: () =>
                    GoRouter.maybeOf(context)?.push(RoutePath.login),
              ),
            ),
          ),
        );
      case TicketDetailsStatus.notFound:
        return EmptyView(
          key: const Key('ticket_details_not_found_view'),
          icon: Icons.confirmation_number_outlined,
          title: l10n.ticketNotFoundTitle,
          subtitle: l10n.ticketNotFoundSubtitle,
          actionLabel: MaterialLocalizations.of(context).backButtonTooltip,
          onAction: () => _navigateBack(context),
        );
      case TicketDetailsStatus.revokedExchanged:
        return _RevokedTicketDetailsView(
          l10n: l10n,
          onBack: () => _navigateBack(context),
        );
      case TicketDetailsStatus.failure:
        return ErrorView(
          key: const Key('ticket_details_error_view'),
          failureType: state.failureType ?? FailureType.unknown,
          message: _resolveSafeErrorMessage(l10n, state.failureType),
          onRetry: state.canRetry
              ? () => context.read<TicketDetailsBloc>().add(
                  TicketDetailsRetryRequested(languageCode: localeCode),
                )
              : null,
        );
      case TicketDetailsStatus.loaded:
        final details = state.details;
        if (details == null) {
          return ErrorView(
            key: const Key('ticket_details_error_view'),
            failureType: FailureType.unknown,
            message: l10n.errorGeneric,
          );
        }
        return RefreshIndicator(
          key: const Key('ticket_details_refresh_indicator'),
          onRefresh: () async {
            context.read<TicketDetailsBloc>().add(
              TicketDetailsRefreshRequested(languageCode: localeCode),
            );
          },
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 680.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    TicketDetailsHeader(
                      details: details,
                      l10n: l10n,
                      onCopiedBookingId: () => _showSnackBar(
                        context,
                        const Key('ticket_details_copied_snackbar'),
                        l10n.bookingCopiedNotice,
                      ),
                      onCopiedTicketNumber: () => _showSnackBar(
                        context,
                        const Key('ticket_details_copied_snackbar'),
                        l10n.ticketNumberCopiedNotice,
                      ),
                    ),
                    AppSpacing.verticalMd,
                    TicketDetailsRouteSection(
                      details: details,
                      l10n: l10n,
                      localeCode: localeCode,
                    ),
                    AppSpacing.verticalMd,
                    TicketDetailsJourneySection(
                      details: details,
                      l10n: l10n,
                      localeCode: localeCode,
                    ),
                    AppSpacing.verticalMd,
                    TicketDetailsPassengerSection(details: details, l10n: l10n),
                    AppSpacing.verticalMd,
                    TicketDetailsFareSection(
                      details: details,
                      l10n: l10n,
                      localeCode: localeCode,
                    ),
                    AppSpacing.verticalMd,
                    TicketDetailsActions(
                      details: details,
                      l10n: l10n,
                      isExportingPdf: pdfState.isExporting,
                      onDownloadPdf: () =>
                          context.read<TicketDetailsPdfBloc>().add(
                            TicketDetailsPdfExportRequested(
                              ticketNumber: details.ticketNumber,
                              guestMobile: widget.args.guestMobile,
                              languageCode: localeCode,
                              isShare: false,
                            ),
                          ),
                      onOpenETicket: () {
                        final isAuthenticated =
                            _readSessionBloc(context)?.state.isAuthenticated ??
                            false;
                        GoRouter.maybeOf(context)?.push(
                          RoutePath.eTicket,
                          extra: ETicketViewerArgs(
                            ticketNumber: details.ticketNumber,
                            guestMobile: isAuthenticated
                                ? null
                                : widget.args.guestMobile,
                            bookingNumberHint: details.bookingNumber,
                          ),
                        );
                      },
                      canCancelTicket: _canCancelTicket(context, details),
                      onCancelTicket: () =>
                          _openCancelTicket(context, details, localeCode),
                      showViewRefundStatus: _canViewRefundStatus(
                        context,
                        details,
                      ),
                      onViewRefundStatus: () => _openRefundStatus(
                        context,
                        details.ticketNumber,
                        localeCode,
                      ),
                      canStartTicketFlex: _canStartTicketFlex(
                        context,
                        state,
                        details,
                      ),
                      onStartTicketFlex: () => _openTicketFlexCreate(
                        context,
                        details.ticketNumber,
                        localeCode,
                      ),
                      showManageTicketFlex: _showManageTicketFlex(
                        context,
                        details,
                      ),
                      onManageTicketFlex: () =>
                          _openManageTicketFlex(context, localeCode),
                      canTrackJourney: state.isTrackingEligible,
                      onTrackJourney: () {
                        final isAuthenticated =
                            _readSessionBloc(context)?.state.isAuthenticated ??
                            false;
                        GoRouter.maybeOf(context)?.push(
                          RoutePath.journeyTracking,
                          extra: JourneyTrackingArgs(
                            ticketNumber: details.ticketNumber,
                            guestMobile: isAuthenticated
                                ? null
                                : widget.args.guestMobile,
                          ),
                        );
                      },
                    ),
                    AppSpacing.verticalMd,
                    Text(
                      l10n.myTicketsDemoDataNote,
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                    AppSpacing.verticalLg,
                  ],
                ),
              ),
            ),
          ),
        );
    }
  }

  String _resolveSafeErrorMessage(
    AppLocalizations l10n,
    FailureType? failureType,
  ) {
    return switch (failureType) {
      FailureType.unauthorized => l10n.ticketAccessDeniedError,
      FailureType.notEligible => l10n.errorNotEligible,
      FailureType.validation => l10n.errorValidation,
      FailureType.database => l10n.errorDatabase,
      FailureType.notFound => l10n.ticketNotFoundSubtitle,
      _ => l10n.errorGeneric,
    };
  }
}

class _RevokedTicketDetailsView extends StatelessWidget {
  const _RevokedTicketDetailsView({required this.l10n, required this.onBack});

  final AppLocalizations l10n;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480.0),
          child: AppCard(
            key: const Key('ticket_details_revoked_view'),
            padding: const EdgeInsets.all(AppSpacing.xl),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Container(
                  width: 64.0,
                  height: 64.0,
                  decoration: BoxDecoration(
                    color: isDark
                        ? AppColors.destructiveSurfaceDark
                        : AppColors.destructiveSurfaceLight,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.swap_horiz_rounded,
                    size: 32.0,
                    color: AppColors.error,
                  ),
                ),
                AppSpacing.verticalLg,
                Text(
                  l10n.ticketDetailsRevokedNeutralTitle,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: colorScheme.onSurface,
                  ),
                ),
                AppSpacing.verticalSm,
                Text(
                  l10n.ticketDetailsRevokedNeutralMessage,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
                AppSpacing.verticalLg,
                AppPrimaryButton(
                  key: const Key('ticket_details_revoked_back_button'),
                  label: MaterialLocalizations.of(context).backButtonTooltip,
                  onPressed: onBack,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
