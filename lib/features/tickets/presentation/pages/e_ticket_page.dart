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
import 'package:jatra_nova/core/widgets/app_primary_button.dart';
import 'package:jatra_nova/core/widgets/empty_view.dart';
import 'package:jatra_nova/core/widgets/error_view.dart';
import 'package:jatra_nova/core/widgets/loading_view.dart';
import 'package:jatra_nova/core/widgets/screen_protection_scope.dart';
import 'package:jatra_nova/features/tickets/domain/entities/e_ticket_entities.dart';
import 'package:jatra_nova/features/tickets/presentation/bloc/e_ticket_bloc.dart';
import 'package:jatra_nova/features/tickets/presentation/bloc/e_ticket_event.dart';
import 'package:jatra_nova/features/tickets/presentation/bloc/e_ticket_state.dart';
import 'package:jatra_nova/features/tickets/presentation/widgets/e_ticket_cards.dart';
import 'package:jatra_nova/l10n/app_localizations.dart';

/// Passenger-facing E-Ticket Viewer (`Phase 2.4E Step 6`).
///
/// Always loads committed SQLite ticket state, validates ownership/guest lookup
/// rules, decrypts the stored QR token without regeneration, and exports local
/// PDF tickets without introducing unapproved packages or passenger QR scanning.
class ETicketPage extends StatelessWidget {
  const ETicketPage({
    super.key,
    required this.args,
  });

  final ETicketViewerArgs args;

  @override
  Widget build(BuildContext context) {
    final languageCode =
        _readLocaleBloc(context)?.state.locale.languageCode ??
        Localizations.localeOf(context).languageCode;
    return ScreenProtectionScope(
      child: BlocProvider<ETicketBloc>(
        create: (_) =>
            getIt<ETicketBloc>()
              ..add(ETicketStarted(args, languageCode: languageCode)),
        child: _ETicketView(args: args),
      ),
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

class _ETicketView extends StatelessWidget {
  const _ETicketView({required this.args});

  final ETicketViewerArgs args;

  void _navigateBack(BuildContext context) {
    final router = GoRouter.maybeOf(context);
    if (router != null && router.canPop()) {
      router.pop();
    } else if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    } else {
      router?.go(RoutePath.guestHome);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final watchedLocaleBloc = _watchLocaleBloc(context);
    final localeCode =
        watchedLocaleBloc?.state.locale.languageCode ??
        Localizations.localeOf(context).languageCode;

    return MultiBlocListener(
      listeners: <BlocListener<dynamic, dynamic>>[
        if (watchedLocaleBloc != null)
          BlocListener<LocaleBloc, LocaleState>(
            listenWhen: (LocaleState prev, LocaleState curr) =>
                prev.locale.languageCode != curr.locale.languageCode,
            listener: (BuildContext context, LocaleState curr) {
              context.read<ETicketBloc>().add(
                ETicketLocaleRefreshed(curr.locale.languageCode),
              );
            },
          ),
        BlocListener<ETicketBloc, ETicketState>(
          listenWhen: (ETicketState prev, ETicketState curr) =>
              curr.lastPdfExport != null || curr.pdfFailure != null,
          listener: (BuildContext context, ETicketState state) {
            final messenger = ScaffoldMessenger.of(context);
            messenger.hideCurrentSnackBar();
            if (state.pdfFailure != null) {
              messenger.showSnackBar(
                SnackBar(
                  key: const Key('e_ticket_pdf_error_snackbar'),
                  content: Text(l10n.pdfExportFailedError),
                ),
              );
            } else if (state.lastPdfExport != null) {
              final export = state.lastPdfExport!;
              final message = state.isShareNotice
                  ? l10n.pdfShareUnavailableNotice(export.filePath)
                  : l10n.pdfExportSuccessNotice(export.filePath);
              messenger.showSnackBar(
                SnackBar(
                  key: const Key('e_ticket_pdf_success_snackbar'),
                  content: Text(message),
                ),
              );
            }
            context.read<ETicketBloc>().add(const ETicketNoticeAcknowledged());
          },
        ),
      ],
      child: BlocBuilder<ETicketBloc, ETicketState>(
        builder: (BuildContext context, ETicketState state) {
          final canExport =
              state.status == ETicketViewStatus.loaded && state.ticket != null;
          return Scaffold(
            backgroundColor: theme.scaffoldBackgroundColor,
            appBar: AppBar(
              leading: IconButton(
                key: const Key('e_ticket_back_button'),
                tooltip: MaterialLocalizations.of(context).backButtonTooltip,
                onPressed: () => _navigateBack(context),
                icon: const Icon(Icons.arrow_back_ios_new_rounded),
              ),
              title: Text(l10n.eTicketTitle),
              actions: <Widget>[
                if (canExport)
                  IconButton(
                    key: const Key('e_ticket_share_button'),
                    tooltip: l10n.shareTicketTooltip,
                    onPressed: state.isExportingPdf
                        ? null
                        : () => context.read<ETicketBloc>().add(
                            const ETicketShareRequested(),
                          ),
                    icon: const Icon(Icons.share_outlined),
                  ),
              ],
            ),
            body: _buildBody(
              context: context,
              state: state,
              l10n: l10n,
              localeCode: localeCode,
              colorScheme: colorScheme,
            ),
          );
        },
      ),
    );
  }

  Widget _buildBody({
    required BuildContext context,
    required ETicketState state,
    required AppLocalizations l10n,
    required String localeCode,
    required ColorScheme colorScheme,
  }) {
    if (state.status == ETicketViewStatus.initial ||
        state.status == ETicketViewStatus.loading) {
      return const LoadingView(key: Key('e_ticket_loading_view'));
    }

    if (state.status == ETicketViewStatus.accessDenied) {
      return ErrorView(
        key: const Key('e_ticket_access_denied_view'),
        failureType: FailureType.unauthorized,
        message: l10n.ticketAccessDeniedError,
        onRetry: null,
      );
    }

    if (state.status == ETicketViewStatus.revokedExchanged) {
      return _RevokedTicketView(l10n: l10n);
    }

    if (state.status == ETicketViewStatus.notFound) {
      return EmptyView(
        key: const Key('e_ticket_not_found_view'),
        icon: Icons.confirmation_number_outlined,
        title: l10n.ticketNotFoundTitle,
        subtitle: l10n.ticketNotFoundSubtitle,
      );
    }

    if (state.status == ETicketViewStatus.failure || state.ticket == null) {
      return ErrorView(
        key: const Key('e_ticket_error_view'),
        failureType: state.fatalFailure?.type ?? FailureType.database,
        message: l10n.errorGeneric,
        onRetry: () => context.read<ETicketBloc>().add(
          ETicketStarted(args, languageCode: localeCode),
        ),
      );
    }

    final ticket = state.ticket!;
    final width = MediaQuery.sizeOf(context).width;
    final horizontalPadding = width >= 600.0
        ? AppSpacing.xl
        : (width <= 360.0 ? AppSpacing.md : AppSpacing.lg);

    return Column(
      children: <Widget>[
        Expanded(
          child: SingleChildScrollView(
            padding: EdgeInsets.symmetric(
              horizontal: horizontalPadding,
              vertical: AppSpacing.md,
            ),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 680.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    ETicketHeroQrCard(
                      ticket: ticket,
                      l10n: l10n,
                      localeCode: localeCode,
                      onCopiedBookingId: () {
                        ScaffoldMessenger.of(context)
                          ..hideCurrentSnackBar()
                          ..showSnackBar(
                            SnackBar(
                              key: const Key('e_ticket_copied_snackbar'),
                              content: Text(l10n.bookingCopiedNotice),
                            ),
                          );
                      },
                    ),
                    AppSpacing.verticalMd,
                    ETicketPassengerSummaryCard(
                      ticket: ticket,
                      l10n: l10n,
                      localeCode: localeCode,
                    ),
                    for (final leg in ticket.legs) ...<Widget>[
                      AppSpacing.verticalMd,
                      ETicketLegCard(
                        leg: leg,
                        isConnecting: ticket.isConnecting,
                        l10n: l10n,
                        localeCode: localeCode,
                      ),
                    ],
                    AppSpacing.verticalMd,
                    ETicketSafeJourneyBanner(l10n: l10n),
                    AppSpacing.verticalSm,
                    Text(
                      l10n.pdfAsciiFallbackNote,
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                    AppSpacing.verticalLg,
                  ],
                ),
              ),
            ),
          ),
        ),
        Container(
          key: const Key('e_ticket_bottom_bar'),
          decoration: BoxDecoration(
            color: colorScheme.surface,
            border: Border(
              top: BorderSide(color: colorScheme.outlineVariant),
            ),
          ),
          child: SafeArea(
            top: false,
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: horizontalPadding,
                vertical: AppSpacing.md,
              ),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 680.0),
                  child: AppPrimaryButton(
                    key: const Key('e_ticket_download_button'),
                    label: l10n.downloadTicketButton,
                    leadingIcon: Icons.download_rounded,
                    isLoading: state.isExportingPdf,
                    onPressed: state.isExportingPdf
                        ? null
                        : () => context.read<ETicketBloc>().add(
                            const ETicketDownloadPdfRequested(),
                          ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _RevokedTicketView extends StatelessWidget {
  const _RevokedTicketView({required this.l10n});

  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    return Center(
      key: const Key('e_ticket_revoked_view'),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Container(
                width: 68.0,
                height: 68.0,
                decoration: BoxDecoration(
                  color: isDark
                      ? AppColors.warningSurfaceDark
                      : AppColors.warningSurfaceLight,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.swap_horiz_rounded,
                  size: 34.0,
                  color: AppColors.warning,
                ),
              ),
              AppSpacing.verticalMd,
              Text(
                l10n.ticketRevokedExchangedNotice,
                textAlign: TextAlign.center,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
