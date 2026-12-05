// lib/features/provider/services/provider_appointment_model.dart
// حجوزات مقدم الرعاية من bookings (استماع)، والقبول والرفض والإلغاء والإنهاء
import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import 'package:my_first_app/core/models/arabic_date.dart';
import 'package:my_first_app/core/models/visit_report.dart';
import 'package:my_first_app/core/services/notifications_repository.dart';
import 'package:my_first_app/features/patient/services/availability_repository.dart';
import 'package:my_first_app/features/patient/services/medical_record_repository.dart';
import 'package:my_first_app/features/provider/services/provider_profile_repository.dart';

// تقرير الزيارة صار مشتركاً في core، نعيد تصديره لملفات مقدم الرعاية
export 'package:my_first_app/core/models/visit_report.dart';

enum ProviderApptStatus {
  pending,
  confirmed,
  // حُفظ التقرير، وننتظر تأكيد المريض أن الزيارة تمت
  awaitingPatientConfirmation,
  completed,
  // أبلغ المريض أن الزيارة لم تتم، والبلاغ قيد مراجعة الدعم
  disputed,
  declined,
  canceledByPatient,
  // طلب معلّق تجاوز expiresAt دون رد (تُحسب في التطبيق ولا تُخزَّن)
  expired,
  canceledByProvider,
}

class MedItem {
  final String name;
  final String dose;
  const MedItem(this.name, this.dose);
}

/// السجل الطبي للمريض كما نسخه وقت الحجز (private/patient)
class PatientMedicalInfo {
  final String bloodType; // '' = غير مسجّل
  final int heightCm; // 0 = غير مسجّل
  final int weightKg; // 0 = غير مسجّل
  final List<String> allergies;
  final List<String> chronic;
  final List<MedItem> medications;
  final String emergencyName; // '' = لا توجد جهة اتصال
  final String emergencyPhone;

  const PatientMedicalInfo({
    required this.bloodType,
    required this.heightCm,
    required this.weightKg,
    required this.allergies,
    required this.chronic,
    required this.medications,
    required this.emergencyName,
    required this.emergencyPhone,
  });

  /// لا توجد أي معلومة مسجّلة
  bool get isEmpty =>
      bloodType.isEmpty &&
      heightCm == 0 &&
      weightKg == 0 &&
      allergies.isEmpty &&
      chronic.isEmpty &&
      medications.isEmpty &&
      emergencyName.isEmpty &&
      emergencyPhone.isEmpty;

  /// من خريطة السجل الطبي (نفس صيغة MedicalRecord.toMap عند المريض)
  factory PatientMedicalInfo.fromMap(Map<String, dynamic> map) {
    final r = MedicalRecord.fromMap(map);
    final e = r.emergencyContact;
    final relation = e?.relation.trim() ?? '';
    return PatientMedicalInfo(
      bloodType: r.bloodType?.trim() ?? '',
      heightCm: r.heightCm ?? 0,
      weightKg: r.weightKg ?? 0,
      allergies: r.allergies,
      chronic: r.chronicDiseases,
      medications: [
        for (final m in r.medications) MedItem(m.title, m.schedule),
      ],
      emergencyName: e == null
          ? ''
          : (relation.isEmpty ? e.name : '${e.name} · $relation'),
      emergencyPhone: e?.phone ?? '',
    );
  }
}

/// تنسيق تاريخ ووقت الموعد بالعربي
class ProviderApptFormat {
  ProviderApptFormat._();

  // DateTime.weekday: 1 = الاثنين ... 7 = الأحد
  static const _dayNames = <String>[
    'الاثنين',
    'الثلاثاء',
    'الأربعاء',
    'الخميس',
    'الجمعة',
    'السبت',
    'الأحد',
  ];
  static const _monthNames = <String>[
    'يناير',
    'فبراير',
    'مارس',
    'أبريل',
    'مايو',
    'يونيو',
    'يوليو',
    'أغسطس',
    'سبتمبر',
    'أكتوبر',
    'نوفمبر',
    'ديسمبر',
  ];

  /// "اليوم" / "أمس" / "غداً" / "السبت، 14 نوفمبر"
  static String date(DateTime d) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final diff = DateTime(d.year, d.month, d.day).difference(today).inDays;
    if (diff == 0) return 'اليوم';
    if (diff == -1) return 'أمس';
    if (diff == 1) return 'غداً';
    return '${_dayNames[d.weekday - 1]}، ${d.day} ${_monthNames[d.month - 1]}';
  }

  /// "5:00 م"
  static String time(DateTime d) {
    final h12 = d.hour % 12 == 0 ? 12 : d.hour % 12;
    final m = d.minute.toString().padLeft(2, '0');
    return '$h12:$m ${d.hour >= 12 ? 'م' : 'ص'}';
  }

  /// المهلة المتبقية: "ينتهي خلال 11 ساعة" / "ساعة ونصف" / "20 دقيقة"
  static String expires(int minutes) {
    if (minutes < 60) {
      final m = minutes < 1 ? 1 : minutes;
      final text = switch (m) {
        1 => 'دقيقة',
        2 => 'دقيقتين',
        <= 10 => '$m دقائق',
        _ => '$m دقيقة',
      };
      return 'ينتهي خلال $text';
    }
    final h = minutes ~/ 60;
    final half = minutes % 60 >= 30;
    final hours = switch (h) {
      1 => 'ساعة',
      2 => 'ساعتين',
      <= 10 => '$h ساعات',
      _ => '$h ساعة',
    };
    return 'ينتهي خلال $hours${half ? ' ونصف' : ''}';
  }

  /// "+970591234567" ← "+970 59 123 4567"
  static String phone(String e164) {
    final m = RegExp(r'^\+970(\d{2})(\d{3})(\d{4})$').firstMatch(e164);
    if (m == null) return e164;
    return '+970 ${m.group(1)} ${m.group(2)} ${m.group(3)}';
  }
}

class ProviderAppointment {
  final String id;
  final String patientId;
  final String patientName;
  final String gender; // '' = غير معروف أو مخفي
  final int age; // 0 = غير معروف أو مخفي
  final String service;

  /// بداية الموعد الحقيقية، ومدة الخدمة بالدقائق
  final DateTime startsAt;
  final int durationMinutes;

  final String place; // '' = مخفي
  final String address; // '' = مخفي
  final String notes;
  final int price;
  final String phone; // '' = مخفي
  final String expires;
  final int expiresInMinutes;
  final ProviderApptStatus status;
  final String declineReason;
  final String? disputeReason;

  /// null = بيانات المريض غير متاحة لهذه الحالة (أو فشلت القراءة)
  final PatientMedicalInfo? medical;
  final VisitReport? report;

  final String providerId;
  final DateTime? expiresAt;
  final DateTime? autoConfirmAt;
  final String? cancelReason;

  /// تاريخ ميلاد المريض من private/patient (null = غير معروف أو مخفي)
  final DateTime? birthDate;

  /// تقييم المريض للزيارة (null = لم يقيّم بعد)
  final int? rating;
  final String? comment;
  final DateTime? ratedAt;

  const ProviderAppointment({
    required this.id,
    required this.patientId,
    required this.patientName,
    required this.gender,
    required this.age,
    required this.service,
    required this.startsAt,
    required this.durationMinutes,
    required this.place,
    required this.address,
    required this.phone,
    required this.status,
    this.notes = '',
    this.price = 0,
    this.expires = '',
    this.expiresInMinutes = 0,
    this.declineReason = '',
    this.disputeReason,
    this.medical,
    this.report,
    this.providerId = '',
    this.expiresAt,
    this.autoConfirmAt,
    this.cancelReason,
    this.birthDate,
    this.rating,
    this.comment,
    this.ratedAt,
  });

  DateTime get endsAt => startsAt.add(Duration(minutes: durationMinutes));

  /// النصوص محسوبة من startsAt، فتبقى متطابقة معه دائماً
  String get date => ProviderApptFormat.date(startsAt);
  String get time => ProviderApptFormat.time(startsAt);

  ProviderAppointment copyWith({
    ProviderApptStatus? status,
    String? declineReason,
    String? disputeReason,
    VisitReport? report,
  }) {
    return ProviderAppointment(
      id: id,
      patientId: patientId,
      patientName: patientName,
      gender: gender,
      age: age,
      service: service,
      startsAt: startsAt,
      durationMinutes: durationMinutes,
      place: place,
      address: address,
      notes: notes,
      price: price,
      phone: phone,
      expires: expires,
      expiresInMinutes: expiresInMinutes,
      status: status ?? this.status,
      declineReason: declineReason ?? this.declineReason,
      disputeReason: disputeReason ?? this.disputeReason,
      medical: medical,
      report: report ?? this.report,
      providerId: providerId,
      expiresAt: expiresAt,
      autoConfirmAt: autoConfirmAt,
      cancelReason: cancelReason,
      birthDate: birthDate,
      rating: rating,
      comment: comment,
      ratedAt: ratedAt,
    );
  }
}

/// نتيجة القبول أو الرفض
enum ProviderActionResult {
  ok,
  // الطلب منتهٍ محليًا، فلم نرسل شيئًا
  expired,
  // القواعد رفضت: انتهت المهلة أو لم يعد الطلب متاحًا
  unavailable,
  // انقطاع أو انتهاء المهلة
  offline,
  failed,
  // إلغاء الحجز المؤكد: بدأ الموعد أو رفضت القواعد الكتابة
  cancelUnavailable,
  // إنهاء الزيارة: لم ينتهِ الموعد بعد أو رفضت القواعد الكتابة
  finishUnavailable,
}

/// بيانات المريض من bookings/{id}/private/patient
class _PatientPrivate {
  final String name;
  final String gender;
  final DateTime? birthDate;
  final String phone;
  final String place;
  final String address;
  final PatientMedicalInfo medical;

  const _PatientPrivate({
    required this.name,
    required this.gender,
    required this.birthDate,
    required this.phone,
    required this.place,
    required this.address,
    required this.medical,
  });

  factory _PatientPrivate.fromMap(Map<String, dynamic> d) {
    final b = d['birthDate'];
    final addr = d['address'] is Map
        ? Map<String, dynamic>.from(d['address'] as Map)
        : <String, dynamic>{};
    final details = (addr['details'] as String?)?.trim() ?? '';
    final landmark = (addr['landmark'] as String?)?.trim() ?? '';
    final med = d['medicalRecord'] is Map
        ? Map<String, dynamic>.from(d['medicalRecord'] as Map)
        : <String, dynamic>{};

    return _PatientPrivate(
      name: (d['name'] as String?) ?? '',
      gender: (d['gender'] as String?) ?? '',
      birthDate: b is String ? DateTime.tryParse(b) : null,
      phone: (d['phone'] as String?) ?? '',
      place: (addr['title'] as String?) ?? '',
      address: [details, landmark].where((s) => s.isNotEmpty).join('، '),
      medical: PatientMedicalInfo.fromMap(med),
    );
  }
}

/// حجوزات مقدم الرعاية الحالي من Firestore
class ProviderAppointmentRepository {
  ProviderAppointmentRepository._();

  static final ValueNotifier<List<ProviderAppointment>> appointments =
      ValueNotifier<List<ProviderAppointment>>(const []);

  static StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _sub;
  static Timer? _timer;

  /// آخر لقطة من Firestore، يُعاد حساب القائمة منها
  static List<QueryDocumentSnapshot<Map<String, dynamic>>> _lastDocs = const [];

  /// بيانات المريض لكل حجز: قراءة واحدة (null = فشلت القراءة)
  static final Map<String, _PatientPrivate?> _private = {};
  static final Set<String> _privateLoading = {};

  /// يزيد عند كل clear، حتى لا تكتب قراءة قديمة بعد الخروج
  static int _generation = 0;

  /// مهلة تأكيد المريض بعد إنهاء الزيارة، بعدها تُعرض مكتملة تلقائيًا
  static const Duration confirmWindow = Duration(hours: 48);

  /// مهلة القبول والرفض
  static const Duration _sendTimeout = Duration(seconds: 15);

  // ───────────────────────── الاستماع ─────────────────────────
  /// يبدأ الاستماع لحجوزات المقدم (بعد تحميل بياناته)
  static Future<void> start() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;
    await stop();

    // شرط واحد فقط وبدون orderBy (حتى لا نحتاج فهرسًا مركّبًا)، والترتيب في الكود
    _sub = FirebaseFirestore.instance
        .collection('bookings')
        .where('providerId', isEqualTo: uid)
        .snapshots()
        .listen((snap) {
          _lastDocs = snap.docs;
          _rebuild();
        }, onError: (e) => debugPrint('provider bookings listen error: $e'));

    // المعلّق يصبح "منتهي" والعدّ التنازلي يتحدّث دون انتظار الخادم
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
  static Future<void> clear() async {
    await stop();
    _generation++;
    _lastDocs = const [];
    _private.clear();
    _privateLoading.clear();
    appointments.value = const [];
  }

  // ───────────────────────── التحويل ─────────────────────────
  static const Map<String, ProviderApptStatus> _statuses = {
    'pending': ProviderApptStatus.pending,
    'confirmed': ProviderApptStatus.confirmed,
    'awaitingConfirmation': ProviderApptStatus.awaitingPatientConfirmation,
    'completed': ProviderApptStatus.completed,
    'notDone': ProviderApptStatus.disputed,
    'declined': ProviderApptStatus.declined,
    'canceledByPatient': ProviderApptStatus.canceledByPatient,
    'canceledByProvider': ProviderApptStatus.canceledByProvider,
  };

  /// الحالات التي تسمح القواعد فيها بقراءة بيانات المريض
  /// (pending هنا يعني غير منتهٍ، لأن المنتهي صار expired)
  static const Set<ProviderApptStatus> _patientVisible = {
    ProviderApptStatus.pending,
    ProviderApptStatus.confirmed,
    ProviderApptStatus.awaitingPatientConfirmation,
    ProviderApptStatus.completed,
    ProviderApptStatus.disputed,
  };

  static DateTime? _date(Object? v) => v is Timestamp ? v.toDate() : null;

  static int _age(DateTime? birth, DateTime now) {
    if (birth == null) return 0;
    var age = now.year - birth.year;
    if (now.month < birth.month ||
        (now.month == birth.month && now.day < birth.day)) {
      age--;
    }
    return age < 0 ? 0 : age;
  }

  /// موعد التأكيد التلقائي: doneAt + 48 ساعة (null قبل وصول وقت الخادم)
  static DateTime? _autoConfirmAt(Map<String, dynamic> d) =>
      _date(d['autoConfirmAt']) ?? _date(d['doneAt'])?.add(confirmWindow);

  /// الحالة كما تُعرض الآن (تُحسب ولا تُخزَّن):
  /// - المعلّق الذي تجاوز expiresAt ← منتهي
  /// - بانتظار التأكيد وتجاوز موعد التأكيد التلقائي ← مكتمل
  static ProviderApptStatus? _statusOf(Map<String, dynamic> d, DateTime now) {
    final status = _statuses[d['status']];
    final expiresAt = _date(d['expiresAt']);
    if (status == ProviderApptStatus.pending &&
        expiresAt != null &&
        now.isAfter(expiresAt)) {
      return ProviderApptStatus.expired;
    }
    final autoAt = _autoConfirmAt(d);
    if (status == ProviderApptStatus.awaitingPatientConfirmation &&
        autoAt != null &&
        !now.isBefore(autoAt)) {
      return ProviderApptStatus.completed;
    }
    return status;
  }

  static ProviderAppointment? _fromDoc(
    String id,
    Map<String, dynamic> d,
    DateTime now,
  ) {
    final status = _statusOf(d, now);
    final startsAt = _date(d['startsAt']);
    if (status == null || startsAt == null) {
      debugPrint('provider booking $id skipped: status=${d['status']}');
      return null;
    }

    final expiresAt = _date(d['expiresAt']);
    var left = 0;
    if (status == ProviderApptStatus.pending && expiresAt != null) {
      left = (expiresAt.difference(now).inSeconds + 59) ~/ 60;
    }

    // بيانات المريض فقط في الحالات المسموحة، وإلا الاسم الأول فقط
    final p = _patientVisible.contains(status) ? _private[id] : null;
    final firstName = (d['patientFirstName'] as String?) ?? '';
    final category = (d['categoryTitle'] as String?) ?? '';
    final serviceName = (d['serviceName'] as String?) ?? '';
    final declineReason = d['declineReason'];
    final cancelReason = d['cancelReason'];
    final notDoneReason = d['notDoneReason'];

    return ProviderAppointment(
      id: id,
      patientId: (d['patientId'] as String?) ?? '',
      patientName: p != null && p.name.trim().isNotEmpty ? p.name : firstName,
      gender: p?.gender ?? '',
      age: _age(p?.birthDate, now),
      service: category.isEmpty ? serviceName : '$category · $serviceName',
      startsAt: startsAt,
      durationMinutes: d['durationMinutes'] is num
          ? (d['durationMinutes'] as num).toInt()
          : 30,
      place: p?.place ?? '',
      address: p?.address ?? '',
      notes: (d['notes'] as String?) ?? '',
      price: d['price'] is num ? (d['price'] as num).toInt() : 0,
      phone: p == null ? '' : ProviderApptFormat.phone(p.phone),
      expires: left > 0 ? ProviderApptFormat.expires(left) : '',
      expiresInMinutes: left,
      status: status,
      declineReason: declineReason is String ? declineReason : '',
      // سبب بلاغ المريض أن الزيارة لم تتم
      disputeReason: notDoneReason is String ? notDoneReason : null,
      birthDate: p?.birthDate,
      medical: p?.medical,
      report: VisitReport.fromMap(d['report']),
      providerId: (d['providerId'] as String?) ?? '',
      expiresAt: expiresAt,
      autoConfirmAt: _autoConfirmAt(d),
      cancelReason: cancelReason is String ? cancelReason : null,
      rating: d['rating'] is num ? (d['rating'] as num).toInt() : null,
      comment: d['comment'] is String ? d['comment'] as String : null,
      ratedAt: _date(d['ratedAt']),
    );
  }

  /// حجوزات المقدم من الخادم مباشرة (لحذف الحساب، لا من الكاش).
  /// يرمي عند الانقطاع أو انتهاء المهلة
  static Future<List<ProviderAppointment>> fetchFromServer(String uid) async {
    final snap = await FirebaseFirestore.instance
        .collection('bookings')
        .where('providerId', isEqualTo: uid)
        .get(const GetOptions(source: Source.server))
        .timeout(_sendTimeout);
    final now = DateTime.now();
    return snap.docs
        .map((d) => _fromDoc(d.id, d.data(), now))
        .whereType<ProviderAppointment>()
        .toList();
  }

  /// يعيد بناء القائمة من آخر لقطة
  static void _rebuild() {
    final now = DateTime.now();
    final list = <ProviderAppointment>[];
    for (final doc in _lastDocs) {
      final a = _fromDoc(doc.id, doc.data(), now);
      if (a != null) list.add(a);
    }
    list.sort((a, b) => a.startsAt.compareTo(b.startsAt));
    appointments.value = list;
    _loadMissingPatients(now);
  }

  /// يقرأ بيانات المريض للحجوزات المسموحة التي لم تُقرأ بعد (مرة لكل حجز)
  static void _loadMissingPatients(DateTime now) {
    final gen = _generation;
    for (final doc in _lastDocs) {
      final id = doc.id;
      final status = _statusOf(doc.data(), now);
      if (!_patientVisible.contains(status)) continue;
      if (_private.containsKey(id) || !_privateLoading.add(id)) continue;

      doc.reference
          .collection('private')
          .doc('patient')
          .get()
          .then((s) {
            if (gen != _generation) return;
            final data = s.data();
            _private[id] = data == null ? null : _PatientPrivate.fromMap(data);
            _rebuild();
          })
          .catchError((Object e) {
            debugPrint('provider booking patient error ($id): $e');
            // نعرض الاسم الأول فقط، ولا نكرر القراءة
            if (gen == _generation) _private[id] = null;
          })
          .whenComplete(() => _privateLoading.remove(id));
    }
  }

  // ───────────────────────── أرقام من الحجوزات ─────────────────────────
  /// زيارات اليوم: المؤكدة والمنتهية (بانتظار التأكيد أو مكتملة) التي موعدها اليوم
  static int get visitsToday {
    final now = DateTime.now();
    return appointments.value.where((a) {
      final s = a.startsAt;
      return s.year == now.year &&
          s.month == now.month &&
          s.day == now.day &&
          (a.status == ProviderApptStatus.confirmed ||
              a.status == ProviderApptStatus.awaitingPatientConfirmation ||
              a.status == ProviderApptStatus.completed);
    }).length;
  }

  /// الزيارات المكتملة (ومنها المكتملة تلقائيًا بعد 48 ساعة)
  static int get completedVisits => appointments.value
      .where((a) => a.status == ProviderApptStatus.completed)
      .length;

  /// عدد المرضى: من لهم زيارة مكتملة (نفس قائمة شاشة "مرضاي")
  static int get patientsCount => {
    for (final a in appointments.value)
      if (a.status == ProviderApptStatus.completed) a.patientId,
  }.length;

  static ProviderAppointment? byId(String id) {
    for (final a in appointments.value) {
      if (a.id == id) return a;
    }
    return null;
  }

  // ───────────────────────── القبول والرفض ─────────────────────────
  /// مراجع خلايا القفل لهذا الحجز (نفس حساب الخلايا عند الحجز)
  static List<DocumentReference<Map<String, dynamic>>> _cellRefs(
    ProviderAppointment a,
  ) {
    final busy = FirebaseFirestore.instance
        .collection('providers')
        .doc(a.providerId)
        .collection('busy');
    return [
      for (final c in AvailabilityRepository.cellStartsFor(
        a.startsAt,
        a.durationMinutes,
      ))
        busy.doc('$c'),
    ];
  }

  /// معاملة بكتابات فقط، محاولة واحدة ومهلة 15 ثانية (مثل إنشاء الحجز)
  static Future<ProviderActionResult> _run(
    String label,
    void Function(Transaction tx) writes,
  ) async {
    try {
      await FirebaseFirestore.instance
          .runTransaction<void>(
            (tx) async => writes(tx),
            timeout: _sendTimeout,
            maxAttempts: 1,
          )
          .timeout(_sendTimeout);
      return ProviderActionResult.ok;
    } on TimeoutException {
      debugPrint('$label error: timeout');
      return ProviderActionResult.offline;
    } on FirebaseException catch (e) {
      debugPrint('$label error: ${e.code}');
      if (e.code == 'permission-denied') {
        _rebuild(); // تحديث القائمة
        return ProviderActionResult.unavailable;
      }
      if (e.code == 'unavailable' || e.code == 'deadline-exceeded') {
        return ProviderActionResult.offline;
      }
      return ProviderActionResult.failed;
    } catch (e) {
      debugPrint('$label error: $e');
      return ProviderActionResult.failed;
    }
  }

  // ───────────────────────── إشعار المريض ─────────────────────────
  /// "السبت، 14 نوفمبر الساعة 5:00 م" (بلا "اليوم"/"غداً" لأن النص يُخزَّن)
  static String _when(DateTime d) => '${arabicDate(d)} الساعة ${arabicTime(d)}';

  /// " مع <اسم المقدم>" إن كان الاسم محمّلًا
  static String _withMe() {
    final name = ProviderProfileRepository.name.trim();
    return name.isEmpty ? '' : ' مع $name';
  }

  /// إشعار للمريض داخل معاملة الحدث نفسها
  static void _notifyPatient(
    Transaction tx,
    ProviderAppointment a,
    String type,
    String title,
    String body,
  ) => NotificationsRepository.addToTx(
    tx,
    toUid: a.patientId,
    bookingId: a.id,
    type: type,
    title: title,
    body: body,
  );

  /// الطلب ما زال معلّقًا وغير منتهٍ؟
  static bool _stillPending(ProviderAppointment a) {
    final exp = a.expiresAt;
    return a.status == ProviderApptStatus.pending &&
        (exp == null || DateTime.now().isBefore(exp));
  }

  /// قبول: الحالة confirmed، والأقفال تصبح ثابتة (holdUntil = null)
  static Future<ProviderActionResult> accept(String id) async {
    final a = byId(id);
    if (a == null) return ProviderActionResult.failed;
    if (!_stillPending(a)) return ProviderActionResult.expired;

    final ref = FirebaseFirestore.instance.collection('bookings').doc(id);
    final cells = _cellRefs(a);
    return _run('accept', (tx) {
      tx.update(ref, {'status': 'confirmed'});
      for (final c in cells) {
        tx.update(c, {'holdUntil': null});
      }
      _notifyPatient(
        tx,
        a,
        NotificationType.accepted,
        'تم قبول طلبك',
        'تم قبول طلبك لخدمة ${a.service}${_withMe()} يوم ${_when(a.startsAt)}.',
      );
    });
  }

  /// رفض: الحالة declined مع السبب (إن وُجد)، وتُحذف الأقفال
  static Future<ProviderActionResult> decline(String id, String reason) async {
    final a = byId(id);
    if (a == null) return ProviderActionResult.failed;
    return declineAppointment(a, reason);
  }

  /// نفس الرفض لكن بحجز جاهز (يُستخدم عند حذف الحساب لحجوزات مقروءة من الخادم)
  static Future<ProviderActionResult> declineAppointment(
    ProviderAppointment a,
    String reason,
  ) async {
    if (!_stillPending(a)) return ProviderActionResult.expired;

    final ref = FirebaseFirestore.instance.collection('bookings').doc(a.id);
    final cells = _cellRefs(a);
    final r = reason.trim();
    return _run('decline', (tx) {
      tx.update(ref, {
        'status': 'declined',
        if (r.isNotEmpty) 'declineReason': r,
      });
      for (final c in cells) {
        tx.delete(c);
      }
      _notifyPatient(
        tx,
        a,
        NotificationType.declined,
        'تعذّر قبول طلبك',
        'تعذّر قبول طلبك لخدمة ${a.service}${_withMe()} '
            'يوم ${_when(a.startsAt)}.'
            '${r.isEmpty ? '' : ' السبب: $r.'} '
            'يمكنك اختيار مقدم رعاية آخر.',
      );
    });
  }

  // ───────────────────────── إلغاء مقدم الرعاية ─────────────────────────
  /// يمكن إلغاء الحجز المؤكد فقط، وقبل بداية الموعد
  static bool canCancel(ProviderAppointment a, [DateTime? now]) =>
      a.status == ProviderApptStatus.confirmed &&
      (now ?? DateTime.now()).isBefore(a.startsAt);

  /// إلغاء: الحالة canceledByProvider مع السبب، وتُحذف الأقفال
  static Future<ProviderActionResult> cancelByProvider(
    String id,
    String reason,
  ) async {
    final a = byId(id);
    final r = reason.trim();
    if (a == null || r.isEmpty) return ProviderActionResult.failed;
    if (!canCancel(a)) return ProviderActionResult.cancelUnavailable;

    final ref = FirebaseFirestore.instance.collection('bookings').doc(id);
    final cells = _cellRefs(a);
    final result = await _run('cancelByProvider', (tx) {
      tx.update(ref, {'status': 'canceledByProvider', 'cancelReason': r});
      for (final c in cells) {
        tx.delete(c);
      }
      _notifyPatient(
        tx,
        a,
        NotificationType.canceledByProvider,
        'تم إلغاء حجزك',
        'أُلغي حجزك لخدمة ${a.service}${_withMe()} '
            'يوم ${_when(a.startsAt)}. السبب: $r.',
      );
    });
    // رفض القواعد هنا له رسالة خاصة بالإلغاء
    return result == ProviderActionResult.unavailable
        ? ProviderActionResult.cancelUnavailable
        : result;
  }

  /// عنوان ونص رسالة الخطأ لنتيجة القبول/الرفض/الإلغاء (null عند النجاح)
  static (String, String)? errorMessage(ProviderActionResult r) {
    return switch (r) {
      ProviderActionResult.ok => null,
      ProviderActionResult.expired => ('انتهت المهلة', 'انتهت مهلة هذا الطلب'),
      ProviderActionResult.unavailable => (
        'الطلب غير متاح',
        'انتهت مهلة هذا الطلب أو لم يعد متاحًا',
      ),
      ProviderActionResult.offline => (
        'لا يوجد اتصال',
        'يُرجى التأكد من الاتصال بالإنترنت ثم المحاولة مرة أخرى.',
      ),
      ProviderActionResult.failed => (
        'تعذّر التنفيذ',
        'تعذّر تنفيذ الطلب، يُرجى المحاولة مرة أخرى.',
      ),
      ProviderActionResult.cancelUnavailable => (
        'تعذّر إلغاء الحجز',
        'لم يعد بالإمكان إلغاء هذا الحجز. يُرجى المحاولة مرة أخرى أو التواصل مع الدعم.',
      ),
      ProviderActionResult.finishUnavailable => (
        'تعذّر حفظ التقرير',
        'لم يعد بالإمكان إنهاء هذه الزيارة من التطبيق. يُرجى التواصل مع الدعم.',
      ),
    };
  }

  // ───────────────────────── إنهاء الزيارة ─────────────────────────
  /// يمكن إنهاء الحجز المؤكد فقط، وبعد انتهاء موعده
  static bool canFinish(ProviderAppointment a, [DateTime? now]) =>
      a.status == ProviderApptStatus.confirmed &&
      !(now ?? DateTime.now()).isBefore(a.endsAt);

  /// إنهاء الزيارة: الحالة awaitingConfirmation مع التقرير ووقت الإنهاء.
  /// موعد التأكيد التلقائي لا يُخزَّن، يُحسب في التطبيق (doneAt + 48 ساعة)
  static Future<ProviderActionResult> finishVisit(
    String id,
    VisitReport report,
  ) async {
    final a = byId(id);
    if (a == null) return ProviderActionResult.failed;
    if (!canFinish(a)) return ProviderActionResult.finishUnavailable;

    final ref = FirebaseFirestore.instance.collection('bookings').doc(id);
    final result = await _run('finishVisit', (tx) {
      tx.update(ref, {
        'status': 'awaitingConfirmation',
        'doneAt': FieldValue.serverTimestamp(),
        'report': report.toMap(),
      });
      _notifyPatient(
        tx,
        a,
        NotificationType.reportReady,
        'تقرير الزيارة جاهز',
        'تقرير زيارة ${a.service}${_withMe()} جاهز. '
            'يُرجى تأكيد إتمام الزيارة أو الإبلاغ إذا لم تتم.',
      );
    });
    // رفض القواعد هنا له رسالة خاصة بالإنهاء
    return result == ProviderActionResult.unavailable
        ? ProviderActionResult.finishUnavailable
        : result;
  }
}
