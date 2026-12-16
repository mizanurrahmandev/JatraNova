import 'package:flutter/material.dart';
import 'package:jatra_nova/core/constants/app_spacing.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/core/theme/app_colors.dart';
import 'package:jatra_nova/core/widgets/app_card.dart';
import 'package:jatra_nova/core/widgets/app_secondary_button.dart';
import 'package:jatra_nova/features/booking/presentation/bloc/passenger_info_state.dart';
import 'package:jatra_nova/features/booking/presentation/widgets/booking_l10n_mapper.dart';
import 'package:jatra_nova/l10n/app_localizations.dart';

/// Callback signatures for passenger slot interactions delegated to
/// [PassengerInfoBloc] by the parent page.
typedef GuestFieldChangedCallback =
    void Function({
      required int passengerGroupIndex,
      String? fullName,
      String? mobile,
      String? email,
    });

/// Card representing one seat-occupying passenger slot (`1..seatCount`).
///
/// Enforces BK-02 presentation rules:
/// - Authenticated slot 1: read-only account holder details.
/// - Authenticated slots 2..N: owned Saved Passenger snapshot + picker trigger.
/// - Guest slots 1..N: manual Full Name, Phone Number, and optional Email.
/// - All modes: read-only Adult/Child indicator derived from Search breakdown.
class PassengerSlotCard extends StatelessWidget {
  const PassengerSlotCard({
    super.key,
    required this.slot,
    required this.isConnecting,
    required this.isAuthenticated,
    required this.isDisabled,
    this.slotError,
    required this.l10n,
    required this.onGuestFieldChanged,
    required this.onSelectSavedPassengerPressed,
    required this.onClearSavedPassengerPressed,
  });

  final PassengerSlotState slot;
  final bool isConnecting;
  final bool isAuthenticated;
  final bool isDisabled;
  final Failure? slotError;
  final AppLocalizations l10n;
  final GuestFieldChangedCallback onGuestFieldChanged;
  final VoidCallback onSelectSavedPassengerPressed;
  final VoidCallback onClearSavedPassengerPressed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final idx = slot.passengerGroupIndex;
    final hasSlotError = slotError != null;

    final slotTitle = idx == 1 && isAuthenticated
        ? l10n.passengerSlotPrimaryLabel
        : l10n.passengerSlotNumberLabel(idx);

    final seatLabel = isConnecting && slot.leg2SeatNumber != null
        ? l10n.connectingLegSeatsLabel(
            slot.leg1SeatNumber,
            slot.leg2SeatNumber!,
          )
        : l10n.assignedSeatLabel(slot.leg1SeatNumber);

    final typeLabel = slot.passengerType == BookingPassengerType.adult
        ? l10n.adultTypeLabel
        : l10n.childTypeLabel;

    final errorMessage = hasSlotError
        ? BookingL10nMapper.resolveFailureMessage(l10n, slotError)
        : null;
    final isFieldSpecificError =
        !isAuthenticated && _isFieldLevelErrorCode(slotError?.code);

    return Container(
      key: Key('passenger_slot_card_$idx'),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16.0),
        border: hasSlotError
            ? Border.all(color: colorScheme.error, width: 1.5)
            : null,
      ),
      child: AppCard(
        padding: const EdgeInsets.all(AppSpacing.lg),
        borderRadius: 16.0,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.xs,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: <Widget>[
                Text(
                  slotTitle,
                  key: Key('passenger_slot_${idx}_title'),
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: colorScheme.onSurface,
                  ),
                ),
                Container(
                  key: Key('passenger_slot_${idx}_type_badge'),
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.sm,
                    vertical: 3.0,
                  ),
                  decoration: BoxDecoration(
                    color: slot.passengerType == BookingPassengerType.adult
                        ? colorScheme.primaryContainer
                        : colorScheme.secondaryContainer,
                    borderRadius: BorderRadius.circular(999.0),
                  ),
                  child: Text(
                    typeLabel,
                    style: theme.textTheme.labelSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: slot.passengerType == BookingPassengerType.adult
                          ? colorScheme.onPrimaryContainer
                          : colorScheme.onSecondaryContainer,
                    ),
                  ),
                ),
                Container(
                  key: Key('passenger_slot_${idx}_seat_badge'),
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.sm,
                    vertical: 3.0,
                  ),
                  decoration: BoxDecoration(
                    color: colorScheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(999.0),
                  ),
                  child: Text(
                    seatLabel,
                    style: theme.textTheme.labelSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: colorScheme.onSurface,
                    ),
                  ),
                ),
              ],
            ),
            AppSpacing.verticalMd,
            if (isAuthenticated && slot.isReadOnly)
              _AuthenticatedPrimarySlotBody(slot: slot, l10n: l10n)
            else if (isAuthenticated)
              _AuthenticatedSavedSlotBody(
                slot: slot,
                isDisabled: isDisabled,
                l10n: l10n,
                onSelectSavedPassengerPressed: onSelectSavedPassengerPressed,
                onClearSavedPassengerPressed: onClearSavedPassengerPressed,
              )
            else
              _GuestPassengerFields(
                slot: slot,
                isDisabled: isDisabled,
                slotError: slotError,
                l10n: l10n,
                onChanged: onGuestFieldChanged,
              ),
            if (errorMessage != null && !isFieldSpecificError) ...<Widget>[
              AppSpacing.verticalMd,
              _SlotErrorBanner(
                key: Key('passenger_slot_${idx}_error_banner'),
                message: errorMessage,
              ),
            ],
          ],
        ),
      ),
    );
  }

  static bool _isFieldLevelErrorCode(String? code) {
    if (code == null) {
      return false;
    }
    return code.startsWith('full_name_') ||
        code.startsWith('mobile_') ||
        code.startsWith('email_');
  }
}

class _AuthenticatedPrimarySlotBody extends StatelessWidget {
  const _AuthenticatedPrimarySlotBody({required this.slot, required this.l10n});

  final PassengerSlotState slot;
  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final hasEmail = slot.email != null && slot.email!.trim().isNotEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          l10n.accountHolderReadOnlyHelper,
          key: const Key('passenger_slot_1_readonly_helper'),
          style: theme.textTheme.bodySmall?.copyWith(
            color: colorScheme.onSurfaceVariant,
          ),
        ),
        AppSpacing.verticalMd,
        _ReadOnlyFieldRow(
          key: const Key('passenger_slot_1_readonly_name'),
          icon: Icons.person_outline_rounded,
          label: l10n.fullNameHint,
          value: slot.fullName,
        ),
        AppSpacing.verticalSm,
        _ReadOnlyFieldRow(
          key: const Key('passenger_slot_1_readonly_mobile'),
          icon: Icons.phone_outlined,
          label: l10n.mobileNumberLabel,
          value: slot.mobile,
        ),
        AppSpacing.verticalSm,
        _ReadOnlyFieldRow(
          key: const Key('passenger_slot_1_readonly_email'),
          icon: Icons.email_outlined,
          label: l10n.emailHint,
          value: hasEmail ? slot.email!.trim() : l10n.notProvidedLabel,
          isMuted: !hasEmail,
        ),
      ],
    );
  }
}

class _AuthenticatedSavedSlotBody extends StatelessWidget {
  const _AuthenticatedSavedSlotBody({
    required this.slot,
    required this.isDisabled,
    required this.l10n,
    required this.onSelectSavedPassengerPressed,
    required this.onClearSavedPassengerPressed,
  });

  final PassengerSlotState slot;
  final bool isDisabled;
  final AppLocalizations l10n;
  final VoidCallback onSelectSavedPassengerPressed;
  final VoidCallback onClearSavedPassengerPressed;

  @override
  Widget build(BuildContext context) {
    final idx = slot.passengerGroupIndex;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final hasEmail = slot.email != null && slot.email!.trim().isNotEmpty;

    if (!slot.hasAssignedSavedPassenger) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(
            l10n.selectPassengerRequiredPrompt,
            style: theme.textTheme.bodySmall?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
          AppSpacing.verticalMd,
          AppSecondaryButton(
            key: Key('passenger_slot_${idx}_select_saved_button'),
            label: l10n.selectSavedPassengerLabel,
            leadingIcon: Icons.person_search_outlined,
            onPressed: isDisabled ? null : onSelectSavedPassengerPressed,
          ),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        _ReadOnlyFieldRow(
          key: Key('passenger_slot_${idx}_saved_name'),
          icon: Icons.person_outline_rounded,
          label: l10n.fullNameHint,
          value: slot.fullName,
        ),
        AppSpacing.verticalSm,
        _ReadOnlyFieldRow(
          key: Key('passenger_slot_${idx}_saved_mobile'),
          icon: Icons.phone_outlined,
          label: l10n.mobileNumberLabel,
          value: slot.mobile,
        ),
        if (hasEmail) ...<Widget>[
          AppSpacing.verticalSm,
          _ReadOnlyFieldRow(
            key: Key('passenger_slot_${idx}_saved_email'),
            icon: Icons.email_outlined,
            label: l10n.emailHint,
            value: slot.email!.trim(),
          ),
        ],
        if (slot.isDraftSnapshot) ...<Widget>[
          AppSpacing.verticalSm,
          Text(
            l10n.savedPassengerSnapshotNote,
            key: Key('passenger_slot_${idx}_snapshot_note'),
            style: theme.textTheme.labelSmall?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
        ],
        AppSpacing.verticalMd,
        Row(
          children: <Widget>[
            Expanded(
              child: AppSecondaryButton(
                key: Key('passenger_slot_${idx}_select_saved_button'),
                label: l10n.changeSavedPassengerLabel,
                leadingIcon: Icons.swap_horiz_rounded,
                onPressed: isDisabled ? null : onSelectSavedPassengerPressed,
              ),
            ),
            AppSpacing.horizontalSm,
            IconButton(
              key: Key('passenger_slot_${idx}_clear_button'),
              tooltip: l10n.clearSelectionLabel,
              onPressed: isDisabled ? null : onClearSavedPassengerPressed,
              icon: const Icon(Icons.close_rounded),
            ),
          ],
        ),
      ],
    );
  }
}

class _ReadOnlyFieldRow extends StatelessWidget {
  const _ReadOnlyFieldRow({
    super.key,
    required this.icon,
    required this.label,
    required this.value,
    this.isMuted = false,
  });

  final IconData icon;
  final String label;
  final String value;
  final bool isMuted;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.md,
      ),
      decoration: BoxDecoration(
        color: isDark
            ? AppColors.darkSurfaceSecondary
            : AppColors.lightSurfaceSecondary,
        borderRadius: BorderRadius.circular(14.0),
        border: Border.all(color: colorScheme.outlineVariant),
      ),
      child: Row(
        children: <Widget>[
          Icon(icon, size: 20.0, color: colorScheme.onSurfaceVariant),
          AppSpacing.horizontalMd,
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  label,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 2.0),
                Text(
                  value,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                    color: isMuted
                        ? colorScheme.onSurfaceVariant
                        : colorScheme.onSurface,
                  ),
                ),
              ],
            ),
          ),
          Icon(
            Icons.lock_outline_rounded,
            size: 16.0,
            color: colorScheme.onSurfaceVariant,
          ),
        ],
      ),
    );
  }
}

class _GuestPassengerFields extends StatefulWidget {
  const _GuestPassengerFields({
    required this.slot,
    required this.isDisabled,
    this.slotError,
    required this.l10n,
    required this.onChanged,
  });

  final PassengerSlotState slot;
  final bool isDisabled;
  final Failure? slotError;
  final AppLocalizations l10n;
  final GuestFieldChangedCallback onChanged;

  @override
  State<_GuestPassengerFields> createState() => _GuestPassengerFieldsState();
}

class _GuestPassengerFieldsState extends State<_GuestPassengerFields> {
  late final TextEditingController _nameController;
  late final TextEditingController _mobileController;
  late final TextEditingController _emailController;
  late final FocusNode _nameFocusNode;
  late final FocusNode _mobileFocusNode;
  late final FocusNode _emailFocusNode;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.slot.fullName);
    _mobileController = TextEditingController(text: widget.slot.mobile);
    _emailController = TextEditingController(text: widget.slot.email ?? '');
    _nameFocusNode = FocusNode();
    _mobileFocusNode = FocusNode();
    _emailFocusNode = FocusNode();
  }

  @override
  void didUpdateWidget(covariant _GuestPassengerFields oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncController(
      _nameController,
      _nameFocusNode,
      oldWidget.slot.fullName,
      widget.slot.fullName,
    );
    _syncController(
      _mobileController,
      _mobileFocusNode,
      oldWidget.slot.mobile,
      widget.slot.mobile,
    );
    _syncController(
      _emailController,
      _emailFocusNode,
      oldWidget.slot.email ?? '',
      widget.slot.email ?? '',
    );
  }

  void _syncController(
    TextEditingController controller,
    FocusNode focusNode,
    String oldTarget,
    String newTarget,
  ) {
    if (controller.text == newTarget) {
      return;
    }
    if (focusNode.hasFocus && newTarget.isNotEmpty) {
      return;
    }
    if (oldTarget == newTarget && focusNode.hasFocus) {
      return;
    }
    controller.value = TextEditingValue(
      text: newTarget,
      selection: TextSelection.collapsed(offset: newTarget.length),
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    _mobileController.dispose();
    _emailController.dispose();
    _nameFocusNode.dispose();
    _mobileFocusNode.dispose();
    _emailFocusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final idx = widget.slot.passengerGroupIndex;
    final code = widget.slotError?.code;
    final errorMsg = widget.slotError != null
        ? BookingL10nMapper.resolveFailureMessage(widget.l10n, widget.slotError)
        : null;

    final nameError = code != null && code.startsWith('full_name_')
        ? errorMsg
        : null;
    final mobileError = code != null && code.startsWith('mobile_')
        ? errorMsg
        : null;
    final emailError = code != null && code.startsWith('email_')
        ? errorMsg
        : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          widget.l10n.guestPassengerHelper,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
        AppSpacing.verticalMd,
        TextFormField(
          key: Key('passenger_slot_${idx}_name_field'),
          controller: _nameController,
          focusNode: _nameFocusNode,
          enabled: !widget.isDisabled,
          keyboardType: TextInputType.name,
          textCapitalization: TextCapitalization.words,
          textInputAction: TextInputAction.next,
          decoration: InputDecoration(
            labelText: widget.l10n.fullNameHint,
            hintText: widget.l10n.fullNameHint,
            prefixIcon: const Icon(Icons.person_outline_rounded),
            errorText: nameError,
            errorMaxLines: 2,
          ),
          onChanged: (String value) => widget.onChanged(
            passengerGroupIndex: idx,
            fullName: value,
          ),
        ),
        AppSpacing.verticalMd,
        TextFormField(
          key: Key('passenger_slot_${idx}_mobile_field'),
          controller: _mobileController,
          focusNode: _mobileFocusNode,
          enabled: !widget.isDisabled,
          keyboardType: TextInputType.phone,
          textInputAction: TextInputAction.next,
          decoration: InputDecoration(
            labelText: widget.l10n.mobileNumberLabel,
            hintText: widget.l10n.mobileBdHint,
            prefixIcon: const Icon(Icons.phone_outlined),
            errorText: mobileError,
            errorMaxLines: 2,
          ),
          onChanged: (String value) => widget.onChanged(
            passengerGroupIndex: idx,
            mobile: value,
          ),
        ),
        AppSpacing.verticalMd,
        TextFormField(
          key: Key('passenger_slot_${idx}_email_field'),
          controller: _emailController,
          focusNode: _emailFocusNode,
          enabled: !widget.isDisabled,
          keyboardType: TextInputType.emailAddress,
          textInputAction: idx < 4 ? TextInputAction.next : TextInputAction.done,
          decoration: InputDecoration(
            labelText: widget.l10n.emailOptionalLabel,
            hintText: widget.l10n.emailHint,
            prefixIcon: const Icon(Icons.email_outlined),
            errorText: emailError,
            errorMaxLines: 2,
          ),
          onChanged: (String value) => widget.onChanged(
            passengerGroupIndex: idx,
            email: value,
          ),
        ),
      ],
    );
  }
}

class _SlotErrorBanner extends StatelessWidget {
  const _SlotErrorBanner({super.key, required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final bg = isDark
        ? AppColors.destructiveSurfaceDark
        : AppColors.destructiveSurfaceLight;
    final fg = colorScheme.error;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12.0),
        border: Border.all(color: fg.withValues(alpha: 0.35)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(Icons.error_outline_rounded, size: 18.0, color: fg),
          AppSpacing.horizontalSm,
          Expanded(
            child: Text(
              message,
              style: theme.textTheme.bodySmall?.copyWith(
                color: fg,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
