// lib/features/auth/services/delete_account_flow.dart
// خطوات حذف الحساب كاملة: حذف، وإن لزم رمز تحقق جديد، ثم الانتقال لشاشة الدخول
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:my_first_app/features/auth/screens/verification_screen.dart';
import 'package:my_first_app/features/auth/services/auth_role_repository.dart';
import 'package:my_first_app/core/theme/app_colors.dart';
import 'package:my_first_app/features/provider/widgets/app_button.dart';
import 'package:my_first_app/features/provider/widgets/provider_dialog.dart';

/// ينفّذ الحذف مع نافذة تحميل لا تُغلق، وتُغلق دائمًا بعد العودة (finally)
Future<DeleteResult> _deleteWithLoading(
  BuildContext context,
  Future<DeleteResult> Function() run,
) async {
  // نحفظ الـ Navigator قبل البدء، فالإغلاق يعمل حتى لو تغيّرت الشاشة
  final nav = Navigator.of(context, rootNavigator: true);
  showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => PopScope(
      canPop: false,
      child: Directionality(
        textDirection: TextDirection.rtl,
        child: Dialog(
          backgroundColor: AppColors.white,
          surfaceTintColor: Colors.transparent,
          insetPadding: const EdgeInsets.all(32),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          child: const Padding(
            padding: EdgeInsets.all(16),
            child: Row(
              children: [
                SizedBox(
                  width: 32,
                  height: 32,
                  child: CircularProgressIndicator(
                    color: AppColors.primary600,
                  ),
                ),
                SizedBox(width: 16),
                Text(
                  'جارٍ حذف الحساب...',
                  style: TextStyle(
                    fontSize: 13,
                    color: AppColors.neutralDarkActive,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
  try {
    return await run();
  } finally {
    nav.pop(); // يغلق نافذة التحميل في كل المسارات
  }
}

/// نافذة النجاح: علامة صح + العنوان + "حسنًا"
Future<void> _showDeletedDialog(BuildContext context) {
  return showDialog<void>(
    context: context,
    builder: (dialogContext) => Directionality(
      textDirection: TextDirection.rtl,
      child: Dialog(
        backgroundColor: AppColors.white,
        surfaceTintColor: Colors.transparent,
        insetPadding: const EdgeInsets.all(32),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: const BoxDecoration(
                  color: AppColors.primary50,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.check_rounded,
                  size: 32,
                  color: AppColors.primary600,
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'تم حذف حسابك بنجاح',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: AppColors.neutralDarkActive,
                ),
              ),
              const SizedBox(height: 16),
              AppButton(
                height: 44,
                fontSize: 13,
                text: 'حسنًا',
                onPressed: () => Navigator.pop(dialogContext),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

Future<void> deleteAccountFlow(BuildContext context) async {
  debugPrint('deleteAccountFlow: before deleteAccount #1'); // تشخيص
  var result = await _deleteWithLoading(
    context,
    AuthRoleRepository.deleteAccount,
  );
  debugPrint('deleteAccountFlow: after deleteAccount #1 result=$result'); // تشخيص

  // دخول قديم: نطلب رمزًا جديدًا ثم نعيد المحاولة
  if (result == DeleteResult.needsRecentLogin) {
    if (!context.mounted) return;
    final phone = FirebaseAuth.instance.currentUser?.phoneNumber ?? '';
    debugPrint('deleteAccountFlow: before sendCode phone=$phone'); // تشخيص
    final sent = await AuthRoleRepository.sendCode(phone);
    debugPrint(
      'deleteAccountFlow: after sendCode sent=${sent == null ? null : 'verificationId=${sent.verificationId}'}',
    ); // تشخيص
    if (!context.mounted) return;

    if (sent == null) {
      await showProviderDialog(
        context,
        title: 'تعذّر إرسال الرمز',
        message: 'تحقق من الاتصال بالإنترنت ثم حاول مرة أخرى.',
        confirmText: 'حسنًا',
      );
      return;
    }

    debugPrint('deleteAccountFlow: before push Verification'); // تشخيص
    final ok = await Navigator.pushNamed(
      context,
      'Verification',
      arguments: VerificationArgs(
        phone,
        isReauth: true,
        verificationId: sent.verificationId,
        resendToken: sent.resendToken,
      ),
    );
    debugPrint('deleteAccountFlow: after push Verification ok=$ok'); // تشخيص
    if (ok != true || !context.mounted) return;

    debugPrint('deleteAccountFlow: before deleteAccount #2'); // تشخيص
    // التحقق تمّ للتو: نتخطى فحص الـ4 دقائق، وFirebase نفسه يحكم.
    // needsRecentLogin هنا ← حوار "تعذّر حذف الحساب" تحت (بدون رمز جديد)
    result = await _deleteWithLoading(
      context,
      () => AuthRoleRepository.deleteAccount(skipRecentCheck: true),
    );
    debugPrint('deleteAccountFlow: after deleteAccount #2 result=$result'); // تشخيص
  }

  if (!context.mounted) return;

  if (result != DeleteResult.ok) {
    await showProviderDialog(
      context,
      title: 'تعذّر حذف الحساب',
      message: 'حدثت مشكلة أثناء الحذف، حاول مرة أخرى لاحقًا.',
      confirmText: 'حسنًا',
    );
    return;
  }
  await _showDeletedDialog(context);
  if (!context.mounted) return;

  Navigator.pushNamedAndRemoveUntil(context, 'Login', (route) => false);
}
