// lib/features/provider/screens/provider_terms_screen.dart
// الشروط والأحكام لمقدّم الرعاية (نفس تصميم شاشة الشروط المشتركة)
import 'package:flutter/material.dart';

import 'package:my_first_app/core/theme/app_colors.dart';

class _ProviderTermsSection {
  final String title;
  final String? subtitle;
  final bool inlineSubtitle;
  final String? text;
  final List<String> bullets;

  const _ProviderTermsSection({
    required this.title,
    this.subtitle,
    this.inlineSubtitle = false,
    this.text,
    this.bullets = const [],
  });
}

class ProviderTermsScreen extends StatelessWidget {
  const ProviderTermsScreen({super.key});

  static const List<_ProviderTermsSection> _sections = [
    _ProviderTermsSection(
      title: '1. المقدمة ونظرة عامة',
      text: 'يربط شفاء مقدمي الرعاية الصحية المنزلية بالمرضى الذين يحتاجون إلى خدماتهم. ويُعدّ الانضمام إلى المنصة كمقدّم رعاية أو استخدام التطبيق موافقةً على الالتزام بهذه الشروط والأحكام.',
    ),
    _ProviderTermsSection(
      title: '2. التأهيل والترخيص',
      subtitle: 'صحة البيانات والمستندات',
      bullets: [
        'يلزم أن يكون مقدّم الرعاية حاصلًا على ترخيص ساري المفعول لمزاولة مهنته.',
        'تُقدَّم البيانات والمستندات المطلوبة عند الانضمام بدقة وصدق، وتراجعها الإدارة قبل تفعيل الحساب.',
        'يلزم تحديث البيانات والمستندات عند تغيّرها أو انتهاء صلاحيتها.',
        'يحق لشفاء إيقاف الحساب أو إنهاؤه عند ثبوت عدم صحة البيانات أو انتهاء الترخيص.',
      ],
    ),
    _ProviderTermsSection(
      title: '3. صفة مقدّم الرعاية',
      subtitle: 'مقدّم خدمة مستقل',
      bullets: [
        'يعمل مقدّم الرعاية بصفة مستقلة، ولا تنشأ بينه وبين شفاء علاقة عمل أو توظيف.',
        'يتحمل مقدّم الرعاية المسؤولية المهنية عن الخدمات التي يقدّمها وعن قراراته العلاجية.',
        'دور شفاء هو الربط بين مقدّم الرعاية والمريض وتنظيم الحجوزات.',
      ],
    ),
    _ProviderTermsSection(
      title: '4. الحجوزات والمواعيد',
      bullets: [
        'يحدّد مقدّم الرعاية أوقات عمله ومحافظة الخدمة من التطبيق، وتظهر للمرضى فترات الحجز ضمن هذه الأوقات.',
        'يُلتزم بالمواعيد المؤكدة والوصول في الوقت المحدد.',
        'يُرجى الرد على طلبات الحجز بالقبول أو الرفض في أقرب وقت ممكن.',
        'قد يؤدي تكرار الإلغاء أو التأخر إلى إجراءات تصل إلى إيقاف الحساب.',
      ],
    ),
    _ProviderTermsSection(
      title: '5. الأسعار والدفع',
      bullets: [
        'تحدّد المنصة أسعار الخدمات ومددها، وتظهر للمريض كما هي.',
        'يُدفع الأجر نقدًا عند الزيارة، ويُؤكَّد استلامه في تقرير الزيارة.',
        'لا يجوز طلب مبلغ يختلف عن السعر المعلن.',
      ],
    ),
    _ProviderTermsSection(
      title: '6. سرية بيانات المرضى والسلوك المهني',
      bullets: [
        'تُستخدم بيانات المريض (كالاسم والعنوان والسجل الطبي) لغرض الزيارة فقط.',
        'لا يجوز مشاركتها مع أي جهة أو تصويرها أو حفظها خارج التطبيق.',
        'يُلتزم بالسلوك المهني واحترام المرضى وخصوصيتهم.',
        'تُكتب تقارير الزيارة بدقة وأمانة.',
      ],
    ),
    _ProviderTermsSection(
      title: '7. التقييمات والجودة',
      text: 'يظهر للمرضى تقييم مقدّم الرعاية بعد الزيارات، وتُستخدم التقييمات والملاحظات لتحسين جودة الخدمة. وقد تؤدي المخالفات المتكررة إلى إيقاف الحساب.',
    ),
    _ProviderTermsSection(
      title: '8. إخلاء المسؤولية الطبية',
      subtitle: 'الحالات الطارئة',
      inlineSubtitle: true,
      text: 'شفاء مصمَّم للخدمات الصحية المنزلية المجدولة وغير الطارئة، وليس خدمة استجابة للطوارئ. وفي الحالات الطارئة يُرجى التوجّه فورًا إلى أقرب مستشفى أو الاتصال بخدمات الطوارئ.',
    ),
    _ProviderTermsSection(
      title: '9. إيقاف الحساب وحذفه',
      bullets: [
        'يمكن حذف الحساب في أي وقت من «الإعدادات»، وتُحذف بياناته الشخصية.',
        'يبقى ما يلزم من سجلات الزيارات السابقة (كالتاريخ والخدمة والتقرير) لحفظ حقوق المرضى.',
        'يحق لشفاء إيقاف الحساب عند مخالفة هذه الشروط.',
      ],
    ),
    _ProviderTermsSection(
      title: '10. تواصل معنا',
      text: 'أسئلة أو دعم؟ إذا كانت هناك أي استفسارات بخصوص هذه الشروط والأحكام، يُرجى التواصل معنا على:',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final bodyStyle = TextStyle(
      fontSize: 14,
      height: 1.7,
      color: AppColors.neutralDarkActive,
    );
    final boldStyle = bodyStyle.copyWith(fontWeight: FontWeight.w700);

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
                        icon: const Icon(Icons.arrow_back_ios_new, size: 20),
                      ),
                    ),
                    const Text(
                      'الشروط والأحكام',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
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

                      if (s.subtitle != null && !s.inlineSubtitle)
                        Text(s.subtitle!, style: bodyStyle),

                      if (s.text != null)
                        Text.rich(
                          TextSpan(
                            style: bodyStyle,
                            children: [
                              if (s.subtitle != null && s.inlineSubtitle)
                                TextSpan(
                                  text: '${s.subtitle!}: ',
                                  style: boldStyle,
                                ),
                              TextSpan(text: s.text!),
                            ],
                          ),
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
                      if (s.title.startsWith('10.'))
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
