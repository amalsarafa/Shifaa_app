// lib/core/models/arabic_date.dart
// تاريخ ووقت بالعربي بلا كلمات نسبية ("اليوم"/"غداً")،
// لنصوص تُخزَّن وتُقرأ لاحقًا مثل الإشعارات

// DateTime.weekday: 1 = الاثنين ... 7 = الأحد
const _dayNames = <String>[
  'الاثنين',
  'الثلاثاء',
  'الأربعاء',
  'الخميس',
  'الجمعة',
  'السبت',
  'الأحد',
];

const _monthNames = <String>[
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

/// "السبت، 14 نوفمبر"
String arabicDate(DateTime d) =>
    '${_dayNames[d.weekday - 1]}، ${d.day} ${_monthNames[d.month - 1]}';

/// "5:00 م"
String arabicTime(DateTime d) {
  final h12 = d.hour % 12 == 0 ? 12 : d.hour % 12;
  final m = d.minute.toString().padLeft(2, '0');
  return '$h12:$m ${d.hour >= 12 ? 'م' : 'ص'}';
}

/// عنوان قسم حسب اليوم: "اليوم" / "أمس" / "السبت، 14 نوفمبر"
String arabicDayLabel(DateTime d, [DateTime? now]) {
  final n = now ?? DateTime.now();
  final today = DateTime(n.year, n.month, n.day);
  final diff = today.difference(DateTime(d.year, d.month, d.day)).inDays;
  if (diff == 0) return 'اليوم';
  if (diff == 1) return 'أمس';
  return arabicDate(d);
}
