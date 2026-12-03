// lib/features/provider/screens/provider_privacy_screen.dart
// سياسة الخصوصية لمقدّم الرعاية (نفس تصميم شاشة خصوصية المريض)
import 'package:flutter/material.dart';

import 'package:my_first_app/core/theme/app_colors.dart';

class _ProviderPolicySection {
  final String title;
  final String? text;
  final List<String> bullets;

  const _ProviderPolicySection({
    required this.title,
    this.text,
    this.bullets = const [],
  });
}

class ProviderPrivacyScreen extends StatelessWidget {
  const ProviderPrivacyScreen({super.key});

  static const List<_ProviderPolicySection> _sections = [
    _ProviderPolicySection(
      title: '1. مقدمة',
      text: 'نحترم خصوصية مقدمي الرعاية ونلتزم بحماية بياناتهم. توضّح هذه السياسة أي بيانات نجمعها، وكيف نستخدمها ونحميها عند الانضمام إلى شفاء كمقدّم رعاية.',
    ),
    _ProviderPolicySection(
      title: '2. البيانات التي نجمعها',
      bullets: [
        'البيانات الشخصية: الاسم ورقم الهوية ورقم الهاتف والبريد الإلكتروني وتاريخ الميلاد والجنس والعنوان.',
        'البيانات المهنية: التخصص وسنوات الخبرة والنبذة والمهارات والخدمات المقدَّمة.',
        'المستندات: صورة رخصة مزاولة المهنة وصورة الهوية والصورة الشخصية.',
        'أوقات العمل ومحافظة الخدمة.',
        'بيانات الحجوزات والزيارات وتقاريرها.',
      ],
    ),
    _ProviderPolicySection(
      title: '3. كيف نستخدم البيانات',
      bullets: [
        'التحقق من الهوية والترخيص قبل تفعيل الحساب.',
        'إنشاء ملف مقدّم الرعاية وعرضه للمرضى.',
        'تنسيق الحجوزات والتنبيه بها.',
        'تحسين جودة الخدمة وسلامتها.',
      ],
    ),
    _ProviderPolicySection(
      title: '4. ما يراه المرضى وما لا يرونه',
      bullets: [
        'يراه المرضى: الاسم والصورة الشخصية والتخصص وسنوات الخبرة والنبذة والمهارات والخدمات وأوقات العمل والتقييمات.',
        'لا يراه المرضى: رقم الهوية والبريد الإلكتروني وتاريخ الميلاد والعنوان وصور المستندات.',
        'لا يُشارَك من بيانات التواصل إلا ما يلزم لإتمام الزيارة.',
      ],
    ),
    _ProviderPolicySection(
      title: '5. بيانات المرضى',
      text: 'تتاح بيانات المريض الضرورية (كالاسم والعنوان والسجل الطبي) عند وجود حجز مؤكد لغرض تقديم الخدمة فقط، ويلتزم مقدّم الرعاية بسريتها وعدم مشاركتها.',
    ),
    _ProviderPolicySection(
      title: '6. مشاركة البيانات',
      text: 'لا نبيع البيانات ولا نشاركها مع أي جهة إعلانية. وقد تُشارَك مع الجهات المختصة عندما يطلب القانون ذلك.',
    ),
    _ProviderPolicySection(
      title: '7. حماية البيانات',
      text: 'نستخدم إجراءات تقنية وتنظيمية لحماية البيانات من الوصول غير المصرّح به أو الفقدان. ولا توجد وسيلة حماية مطلقة، لذلك يُنصح بالحفاظ على سرية بيانات الحساب.',
    ),
    _ProviderPolicySection(
      title: '8. الحقوق',
      bullets: [
        'يمكن الاطلاع على البيانات وتعديل ما يمكن تعديله (كالبريد والجنس وتاريخ الميلاد ورقم الهاتف بعد التحقق) من «الحساب».',
        'يتطلب تعديل الاسم والتخصص وسنوات الخبرة ورقم الهوية التواصل مع الدعم.',
        'يمكن حذف الحساب والبيانات نهائيًا من «الإعدادات».',
      ],
    ),
    _ProviderPolicySection(
      title: '9. تواصل معنا',
      text: 'إذا كانت هناك أي استفسارات بخصوص سياسة الخصوصية، يُرجى التواصل معنا على:',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final bodyStyle = TextStyle(
      fontSize: 14,
      height: 1.7,
      color: AppColors.neutralDarkActive,
    );

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: AppColors.white,
        body: SafeArea(
          child: Column(
            children: [
              SizedBox(
                height: 56,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: IconButton(
                        onPressed: () => Navigator.pop(context),
                        color: AppColors.neutralDarkActive,
                        icon: const Icon(Icons.arrow_back_ios_new, size: 20),
                      ),
                    ),
                    const Text(
                      'سياسة الخصوصية',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(32, 16, 32, 32),
                  children: [
                    for (final s in _sections) ...[
                      Text(
                        s.title,
                        style: bodyStyle.copyWith(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if (s.text != null)
                        Text(
                          s.text!,
                          style: bodyStyle,
                          textAlign: TextAlign.justify,
                        ),
                      for (final b in s.bullets)
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('•  ', style: bodyStyle),
                              Expanded(
                                child: Text(
                                  b,
                                  style: bodyStyle,
                                  textAlign: TextAlign.justify,
                                ),
                              ),
                            ],
                          ),
                        ),
                      // بيانات التواصل المؤقتة تحت قسم «تواصل معنا»
                      if (s.title.startsWith('9.'))
                        Directionality(
                          textDirection: TextDirection.ltr,
                          child: Align(
                            alignment: Alignment.centerRight,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Email: support@shifaa.com',
                                  style: bodyStyle,
                                ),
                                Text('Phone: +XXX-XXX-XXXX', style: bodyStyle),
                              ],
                            ),
                          ),
                        ),
                      const SizedBox(height: 24),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
