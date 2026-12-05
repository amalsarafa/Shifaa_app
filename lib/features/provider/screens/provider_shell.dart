// lib/features/provider/screens/provider_shell.dart
import 'package:flutter/material.dart';

import 'package:firebase_core/firebase_core.dart' show FirebaseException;

import 'package:my_first_app/core/services/notifications_repository.dart';
import 'package:my_first_app/core/theme/app_colors.dart';
import 'package:my_first_app/features/auth/screens/provider_pending_screen.dart';
import 'package:my_first_app/features/auth/services/auth_role_repository.dart';
import 'package:my_first_app/features/provider/screens/provider_appointments_screen.dart';
import 'package:my_first_app/features/provider/screens/provider_home_screen.dart';
import 'package:my_first_app/features/provider/screens/provider_patients_screen.dart';
import 'package:my_first_app/features/provider/screens/provider_profile_screen.dart';
import 'package:my_first_app/features/provider/services/provider_appointment_model.dart';
import 'package:my_first_app/features/provider/services/provider_profile_repository.dart';
import 'package:my_first_app/features/provider/services/provider_reviews_repository.dart';
import 'package:my_first_app/features/provider/widgets/app_button.dart';
import 'package:my_first_app/features/provider/widgets/bottom_nav_bar.dart';

class ProviderShell extends StatefulWidget {
  const ProviderShell({super.key});

  @override
  State<ProviderShell> createState() => _ProviderShellState();
}

class _ProviderShellState extends State<ProviderShell> {
  int _currentIndex = 0;
  bool _loaded = false; // تم تحميل بياناتي من Firestore
  bool _failed = false; // فشل التحميل (الاتصال)
  bool _offline = false; // سبب الفشل انقطاع الاتصال (وليس خطأً آخر)

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  // بعد القبول مباشرة ننتظر إنشاء حسابه ثم نقرأ بياناته
  Future<void> _loadProfile() async {
    setState(() => _failed = false);
    try {
      await AuthRoleRepository.ensureProviderAccount();
      await ProviderProfileRepository.load();
      // حجوزات المقدم: استماع حتى الخروج أو حذف الحساب
      await ProviderAppointmentRepository.start();
      // ملخص تقييماتي (المعدّل والعدد): استماع لمستندي
      await ProviderReviewsRepository.start();
      // إشعاراتي داخل التطبيق: استماع حتى الخروج أو حذف الحساب
      await NotificationsRepository.start();
      if (mounted) setState(() => _loaded = true);
    } catch (e) {
      debugPrint('provider load error: $e');
      if (mounted) {
        setState(() {
          _failed = true;
          // فقط انقطاع الاتصال نسمّيه «لا يوجد اتصال»
          _offline =
              e is FirebaseException &&
              (e.code == 'unavailable' || e.code == 'deadline-exceeded');
        });
      }
    }
  }

  final _appointmentsTab = ValueNotifier<int>(0);

  // يفتح صفحة المواعيد على التبويب المطلوب
  void _openAppointments(int tab) {
    _appointmentsTab.value = tab;
    setState(() => _currentIndex = 1);
  }

  late final List<Widget> _pages = [
    ProviderHomeScreen(onOpenAppointments: _openAppointments),
    ProviderAppointmentsScreen(tabRequest: _appointmentsTab),
    const ProviderPatientsScreen(),
    const ProviderMyProfileScreen(),
  ];

  @override
  void dispose() {
    _appointmentsTab.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // قبل اكتمال التحميل: مؤشر انتظار، أو رسالة عدم اتصال مع إعادة المحاولة
    if (!_loaded) {
      return Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(
          backgroundColor: AppColors.background,
          body: SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: _failed
                  ? Column(
                      children: [
                        const Spacer(),
                        ProviderStatusMessage(
                          icon: _offline
                              ? Icons.wifi_off_outlined
                              : Icons.error_outline,
                          title: _offline
                              ? 'لا يوجد اتصال بالإنترنت'
                              : 'تعذّر تحميل بياناتك',
                          message: _offline
                              ? 'يُرجى التأكد من الاتصال بالإنترنت ثم المحاولة مرة أخرى.'
                              : 'حدثت مشكلة غير متوقعة. يُرجى المحاولة مرة أخرى، وإن تكررت يُرجى التواصل مع الدعم.',
                        ),
                        const Spacer(),
                        AppButton(
                          text: 'إعادة المحاولة',
                          fontSize: 15,
                          onPressed: _loadProfile,
                        ),
                      ],
                    )
                  : const Center(
                      child: CircularProgressIndicator(
                        color: AppColors.primary600,
                      ),
                    ),
            ),
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: AppColors.background,
      body: IndexedStack(index: _currentIndex, children: _pages),
      bottomNavigationBar: ProviderBottomNav(
        currentIndex: _currentIndex,
        onTap: (i) => setState(() => _currentIndex = i),
      ),
    );
  }
}
