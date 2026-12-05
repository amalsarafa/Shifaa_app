// lib/core/widgets/notifications_view.dart
// قائمة الإشعارات المشتركة بين المريض والمقدم، وشارة غير المقروء على الجرس.
// الربط بين النوع والأيقونة واللون هنا فقط (لا يُحفظ في Firestore)
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import 'package:my_first_app/core/models/arabic_date.dart';
import 'package:my_first_app/core/services/notifications_repository.dart';
import 'package:my_first_app/core/theme/app_colors.dart';

/// أيقونة ولون كل نوع (الألوان نفس شارات الحالة في «حجوزاتي»)
class NotificationStyle {
  final IconData icon;
  final Color color;

  const NotificationStyle(this.icon, this.color);

  static NotificationStyle of(String type) => switch (type) {
    // قيد الانتظار
    NotificationType.newRequest => const NotificationStyle(
      Icons.event_note_rounded,
      AppColors.warningDark,
    ),
    // مؤكد
    NotificationType.accepted => const NotificationStyle(
      Icons.check_circle_rounded,
      AppColors.primary800,
    ),
    // مرفوض
    NotificationType.declined => const NotificationStyle(
      Icons.cancel_rounded,
      AppColors.error800,
    ),
    // ملغى من المريض
    NotificationType.canceledByPatient => const NotificationStyle(
      Icons.event_busy_rounded,
      AppColors.neutralDarkActive,
    ),
    // ملغى من المقدم
    NotificationType.canceledByProvider => const NotificationStyle(
      Icons.event_busy_rounded,
      AppColors.error800,
    ),
    // بانتظار التأكيد
    NotificationType.reportReady => const NotificationStyle(
      Icons.assignment_turned_in_rounded,
      AppColors.infoDark,
    ),
    // لم تتم
    NotificationType.notDone => const NotificationStyle(
      Icons.report_problem_rounded,
      AppColors.error800,
    ),
    NotificationType.rating => const NotificationStyle(
      Icons.star_rounded,
      AppColors.star,
    ),
    // غير معروف أو فارغ
    _ => const NotificationStyle(
      Icons.notifications_rounded,
      AppColors.primary600,
    ),
  };
}

/// الأيقونة داخل دائرة بنفس اللون بشفافية خفيفة
class NotificationIcon extends StatelessWidget {
  final String type;

  const NotificationIcon({super.key, required this.type});

  @override
  Widget build(BuildContext context) {
    final s = NotificationStyle.of(type);
    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        color: s.color.withValues(alpha: 0.12),
        shape: BoxShape.circle,
      ),
      child: Icon(s.icon, size: 20, color: s.color),
    );
  }
}

/// شارة عدد غير المقروء فوق الجرس (تختفي عند الصفر)
class NotificationBadge extends StatelessWidget {
  final Widget child;

  const NotificationBadge({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<List<AppNotification>>(
      valueListenable: NotificationsRepository.items,
      builder: (context, _, _) {
        final count = NotificationsRepository.unreadCount;
        return Stack(
          clipBehavior: Clip.none,
          children: [
            child,
            if (count > 0)
              PositionedDirectional(
                top: -4,
                end: -4,
                child: Container(
                  constraints: const BoxConstraints(minWidth: 16),
                  height: 16,
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: AppColors.error700,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: AppColors.white),
                  ),
                  child: Text(
                    count > 99 ? '99+' : '$count',
                    semanticsLabel: '$count إشعارات غير مقروءة',
                    style: const TextStyle(
                      fontSize: 9,
                      height: 1.2,
                      fontWeight: FontWeight.w700,
                      color: AppColors.white,
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

/// زر «تعليم الكل كمقروء» في رأس الشاشة (يظهر فقط مع وجود غير مقروء)
class MarkAllReadButton extends StatelessWidget {
  const MarkAllReadButton({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<List<AppNotification>>(
      valueListenable: NotificationsRepository.items,
      builder: (context, _, _) {
        if (NotificationsRepository.unreadCount == 0) {
          return const SizedBox.shrink();
        }
        return TextButton(
          onPressed: NotificationsRepository.markAllRead,
          child: const Text(
            'تعليم الكل كمقروء',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: AppColors.primary600,
            ),
          ),
        );
      },
    );
  }
}

/// القائمة: أقسام حسب اليوم، الأحدث أولاً، أو حالة فارغة.
/// onOpen: عند الضغط على إشعار له حجز (بعد تعليمه مقروءًا)
class NotificationsView extends StatelessWidget {
  final void Function(String bookingId) onOpen;

  const NotificationsView({super.key, required this.onOpen});

  static const String _emptyIcon = 'assets/icons/empty_notifications.svg';

  void _tap(AppNotification n) {
    if (!n.read) NotificationsRepository.markRead(n.id);
    final id = n.bookingId;
    if (id != null) onOpen(id);
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<List<AppNotification>>(
      valueListenable: NotificationsRepository.items,
      builder: (context, items, _) {
        if (items.isEmpty) return _empty();

        // أقسام حسب اليوم (القائمة مرتبة الأحدث أولاً)
        final now = DateTime.now();
        final children = <Widget>[];
        String? lastLabel;
        for (final n in items) {
          final at = n.createdAt;
          final label = at == null ? 'الآن' : arabicDayLabel(at, now);
          if (label != lastLabel) {
            lastLabel = label;
            children.add(_sectionLabel(label));
          }
          children.add(_NotificationCard(item: n, onTap: () => _tap(n)));
        }
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          children: children,
        );
      },
    );
  }

  Widget _sectionLabel(String label) {
    return Padding(
      padding: const EdgeInsets.only(top: 8, bottom: 8),
      child: Text(
        label,
        style: const TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w700,
          color: AppColors.neutralDarkActive,
        ),
      ),
    );
  }

  Widget _empty() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SvgPicture.asset(
              _emptyIcon,
              width: 200,
              height: 180,
              fit: BoxFit.contain,
            ),
            const SizedBox(height: 32),
            const Text(
              'لا توجد إشعارات بعد!',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: AppColors.primary800,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'سيظهر هنا كل جديد عن الحجوزات.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13,
                height: 1.5,
                color: AppColors.neutralDark,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NotificationCard extends StatelessWidget {
  final AppNotification item;
  final VoidCallback onTap;

  const _NotificationCard({required this.item, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final unread = !item.read;
    final at = item.createdAt;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        // غير المقروء بخلفية مميزة
        color: unread ? AppColors.primary50 : AppColors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: unread ? AppColors.primary100 : AppColors.border,
        ),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                NotificationIcon(type: item.type),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.title,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: unread
                              ? FontWeight.w700
                              : FontWeight.w600,
                          color: AppColors.neutralDarkActive,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        item.body,
                        style: const TextStyle(
                          fontSize: 12,
                          height: 1.5,
                          color: AppColors.neutralDark,
                        ),
                      ),
                      if (at != null) ...[
                        const SizedBox(height: 4),
                        Align(
                          alignment: AlignmentDirectional.centerEnd,
                          child: Text(
                            arabicTime(at),
                            style: const TextStyle(
                              fontSize: 11,
                              color: AppColors.neutralDark,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                if (unread) ...[
                  const SizedBox(width: 8),
                  const Padding(
                    padding: EdgeInsets.only(top: 4),
                    child: CircleAvatar(
                      radius: 4,
                      backgroundColor: AppColors.primary600,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
