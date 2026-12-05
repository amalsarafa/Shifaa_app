// lib/features/patient/services/providers_repository.dart
// قراءة مقدمي الرعاية الحقيقيين من providers/{uid} وتقييماتهم (قراءة فقط)
import 'package:cloud_firestore/cloud_firestore.dart'
    show CollectionReference, FirebaseFirestore, Timestamp;

import 'package:my_first_app/core/models/time_ago.dart';
import 'package:my_first_app/features/patient/services/service_models.dart';

class ProvidersRepository {
  ProvidersRepository._();

  /// نسخة من مستند كل مقدم تم جلبه (workDays و services وغيرها)،
  /// يستخدمها حساب الأوقات ونافذة "اختر الخدمة"
  static final Map<String, Map<String, dynamic>> _docs = {};

  static CollectionReference<Map<String, dynamic>> get _providers =>
      FirebaseFirestore.instance.collection('providers');

  /// مقدمو خدمة معيّنة.
  /// استعلام بشرط واحد فقط (array-contains) حتى لا نحتاج فهرسًا مركّبًا،
  /// وبقية الفلترة في الكود:
  /// - المقدم الذي لم يحفظ أوقات عمله (workDays) لا يظهر
  /// - areaId: محافظة العنوان الافتراضي للمريض ('' = بدون فلتر)
  static Future<List<CareProvider>> forService(
    String serviceTitle, {
    String areaId = '',
  }) async {
    final snap = await _providers
        .where('services', arrayContains: serviceTitle)
        .get();

    final result = <CareProvider>[];
    for (final doc in snap.docs) {
      final d = doc.data();
      if (d['workDays'] is! List) continue;
      if (areaId.isNotEmpty && d['governorate'] != areaId) continue;
      _docs[doc.id] = d;
      result.add(_toProvider(doc.id, d));
    }
    return result;
  }

  /// workDays المحفوظة للمقدم. إن لم تكن في النسخة المحفوظة نجلب المستند
  static Future<List?> workDaysOf(String id) async {
    if (id.isEmpty) return null;
    var d = _docs[id];
    if (d == null) {
      final snap = await _providers.doc(id).get();
      d = snap.data();
      if (d == null) return null;
      _docs[id] = d;
    }
    final w = d['workDays'];
    return w is List ? w : null;
  }

  /// محافظة المقدم من النسخة المحفوظة ('' إن لم يُجلب مستنده بعد)
  static String governorateOf(String id) =>
      (_docs[id]?['governorate'] as String?) ?? '';

  /// أسماء الخدمات التي يقدمها المقدم (من النسخة المحفوظة، بلا تحميل جديد)
  static Set<String> servicesOf(String id) {
    final s = _docs[id]?['services'];
    return s is List ? s.whereType<String>().toSet() : <String>{};
  }

  /// عدد التقييمات التي نجلبها لصفحة المقدم
  static const int reviewsLimit = 20;

  /// أحدث تقييمات المقدم من providers/{id}/reviews (الأحدث أولاً).
  /// ترتيب بحقل واحد فقط فلا نحتاج فهرسًا مركّبًا. يرمي الخطأ عند الفشل
  static Future<List<ProviderReview>> reviewsOf(String id) async {
    if (id.isEmpty) return const [];
    final snap = await _providers
        .doc(id)
        .collection('reviews')
        .orderBy('updatedAt', descending: true)
        .limit(reviewsLimit)
        .get();

    return [
      for (final doc in snap.docs)
        if (doc.data()['rating'] is num)
          ProviderReview(
            // الاسم الأول فقط كما حُفظ وقت التقييم
            name: (doc.data()['patientName'] as String?) ?? '',
            timeAgo: timeAgo(
              (doc.data()['updatedAt'] as Timestamp?)?.toDate(),
            ),
            rating: (doc.data()['rating'] as num).toDouble(),
            comment: ((doc.data()['comment'] as String?) ?? '').trim(),
          ),
    ];
  }

  static CareProvider _toProvider(String id, Map<String, dynamic> d) {
    // yearsOfExperience محفوظ كنص من فورم الانضمام
    final y = d['yearsOfExperience'];
    final years = y is num ? y.toInt() : int.tryParse('${y ?? ''}'.trim()) ?? 0;

    final avg = d['ratingAverage'];
    final count = d['ratingCount'];

    return CareProvider(
      id: id,
      governorateId: (d['governorate'] as String?) ?? '',
      name: (d['name'] as String?) ?? '',
      role: (d['specialty'] as String?) ?? '',
      // منزلة عشرية واحدة للعرض
      rating: avg is num ? (avg * 10).round() / 10 : 0,
      yearsExp: years,
      // 🔥 لاحقًا: صورة المقدم الحقيقية. الآن يظهر الحرف الأول من الاسم
      image: '',
      reviewsCount: count is num ? count.toInt() : 0,
      about: (d['bio'] as String?) ?? '',
    );
  }
}
