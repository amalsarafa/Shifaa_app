// lib/core/models/visit_report.dart

/// تقرير الزيارة: يكتبه مقدم الرعاية، ويقرؤه الطرفان
class VisitReport {
  final String summary;
  final List<String> procedures;
  final String bloodPressure;
  final String sugar;
  final String temperature;
  final String pulse;
  final String recommendations;
  final bool followUp;
  final bool cashReceived;
  final String writtenAt;

  const VisitReport({
    required this.summary,
    this.procedures = const [],
    this.bloodPressure = '',
    this.sugar = '',
    this.temperature = '',
    this.pulse = '',
    this.recommendations = '',
    this.followUp = false,
    this.cashReceived = true,
    this.writtenAt = '',
  });

  /// الحقل report في مستند الحجز (writtenAt لا يُخزَّن: وقت الإنهاء هو doneAt)
  Map<String, dynamic> toMap() => {
    'summary': summary,
    'procedures': procedures,
    'bloodPressure': bloodPressure,
    'sugar': sugar,
    'temperature': temperature,
    'pulse': pulse,
    'recommendations': recommendations,
    'followUp': followUp,
    'cashReceived': cashReceived,
  };

  /// من الحقل report في مستند الحجز (null إذا لم يكن خريطة)
  static VisitReport? fromMap(Object? value) {
    if (value is! Map) return null;
    final m = Map<String, dynamic>.from(value);
    String text(String key) => (m[key] as String?) ?? '';
    final procedures = m['procedures'];

    return VisitReport(
      summary: text('summary'),
      procedures: procedures is List
          ? procedures.whereType<String>().toList()
          : const [],
      bloodPressure: text('bloodPressure'),
      sugar: text('sugar'),
      temperature: text('temperature'),
      pulse: text('pulse'),
      recommendations: text('recommendations'),
      followUp: m['followUp'] == true,
      cashReceived: m['cashReceived'] != false,
    );
  }
}
