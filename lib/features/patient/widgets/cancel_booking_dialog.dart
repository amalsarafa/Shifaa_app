// lib/features/patient/widgets/cancel_booking_dialog.dart
// حوار تأكيد الإلغاء وتنفيذه، مشترك بين "حجوزاتي" و"الرئيسية"
import 'package:flutter/material.dart';
import 'package:my_first_app/core/theme/app_colors.dart';
import 'package:my_first_app/features/patient/services/appointment_model.dart';
import 'package:my_first_app/features/patient/services/appointment_repository.dart';
import 'package:my_first_app/features/patient/widgets/app_button.dart';
import 'package:my_first_app/features/provider/widgets/provider_dialog.dart';

/// يرجع true إذا أكّد المريض الإلغاء.
/// [booking] = true لحجز مؤكد ("الحجز")، وإلا لطلب معلّق ("الطلب")
Future<bool> showCancelBookingDialog(
  BuildContext context, {
  bool booking = false,
}) async {
  final word = booking ? 'الحجز' : 'الطلب';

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
              Text(
                'هل أنت متأكد من إلغاء $word؟',
                textAlign: TextAlign.center,
                style: const TextStyle(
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
                      label: 'نعم، إلغاء $word',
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

/// يسأل المريض، ثم يلغي في Firestore ويعرض رسالة الخطأ إن فشل.
/// [onBusy] يُستدعى بـ true قبل الكتابة وبـ false بعدها (لتعطيل الأزرار).
/// يرجع true عند نجاح الإلغاء فقط
Future<bool> cancelBookingWithConfirm(
  BuildContext context,
  Appointment a, {
  required ValueChanged<bool> onBusy,
}) async {
  final booking = a.status == AppointmentStatus.confirmed;
  if (!await showCancelBookingDialog(context, booking: booking)) return false;
  if (!context.mounted) return false;

  onBusy(true);
  final result = await AppointmentRepository.cancelBooking(a);
  onBusy(false);
  if (result == CancelResult.ok) return true;
  if (!context.mounted) return false;

  final title = booking ? 'تعذّر إلغاء الحجز' : 'تعذّر إلغاء الطلب';
  final message = switch (result) {
    CancelResult.notAllowed =>
      booking
          ? 'لم يعد بالإمكان إلغاء هذا الحجز من التطبيق. تواصل مع الدعم.'
          : 'انتهت مهلة هذا الطلب.',
    CancelResult.offline => 'تعذّر الاتصال بالإنترنت، تحقق منه وحاول مرة أخرى',
    _ => 'تعذّر تنفيذ الطلب، حاول مرة أخرى',
  };
  await showProviderDialog(
    context,
    title: title,
    message: message,
    confirmText: 'حسناً',
  );
  return false;
}
