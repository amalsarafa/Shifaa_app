// lib/features/auth/services/route_resolver.dart
// يحدد الشاشة بعد الدخول، وعند فشل الاتصال يعرض شاشة "لا يوجد اتصال"
import 'package:flutter/material.dart';
import 'package:my_first_app/core/services/notifications_repository.dart';
import 'package:my_first_app/features/auth/screens/no_connection_screen.dart';
import 'package:my_first_app/features/auth/services/auth_role_repository.dart';
import 'package:my_first_app/features/patient/services/appointment_repository.dart';
import 'package:my_first_app/features/patient/services/medical_record_repository.dart';
import 'package:my_first_app/features/patient/services/patient_repository.dart';

/// يرجع اسم المسار، أو null إذا ألغى المستخدم (رجع من شاشة عدم الاتصال)
Future<String?> resolveRouteWithRetry(BuildContext context, String phone) async {
  while (true) {
    try {
      final route = await AuthRoleRepository.routeFor(phone);
      if (route == 'Home') {
        await Future.wait([
          PatientRepository.load(),
          MedicalRecordRepository.load(),
        ]);
        // حجوزات المريض: استماع حتى الخروج أو حذف الحساب
        await AppointmentRepository.start();
        // إشعارات المريض داخل التطبيق
        await NotificationsRepository.start();
        // مريض بلا اسم (أول دخول) ← شاشة "أهلًا بك"
        if (PatientRepository.current.value.name.trim().isEmpty) {
          return 'PatientWelcome';
        }
      }
      return route;
    } catch (e) {
      debugPrint('resolveRoute error: $e');
      if (!context.mounted) return null;
      final retry = await Navigator.of(context).push<bool>(
        MaterialPageRoute(builder: (_) => const NoConnectionScreen()),
      );
      if (retry != true) return null;
    }
  }
}
