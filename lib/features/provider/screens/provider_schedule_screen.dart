// lib/features/provider/screens/provider_schedule_screen.dart
import 'package:flutter/material.dart';

import 'package:my_first_app/core/constants/gaza_governorates.dart';
import 'package:my_first_app/core/theme/app_colors.dart';
import 'package:my_first_app/features/provider/services/provider_profile_repository.dart';
import 'package:my_first_app/features/provider/widgets/app_button.dart';
import 'package:my_first_app/features/provider/widgets/provider_dialog.dart';
import 'package:my_first_app/features/provider/widgets/provider_sub_scaffold.dart';

class ProviderScheduleScreen extends StatefulWidget {
  const ProviderScheduleScreen({super.key});

  @override
  State<ProviderScheduleScreen> createState() => _ProviderScheduleScreenState();
}

class _ProviderScheduleScreenState extends State<ProviderScheduleScreen> {
  static const int _maxPeriods = 3; // أقصى عدد فترات في اليوم
  static const int _minPeriodMinutes = 60; // أقل مدة للفترة
  static const int _latestEnd = 23 * 60 + 30; // آخر نهاية ممكنة 23:30

  // نسخة عميقة من المحفوظ، نعدّل عليها لحد الحفظ
  late final List<ProviderWorkDay> _days = ProviderProfileRepository.workDays
      .map((d) => d.copy())
      .toList();
  // فاضية إذا المحفوظ مش من المحافظات
  late String? _governorate =
      governorateName(ProviderProfileRepository.governorateId).isEmpty
      ? null
      : ProviderProfileRepository.governorateId;
  bool _saving = false;

  int _minutes(TimeOfDay t) => t.hour * 60 + t.minute;

  TimeOfDay _fromMinutes(int m) => TimeOfDay(hour: m ~/ 60, minute: m % 60);

  /// هل تغيّر يوم أو فترة أو المحافظة عن المحفوظ؟
  bool get _hasChanges {
    // الجدول لم يُحفظ يومًا: الزر مفعّل لتأكيده أول مرة
    if (!ProviderProfileRepository.scheduleSaved) return true;
    final saved = ProviderProfileRepository.workDays;
    for (var i = 0; i < _days.length; i++) {
      final d = _days[i];
      final s = saved[i];
      if (d.enabled != s.enabled || d.periods.length != s.periods.length) {
        return true;
      }
      for (var j = 0; j < d.periods.length; j++) {
        if (d.periods[j].from != s.periods[j].from ||
            d.periods[j].to != s.periods[j].to) {
          return true;
        }
      }
    }
    return (_governorate ?? '') != ProviderProfileRepository.governorateId;
  }

  Future<void> _pickTime(ProviderWorkPeriod p, {required bool isFrom}) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: isFrom ? p.from : p.to,
      initialEntryMode: TimePickerEntryMode.input,
      helpText: isFrom ? 'وقت البداية' : 'وقت النهاية',
      cancelText: 'إلغاء',
      confirmText: 'تأكيد',
      hourLabelText: 'الساعة',
      minuteLabelText: 'الدقيقة',
      builder: (context, child) =>
          Directionality(textDirection: TextDirection.rtl, child: child!),
    );
    if (picked == null || !mounted) return;
    // الدقائق :00 أو :30 فقط، وإلا نبقي القيمة السابقة
    if (picked.minute != 0 && picked.minute != 30) {
      await _warn(
        'وقت غير مناسب',
        'يُرجى اختيار وقت بالساعة أو بنصف الساعة، مثل 9:00 أو 9:30.',
      );
      return;
    }
    setState(() {
      if (isFrom) {
        p.from = picked;
      } else {
        p.to = picked;
      }
    });
  }

  /// فترة جديدة: تبدأ بعد نهاية آخر فترة بساعة، ومدتها ساعة
  Future<void> _addPeriod(ProviderWorkDay d) async {
    final lastEnd = d.periods
        .map((p) => _minutes(p.to))
        .fold<int>(0, (a, b) => a > b ? a : b);
    final start = lastEnd + 60;
    final end = start + _minPeriodMinutes;
    if (end > _latestEnd) {
      await _warn('إضافة فترة', 'لا يتسع اليوم لفترة إضافية.');
      return;
    }
    setState(() {
      d.periods.add(ProviderWorkPeriod(_fromMinutes(start), _fromMinutes(end)));
    });
  }

  Future<void> _warn(String title, String message) {
    return showProviderDialog(
      context,
      title: title,
      message: message,
      confirmText: 'حسنًا',
    );
  }

  /// يرجع أول خطأ في الجدول (عنوان ورسالة)، أو null إذا كله سليم
  (String, String)? _validate() {
    final active = _days.where((d) => d.enabled).toList();
    if (active.isEmpty) {
      return ('يلزم اختيار يوم واحد', 'يُرجى تفعيل يوم عمل واحد على الأقل.');
    }
    // النهاية بعد البداية
    for (final d in active) {
      for (final p in d.periods) {
        if (_minutes(p.to) <= _minutes(p.from)) {
          return (
            'وقت غير صحيح',
            'في يوم ${d.day} يجب أن يكون وقت النهاية بعد وقت البداية.',
          );
        }
      }
    }
    // كل فترة ساعة على الأقل
    for (final d in active) {
      for (final p in d.periods) {
        if (_minutes(p.to) - _minutes(p.from) < _minPeriodMinutes) {
          return (
            'فترة قصيرة',
            'في يوم ${d.day} يلزم ألا تقل كل فترة عمل عن ساعة.',
          );
        }
      }
    }
    // لا تداخل بين فترات اليوم بعد ترتيبها
    for (final d in active) {
      final sorted = [...d.periods]
        ..sort((a, b) => _minutes(a.from).compareTo(_minutes(b.from)));
      for (var i = 1; i < sorted.length; i++) {
        if (_minutes(sorted[i].from) < _minutes(sorted[i - 1].to)) {
          return (
            'فترات متداخلة',
            'في يوم ${d.day} تتداخل فترات العمل، يُرجى تعديل الأوقات.',
          );
        }
      }
    }
    if (_governorate == null) {
      return ('يلزم اختيار المحافظة', 'يُرجى اختيار محافظة الخدمة قبل الحفظ.');
    }
    return null;
  }

  Future<void> _save() async {
    // ما في شي يتحفظ، أو الحفظ شغّال أصلًا
    if (!_hasChanges || _saving) return;
    final error = _validate();
    if (error != null) {
      await _warn(error.$1, error.$2);
      return;
    }

    setState(() => _saving = true);
    try {
      // نحفظ في Firestore، والمستودع يرتّب الفترات ويحدّث نسخته بعد النجاح
      await ProviderProfileRepository.saveSchedule(
        days: _days,
        governorateId: _governorate!,
      );
    } catch (e) {
      debugPrint('saveSchedule error: $e');
      if (mounted) {
        setState(() => _saving = false);
        await _warn(
          'تعذّر الحفظ',
          'يُرجى التأكد من الاتصال بالإنترنت ثم المحاولة مرة أخرى.',
        );
      }
      return;
    }

    if (!mounted) return;
    setState(() => _saving = false);
    await showProviderDialog(
      context,
      title: 'تم الحفظ',
      message: 'تم تحديث أوقات العمل ومناطق الخدمة.',
      confirmText: 'حسنًا',
    );
    if (mounted) Navigator.pop(context);
  }

  Widget _timeBox(String label, TimeOfDay t, VoidCallback onTap) {
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          decoration: BoxDecoration(
            color: AppColors.background,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.border),
          ),
          child: Row(
            children: [
              Text(
                label,
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.neutralDark,
                ),
              ),
              const Spacer(),
              Text(
                formatProviderTime(t),
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AppColors.neutralDarkActive,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// صف فترة واحدة: من / إلى، وأيقونة حذف إذا في أكثر من فترة
  Widget _periodRow(ProviderWorkDay d, ProviderWorkPeriod p) {
    return Row(
      children: [
        _timeBox('من', p.from, () => _pickTime(p, isFrom: true)),
        const SizedBox(width: 8),
        _timeBox('إلى', p.to, () => _pickTime(p, isFrom: false)),
        if (d.periods.length > 1) ...[
          const SizedBox(width: 4),
          InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () => setState(() => d.periods.remove(p)),
            child: const Padding(
              padding: EdgeInsets.all(4),
              child: Icon(
                Icons.delete_outline,
                size: 20,
                color: AppColors.error600,
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _dayCard(ProviderWorkDay d) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: providerCardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                d.day,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: AppColors.neutralDarkActive,
                ),
              ),
              const Spacer(),
              ProviderSwitch(
                value: d.enabled,
                onChanged: (v) => setState(() => d.enabled = v),
              ),
            ],
          ),
          // اليوم المعطّل تبقى فتراته محفوظة لكن لا تُعرض
          if (d.enabled) ...[
            for (final p in d.periods) ...[
              const SizedBox(height: 8),
              _periodRow(d, p),
            ],
            if (d.periods.length < _maxPeriods)
              TextButton.icon(
                onPressed: () => _addPeriod(d),
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.primary600,
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                ),
                icon: const Icon(Icons.add, size: 18),
                label: const Text(
                  'إضافة فترة',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                ),
              ),
          ],
        ],
      ),
    );
  }

  /// قائمة المحافظات
  Widget _governorateDropdown() {
    return Container(
      height: 48,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: _governorate,
          isExpanded: true,
          borderRadius: BorderRadius.circular(12),
          dropdownColor: AppColors.white,
          hint: const Text(
            'اختيار المحافظة',
            style: TextStyle(fontSize: 13, color: AppColors.neutralNormal),
          ),
          icon: const Icon(
            Icons.keyboard_arrow_down_rounded,
            color: AppColors.primary600,
          ),
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: AppColors.neutralDarkActive,
          ),
          items: [
            for (final g in gazaGovernorates)
              DropdownMenuItem(value: g.id, child: Text(g.name)),
          ],
          onChanged: (v) => setState(() => _governorate = v),
        ),
      ),
    );
  }

  /// صورة ثابتة للخريطة حالياً 🔥 لاحقاً: خريطة حقيقية لموقع العمل
  Widget _mapPreview() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text.rich(
          TextSpan(
            text: 'موقع عملك على الخريطة',
            children: [
              TextSpan(
                text: ' (اختياري)',
                style: TextStyle(
                  fontWeight: FontWeight.normal,
                  color: AppColors.neutralDark,
                ),
              ),
            ],
          ),
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: AppColors.neutralDarkActive,
          ),
        ),
        const SizedBox(height: 8),
        Container(
          height: 176,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.border),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(15),
            child: Image.asset(
              'assets/images/patient/map_preview.png',
              width: double.infinity,
              height: 176,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => Container(color: AppColors.primary50),
            ),
          ),
        ),
        const SizedBox(height: 8),
        const Text(
          'يساعد المرضى على معرفة قربك منهم، ولا يرى المريض موقعك الدقيق.',
          style: TextStyle(fontSize: 12, color: AppColors.neutralDark),
        ),
      ],
    );
  }

  /// ملاحظة زرقاء (نفس صندوق شاشة الخدمات)
  Widget _slotsNote() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.primary50,
        borderRadius: BorderRadius.circular(16),
      ),
      child: const Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.info_outline, size: 20, color: AppColors.primary700),
          SizedBox(width: 8),
          Expanded(
            child: Text(
              'تظهر للمرضى فترات حجز بطول مدة كل خدمة داخل أوقات عملك، مع 15 دقيقة تنقّل بين الزيارات.',
              style: TextStyle(
                fontSize: 13,
                height: 1.5,
                color: AppColors.primary800,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ProviderSubScaffold(
      title: 'أوقات العمل ومناطق الخدمة',
      // معطّل لحد ما يصير تغيير، وما بينضغط أثناء الحفظ
      bottom: IgnorePointer(
        ignoring: !_hasChanges || _saving,
        child: Opacity(
          opacity: _hasChanges ? 1 : 0.5,
          child: AppButton(
            text: _saving ? 'جارٍ الحفظ...' : 'حفظ التغييرات',
            onPressed: _save,
          ),
        ),
      ),
      children: [
        const ProviderSectionHeader(
          'أيام وساعات العمل',
          hint: 'الساعة تتغيّر بالضغط عليها',
        ),
        for (final d in _days) ...[_dayCard(d), const SizedBox(height: 8)],
        _slotsNote(),
        const SizedBox(height: 16),
        const ProviderSectionHeader('منطقة الخدمة', hint: 'قطاع غزة'),
        const Text(
          'المحافظة',
          style: TextStyle(fontSize: 12, color: AppColors.neutralDark),
        ),
        const SizedBox(height: 4),
        _governorateDropdown(),
        const SizedBox(height: 16),
        _mapPreview(),
        const SizedBox(height: 16),
        const Text(
          'تصلك طلبات المرضى في محافظتك فقط.',
          style: TextStyle(
            fontSize: 12,
            height: 1.5,
            color: AppColors.neutralDark,
          ),
        ),
      ],
    );
  }
}
