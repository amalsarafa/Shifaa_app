// lib/features/patient/screens/bookings_screen.dart
import 'package:flutter/material.dart';
import 'package:my_first_app/core/constants/list_limits.dart';
import 'package:my_first_app/core/screens/visit_report_view_screen.dart';
import 'package:my_first_app/core/theme/app_colors.dart';
import 'package:my_first_app/core/widgets/success_check.dart';
import 'package:my_first_app/features/patient/screens/provider_profile_screen.dart';
import 'package:my_first_app/features/patient/screens/service_details_screen.dart';
import 'package:my_first_app/features/patient/services/appointment_model.dart';
import 'package:my_first_app/features/patient/services/appointment_repository.dart';
import 'package:my_first_app/features/patient/services/service_models.dart';
import 'package:my_first_app/features/patient/services/services_data.dart';
import 'package:my_first_app/features/patient/widgets/app_button.dart';
import 'package:my_first_app/features/patient/widgets/appointment_card.dart';
import 'package:my_first_app/features/patient/widgets/cancel_booking_dialog.dart';
import 'package:my_first_app/features/patient/widgets/confirm_visit_sheet.dart';

/// نوع نافذة الإشعار بعد الإجراء
enum _DoneKind { success, canceled }

class BookingsScreen extends StatefulWidget {
  final ValueChanged<int>? onGoToTab;

  const BookingsScreen({super.key, this.onGoToTab});

  /// حجز مطلوب فتحه (من الإشعارات): الشاشة تنتقل لتبويبه ثم تصفّره
  static final ValueNotifier<String?> focusBooking = ValueNotifier(null);

  @override
  State<BookingsScreen> createState() => _BookingsScreenState();
}

class _BookingsScreenState extends State<BookingsScreen> {
  static const Color _border = AppColors.border;
  static const Color _star = AppColors.star;

  static const _tabs = <String>['الحالية', 'المكتملة', 'الملغاة'];

  final _searchCtrl = TextEditingController();
  int _tab = 0;

  // الأقسام المفتوحة بالكامل ("عرض الكل")، لكل قسم حالته
  final Set<String> _expanded = {};

  /// الحجز الذي يُلغى الآن (تتعطل أزرار الإلغاء حتى ينتهي)
  String? _busyId;

  @override
  void initState() {
    super.initState();
    // الشاشة تُبنى مع الصدفة (IndexedStack)، فالاستماع جاهز قبل أي طلب
    BookingsScreen.focusBooking.addListener(_onFocus);
  }

  @override
  void dispose() {
    BookingsScreen.focusBooking.removeListener(_onFocus);
    _searchCtrl.dispose();
    super.dispose();
  }

  /// يفتح تبويب الحجز المطلوب (الحالية إذا لم يُعثر عليه)، ويمسح البحث
  void _onFocus() {
    final id = BookingsScreen.focusBooking.value;
    if (id == null) return;
    BookingsScreen.focusBooking.value = null;
    final a = AppointmentRepository.appointments.value
        .where((x) => x.id == id)
        .firstOrNull;
    final tab = switch (a?.status) {
      AppointmentStatus.completed => 1,
      AppointmentStatus.canceled ||
      AppointmentStatus.rejected ||
      AppointmentStatus.notDone ||
      AppointmentStatus.expired ||
      AppointmentStatus.canceledByProvider => 2,
      _ => 0,
    };
    _searchCtrl.clear();
    if (mounted) setState(() => _tab = tab);
  }

  // ── عرض أول 3 فقط (البحث يعرض كل النتائج)
  bool get _searching => _searchCtrl.text.trim().isNotEmpty;

  List<Appointment> _preview(String key, List<Appointment> list) {
    if (_searching || _expanded.contains(key)) return list;
    return list.take(kPreviewCount).toList();
  }

  /// زر "عرض الكل (N)" / "عرض أقل"، ويظهر فقط إذا زاد العدد عن 3
  Widget? _toggle(String key, int total) {
    if (_searching || total <= kPreviewCount) return null;
    final open = _expanded.contains(key);
    return _linkButton(
      label: open ? 'عرض أقل' : 'عرض الكل ($total)',
      onTap: () => setState(() {
        if (open) {
          _expanded.remove(key);
        } else {
          _expanded.add(key);
        }
      }),
    );
  }

  Widget _linkButton({required String label, required VoidCallback onTap}) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Text(
          label,
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: AppColors.primary700,
          ),
        ),
      ),
    );
  }

  // ───────────────────────── مساعدات ─────────────────────────
  List<Appointment> _filtered(List<Appointment> all) {
    final allowed = switch (_tab) {
      0 => const {
        AppointmentStatus.pending,
        AppointmentStatus.confirmed,
        AppointmentStatus.awaitingConfirmation,
      },
      1 => const {AppointmentStatus.completed},
      _ => const {
        AppointmentStatus.canceled,
        AppointmentStatus.rejected,
        AppointmentStatus.notDone,
        AppointmentStatus.expired,
        AppointmentStatus.canceledByProvider,
      },
    };
    final query = _searchCtrl.text.trim();

    final result = all.where((a) {
      if (!allowed.contains(a.status)) return false;
      if (query.isEmpty) return true;
      return a.provider.name.contains(query) ||
          a.service.title.contains(query) ||
          a.categoryTitle.contains(query);
    }).toList();

    // الحالية: الأقرب أولاً. الباقي: الأحدث أولاً.
    result.sort(
      (a, b) => _tab == 0
          ? a.startsAt.compareTo(b.startsAt)
          : b.startsAt.compareTo(a.startsAt),
    );
    return result;
  }

  // ───────────────────────── البحث والتبويبات ─────────────────────────
  Widget _searchField() {
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(16),
      borderSide: const BorderSide(color: _border),
    );

    return TextField(
      controller: _searchCtrl,
      onChanged: (_) => setState(() {}),
      style: const TextStyle(fontSize: 13, color: AppColors.neutralDarkActive),
      decoration: InputDecoration(
        hintText: 'ابحث في حجوزاتك',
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

  Widget _tabsBar() {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _border),
      ),
      child: Row(
        children: List.generate(_tabs.length, (i) {
          final selected = i == _tab;
          return Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => setState(() => _tab = i),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                height: 44,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: selected ? AppColors.primary600 : Colors.transparent,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  _tabs[i],
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: selected
                        ? AppColors.white
                        : AppColors.neutralDarkActive,
                  ),
                ),
              ),
            ),
          );
        }),
      ),
    );
  }

  // ───────────────────────── أزرار البطاقة ─────────────────────────
  Widget _cardButton({
    required String label,
    required VoidCallback onPressed,
    Color background = AppColors.white,
    Color foreground = AppColors.primary800,
    Color? borderColor = AppColors.primary200,
  }) {
    return AppButton(
      height: 44,
      fontSize: 13,
      text: label,
      onPressed: onPressed,
      backgroundColor: background,
      foregroundColor: foreground,
      borderColor: borderColor,
    );
  }

  Widget _rebookButton(Appointment a) {
    return _cardButton(label: 'احجز مرة أخرى', onPressed: () => _rebook(a));
  }

  /// تقييم المريض، والضغط عليه يفتح نافذة التعديل
  /// (إذا حذف المقدم حسابه: عرض فقط، بلا تعديل)
  Widget _ratingBox(Appointment a) {
    final editable = AppointmentRepository.canRate(a);
    return Material(
      color: AppColors.primary50,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: editable ? () => _openRating(a) : null,
        child: SizedBox(
          height: 44,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.star_rounded, size: 16, color: _star),
              const SizedBox(width: 4),
              Text(
                'تقييمك: ${a.rating!.toStringAsFixed(1)}',
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AppColors.primary800,
                ),
              ),
              if (editable) ...[
                const SizedBox(width: 4),
                const Icon(
                  Icons.edit_outlined,
                  size: 16,
                  color: AppColors.primary800,
                  semanticLabel: 'تعديل التقييم',
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  /// سطر "عرض تفاصيل الزيارة" أسفل البطاقة المكتملة
  Widget _detailsLink(Appointment a) {
    return InkWell(
      onTap: () => _openDetails(a),
      borderRadius: BorderRadius.circular(12),
      child: const SizedBox(
        height: 40,
        width: double.infinity,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              'عرض تفاصيل الزيارة',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppColors.primary600,
              ),
            ),
            SizedBox(width: 4),
            // في RTL يُعكس تلقائياً فيظهر ‹ لليسار
            Icon(
              Icons.chevron_right,
              size: 18,
              color: AppColors.primary600,
            ),
          ],
        ),
      ),
    );
  }

  Widget _reasonText(String text) {
    return Text(
      text,
      style: const TextStyle(fontSize: 12, color: AppColors.neutralDark),
    );
  }

  Widget? _actions(Appointment a) {
    switch (a.status) {
      case AppointmentStatus.confirmed:
        // حتى ساعتين قبل الموعد يُلغى من التطبيق، وبعدها عبر الدعم
        if (!AppointmentRepository.canCancel(a)) {
          return _cardButton(
            label: 'للإلغاء تواصل مع الدعم',
            onPressed: () => Navigator.pushNamed(context, 'Help'),
          );
        }
        return _cancelButton(a, 'إلغاء الحجز');
      case AppointmentStatus.pending:
        return _cancelButton(a, 'إلغاء الطلب');
      case AppointmentStatus.awaitingConfirmation:
        return _cardButton(
          label: 'تأكيد الزيارة',
          background: AppColors.primary600,
          foreground: AppColors.white,
          borderColor: null,
          onPressed: () => _openConfirmVisit(a),
        );
      case AppointmentStatus.notDone:
        final reason = a.notDoneReason?.trim() ?? '';
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _reasonText(
              reason.isEmpty
                  ? 'أبلغت أن الزيارة لم تتم · قيد مراجعة فريق الدعم'
                  : 'أبلغت: $reason · قيد مراجعة فريق الدعم',
            ),
            const SizedBox(height: 8),
            _cardButton(
              label: 'تواصل مع الدعم',
              onPressed: () => Navigator.pushNamed(context, 'Help'),
            ),
          ],
        );
      case AppointmentStatus.completed:
        return Column(
          children: [
            Row(
              children: [
                // حذف المقدم حسابه: يبقى التقييم السابق للعرض، ويختفي زر التقييم
                if (a.rating != null || AppointmentRepository.canRate(a)) ...[
                  Expanded(
                    child: a.rating != null
                        ? _ratingBox(a)
                        : _cardButton(
                            label: 'قيّم الزيارة',
                            background: AppColors.primary600,
                            foreground: AppColors.white,
                            borderColor: null,
                            onPressed: () => _openRating(a),
                          ),
                  ),
                  const SizedBox(width: 8),
                ],
                if (AppointmentRepository.providerExists(a.providerId))
                  Expanded(child: _rebookButton(a)),
              ],
            ),
            const SizedBox(height: 16),
            const Divider(height: 1, thickness: 1, color: _border),
            const SizedBox(height: 8),
            _detailsLink(a),
          ],
        );
      case AppointmentStatus.canceled:
        return Row(
          children: [
            Expanded(child: _reasonText('ألغيت هذا الطلب')),
            // حذف المقدم حسابه: لا «احجز مرة أخرى»
            if (AppointmentRepository.providerExists(a.providerId)) ...[
              const SizedBox(width: 8),
              Expanded(child: _rebookButton(a)),
            ],
          ],
        );
      case AppointmentStatus.rejected:
        return _otherProviderRow(
          a,
          _reasonText('لم يتمكن مقدم الرعاية من قبول الطلب'),
        );
      case AppointmentStatus.expired:
        return _otherProviderRow(
          a,
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _reasonText('انتهت مهلة الرد'),
              _reasonText('لم يرد مقدم الرعاية في الوقت المحدد'),
            ],
          ),
        );
      case AppointmentStatus.canceledByProvider:
        final reason = a.cancelReason?.trim() ?? '';
        return _otherProviderRow(
          a,
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _reasonText('ألغاه مقدم الرعاية'),
              if (reason.isNotEmpty) _reasonText('السبب: $reason'),
            ],
          ),
        );
    }
  }

  /// زر الإلغاء الأحمر، ويتعطل أثناء تنفيذ أي إلغاء
  Widget _cancelButton(Appointment a, String label) {
    final busy = _busyId == a.id;
    return AppButton(
      height: 44,
      fontSize: 13,
      text: busy ? 'جارٍ الإلغاء...' : label,
      onPressed: _busyId != null ? null : () => _confirmCancel(a),
      backgroundColor: AppColors.white,
      foregroundColor: AppColors.error700,
      borderColor: AppColors.error100,
    );
  }

  /// الخدمة من الكتالوج بعنوانها (null إن لم تُوجد)
  ServiceItem? _catalogService(String title) {
    for (final s in [
      ...nursingServices,
      ...physioServices,
      ...labServices,
      ...doctorServices,
    ]) {
      if (s.title == title) return s;
    }
    return null;
  }

  /// النص + زر "اختر مقدّمًا آخر" (يختفي الزر إن لم تُوجد الخدمة في الكتالوج)
  Widget _otherProviderRow(Appointment a, Widget reason) {
    final service = _catalogService(a.service.title);
    return Row(
      children: [
        Expanded(child: reason),
        if (service != null) ...[
          const SizedBox(width: 8),
          Expanded(
            child: _cardButton(
              label: 'اختر مقدّمًا آخر',
              onPressed: () => Navigator.pushNamed(
                context,
                'ServiceDetails',
                arguments: ServiceDetailsArgs(
                  service: service,
                  categoryTitle: a.categoryTitle,
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }

  // ───────────────────────── الإجراءات ─────────────────────────
  void _rebook(Appointment a) {
    Navigator.pushNamed(
      context,
      'BookService',
      arguments: ProviderProfileArgs(
        provider: a.provider,
        service: a.service,
        categoryTitle: a.categoryTitle,
      ),
    );
  }

  Future<void> _confirmCancel(Appointment a) async {
    // الحوار والتنفيذ مشتركان مع الرئيسية
    final booking = a.status == AppointmentStatus.confirmed;
    final ok = await cancelBookingWithConfirm(
      context,
      a,
      onBusy: (busy) {
        if (mounted) setState(() => _busyId = busy ? a.id : null);
      },
    );

    if (!ok || !mounted) return;
    _showDone(
      booking ? 'تم إلغاء الحجز' : 'تم إلغاء الطلب',
      booking
          ? 'انتقل حجزك إلى تبويب الملغاة.'
          : 'انتقل طلبك إلى تبويب الملغاة.',
      kind: _DoneKind.canceled,
    );
  }

  /// بعد الحوار ننقل المريض للتبويب اللي انتقلت له البطاقة
  Future<void> _openConfirmVisit(Appointment a) async {
    final status = await ConfirmVisitSheet.show(context, a);
    if (!mounted) return;

    final tab = switch (status) {
      AppointmentStatus.completed => 1,
      AppointmentStatus.notDone => 2,
      _ => null,
    };
    if (tab != null) setState(() => _tab = tab);
  }

  /// صفحة "تفاصيل الزيارة" المشتركة.
  /// نقرأ الحجز من المستودع وقت الضغط، فيظهر أحدث تقييم دائماً.
  void _openDetails(Appointment a) {
    final latest = AppointmentRepository.appointments.value
            .where((x) => x.id == a.id)
            .firstOrNull ??
        a;

    Navigator.pushNamed(
      context,
      'VisitReportView',
      arguments: ReportViewArgs(
        title: 'تفاصيل الزيارة',
        report: latest.report,
        providerName: latest.provider.name,
        providerRole: latest.provider.role,
        providerImage: latest.provider.image,
        service: latest.service.title,
        date: AppointmentFormat.date(latest.date),
        time: AppointmentFormat.time(latest.time),
        address: '${latest.address.title}، ${latest.address.details}',
        rating: latest.rating,
        comment: latest.comment,
      ),
    );
  }

  Future<void> _openRating(Appointment a) async {
    final sent = await showDialog<bool>(
      context: context,
      builder: (_) => _RateVisitSheet(appointment: a),
    );

    if (sent != true || !mounted) return;
    if (a.rating != null) {
      _showDone('تم تحديث تقييمك', 'شكراً لك على مشاركة رأيك.');
    } else {
      _showDone('تم إرسال تقييمك', 'شكراً لك على مشاركة رأيك.');
    }
  }

  void _showDone(
    String title,
    String message, {
    _DoneKind kind = _DoneKind.success,
  }) {
    showDialog<void>(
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
                // الإلغاء لا يستخدم علامة الصح
                if (kind == _DoneKind.success)
                  const SuccessCheck(size: 72)
                else
                  Container(
                    width: 64,
                    height: 64,
                    decoration: const BoxDecoration(
                      color: AppColors.neutralLight,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.event_busy_outlined,
                      size: 32,
                      color: AppColors.neutralDarkActive,
                    ),
                  ),
                const SizedBox(height: 16),
                Text(
                  title,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: AppColors.neutralDarkActive,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  message,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 13,
                    color: AppColors.neutralDark,
                  ),
                ),
                const SizedBox(height: 16),
                AppButton(
                  height: 44,
                  fontSize: 13,
                  text: 'حسناً',
                  onPressed: () => Navigator.pop(dialogContext),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ───────────────────────── القوائم ─────────────────────────
  Widget _sectionTitle(String text, {Widget? trailing}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: AppColors.neutralDarkActive,
              ),
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }

  /// تبويبا المكتملة والملغاة: بلا عنوان، فالزر في سطر أعلى القائمة
  List<Widget> _plainList(String key, List<Appointment> list) {
    final toggle = _toggle(key, list.length);
    return [
      if (toggle != null)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Align(
            alignment: AlignmentDirectional.centerEnd,
            child: toggle,
          ),
        ),
      ..._preview(key, list).map(_card),
    ];
  }

  Widget _card(Appointment a) {
    // البطاقة المكتملة كلها تفتح تفاصيل الزيارة
    final completed = a.status == AppointmentStatus.completed;
    return AppointmentCard(
      appointment: a,
      footer: _actions(a),
      onTap: completed ? () => _openDetails(a) : null,
    );
  }

  List<Widget> _currentSections(List<Appointment> list) {
    final confirmed = list
        .where((a) => a.status == AppointmentStatus.confirmed)
        .toList();
    final pending = list
        .where((a) => a.status == AppointmentStatus.pending)
        .toList();
    final awaiting = list
        .where((a) => a.status == AppointmentStatus.awaitingConfirmation)
        .toList();

    // الحد 3 لكل قسم، وزر "عرض الكل" في عنوان القسم نفسه
    return [
      if (confirmed.isNotEmpty) ...[
        _sectionTitle(
          'الحجوزات المؤكدة',
          trailing: _toggle('confirmed', confirmed.length),
        ),
        ..._preview('confirmed', confirmed).map(_card),
      ],
      if (pending.isNotEmpty) ...[
        _sectionTitle(
          'الحجوزات بانتظار الموافقة',
          trailing: _toggle('pending', pending.length),
        ),
        ..._preview('pending', pending).map(_card),
      ],
      if (awaiting.isNotEmpty) ...[
        _sectionTitle(
          'زيارات بانتظار تأكيدك',
          trailing: _toggle('awaiting', awaiting.length),
        ),
        ..._preview('awaiting', awaiting).map(_card),
      ],
    ];
  }

  Widget _emptyState() {
    final searching = _searchCtrl.text.trim().isNotEmpty;
    final (title, subtitle) = searching
        ? ('لا توجد نتائج', 'جرّب البحث بكلمة أخرى.')
        : switch (_tab) {
            0 => ('لا توجد حجوزات حالية', 'عند طلب خدمة ستظهر هنا.'),
            1 => ('لا توجد حجوزات مكتملة', 'ستظهر زياراتك المكتملة هنا.'),
            _ => (
              'لا توجد حجوزات ملغاة',
              'ستظهر الطلبات الملغاة والمرفوضة هنا.',
            ),
          };

    return Center(
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.event_note_outlined,
              size: 56,
              color: AppColors.primary300,
            ),
            const SizedBox(height: 16),
            Text(
              title,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: AppColors.neutralDarkActive,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              subtitle,
              style: const TextStyle(
                fontSize: 13,
                color: AppColors.neutralDark,
              ),
            ),
            if (!searching && _tab == 0 && widget.onGoToTab != null) ...[
              const SizedBox(height: 16),
              AppButton(
                width: 160,
                height: 44,
                text: 'احجز الآن',
                onPressed: () => widget.onGoToTab!(1),
              ),
            ],
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          toolbarHeight: 90,
          backgroundColor: Colors.transparent,
          elevation: 0,
          scrolledUnderElevation: 0,
          centerTitle: true,
          automaticallyImplyLeading: false,
          title: const Text(
            'حجوزاتي',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: AppColors.neutralDarkActive,
            ),
          ),
        ),
        body: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Column(
            children: [
              _searchField(),
              const SizedBox(height: 16),
              _tabsBar(),
              const SizedBox(height: 16),
              Expanded(
                child: ValueListenableBuilder<List<Appointment>>(
                  valueListenable: AppointmentRepository.appointments,
                  builder: (context, all, _) {
                    final list = _filtered(all);
                    if (list.isEmpty) return _emptyState();
                    return ListView(
                      children: switch (_tab) {
                        0 => _currentSections(list),
                        1 => _plainList('done', list),
                        _ => _plainList('canceled', list),
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ───────────────────────── نافذة التقييم ─────────────────────────
class _RateVisitSheet extends StatefulWidget {
  final Appointment appointment;

  const _RateVisitSheet({required this.appointment});

  @override
  State<_RateVisitSheet> createState() => _RateVisitSheetState();
}

class _RateVisitSheetState extends State<_RateVisitSheet> {
  static const Color _border = AppColors.border;
  static const Color _star = AppColors.star;

  final _commentCtrl = TextEditingController();
  int _rating = 0;

  // أثناء الإرسال (لمنع الضغط المزدوج)
  bool _busy = false;

  /// تعديل تقييم سابق (النافذة تبدأ بالتقييم القديم)
  bool get _editing => widget.appointment.rating != null;

  @override
  void initState() {
    super.initState();
    final a = widget.appointment;
    _rating = a.rating?.round() ?? 0;
    _commentCtrl.text = a.comment ?? '';
  }

  @override
  void dispose() {
    _commentCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_rating == 0 || _busy) return;
    setState(() => _busy = true);
    final result = await AppointmentRepository.rate(
      widget.appointment,
      _rating,
      _commentCtrl.text,
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (result == VisitResult.ok) {
      Navigator.pop(context, true);
      return;
    }
    await showVisitError(
      context,
      result,
      title: rateErrorTitle,
      notAllowed: rateNotAllowedMessage,
    );
    // رفض القواعد: لا فائدة من بقاء النافذة
    if (result == VisitResult.notAllowed && mounted) {
      Navigator.pop(context, false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final a = widget.appointment;
    final inputBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(16),
      borderSide: const BorderSide(color: _border),
    );

    final dialog = Directionality(
      textDirection: TextDirection.rtl,
      child: Dialog(
        backgroundColor: AppColors.white,
        surfaceTintColor: Colors.transparent,
        insetPadding: const EdgeInsets.all(16),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                _editing ? 'تعديل تقييمك' : 'كيف كانت زيارتك؟',
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: AppColors.neutralDarkActive,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '${a.provider.name} · ${a.service.title}',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 13,
                  color: AppColors.neutralDark,
                ),
              ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                textDirection: TextDirection.ltr,
                children: List.generate(5, (i) {
                  final value = i + 1;
                  return IconButton(
                    onPressed: _busy
                        ? null
                        : () => setState(() => _rating = value),
                    tooltip: '$value من 5',
                    icon: Icon(
                      Icons.star_rounded,
                      size: 32,
                      color: value <= _rating ? _star : _border,
                    ),
                  );
                }),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _commentCtrl,
                maxLines: 3,
                maxLength: AppointmentRepository.commentMax,
                enabled: !_busy,
                style: const TextStyle(fontSize: 13),
                decoration: InputDecoration(
                  hintText: 'أضف تعليقاً (اختياري)',
                  hintStyle: const TextStyle(
                    fontSize: 13,
                    color: AppColors.neutralDark,
                  ),
                  contentPadding: const EdgeInsets.all(16),
                  border: inputBorder,
                  enabledBorder: inputBorder,
                  focusedBorder: inputBorder.copyWith(
                    borderSide: const BorderSide(color: AppColors.primary600),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              AppButton(
                height: 44,
                fontSize: 13,
                text: _busy
                    ? 'جارٍ الإرسال...'
                    : (_editing ? 'حفظ التعديل' : 'إرسال التقييم'),
                onPressed: _rating == 0 || _busy ? null : _submit,
              ),
            ],
          ),
        ),
      ),
    );

    // أثناء الإرسال لا تُغلق النافذة (رجوع أو ضغط خارجها)
    return PopScope(canPop: !_busy, child: dialog);
  }
}
