// lib/features/provider/screens/provider_personal_info_screen.dart
import 'package:flutter/material.dart';

import 'package:image_picker/image_picker.dart';

import 'package:my_first_app/core/theme/app_colors.dart';
import 'package:my_first_app/features/patient/widgets/patient_avatar.dart';
import 'package:my_first_app/features/provider/services/provider_profile_repository.dart';
import 'package:my_first_app/features/provider/widgets/app_button.dart';
import 'package:my_first_app/features/provider/widgets/provider_dialog.dart';
import 'package:my_first_app/features/provider/widgets/provider_sub_scaffold.dart';

class ProviderPersonalInfoScreen extends StatefulWidget {
  const ProviderPersonalInfoScreen({super.key});

  @override
  State<ProviderPersonalInfoScreen> createState() =>
      _ProviderPersonalInfoScreenState();
}

class _ProviderPersonalInfoScreenState
    extends State<ProviderPersonalInfoScreen> {
  bool _editing = false;
  bool _saving = false;
  late final TextEditingController _email = TextEditingController(
    text: ProviderProfileRepository.email,
  );
  late String _gender = ProviderProfileRepository.gender;
  late DateTime _birth = ProviderProfileRepository.birth;
  late String? _photo = ProviderProfileRepository.photo;

  @override
  void initState() {
    super.initState();
    // نعيد البناء مع كل كتابة لتحديث زر الحفظ
    _email.addListener(_onEdit);
  }

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  void _onEdit() => setState(() {});

  /// هل في تغيير حقيقي عن القيم المحفوظة؟
  bool get _hasChanges =>
      _email.text.trim() != ProviderProfileRepository.email.trim() ||
      _gender != ProviderProfileRepository.gender ||
      _birth != ProviderProfileRepository.birth ||
      _photo != ProviderProfileRepository.photo;

  Future<void> _pickPhoto() async {
    final picked = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      maxWidth: 512,
      imageQuality: 80,
    );
    if (picked == null) return; // أغلق المعرض بدون اختيار
    setState(() => _photo = picked.path);
  }

  String _fmtDate(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')} / ${d.month.toString().padLeft(2, '0')} / ${d.year}';

  Future<void> _pickDate() async {
    final now = DateTime.now();
    // آخر تاريخ مسموح: نفس اليوم والشهر قبل 18 سنة بالضبط
    final lastDate = DateTime(now.year - 18, now.month, now.day);
    final picked = await showDatePicker(
      context: context,
      // التاريخ الحالي لازم ما يكون بعد آخر تاريخ مسموح
      initialDate: _birth.isAfter(lastDate) ? lastDate : _birth,
      firstDate: DateTime(1940),
      lastDate: lastDate,
      helpText: 'اختر تاريخ الميلاد',
      builder: (context, child) => Theme(
        data: Theme.of(context).copyWith(
          colorScheme: Theme.of(context).colorScheme.copyWith(
            primary: AppColors.primary600,
            onPrimary: AppColors.white,
            surface: AppColors.white,
            onSurface: AppColors.neutralDarkActive,
          ),
          datePickerTheme: const DatePickerThemeData(
            backgroundColor: AppColors.white,
            surfaceTintColor: Colors.transparent,
          ),
        ),
        child: child!,
      ),
    );
    if (picked != null) setState(() => _birth = picked);
  }

  void _cancel() {
    setState(() {
      _email.text = ProviderProfileRepository.email;
      _gender = ProviderProfileRepository.gender;
      _birth = ProviderProfileRepository.birth;
      _photo = ProviderProfileRepository.photo;
      _editing = false;
    });
  }

  Future<void> _save() async {
    // ما في شي يتحفظ، أو الحفظ شغّال أصلًا
    if (!_hasChanges || _saving) return;

    final email = _email.text.trim();
    // البريد اختياري: نتحقق من صيغته فقط إذا انكتب
    if (email.isNotEmpty &&
        !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) {
      await showProviderDialog(
        context,
        title: 'البريد الإلكتروني غير صحيح',
        message: 'يرجى إدخال بريد إلكتروني صحيح.',
        confirmText: 'حسنًا',
      );
      return;
    }

    setState(() => _saving = true);
    try {
      // نحفظ في Firestore، والمستودع يحدّث نسخته المحلية بعد النجاح
      await ProviderProfileRepository.savePersonal(
        email: email,
        gender: _gender,
        birth: _birth,
      );
    } catch (e) {
      debugPrint('savePersonal error: $e');
      if (mounted) {
        setState(() => _saving = false);
        await showProviderDialog(
          context,
          title: 'تعذّر الحفظ',
          message: 'يُرجى التأكد من الاتصال بالإنترنت ثم المحاولة مرة أخرى.',
          confirmText: 'حسنًا',
        );
      }
      return;
    }

    // الصورة محفوظة مؤقتًا على الجهاز فقط لحد ما نربط Supabase
    ProviderProfileRepository.photo = _photo;

    if (!mounted) return;
    setState(() {
      _saving = false;
      _editing = false;
    });
    await showProviderDialog(
      context,
      title: 'تم الحفظ',
      message: 'تم تحديث معلوماتك الشخصية.',
      confirmText: 'حسنًا',
    );
  }

  // ───────────────────────── وضع العرض ─────────────────────────
  Widget _row({
    required IconData icon,
    required String label,
    String? value,
    bool locked = false,
    bool ltr = false,
  }) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: AppColors.primary50,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, size: 20, color: AppColors.primary600),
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
                const SizedBox(height: 4),
                Text(
                  value ?? '',
                  textDirection: ltr ? TextDirection.ltr : null,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: AppColors.neutralDarkActive,
                  ),
                ),
              ],
            ),
          ),
          // نفس القفل لكل الحقول المرتبطة بالتوثيق
          if (locked)
            const Icon(
              Icons.lock_outline,
              size: 16,
              color: AppColors.neutralNormal,
            ),
        ],
      ),
    );
  }

  static const _divider = Divider(height: 1, color: AppColors.border);

  // بطاقة المعلومات في وضع العرض
  Widget _infoCard() {
    return Container(
      decoration: providerCardDecoration(),
      child: Column(
        children: [
          _row(
            icon: Icons.person_outline,
            label: 'الاسم الكامل',
            value: ProviderProfileRepository.name,
            locked: true,
          ),
          _divider,
          _row(
            icon: Icons.phone_outlined,
            label: 'رقم الهاتف',
            value: ProviderProfileRepository.phoneDisplay,
            ltr: true,
          ),
          _divider,
          // للقراءة فقط في الوضعين، ولا يدخل في الحفظ
          _row(
            icon: Icons.badge_outlined,
            label: 'رقم الهوية',
            value: ProviderProfileRepository.nationalId,
            ltr: true,
            locked: true,
          ),
          _divider,
          _row(
            icon: Icons.mail_outline,
            label: 'البريد الإلكتروني',
            value: ProviderProfileRepository.email.isEmpty
                ? 'غير مضاف'
                : ProviderProfileRepository.email,
            ltr: ProviderProfileRepository.email.isNotEmpty,
          ),
          _divider,
          _row(icon: Icons.wc_outlined, label: 'الجنس', value: _gender),
          _divider,
          _row(
            icon: Icons.cake_outlined,
            label: 'تاريخ الميلاد',
            value: _fmtDate(_birth),
          ),
        ],
      ),
    );
  }

  // ───────────────────────── وضع التعديل (نفس شكل شاشة المريض) ─────────────────────────
  OutlineInputBorder _outline(Color color) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(16),
    borderSide: BorderSide(color: color),
  );

  InputDecoration _decoration({String? hint}) => InputDecoration(
    hintText: hint,
    hintStyle: const TextStyle(fontSize: 13, color: AppColors.neutralDark),
    filled: true,
    fillColor: AppColors.white,
    isDense: true,
    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
    enabledBorder: _outline(AppColors.border),
    focusedBorder: _outline(AppColors.primary500),
    errorBorder: _outline(AppColors.error700),
    focusedErrorBorder: _outline(AppColors.error700),
    errorStyle: const TextStyle(fontSize: 11, color: AppColors.error700),
  );

  // عنوان فوق كل حقل
  Widget _label(String text, {String? hint}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text.rich(
        TextSpan(
          text: text,
          children: [
            if (hint != null)
              TextSpan(
                text: ' $hint',
                style: const TextStyle(
                  fontWeight: FontWeight.normal,
                  color: AppColors.neutralDark,
                ),
              ),
          ],
        ),
        style: const TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: AppColors.neutralDarkActive,
        ),
      ),
    );
  }

  // مربع رمادي للقراءة فقط مع قفل (الاسم والهاتف ورقم الهوية)
  Widget _lockedField(String value, {bool ltr = false}) {
    return Container(
      height: 48,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color: AppColors.neutralLight,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              value,
              textDirection: ltr ? TextDirection.ltr : null,
              textAlign: TextAlign.right,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 13,
                color: AppColors.neutralDarkActive,
              ),
            ),
          ),
          const SizedBox(width: 8),
          const Icon(
            Icons.lock_outline,
            size: 16,
            color: AppColors.neutralNormal,
          ),
        ],
      ),
    );
  }

  // مربع الهاتف الرمادي مع زر «تغيير» (نفس شكل شاشة المريض)
  Widget _phoneField() {
    return Container(
      height: 48,
      padding: const EdgeInsetsDirectional.only(start: 16, end: 4),
      decoration: BoxDecoration(
        color: AppColors.neutralLight,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              ProviderProfileRepository.phoneDisplay,
              textDirection: TextDirection.ltr,
              textAlign: TextAlign.right,
              style: const TextStyle(
                fontSize: 13,
                color: AppColors.neutralDarkActive,
              ),
            ),
          ),
          TextButton(
            onPressed: () async {
              await Navigator.pushNamed(context, 'ProviderChangePhone');
              // بعد الرجوع: نعيد البناء ليظهر الرقم الجديد
              if (mounted) setState(() {});
            },
            child: const Text(
              'تغيير',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppColors.primary500,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _genderOption(String value) {
    final selected = _gender == value;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _gender = value),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          height: 48,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? AppColors.primary50 : AppColors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: selected ? AppColors.primary500 : AppColors.border,
            ),
          ),
          child: Text(
            value,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: selected
                  ? AppColors.primary800
                  : AppColors.neutralDarkActive,
            ),
          ),
        ),
      ),
    );
  }

  Widget _birthDateField() {
    return GestureDetector(
      onTap: _pickDate,
      child: Container(
        height: 48,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        decoration: BoxDecoration(
          color: AppColors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.border),
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                _fmtDate(_birth),
                style: const TextStyle(
                  fontSize: 13,
                  color: AppColors.neutralDarkActive,
                ),
              ),
            ),
            const Icon(
              Icons.calendar_today_outlined,
              size: 18,
              color: AppColors.primary600,
            ),
          ],
        ),
      ),
    );
  }

  // نموذج التعديل: الحقول تحت بعض مع عنوان لكل حقل
  Widget _editForm() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _label('الاسم الكامل'),
        _lockedField(ProviderProfileRepository.name),
        const SizedBox(height: 16),
        _label('رقم الهاتف'),
        _phoneField(),
        const SizedBox(height: 16),
        _label('رقم الهوية'),
        _lockedField(ProviderProfileRepository.nationalId, ltr: true),
        const SizedBox(height: 16),
        _label('البريد الإلكتروني', hint: '(اختياري)'),
        TextField(
          controller: _email,
          keyboardType: TextInputType.emailAddress,
          textDirection: TextDirection.ltr,
          textAlign: TextAlign.right,
          style: const TextStyle(
            fontSize: 13,
            color: AppColors.neutralDarkActive,
          ),
          decoration: _decoration(hint: 'example@email.com'),
        ),
        const SizedBox(height: 16),
        _label('الجنس'),
        Row(
          children: [
            _genderOption('ذكر'),
            const SizedBox(width: 8),
            _genderOption('أنثى'),
          ],
        ),
        const SizedBox(height: 16),
        _label('تاريخ الميلاد'),
        _birthDateField(),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return ProviderSubScaffold(
      title: 'معلوماتي الشخصية',
      bottom: _editing
          ? Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // معطّل لحد ما يصير تغيير، وما بينضغط أثناء الحفظ
                IgnorePointer(
                  ignoring: !_hasChanges || _saving,
                  child: Opacity(
                    opacity: _hasChanges ? 1 : 0.5,
                    child: AppButton(
                      text: _saving ? 'جارٍ الحفظ...' : 'حفظ التعديلات',
                      onPressed: _save,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                // نمنع الإلغاء أثناء الحفظ
                IgnorePointer(
                  ignoring: _saving,
                  child: AppButton(
                    text: 'إلغاء',
                    backgroundColor: AppColors.white,
                    foregroundColor: AppColors.neutralDarkActive,
                    borderColor: AppColors.border,
                    onPressed: _cancel,
                  ),
                ),
              ],
            )
          : AppButton(
              text: 'تعديل المعلومات',
              onPressed: () => setState(() => _editing = true),
            ),
      children: [
        Center(
          // في التعديل فقط: الضغط يغيّر الصورة وتظهر شارة الكاميرا
          child: PatientAvatar(
            name: ProviderProfileRepository.name,
            photo: _editing ? _photo : ProviderProfileRepository.photo,
            size: 96,
            onTap: _editing ? _pickPhoto : null,
          ),
        ),
        if (_editing)
          // في التعديل: زر تغيير الصورة بدل الاسم
          Center(
            child: TextButton(
              onPressed: _pickPhoto,
              style: TextButton.styleFrom(
                foregroundColor: AppColors.primary600,
              ),
              child: const Text(
                'تغيير الصورة',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
              ),
            ),
          )
        else ...[
          // في العرض: اسم مقدّم الرعاية تحت الصورة
          const SizedBox(height: 8),
          Text(
            ProviderProfileRepository.name,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: AppColors.primary800,
            ),
          ),
        ],
        const SizedBox(height: 16),
        _editing ? _editForm() : _infoCard(),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppColors.warningLight,
            borderRadius: BorderRadius.circular(16),
          ),
          child: const Row(
            children: [
              Icon(Icons.info_outline, size: 20, color: AppColors.warningDark),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'الاسم ورقم الهوية مرتبطان بتوثيق حسابك، ولتغييرهما يُرجى التواصل مع الدعم.',
                  style: TextStyle(
                    fontSize: 13,
                    height: 1.5,
                    color: AppColors.warningDark,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
