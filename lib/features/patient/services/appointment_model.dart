import 'package:my_first_app/core/models/visit_report.dart';
import 'package:my_first_app/features/patient/services/address_model.dart';
import 'package:my_first_app/features/patient/services/service_models.dart';

enum AppointmentStatus {
  pending,
  confirmed,
  // أنهى مقدم الرعاية الزيارة، وننتظر تأكيد المريض
  awaitingConfirmation,
  completed,
  // أبلغ المريض أن الزيارة لم تتم، وهي قيد مراجعة فريق الدعم
  notDone,
  canceled,
  rejected,
  // طلب معلّق تجاوز expiresAt دون رد (تُحسب في التطبيق ولا تُخزَّن)
  expired,
  canceledByProvider,
}

class Appointment {
  final String id;
  final CareProvider provider;
  final ServiceItem service;
  final String categoryTitle;
  final DateTime date;
  final String time; // "HH:mm"
  final Address address;
  final String notes;
  final AppointmentStatus status;
  final double? rating;
  final String? comment;

  /// سبب البلاغ عندما يقول المريض إن الزيارة لم تتم
  final String? notDoneReason;

  /// تقرير مقدم الرعاية بعد الزيارة (null = لم يُكتب تقرير)
  final VisitReport? report;

  /// معرّف مقدم الرعاية في Firestore
  final String providerId;

  /// آخر موعد لرد المقدم على الطلب المعلّق
  final DateTime? expiresAt;

  /// موعد التأكيد التلقائي للزيارة (يكتبه المقدم لاحقًا)
  final DateTime? autoConfirmAt;

  /// سبب إلغاء مقدم الرعاية (إن ألغى)
  final String? cancelReason;

  /// مدة الخدمة المحفوظة في الحجز (0 = غير معروفة، نأخذها من الخدمة)
  final int durationMinutes;

  const Appointment({
    required this.id,
    required this.provider,
    required this.service,
    required this.categoryTitle,
    required this.date,
    required this.time,
    required this.address,
    this.notes = '',
    required this.status,
    this.rating,
    this.comment,
    this.notDoneReason,
    this.report,
    this.providerId = '',
    this.expiresAt,
    this.autoConfirmAt,
    this.cancelReason,
    this.durationMinutes = 0,
  });

  /// التاريخ مع الوقت، نستخدمه للترتيب
  DateTime get startsAt {
    final h = int.parse(time.substring(0, 2));
    final m = int.parse(time.substring(3));
    return DateTime(date.year, date.month, date.day, h, m);
  }

  Appointment copyWith({
    AppointmentStatus? status,
    double? rating,
    String? comment,
    String? notDoneReason,
    VisitReport? report,
    Address? address,
  }) {
    return Appointment(
      id: id,
      provider: provider,
      service: service,
      categoryTitle: categoryTitle,
      date: date,
      time: time,
      address: address ?? this.address,
      notes: notes,
      status: status ?? this.status,
      rating: rating ?? this.rating,
      comment: comment ?? this.comment,
      notDoneReason: notDoneReason ?? this.notDoneReason,
      report: report ?? this.report,
      providerId: providerId,
      expiresAt: expiresAt,
      autoConfirmAt: autoConfirmAt,
      cancelReason: cancelReason,
      durationMinutes: durationMinutes,
    );
  }
}