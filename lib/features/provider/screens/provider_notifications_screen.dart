// lib/features/provider/screens/provider_notifications_screen.dart
// إشعارات المقدم من Firestore (users/{uid}/notifications)، الأحدث أولاً
import 'package:flutter/material.dart';

import 'package:my_first_app/core/theme/app_colors.dart';
import 'package:my_first_app/core/widgets/notifications_view.dart';

class ProviderNotificationsScreen extends StatelessWidget {
  const ProviderNotificationsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: AppColors.background,
        body: SafeArea(
          child: Column(
            children: [
              _header(context),
              Expanded(
                // الضغط يعلّمه مقروءًا ويفتح تفاصيل الموعد
                child: NotificationsView(
                  onOpen: (id) => Navigator.pushNamed(
                    context,
                    'ProviderAppointmentDetails',
                    arguments: id,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _header(BuildContext context) {
    return SizedBox(
      height: 56,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: IconButton(
              onPressed: () => Navigator.pop(context),
              color: AppColors.neutralDarkActive,
              icon: const Icon(Icons.arrow_back_ios_new, size: 20),
            ),
          ),
          const Text(
            'الإشعارات',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
          ),
          const Align(
            alignment: AlignmentDirectional.centerEnd,
            child: MarkAllReadButton(),
          ),
        ],
      ),
    );
  }
}
