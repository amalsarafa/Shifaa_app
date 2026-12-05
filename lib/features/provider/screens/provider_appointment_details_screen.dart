// lib/features/provider/screens/provider_appointment_details_screen.dart
import 'dart:async';

import 'package:flutter/material.dart';

import 'package:my_first_app/core/theme/app_colors.dart';
import 'package:my_first_app/features/provider/services/provider_appointment_model.dart';
import 'package:my_first_app/features/provider/widgets/app_button.dart';
import 'package:my_first_app/features/provider/widgets/provider_dialog.dart';

class ProviderAppointmentDetailsScreen extends StatelessWidget {
  const ProviderAppointmentDetailsScreen({super.key});

  static const Color _border = AppColors.border;

  // ───────────────────────── مكونات ─────────────────────────
  Widget _header(BuildContext context) {
    return SizedBox(
      height: 56,
      child: Row(
        children: [
          IconButton(
            tooltip: 'رجوع',
            onPressed: () => Navigator.pop(context),
            icon: const Icon(
              Icons.arrow_back_ios_new,
              size: 20,
              color: AppColors.neutralDarkActive,
            ),
          ),
          const Expanded(
            child: Text(
              'تفاصيل الموعد',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: AppColors.neutralDarkActive,
              ),
            ),
          ),
          const SizedBox(width: 48),
        ],
      ),
    );
  }

  Widget _chip(String label, Color bg, Color fg) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Text(
        label,
        style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: fg),
      ),
    );
  }

  Widget _statusChip(ProviderAppointment a) {
    switch (a.status) {
      case ProviderApptStatus.pending:
        return _chip(
          a.expires.isEmpty ? 'بانتظار الرد' : a.expires,
          AppColors.warningLight,
          AppColors.warningDark,
        );
      case ProviderApptStatus.confirmed:
        return _chip('مؤكد', AppColors.primary800, AppColors.white);
      case ProviderApptStatus.awaitingPatientConfirmation:
        return _chip(
          'بانتظار تأكيد المريض',
          AppColors.infoLight,
          AppColors.infoDark,
        );
      case ProviderApptStatus.completed:
        return _chip('مكتمل', AppColors.primary50, AppColors.primary800);
      case ProviderApptStatus.disputed:
        return _chip(
          'بلاغ قيد المراجعة',
          AppColors.error50,
          AppColors.error800,
        );
      case ProviderApptStatus.declined:
        return _chip('مرفوض', AppColors.error50, AppColors.error800);
      case ProviderApptStatus.canceledByPatient:
        return _chip(
          'ألغاه المريض',
          AppColors.neutralLight,
          AppColors.neutralDarkActive,
        );
      case ProviderApptStatus.expired:
        return _chip(
          'منتهي',
          AppColors.neutralLight,
          AppColors.neutralDarkActive,
        );
      case ProviderApptStatus.canceledByProvider:
        return _chip(
          'أُلغي من جهتك',
          AppColors.neutralLight,
          AppColors.neutralDarkActive,
        );
    }
  }

  /// "ذكر · 41 سنة"، ونتجاهل الجزء غير المعروف
  String _genderAge(ProviderAppointment a) {
    return [
      if (a.gender.isNotEmpty) a.gender,
      if (a.age > 0) '${a.age} سنة',
    ].join(' · ');
  }

  Widget _patientCard(ProviderAppointment a) {
    final green = a.status == ProviderApptStatus.confirmed;
    final n = a.patientName.trim();

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: green ? AppColors.primary100 : AppColors.white,
        borderRadius: BorderRadius.circular(16),
        border: green ? null : Border.all(color: _border),
      ),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: AppColors.primary50,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              n.isEmpty ? '?' : n[0],
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: AppColors.primary800,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  a.patientName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: AppColors.neutralDarkActive,
                  ),
                ),
                if (_genderAge(a).isNotEmpty)
                  Text(
                    _genderAge(a),
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.neutralDark,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          _statusChip(a),
        ],
      ),
    );
  }

  Widget _title(String text, {String? sub}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.bold,
                color: AppColors.neutralDarkActive,
              ),
            ),
          ),
          if (sub != null)
            Text(
              sub,
              style: const TextStyle(
                fontSize: 12,
                color: AppColors.neutralDark,
              ),
            ),
        ],
      ),
    );
  }

  /// صف معلومة: أيقونة، عنوان صغير، قيمة
  Widget _infoRow(
    IconData icon,
    String label,
    String value, {
    bool last = false,
    bool ltr = false,
    // اختياري: ألوان الأيقونة، ومحتوى بدل نص القيمة (عدة أسطر)
    Color iconBg = AppColors.primary50,
    Color iconColor = AppColors.primary600,
    Widget? valueWidget,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        border: last ? null : const Border(bottom: BorderSide(color: _border)),
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: iconBg,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, size: 20, color: iconColor),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.neutralDark,
                  ),
                ),
                if (valueWidget != null)
                  valueWidget
                else
                  SizedBox(
                    width: double.infinity,
                    child: Text(
                      value,
                      textDirection: ltr ? TextDirection.ltr : null,
                      textAlign: ltr ? TextAlign.right : null,
                      style: const TextStyle(
                        fontSize: 14,
                        height: 1.5,
                        fontWeight: FontWeight.w600,
                        color: AppColors.neutralDarkActive,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _card(List<Widget> children) {
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _border),
      ),
      child: Column(children: children),
    );
  }

  Widget _visitInfo(ProviderAppointment a) {
    final rows = <Widget>[
      _infoRow(Icons.medical_services_outlined, 'الخدمة', a.service),
      _infoRow(Icons.event_outlined, 'الموعد', '${a.date}، ${a.time}'),
      // العنوان يظهر فقط إذا قُرئت بيانات المريض
      if (a.place.isNotEmpty || a.address.isNotEmpty)
        _infoRow(
          Icons.location_on_outlined,
          'العنوان',
          [a.place, a.address].where((s) => s.isNotEmpty).join(' · '),
        ),
      if (a.notes.isNotEmpty)
        _infoRow(Icons.notes_rounded, 'ملاحظات المريض', a.notes),
      if (a.status == ProviderApptStatus.declined && a.declineReason.isNotEmpty)
        _infoRow(Icons.block_outlined, 'سبب الرفض', a.declineReason),
      if (a.status == ProviderApptStatus.canceledByProvider &&
          (a.cancelReason?.trim() ?? '').isNotEmpty)
        _infoRow(Icons.block_outlined, 'سبب الإلغاء', a.cancelReason!.trim()),
    ];
    rows.add(
      _infoRow(
        Icons.payments_outlined,
        'الأجر',
        '${a.price} ₪ · الدفع عند الزيارة   ',
        last: true,
      ),
    );
    return _card(rows);
  }

  // ── السجل الطبي
  /// خانة من الصف العلوي (فصيلة الدم / الطول / الوزن)
  Widget _stat(String label, String value) {
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: const TextStyle(
                fontSize: 12,
                color: AppColors.neutralDark,
              ),
            ),
            Text(
              value,
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.bold,
                color: AppColors.primary700,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _medicalRecord(PatientMedicalInfo m) {
    if (m.isEmpty) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _title('السجل الطبي'),
          _card([
            const Padding(
              padding: EdgeInsets.all(16),
              child: SizedBox(
                width: double.infinity,
                child: Text(
                  'لم يُسجَّل سجل طبي',
                  style: TextStyle(fontSize: 13, color: AppColors.neutralDark),
                ),
              ),
            ),
          ]),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _title('السجل الطبي'),
        _card([
          // أ. ثلاث خانات متساوية بينها خطوط عمودية، وخط تحت الصف
          Container(
            decoration: const BoxDecoration(
              border: Border(bottom: BorderSide(color: _border)),
            ),
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _stat('فصيلة الدم', m.bloodType.isEmpty ? '—' : m.bloodType),
                  const VerticalDivider(width: 1, thickness: 1, color: _border),
                  _stat('الطول', m.heightCm > 0 ? '${m.heightCm} سم' : '—'),
                  const VerticalDivider(width: 1, thickness: 1, color: _border),
                  _stat('الوزن', m.weightKg > 0 ? '${m.weightKg} كغ' : '—'),
                ],
              ),
            ),
          ),
          // ب. الحساسية (لا يظهر الصف إذا كانت القائمة فارغة)
          if (m.allergies.isNotEmpty)
            _infoRow(
              Icons.warning_amber_rounded,
              'الحساسية',
              m.allergies.join(' · '),
              iconBg: AppColors.error50,
              iconColor: AppColors.error600,
            ),
          // ج. الأمراض المزمنة
          if (m.chronic.isNotEmpty)
            _infoRow(
              Icons.monitor_heart_outlined,
              'الأمراض المزمنة',
              m.chronic.join(' · '),
            ),
          // د. الأدوية الحالية: سطر لكل دواء
          if (m.medications.isNotEmpty)
            _infoRow(
              Icons.medication_outlined,
              'الأدوية الحالية',
              '',
              valueWidget: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final med in m.medications)
                    Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text: med.name,
                            style: const TextStyle(
                              fontWeight: FontWeight.w600,
                              color: AppColors.neutralDarkActive,
                            ),
                          ),
                          TextSpan(
                            text: ' · ${med.dose}',
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.neutralDark,
                            ),
                          ),
                        ],
                      ),
                      style: const TextStyle(fontSize: 14, height: 1.5),
                    ),
                ],
              ),
            ),
          // هـ. جهة اتصال للطوارئ (آخر صف، إن وُجدت)
          if (m.emergencyName.isNotEmpty || m.emergencyPhone.isNotEmpty)
            _infoRow(
              Icons.person_outline_rounded,
              'جهة اتصال للطوارئ · ${m.emergencyName}',
              m.emergencyPhone,
              last: true,
              ltr: true,
            ),
        ]),
      ],
    );
  }

  // ───────────────────────── الشريط السفلي ─────────────────────────
  Widget _reportButton(BuildContext context, ProviderAppointment a) {
    return AppButton(
      text: 'عرض تقرير الزيارة',
      onPressed: () =>
          Navigator.pushNamed(context, 'ProviderReportView', arguments: a.id),
    );
  }

  Widget _statusLine(String text) {
    return Text(
      text,
      textAlign: TextAlign.center,
      style: const TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w600,
        color: AppColors.infoDark,
      ),
    );
  }

  /// صندوق البلاغ: سبب المريض + زر الدعم
  Widget _disputeBox(BuildContext context, ProviderAppointment a) {
    final reason = a.disputeReason?.trim() ?? '';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.error50,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'بلاغ من المريض · قيد مراجعة فريق الدعم',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.bold,
              color: AppColors.error800,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            reason.isEmpty ? 'أبلغ المريض أن الزيارة لم تتم.' : reason,
            style: const TextStyle(
              fontSize: 13,
              height: 1.6,
              color: AppColors.neutralDarkActive,
            ),
          ),
          const SizedBox(height: 8),
          AppButton(
            height: 44,
            fontSize: 13,
            text: 'تواصل مع الدعم',
            backgroundColor: AppColors.white,
            foregroundColor: AppColors.primary800,
            borderColor: AppColors.primary200,
            onPressed: () => Navigator.pushNamed(context, 'ProviderHelp'),
          ),
        ],
      ),
    );
  }

  Widget? _bottomBar(BuildContext context, ProviderAppointment a) {
    Widget? child;

    switch (a.status) {
      case ProviderApptStatus.pending:
        child = _PendingActions(appointment: a);
        break;
      case ProviderApptStatus.expired:
        child = _statusLine('انتهت مهلة هذا الطلب');
        break;
      case ProviderApptStatus.confirmed:
        // زر الإنهاء يتفعّل بعد انتهاء الموعد، والإلغاء متاح قبل بدايته فقط
        child = Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _FinishVisitButton(appointment: a),
            const SizedBox(height: 8),
            _ProviderCancelAction(appointment: a),
          ],
        );
        break;
      case ProviderApptStatus.awaitingPatientConfirmation:
        child = Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _statusLine('بانتظار تأكيد المريض'),
            const SizedBox(height: 8),
            _reportButton(context, a),
          ],
        );
        break;
      case ProviderApptStatus.completed:
        child = _reportButton(context, a);
        break;
      case ProviderApptStatus.disputed:
        child = Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _reportButton(context, a),
            const SizedBox(height: 8),
            _disputeBox(context, a),
          ],
        );
        break;
      default:
        child = null;
    }

    if (child == null) return null;
    return Padding(padding: const EdgeInsets.all(16), child: child);
  }

  // ───────────────────────── البناء ─────────────────────────
  @override
  Widget build(BuildContext context) {
    final id = ModalRoute.of(context)!.settings.arguments as String;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: ValueListenableBuilder<List<ProviderAppointment>>(
        valueListenable: ProviderAppointmentRepository.appointments,
        builder: (context, _, _) {
          final a = ProviderAppointmentRepository.byId(id);

          if (a == null) {
            return const Scaffold(
              backgroundColor: AppColors.background,
              body: Center(child: Text('الموعد غير موجود')),
            );
          }

          // الرقم يظهر في كل الحالات التي تُقرأ فيها بيانات المريض
          final showPhone = a.phone.isNotEmpty;

          return Scaffold(
            backgroundColor: AppColors.background,
            body: SafeArea(
              child: Column(
                children: [
                  _header(context),
                  Expanded(
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                      children: [
                        _patientCard(a),
                        if (showPhone) ...[
                          const SizedBox(height: 16),
                          _card([
                            _infoRow(
                              Icons.phone_outlined,
                              'للتواصل مع المريض',
                              a.phone,
                              last: true,
                              ltr: true,
                            ),
                          ]),
                        ],
                        const SizedBox(height: 24),
                        _title('معلومات الزيارة'),
                        _visitInfo(a),
                        // السجل يظهر فقط إذا قُرئت بيانات المريض
                        if (a.medical != null) ...[
                          const SizedBox(height: 24),
                          _medicalRecord(a.medical!),
                        ],
                      ],
                    ),
                  ),
                  if (_bottomBar(context, a) != null) _bottomBar(context, a)!,
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

// ───────────────────────── قبول / رفض ─────────────────────────
/// زرّا الطلب المعلّق، ويتعطّلان أثناء التنفيذ لمنع الضغط المزدوج
class _PendingActions extends StatefulWidget {
  final ProviderAppointment appointment;

  const _PendingActions({required this.appointment});

  @override
  State<_PendingActions> createState() => _PendingActionsState();
}

class _PendingActionsState extends State<_PendingActions> {
  bool _busy = false;

  // بعد النجاح قد تتغيّر الحالة فيختفي هذا الزر قبل ظهور الرسالة،
  // لذلك الرسائل والرجوع عبر Navigator الشاشة (يبقى موجودًا)
  /// رسالة الخطأ بعد القبول/الرفض، وترجع true عند النجاح
  Future<bool> _handleResult(
    NavigatorState nav,
    ProviderActionResult result,
  ) async {
    final error = ProviderAppointmentRepository.errorMessage(result);
    if (error == null) return true;
    if (!nav.mounted) return false;
    await showProviderDialog(
      nav.context,
      title: error.$1,
      message: error.$2,
      confirmText: 'حسناً',
    );
    return false;
  }

  Future<void> _accept() async {
    if (_busy) return;
    final nav = Navigator.of(context);
    setState(() => _busy = true);
    final result = await ProviderAppointmentRepository.accept(
      widget.appointment.id,
    );
    if (mounted) setState(() => _busy = false);
    if (!await _handleResult(nav, result) || !nav.mounted) return;
    await showProviderDialog(
      nav.context,
      title: 'تم قبول الطلب',
      message: 'سيظهر الموعد ضمن المواعيد القادمة.',
      confirmText: 'حسناً',
    );
  }

  Future<void> _decline() async {
    if (_busy) return;
    final nav = Navigator.of(context);
    final reason = await showProviderDeclineSheet(context);
    if (reason == null || !mounted) return;
    setState(() => _busy = true);
    final result = await ProviderAppointmentRepository.decline(
      widget.appointment.id,
      reason,
    );
    if (mounted) setState(() => _busy = false);
    if (!await _handleResult(nav, result) || !nav.mounted) return;
    nav.pop();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      ignoring: _busy,
      child: Opacity(
        opacity: _busy ? 0.5 : 1,
        child: Row(
          children: [
            Expanded(
              child: AppButton(text: 'قبول', onPressed: _accept),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: AppButton(
                text: 'رفض',
                backgroundColor: AppColors.white,
                foregroundColor: AppColors.neutralDarkActive,
                borderColor: AppColors.border,
                onPressed: _decline,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ───────────────────────── زر إنهاء الزيارة ─────────────────────────
/// معطّل حتى ينتهي وقت الموعد، ويتحدّث وحده كل دقيقة
class _FinishVisitButton extends StatefulWidget {
  final ProviderAppointment appointment;

  const _FinishVisitButton({required this.appointment});

  @override
  State<_FinishVisitButton> createState() => _FinishVisitButtonState();
}

class _FinishVisitButtonState extends State<_FinishVisitButton> {
  Timer? _timer;

  bool get _ended => !DateTime.now().isBefore(widget.appointment.endsAt);

  @override
  void initState() {
    super.initState();
    if (!_ended) {
      _timer = Timer.periodic(const Duration(minutes: 1), (_) {
        if (!mounted) return;
        setState(() {});
        if (_ended) _timer?.cancel();
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final a = widget.appointment;
    final ended = _ended;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // IgnorePointer بدل onPressed: null، عشان يضل اللون تركوازي باهت
        IgnorePointer(
          ignoring: !ended,
          child: Opacity(
            opacity: ended ? 1 : 0.5,
            child: AppButton(
              text: 'إنهاء الزيارة وكتابة التقرير',
              onPressed: () => Navigator.pushNamed(
                context,
                'ProviderVisitReport',
                arguments: a.id,
              ),
            ),
          ),
        ),
        if (!ended) ...[
          const SizedBox(height: 8),
          Text(
            'يتفعّل الزر بعد انتهاء الموعد الساعة '
            '${ProviderApptFormat.time(a.endsAt)}',
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 12, color: AppColors.neutralDark),
          ),
        ],
      ],
    );
  }
}

// ───────────────────────── إلغاء الحجز المؤكد ─────────────────────────
/// زر "إلغاء الحجز" قبل بداية الموعد، وبعدها نص توضيحي.
/// يتحدّث وحده كل دقيقة، ويتعطّل أثناء التنفيذ
class _ProviderCancelAction extends StatefulWidget {
  final ProviderAppointment appointment;

  const _ProviderCancelAction({required this.appointment});

  @override
  State<_ProviderCancelAction> createState() => _ProviderCancelActionState();
}

class _ProviderCancelActionState extends State<_ProviderCancelAction> {
  Timer? _timer;
  bool _busy = false;

  bool get _allowed =>
      ProviderAppointmentRepository.canCancel(widget.appointment);

  @override
  void initState() {
    super.initState();
    if (_allowed) {
      _timer = Timer.periodic(const Duration(minutes: 1), (_) {
        if (!mounted) return;
        setState(() {});
        if (!_allowed) _timer?.cancel();
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _cancel() async {
    if (_busy) return;
    // بعد النجاح تتغيّر الحالة فيختفي هذا الزر، لذلك الرسائل عبر Navigator الشاشة
    final nav = Navigator.of(context);

    final reason = await showProviderCancelSheet(context);
    if (reason == null || !nav.mounted) return;

    final confirmed = await showProviderDialog(
      nav.context,
      title: 'تأكيد إلغاء الحجز',
      message: 'سيُلغى الحجز ويصل السبب إلى المريض.',
      confirmText: 'نعم، إلغاء الحجز',
      cancelText: 'إلغاء',
      danger: true,
    );
    if (confirmed != true || !mounted) return;

    setState(() => _busy = true);
    final result = await ProviderAppointmentRepository.cancelByProvider(
      widget.appointment.id,
      reason,
    );
    if (mounted) setState(() => _busy = false);
    if (!nav.mounted) return;

    final error = ProviderAppointmentRepository.errorMessage(result);
    await showProviderDialog(
      nav.context,
      title: error?.$1 ?? 'تم إلغاء الحجز',
      message: error?.$2 ?? 'نُقل الحجز إلى قائمة الملغاة.',
      confirmText: 'حسناً',
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!_allowed) {
      return const Text(
        'بعد بدء الموعد لا يمكن إلغاؤه من التطبيق.',
        textAlign: TextAlign.center,
        style: TextStyle(fontSize: 12, color: AppColors.neutralDark),
      );
    }
    return IgnorePointer(
      ignoring: _busy,
      child: Opacity(
        opacity: _busy ? 0.5 : 1,
        child: AppButton(
          text: _busy ? 'جارٍ الإلغاء...' : 'إلغاء الحجز',
          backgroundColor: AppColors.white,
          foregroundColor: AppColors.error700,
          borderColor: AppColors.error100,
          onPressed: _cancel,
        ),
      ),
    );
  }
}

/// خيار سبب (دائرة اختيار + نص)، مشترك بين نافذتي الرفض والإلغاء
Widget _reasonOption({
  required String label,
  required bool selected,
  required VoidCallback onTap,
}) {
  final color = selected ? AppColors.primary600 : AppColors.border;

  return GestureDetector(
    behavior: HitTestBehavior.opaque,
    onTap: onTap,
    child: Container(
      height: 48,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color: selected ? AppColors.primary50 : AppColors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color),
      ),
      child: Row(
        children: [
          Container(
            width: 20,
            height: 20,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: color, width: 2),
            ),
            child: selected
                ? Container(
                    width: 10,
                    height: 10,
                    decoration: const BoxDecoration(
                      color: AppColors.primary600,
                      shape: BoxShape.circle,
                    ),
                  )
                : null,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppColors.neutralDarkActive,
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

/// حقل نص بإطار النوافذ
InputDecoration _sheetInputDecoration(String hint) {
  OutlineInputBorder border(Color c) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(16),
    borderSide: BorderSide(color: c),
  );
  return InputDecoration(
    hintText: hint,
    hintStyle: const TextStyle(fontSize: 13, color: AppColors.neutralDark),
    filled: true,
    fillColor: AppColors.white,
    border: border(AppColors.border),
    enabledBorder: border(AppColors.border),
    focusedBorder: border(AppColors.primary600),
  );
}

// ───────────────────────── نافذة سبب الإلغاء ─────────────────────────
/// السبب إلزامي، و"سبب آخر" يحتاج نصًا (حتى 100 حرف)
class _CancelSheet extends StatefulWidget {
  const _CancelSheet();

  @override
  State<_CancelSheet> createState() => _CancelSheetState();
}

class _CancelSheetState extends State<_CancelSheet> {
  static const List<String> _reasons = [
    'طارئ',
    'ظرف صحي',
    'ظرف في الطريق',
    'سبب آخر',
  ];
  static const int _maxLength = 100;

  final _otherCtrl = TextEditingController();
  int? _selected;

  @override
  void dispose() {
    _otherCtrl.dispose();
    super.dispose();
  }

  bool get _isOther => _selected == _reasons.length - 1;

  /// الخيار المختار، أو النص المكتوب لـ"سبب آخر" (فارغ = غير صالح)
  String get _result {
    if (_selected == null) return '';
    return _isOther ? _otherCtrl.text.trim() : _reasons[_selected!];
  }

  @override
  Widget build(BuildContext context) {
    final inset = MediaQuery.viewInsetsOf(context).bottom;
    final valid = _result.isNotEmpty;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Padding(
        padding: EdgeInsets.fromLTRB(16, 32, 16, 16 + inset),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'سبب إلغاء الحجز',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: AppColors.neutralDarkActive,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'يُرجى اختيار السبب، وسيصل إلى المريض مع إشعار الإلغاء.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13,
                  height: 1.6,
                  color: AppColors.neutralDark,
                ),
              ),
              const SizedBox(height: 16),
              for (var i = 0; i < _reasons.length; i++) ...[
                _reasonOption(
                  label: _reasons[i],
                  selected: _selected == i,
                  onTap: () => setState(() => _selected = i),
                ),
                const SizedBox(height: 8),
              ],
              if (_isOther) ...[
                TextField(
                  controller: _otherCtrl,
                  maxLines: 2,
                  maxLength: _maxLength,
                  onChanged: (_) => setState(() {}),
                  style: const TextStyle(
                    fontSize: 13,
                    color: AppColors.neutralDarkActive,
                  ),
                  decoration: _sheetInputDecoration('يُرجى كتابة السبب'),
                ),
                const SizedBox(height: 8),
              ],
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: AppButton(
                      text: 'متابعة',
                      backgroundColor: AppColors.error700,
                      onPressed: valid
                          ? () => Navigator.pop(context, _result)
                          : null,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: AppButton(
                      text: 'إلغاء',
                      backgroundColor: AppColors.white,
                      foregroundColor: AppColors.neutralDarkActive,
                      borderColor: AppColors.border,
                      onPressed: () => Navigator.pop(context),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// تفتح نافذة سبب الإلغاء وتعيد السبب (أو null عند التراجع)
Future<String?> showProviderCancelSheet(BuildContext context) {
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
    ),
    builder: (_) => const _CancelSheet(),
  );
}

// ───────────────────────── نافذة سبب الرفض ─────────────────────────
class _DeclineSheet extends StatefulWidget {
  const _DeclineSheet();

  @override
  State<_DeclineSheet> createState() => _DeclineSheetState();
}

class _DeclineSheetState extends State<_DeclineSheet> {
  static const List<String> _reasons = [
    'لدي موعد آخر في هذا الوقت',
    'الموقع بعيد عن منطقة عملي',
    'الخدمة خارج تخصصي',
    'سبب آخر',
  ];

  final _otherCtrl = TextEditingController();
  int? _selected;

  @override
  void dispose() {
    _otherCtrl.dispose();
    super.dispose();
  }

  bool get _isOther => _selected == _reasons.length - 1;

  String get _result {
    if (_isOther && _otherCtrl.text.trim().isNotEmpty) {
      return _otherCtrl.text.trim();
    }
    return _reasons[_selected!];
  }

  Widget _option(int i) => _reasonOption(
    label: _reasons[i],
    selected: _selected == i,
    onTap: () => setState(() => _selected = i),
  );

  @override
  Widget build(BuildContext context) {
    final inset = MediaQuery.viewInsetsOf(context).bottom;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Padding(
        padding: EdgeInsets.fromLTRB(16, 32, 16, 16 + inset),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'سبب رفض الطلب',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: AppColors.neutralDarkActive,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'اختر السبب وسيصل إلى المريض مع إشعار الرفض.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13,
                  height: 1.6,
                  color: AppColors.neutralDark,
                ),
              ),
              const SizedBox(height: 16),
              for (var i = 0; i < _reasons.length; i++) ...[
                _option(i),
                const SizedBox(height: 8),
              ],
              if (_isOther) ...[
                TextField(
                  controller: _otherCtrl,
                  maxLines: 2,
                  style: const TextStyle(
                    fontSize: 13,
                    color: AppColors.neutralDarkActive,
                  ),
                  decoration: InputDecoration(
                    hintText: 'اكتب السبب (اختياري)',
                    hintStyle: const TextStyle(
                      fontSize: 13,
                      color: AppColors.neutralDark,
                    ),
                    filled: true,
                    fillColor: AppColors.white,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: const BorderSide(color: AppColors.border),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: const BorderSide(color: AppColors.border),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: const BorderSide(color: AppColors.primary600),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
              ],
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: AppButton(
                      text: 'رفض الطلب',
                      backgroundColor: AppColors.error700,
                      onPressed: _selected == null
                          ? null
                          : () => Navigator.pop(context, _result),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: AppButton(
                      text: 'إلغاء',
                      backgroundColor: AppColors.white,
                      foregroundColor: AppColors.neutralDarkActive,
                      borderColor: AppColors.border,
                      onPressed: () => Navigator.pop(context),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// تفتح نافذة سبب الرفض وتعيد السبب (أو null عند الإلغاء)
Future<String?> showProviderDeclineSheet(BuildContext context) {
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
    ),
    builder: (_) => const _DeclineSheet(),
  );
}
