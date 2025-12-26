import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

import '../models/ride.dart';

class NotificationService {
  NotificationService._internal();
  static final NotificationService instance = NotificationService._internal();

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  bool _initialized = false;

  static const String _channelId = 'rides_channel';
  static const String _channelName = 'Yolculuk Hatırlatmaları';
  static const String _channelDesc =
      'Yolculuk günü geldiğinde hatırlatma bildirimi gönderir';

  Future<void> _init() async {
    if (_initialized) return;

    try {
      const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');

      const iosInit = DarwinInitializationSettings(
        requestAlertPermission: true,
        requestBadgePermission: true,
        requestSoundPermission: true,
      );

      const initSettings = InitializationSettings(
        android: androidInit,
        iOS: iosInit,
      );

      await _plugin.initialize(initSettings);

      // Timezone init
      tz.initializeTimeZones();

      // Android kanalını garanti oluştur
      final android = _plugin
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>();

      if (android != null) {
        await android.createNotificationChannel(
          const AndroidNotificationChannel(
            _channelId,
            _channelName,
            description: _channelDesc,
            importance: Importance.high,
          ),
        );
      }

      _initialized = true;
    } catch (_) {
      // Bildirim altyapısı kurulamazsa uygulamayı bozmayalım.
      _initialized = true; // tekrar tekrar init denemesin
    }
  }

  int _notificationIdForRide(Ride ride) => ride.id.hashCode & 0x7fffffff;

  /// ride.date günü için sabah 09:00'a hatırlatma kurar.
  /// Bildirim izni/altyapısı yoksa sessizce geçer (uygulamayı patlatmaz).
  Future<void> scheduleRideReminder({
    required Ride ride,
    required bool isOwner,
  }) async {
    await _init();

    try {
      final scheduled = DateTime(
        ride.date.year,
        ride.date.month,
        ride.date.day,
        9,
        0,
      );

      final now = DateTime.now();
      if (scheduled.isBefore(now)) {
        // Geçmiş tarih için bildirim kurma.
        return;
      }

      final tzTime = tz.TZDateTime.from(scheduled, tz.local);

      final title = 'Yolculuk Hatırlatması';
      final body = isOwner
          ? '${ride.fromCity} → ${ride.toCity} ilanınız bugün. Kontrol etmeyi unutmayın.'
          : '${ride.fromCity} → ${ride.toCity} yolculuğunuz bugün. Hazırlanmayı unutmayın.';

      final notificationId = _notificationIdForRide(ride);

      await _plugin.zonedSchedule(
        notificationId,
        title,
        body,
        tzTime,
        const NotificationDetails(
          android: AndroidNotificationDetails(
            _channelId,
            _channelName,
            channelDescription: _channelDesc,
            importance: Importance.high,
            priority: Priority.high,
          ),
          iOS: DarwinNotificationDetails(),
        ),
        androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
        matchDateTimeComponents: DateTimeComponents.dateAndTime,
      );
    } catch (_) {
      // Bildirim kurulamazsa sessizce geç
    }
  }

  Future<void> cancelAll() async {
    await _init();
    try {
      await _plugin.cancelAll();
    } catch (_) {}
  }

  Future<void> cancelRideReminder(Ride ride) async {
    await _init();
    try {
      final id = _notificationIdForRide(ride);
      await _plugin.cancel(id);
    } catch (_) {}
  }
}
