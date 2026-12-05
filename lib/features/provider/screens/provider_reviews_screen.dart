// lib/features/provider/screens/provider_reviews_screen.dart
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart' show DocumentSnapshot;
import 'package:my_first_app/core/theme/app_colors.dart';
import 'package:my_first_app/features/provider/services/provider_profile_repository.dart';
import 'package:my_first_app/features/provider/services/provider_reviews_repository.dart';
import 'package:my_first_app/features/provider/widgets/app_button.dart';
import 'package:my_first_app/features/provider/widgets/provider_dialog.dart';
import 'package:my_first_app/features/provider/widgets/provider_sub_scaffold.dart';

class ProviderReviewsScreen extends StatefulWidget {
  const ProviderReviewsScreen({super.key});

  @override
  State<ProviderReviewsScreen> createState() => _ProviderReviewsScreenState();
}

class _ProviderReviewsScreenState extends State<ProviderReviewsScreen> {
  static const List<String> _filters = ['الكل', '5 نجوم', '4 نجوم', '3 فأقل'];

  int _filter = 0;

  // التقييمات المحمّلة من Firestore (دفعة بعد دفعة)
  final List<ProviderReview> _items = [];
  DocumentSnapshot<Map<String, dynamic>>? _last;
  bool _hasMore = false;
  bool _loading = true; // الدفعة الأولى
  bool _loadingMore = false; // "عرض المزيد"
  bool _failed = false;

  // عدد التقييمات لكل نجمة (null = لم يُحمّل)
  Map<int, int>? _counts;

  // يمنع نتيجة تحميل قديم من الكتابة فوق تحميل أحدث
  int _seq = 0;

  @override
  void initState() {
    super.initState();
    _loadFirst();
    // تقييم جديد أو معدّل: نعيد التحميل من البداية
    ProviderReviewsRepository.summary.addListener(_loadFirst);
  }

  @override
  void dispose() {
    ProviderReviewsRepository.summary.removeListener(_loadFirst);
    super.dispose();
  }

  /// الدفعة الأولى وتوزيع النجوم
  Future<void> _loadFirst() async {
    final seq = ++_seq;
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      final results = await Future.wait([
        ProviderReviewsRepository.loadPage(),
        ProviderReviewsRepository.starCounts(),
      ]);
      if (!mounted || seq != _seq) return;
      final page = results[0] as ReviewsPage;
      setState(() {
        _items
          ..clear()
          ..addAll(page.items);
        _last = page.last;
        _hasMore = page.hasMore;
        _counts = results[1] as Map<int, int>;
        _loading = false;
      });
    } catch (e) {
      debugPrint('provider reviews load error: $e');
      if (!mounted || seq != _seq) return;
      setState(() {
        _loading = false;
        _failed = true;
      });
    }
  }

  /// الدفعة التالية من Firestore
  Future<void> _loadMore() async {
    if (_loadingMore || !_hasMore) return;
    final seq = _seq;
    setState(() => _loadingMore = true);
    try {
      final page = await ProviderReviewsRepository.loadPage(after: _last);
      if (!mounted || seq != _seq) return;
      setState(() {
        _items.addAll(page.items);
        _last = page.last;
        _hasMore = page.hasMore;
        _loadingMore = false;
      });
    } catch (e) {
      debugPrint('provider reviews more error: $e');
      if (!mounted) return;
      setState(() => _loadingMore = false);
      await showProviderDialog(
        context,
        title: 'تعذّر التحميل',
        message: 'تعذّر تحميل المزيد من التقييمات. تأكد من الاتصال وحاول مرة أخرى.',
        confirmText: 'حسناً',
      );
    }
  }

  /// الفلتر على التقييمات المحمّلة (بدون فهرس مركّب في Firestore)
  List<ProviderReview> get _visible {
    final all = _items;
    switch (_filter) {
      case 1:
        return all.where((r) => r.rating == 5).toList();
      case 2:
        return all.where((r) => r.rating == 4).toList();
      case 3:
        return all.where((r) => r.rating <= 3).toList();
      default:
        return all;
    }
  }

  // ───────────────────────── الملخص ─────────────────────────
  Widget _stars(int count, {double size = 16}) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < 5; i++)
          Icon(
            Icons.star_rounded,
            size: size,
            color: i < count ? AppColors.star : AppColors.neutralLightActive,
          ),
      ],
    );
  }

  Widget _barRow(int stars, int count, int total) {
    final fraction = total == 0 ? 0.0 : (count / total).clamp(0.0, 1.0);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Text(
            '$stars',
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: AppColors.neutralDarkActive,
            ),
          ),
          const SizedBox(width: 4),
          const Icon(Icons.star_rounded, size: 12, color: AppColors.star),
          const SizedBox(width: 8),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: Container(
                height: 8,
                color: AppColors.primary50,
                alignment: AlignmentDirectional.centerStart,
                child: FractionallySizedBox(
                  widthFactor: fraction,
                  heightFactor: 1,
                  child: Container(color: AppColors.primary600),
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: 32,
            child: Text(
              '$count',
              textAlign: TextAlign.end,
              style: const TextStyle(
                fontSize: 12,
                color: AppColors.neutralDark,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _summaryCard(RatingSummary s) {
    // المعدّل والعدد من مستند المقدم، والتوزيع من عدّ التقييمات
    final total = s.count;
    final avg = s.average;
    final counts = _counts ?? const <int, int>{};

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: providerCardDecoration(),
      child: Row(
        children: [
          Column(
            children: [
              Text(
                // بدون تقييمات: "—" بدل "0.0"
                total > 0 ? avg.toStringAsFixed(1) : '—',
                style: const TextStyle(
                  fontSize: 36,
                  fontWeight: FontWeight.bold,
                  color: AppColors.primary800,
                ),
              ),
              _stars(avg.round()),
              const SizedBox(height: 4),
              Text(
                '$total تقييم',
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.neutralDark,
                ),
              ),
            ],
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              children: [
                for (var s = 5; s >= 1; s--) _barRow(s, counts[s] ?? 0, total),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ───────────────────────── الفلاتر ─────────────────────────
  Widget _filtersRow() {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (var i = 0; i < _filters.length; i++) ...[
            if (i > 0) const SizedBox(width: 8),
            ProviderChoiceChip(
              label: _filters[i],
              selected: _filter == i,
              onTap: () => setState(() => _filter = i),
            ),
          ],
        ],
      ),
    );
  }

  // ───────────────────────── بطاقة التقييم ─────────────────────────
  Widget _reviewCard(ProviderReview r) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: providerCardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: AppColors.primary50,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  r.initial,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: AppColors.primary800,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      r.name,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: AppColors.neutralDarkActive,
                      ),
                    ),
                    Text(
                      [
                        r.when,
                        r.service,
                      ].where((s) => s.isNotEmpty).join(' · '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.neutralDark,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Text(
                r.rating.toDouble().toStringAsFixed(1),
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: AppColors.neutralDarkActive,
                ),
              ),
              const SizedBox(width: 4),
              const Icon(Icons.star_rounded, size: 18, color: AppColors.star),
            ],
          ),
          // التعليق اختياري
          if (r.comment.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              r.comment,
              style: const TextStyle(
                fontSize: 13,
                height: 1.8,
                color: AppColors.neutralDarkActive,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _emptyFilter() {
    // بدون أي تقييم: رسالة عامة، وإلا الفلتر فارغ ضمن المحمّل
    final none = _items.isEmpty;
    return _messageCard(
      none
          ? 'لا توجد تقييمات بعد'
          : _hasMore
          ? 'لا توجد تقييمات بهذا التصنيف ضمن ما تم تحميله'
          : 'لا توجد تقييمات بهذا التصنيف',
    );
  }

  Widget _messageCard(String text) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: providerCardDecoration(),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 13, color: AppColors.neutralDark),
      ),
    );
  }

  /// فشل التحميل الأول: رسالة وزر إعادة المحاولة
  Widget _failedCard() {
    return Column(
      children: [
        _messageCard('تعذّر تحميل التقييمات. تأكد من الاتصال وحاول مرة أخرى.'),
        const SizedBox(height: 8),
        AppButton(
          height: 44,
          fontSize: 13,
          text: 'إعادة المحاولة',
          backgroundColor: AppColors.white,
          foregroundColor: AppColors.primary700,
          borderColor: AppColors.border,
          onPressed: _loadFirst,
        ),
      ],
    );
  }

  Widget _noteCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.primary50,
        borderRadius: BorderRadius.circular(16),
      ),
      child: const Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.info_outline_rounded,
            size: 20,
            color: AppColors.primary600,
          ),
          SizedBox(width: 8),
          Expanded(
            child: Text(
              'يقيّمك المريض بعد كل زيارة مكتملة. تظهر أسماء المرضى مختصرة لحماية خصوصيتهم، ولا يمكن حذف التقييمات.',
              style: TextStyle(
                fontSize: 12,
                height: 1.6,
                color: AppColors.primary800,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ───────────────────────── البناء ─────────────────────────
  @override
  Widget build(BuildContext context) {
    // الملخص يتحدّث مباشرة من مستند المقدم
    return ValueListenableBuilder<RatingSummary>(
      valueListenable: ProviderReviewsRepository.summary,
      builder: (context, summary, _) => _content(summary),
    );
  }

  Widget _content(RatingSummary summary) {
    final list = _visible;

    return ProviderSubScaffold(
      title: 'تقييمات المرضى',
      children: [
        _summaryCard(summary),
        const SizedBox(height: 16),
        _filtersRow(),
        const SizedBox(height: 16),
        if (_loading)
          _messageCard('جارٍ تحميل التقييمات...')
        else if (_failed)
          _failedCard()
        else if (list.isEmpty)
          _emptyFilter()
        else
          for (var i = 0; i < list.length; i++) ...[
            if (i > 0) const SizedBox(height: 8),
            _reviewCard(list[i]),
          ],
        // يظهر فقط إذا في تقييمات بـ Firestore لسا ما تحمّلت
        if (!_loading && !_failed && _hasMore) ...[
          const SizedBox(height: 16),
          AppButton(
            height: 44,
            fontSize: 13,
            text: _loadingMore ? 'جارٍ التحميل...' : 'عرض المزيد',
            backgroundColor: AppColors.white,
            foregroundColor: AppColors.primary700,
            borderColor: AppColors.border,
            onPressed: _loadingMore ? null : _loadMore,
          ),
        ],
        const SizedBox(height: 16),
        _noteCard(),
      ],
    );
  }
}
