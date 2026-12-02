import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:my_first_app/core/theme/app_colors.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:my_first_app/features/auth/services/route_resolver.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  // مدة رسم الشعار (من السماعة إلى البيت ثم ظهور الاسم)
  static const Duration _animationDuration = Duration(milliseconds: 3000);
  // مدة بقاء الشاشة كاملة قبل الانتقال
  static const Duration _totalDuration = Duration(milliseconds: 4500);

  late final AnimationController _controller;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: _animationDuration)
      ..forward();

    _timer = Timer(_totalDuration, () async {
      if (!mounted) return;

      // مستخدم مسجّل من قبل: ننتقل مباشرة لشاشته
      final user = FirebaseAuth.instance.currentUser;
      if (user != null) {
        final route = await resolveRouteWithRetry(
          context,
          user.phoneNumber ?? '',
        );
        if (!mounted) return;
        // إلغاء من شاشة عدم الاتصال ← الدخول، والجلسة باقية لمحاولة لاحقة
        Navigator.pushReplacementNamed(context, route ?? 'Login');
        return;
      }

      Navigator.pushReplacementNamed(context, 'Onboarding');
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          final t = _controller.value;
          // ظهور الاسم بعد اكتمال رسم الشعار تقريبًا
          final nameT = _seg(t, 0.68, 0.9, Curves.easeOut);

          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CustomPaint(
                  size: const Size(96, 109),
                  painter: _LogoPainter(t),
                ),
                // لوحة الشعار فيها فراغ تحته، فالمسافة الظاهرة أكبر من هذا الرقم
                const SizedBox(height: 4),
                Opacity(
                  opacity: nameT,
                  child: Transform.translate(
                    offset: Offset(0, 12 * (1 - nameT)),
                    child: const Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'شفاء',
                          style: TextStyle(
                            fontSize: 28,
                            fontWeight: FontWeight.bold,
                            color: AppColors.primary800,
                          ),
                        ),
                        SizedBox(height: 4),
                        Text(
                          'خدمات الرعاية الصحية المنزلية',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: AppColors.primary700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

// يحوّل قيمة الزمن الكلية t إلى تقدّم مرحلة بين a و b (من 0 إلى 1)
double _seg(double t, double a, double b, [Curve curve = Curves.linear]) {
  final x = ((t - a) / (b - a)).clamp(0.0, 1.0);
  return curve.transform(x);
}

// يرسم الشعار بالخطوط: السماعة أولًا ثم يكمل الخط جدران البيت وسقفه
class _LogoPainter extends CustomPainter {
  _LogoPainter(this.t);

  final double t;

  // الإحداثيات على مقياس الشعار الأصلي 790 × 900
  static final Path _armLeft = Path()
    ..moveTo(395, 610)
    ..cubicTo(338, 566, 278, 522, 278, 466)
    ..cubicTo(278, 430, 298, 409, 324, 407);

  static final Path _armRight = Path()
    ..moveTo(395, 610)
    ..cubicTo(452, 566, 512, 522, 512, 466)
    ..cubicTo(512, 430, 492, 409, 466, 407);

  // الخط الأساسي: من ملتقى السماعة، نزولًا ثم صعودًا لجدار البيت والسقف،
  // وينتهي عند الدائرة
  static final Path _main = Path()
    ..moveTo(395, 610)
    ..lineTo(395, 700)
    ..cubicTo(395, 768, 450, 806, 504, 806)
    ..cubicTo(558, 806, 613, 768, 613, 700)
    ..lineTo(613, 508)
    ..lineTo(732, 508)
    ..lineTo(395, 183)
    ..lineTo(58, 508)
    ..lineTo(177, 508)
    ..lineTo(177, 770)
    ..cubicTo(177, 790, 195, 798, 229, 798);

  @override
  void paint(Canvas canvas, Size size) {
    final scale = math.min(size.width / 790, size.height / 900);
    canvas.save();
    canvas.translate(
      (size.width - 790 * scale) / 2,
      (size.height - 900 * scale) / 2,
    );
    canvas.scale(scale);

    final strokePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 38
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = AppColors.primary700;
    final darkFill = Paint()..color = AppColors.primary700;
    final lightFill = Paint()..color = AppColors.primary500;

    // مراحل الحركة (من 0 إلى 1 على امتداد الحركة كلها)
    final armsT = _seg(t, 0.0, 0.2, Curves.easeOut);
    final dotsT = _seg(t, 0.16, 0.26, Curves.easeOutBack);
    final mainT = _seg(t, 0.24, 0.64, Curves.easeInOut);
    final ringT = _seg(t, 0.62, 0.76, Curves.easeOutBack);

    _drawPartial(canvas, _armLeft, armsT, strokePaint);
    _drawPartial(canvas, _armRight, armsT, strokePaint);

    if (dotsT > 0) {
      canvas.drawCircle(const Offset(324, 407), 32 * dotsT, darkFill);
      canvas.drawCircle(const Offset(466, 407), 32 * dotsT, darkFill);
    }

    _drawPartial(canvas, _main, mainT, strokePaint);

    if (ringT > 0) {
      canvas.drawCircle(const Offset(282, 798), 54 * ringT, darkFill);
      canvas.drawCircle(const Offset(282, 798), 40 * ringT, lightFill);
    }

    canvas.restore();
  }

  void _drawPartial(Canvas canvas, Path path, double progress, Paint paint) {
    if (progress <= 0) return;
    final p = progress.clamp(0.0, 1.0);
    for (final metric in path.computeMetrics()) {
      canvas.drawPath(metric.extractPath(0, metric.length * p), paint);
    }
  }

  @override
  bool shouldRepaint(covariant _LogoPainter oldDelegate) => oldDelegate.t != t;
}