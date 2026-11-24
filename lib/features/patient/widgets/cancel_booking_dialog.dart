// lib/features/patient/widgets/cancel_booking_dialog.dart
// حوار تأكيد إلغاء الطلب، مشترك بين "حجوزاتي" و"الرئيسية"
import 'package:flutter/material.dart';
import 'package:my_first_app/core/theme/app_colors.dart';
import 'package:my_first_app/features/patient/widgets/app_button.dart';

/// يرجع true إذا أكّد المريض الإلغاء
Future<bool> showCancelBookingDialog(BuildContext context) async {
  Widget button({
    required String label,
    required VoidCallback onPressed,
    required Color background,
    required Color foreground,
    Color? borderColor,
  }) {
    return AppButton(
      height: 44,
      fontSize: 13,
      text: label,
      onPressed: onPressed,
      backgroundColor: background,
      foregroundColor: foreground,
      borderColor: borderColor,
    );
  }

  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => Directionality(
      textDirection: TextDirection.rtl,
      child: Dialog(
        backgroundColor: AppColors.white,
        surfaceTintColor: Colors.transparent,
        insetPadding: const EdgeInsets.all(16),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'هل أنت متأكد من إلغاء الطلب؟',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: AppColors.neutralDarkActive,
                ),
              ),
              const SizedBox(height: 8),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: button(
                      label: 'نعم، إلغاء الطلب',
                      background: AppColors.error700,
                      foreground: AppColors.white,
                      onPressed: () => Navigator.pop(dialogContext, true),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: button(
                      label: 'إلغاء',
                      background: AppColors.white,
                      foreground: AppColors.neutralDarkActive,
                      borderColor: AppColors.border,
                      onPressed: () => Navigator.pop(dialogContext, false),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    ),
  );
  return confirmed == true;
}
