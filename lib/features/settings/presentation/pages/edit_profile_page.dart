import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';
import 'package:jatra_nova/core/constants/app_spacing.dart';
import 'package:jatra_nova/core/di/injection.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/core/route/route_config.dart';
import 'package:jatra_nova/core/theme/app_colors.dart';
import 'package:jatra_nova/core/utils/session_bloc.dart';
import 'package:jatra_nova/core/widgets/app_primary_button.dart';
import 'package:jatra_nova/core/widgets/app_secondary_button.dart';
import 'package:jatra_nova/core/widgets/error_view.dart';
import 'package:jatra_nova/core/widgets/loading_view.dart';
import 'package:jatra_nova/core/widgets/profile_menu_card.dart';
import 'package:jatra_nova/core/widgets/profile_section_header.dart';
import 'package:jatra_nova/features/authentication/domain/entities/user_entity.dart';
import 'package:jatra_nova/features/settings/domain/entities/profile_avatar_presets.dart';
import 'package:jatra_nova/features/settings/presentation/bloc/edit_profile_bloc.dart';
import 'package:jatra_nova/features/settings/presentation/bloc/edit_profile_event.dart';
import 'package:jatra_nova/features/settings/presentation/bloc/edit_profile_state.dart';
import 'package:jatra_nova/features/settings/presentation/widgets/profile_avatar.dart';
import 'package:jatra_nova/l10n/app_localizations.dart';

/// Authenticated Edit Profile screen allowing updates to Full Name, optional
/// Email, and preset/initials Avatar while keeping Mobile Number read-only.
class EditProfilePage extends StatelessWidget {
  const EditProfilePage({super.key});

  @override
  Widget build(BuildContext context) {
    final userId = context.read<SessionBloc>().state.userId;
    return BlocProvider<EditProfileBloc>(
      create: (_) => getIt<EditProfileBloc>()..add(EditProfileStarted(userId)),
      child: const _EditProfileView(),
    );
  }
}

class _EditProfileView extends StatefulWidget {
  const _EditProfileView();

  @override
  State<_EditProfileView> createState() => _EditProfileViewState();
}

class _EditProfileViewState extends State<_EditProfileView> {
  final TextEditingController _fullNameController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final FocusNode _emailFocusNode = FocusNode();
  bool _controllersSeeded = false;

  @override
  void dispose() {
    _fullNameController.dispose();
    _emailController.dispose();
    _emailFocusNode.dispose();
    super.dispose();
  }

  void _navigateBack(BuildContext context, {UserEntity? updatedUser}) {
    final router = GoRouter.maybeOf(context);
    if (router != null && router.canPop()) {
      router.pop(updatedUser);
    } else if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop(updatedUser);
    } else {
      context.go(RoutePath.profile);
    }
  }

  String? _resolveFullNameError(
    AppLocalizations l10n,
    EditProfileFullNameError? error,
  ) {
    return switch (error) {
      EditProfileFullNameError.required => l10n.fullNameRequiredError,
      EditProfileFullNameError.tooShort => l10n.fullNameTooShortError,
      EditProfileFullNameError.tooLong => l10n.fullNameTooLongError,
      null => null,
    };
  }

  String? _resolveEmailError(
    AppLocalizations l10n,
    EditProfileEmailError? error,
  ) {
    return switch (error) {
      EditProfileEmailError.invalid => l10n.emailInvalidError,
      null => null,
    };
  }

  String _resolveFailureMessage(
    AppLocalizations l10n,
    FailureType? failureType,
  ) {
    return switch (failureType) {
      FailureType.conflict => l10n.emailAlreadyExistsError,
      FailureType.notFound => l10n.errorNotFound,
      FailureType.database => l10n.errorDatabase,
      FailureType.validation => l10n.errorValidation,
      _ => l10n.profileUpdateFailedError,
    };
  }

  String _avatarLabel(AppLocalizations l10n, String avatarKey) {
    return switch (avatarKey) {
      ProfileAvatarPresets.traveler => l10n.avatarPresetTravelerLabel,
      ProfileAvatarPresets.commuter => l10n.avatarPresetCommuterLabel,
      ProfileAvatarPresets.explorer => l10n.avatarPresetExplorerLabel,
      ProfileAvatarPresets.classic => l10n.avatarPresetClassicLabel,
      _ => l10n.avatarInitialsLabel,
    };
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.editProfileTitle),
        leading: IconButton(
          key: const Key('edit_profile_back_button'),
          icon: const Icon(Icons.arrow_back),
          onPressed: () => _navigateBack(context),
        ),
      ),
      body: SafeArea(
        child: BlocConsumer<EditProfileBloc, EditProfileState>(
          listenWhen: (EditProfileState prev, EditProfileState curr) =>
              prev.loadStatus != curr.loadStatus ||
              prev.submitStatus != curr.submitStatus,
          listener: (BuildContext context, EditProfileState state) {
            if (state.loadStatus == EditProfileLoadStatus.ready &&
                !_controllersSeeded) {
              _controllersSeeded = true;
              _fullNameController.text = state.fullName;
              _emailController.text = state.email;
            }
            if (state.submitStatus == EditProfileSubmitStatus.success &&
                state.user != null) {
              ScaffoldMessenger.of(context)
                ..hideCurrentSnackBar()
                ..showSnackBar(
                  SnackBar(
                    content: Text(l10n.profileUpdateSuccessMessage),
                    behavior: SnackBarBehavior.floating,
                  ),
                );
              _navigateBack(context, updatedUser: state.user);
            }
          },
          builder: (BuildContext context, EditProfileState state) {
            if (state.loadStatus == EditProfileLoadStatus.initial ||
                state.loadStatus == EditProfileLoadStatus.loading) {
              return const LoadingView();
            }

            if (state.loadStatus == EditProfileLoadStatus.failure) {
              final userId = context.read<SessionBloc>().state.userId;
              return ErrorView(
                failureType: state.failureType ?? FailureType.unknown,
                onRetry: () {
                  _controllersSeeded = false;
                  context.read<EditProfileBloc>().add(
                    EditProfileStarted(userId),
                  );
                },
              );
            }

            const avatarOptions = <String>[
              ProfileAvatarPresets.initials,
              ...ProfileAvatarPresets.selectablePresets,
            ];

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
                        children: <Widget>[
                          Center(
                            child: ProfileAvatar(
                              fullName: state.fullName,
                              avatarKey: state.avatarKey,
                              radius: 42.r,
                            ),
                          ),
                          AppSpacing.verticalLg,
                          ProfileSectionHeader(
                            title: l10n.chooseAvatarLabel,
                            leadingIcon: Icons.face_retouching_natural_outlined,
                          ),
                          AppSpacing.verticalMd,
                          Wrap(
                            spacing: AppSpacing.sm.w,
                            runSpacing: AppSpacing.sm.h,
                            alignment: WrapAlignment.center,
                            children: <Widget>[
                              for (final key in avatarOptions)
                                _AvatarChoiceChip(
                                  chipKey: Key('edit_profile_avatar_$key'),
                                  label: _avatarLabel(l10n, key),
                                  fullName: state.fullName,
                                  avatarKey: key,
                                  selected: state.avatarKey == key,
                                  enabled: !state.isSubmitting,
                                  onTap: () => context
                                      .read<EditProfileBloc>()
                                      .add(EditProfileAvatarSelected(key)),
                                ),
                            ],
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
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          TextField(
                            key: const Key('edit_profile_full_name_field'),
                            controller: _fullNameController,
                            enabled: !state.isSubmitting,
                            textInputAction: TextInputAction.next,
                            textCapitalization: TextCapitalization.words,
                            decoration: InputDecoration(
                              labelText: '${l10n.fullNameHint} *',
                              hintText: l10n.fullNameHint,
                              prefixIcon: const Icon(
                                Icons.person_outline_rounded,
                              ),
                              errorText: _resolveFullNameError(
                                l10n,
                                state.fullNameError,
                              ),
                            ),
                            onChanged: (String value) => context
                                .read<EditProfileBloc>()
                                .add(EditProfileFullNameChanged(value)),
                            onSubmitted: (_) => _emailFocusNode.requestFocus(),
                          ),
                          AppSpacing.verticalMd,
                          TextField(
                            key: const Key('edit_profile_email_field'),
                            controller: _emailController,
                            focusNode: _emailFocusNode,
                            enabled: !state.isSubmitting,
                            keyboardType: TextInputType.emailAddress,
                            textInputAction: TextInputAction.done,
                            decoration: InputDecoration(
                              labelText: l10n.emailOptionalLabel,
                              hintText: l10n.emailHint,
                              prefixIcon: const Icon(Icons.email_outlined),
                              errorText: _resolveEmailError(
                                l10n,
                                state.emailError,
                              ),
                            ),
                            onChanged: (String value) => context
                                .read<EditProfileBloc>()
                                .add(EditProfileEmailChanged(value)),
                            onSubmitted: (_) => context
                                .read<EditProfileBloc>()
                                .add(const EditProfileSubmitted()),
                          ),
                          AppSpacing.verticalMd,
                          Container(
                            key: const Key('edit_profile_mobile_readonly'),
                            padding: EdgeInsets.symmetric(
                              horizontal: AppSpacing.lg.w,
                              vertical: AppSpacing.md.h,
                            ),
                            decoration: BoxDecoration(
                              color: colorScheme.surfaceContainerHighest
                                  .withValues(alpha: 0.65),
                              borderRadius: BorderRadius.circular(14.r),
                              border: Border.all(
                                color: colorScheme.outlineVariant,
                              ),
                            ),
                            child: Row(
                              children: <Widget>[
                                Icon(
                                  Icons.phone_outlined,
                                  size: 20.sp,
                                  color: colorScheme.onSurfaceVariant,
                                ),
                                AppSpacing.horizontalMd,
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: <Widget>[
                                      Text(
                                        l10n.phoneHint,
                                        style: theme.textTheme.labelSmall
                                            ?.copyWith(
                                              color:
                                                  colorScheme.onSurfaceVariant,
                                            ),
                                      ),
                                      SizedBox(height: 2.h),
                                      Text(
                                        state.mobile,
                                        style: theme.textTheme.bodyLarge
                                            ?.copyWith(
                                              fontWeight: FontWeight.w600,
                                              color: colorScheme.onSurface,
                                            ),
                                      ),
                                    ],
                                  ),
                                ),
                                Icon(
                                  Icons.lock_outline_rounded,
                                  size: 18.sp,
                                  color: colorScheme.onSurfaceVariant,
                                ),
                              ],
                            ),
                          ),
                          AppSpacing.verticalXs,
                          Padding(
                            padding: EdgeInsets.symmetric(
                              horizontal: AppSpacing.xs.w,
                            ),
                            child: Text(
                              l10n.mobileNumberReadOnlyHint,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  if (state.submitStatus ==
                      EditProfileSubmitStatus.failure) ...<Widget>[
                    AppSpacing.verticalMd,
                    Container(
                      key: const Key('edit_profile_error_banner'),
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
                              _resolveFailureMessage(l10n, state.failureType),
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
                    key: const Key('edit_profile_save_button'),
                    label: l10n.saveChangesLabel,
                    leadingIcon: Icons.check_rounded,
                    isLoading: state.isSubmitting,
                    onPressed: state.isSubmitting
                        ? null
                        : () => context.read<EditProfileBloc>().add(
                            const EditProfileSubmitted(),
                          ),
                  ),
                  AppSpacing.verticalSm,
                  AppSecondaryButton(
                    key: const Key('edit_profile_cancel_button'),
                    label: l10n.cancel,
                    onPressed: state.isSubmitting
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

class _AvatarChoiceChip extends StatelessWidget {
  const _AvatarChoiceChip({
    required this.chipKey,
    required this.label,
    required this.fullName,
    required this.avatarKey,
    required this.selected,
    required this.enabled,
    required this.onTap,
  });

  final Key chipKey;
  final String label;
  final String fullName;
  final String avatarKey;
  final bool selected;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return InkWell(
      key: chipKey,
      onTap: enabled ? onTap : null,
      borderRadius: BorderRadius.circular(14.r),
      child: Container(
        constraints: BoxConstraints(minWidth: 82.w, minHeight: 74.h),
        padding: EdgeInsets.symmetric(
          horizontal: AppSpacing.sm.w,
          vertical: AppSpacing.sm.h,
        ),
        decoration: BoxDecoration(
          color: selected
              ? colorScheme.primaryContainer.withValues(alpha: 0.7)
              : colorScheme.surfaceContainerHighest.withValues(alpha: 0.45),
          borderRadius: BorderRadius.circular(14.r),
          border: Border.all(
            color: selected ? colorScheme.primary : colorScheme.outlineVariant,
            width: selected ? 1.8 : 1.0,
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            ProfileAvatar(
              fullName: fullName,
              avatarKey: avatarKey,
              radius: 20.r,
            ),
            AppSpacing.verticalXs,
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelSmall?.copyWith(
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                color: selected ? colorScheme.primary : colorScheme.onSurface,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
