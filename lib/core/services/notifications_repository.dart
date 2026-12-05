// lib/core/services/notifications_repository.dart
// الإشعارات داخل التطبيق: users/{uid}/notifications/{bookingId_type}
// - الكتابة: من نفس معاملة الحدث للطرف التاني (القواعد تتحقق أن الحدث حصل فعلًا)
// - القراءة: استماع لإشعارات المستخدم الحالي حتى الخروج أو حذف الحساب
import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import 'package:my_first_app/core/services/local_notifications.dart';

/// أنواع الإشعارات (نفس أسماء القواعد)
abstract final class NotificationType {
  // للمقدم
  static const String newRequest = 'newRequest';
  static const String canceledByPatient = 'canceledByPatient';
  static const String notDone = 'notDone';
  static const String rating = 'rating';
  // للمريض
  static const String accepted = 'accepted';
  static const String declined = 'declined';
  static const String canceledByProvider = 'canceledByProvider';
  static const String reportReady = 'reportReady';
}

class AppNotification {
  final String id;
  final String title;
  final String body;
  final String type;
  // null = إشعار نظام بلا حجز (من الأدمن)
  final String? bookingId;
  final DateTime? createdAt;
  final bool read;

  const AppNotification({
    required this.id,
    required this.title,
    required this.body,
    required this.type,
    required this.bookingId,
    required this.createdAt,
    required this.read,
  });
}

class NotificationsRepository {
  NotificationsRepository._();

  /// حدود الطول (نفس القواعد)
  static const int titleMax = 80;
  static const int bodyMax = 300;

  /// أحدث الإشعارات المعروضة
  /// 🔥 لاحقاً: تحميل الأقدم عند التمرير إذا زادت عن الحد
  static const int listLimit = 100;

  /// إشعارات المستخدم الحالي، الأحدث أولاً
  static final ValueNotifier<List<AppNotification>> items =
      ValueNotifier<List<AppNotification>>(const []);

  static int get unreadCount => items.value.where((n) => !n.read).length;

  static StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _sub;
  static String? _uid;

  /// أول لقطة (الموجود مسبقًا) لا تُظهر إشعارًا منبثقًا
  static bool _first = true;
  static DateTime _startedAt = DateTime.now();

  static CollectionReference<Map<String, dynamic>> _col(String uid) =>
      FirebaseFirestore.instance
          .collection('users')
          .doc(uid)
          .collection('notifications');

  // ───────────────────────── الكتابة ─────────────────────────
  /// يقص النص لحد القواعد (بعد قص الفراغات)
  static String _clip(String s, int max) {
    final t = s.trim();
    final r = t.runes;
    if (r.length <= max) return t;
    return '${String.fromCharCodes(r.take(max - 1))}…';
  }

  /// يضيف إشعارًا للطرف التاني داخل معاملة الحدث نفسها (كله أو لا شيء).
  /// المعرّف bookingId_type: كل حدث مرة واحدة لكل حجز
  static void addToTx(
    Transaction tx, {
    required String toUid,
    required String bookingId,
    required String type,
    required String title,
    required String body,
  }) {
    if (toUid.isEmpty || bookingId.isEmpty) return;
    tx.set(_col(toUid).doc('${bookingId}_$type'), {
      'title': _clip(title, titleMax),
      'body': _clip(body, bodyMax),
      'type': type,
      'bookingId': bookingId,
      'createdAt': FieldValue.serverTimestamp(),
      'read': false,
    });
  }

  // ───────────────────────── الاستماع ─────────────────────────
  /// يبدأ الاستماع بعد الدخول، ويطلب إذن الإشعارات
  static Future<void> start() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;
    await stop();
    _uid = uid;
    _first = true;
    _startedAt = DateTime.now();
    unawaited(LocalNotifications.requestPermission());

    // ترتيب بحقل واحد فقط فلا نحتاج فهرسًا مركّبًا
    _sub = _col(uid)
        .orderBy('createdAt', descending: true)
        .limit(listLimit)
        .snapshots()
        .listen(
          _onSnapshot,
          onError: (e) {
            debugPrint('notifications listen error: $e');
          },
        );
  }

  static void _onSnapshot(QuerySnapshot<Map<String, dynamic>> snap) {
    items.value = [for (final d in snap.docs) _fromDoc(d)];

    if (_first) {
      _first = false;
      return;
    }
    // الجديد فقط: أُضيف بعد بداية الاستماع (وليس ما وصل من الكاش ثم الخادم)
    final since = _startedAt.subtract(const Duration(minutes: 1));
    for (final c in snap.docChanges) {
      if (c.type != DocumentChangeType.added) continue;
      final n = _fromDoc(c.doc);
      final at = n.createdAt;
      if (n.read || at == null || at.isBefore(since)) continue;
      LocalNotifications.show(n.title, n.body);
    }
  }

  static AppNotification _fromDoc(DocumentSnapshot<Map<String, dynamic>> d) {
    final data = d.data() ?? const <String, dynamic>{};
    final bookingId = data['bookingId'];
    final createdAt = data['createdAt'];
    return AppNotification(
      id: d.id,
      title: (data['title'] as String?) ?? '',
      body: (data['body'] as String?) ?? '',
      type: (data['type'] as String?) ?? '',
      bookingId: bookingId is String && bookingId.isNotEmpty ? bookingId : null,
      createdAt: createdAt is Timestamp ? createdAt.toDate() : null,
      read: data['read'] == true,
    );
  }

  static Future<void> stop() async {
    await _sub?.cancel();
    _sub = null;
  }

  /// عند الخروج أو حذف الحساب
  static Future<void> clear() async {
    await stop();
    _uid = null;
    items.value = const [];
  }

  // ───────────────────────── المقروء ─────────────────────────
  /// يعلّم الإشعار مقروءًا. يظهر فورًا من الكاش، وفشل الإرسال لا يوقف شيئًا
  static Future<void> markRead(String id) async {
    final uid = _uid;
    if (uid == null) return;
    try {
      await _col(uid).doc(id).update({'read': true});
    } catch (e) {
      debugPrint('markRead error: $e');
    }
  }

  /// يعلّم كل غير المقروء مقروءًا (دفعات، حد الدفعة 500 كتابة)
  static Future<void> markAllRead() async {
    final uid = _uid;
    if (uid == null) return;
    final ids = [
      for (final n in items.value)
        if (!n.read) n.id,
    ];
    try {
      const chunk = 400;
      for (var i = 0; i < ids.length; i += chunk) {
        final batch = FirebaseFirestore.instance.batch();
        for (final id in ids.skip(i).take(chunk)) {
          batch.update(_col(uid).doc(id), {'read': true});
        }
        await batch.commit();
      }
    } catch (e) {
      debugPrint('markAllRead error: $e');
    }
  }
}
