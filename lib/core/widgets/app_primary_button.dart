import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:jatra_nova/core/constants/app_spacing.dart';
import 'package:jatra_nova/core/theme/app_text_styles.dart';

/// Shared primary action button aligned with [AppTheme]'s
/// `elevatedButtonTheme`, supporting loading, disabled, and destructive states.
class AppPrimaryButton extends StatelessWidget {
  const AppPrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.leadingIcon,
    this.trailingIcon,
    this.isLoading = false,
    this.expand = true,
    this.isDestructive = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? leadingIcon;
  final IconData? trailingIcon;
  final bool isLoading;
  final bool expand;
  final bool isDestructive;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final effectiveOnPressed = isLoading ? null : onPressed;

    final loadingIndicatorColor = effectiveOnPressed == null
        ? colorScheme.onSurfaceVariant
        : (isDestructive ? colorScheme.onError : colorScheme.onPrimary);

    final child = Row(
      mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: <Widget>[
        if (isLoading) ...<Widget>[
          SizedBox(
            width: 18.w,
            height: 18.w,
            child: CircularProgressIndicator(
              strokeWidth: 2.2,
              color: loadingIndicatorColor,
            ),
          ),
          AppSpacing.horizontalSm,
        ] else if (leadingIcon != null) ...<Widget>[
          Icon(leadingIcon, size: 18.sp),
          AppSpacing.horizontalSm,
        ],
        Flexible(
          child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
        ),
        if (!isLoading && trailingIcon != null) ...<Widget>[
          AppSpacing.horizontalSm,
          Icon(trailingIcon, size: 18.sp),
        ],
      ],
    );

    final button = ElevatedButton(
      onPressed: effectiveOnPressed,
      style: ElevatedButton.styleFrom(
        backgroundColor: isDestructive ? colorScheme.error : null,
        foregroundColor: isDestructive ? colorScheme.onError : null,
        elevation: 0,
        shadowColor: Colors.transparent,
        minimumSize: Size(expand ? double.infinity : 0, 48.h),
        padding: EdgeInsets.symmetric(
          horizontal: AppSpacing.lg.w,
          vertical: AppSpacing.md.h,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14.r),
        ),
        textStyle: AppTextStyles.buttonLabel(context),
      ),
      child: child,
    );

    return expand ? SizedBox(width: double.infinity, child: button) : button;
  }
}
