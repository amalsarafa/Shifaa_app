// lib/features/patient/services/appointment_repository.dart
// حجوزات المريض من bookings (استماع)، وإنشاء حجز جديد وإلغاؤه وتأكيد الزيارة وتقييمها
import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import 'package:my_first_app/core/models/arabic_date.dart';
import 'package:my_first_app/core/models/visit_report.dart';
import 'package:my_first_app/core/services/notifications_repository.dart';
import 'package:my_first_app/features/patient/services/address_model.dart';
import 'package:my_first_app/features/patient/services/appointment_model.dart';
import 'package:my_first_app/features/patient/services/availability_repository.dart';
import 'package:my_first_app/features/patient/services/medical_record_repository.dart';
import 'package:my_first_app/features/patient/services/patient_repository.dart';
import 'package:my_first_app/features/patient/services/service_models.dart';
import 'package:my_first_app/features/patient/services/services_data.dart';

/// الموعد لم يعد متاحًا: القواعد رفضت كتابة الحجز (permission-denied)
class SlotTakenException implements Exception {
  const SlotTakenException();
}

/// تعذّر الاتصال بالخادم (انقطاع أو انتهاء المهلة)، ولم يُكتب الحجز
class BookingOfflineException implements Exception {
  const BookingOfflineException();
}

/// نتيجة إلغاء المريض للحجز
enum CancelResult {
  ok,
  // انتهت المهلة أو مضى وقت الإلغاء (محليًا أو برفض القواعد)
  notAllowed,
  // انقطاع أو انتهاء المهلة
  offline,
  failed,
}

/// نتيجة تأكيد المريض للزيارة أو بلاغه أنها لم تتم
enum VisitResult {
  ok,
  // انتهت مهلة التأكيد أو تغيّرت حالة الزيارة (محليًا أو برفض القواعد)
  notAllowed,
  // انقطاع أو انتهاء المهلة
  offline,
  failed,
}

class AppointmentRepository {
  AppointmentRepository._();

  /// حجوزات المريض الحالي، مرتبة حسب الموعد
  static final ValueNotifier<List<Appointment>> appointments =
      ValueNotifier<List<Appointment>>(const []);

  static StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _sub;
  static Timer? _timer;

  /// آخر لقطة من Firestore، يُعاد حساب القائمة منها
  static List<QueryDocumentSnapshot<Map<String, dynamic>>> _lastDocs = const [];

  /// عنوان كل حجز من private/patient: قراءة واحدة لكل حجز
  static final Map<String, Address> _addresses = {};
  static final Set<String> _addressLoading = {};

  /// يزيد عند كل reset، حتى لا تكتب قراءة قديمة بعد الخروج
  static int _generation = 0;

  /// مهلة تأكيد الزيارة بعد إنهائها، بعدها تُعرض مكتملة تلقائيًا
  static const Duration confirmWindow = Duration(hours: 48);

  static const Address _emptyAddress = Address(title: '', details: '');

  // ───────────────────────── الاستماع ─────────────────────────
  /// يبدأ الاستماع لحجوزات المريض (عند الدخول وتحميل بياناته)
  static Future<void> start() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;
    await stop();

    // شرط واحد فقط وبدون orderBy (حتى لا نحتاج فهرسًا مركّبًا)، والترتيب في الكود
    _sub = FirebaseFirestore.instance
        .collection('bookings')
        .where('patientId', isEqualTo: uid)
        .snapshots()
        .listen((snap) {
          _lastDocs = snap.docs;
          _rebuild();
        }, onError: (e) => debugPrint('bookings listen error: $e'));

    // المعلّق الذي تجاوز expiresAt يصبح "منتهي" دون انتظار تغيير في الخادم
    _timer = Timer.periodic(const Duration(seconds: 60), (_) => _rebuild());
  }

  /// يوقف الاستماع والمؤقت
  static Future<void> stop() async {
    await _sub?.cancel();
    _sub = null;
    _timer?.cancel();
    _timer = null;
  }

  /// عند الخروج أو حذف الحساب
  static Future<void> reset() async {
    await stop();
    _generation++;
    _lastDocs = const [];
    _addresses.clear();
    _addressLoading.clear();
    _providerExists.clear();
    _providerLoading.clear();
    appointments.value = const [];
  }

  /// حجوزات المريض من الخادم مباشرة (لحذف الحساب، لا من الكاش).
  /// ids: كل المستندات حتى غير المقروءة، لحذف private/patient منها كلها.
  /// يرمي عند الانقطاع أو انتهاء المهلة
  static Future<({List<String> ids, List<Appointment> items})> fetchFromServer(
    String uid,
  ) async {
    final snap = await FirebaseFirestore.instance
        .collection('bookings')
        .where('patientId', isEqualTo: uid)
        .get(const GetOptions(source: Source.server))
        .timeout(_sendTimeout);
    final now = DateTime.now();
    return (
      ids: [for (final d in snap.docs) d.id],
      items: snap.docs
          .map((d) => _fromDoc(d.id, d.data(), now))
          .whereType<Appointment>()
          .toList(),
    );
  }

  /// يعيد بناء القائمة من آخر لقطة
  static void _rebuild() {
    final now = DateTime.now();
    final list = <Appointment>[];
    for (final doc in _lastDocs) {
      final a = _fromDoc(doc.id, doc.data(), now);
      if (a != null) list.add(a);
    }
    list.sort((a, b) => a.startsAt.compareTo(b.startsAt));
    appointments.value = list;
    _loadMissingAddresses();
    _loadMissingProviders();
  }

  /// هل مستند المقدم موجود؟ (المقدم قد يحذف حسابه، فيستحيل تقييمه).
  /// يُقرأ مرة لكل مقدم لحجوزات التقييم و«احجز مرة أخرى» فقط،
  /// وغير المعروف بعد = غير موجود
  static final Map<String, bool> _providerExists = {};
  static final Set<String> _providerLoading = {};

  /// الحالات التي فيها زر تقييم أو «احجز مرة أخرى»
  static const Set<String> _providerCheckStatuses = {
    'completed',
    'awaitingConfirmation',
    'canceledByPatient',
  };

  static bool providerExists(String id) => _providerExists[id] == true;

  static void _loadMissingProviders() {
    final gen = _generation;
    for (final doc in _lastDocs) {
      if (!_providerCheckStatuses.contains(doc.data()['status'])) continue;
      final pid = (doc.data()['providerId'] as String?) ?? '';
      if (pid.isEmpty || _providerExists.containsKey(pid)) continue;
      if (!_providerLoading.add(pid)) continue;

      FirebaseFirestore.instance
          .collection('providers')
          .doc(pid)
          .get()
          .then((p) {
            if (gen != _generation) return;
            _providerExists[pid] = p.exists;
            _rebuild();
          })
          // فشل القراءة: يبقى غير معروف (الزر مخفي)، ويُعاد مع التحديث القادم
          .catchError((Object e) => debugPrint('provider exists error: $e'))
          .whenComplete(() => _providerLoading.remove(pid));
    }
  }

  /// يقرأ عنوان الحجوزات التي لم يُقرأ عنوانها بعد (مرة واحدة لكل حجز)
  static void _loadMissingAddresses() {
    final gen = _generation;
    for (final doc in _lastDocs) {
      final id = doc.id;
      if (_addresses.containsKey(id) || !_addressLoading.add(id)) continue;

      doc.reference
          .collection('private')
          .doc('patient')
          .get()
          .then((s) {
            if (gen != _generation) return;
            final a = s.data()?['address'];
            _addresses[id] = a is Map
                ? Address.fromMap('', Map<String, dynamic>.from(a))
                : _emptyAddress;
            _rebuild();
          })
          .catchError((Object e) {
            debugPrint('booking address error ($id): $e');
            // عنوان فارغ بدل التعطّل، ولا نكرر القراءة
            if (gen == _generation) _addresses[id] = _emptyAddress;
          })
          .whenComplete(() => _addressLoading.remove(id));
    }
  }

  // ───────────────────────── التحويل ─────────────────────────
  static const Map<String, AppointmentStatus> _statuses = {
    'pending': AppointmentStatus.pending,
    'confirmed': AppointmentStatus.confirmed,
    'awaitingConfirmation': AppointmentStatus.awaitingConfirmation,
    'completed': AppointmentStatus.completed,
    'notDone': AppointmentStatus.notDone,
    'declined': AppointmentStatus.rejected,
    'canceledByPatient': AppointmentStatus.canceled,
    'canceledByProvider': AppointmentStatus.canceledByProvider,
  };

  static DateTime? _date(Object? v) => v is Timestamp ? v.toDate() : null;

  static int _int(Object? v, int fallback) => v is num ? v.toInt() : fallback;

  /// الخدمة من الكتالوج بعنوانها، وإلا خدمة أدنى من بيانات الحجز
  static ServiceItem _service(String title, int minutes, int price) {
    for (final s in [
      ...nursingServices,
      ...physioServices,
      ...labServices,
      ...doctorServices,
    ]) {
      if (s.title == title) return s;
    }
    return ServiceItem(
      title: title,
      description: '',
      price: '₪$price',
      duration: '$minutes د',
      image: '',
    );
  }

  static Appointment? _fromDoc(
    String id,
    Map<String, dynamic> d,
    DateTime now,
  ) {
    var status = _statuses[d['status']];
    final startsAt = _date(d['startsAt']);
    if (status == null || startsAt == null) {
      debugPrint('booking $id skipped: status=${d['status']}');
      return null;
    }

    // المعلّق الذي تجاوز expiresAt ← منتهي (يُحسب ولا يُخزَّن)
    final expiresAt = _date(d['expiresAt']);
    if (status == AppointmentStatus.pending &&
        expiresAt != null &&
        now.isAfter(expiresAt)) {
      status = AppointmentStatus.expired;
    }

    // بانتظار التأكيد وتجاوز موعد التأكيد التلقائي ← مكتمل (يُحسب ولا يُخزَّن).
    // الموعد = doneAt + 48 ساعة (null قبل وصول وقت الخادم)
    final autoConfirmAt =
        _date(d['autoConfirmAt']) ?? _date(d['doneAt'])?.add(confirmWindow);
    if (status == AppointmentStatus.awaitingConfirmation &&
        autoConfirmAt != null &&
        !now.isBefore(autoConfirmAt)) {
      status = AppointmentStatus.completed;
    }

    final providerId = (d['providerId'] as String?) ?? '';
    final hh = startsAt.hour.toString().padLeft(2, '0');
    final mm = startsAt.minute.toString().padLeft(2, '0');

    return Appointment(
      id: id,
      provider: CareProvider(
        id: providerId,
        name: (d['providerName'] as String?) ?? '',
        role: '',
        rating: 0,
        yearsExp: 0,
        image: '',
      ),
      service: _service(
        (d['serviceName'] as String?) ?? '',
        _int(d['durationMinutes'], 30),
        _int(d['price'], 0),
      ),
      categoryTitle: (d['categoryTitle'] as String?) ?? '',
      date: DateTime(startsAt.year, startsAt.month, startsAt.day),
      time: '$hh:$mm',
      address: _addresses[id] ?? _emptyAddress,
      notes: (d['notes'] as String?) ?? '',
      status: status,
      rating: d['rating'] is num ? (d['rating'] as num).toDouble() : null,
      comment: d['comment'] is String ? d['comment'] as String : null,
      notDoneReason: d['notDoneReason'] is String
          ? d['notDoneReason'] as String
          : null,
      report: VisitReport.fromMap(d['report']),
      providerId: providerId,
      expiresAt: expiresAt,
      autoConfirmAt: autoConfirmAt,
      cancelReason: d['cancelReason'] is String
          ? d['cancelReason'] as String
          : null,
      durationMinutes: _int(d['durationMinutes'], 0),
    );
  }

  // ───────────────────────── إنشاء حجز ─────────────────────────
  /// يكتب الحجز وبياناته الخاصة وأقفال خلاياه في معاملة واحدة (كله أو لا شيء).
  /// يرمي [SlotTakenException] إذا رفضت القواعد الكتابة (الموعد لم يعد متاحًا)،
  /// و[BookingOfflineException] عند الانقطاع أو انتهاء المهلة، وأي خطأ آخر كما هو
  static Future<void> createBooking({
    required CareProvider provider,
    required ServiceItem service,
    required String categoryTitle,
    required DateTime date,
    required String time,
    required Address address,
    required String notes,
  }) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) throw StateError('no signed-in user');
    if (provider.id.isEmpty) throw StateError('provider without id');

    // السجل الطبي لازم يكون محمّلًا قبل نسخه
    if (!MedicalRecordRepository.loaded) await MedicalRecordRepository.load();
    final record = MedicalRecordRepository.current.value;
    final patient = PatientRepository.current.value;

    final db = FirebaseFirestore.instance;
    final ref = db.collection('bookings').doc();

    // الأوقات بالتوقيت المحلي
    final h = int.parse(time.substring(0, 2));
    final m = int.parse(time.substring(3));
    final startsAt = DateTime(date.year, date.month, date.day, h, m);
    final minutes = service.visitMinutes;
    final endsAt = startsAt.add(Duration(minutes: minutes));
    final blockEndsAt = endsAt.add(
      const Duration(minutes: AvailabilityRepository.travelMinutes),
    );
    final in12h = DateTime.now().add(const Duration(hours: 12));
    final beforeStart = startsAt.subtract(const Duration(minutes: 30));
    final expiresAt = Timestamp.fromDate(
      in12h.isBefore(beforeStart) ? in12h : beforeStart,
    );

    // أ) المستند الرئيسي
    final booking = <String, dynamic>{
      'patientId': user.uid,
      'providerId': provider.id,
      'status': 'pending',
      'createdAt': FieldValue.serverTimestamp(),
      'startsAt': Timestamp.fromDate(startsAt),
      'endsAt': Timestamp.fromDate(endsAt),
      'blockEndsAt': Timestamp.fromDate(blockEndsAt),
      'expiresAt': expiresAt,
      'serviceName': service.title,
      'categoryTitle': categoryTitle,
      'providerName': provider.name,
      'durationMinutes': minutes,
      'price': service.priceValue,
      'patientFirstName': patient.firstName,
      if (notes.trim().isNotEmpty) 'notes': notes.trim(),
    };

    // ب) البيانات الحساسة: نسخة وقت الحجز
    final privateRef = ref.collection('private').doc('patient');
    final privateData = <String, dynamic>{
      'name': patient.name,
      'gender': patient.gender,
      'birthDate': patient.birthDate?.toIso8601String(),
      'phone': user.phoneNumber ?? '',
      'address': address.toMap(),
      'medicalRecord': record.isEmpty ? <String, dynamic>{} : record.toMap(),
    };

    // ج) الأقفال: خلية لكل 30 دقيقة تغطيها الكتلة (نفس حساب الأوقات المتاحة)
    final busy = db.collection('providers').doc(provider.id).collection('busy');
    final cellStarts = AvailabilityRepository.cellStartsFor(startsAt, minutes);

    // معاملة بكتابات فقط (بدون قراءة): تحتاج اتصالًا بالخادم، فتفشل عند
    // الانقطاع بدل أن تُخزَّن وتُرسل لاحقًا مثل WriteBatch.
    // - timeout الخاص بالمكتبة يحدّ فقط انتظار أوامر الكتابة من Dart، لا الاتصال
    //   بالخادم، لذلك المهلة الفعلية عبر .timeout
    // - maxAttempts: 1 لأن المعاملة بلا قراءة فلا تعارض يستدعي الإعادة،
    //   وحتى لا تبقى تحاول في الخلفية بعد انتهاء المهلة
    try {
      await db
          .runTransaction<void>(
            (tx) async {
              tx.set(ref, booking);
              tx.set(privateRef, privateData);
              for (final cellStart in cellStarts) {
                tx.set(busy.doc('$cellStart'), {
                  'bookingId': ref.id,
                  'cellStart': cellStart,
                  'holdUntil': expiresAt,
                });
              }
              // إشعار المقدم بالطلب الجديد
              NotificationsRepository.addToTx(
                tx,
                toUid: provider.id,
                bookingId: ref.id,
                type: NotificationType.newRequest,
                title: 'طلب حجز جديد',
                body:
                    'طلب من ${patient.firstName} لخدمة ${service.title} '
                    'يوم ${_when(startsAt)}.',
              );
            },
            timeout: _sendTimeout,
            maxAttempts: 1,
          )
          .timeout(_sendTimeout);
    } on TimeoutException {
      debugPrint('createBooking error: timeout');
      throw const BookingOfflineException();
    } on FirebaseException catch (e) {
      debugPrint('createBooking error: ${e.code}');
      if (e.code == 'permission-denied') throw const SlotTakenException();
      if (e.code == 'unavailable' || e.code == 'deadline-exceeded') {
        throw const BookingOfflineException();
      }
      rethrow;
    }
  }

  /// مهلة إرسال الحجز
  static const Duration _sendTimeout = Duration(seconds: 15);

  /// "السبت، 14 نوفمبر الساعة 5:00 م" لنص الإشعار (بلا "اليوم"/"غداً")
  static String _when(DateTime d) => '${arabicDate(d)} الساعة ${arabicTime(d)}';

  // ───────────────────────── الإلغاء ─────────────────────────
  /// هل يستطيع المريض إلغاء هذا الحجز الآن؟
  /// - معلّق: قبل انتهاء مهلته
  /// - مؤكد: حتى ساعتين قبل الموعد (بعدها عبر الدعم)
  static bool canCancel(Appointment a, [DateTime? now]) {
    final t = now ?? DateTime.now();
    switch (a.status) {
      case AppointmentStatus.pending:
        final exp = a.expiresAt;
        return exp != null && t.isBefore(exp);
      case AppointmentStatus.confirmed:
        return t.isBefore(a.startsAt.subtract(const Duration(hours: 2)));
      default:
        return false;
    }
  }

  /// يلغي الحجز: الحالة canceledByPatient فقط، وتُحذف أقفال خلاياه.
  /// معاملة بكتابات فقط، محاولة واحدة ومهلة 15 ثانية (مثل إنشاء الحجز)
  static Future<CancelResult> cancelBooking(Appointment a) async {
    if (!canCancel(a)) return CancelResult.notAllowed;
    if (a.providerId.isEmpty) return CancelResult.failed;

    final db = FirebaseFirestore.instance;
    final ref = db.collection('bookings').doc(a.id);
    final busy = db
        .collection('providers')
        .doc(a.providerId)
        .collection('busy');
    final minutes = a.durationMinutes > 0
        ? a.durationMinutes
        : a.service.visitMinutes;
    final cells = AvailabilityRepository.cellStartsFor(a.startsAt, minutes);

    try {
      await db
          .runTransaction<void>(
            (tx) async {
              tx.update(ref, {'status': 'canceledByPatient'});
              for (final c in cells) {
                tx.delete(busy.doc('$c'));
              }
              // إشعار المقدم بالإلغاء
              NotificationsRepository.addToTx(
                tx,
                toUid: a.providerId,
                bookingId: a.id,
                type: NotificationType.canceledByPatient,
                title: 'تم إلغاء حجز',
                body:
                    'أُلغي حجز ${PatientRepository.current.value.firstName} '
                    'لخدمة ${a.service.title} يوم ${_when(a.startsAt)}.',
              );
            },
            timeout: _sendTimeout,
            maxAttempts: 1,
          )
          .timeout(_sendTimeout);
      return CancelResult.ok;
    } on TimeoutException {
      debugPrint('cancelBooking error: timeout');
      return CancelResult.offline;
    } on FirebaseException catch (e) {
      debugPrint('cancelBooking error: ${e.code}');
      if (e.code == 'permission-denied') {
        _rebuild(); // تحديث القائمة
        return CancelResult.notAllowed;
      }
      if (e.code == 'unavailable' || e.code == 'deadline-exceeded') {
        return CancelResult.offline;
      }
      return CancelResult.failed;
    } catch (e) {
      debugPrint('cancelBooking error: $e');
      return CancelResult.failed;
    }
  }

  // ───────────────────────── تأكيد الزيارة أو البلاغ ─────────────────────────
  /// هل نافذة التأكيد مفتوحة؟ (بانتظار التأكيد ولم يمرّ موعد التأكيد التلقائي).
  /// إذا لم يصل وقت الخادم بعد (autoConfirmAt = null) نعتبرها مفتوحة
  static bool canRespond(Appointment a, [DateTime? now]) {
    if (a.status != AppointmentStatus.awaitingConfirmation) return false;
    final auto = a.autoConfirmAt;
    return auto == null || (now ?? DateTime.now()).isBefore(auto);
  }

  /// المريض أكّد أن الزيارة تمت: الحالة completed فقط
  static Future<VisitResult> confirmVisit(Appointment a) async {
    if (!canRespond(a)) return VisitResult.notAllowed;
    final ref = FirebaseFirestore.instance.collection('bookings').doc(a.id);
    return _runVisit('confirmVisit', ref, {'status': 'completed'});
  }

  /// المريض أبلغ أن الزيارة لم تتم: الحالة notDone مع السبب
  /// (قبل موعد التأكيد التلقائي فقط، ويراجعه فريق شفاء)
  static Future<VisitResult> reportVisitNotDone(
    Appointment a,
    String reason,
  ) async {
    // السبب إجباري، وحدّه في القواعد 200 حرف (بعد قص الفراغات)
    final r = reason.trim();
    if (r.isEmpty || r.runes.length > notDoneReasonMax) {
      return VisitResult.failed;
    }
    if (!canRespond(a)) return VisitResult.notAllowed;
    final ref = FirebaseFirestore.instance.collection('bookings').doc(a.id);
    return _runTx('reportVisitNotDone', (tx) async {
      tx.update(ref, {'status': 'notDone', 'notDoneReason': r});
      // إشعار المقدم بالبلاغ
      NotificationsRepository.addToTx(
        tx,
        toUid: a.providerId,
        bookingId: a.id,
        type: NotificationType.notDone,
        title: 'بلاغ: الزيارة لم تتم',
        body:
            'وصل بلاغ من ${PatientRepository.current.value.firstName} بأن '
            'زيارة ${a.service.title} يوم ${arabicDate(a.startsAt)} لم تتم، '
            'وسيراجعه فريق الدعم.',
      );
    }, attempts: 1);
  }

  /// أقصى طول لسبب «لم تتم» (نفس حد القواعد)
  static const int notDoneReasonMax = 200;

  /// تحديث واحد للحجز بمعاملة كتابات فقط، محاولة واحدة ومهلة 15 ثانية
  static Future<VisitResult> _runVisit(
    String label,
    DocumentReference<Map<String, dynamic>> ref,
    Map<String, dynamic> data,
  ) => _runTx(label, (tx) async => tx.update(ref, data), attempts: 1);

  /// معاملة بمهلة 15 ثانية، وتحويل الأخطاء إلى [VisitResult]
  static Future<VisitResult> _runTx(
    String label,
    Future<void> Function(Transaction tx) body, {
    required int attempts,
  }) async {
    try {
      await FirebaseFirestore.instance
          .runTransaction<void>(
            body,
            timeout: _sendTimeout,
            maxAttempts: attempts,
          )
          .timeout(_sendTimeout);
      return VisitResult.ok;
    } on TimeoutException {
      debugPrint('$label error: timeout');
      return VisitResult.offline;
    } on FirebaseException catch (e) {
      debugPrint('$label error: ${e.code}');
      if (e.code == 'permission-denied') {
        _rebuild(); // تحديث القائمة
        return VisitResult.notAllowed;
      }
      if (e.code == 'unavailable' || e.code == 'deadline-exceeded') {
        return VisitResult.offline;
      }
      return VisitResult.failed;
    } catch (e) {
      debugPrint('$label error: $e');
      return VisitResult.failed;
    }
  }

  // ───────────────────────── التقييم ─────────────────────────
  /// أقصى طول للتعليق (نفس حد القواعد)
  static const int commentMax = 500;

  /// هل يستطيع المريض تقييم هذه الزيارة أو تعديل تقييمه؟ (بأي وقت)
  /// الزيارة مكتملة أو بانتظار تأكيده: حوار التأكيد يقيّم مباشرة بعد
  /// «نعم، تمت الزيارة» وقد لا تكون الحالة الجديدة وصلت بعد، والقواعد
  /// تسمح بالحالتين (وبعد مرور الـ48 ساعة كذلك).
  /// ومستند المقدم موجود (إذا حذف حسابه تفشل مجاميع التقييم، فيختفي الزر)
  static bool canRate(Appointment a) =>
      (a.status == AppointmentStatus.completed ||
          a.status == AppointmentStatus.awaitingConfirmation) &&
      providerExists(a.providerId);

  /// يكتب التقييم في معاملة واحدة (كله أو لا شيء):
  /// 1) الحجز: الحالة completed مع rating و comment و ratedAt
  /// 2) مستند التقييم providers/{pid}/reviews/{bookingId}
  /// 3) مجاميع المقدم: ratingSum و ratingCount و ratingAverage و lastReviewId
  /// فيها قراءات (المجاميع الحالية)، لذلك نسمح بإعادة المحاولة عند التعارض
  static Future<VisitResult> rate(
    Appointment a,
    int rating,
    String comment,
  ) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    final c = comment.trim();
    if (uid == null || a.providerId.isEmpty) return VisitResult.failed;
    if (rating < 1 || rating > 5 || c.runes.length > commentMax) {
      return VisitResult.failed;
    }
    if (!canRate(a)) return VisitResult.notAllowed;

    // تعديل بدون أي تغيير: لا نرسل شيئًا (القواعد تطلب تغيّر النجوم أو التعليق)
    final oldComment = a.comment?.trim() ?? '';
    if (a.rating?.round() == rating && oldComment == c) return VisitResult.ok;

    final db = FirebaseFirestore.instance;
    final bookingRef = db.collection('bookings').doc(a.id);
    final providerRef = db.collection('providers').doc(a.providerId);
    final reviewRef = providerRef.collection('reviews').doc(a.id);

    var gone = false;
    final result = await _runTx('rate', (tx) async {
      final booking = await tx.get(bookingRef);
      final provider = await tx.get(providerRef);
      final review = await tx.get(reviewRef);

      final b = booking.data();
      if (b == null) throw StateError('booking not found');
      // حُذف المقدم بعد آخر فحص: لا نكتب شيئًا، ونخفي الزر بعد المعاملة
      final p = provider.data();
      gone = p == null;
      if (p == null) return;
      final old = review.data();

      // تقييم جديد يزيد العدد، وتعديل تقييم سابق يستبدل نجومه فقط
      final isNew = old == null;
      final oldRating = isNew ? 0 : ((old['rating'] as num?)?.toInt() ?? 0);
      final oldCount = (p['ratingCount'] as num?)?.toInt() ?? 0;
      final count = oldCount + (isNew ? 1 : 0);
      final sum = ((p['ratingSum'] as num?)?.toInt() ?? 0) - oldRating + rating;

      tx.update(bookingRef, {
        'status': 'completed',
        'rating': rating,
        // تعليق فارغ عند التعديل يمسح التعليق السابق
        if (c.isNotEmpty)
          'comment': c
        else if (b.containsKey('comment'))
          'comment': FieldValue.delete(),
        'ratedAt': FieldValue.serverTimestamp(),
      });
      tx.set(reviewRef, {
        'patientId': uid,
        'patientName': (b['patientFirstName'] as String?) ?? '',
        'rating': rating,
        if (c.isNotEmpty) 'comment': c,
        'createdAt': isNew ? FieldValue.serverTimestamp() : old['createdAt'],
        'updatedAt': FieldValue.serverTimestamp(),
      });
      tx.update(providerRef, {
        'ratingSum': sum,
        'ratingCount': count,
        'ratingAverage': sum / count,
        'lastReviewId': a.id,
      });
      // إشعار المقدم بأول تقييم فقط (التعديل لا يرسل، والقواعد تمنعه)
      if (isNew) {
        NotificationsRepository.addToTx(
          tx,
          toUid: a.providerId,
          bookingId: a.id,
          type: NotificationType.rating,
          title: 'تقييم جديد',
          body:
              'تقييم $rating من 5 من ${(b['patientFirstName'] as String?) ?? ''} '
              'لخدمة ${a.service.title}.',
        );
      }
    }, attempts: 3);

    if (result == VisitResult.ok && gone) {
      debugPrint('rate: provider ${a.providerId} gone'); // تشخيص
      _providerExists[a.providerId] = false;
      _rebuild();
      return VisitResult.notAllowed;
    }
    return result;
  }
}
