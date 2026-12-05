// lib/features/provider/services/provider_reviews_repository.dart
// تقييمات مقدم الرعاية الحالي من Firestore:
// - الملخص (المعدّل والعدد) من مستنده providers/{uid} باستماع مباشر
// - التقييمات نفسها من providers/{uid}/reviews على دفعات
// - توزيع النجوم بعدّ التقييمات لكل نجمة
import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import 'package:my_first_app/core/models/time_ago.dart';
import 'package:my_first_app/features/provider/services/provider_appointment_model.dart';
import 'package:my_first_app/features/provider/services/provider_profile_repository.dart';

/// معدّل التقييم وعددها كما في مستند المقدم
class RatingSummary {
  final double average;
  final int count;
  final String lastReviewId; // يتغيّر مع كل تقييم جديد أو معدّل

  const RatingSummary({
    required this.average,
    required this.count,
    required this.lastReviewId,
  });

  static const empty = RatingSummary(average: 0, count: 0, lastReviewId: '');

  // للمقارنة: ValueNotifier ينبّه فقط عند تغيّر التقييمات فعلًا
  @override
  bool operator ==(Object other) =>
      other is RatingSummary &&
      other.average == average &&
      other.count == count &&
      other.lastReviewId == lastReviewId;

  @override
  int get hashCode => Object.hash(average, count, lastReviewId);
}

/// دفعة من التقييمات، ومؤشر لما بعدها
class ReviewsPage {
  final List<ProviderReview> items;
  final DocumentSnapshot<Map<String, dynamic>>? last;
  final bool hasMore;

  const ReviewsPage({
    required this.items,
    required this.last,
    required this.hasMore,
  });
}

class ProviderReviewsRepository {
  ProviderReviewsRepository._();

  /// عدد التقييمات في كل دفعة
  static const int pageSize = 10;

  static final ValueNotifier<RatingSummary> summary =
      ValueNotifier<RatingSummary>(RatingSummary.empty);

  static StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _sub;

  static CollectionReference<Map<String, dynamic>>? _reviews() {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return null;
    return FirebaseFirestore.instance
        .collection('providers')
        .doc(uid)
        .collection('reviews');
  }

  // ───────────────────────── الملخص ─────────────────────────
  /// يبدأ الاستماع لمستند المقدم (بعد تحميل بياناته)
  static Future<void> start() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;
    await stop();
    _sub = FirebaseFirestore.instance
        .collection('providers')
        .doc(uid)
        .snapshots()
        .listen((s) {
          final d = s.data() ?? const <String, dynamic>{};
          final avg = d['ratingAverage'];
          final count = d['ratingCount'];
          summary.value = RatingSummary(
            average: avg is num ? avg.toDouble() : 0,
            count: count is num ? count.toInt() : 0,
            lastReviewId: (d['lastReviewId'] as String?) ?? '',
          );
        }, onError: (e) => debugPrint('provider rating listen error: $e'));
  }

  static Future<void> stop() async {
    await _sub?.cancel();
    _sub = null;
  }

  /// عند الخروج أو حذف الحساب
  static Future<void> clear() async {
    await stop();
    summary.value = RatingSummary.empty;
  }

  // ───────────────────────── التقييمات ─────────────────────────
  /// دفعة من التقييمات، الأحدث أولاً (ترتيب بحقل واحد: بدون فهرس مركّب).
  /// [after] آخر مستند من الدفعة السابقة. يرمي الخطأ عند الفشل
  static Future<ReviewsPage> loadPage({
    DocumentSnapshot<Map<String, dynamic>>? after,
    int limit = pageSize,
  }) async {
    final ref = _reviews();
    if (ref == null) {
      return const ReviewsPage(items: [], last: null, hasMore: false);
    }
    var query = ref.orderBy('updatedAt', descending: true).limit(limit);
    if (after != null) query = query.startAfterDocument(after);
    final snap = await query.get();

    return ReviewsPage(
      items: [
        for (final doc in snap.docs)
          if (doc.data()['rating'] is num) _toReview(doc.id, doc.data()),
      ],
      last: snap.docs.isEmpty ? after : snap.docs.last,
      hasMore: snap.docs.length == limit,
    );
  }

  /// عدد التقييمات لكل نجمة (5 ← 1). شرط مساواة بحقل واحد: بدون فهرس مركّب.
  /// يرمي الخطأ عند الفشل
  static Future<Map<int, int>> starCounts() async {
    final ref = _reviews();
    final counts = {5: 0, 4: 0, 3: 0, 2: 0, 1: 0};
    if (ref == null) return counts;
    final results = await Future.wait([
      for (final s in counts.keys)
        ref.where('rating', isEqualTo: s).count().get(),
    ]);
    var i = 0;
    for (final s in counts.keys.toList()) {
      counts[s] = results[i++].count ?? 0;
    }
    return counts;
  }

  static ProviderReview _toReview(String bookingId, Map<String, dynamic> d) {
    // مستند التقييم بلا اسم الخدمة: نأخذه من الحجز بنفس الرقم
    final booking = ProviderAppointmentRepository.byId(bookingId);
    final updatedAt = d['updatedAt'];
    return ProviderReview(
      name: (d['patientName'] as String?) ?? '',
      when: timeAgo(updatedAt is Timestamp ? updatedAt.toDate() : null),
      service: booking?.service.split(' · ').last ?? '',
      rating: (d['rating'] as num).toInt().clamp(1, 5),
      comment: ((d['comment'] as String?) ?? '').trim(),
    );
  }
}
