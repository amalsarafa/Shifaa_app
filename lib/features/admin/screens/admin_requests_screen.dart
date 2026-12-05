// lib/features/admin/screens/admin_requests_screen.dart
// الطلبات: طلبات الانضمام والبلاغات، مع شرائح الحالة (القوائم فارغة الآن)
import 'package:flutter/material.dart';

import 'package:my_first_app/features/admin/widgets/admin_common.dart';

class AdminRequestsScreen extends StatefulWidget {
  const AdminRequestsScreen({super.key});

  @override
  State<AdminRequestsScreen> createState() => _AdminRequestsScreenState();
}

class _AdminRequestsScreenState extends State<AdminRequestsScreen> {
  static const _sections = ['طلبات الانضمام', 'البلاغات'];

  // شرائح كل قسم
  static const _joinStatuses = ['قيد المراجعة', 'مقبولة', 'مرفوضة'];
  static const _reportStatuses = ['مفتوحة', 'تم البتّ'];

  int _section = 0;
  // الشريحة المختارة لكل قسم (تبقى عند التبديل)
  final List<int> _status = [0, 0];

  bool get _isJoin => _section == 0;

  @override
  Widget build(BuildContext context) {
    final statuses = _isJoin ? _joinStatuses : _reportStatuses;
    final status = statuses[_status[_section]];

    return AdminPage(
      title: 'الطلبات',
      children: [
        AdminSegmented(
          labels: _sections,
          selected: _section,
          onChanged: (i) => setState(() => _section = i),
        ),
        const SizedBox(height: 16),
        AdminStatusChips(
          labels: statuses,
          selected: _status[_section],
          onChanged: (i) => setState(() => _status[_section] = i),
        ),
        const SizedBox(height: 16),
        // 🔥 لاحقاً: القوائم من joinRequests و bookings (status == notDone)
        AdminEmptyState(
          icon: _isJoin ? Icons.how_to_reg_outlined : Icons.report_outlined,
          message: _isJoin
              ? 'ستظهر هنا طلبات الانضمام ($status).'
              : 'ستظهر هنا البلاغات ($status).',
        ),
      ],
    );
  }
}
