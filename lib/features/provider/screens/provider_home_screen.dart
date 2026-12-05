// lib/features/provider/screens/provider_home_screen.dart
import 'package:flutter/material.dart';

import 'package:my_first_app/core/theme/app_colors.dart';
import 'package:my_first_app/core/widgets/notifications_view.dart';
import 'package:my_first_app/features/provider/screens/provider_appointment_details_screen.dart'
    show showProviderDeclineSheet;
import 'package:my_first_app/features/provider/services/provider_appointment_model.dart';
import 'package:my_first_app/features/provider/services/provider_profile_repository.dart';
import 'package:my_first_app/features/provider/widgets/provider_appointment_card.dart';
import 'package:my_first_app/features/provider/widgets/provider_dialog.dart';

class ProviderHomeScreen extends StatefulWidget {
  // يفتح صفحة المواعيد على تبويب معيّن (0 معلقة، 1 قادمة)
  final ValueChanged<int>? onOpenAppointments;

  const ProviderHomeScreen({super.key, this.onOpenAppointments});

  @override
  State<ProviderHomeScreen> createState() => _ProviderHomeScreenState();
}

class _ProviderHomeScreenState extends State<ProviderHomeScreen> {
  static const Color _border = AppColors.border;

  // الاسم الأول من ملفي في Firestore
  String get _providerName =>
      ProviderProfileRepository.name.trim().split(' ').first;
  bool _available = true;

  // الطلبات والمواعيد من المخزن المشترك (استماع مباشر لـ Firestore)
  List<ProviderAppointment> get _requests => ProviderAppointmentRepository
      .appointments
      .value
      .where((a) => a.status == ProviderApptStatus.pending)
      .toList();

  List<ProviderAppointment> get _upcoming => ProviderAppointmentRepository
      .appointments
      .value
      .where((a) => a.status == ProviderApptStatus.confirmed)
      .toList();

  // ───────────────────────── مساعدات ─────────────────────────
  String get _greeting =>
      DateTime.now().hour < 12 ? 'صباح الخير' : 'مساء الخير';

  String _initial(String name) {
    final n = name.trim();
    return n.isEmpty ? '?' : n[0];
  }


  // الطلب الذي يُنفَّذ قبوله أو رفضه الآن (لمنع الضغط المزدوج)
  String? _busyId;

  /// رسالة الخطأ بعد القبول/الرفض، وترجع true عند النجاح
  Future<bool> _handleResult(ProviderActionResult result) async {
    final error = ProviderAppointmentRepository.errorMessage(result);
    if (error == null) return true;
    if (!mounted) return false;
    await showProviderDialog(
      context,
      title: error.$1,
      message: error.$2,
      confirmText: 'حسناً',
    );
    return false;
  }

  Future<void> _accept(ProviderAppointment r) async {
    if (_busyId != null) return;
    setState(() => _busyId = r.id);
    final result = await ProviderAppointmentRepository.accept(r.id);
    if (!mounted) return;
    setState(() => _busyId = null);
    if (!await _handleResult(result) || !mounted) return;
    await showProviderDialog(
      context,
      title: 'تم قبول الطلب',
      message: 'سيظهر الموعد ضمن المواعيد القادمة.',
      confirmText: 'حسناً',
    );
  }

  Future<void> _decline(ProviderAppointment r) async {
    if (_busyId != null) return;
    final reason = await showProviderDeclineSheet(context);
    if (reason == null || !mounted) return;
    setState(() => _busyId = r.id);
    final result = await ProviderAppointmentRepository.decline(r.id, reason);
    if (!mounted) return;
    setState(() => _busyId = null);
    await _handleResult(result);
  }

  void _showDetails(ProviderAppointment a) {
    Navigator.pushNamed(context, 'ProviderAppointmentDetails', arguments: a.id);
  }

  // ───────────────────────── الهيدر والتوفر ─────────────────────────
  Widget _header() {
    final topInset = MediaQuery.paddingOf(context).top;

    return Padding(
      padding: EdgeInsets.fromLTRB(16, topInset + 16, 16, 16),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: AppColors.primary600,
              shape: BoxShape.circle,
              border: Border.all(color: AppColors.primary100, width: 2),
            ),
            child: Text(
              _initial(_providerName),
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: AppColors.white,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '$_greeting، $_providerName',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: AppColors.neutralDarkActive,
                  ),
                ),
                // التخصص من ملفي في Firestore
                Text(
                  ProviderProfileRepository.specialty,
                  style: const TextStyle(
                    fontSize: 13,
                    color: AppColors.neutralDark,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          // عدد غير المقروء فوق الجرس
          NotificationBadge(
            child: Material(
              color: AppColors.white,
              shape: const CircleBorder(side: BorderSide(color: _border)),
              child: IconButton(
                tooltip: 'الإشعارات',
                onPressed: () =>
                    Navigator.pushNamed(context, 'ProviderNotifications'),
                icon: const Icon(
                  Icons.notifications_none_rounded,
                  color: AppColors.neutralDarkActive,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _availabilityCard() {
    return Container(
      height: 56,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _border),
      ),
      child: Row(
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: _available ? AppColors.primary50 : AppColors.neutralLight,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              _available ? Icons.check_rounded : Icons.close_rounded,
              size: 18,
              color: _available ? AppColors.primary600 : AppColors.neutralDark,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _available ? 'متاح للزيارات' : 'غير متاح حاليًا',
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: AppColors.neutralDarkActive,
                  ),
                ),
                if (!_available)
                  const Text(
                    'لن تصلك طلبات جديدة',
                    style: TextStyle(
                      fontSize: 11,
                      color: AppColors.neutralDark,
                    ),
                  ),
              ],
            ),
          ),
          Switch(
            value: _available,
            // 🔥 لاحقاً: حفظ حالة التوفر في Firebase
            onChanged: (v) => setState(() => _available = v),
            activeThumbColor: AppColors.white,
            activeTrackColor: AppColors.primary600,
            inactiveThumbColor: AppColors.white,
            inactiveTrackColor: AppColors.border,
          ),
        ],
      ),
    );
  }

  // ───────────────────────── الإحصائيات ─────────────────────────
  Widget _statCard(IconData icon, String value, String label) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 16),
        decoration: BoxDecoration(
          color: AppColors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: _border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: AppColors.primary50,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, size: 18, color: AppColors.primary600),
            ),
            const SizedBox(height: 8),
            Text(
              value,
              style: const TextStyle(
                fontSize: 20,
                height: 1.2,
                fontWeight: FontWeight.bold,
                color: AppColors.neutralDarkActive,
              ),
            ),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerStart,
              child: Text(
                label,
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.neutralDark,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _stats() {
    return Row(
      children: [
        // كلها من الحجوزات الحقيقية
        _statCard(
          Icons.event,
          '${ProviderAppointmentRepository.visitsToday}',
          'زيارات اليوم',
        ),
        const SizedBox(width: 8),
        _statCard(Icons.hourglass_empty, '${_requests.length}', 'بانتظار الرد'),
        const SizedBox(width: 8),
        _statCard(
          Icons.people,
          '${ProviderAppointmentRepository.patientsCount}',
          'إجمالي المرضى',
        ),
      ],
    );
  }

  // ───────────────────────── مكونات مشتركة ─────────────────────────
  Widget _sectionHeader(
    String title, {
    String? action,
    VoidCallback? onAction,
    Widget? trailing,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: AppColors.neutralDarkActive,
              ),
            ),
          ),
          ?trailing,
          if (action != null)
            InkWell(
              onTap: onAction,
              borderRadius: BorderRadius.circular(8),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                child: Text(
                  action,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AppColors.primary600,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _emptyCard(IconData icon, String title, String message) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 32),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _border),
      ),
      child: Column(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: AppColors.primary50,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Icon(icon, size: 24, color: AppColors.primary600),
          ),
          const SizedBox(height: 8),
          Text(
            title,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.bold,
              color: AppColors.neutralDarkActive,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 12, color: AppColors.neutralDark),
          ),
        ],
      ),
    );
  }

  // ───────────────────────── الطلبات المعلقة ─────────────────────────
  Widget _requestCard(ProviderAppointment r) {
    return ProviderAppointmentCard(
      appointment: r,
      chip: providerExpiryChip(r.expires),
      onTap: () => _showDetails(r),
      // أثناء التنفيذ: الزرّان معطّلان
      footer: IgnorePointer(
        ignoring: _busyId != null,
        child: Opacity(
          opacity: _busyId == r.id ? 0.5 : 1,
          child: ProviderRequestActions(
            onAccept: () => _accept(r),
            onDecline: () => _decline(r),
          ),
        ),
      ),
    );
  }

  Widget _requestsSection() {
    final hasRequests = _requests.isNotEmpty;

    // الأقرب للانتهاء أولاً
    final sorted = [..._requests]
      ..sort((a, b) => a.expiresInMinutes.compareTo(b.expiresInMinutes));
    return Column(
      children: [
        _sectionHeader(
          sorted.length > 1 ? 'طلبات بانتظار الرد' : 'طلب بانتظار الرد',
          // أكثر من طلب: الرابط ينقل لتبويب "معلقة" في صفحة المواعيد
          action: sorted.length > 1
              ? 'عرض كل الطلبات (${sorted.length})'
              : null,
          onAction: () => widget.onOpenAppointments?.call(0),
        ),
        if (!hasRequests)
          _emptyCard(
            Icons.inbox_outlined,
            'لا توجد طلبات الآن',
            'سيظهر هنا أي طلب حجز جديد فور وصوله',
          )
        else
          // نعرض أقرب طلب للانتهاء فقط، والباقي في صفحة المواعيد
          _requestCard(sorted.first),
      ],
    );
  }

  // ───────────────────────── الموعد القادم ─────────────────────────
  Widget _upcomingCard(ProviderAppointment r) {
    return ProviderAppointmentCard(
      appointment: r,
      highlighted: true,
      chip: providerChip('مؤكد', AppColors.primary800, AppColors.white),
      onTap: () => _showDetails(r),
      // الرقم يظهر فقط إذا قُرئت بيانات المريض
      footer: r.phone.isEmpty ? null : ProviderPhoneBox(phone: r.phone),
    );
  }

  Widget _upcomingSection() {
    // نعرض أقرب موعد فقط، والباقي في صفحة المواعيد
    final next = _upcoming.isEmpty ? null : _upcoming.first;
    return Column(
      children: [
        _sectionHeader(
          'موعدك القادم',
          // أكثر من موعد: الرابط ينقل لتبويب "قادمة" في صفحة المواعيد
          action: _upcoming.length > 1
              ? 'عرض كل المواعيد (${_upcoming.length})'
              : null,
          onAction: () => widget.onOpenAppointments?.call(1),
        ),
        if (next == null)
          _emptyCard(
            Icons.event_outlined,
            'لا مواعيد قادمة',
            'تفعيل التوفر يتيح وصول طلبات جديدة',
          )
        else
          _upcomingCard(next),
      ],
    );
  }

  // ───────────────────────── البناء ─────────────────────────
  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: ValueListenableBuilder<List<ProviderAppointment>>(
        valueListenable: ProviderAppointmentRepository.appointments,
        builder: (context, _, _) {
          return Scaffold(
            backgroundColor: AppColors.background,
            // البيانات تصل مباشرة من Firestore، فلا حاجة للسحب للتحديث
            body: ListView(
              padding: EdgeInsets.zero,
              children: [
                _header(),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: _availabilityCard(),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 24, 16, 16),
                  child: Column(
                    children: [
                      _stats(),
                      const SizedBox(height: 24),
                      _requestsSection(),
                      const SizedBox(height: 24),
                      _upcomingSection(),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
