import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';
import 'package:jatra_nova/core/constants/app_spacing.dart';
import 'package:jatra_nova/core/di/injection.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/core/route/route_config.dart';
import 'package:jatra_nova/core/widgets/app_primary_button.dart';
import 'package:jatra_nova/core/widgets/confirmation_dialog.dart';
import 'package:jatra_nova/core/widgets/empty_view.dart';
import 'package:jatra_nova/core/widgets/error_view.dart';
import 'package:jatra_nova/core/widgets/loading_view.dart';
import 'package:jatra_nova/features/saved_passengers/domain/entities/saved_passenger_entity.dart';
import 'package:jatra_nova/features/saved_passengers/presentation/bloc/saved_passengers_bloc.dart';
import 'package:jatra_nova/features/saved_passengers/presentation/bloc/saved_passengers_event.dart';
import 'package:jatra_nova/features/saved_passengers/presentation/bloc/saved_passengers_state.dart';
import 'package:jatra_nova/features/saved_passengers/presentation/widgets/saved_passenger_card.dart';
import 'package:jatra_nova/features/saved_passengers/presentation/widgets/saved_passenger_l10n_mapper.dart';
import 'package:jatra_nova/l10n/app_localizations.dart';

/// Authenticated list page for managing Saved Friends & Family passenger
/// profiles via [SavedPassengersBloc].
class SavedPassengersPage extends StatelessWidget {
  const SavedPassengersPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider<SavedPassengersBloc>(
      create: (_) =>
          getIt<SavedPassengersBloc>()
            ..add(const SavedPassengersLoadRequested()),
      child: const _SavedPassengersView(),
    );
  }
}

class _SavedPassengersView extends StatelessWidget {
  const _SavedPassengersView();

  void _navigateBack(BuildContext context) {
    final router = GoRouter.maybeOf(context);
    if (router != null && router.canPop()) {
      router.pop();
    } else if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    } else {
      context.go(RoutePath.profile);
    }
  }

  Future<void> _openAddPassenger(BuildContext context) async {
    final result = await context.push<SavedPassengerEntity>(
      RoutePath.addSavedPassenger,
    );
    if (result != null && context.mounted) {
      context.read<SavedPassengersBloc>().add(
        const SavedPassengersRefreshRequested(),
      );
    }
  }

  Future<void> _openEditPassenger(
    BuildContext context,
    SavedPassengerEntity passenger,
  ) async {
    final result = await context.push<SavedPassengerEntity>(
      RoutePath.editSavedPassenger,
      extra: passenger.id,
    );
    if (result != null && context.mounted) {
      context.read<SavedPassengersBloc>().add(
        const SavedPassengersRefreshRequested(),
      );
    }
  }

  Future<void> _confirmDelete(
    BuildContext context,
    AppLocalizations l10n,
    SavedPassengerEntity passenger,
  ) async {
    final confirmed = await ConfirmationDialog.show(
      context,
      title: l10n.deletePassengerConfirmTitle(passenger.displayName),
      description: l10n.deletePassengerConfirmDescription(
        passenger.displayName,
      ),
      confirmLabel: l10n.deleteActionLabel,
      cancelLabel: l10n.cancel,
      isDestructive: true,
      icon: Icons.delete_outline_rounded,
    );
    if (confirmed == true && context.mounted) {
      context.read<SavedPassengersBloc>().add(
        SavedPassengerDeleteRequested(passenger.id),
      );
    }
  }

  Future<void> _handleRefresh(BuildContext context) async {
    final bloc = context.read<SavedPassengersBloc>();
    if (bloc.state.isLoading) {
      return;
    }
    bloc.add(const SavedPassengersRefreshRequested());
    await bloc.stream.firstWhere((SavedPassengersState s) => !s.isLoading);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;

    return BlocConsumer<SavedPassengersBloc, SavedPassengersState>(
      listener: (BuildContext context, SavedPassengersState state) {
        if (state.status == SavedPassengersStatus.deleteSuccess) {
          ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(
              SnackBar(
                content: Text(l10n.savedPassengerDeletedMessage),
                behavior: SnackBarBehavior.floating,
              ),
            );
        } else if (state.status == SavedPassengersStatus.failure &&
            state.hasPassengers) {
          ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(
              SnackBar(
                content: Text(
                  SavedPassengerL10nMapper.resolveFailureMessage(
                    l10n,
                    failureType: state.failureType,
                    failureCode: state.failureCode,
                  ),
                ),
                behavior: SnackBarBehavior.floating,
              ),
            );
        }
      },
      builder: (BuildContext context, SavedPassengersState state) {
        return Scaffold(
          appBar: AppBar(
            title: Text(l10n.savedPassengersTitle),
            leading: IconButton(
              key: const Key('saved_passengers_back_button'),
              icon: const Icon(Icons.arrow_back),
              onPressed: () => _navigateBack(context),
            ),
            actions: <Widget>[
              if (!state.isUnauthorized)
                IconButton(
                  key: const Key('saved_passengers_add_appbar_button'),
                  tooltip: l10n.addPassengerTitle,
                  onPressed: state.isLoading
                      ? null
                      : () => _openAddPassenger(context),
                  icon: const Icon(Icons.person_add_alt_1_outlined),
                ),
            ],
          ),
          body: SafeArea(child: _buildBody(context, l10n, state)),
        );
      },
    );
  }

  Widget _buildBody(
    BuildContext context,
    AppLocalizations l10n,
    SavedPassengersState state,
  ) {
    if (state.isLoading && !state.hasPassengers) {
      return const LoadingView(key: Key('saved_passengers_loading_view'));
    }

    if (state.status == SavedPassengersStatus.failure && !state.hasPassengers) {
      return ErrorView(
        key: const Key('saved_passengers_error_view'),
        failureType: state.failureType ?? FailureType.unknown,
        message: SavedPassengerL10nMapper.resolveFailureMessage(
          l10n,
          failureType: state.failureType,
          failureCode: state.failureCode,
        ),
        onRetry: state.isUnauthorized
            ? null
            : () => context.read<SavedPassengersBloc>().add(
                const SavedPassengersLoadRequested(),
              ),
      );
    }

    if (state.isEmpty) {
      return EmptyView(
        key: const Key('saved_passengers_empty_view'),
        icon: Icons.group_add_outlined,
        title: l10n.savedPassengersEmptyTitle,
        subtitle: l10n.savedPassengersEmptySubtitle,
        actionLabel: l10n.addPassengerTitle,
        onAction: () => _openAddPassenger(context),
      );
    }

    return Column(
      children: <Widget>[
        if (state.isLoading) const LinearProgressIndicator(minHeight: 2),
        Padding(
          padding: EdgeInsets.fromLTRB(
            AppSpacing.lg.w,
            AppSpacing.md.h,
            AppSpacing.lg.w,
            AppSpacing.xs.h,
          ),
          child: AppPrimaryButton(
            key: const Key('saved_passengers_add_button'),
            label: l10n.addPassengerTitle,
            leadingIcon: Icons.person_add_alt_1_outlined,
            onPressed: state.isLoading
                ? null
                : () => _openAddPassenger(context),
          ),
        ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: () => _handleRefresh(context),
            child: ListView.separated(
              key: const Key('saved_passengers_list'),
              physics: const AlwaysScrollableScrollPhysics(),
              padding: EdgeInsets.fromLTRB(
                AppSpacing.lg.w,
                AppSpacing.sm.h,
                AppSpacing.lg.w,
                AppSpacing.xl.h,
              ),
              itemCount: state.passengers.length,
              separatorBuilder: (_, _) => AppSpacing.verticalMd,
              itemBuilder: (BuildContext context, int index) {
                final passenger = state.passengers[index];
                return SavedPassengerCard(
                  passenger: passenger,
                  isBusy: state.isLoading,
                  onEdit: () => _openEditPassenger(context, passenger),
                  onDelete: () => _confirmDelete(context, l10n, passenger),
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}
