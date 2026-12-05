// lib/core/services/local_notifications.dart
// الإشعار المنبثق على الجهاز (flutter_local_notifications) والتطبيق مفتوح.
// لا FCM: لا يصل شيء والتطبيق مغلق
// 🔥 لاحقاً: FCM لإشعارات والتطبيق مغلق
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

class LocalNotifications {
  LocalNotifications._();

  static final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  /// هل نجحت التهيئة؟ (بدونها لا نعرض شيئًا بدل أن نتعطل)
  static bool _ready = false;

  /// رقم لكل إشعار معروض، حتى لا يستبدل الجديد القديم
  static int _nextId = 0;

  static const NotificationDetails _details = NotificationDetails(
    // أهمية عالية حتى يظهر منبثقًا أعلى الشاشة
    android: AndroidNotificationDetails(
      'bookings',
      'الحجوزات',
      channelDescription: 'تحديثات الحجوزات داخل التطبيق',
      importance: Importance.high,
      priority: Priority.high,
    ),
    iOS: DarwinNotificationDetails(
      presentAlert: true,
      presentBanner: true,
      presentList: true,
      presentSound: true,
    ),
  );

  /// مرة واحدة عند تشغيل التطبيق. طلب الإذن لاحقًا بعد الدخول
  static Future<void> init() async {
    try {
      await _plugin.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('@mipmap/ic_launcher'),
          iOS: DarwinInitializationSettings(
            requestAlertPermission: false,
            requestBadgePermission: false,
            requestSoundPermission: false,
          ),
        ),
      );
      _ready = true;
    } catch (e) {
      debugPrint('LocalNotifications.init error: $e');
    }
  }

  /// يطلب إذن الإشعارات (Android 13+ و iOS). لا يتكرر السؤال إذا رفض المستخدم
  static Future<void> requestPermission() async {
    if (!_ready) return;
    try {
      await _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >()
          ?.requestNotificationsPermission();
      await _plugin
          .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin
          >()
          ?.requestPermissions(alert: true, badge: true, sound: true);
    } catch (e) {
      debugPrint('LocalNotifications.requestPermission error: $e');
    }
  }

  static Future<void> show(String title, String body) async {
    if (!_ready) return;
    try {
      await _plugin.show(
        id: _nextId++,
        title: title,
        body: body,
        notificationDetails: _details,
      );
    } catch (e) {
      debugPrint('LocalNotifications.show error: $e');
    }
  }
}
