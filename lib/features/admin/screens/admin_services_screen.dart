// lib/features/admin/screens/admin_services_screen.dart
// خدمات المنصة (هيكل فقط)
import 'package:flutter/material.dart';

import 'package:my_first_app/features/admin/widgets/admin_common.dart';

class AdminServicesScreen extends StatelessWidget {
  const AdminServicesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const AdminPage(
      title: 'الخدمات',
      children: [
        // 🔥 لاحقاً: إدارة الخدمات والفئات والأسعار
        AdminEmptyState(
          icon: Icons.medical_services_outlined,
          message: 'ستتمكن هنا من إدارة خدمات المنصة وأسعارها.',
        ),
      ],
    );
  }
}
