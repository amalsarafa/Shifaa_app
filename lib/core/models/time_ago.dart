// lib/core/models/time_ago.dart

/// منذ متى بالعربي، للتقييمات: "اليوم" / "أمس" / "قبل 3 أيام" / "قبل شهرين"
String timeAgo(DateTime? d, [DateTime? now]) {
  if (d == null) return '';
  final n = now ?? DateTime.now();
  final today = DateTime(n.year, n.month, n.day);
  final days = today.difference(DateTime(d.year, d.month, d.day)).inDays;

  if (days <= 0) return 'اليوم';
  if (days == 1) return 'أمس';
  if (days < 7) return 'قبل ${_count(days, 'يوم', 'يومين', 'أيام')}';
  if (days < 30) {
    return 'قبل ${_count(days ~/ 7, 'أسبوع', 'أسبوعين', 'أسابيع')}';
  }
  if (days < 365) {
    return 'قبل ${_count(days ~/ 30, 'شهر', 'شهرين', 'أشهر')}';
  }
  return 'قبل ${_count(days ~/ 365, 'سنة', 'سنتين', 'سنوات')}';
}

/// 1 ← "يوم"، 2 ← "يومين"، 3-10 ← "3 أيام"، وأكثر ← "11 يوم"
String _count(int n, String one, String two, String few) {
  if (n <= 1) return one;
  if (n == 2) return two;
  if (n <= 10) return '$n $few';
  return '$n $one';
}
