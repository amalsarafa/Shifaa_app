class ServiceItem {
  final String title;
  final String description;
  final String price;
  final String duration;
  final String image;

  final String longDescription;
  final String availability;

  const ServiceItem({
    required this.title,
    required this.description,
    required this.price,
    required this.duration,
    required this.image,
    this.longDescription = '',
    this.availability = 'يومياً',
  });

  /// أكبر رقم في النص: "15-30 د" ← 30، "₪25" ← 25. لا يوجد رقم ← null
  static int? _largestNumber(String text) {
    final nums = RegExp(
      r'\d+',
    ).allMatches(text).map((m) => int.parse(m.group(0)!));
    return nums.isEmpty ? null : nums.reduce((a, b) => a > b ? a : b);
  }

  /// مدة الزيارة بالدقائق (أكبر رقم في نص المدة)، بين 15 و60
  int get visitMinutes => (_largestNumber(duration) ?? 30).clamp(15, 60);

  /// السعر كرقم (أكبر رقم في نص السعر)
  int get priceValue => _largestNumber(price) ?? 0;
}

class CareProvider {
  final String id; // uid مقدم الرعاية في Firestore
  final String governorateId; // محافظة الخدمة ('' = غير معروفة)
  final String name;
  final String role;
  final double rating;
  final int yearsExp;
  final String image;
  final String phone;

  final int reviewsCount;
  final int visitsDone;
  final String about;
  final bool isVerified;

  const CareProvider({
    this.id = '',
    this.governorateId = '',
    required this.name,
    required this.role,
    required this.rating,
    required this.yearsExp,
    required this.image,
    this.phone = '',
    this.reviewsCount = 0,
    this.visitsDone = 0,
    this.about = '',
    this.isVerified = true,
  });
}

class ProviderReview {
  final String name;
  final String timeAgo;
  final double rating;
  final String comment;

  const ProviderReview({
    required this.name,
    required this.timeAgo,
    required this.rating,
    required this.comment,
  });
}

class ServiceCategory {
  final String title;
  final String subtitle;
  final List<ServiceItem> services;

  const ServiceCategory({
    required this.title,
    required this.subtitle,
    required this.services,
  });
}
