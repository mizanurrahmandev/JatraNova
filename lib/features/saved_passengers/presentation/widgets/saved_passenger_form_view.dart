import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';
import 'package:jatra_nova/core/constants/app_spacing.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/core/route/route_config.dart';
import 'package:jatra_nova/core/theme/app_colors.dart';
import 'package:jatra_nova/core/widgets/app_primary_button.dart';
import 'package:jatra_nova/core/widgets/app_secondary_button.dart';
import 'package:jatra_nova/core/widgets/error_view.dart';
import 'package:jatra_nova/core/widgets/loading_view.dart';
import 'package:jatra_nova/core/widgets/profile_menu_card.dart';
import 'package:jatra_nova/core/widgets/profile_section_header.dart';
import 'package:jatra_nova/features/saved_passengers/domain/entities/saved_passenger_entity.dart';
import 'package:jatra_nova/features/saved_passengers/domain/entities/saved_passenger_relationship.dart';
import 'package:jatra_nova/features/saved_passengers/domain/validators/saved_passenger_validator.dart';
import 'package:jatra_nova/features/saved_passengers/presentation/bloc/saved_passengers_bloc.dart';
import 'package:jatra_nova/features/saved_passengers/presentation/bloc/saved_passengers_event.dart';
import 'package:jatra_nova/features/saved_passengers/presentation/bloc/saved_passengers_state.dart';
import 'package:jatra_nova/features/saved_passengers/presentation/widgets/saved_passenger_l10n_mapper.dart';
import 'package:jatra_nova/l10n/app_localizations.dart';

/// Shared Add / Edit form view backed by [SavedPassengersBloc].
class SavedPassengerFormView extends StatefulWidget {
  const SavedPassengerFormView({
    super.key,
    required this.isEditMode,
    this.passengerId,
  });

  final bool isEditMode;
  final String? passengerId;

  @override
  State<SavedPassengerFormView> createState() => _SavedPassengerFormViewState();
}

class _SavedPassengerFormViewState extends State<SavedPassengerFormView> {
  final TextEditingController _fullNameController = TextEditingController();
  final TextEditingController _displayNameController = TextEditingController();
  final TextEditingController _mobileController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();

  final FocusNode _displayNameFocus = FocusNode();
  final FocusNode _mobileFocus = FocusNode();
  final FocusNode _emailFocus = FocusNode();

  String? _selectedRelationship;
  bool _controllersSeeded = false;
  bool _hasSubmitted = false;

  String? _fullNameErrorCode;
  String? _displayNameErrorCode;
  String? _mobileErrorCode;
  String? _emailErrorCode;

  @override
  void initState() {
    super.initState();
    if (!widget.isEditMode) {
      _controllersSeeded = true;
    }
  }

  @override
  void dispose() {
    _fullNameController.dispose();
    _displayNameController.dispose();
    _mobileController.dispose();
    _emailController.dispose();
    _displayNameFocus.dispose();
    _mobileFocus.dispose();
    _emailFocus.dispose();
    super.dispose();
  }

  void _navigateBack(
    BuildContext context, {
    SavedPassengerEntity? savedPassenger,
  }) {
    final router = GoRouter.maybeOf(context);
    if (router != null && router.canPop()) {
      router.pop(savedPassenger);
    } else if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop(savedPassenger);
    } else {
      context.go(RoutePath.savedPassengers);
    }
  }

  void _clearFieldErrors() {
    _fullNameErrorCode = null;
    _displayNameErrorCode = null;
    _mobileErrorCode = null;
    _emailErrorCode = null;
  }

  void _handleSubmit(BuildContext context, SavedPassengersState state) {
    if (state.isLoading) {
      return;
    }

    final validation = SavedPassengerValidator.validate(
      fullName: _fullNameController.text,
      displayName: _displayNameController.text,
      mobile: _mobileController.text,
      email: _emailController.text,
      relationshipLabel: _selectedRelationship,
    );

    if (validation.isLeft()) {
      final failure = validation.fold(
        (Failure f) => f,
        (_) => throw StateError('Unreachable'),
      );
      setState(() {
        _hasSubmitted = true;
        _clearFieldErrors();
        switch (failure.code) {
          case 'full_name_required':
          case 'full_name_too_short':
          case 'full_name_too_long':
            _fullNameErrorCode = failure.code;
          case 'display_name_too_long':
            _displayNameErrorCode = failure.code;
          case 'mobile_required':
          case 'mobile_invalid':
            _mobileErrorCode = failure.code;
          case 'email_invalid':
            _emailErrorCode = failure.code;
        }
      });
      return;
    }

    setState(() {
      _hasSubmitted = true;
      _clearFieldErrors();
    });

    final bloc = context.read<SavedPassengersBloc>();
    if (widget.isEditMode) {
      bloc.add(
        SavedPassengerUpdateRequested(
          id: widget.passengerId ?? '',
          fullName: _fullNameController.text,
          displayName: _displayNameController.text,
          mobile: _mobileController.text,
          email: _emailController.text,
          relationshipLabel: _selectedRelationship,
        ),
      );
    } else {
      bloc.add(
        SavedPassengerAddRequested(
          fullName: _fullNameController.text,
          displayName: _displayNameController.text,
          mobile: _mobileController.text,
          email: _emailController.text,
          relationshipLabel: _selectedRelationship,
        ),
      );
    }
  }

  String? _resolveInlineError(AppLocalizations l10n, String? code) {
    if (code == null) {
      return null;
    }
    return SavedPassengerL10nMapper.resolveFailureMessage(
      l10n,
      failureType: FailureType.validation,
      failureCode: code,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.isEditMode ? l10n.editPassengerTitle : l10n.addPassengerTitle,
        ),
        leading: IconButton(
          key: const Key('saved_passenger_form_back_button'),
          icon: const Icon(Icons.arrow_back),
          onPressed: () => _navigateBack(context),
        ),
      ),
      body: SafeArea(
        child: BlocConsumer<SavedPassengersBloc, SavedPassengersState>(
          listener: (BuildContext context, SavedPassengersState state) {
            if (widget.isEditMode &&
                !_controllersSeeded &&
                state.status == SavedPassengersStatus.passengerLoaded &&
                state.selectedPassenger != null) {
              final p = state.selectedPassenger!;
              _controllersSeeded = true;
              _fullNameController.text = p.fullName;
              _displayNameController.text = p.displayName;
              _mobileController.text = p.mobile;
              _emailController.text = p.email ?? '';
              setState(() {
                _selectedRelationship = p.relationshipLabel;
              });
            }

            if (state.status == SavedPassengersStatus.addSuccess ||
                state.status == SavedPassengersStatus.updateSuccess) {
              final message = state.status == SavedPassengersStatus.addSuccess
                  ? l10n.savedPassengerAddedMessage
                  : l10n.savedPassengerUpdatedMessage;
              ScaffoldMessenger.of(context)
                ..hideCurrentSnackBar()
                ..showSnackBar(
                  SnackBar(
                    content: Text(message),
                    behavior: SnackBarBehavior.floating,
                  ),
                );
              _navigateBack(context, savedPassenger: state.selectedPassenger);
            }
          },
          builder: (BuildContext context, SavedPassengersState state) {
            if (widget.isEditMode && !_controllersSeeded) {
              if (state.status == SavedPassengersStatus.failure) {
                return ErrorView(
                  failureType: state.failureType ?? FailureType.notFound,
                  message: SavedPassengerL10nMapper.resolveFailureMessage(
                    l10n,
                    failureType: state.failureType,
                    failureCode: state.failureCode,
                  ),
                  onRetry: () => context.read<SavedPassengersBloc>().add(
                    SavedPassengerByIdRequested(widget.passengerId ?? ''),
                  ),
                );
              }
              return const LoadingView();
            }

            final showFailureBanner =
                _hasSubmitted && state.status == SavedPassengersStatus.failure;

            return SingleChildScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: EdgeInsets.fromLTRB(
                AppSpacing.lg.w,
                AppSpacing.md.h,
                AppSpacing.lg.w,
                AppSpacing.xl.h,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  ProfileMenuCard(
                    padding: EdgeInsets.all(AppSpacing.lg.w),
                    children: <Widget>[
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          TextField(
                            key: const Key('saved_passenger_full_name_field'),
                            controller: _fullNameController,
                            enabled: !state.isLoading,
                            textInputAction: TextInputAction.next,
                            textCapitalization: TextCapitalization.words,
                            decoration: InputDecoration(
                              labelText: '${l10n.fullNameHint} *',
                              hintText: l10n.fullNameHint,
                              prefixIcon: const Icon(
                                Icons.person_outline_rounded,
                              ),
                              errorText: _resolveInlineError(
                                l10n,
                                _fullNameErrorCode,
                              ),
                            ),
                            onChanged: (_) {
                              if (_fullNameErrorCode != null) {
                                setState(() => _fullNameErrorCode = null);
                              }
                            },
                            onSubmitted: (_) =>
                                _displayNameFocus.requestFocus(),
                          ),
                          AppSpacing.verticalMd,
                          TextField(
                            key: const Key(
                              'saved_passenger_display_name_field',
                            ),
                            controller: _displayNameController,
                            focusNode: _displayNameFocus,
                            enabled: !state.isLoading,
                            textInputAction: TextInputAction.next,
                            textCapitalization: TextCapitalization.words,
                            decoration: InputDecoration(
                              labelText: l10n.displayNameOptionalLabel,
                              hintText: l10n.displayNameHint,
                              prefixIcon: const Icon(Icons.badge_outlined),
                              errorText: _resolveInlineError(
                                l10n,
                                _displayNameErrorCode,
                              ),
                            ),
                            onChanged: (_) {
                              if (_displayNameErrorCode != null) {
                                setState(() => _displayNameErrorCode = null);
                              }
                            },
                            onSubmitted: (_) => _mobileFocus.requestFocus(),
                          ),
                          AppSpacing.verticalMd,
                          TextField(
                            key: const Key('saved_passenger_mobile_field'),
                            controller: _mobileController,
                            focusNode: _mobileFocus,
                            enabled: !state.isLoading,
                            keyboardType: TextInputType.phone,
                            textInputAction: TextInputAction.next,
                            decoration: InputDecoration(
                              labelText: '${l10n.mobileNumberLabel} *',
                              hintText: l10n.mobileBdHint,
                              prefixIcon: const Icon(Icons.phone_outlined),
                              errorText: _resolveInlineError(
                                l10n,
                                _mobileErrorCode,
                              ),
                            ),
                            onChanged: (_) {
                              if (_mobileErrorCode != null) {
                                setState(() => _mobileErrorCode = null);
                              }
                            },
                            onSubmitted: (_) => _emailFocus.requestFocus(),
                          ),
                          AppSpacing.verticalMd,
                          TextField(
                            key: const Key('saved_passenger_email_field'),
                            controller: _emailController,
                            focusNode: _emailFocus,
                            enabled: !state.isLoading,
                            keyboardType: TextInputType.emailAddress,
                            textInputAction: TextInputAction.done,
                            decoration: InputDecoration(
                              labelText: l10n.emailOptionalLabel,
                              hintText: l10n.emailHint,
                              prefixIcon: const Icon(Icons.email_outlined),
                              errorText: _resolveInlineError(
                                l10n,
                                _emailErrorCode,
                              ),
                            ),
                            onChanged: (_) {
                              if (_emailErrorCode != null) {
                                setState(() => _emailErrorCode = null);
                              }
                            },
                            onSubmitted: (_) => _handleSubmit(context, state),
                          ),
                        ],
                      ),
                    ],
                  ),
                  AppSpacing.verticalLg,
                  ProfileMenuCard(
                    padding: EdgeInsets.all(AppSpacing.lg.w),
                    children: <Widget>[
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          ProfileSectionHeader(
                            title: l10n.relationshipOptionalLabel,
                            leadingIcon: Icons.diversity_3_outlined,
                          ),
                          AppSpacing.verticalMd,
                          Wrap(
                            spacing: AppSpacing.sm.w,
                            runSpacing: AppSpacing.sm.h,
                            children: <Widget>[
                              for (final key
                                  in SavedPassengerRelationships.allKeys)
                                ChoiceChip(
                                  key: Key('saved_passenger_rel_$key'),
                                  label: Text(
                                    SavedPassengerL10nMapper.resolveRelationshipLabel(
                                          l10n,
                                          key,
                                        ) ??
                                        key,
                                  ),
                                  selected: _selectedRelationship == key,
                                  onSelected: state.isLoading
                                      ? null
                                      : (bool selected) {
                                          setState(() {
                                            _selectedRelationship = selected
                                                ? key
                                                : null;
                                          });
                                        },
                                ),
                            ],
                          ),
                        ],
                      ),
                    ],
                  ),
                  if (showFailureBanner) ...<Widget>[
                    AppSpacing.verticalMd,
                    Container(
                      key: const Key('saved_passenger_form_error_banner'),
                      padding: EdgeInsets.symmetric(
                        horizontal: AppSpacing.md.w,
                        vertical: AppSpacing.md.h,
                      ),
                      decoration: BoxDecoration(
                        color: isDark
                            ? AppColors.destructiveSurfaceDark
                            : AppColors.destructiveSurfaceLight,
                        borderRadius: BorderRadius.circular(14.r),
                        border: Border.all(
                          color: colorScheme.error.withValues(alpha: 0.4),
                        ),
                      ),
                      child: Row(
                        children: <Widget>[
                          Icon(
                            Icons.error_outline_rounded,
                            size: 20.sp,
                            color: colorScheme.error,
                          ),
                          AppSpacing.horizontalSm,
                          Expanded(
                            child: Text(
                              SavedPassengerL10nMapper.resolveFailureMessage(
                                l10n,
                                failureType: state.failureType,
                                failureCode: state.failureCode,
                              ),
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: colorScheme.error,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  AppSpacing.verticalXl,
                  AppPrimaryButton(
                    key: const Key('saved_passenger_submit_button'),
                    label: widget.isEditMode
                        ? l10n.updatePassengerLabel
                        : l10n.savePassengerLabel,
                    leadingIcon: Icons.check_rounded,
                    isLoading: state.isLoading,
                    onPressed: state.isLoading
                        ? null
                        : () => _handleSubmit(context, state),
                  ),
                  AppSpacing.verticalSm,
                  AppSecondaryButton(
                    key: const Key('saved_passenger_cancel_button'),
                    label: l10n.cancel,
                    onPressed: state.isLoading
                        ? null
                        : () => _navigateBack(context),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
