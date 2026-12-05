// lib/features/auth/services/auth_role_repository.dart
// تحديد دور المستخدم بعد التحقق من الرقم
// الدور وطلب الانضمام من Firestore
import 'dart:async';

import 'package:flutter/material.dart';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'package:my_first_app/core/services/notifications_repository.dart';
import 'package:my_first_app/features/admin/services/admin_repository.dart';
import 'package:my_first_app/features/patient/services/appointment_model.dart';
import 'package:my_first_app/features/patient/services/appointment_repository.dart';
import 'package:my_first_app/features/patient/services/medical_record_repository.dart';
import 'package:my_first_app/features/patient/services/patient_repository.dart';
import 'package:my_first_app/features/provider/services/provider_appointment_model.dart';
import 'package:my_first_app/features/provider/services/provider_reviews_repository.dart';

enum ApplicationStatus { pending, approved, rejected }

/// نتيجة محاولة إرسال طلب الانضمام
enum SubmitResult { ok, patient, existing }

/// نتيجة حذف الحساب
enum DeleteResult {
  ok,
  needsRecentLogin,
  // مريض: زيارة مؤكدة باقٍ عليها أقل من ساعتين (أو بدأت ولم تنتهِ)
  blockedSoonVisit,
  // مقدم: مواعيد مؤكدة قادمة يجب إلغاؤها أولًا
  blockedUpcoming,
  // انقطاع أو انتهاء المهلة
  offline,
  // رفضت القواعد إحدى الخطوات
  notAllowed,
  failed,
}

/// نتيجة إرسال رمز التحقق
class SentCode {
  final String verificationId;
  final int? resendToken;
  const SentCode(this.verificationId, this.resendToken);
}

/// طلب انضمام مقدم الرعاية
class ProviderApplication {
  final String phone;
  final String name;
  final ApplicationStatus status;
  final String? rejectionReason;
  final bool welcomeSeen;

  const ProviderApplication({
    required this.phone,
    required this.name,
    this.status = ApplicationStatus.pending,
    this.rejectionReason,
    this.welcomeSeen = false,
  });

  ProviderApplication copyWith({
    ApplicationStatus? status,
    String? rejectionReason,
    bool? welcomeSeen,
  }) {
    return ProviderApplication(
      phone: phone,
      name: name,
      status: status ?? this.status,
      rejectionReason: rejectionReason ?? this.rejectionReason,
      welcomeSeen: welcomeSeen ?? this.welcomeSeen,
    );
  }
}

class AuthRoleRepository {
  AuthRoleRepository._();

  /// الطلب الحالي (يتحدّث تلقائيًا من Firestore)
  static final ValueNotifier<ProviderApplication?> application = ValueNotifier(
    null,
  );

  static StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _appSub;

  /// يوحّد شكل الرقم: يشيل +970 والصفر من البداية
  static String normalize(String phone) {
    var p = phone.replaceAll(' ', '');
    if (p.startsWith('+970')) p = p.substring(4);
    if (p.startsWith('0')) p = p.substring(1);
    return p;
  }

  static ProviderApplication? _appFor(String phone) {
    final app = application.value;
    if (app == null || app.phone != normalize(phone)) return null;
    return app;
  }

  // ───────────────────────── إرسال رمز التحقق ─────────────────────────
  /// يرسل الرمز عبر Firebase ويرجع verificationId، أو null إن فشل
  static Future<SentCode?> sendCode(String fullPhone) {
    final c = Completer<SentCode?>();
    FirebaseAuth.instance.verifyPhoneNumber(
      phoneNumber: fullPhone,
      timeout: const Duration(seconds: 60),
      verificationCompleted: (_) {},
      verificationFailed: (e) {
        debugPrint('sendCode error: ${e.code}');
        if (!c.isCompleted) c.complete(null);
      },
      codeSent: (id, token) {
        if (!c.isCompleted) c.complete(SentCode(id, token));
      },
      codeAutoRetrievalTimeout: (_) {},
    );
    return c.future;
  }

  // ───────────────────────── طلب الانضمام (Firestore) ─────────────────────────
  static ProviderApplication? _fromDoc(
    DocumentSnapshot<Map<String, dynamic>> s,
  ) {
    final d = s.data();
    if (!s.exists || d == null) return null;
    return ProviderApplication(
      phone: normalize((d['phone'] as String?) ?? ''),
      name: (d['name'] as String?) ?? '',
      status: ApplicationStatus.values.firstWhere(
        (e) => e.name == d['status'],
        orElse: () => ApplicationStatus.pending,
      ),
      rejectionReason: d['rejectionReason'] as String?,
      welcomeSeen: d['welcomeSeen'] == true,
    );
  }

  /// يقرأ طلب المستخدم ويبقى يستمع لتغيّر حالته
  static Future<void> _loadApplication(String uid) async {
    final ref = FirebaseFirestore.instance.collection('joinRequests').doc(uid);
    application.value = _fromDoc(await ref.get());
    await _appSub?.cancel();
    _appSub = ref.snapshots().listen((s) {
      final app = _fromDoc(s);
      application.value = app;
      // قُبل الطلب ← ننشئ حساب مقدّم الرعاية (بدون انتظار حتى لا نعطّل المستمع)
      if (app?.status == ApplicationStatus.approved) {
        _ensureProviderAccount(s.id)
            .catchError((e) => debugPrint('ensureProviderAccount error: $e'));
      }
    }, onError: (e) => debugPrint('joinRequests listen error: $e'));
  }

  /// عند تسجيل الخروج
  static Future<void> clear() async {
    await _appSub?.cancel();
    _appSub = null;
    application.value = null;
    PatientRepository.reset();
    MedicalRecordRepository.reset();
    await AppointmentRepository.reset();
    await ProviderAppointmentRepository.clear();
    await ProviderReviewsRepository.clear();
    await NotificationsRepository.clear();
    await AdminRepository.clear();
  }

  /// تسجيل الخروج الكامل: يوقف الاستماع ثم يخرج من Firebase
  static Future<void> signOut() async {
    await clear();
    await FirebaseAuth.instance.signOut();
  }

  // ───────────────────────── حذف الحساب ─────────────────────────
  /// مهلة كل خطوة من خطوات الحذف
  static const Duration _deleteTimeout = Duration(seconds: 15);

  /// سبب الرفض التلقائي لطلبات المقدم المعلّقة عند حذف حسابه
  static const String _deletedDeclineReason = 'تم حذف حساب مقدم الرعاية';

  /// يحذف الحساب بهذا الترتيب (كل خطوة آمنة للإعادة لو فشل ما بعدها):
  /// 1. يقرأ الحجوزات من الخادم ويفحص الموانع (من التطبيق فقط، القواعد لا تستعلم):
  ///    - مريض: حجز مؤكد باقٍ على موعده أقل من ساعتين ولم ينتهِ
  ///    - مقدم: أي حجز مؤكد لم ينتهِ موعده
  /// 2. يفحص حداثة الدخول (قبل أي كتابة، حتى لا نحذف نصف البيانات ثم نطلب رمزًا)
  /// 3. يلغي حجوزات المريض المعلّقة والمؤكدة القادمة، ويرفض طلبات المقدم المعلّقة
  ///    (بنفس دوال الإلغاء والرفض، فتُحذف الأقفال). الملغي سابقًا يُتخطّى عند الإعادة
  /// 4. يحذف private/patient من كل حجوزات المريض، والعناوين والسجل الطبي والإشعارات،
  ///    وبيانات المقدم الخاصة ومستنده، ثم users وjoinRequests (حذف غير الموجود لا يفشل)
  /// 5. يحذف حساب Firebase Auth
  /// الحجوزات السابقة تبقى بالاسم الأول والخدمة، والتقييمات تبقى.
  /// skipRecentCheck: بعد إعادة التحقق مباشرة، لأن lastSignInTime لا يتحدّث لنفس المستخدم
  static Future<DeleteResult> deleteAccount({
    bool skipRecentCheck = false,
  }) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      debugPrint('deleteAccount -> failed (no user)'); // تشخيص
      return DeleteResult.failed;
    }

    debugPrint('deleteAccount: before reload'); // تشخيص
    try {
      await user.reload();
    } catch (_) {}
    debugPrint('deleteAccount: after reload'); // تشخيص

    final db = FirebaseFirestore.instance;
    final uid = user.uid;
    try {
      // 1) الحجوزات من الخادم + الموانع
      final mine = await AppointmentRepository.fetchFromServer(uid);
      final asProvider = await ProviderAppointmentRepository.fetchFromServer(
        uid,
      );
      final now = DateTime.now();

      for (final a in mine.items) {
        if (a.status != AppointmentStatus.confirmed) continue;
        final minutes = a.durationMinutes > 0
            ? a.durationMinutes
            : a.service.visitMinutes;
        final endsAt = a.startsAt.add(Duration(minutes: minutes));
        if (!AppointmentRepository.canCancel(a, now) && now.isBefore(endsAt)) {
          debugPrint('deleteAccount -> blockedSoonVisit (${a.id})'); // تشخيص
          return DeleteResult.blockedSoonVisit;
        }
      }
      for (final a in asProvider) {
        if (a.status == ProviderApptStatus.confirmed &&
            now.isBefore(a.endsAt)) {
          debugPrint('deleteAccount -> blockedUpcoming (${a.id})'); // تشخيص
          return DeleteResult.blockedUpcoming;
        }
      }

      // 2) Firebase يشترط دخولًا حديثًا لحذف الحساب
      final last = FirebaseAuth.instance.currentUser?.metadata.lastSignInTime;
      debugPrint(
        'deleteAccount: lastSignIn=$last now=${DateTime.now()}',
      ); // تشخيص
      if (!skipRecentCheck &&
          (last == null || DateTime.now().difference(last).inMinutes >= 4)) {
        debugPrint('deleteAccount -> needsRecentLogin (old sign-in)'); // تشخيص
        return DeleteResult.needsRecentLogin;
      }

      // 3) إلغاء حجوزات المريض ورفض طلبات المقدم (تُحذف الأقفال معها)
      for (final a in mine.items) {
        if (!AppointmentRepository.canCancel(a)) continue;
        final r = await AppointmentRepository.cancelBooking(a);
        debugPrint('deleteAccount: cancel ${a.id} -> $r'); // تشخيص
        switch (r) {
          case CancelResult.ok:
            break;
          // مرّ وقت الإلغاء أثناء الحذف: المؤكد يمنع الحذف، والمعلّق انتهى فلا يهم
          case CancelResult.notAllowed:
            if (a.status == AppointmentStatus.confirmed) {
              return DeleteResult.blockedSoonVisit;
            }
          case CancelResult.offline:
            return DeleteResult.offline;
          case CancelResult.failed:
            return DeleteResult.failed;
        }
      }
      for (final a in asProvider) {
        if (a.status != ProviderApptStatus.pending) continue;
        final r = await ProviderAppointmentRepository.declineAppointment(
          a,
          _deletedDeclineReason,
        );
        debugPrint('deleteAccount: decline ${a.id} -> $r'); // تشخيص
        switch (r) {
          case ProviderActionResult.offline:
            return DeleteResult.offline;
          case ProviderActionResult.failed:
            return DeleteResult.failed;
          // ok، أو انتهت مهلته / تغيّرت حالته: لم يعد معلّقًا فلا يهم
          default:
            break;
        }
      }

      debugPrint('deleteAccount: before clear'); // تشخيص
      await clear();
      debugPrint('deleteAccount: after clear'); // تشخيص

      // 4) حذف البيانات: المراجع كلها ثم دفعات (حد الدفعة 500 كتابة)
      final refs = <DocumentReference<Map<String, dynamic>>>[
        for (final id in mine.ids)
          db
              .collection('bookings')
              .doc(id)
              .collection('private')
              .doc('patient'),
      ];
      final userRef = db.collection('users').doc(uid);
      final providerRef = db.collection('providers').doc(uid);
      debugPrint('deleteAccount: before addresses.get'); // تشخيص
      final addresses = await userRef
          .collection('addresses')
          .get(const GetOptions(source: Source.server))
          .timeout(_deleteTimeout);
      debugPrint(
        'deleteAccount: after addresses.get (${addresses.docs.length})',
      ); // تشخيص
      final medical = await userRef
          .collection('medicalRecord')
          .get(const GetOptions(source: Source.server))
          .timeout(_deleteTimeout);
      // الإشعارات: المجموعة الفرعية لا تُحذف تلقائيًا مع مستند users
      final notifications = await userRef
          .collection('notifications')
          .get(const GetOptions(source: Source.server))
          .timeout(_deleteTimeout);
      final providerPrivate = await providerRef
          .collection('private')
          .get(const GetOptions(source: Source.server))
          .timeout(_deleteTimeout);
      refs
        ..addAll(addresses.docs.map((d) => d.reference))
        ..addAll(medical.docs.map((d) => d.reference))
        ..addAll(notifications.docs.map((d) => d.reference))
        // المستند الفرعي لا يُحذف تلقائيًا مع الأب، فنحذفه قبله
        ..addAll(providerPrivate.docs.map((d) => d.reference))
        ..add(providerRef)
        ..add(db.collection('joinRequests').doc(uid))
        // users آخرًا: لو فشل ما قبله يبقى الحساب كما هو ويمكن الإعادة
        ..add(userRef);

      debugPrint(
        'deleteAccount: before batch.commit (${refs.length})',
      ); // تشخيص
      const chunk = 400;
      for (var i = 0; i < refs.length; i += chunk) {
        final batch = db.batch();
        for (final r in refs.skip(i).take(chunk)) {
          batch.delete(r);
        }
        await batch.commit().timeout(_deleteTimeout);
      }
      debugPrint('deleteAccount: after batch.commit'); // تشخيص

      // 5) حساب Firebase Auth
      debugPrint('deleteAccount: before user.delete'); // تشخيص
      await user.delete().timeout(_deleteTimeout);
      debugPrint('deleteAccount: after user.delete'); // تشخيص
      debugPrint('deleteAccount -> ok'); // تشخيص
      return DeleteResult.ok;
    } on FirebaseAuthException catch (e) {
      debugPrint('deleteAccount auth error: ${e.code}');
      debugPrint(
        e.code == 'requires-recent-login'
            ? 'deleteAccount -> needsRecentLogin (auth error)'
            : 'deleteAccount -> failed (auth error)',
      ); // تشخيص
      if (e.code == 'requires-recent-login') {
        return DeleteResult.needsRecentLogin;
      }
      return e.code == 'network-request-failed'
          ? DeleteResult.offline
          : DeleteResult.failed;
    } on TimeoutException {
      debugPrint('deleteAccount -> offline (timeout)'); // تشخيص
      return DeleteResult.offline;
    } on FirebaseException catch (e) {
      debugPrint('deleteAccount error: ${e.code}');
      if (e.code == 'permission-denied') return DeleteResult.notAllowed;
      if (e.code == 'unavailable' || e.code == 'deadline-exceeded') {
        return DeleteResult.offline;
      }
      return DeleteResult.failed;
    } catch (e) {
      debugPrint('deleteAccount error: $e');
      debugPrint('deleteAccount -> failed (error)'); // تشخيص
      return DeleteResult.failed;
    }
  }

  /// ينشئ طلبًا بحالة pending (بعد التحقق من الرقم)
  static Future<SubmitResult> submitApplication({
    required String phone,
    required String name,
    Map<String, dynamic> extra = const {},
  }) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) throw StateError('no signed-in user');

    final db = FirebaseFirestore.instance;

    // الرقم مسجّل كمريض ← ممنوع
    final userSnap = await db.collection('users').doc(user.uid).get();
    if (userSnap.exists) return SubmitResult.patient;

    // لديه طلب سابق ← لا نكتب فوقه
    final reqRef = db.collection('joinRequests').doc(user.uid);
    if ((await reqRef.get()).exists) {
      await _loadApplication(user.uid);
      return SubmitResult.existing;
    }

    await reqRef.set({
      ...extra,
      'name': name,
      'phone': user.phoneNumber ?? '+970${normalize(phone)}',
      'status': 'pending',
      'welcomeSeen': false,
      'createdAt': FieldValue.serverTimestamp(),
    });
    await _loadApplication(user.uid);
    return SubmitResult.ok;
  }

  static Future<void> _setFlag(String key) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;
    try {
      await FirebaseFirestore.instance
          .collection('joinRequests')
          .doc(uid)
          .update({key: true});
    } catch (e) {
      debugPrint('setFlag($key) error: $e');
    }
  }

  // ───────────────────────── حساب مقدّم الرعاية بعد القبول ─────────────────────────
  /// العملية الجارية الآن (إن وجدت)، حتى لا تعمل مرتين بنفس الوقت
  static Future<void>? _ensuring;

  /// إذا كانت العملية تعمل الآن نعيد نفس الـ Future بدل تشغيلها مرة ثانية
  static Future<void> _ensureProviderAccount(String uid) {
    return _ensuring ??= _doEnsureProviderAccount(uid).whenComplete(() {
      _ensuring = null;
    });
  }

  /// ينشئ users/{uid} و providers/{uid} و providers/{uid}/private/info
  /// فقط إذا كان الطلب مقبولًا، ومرة واحدة فقط
  static Future<void> _doEnsureProviderAccount(String uid) async {
    final db = FirebaseFirestore.instance;

    // 1) الطلب: لازم يكون موجودًا ومقبولًا، وإلا لا نكتب أي شيء
    final reqSnap = await db.collection('joinRequests').doc(uid).get();
    final d = reqSnap.data();
    if (!reqSnap.exists || d == null || d['status'] != 'approved') return;

    // 2) الحساب موجود مسبقًا ← لا نكتب فوقه
    final providerRef = db.collection('providers').doc(uid);
    if ((await providerRef.get()).exists) return;

    // 3) المستندات الثلاثة في كتابة واحدة: كلها أو لا شيء
    final batch = db.batch();
    batch.set(db.collection('users').doc(uid), {
      'phone': d['phone'],
      'role': 'provider',
      'createdAt': FieldValue.serverTimestamp(),
    });
    // بيانات عامة يراها المرضى
    batch.set(providerRef, {
      'name': d['name'],
      'gender': d['gender'],
      'specialty': d['specialty'],
      'bio': d['bio'],
      'yearsOfExperience': d['yearsOfExperience'],
      'services': d['services'],
      'otherService': d['otherService'],
      'governorate': d['governorate'],
      'ratingAverage': 0,
      'ratingCount': 0,
      'createdAt': FieldValue.serverTimestamp(),
    });
    // بيانات خاصة لا تظهر للمرضى
    batch.set(providerRef.collection('private').doc('info'), {
      'phone': d['phone'],
      'nationalId': d['nationalId'],
      'email': d['email'],
      'birthDate': d['birthDate'],
      'address': d['address'],
    });
    await batch.commit();
  }

  /// يتأكد أن حساب مقدّم الرعاية (users/providers) أُنشئ بعد القبول
  static Future<void> ensureProviderAccount() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;
    await _ensureProviderAccount(uid);
  }

  static void markWelcomeSeen() {
    final app = application.value;
    if (app == null) return;
    application.value = app.copyWith(welcomeSeen: true);
    _setFlag('welcomeSeen');
  }

  // ───────────────────────── تحديد الشاشة بعد الدخول ─────────────────────────
  /// الترتيب: 1) طلب الانضمام  2) مستند المستخدم  3) إنشاء مريض جديد
  static Future<String> routeFor(String phone) async {
    final user = FirebaseAuth.instance.currentUser;
    // أي خطأ (مثل انقطاع الإنترنت) يُرمى للمستدعي ليعرض شاشة "لا يوجد اتصال"
    if (user != null) {
      // 0) المشرف أولًا، قبل المقدم والمريض وقبل إنشاء أي حساب
      //    (مستنده admins/{uid} يُضاف يدويًا من الـ Console)
      if (await AdminRepository.check(user.uid)) return 'AdminHome';

      // 1) طلب الانضمام
      await _loadApplication(user.uid);
      final app = application.value;
      if (app != null) {
        switch (app.status) {
          case ApplicationStatus.pending:
            return 'ProviderPending';
          case ApplicationStatus.approved:
            // ننشئ الحساب إن لم يوجد (الخطأ يُرمى ← شاشة "لا يوجد اتصال")
            await _ensureProviderAccount(user.uid);
            return app.welcomeSeen ? 'ProviderHome' : 'ProviderApproved';
          case ApplicationStatus.rejected:
            return 'ProviderRejected'; // بدون إنشاء مستند users
        }
      }

      // 2) مستند المستخدم
      final ref = FirebaseFirestore.instance.collection('users').doc(user.uid);
      final snap = await ref.get();

      // 3) جديد ← مريض
      if (!snap.exists) {
        await ref.set({
          'phone': user.phoneNumber ?? phone,
          'role': 'patient',
          'createdAt': FieldValue.serverTimestamp(),
        });
        return 'Home';
      }

      if (snap.data()?['role'] == 'provider') return 'ProviderHome';
      return 'Home';
    }

    // احتياطي (بدون مستخدم مسجّل)
    final app = _appFor(phone);
    if (app == null) return 'Home';
    switch (app.status) {
      case ApplicationStatus.pending:
        return 'ProviderPending';
      case ApplicationStatus.approved:
        return app.welcomeSeen ? 'ProviderHome' : 'ProviderApproved';
      case ApplicationStatus.rejected:
        return 'ProviderRejected';
    }
  }
}
