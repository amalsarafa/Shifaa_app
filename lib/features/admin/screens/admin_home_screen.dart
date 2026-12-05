// lib/features/admin/screens/admin_home_screen.dart
// رئيسية المشرف (هيكل فقط)
import 'package:flutter/material.dart';

import 'package:my_first_app/features/admin/widgets/admin_common.dart';

class AdminHomeScreen extends StatelessWidget {
  const AdminHomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const AdminPage(
      title: 'الرئيسية',
      children: [
        // 🔥 لاحقاً: ملخص الأرقام (الطلبات، البلاغات، الحجوزات اليوم)
        AdminEmptyState(
          icon: Icons.dashboard_outlined,
          message: 'ستظهر هنا نظرة عامة على نشاط التطبيق.',
        ),
      ],
    );
  }
}
