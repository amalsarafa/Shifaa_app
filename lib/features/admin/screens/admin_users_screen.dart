// lib/features/admin/screens/admin_users_screen.dart
// المستخدمون: مقدمو الرعاية والمرضى، مع حقل بحث (القوائم فارغة الآن)
import 'package:flutter/material.dart';

import 'package:my_first_app/core/theme/app_colors.dart';
import 'package:my_first_app/features/admin/widgets/admin_common.dart';

class AdminUsersScreen extends StatefulWidget {
  const AdminUsersScreen({super.key});

  @override
  State<AdminUsersScreen> createState() => _AdminUsersScreenState();
}

class _AdminUsersScreenState extends State<AdminUsersScreen> {
  static const _sections = ['مقدمو الرعاية', 'المرضى'];

  final _searchCtrl = TextEditingController();
  int _section = 0;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final providers = _section == 0;
    return AdminPage(
      title: 'المستخدمون',
      children: [
        AdminSegmented(
          labels: _sections,
          selected: _section,
          onChanged: (i) => setState(() => _section = i),
        ),
        const SizedBox(height: 16),
        _searchField(providers),
        const SizedBox(height: 16),
        // 🔥 لاحقاً: القوائم من providers و users (role == patient)
        AdminEmptyState(
          icon: Icons.groups_outlined,
          message: providers
              ? 'ستظهر هنا قائمة مقدمي الرعاية.'
              : 'ستظهر هنا قائمة المرضى.',
        ),
      ],
    );
  }

  /// نفس حقل البحث في «حجوزاتي»
  Widget _searchField(bool providers) {
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(16),
      borderSide: const BorderSide(color: AppColors.border),
    );
    return TextField(
      controller: _searchCtrl,
      style: const TextStyle(fontSize: 13, color: AppColors.neutralDarkActive),
      decoration: InputDecoration(
        hintText: providers ? 'ابحث عن مقدم رعاية' : 'ابحث عن مريض',
        hintStyle: const TextStyle(fontSize: 13, color: AppColors.neutralDark),
        prefixIcon: const Icon(
          Icons.search_rounded,
          size: 20,
          color: AppColors.neutralDark,
        ),
        filled: true,
        fillColor: AppColors.white,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16),
        border: border,
        enabledBorder: border,
        focusedBorder: border.copyWith(
          borderSide: const BorderSide(color: AppColors.primary600),
        ),
      ),
    );
  }
}
