import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:jatra_nova/core/constants/app_spacing.dart';
import 'package:jatra_nova/core/theme/app_colors.dart';
import 'package:jatra_nova/core/widgets/app_primary_button.dart';
import 'package:jatra_nova/core/widgets/app_secondary_button.dart';
import 'package:jatra_nova/l10n/app_localizations.dart';

/// Reusable confirmation modal supporting standard and destructive actions.
class ConfirmationDialog extends StatelessWidget {
  const ConfirmationDialog({
    super.key,
    required this.title,
    required this.description,
    this.confirmLabel,
    this.cancelLabel,
    this.onConfirm,
    this.onCancel,
    this.isDestructive = false,
    this.icon,
  });

  final String title;
  final String description;
  final String? confirmLabel;
  final String? cancelLabel;
  final VoidCallback? onConfirm;
  final VoidCallback? onCancel;
  final bool isDestructive;
  final IconData? icon;

  /// Shows [ConfirmationDialog] and returns `true` on confirm, `false` on
  /// cancel, or `null` if dismissed.
  static Future<bool?> show(
    BuildContext context, {
    required String title,
    required String description,
    String? confirmLabel,
    String? cancelLabel,
    VoidCallback? onConfirm,
    VoidCallback? onCancel,
    bool isDestructive = false,
    IconData? icon,
  }) {
    return showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) => ConfirmationDialog(
        title: title,
        description: description,
        confirmLabel: confirmLabel,
        cancelLabel: cancelLabel,
        onConfirm: onConfirm,
        onCancel: onCancel,
        isDestructive: isDestructive,
        icon: icon,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;

    final resolvedIcon =
        icon ??
        (isDestructive
            ? Icons.warning_amber_rounded
            : Icons.help_outline_rounded);
    final iconBgColor = isDestructive
        ? (isDark
              ? AppColors.destructiveSurfaceDark
              : AppColors.destructiveSurfaceLight)
        : colorScheme.primaryContainer;
    final iconColor = isDestructive ? colorScheme.error : colorScheme.primary;

    return Dialog(
      insetPadding: EdgeInsets.symmetric(horizontal: AppSpacing.xl.w),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: 360.w),
        child: Padding(
          padding: EdgeInsets.all(AppSpacing.xl.w),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Container(
                  width: 56.w,
                  height: 56.w,
                  decoration: BoxDecoration(
                    color: iconBgColor,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(resolvedIcon, size: 28.sp, color: iconColor),
                ),
                AppSpacing.verticalLg,
                Text(
                  title,
                  key: const Key('confirmation_dialog_title'),
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: colorScheme.onSurface,
                  ),
                ),
                AppSpacing.verticalSm,
                Text(
                  description,
                  key: const Key('confirmation_dialog_description'),
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
                AppSpacing.verticalXl,
                AppPrimaryButton(
                  key: const Key('confirmation_dialog_confirm_button'),
                  label: confirmLabel ?? l10n.confirm,
                  isDestructive: isDestructive,
                  onPressed: () {
                    Navigator.of(context).pop(true);
                    onConfirm?.call();
                  },
                ),
                AppSpacing.verticalSm,
                AppSecondaryButton(
                  key: const Key('confirmation_dialog_cancel_button'),
                  label: cancelLabel ?? l10n.cancel,
                  onPressed: () {
                    Navigator.of(context).pop(false);
                    onCancel?.call();
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
