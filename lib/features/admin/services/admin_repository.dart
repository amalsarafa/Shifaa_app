// lib/features/admin/services/admin_repository.dart
// المشرف: التحقق من admins/{uid} (يُضاف يدويًا من الـ Console، لا تسجيل من التطبيق)،
// وعدد ما ينتظر قرار المشرف (شارة «الطلبات») مباشرة من Firestore
import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

class AdminRepository {
  AdminRepository._();

  /// اسم المشرف من admins/{uid}.name ('' إن لم يوجد)
  static final ValueNotifier<String> name = ValueNotifier<String>('');

  /// طلبات انضمام قيد المراجعة + بلاغات «لم تتم» مفتوحة
  static final ValueNotifier<int> pendingCount = ValueNotifier<int>(0);

  static int _joinRequests = 0;
  static int _reports = 0;

  static StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _joinSub;
  static StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _reportSub;

  /// هل هذا المستخدم مشرف؟ القواعد تسمح لكل مستخدم بقراءة مستنده فقط،
  /// فغير المشرف يرجع "غير موجود" بلا خطأ. يرمي عند الانقطاع
  static Future<bool> check(String uid) async {
    final snap = await FirebaseFirestore.instance
        .collection('admins')
        .doc(uid)
        .get();
    if (!snap.exists) return false;
    final n = snap.data()?['name'];
    name.value = n is String ? n.trim() : '';
    return true;
  }

  /// يبدأ عدّ ما ينتظر القرار (بعد دخول المشرف)
  /// 🔥 لاحقاً: count() بدل قراءة المستندات إذا كبرت الأعداد
  static Future<void> start() async {
    await stop();
    final db = FirebaseFirestore.instance;

    _joinSub = db
        .collection('joinRequests')
        .where('status', isEqualTo: 'pending')
        .snapshots()
        .listen((s) {
          _joinRequests = s.size;
          _update();
        }, onError: (e) => debugPrint('admin joinRequests error: $e'));

    _reportSub = db
        .collection('bookings')
        .where('status', isEqualTo: 'notDone')
        .snapshots()
        .listen((s) {
          _reports = s.size;
          _update();
        }, onError: (e) => debugPrint('admin reports error: $e'));
  }

  static void _update() => pendingCount.value = _joinRequests + _reports;

  static Future<void> stop() async {
    await _joinSub?.cancel();
    await _reportSub?.cancel();
    _joinSub = null;
    _reportSub = null;
  }

  /// عند الخروج
  static Future<void> clear() async {
    await stop();
    _joinRequests = 0;
    _reports = 0;
    pendingCount.value = 0;
    name.value = '';
  }
}
