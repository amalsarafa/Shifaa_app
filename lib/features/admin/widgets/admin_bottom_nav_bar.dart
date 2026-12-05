// lib/features/admin/widgets/admin_bottom_nav_bar.dart
// شريط المشرف السفلي: عائم، وفي منتصف حافته العلوية قوس مقصوص يحتضن زر «الطلبات»
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import 'package:my_first_app/core/theme/app_colors.dart';
import 'package:my_first_app/features/admin/services/admin_repository.dart';

class _NavItem {
  final String label;
  final String icon;
  final String activeIcon;

  const _NavItem(this.label, this.icon, this.activeIcon);
}

class AdminBottomNav extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onTap;

  const AdminBottomNav({
    super.key,
    required this.currentIndex,
    required this.onTap,
  });

  /// رقم تبويب «الطلبات» (الزر الوسط)
  static const int requestsIndex = 2;

  // ── المقاسات (التصميم المعتمد)
  static const double _barHeight = 76;
  static const double _radius = 24;
  static const double _buttonSize = 52;
  // مركز الزر تحت الحافة العلوية للشريط بـ5
  static const double _buttonDrop = 5;
  // الفراغ بين الزر والقوس
  static const double _notchGap = 4;
  // مساحة فوق الشريط لنصف الزر العلوي والشارة
  static const double _topSpace = 28;

  static const Color _inactive = AppColors.neutralDark; // #777777

  // من اليمين (RTL): الرئيسية، المستخدمون، [الطلبات]، الخدمات، حسابي
  static const List<_NavItem?> _items = [
    _NavItem(
      'الرئيسية',
      'assets/icons/home.svg',
      'assets/icons/home_filled.svg',
    ),
    _NavItem(
      'المستخدمون',
      'assets/icons/patients.svg',
      'assets/icons/patients_filled.svg',
    ),
    null, // الطلبات: الزر الوسط
    _NavItem(
      'الخدمات',
      'assets/icons/services.svg',
      'assets/icons/services_filled.svg',
    ),
    _NavItem(
      'حسابي',
      'assets/icons/profile.svg',
      'assets/icons/profile_filled.svg',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: SafeArea(
        top: false,
        minimum: const EdgeInsets.only(bottom: 16),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: SizedBox(
            height: _barHeight + _topSpace,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                // الشريط نفسه
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  height: _barHeight,
                  child: CustomPaint(
                    painter: const _NotchedBarPainter(
                      radius: _radius,
                      notchCenterY: _buttonDrop,
                      notchRadius: _buttonSize / 2 + _notchGap,
                    ),
                    child: Row(children: List.generate(_items.length, _slot)),
                  ),
                ),
                // الزر الوسط: مركزه على الحافة العلوية ونازل 5
                Positioned(
                  top: _topSpace + _buttonDrop - _buttonSize / 2,
                  left: 0,
                  right: 0,
                  child: Center(child: _requestsButton()),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// خانة تبويب (أو خانة الطلبات: الاسم فقط تحت الزر)
  Widget _slot(int index) {
    final item = _items[index];
    final selected = index == currentIndex;
    final color = selected ? AppColors.primary600 : _inactive;
    final label = item?.label ?? 'الطلبات';

    return Expanded(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => onTap(index),
        child: Stack(
          children: [
            Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (item == null)
                    // مكان الأيقونة تحت الزر، حتى يبقى الاسم بمستوى الباقي
                    const SizedBox(width: 24, height: 24)
                  else
                    SvgPicture.asset(
                      selected ? item.activeIcon : item.icon,
                      width: 24,
                      height: 24,
                      colorFilter: ColorFilter.mode(color, BlendMode.srcIn),
                    ),
                  const SizedBox(height: 4),
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: selected ? FontWeight.bold : FontWeight.w400,
                      color: color,
                    ),
                  ),
                ],
              ),
            ),
            // خط التبويب المختار ملتصق بالحافة السفلية
            if (selected)
              Align(
                alignment: Alignment.bottomCenter,
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: const BoxDecoration(
                    color: AppColors.primary600,
                    borderRadius: BorderRadius.vertical(
                      top: Radius.circular(4),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  /// دائرة «الطلبات» مع شارة عدد ما ينتظر القرار
  Widget _requestsButton() {
    final selected = currentIndex == requestsIndex;
    return GestureDetector(
      onTap: () => onTap(requestsIndex),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            width: _buttonSize,
            height: _buttonSize,
            decoration: BoxDecoration(
              color: AppColors.primary600,
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: AppColors.black.withValues(alpha: 0.08),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Icon(
              selected ? Icons.assignment : Icons.assignment_outlined,
              size: 24,
              color: AppColors.white,
              semanticLabel: 'الطلبات',
            ),
          ),
          PositionedDirectional(top: -4, end: -8, child: const _CountBadge()),
        ],
      ),
    );
  }
}

/// الشارة الصفراء: تختفي عند الصفر، و«+99» إذا زاد
class _CountBadge extends StatelessWidget {
  const _CountBadge();

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: AdminRepository.pendingCount,
      builder: (context, count, _) {
        if (count <= 0) return const SizedBox.shrink();
        return Container(
          constraints: const BoxConstraints(minWidth: 22),
          height: 22,
          padding: const EdgeInsets.symmetric(horizontal: 4),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: AppColors.star, // #FFB400
            borderRadius: BorderRadius.circular(11),
            border: Border.all(color: AppColors.white, width: 2),
          ),
          child: Text(
            count > 99 ? '+99' : '$count',
            // "+99" بنفس الترتيب في الواجهة العربية
            textDirection: TextDirection.ltr,
            semanticsLabel: '$count بانتظار القرار',
            style: const TextStyle(
              fontSize: 10,
              height: 1.2,
              fontWeight: FontWeight.w700,
              color: AppColors.neutralDarker,
            ),
          ),
        );
      },
    );
  }
}

/// خلفية الشريط: مستطيل بزوايا 24، مقصوص منه دائرة في منتصف الحافة العلوية
class _NotchedBarPainter extends CustomPainter {
  final double radius;
  final double notchCenterY;
  final double notchRadius;

  const _NotchedBarPainter({
    required this.radius,
    required this.notchCenterY,
    required this.notchRadius,
  });

  Path _shape(Size size) {
    final bar = Path()
      ..addRRect(
        RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(radius)),
      );
    final notch = Path()
      ..addOval(
        Rect.fromCircle(
          center: Offset(size.width / 2, notchCenterY),
          radius: notchRadius,
        ),
      );
    return Path.combine(PathOperation.difference, bar, notch);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final shape = _shape(size);

    // ظل خفيف جدًا
    canvas.drawPath(
      shape.shift(const Offset(0, 2)),
      Paint()
        ..color = AppColors.black.withValues(alpha: 0.04)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
    );
    canvas.drawPath(shape, Paint()..color = AppColors.white);
    // الإطار 1 بلون #DDEBEB (يتبع القوس أيضًا)
    canvas.drawPath(
      shape,
      Paint()
        ..color = AppColors.border
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1,
    );
  }

  @override
  bool shouldRepaint(_NotchedBarPainter old) =>
      old.radius != radius ||
      old.notchCenterY != notchCenterY ||
      old.notchRadius != notchRadius;
}
