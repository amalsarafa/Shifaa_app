// lib/features/patient/services/availability_repository.dart
import 'package:cloud_firestore/cloud_firestore.dart'
    show FirebaseFirestore, Timestamp;

import 'package:my_first_app/features/patient/services/providers_repository.dart';

class TimeSlot {
  final String time; // بداية الفترة "HH:mm" مثل "09:00"
  final String endTime; // نهاية الفترة "HH:mm" مثل "09:30"
  final bool isBooked;

  const TimeSlot(this.time, this.endTime, {this.isBooked = false});
}

/// فترة عمل بالدقائق من منتصف الليل: مثلاً 9:00 → 11:00 = (540, 660)
class WorkPeriod {
  final int from;
  final int to;

  const WorkPeriod(this.from, this.to);
}

/// الأوقات المتاحة للحجز من أوقات عمل المقدم الحقيقية (workDays)
/// والخلايا المشغولة في providers/{id}/busy
class AvailabilityRepository {
  AvailabilityRepository._();

  /// وقت التنقل بين الزيارات. يُحجز مع كل فترة ولا يظهر للمريض
  static const int travelMinutes = 15;

  /// أقل مدة بين الآن وبداية الموعد
  static const int _minHoursAhead = 2;

  /// طول الخلية بالدقائق، والمواعيد تبدأ على الساعة أو نصفها
  static const int cellMinutes = 30;

  /// أقصى عدد خلايا للحجز الواحد
  static const int _maxCells = 3;

  /// حدود مدة الخدمة بالدقائق
  static const int _minServiceMinutes = 15;
  static const int _maxServiceMinutes = 60;

  static String _fmt(int minutes) {
    final h = (minutes ~/ 60).toString().padLeft(2, '0');
    final m = (minutes % 60).toString().padLeft(2, '0');
    return '$h:$m';
  }

  /// "HH:mm" ← دقائق من منتصف الليل، أو null إن كان النص غير صالح
  static int? _parseHHmm(Object? v) {
    if (v is! String) return null;
    final m = RegExp(r'^(\d{1,2}):(\d{2})$').firstMatch(v.trim());
    if (m == null) return null;
    final h = int.parse(m.group(1)!);
    final min = int.parse(m.group(2)!);
    if (h > 23 || min > 59) return null;
    return h * 60 + min;
  }

  /// فترات العمل في هذا اليوم. يوم غير مفعّل أو بلا فترات ← لا أوقات
  static List<WorkPeriod> _workPeriods(List workDays, int weekday) {
    for (final raw in workDays) {
      if (raw is! Map) continue;
      final w = raw['weekday'];
      // weekday بنفس ترقيم DateTime: 1 = الاثنين ... 7 = الأحد
      if (w is! num || w.toInt() != weekday) continue;
      if (raw['enabled'] != true) return const [];

      final periods = raw['periods'];
      if (periods is! List) return const [];
      final result = <WorkPeriod>[];
      for (final p in periods) {
        if (p is! Map) continue;
        final from = _parseHHmm(p['from']);
        final to = _parseHHmm(p['to']);
        if (from == null || to == null || to <= from) continue;
        result.add(WorkPeriod(from, to));
      }
      return result;
    }
    return const [];
  }

  /// هل الخلية مشغولة؟ holdUntil == null ← حجز ثابت.
  /// holdUntil بعد الآن ← حجز مؤقت ساري. مضى وقته ← الخلية فارغة
  static bool _isHeld(Object? holdUntil, DateTime now) {
    if (holdUntil == null) return true;
    DateTime? until;
    if (holdUntil is Timestamp) {
      until = holdUntil.toDate();
    } else if (holdUntil is num) {
      until = DateTime.fromMillisecondsSinceEpoch(holdUntil.toInt());
    }
    // نوع غير معروف: نعتبرها مشغولة احتياطًا
    if (until == null) return true;
    return until.isAfter(now);
  }

  /// بدايات الخلايا المشغولة (بالميلي ثانية) ضمن [from, to)
  static Future<Set<int>> _busyCells(
    String providerId,
    DateTime from,
    DateTime to,
    DateTime now,
  ) async {
    // شرط واحد فقط على cellStart، وحد النافذة الأعلى يُفلتر في الكود
    final snap = await FirebaseFirestore.instance
        .collection('providers')
        .doc(providerId)
        .collection('busy')
        .where('cellStart', isGreaterThanOrEqualTo: from.millisecondsSinceEpoch)
        .get();

    final end = to.millisecondsSinceEpoch;
    final result = <int>{};
    for (final doc in snap.docs) {
      final d = doc.data();
      // معرّف الخلية = cellStart بالميلي ثانية كنص
      final c = d['cellStart'];
      final start = c is num ? c.toInt() : int.tryParse(doc.id);
      if (start == null || start >= end) continue;
      if (_isHeld(d['holdUntil'], now)) result.add(start);
    }
    return result;
  }

  /// عدد الخلايا التي تغطيها كتلة الحجز (الخدمة + التنقل)، والحد 3.
  /// يستخدمه حساب الأوقات وكتابة الأقفال عند الحجز
  static int cellsFor(int serviceMinutes) =>
      ((serviceMinutes + travelMinutes) / cellMinutes).ceil().clamp(
        1,
        _maxCells,
      );

  /// بدايات خلايا القفل بالميلي ثانية لحجز يبدأ عند [start].
  /// مشتركة بين الحجز والقبول والرفض والإلغاء حتى تتطابق المعرّفات دائمًا
  static List<int> cellStartsFor(DateTime start, int serviceMinutes) => [
    for (var i = 0; i < cellsFor(serviceMinutes); i++)
      DateTime(
        start.year,
        start.month,
        start.day,
        start.hour,
        start.minute + i * cellMinutes,
      ).millisecondsSinceEpoch,
  ];

  /// الفترات المتاحة لكل يوم من [days].
  /// - البدايات كل 30 دقيقة ضمن فترات العمل، والخدمة (بدون التنقل) تنتهي داخل الفترة
  /// - كتلة الحجز = مدة الخدمة + 15 دقيقة تنقّل، وتغطي خلايا من 30 دقيقة
  /// - الفترة محجوزة إذا كانت أي خلية من خلاياها مشغولة
  /// يرمي الخطأ عند فشل القراءة من Firestore
  static Future<Map<DateTime, List<TimeSlot>>> slotsFor({
    required String providerKey,
    required List<DateTime> days,
    required int minutes,
    DateTime? now,
  }) async {
    final result = {for (final d in days) d: <TimeSlot>[]};
    if (days.isEmpty) return result;

    final workDays = await ProvidersRepository.workDaysOf(providerKey);
    if (workDays == null) return result;

    final current = now ?? DateTime.now();
    final earliest = current.add(const Duration(hours: _minHoursAhead));

    final first = days.first;
    final last = days.last;
    final busy = await _busyCells(
      providerKey,
      DateTime(first.year, first.month, first.day),
      DateTime(last.year, last.month, last.day + 1),
      current,
    );

    // 🔥 كل الخدمات الحالية بين 15 و45 دقيقة. أي خدمة جديدة أطول من 60
    // تحتاج قرارًا قبل إضافتها (الحد الأقصى 3 خلايا)
    final service = minutes.clamp(_minServiceMinutes, _maxServiceMinutes);
    final cells = cellsFor(service);

    for (final d in days) {
      final list = result[d]!;
      for (final p in _workPeriods(workDays, d.weekday)) {
        // أول بداية على الساعة أو نصفها داخل الفترة
        var s = (p.from + cellMinutes - 1) ~/ cellMinutes * cellMinutes;
        for (; s + service <= p.to; s += cellMinutes) {
          final start = DateTime(d.year, d.month, d.day, 0, s);
          if (start.isBefore(earliest)) continue; // وقت مضى أو قريب جداً

          var booked = false;
          for (var i = 0; i < cells; i++) {
            final cell = DateTime(
              d.year,
              d.month,
              d.day,
              0,
              s + i * cellMinutes,
            );
            if (busy.contains(cell.millisecondsSinceEpoch)) {
              booked = true;
              break;
            }
          }
          list.add(TimeSlot(_fmt(s), _fmt(s + service), isBooked: booked));
        }
      }
    }
    return result;
  }
}
