// lib/features/provider/services/provider_profile_repository.dart
import 'package:flutter/material.dart';

import 'package:cloud_firestore/cloud_firestore.dart' show FirebaseFirestore;
import 'package:firebase_auth/firebase_auth.dart' show FirebaseAuth;

class ProviderServiceItem {
  final String name;
  final String duration;
  final int price;
  final IconData icon;
  bool enabled;

  ProviderServiceItem(
    this.name,
    this.duration,
    this.price,
    this.icon, {
    this.enabled = true,
  });
}

/// فترة عمل واحدة داخل اليوم (من / إلى)
class ProviderWorkPeriod {
  TimeOfDay from;
  TimeOfDay to;

  ProviderWorkPeriod(this.from, this.to);

  ProviderWorkPeriod copy() => ProviderWorkPeriod(from, to);
}

/// يوم عمل: رقمه بنفس ترقيم DateTime.weekday (الاثنين 1 … الأحد 7)
/// وفيه فترة أو أكثر (حتى 3)
class ProviderWorkDay {
  final int weekday;
  final String day;
  bool enabled;
  List<ProviderWorkPeriod> periods;

  ProviderWorkDay(this.weekday, this.day, this.periods, {this.enabled = true});

  // نسخة عميقة: الفترات نفسها تُنسخ كمان
  ProviderWorkDay copy() => ProviderWorkDay(weekday, day, [
    for (final p in periods) p.copy(),
  ], enabled: enabled);
}

/// "09:00" ← TimeOfDay(9, 0) (صيغة 24 ساعة للحفظ)
String providerTimeToHHmm(TimeOfDay t) =>
    '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

/// TimeOfDay(9, 0) ← "09:00"، و null إذا الصيغة غير صالحة
TimeOfDay? providerTimeFromHHmm(Object? v) {
  if (v is! String) return null;
  final parts = v.split(':');
  if (parts.length != 2) return null;
  final h = int.tryParse(parts[0]);
  final m = int.tryParse(parts[1]);
  if (h == null || m == null || h < 0 || h > 23 || m < 0 || m > 59) {
    return null;
  }
  return TimeOfDay(hour: h, minute: m);
}

/// مثال: TimeOfDay(hour: 9, minute: 0) ← "9:00 ص"
String formatProviderTime(TimeOfDay t) {
  final h = t.hourOfPeriod == 0 ? 12 : t.hourOfPeriod;
  final m = t.minute.toString().padLeft(2, '0');
  return '$h:$m ${t.period == DayPeriod.am ? 'ص' : 'م'}';
}

/// تقييم مريض بعد زيارة مكتملة
class ProviderReview {
  final String name; // مختصر لحماية الخصوصية، مثل "سارة م."
  final String when;
  final String service;
  final int rating;
  final String comment;

  const ProviderReview({
    required this.name,
    required this.when,
    required this.service,
    required this.rating,
    required this.comment,
  });

  String get initial => name.trim().isEmpty ? '?' : name.trim()[0];
}

/// بيانات مقدّم الرعاية: الشخصية والمؤهلات والخدمات وأوقات العمل من Firestore
/// (load)، والتقييمات وهمية حاليًا 🔥 لاحقاً: من Firebase
class ProviderProfileRepository {
  ProviderProfileRepository._();

  // المعلومات الشخصية: تُحمَّل من Firestore بعد الدخول (load)
  static String name = '';
  static String phone = '';
  static String email = '';
  static String gender = '';
  static DateTime birth = DateTime(2000, 1, 1);
  static String nationalId = '';

  /// الرقم للعرض بنفس تنسيق المريض: "+970591234567" ← "+970 59 123 4567"
  static String get phoneDisplay {
    var d = phone.replaceAll(RegExp(r'\D'), '');
    if (d.startsWith('970') || d.startsWith('972')) d = d.substring(3);
    if (d.startsWith('0')) d = d.substring(1);
    if (d.length != 9) return phone; // صيغة غير متوقعة: نعرضه كما هو
    return '+970 ${d.substring(0, 2)} ${d.substring(2, 5)} ${d.substring(5)}';
  }

  // مسار صورة من الجهاز حاليًا 🔥 لاحقاً: رابط الصورة من Supabase Storage
  static String? photo;

  /// يقرأ بياناتي من providers/{uid} و providers/{uid}/private/info
  static Future<void> load() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    final ref = FirebaseFirestore.instance
        .collection('providers')
        .doc(user.uid);
    final results = await Future.wait([
      ref.get(),
      ref.collection('private').doc('info').get(),
    ]);
    final pub = results[0].data() ?? {};
    final priv = results[1].data() ?? {};

    name = (pub['name'] as String?) ?? '';
    gender = (pub['gender'] as String?) ?? '';
    specialty = (pub['specialty'] as String?) ?? '';
    bio = (pub['bio'] as String?) ?? '';
    // نموذج الانضمام يحفظ السنوات كنص، فنقبل الرقم والنص
    final y = pub['yearsOfExperience'];
    years = y is num ? y.toInt() : int.tryParse('$y') ?? 0;
    final saved = (pub['skills'] as List?)?.whereType<String>().toList() ?? [];
    selectedSkills = saved.toSet();
    allSkills = _mergeSkills(saved);
    // الخدمات المفعّلة بالاسم، وباقي بياناتها (المدة والسعر) ثابتة من المنصة
    final active =
        (pub['services'] as List?)?.whereType<String>().toSet() ?? <String>{};
    for (final s in services) {
      s.enabled = active.contains(s.name);
    }
    // محافظة الخدمة وأيام العمل
    governorateId = (pub['governorate'] as String?) ?? '';
    final rawDays = pub['workDays'];
    scheduleSaved = pub.containsKey('workDays');
    workDays = rawDays is List ? _parseWorkDays(rawDays) : _defaultWorkDays();
    phone = (priv['phone'] as String?) ?? (user.phoneNumber ?? '');
    email = (priv['email'] as String?) ?? '';
    nationalId = (priv['nationalId'] as String?) ?? '';
    final b = priv['birthDate'];
    final parsed = b is String ? DateTime.tryParse(b) : null;
    birth = parsed ?? DateTime(2000, 1, 1);
  }

  /// يحفظ الحقول القابلة للتعديل: الجنس (عام) والبريد وتاريخ الميلاد (خاص)
  /// يرمي الخطأ عند فشل الاتصال أو رفض القواعد
  static Future<void> savePersonal({
    required String email,
    required String gender,
    required DateTime birth,
  }) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) throw StateError('no signed-in user');
    final db = FirebaseFirestore.instance;
    final ref = db.collection('providers').doc(user.uid);

    final batch = db.batch();
    batch.update(ref, {'gender': gender});
    batch.update(ref.collection('private').doc('info'), {
      'email': email,
      'birthDate': birth.toIso8601String(),
    });
    await batch.commit(); // كلها أو لا شيء

    // نحدّث النسخة المحلية بعد نجاح الحفظ فقط
    ProviderProfileRepository.email = email;
    ProviderProfileRepository.gender = gender;
    ProviderProfileRepository.birth = birth;
  }

  /// يحفظ النبذة والمهارات في providers/{uid}
  /// يرمي الخطأ عند فشل الاتصال أو رفض القواعد
  static Future<void> saveQualifications({
    required String bio,
    required Set<String> skills,
  }) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) throw StateError('no signed-in user');
    final list = skills.toList()..sort();
    await FirebaseFirestore.instance
        .collection('providers')
        .doc(user.uid)
        .update({'bio': bio, 'skills': list});

    // نحدّث النسخة المحلية بعد نجاح الحفظ فقط
    ProviderProfileRepository.bio = bio;
    selectedSkills = {...skills};
    allSkills = _mergeSkills(list);
  }

  /// يحفظ أسماء الخدمات المفعّلة في providers/{uid} (الحقل services فقط)
  /// يرمي الخطأ عند فشل الاتصال أو رفض القواعد
  static Future<void> saveServices(Set<String> enabledNames) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) throw StateError('no signed-in user');
    final list = enabledNames.toList()..sort();
    await FirebaseFirestore.instance
        .collection('providers')
        .doc(user.uid)
        .update({'services': list});

    // نحدّث النسخة المحلية بعد نجاح الحفظ فقط
    for (final s in services) {
      s.enabled = enabledNames.contains(s.name);
    }
  }

  // المؤهلات والخبرة: تُحمَّل من providers/{uid} في load()
  static String bio = '';
  static String specialty = '';
  static int years = 0; // من الحقل yearsOfExperience
  static List<String> allSkills = [];
  static Set<String> selectedSkills = {};

  // المهارات الجاهزة لكل تخصص (نفس نصوص التخصص في نموذج الانضمام)
  static const Map<String, List<String>> _presetSkills = {
    'التمريض': [
      'حقن عضلي',
      'تغيير ضمادات',
      'رعاية كبار السن',
      'قياس السكر',
      'قياس الضغط',
    ],
    'العلاج الطبيعي': [
      'علاج آلام الظهر والرقبة',
      'تأهيل ما بعد الكسور',
      'تأهيل ما بعد العمليات',
      'علاج الشلل الدماغي للأطفال',
      'تأهيل السكتة الدماغية',
      'علاج إصابات الملاعب',
      'العلاج الطبيعي لكبار السن',
      'العلاج بالتمارين العلاجية',
    ],
  };

  /// القائمة الجاهزة للتخصص + المهارات التي أضافها المقدّم بنفسه، بدون تكرار
  static List<String> _mergeSkills(List<String> saved) {
    final preset = _presetSkills[specialty] ?? const <String>[];
    return [
      ...preset,
      for (final s in saved)
        if (!preset.contains(s)) s,
    ];
  }

  // الخدمات: الاسم والمدة والسعر ثابتة من المنصة، والتفعيل من Firestore
  static final List<ProviderServiceItem> services = [
    ProviderServiceItem('الحقن', '15-30 د', 25, Icons.vaccines_outlined),
    ProviderServiceItem(
      'العناية بالجروح',
      '30-45 د',
      40,
      Icons.healing_outlined,
    ),
    ProviderServiceItem(
      'رعاية كبار السن',
      '30-45 د',
      40,
      Icons.elderly_outlined,
    ),
  ];

  // أوقات العمل: تُحمَّل من providers/{uid} في load()، وإلا الجدول الافتراضي
  static List<ProviderWorkDay> workDays = _defaultWorkDays();

  // هل حُفظ الجدول في Firestore ولو مرة؟ (false = الجدول الافتراضي)
  static bool scheduleSaved = false;

  // محافظة الخدمة (id من gazaGovernorates)
  static String governorateId = '';

  /// الجدول الافتراضي: نفس الترتيب (السبت أولًا) وفترة واحدة لكل يوم
  static List<ProviderWorkDay> _defaultWorkDays() {
    ProviderWorkDay day(
      int weekday,
      String name,
      int toHour, {
      bool enabled = true,
    }) => ProviderWorkDay(weekday, name, [
      ProviderWorkPeriod(
        const TimeOfDay(hour: 9, minute: 0),
        TimeOfDay(hour: toHour, minute: 0),
      ),
    ], enabled: enabled);
    return [
      day(6, 'السبت', 17),
      day(7, 'الأحد', 17),
      day(1, 'الاثنين', 17),
      day(2, 'الثلاثاء', 17),
      day(3, 'الأربعاء', 15),
      day(4, 'الخميس', 13),
      day(5, 'الجمعة', 17, enabled: false),
    ];
  }

  /// يحوّل workDays المحفوظ إلى أيام، وأي يوم ناقص أو غير صالح يأخذ الافتراضي
  static List<ProviderWorkDay> _parseWorkDays(List raw) {
    final defaults = _defaultWorkDays();
    return [for (final def in defaults) _parseDay(raw, def) ?? def];
  }

  static ProviderWorkDay? _parseDay(List raw, ProviderWorkDay def) {
    // نبحث عن اليوم برقمه
    final item = raw.whereType<Map>().where(
      (m) =>
          m['weekday'] is num && (m['weekday'] as num).toInt() == def.weekday,
    );
    if (item.isEmpty) return null;
    final m = item.first;
    final rawPeriods = m['periods'];
    if (rawPeriods is! List || rawPeriods.isEmpty) return null;
    final periods = <ProviderWorkPeriod>[];
    for (final p in rawPeriods) {
      if (p is! Map) return null;
      final from = providerTimeFromHHmm(p['from']);
      final to = providerTimeFromHHmm(p['to']);
      if (from == null || to == null) return null;
      periods.add(ProviderWorkPeriod(from, to));
    }
    final enabled = m['enabled'];
    return ProviderWorkDay(
      def.weekday,
      def.day,
      periods,
      enabled: enabled is bool ? enabled : def.enabled,
    );
  }

  static int _minutesOf(TimeOfDay t) => t.hour * 60 + t.minute;

  /// يحفظ أيام العمل ومحافظة الخدمة في providers/{uid} (الحقلان فقط)
  /// يرمي الخطأ عند فشل الاتصال أو رفض القواعد
  static Future<void> saveSchedule({
    required List<ProviderWorkDay> days,
    required String governorateId,
  }) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) throw StateError('no signed-in user');

    // نسخة مرتبة: فترات كل يوم من الأبكر
    final sorted = [
      for (final d in days)
        d.copy()
          ..periods.sort(
            (a, b) => _minutesOf(a.from).compareTo(_minutesOf(b.from)),
          ),
    ];

    await FirebaseFirestore.instance
        .collection('providers')
        .doc(user.uid)
        .update({
          'workDays': [
            for (final d in sorted)
              {
                'weekday': d.weekday,
                'day': d.day,
                'enabled': d.enabled,
                'periods': [
                  for (final p in d.periods)
                    {
                      'from': providerTimeToHHmm(p.from),
                      'to': providerTimeToHHmm(p.to),
                    },
                ],
              },
          ],
          'governorate': governorateId,
        });

    // نحدّث النسخة المحلية بعد نجاح الحفظ فقط
    workDays = sorted;
    ProviderProfileRepository.governorateId = governorateId;
    scheduleSaved = true;
  }

  // التقييمات
  // عدد التقييمات لكل نجمة (5 ← 1). 🔥 لاحقاً: مجاميع محسوبة في Firebase
  static const Map<int, int> ratingCounts = {5: 135, 4: 10, 3: 2, 2: 1, 1: 0};

  static int get reviewsCount =>
      ratingCounts.values.fold(0, (sum, c) => sum + c);

  static double get averageRating {
    final total = reviewsCount;
    if (total == 0) return 0;
    final points = ratingCounts.entries.fold<int>(
      0,
      (sum, e) => sum + e.key * e.value,
    );
    return points / total;
  }

  /// آخر التقييمات (الأحدث أولاً)
  static const List<ProviderReview> reviews = [
    ProviderReview(
      name: 'سارة م.',
      when: 'قبل يومين',
      service: 'الحقن',
      rating: 5,
      comment: 'كانت الممرضة لطيفة ومحترفة جدًا مع والدتي بعد العملية. التزمت بالموعد وكانت مطمئنة ودقيقة.',
    ),
    ProviderReview(
      name: 'أحمد ك.',
      when: 'قبل أسبوع',
      service: 'رعاية كبار السن',
      rating: 5,
      comment: 'خدمة ممتازة، شرحت لي كل خطوة وكانت سريعة ومرتبة.',
    ),
    ProviderReview(
      name: 'منى ي.',
      when: 'قبل أسبوعين',
      service: 'العناية بالجروح',
      rating: 5,
      comment: 'تعاملت مع الجرح بعناية كبيرة وأعطتنا تعليمات واضحة للمتابعة.',
    ),
    ProviderReview(
      name: 'خالد ع.',
      when: 'قبل 3 أسابيع',
      service: 'الحقن',
      rating: 4,
      comment: 'التزمت بالموعد والخدمة جيدة، تأخرت قليلًا في الوصول.',
    ),
    ProviderReview(
      name: 'ليلى ح.',
      when: 'قبل شهر',
      service: 'رعاية كبار السن',
      rating: 5,
      comment: 'صبورة جدًا مع جدي وتعاملت معه باحترام. أنصح بها.',
    ),
    ProviderReview(
      name: 'يوسف ن.',
      when: 'قبل شهرين',
      service: 'العناية بالجروح',
      rating: 5,
      comment: 'مهنية وهادئة، وتغيير الضماد كان بدون ألم يذكر.',
    ),
  ];
}
