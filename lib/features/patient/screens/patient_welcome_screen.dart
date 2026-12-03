// lib/features/patient/screens/patient_welcome_screen.dart
// شاشة أول دخول للمريض: الاسم (إلزامي) والعنوان (اختياري الآن)
import 'package:flutter/material.dart';
import 'package:my_first_app/core/theme/app_colors.dart';
import 'package:my_first_app/features/patient/services/patient_repository.dart';
import 'package:my_first_app/features/patient/widgets/app_button.dart';
import 'package:my_first_app/features/provider/widgets/provider_dialog.dart';

class PatientWelcomeScreen extends StatefulWidget {
  const PatientWelcomeScreen({super.key});

  @override
  State<PatientWelcomeScreen> createState() => _PatientWelcomeScreenState();
}

class _PatientWelcomeScreenState extends State<PatientWelcomeScreen> {
  static const Color _border = AppColors.border;
  static const TextStyle _inputStyle = TextStyle(
    fontSize: 13,
    color: AppColors.neutralDarkActive,
  );

  final TextEditingController _nameCtrl = TextEditingController();
  String? _nameError;
  bool _saving = false;

  bool get _nameValid => _nameCtrl.text.trim().length >= 2;

  @override
  void dispose() {
    _nameCtrl.dispose();
    super.dispose();
  }

  Future<void> _continue() async {
    if (_saving) return;
    if (!_nameValid) {
      setState(() => _nameError = 'اكتب اسمك (حرفان على الأقل)');
      return;
    }
    FocusScope.of(context).unfocus();

    setState(() => _saving = true);
    final p = PatientRepository.current.value;
    try {
      // نرسل بقية الحقول كما هي حتى لا تُمسح
      await PatientRepository.updateInfo(
        name: _nameCtrl.text.trim(),
        email: p.email,
        gender: p.gender,
        birthDate: p.birthDate,
      );
    } catch (_) {
      if (!mounted) return;
      setState(() => _saving = false);
      await showProviderDialog(
        context,
        title: 'تعذّر الحفظ',
        message: 'تأكد من اتصالك بالإنترنت ثم حاول مرة أخرى.',
        confirmText: 'حسنًا',
      );
      return;
    }
    if (!mounted) return;
    Navigator.pushNamedAndRemoveUntil(context, 'Home', (r) => false);
  }

  // ───────────────────────── عناصر الشكل ─────────────────────────
  OutlineInputBorder _outline(Color color) => OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: color),
      );

  InputDecoration _decoration({String? hint, String? error}) => InputDecoration(
        hintText: hint,
        hintStyle: const TextStyle(fontSize: 13, color: AppColors.neutralDark),
        errorText: error,
        filled: true,
        fillColor: AppColors.white,
        isDense: true,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        enabledBorder: _outline(_border),
        focusedBorder: _outline(AppColors.primary500),
        errorBorder: _outline(AppColors.error700),
        focusedErrorBorder: _outline(AppColors.error700),
        errorStyle: const TextStyle(fontSize: 11, color: AppColors.error700),
      );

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

  Widget _header() {
    return Column(
      children: [
        Container(
          width: 96,
          height: 96,
          decoration: const BoxDecoration(
            color: AppColors.primary50,
            shape: BoxShape.circle,
          ),
          child: const Icon(
            Icons.person_outline_rounded,
            size: 48,
            color: AppColors.primary600,
          ),
        ),
        const SizedBox(height: 16),
        const Text(
          'أهلًا بك في شفاء',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.bold,
            color: AppColors.primary800,
          ),
        ),
        const SizedBox(height: 8),
        const Text(
          'عرّفنا بنفسك لنجهّز لك تجربة أنسب.',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 13, color: AppColors.neutralDark),
        ),
      ],
    );
  }

  /// بطاقة العنوان: "أضف عنوانك" أو العنوان الحالي مع "تغيير"
  Widget _addressCard() {
    return ValueListenableBuilder<Patient>(
      valueListenable: PatientRepository.current,
      builder: (context, patient, _) {
        final has = patient.hasAddress;
        return Material(
          color: AppColors.white,
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: const BorderSide(color: _border),
          ),
          child: InkWell(
            // عند وجود عنوان نعدّله بدل إضافة جديد
            onTap: () => Navigator.pushNamed(
              context,
              'AddAddress',
              arguments: has ? patient.defaultAddressIndex : null,
            ),
            child: Padding(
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
                    child: const Icon(
                      Icons.location_on_outlined,
                      size: 20,
                      color: AppColors.primary600,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          has ? patient.address.title : 'أضف عنوانك',
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: AppColors.neutralDarkActive,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          has
                              ? patient.address.details
                              : 'لنعرف أين تصلك الزيارة',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.neutralDark,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  if (has)
                    const Text(
                      'تغيير',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AppColors.primary500,
                      ),
                    )
                  else
                    const Icon(
                      Icons.chevron_right_rounded,
                      size: 20,
                      color: AppColors.primary600,
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final enabled = _nameValid && !_saving;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: AppColors.background,
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 32, 16, 16),
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            children: [
              _header(),
              const SizedBox(height: 32),
              _label('الاسم الكامل'),
              TextField(
                controller: _nameCtrl,
                textInputAction: TextInputAction.done,
                style: _inputStyle,
                decoration: _decoration(
                  hint: 'اكتب اسمك الكامل',
                  error: _nameError,
                ),
                onChanged: (_) => setState(() => _nameError = null),
                onSubmitted: (_) => _continue(),
              ),
              const SizedBox(height: 16),
              _label('العنوان', hint: '(اختياري الآن)'),
              _addressCard(),
              const SizedBox(height: 8),
              const Text(
                'يمكنك إضافة العنوان لاحقًا عند حجز أول خدمة.',
                style: TextStyle(fontSize: 12, color: AppColors.neutralDark),
              ),
            ],
          ),
        ),
        bottomNavigationBar: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.all(16),
            // معطّل لحد ما يكون الاسم حرفين أو أكثر، وأثناء الحفظ
            child: IgnorePointer(
              ignoring: !enabled,
              child: Opacity(
                opacity: _nameValid ? 1 : 0.5,
                child: AppButton(
                  fontSize: 15,
                  text: _saving ? 'جارٍ الحفظ...' : 'متابعة',
                  onPressed: _continue,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
