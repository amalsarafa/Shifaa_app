// lib/features/provider/screens/provider_qualifications_screen.dart
import 'package:flutter/material.dart';

import 'package:my_first_app/core/theme/app_colors.dart';
import 'package:my_first_app/features/provider/services/provider_profile_repository.dart';
import 'package:my_first_app/features/provider/widgets/app_button.dart';
import 'package:my_first_app/features/provider/widgets/provider_dialog.dart';
import 'package:my_first_app/features/provider/widgets/provider_sub_scaffold.dart';

class ProviderQualificationsScreen extends StatefulWidget {
  const ProviderQualificationsScreen({super.key});

  @override
  State<ProviderQualificationsScreen> createState() =>
      _ProviderQualificationsScreenState();
}

class _ProviderQualificationsScreenState
    extends State<ProviderQualificationsScreen> {
  late final TextEditingController _bio = TextEditingController(
    text: ProviderProfileRepository.bio,
  );
  late final List<String> _allSkills = [...ProviderProfileRepository.allSkills];
  late final Set<String> _skills = {
    ...ProviderProfileRepository.selectedSkills,
  };
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    // نعيد البناء مع كل كتابة لتحديث زر الحفظ
    _bio.addListener(_onEdit);
  }

  @override
  void dispose() {
    _bio.dispose();
    super.dispose();
  }

  void _onEdit() => setState(() {});

  static bool _sameList(List<String> a, List<String> b) =>
      a.length == b.length && a.join('\u0001') == b.join('\u0001');

  /// هل في تغيير حقيقي عن القيم المحفوظة؟
  bool get _hasChanges {
    final r = ProviderProfileRepository.selectedSkills;
    final sameSkills = _skills.length == r.length && _skills.containsAll(r);
    return _bio.text.trim() != ProviderProfileRepository.bio.trim() ||
        !sameSkills ||
        !_sameList(_allSkills, ProviderProfileRepository.allSkills);
  }

  String _yearsText(int n) {
    if (n == 1) return 'سنة';
    if (n == 2) return 'سنتان';
    if (n <= 10) return '$n سنوات';
    return '$n سنة';
  }

  Future<void> _addSkill() async {
    final s = await showProviderTextDialog(
      context,
      title: 'إضافة مهارة',
      hint: 'مثال: قسطرة بولية',
    );
    if (s == null) return;
    setState(() {
      if (!_allSkills.contains(s)) _allSkills.add(s);
      _skills.add(s);
    });
  }

  Future<void> _save() async {
    // ما في شي يتحفظ، أو الحفظ شغّال أصلًا
    if (!_hasChanges || _saving) return;
    if (_bio.text.trim().isEmpty) {
      await showProviderDialog(
        context,
        title: 'النبذة فارغة',
        message: 'يرجى كتابة نبذة قصيرة عنك تظهر للمرضى.',
        confirmText: 'حسنًا',
      );
      return;
    }
    if (_skills.isEmpty) {
      await showProviderDialog(
        context,
        title: 'لا توجد مهارات',
        message: 'يرجى اختيار مهارة واحدة على الأقل.',
        confirmText: 'حسنًا',
      );
      return;
    }

    setState(() => _saving = true);
    try {
      // نحفظ في Firestore، والمستودع يحدّث نسخته المحلية بعد النجاح
      await ProviderProfileRepository.saveQualifications(
        bio: _bio.text.trim(),
        skills: _skills,
      );
    } catch (e) {
      debugPrint('saveQualifications error: $e');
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

    if (!mounted) return;
    setState(() => _saving = false);
    await showProviderDialog(
      context,
      title: 'تم الحفظ',
      message: 'تم تحديث مؤهلاتك وخبرتك.',
      confirmText: 'حسنًا',
    );
    if (mounted) Navigator.pop(context);
  }

  Widget _kv(String k, Widget v) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          Text(
            k,
            style: const TextStyle(fontSize: 13, color: AppColors.neutralDark),
          ),
          const Spacer(),
          v,
        ],
      ),
    );
  }

  Widget _docRow({
    required String title,
    required String subtitle,
    required IconData icon,
    Widget? trailing,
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
                  title,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: AppColors.neutralDarkActive,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.neutralDark,
                  ),
                ),
              ],
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    const divider = Divider(height: 1, color: AppColors.border);
    const verified = Icon(
      Icons.verified_outlined,
      size: 20,
      color: AppColors.successNormal,
    );

    return ProviderSubScaffold(
      title: 'المؤهلات والخبرة',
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
        const ProviderSectionHeader('نبذة عني', hint: 'تظهر للمرضى'),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: providerCardDecoration(),
          child: TextField(
            controller: _bio,
            maxLines: 4,
            maxLength: 200,
            style: const TextStyle(
              fontSize: 13,
              height: 1.6,
              color: AppColors.neutralDarkActive,
            ),
            decoration: const InputDecoration(
              border: InputBorder.none,
              isDense: true,
              contentPadding: EdgeInsets.zero,
              hintText: 'نبذة قصيرة عنك',
            ),
          ),
        ),
        const SizedBox(height: 16),
        const ProviderSectionHeader('الخبرة'),
        Container(
          decoration: providerCardDecoration(),
          child: Column(
            children: [
              _kv(
                'التخصص',
                Text(
                  ProviderProfileRepository.specialty,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: AppColors.neutralDarkActive,
                  ),
                ),
              ),
              divider,
              _kv(
                'سنوات الخبرة',
                Text(
                  _yearsText(ProviderProfileRepository.years),
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: AppColors.neutralDarkActive,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        const Text(
          'التخصص وسنوات الخبرة تُراجَع عند الانضمام، ولتغييرها يُرجى التواصل مع الدعم.',
          style: TextStyle(fontSize: 12, color: AppColors.neutralDark),
        ),
        const SizedBox(height: 16),
        const ProviderSectionHeader('المهارات', hint: 'مهاراتك'),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final s in _allSkills)
              ProviderChoiceChip(
                label: s,
                selected: _skills.contains(s),
                onTap: () => setState(() {
                  if (!_skills.remove(s)) _skills.add(s);
                }),
              ),
            ProviderChoiceChip(
              label: '+ إضافة',
              selected: false,
              dashed: true,
              onTap: _addSkill,
            ),
          ],
        ),
        const SizedBox(height: 16),
        const ProviderSectionHeader('المستندات'),
        Container(
          decoration: providerCardDecoration(),
          child: Column(
            children: [
              _docRow(
                title: 'رخصة مزاولة المهنة',
                subtitle: 'معتمدة',
                icon: Icons.badge_outlined,
                trailing: verified,
              ),
              divider,
              _docRow(
                title: 'صورة الهوية',
                subtitle: 'معتمدة',
                icon: Icons.credit_card_outlined,
                trailing: verified,
              ),
            ],
          ),
        ),
      ],
    );
  }
}
