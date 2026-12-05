// lib/features/admin/screens/admin_shell.dart
// صدفة تطبيق المشرف: الشاشات الخمس والشريط السفلي، وتشغيل عدّاد الشارة
import 'package:flutter/material.dart';

import 'package:my_first_app/core/theme/app_colors.dart';
import 'package:my_first_app/features/admin/screens/admin_home_screen.dart';
import 'package:my_first_app/features/admin/screens/admin_profile_screen.dart';
import 'package:my_first_app/features/admin/screens/admin_requests_screen.dart';
import 'package:my_first_app/features/admin/screens/admin_services_screen.dart';
import 'package:my_first_app/features/admin/screens/admin_users_screen.dart';
import 'package:my_first_app/features/admin/services/admin_repository.dart';
import 'package:my_first_app/features/admin/widgets/admin_bottom_nav_bar.dart';

class AdminShell extends StatefulWidget {
  const AdminShell({super.key});

  @override
  State<AdminShell> createState() => _AdminShellState();
}

class _AdminShellState extends State<AdminShell> {
  int _currentIndex = 0;

  // نفس ترتيب الشريط: الرئيسية، المستخدمون، الطلبات، الخدمات، حسابي
  static const List<Widget> _pages = [
    AdminHomeScreen(),
    AdminUsersScreen(),
    AdminRequestsScreen(),
    AdminServicesScreen(),
    AdminProfileScreen(),
  ];

  @override
  void initState() {
    super.initState();
    // عدد ما ينتظر القرار: استماع حتى الخروج
    AdminRepository.start();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: IndexedStack(index: _currentIndex, children: _pages),
      bottomNavigationBar: AdminBottomNav(
        currentIndex: _currentIndex,
        onTap: (i) => setState(() => _currentIndex = i),
      ),
    );
  }
}
