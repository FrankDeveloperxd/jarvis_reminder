import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;

class NotifService {
  static final _plugin = FlutterLocalNotificationsPlugin();

  static Future<void> init() async {
    const android = AndroidInitializationSettings('@mipmap/ic_launcher');
    const settings = InitializationSettings(android: android);

    await _plugin.initialize(settings);

    // (Opcional) podrías crear el canal manualmente, pero con AndroidNotificationDetails
    // normalmente basta.
  }

  static Future<void> scheduleReminder({
    required int notifId,
    required String title,
    required DateTime dateTime,
  }) async {
    final now = DateTime.now();
    if (!dateTime.isAfter(now)) {
      // Si ya pasó, no programamos.
      // Si prefieres: mover al siguiente día/hora, aquí sería el lugar.
      return;
    }

    final scheduled = tz.TZDateTime.from(dateTime, tz.local);

    const androidDetails = AndroidNotificationDetails(
      "reminders_channel",
      "Recordatorios",
      channelDescription: "Notificaciones de recordatorios",
      importance: Importance.max,
      priority: Priority.high,
    );

    await _plugin.zonedSchedule(
      notifId,
      "Recordatorio",
      "Te recuerdo que tienes: $title",
      scheduled,
      const NotificationDetails(android: androidDetails),
      androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
      uiLocalNotificationDateInterpretation:
      UILocalNotificationDateInterpretation.absoluteTime,
      matchDateTimeComponents: null,
    );
  }

  static Future<void> cancel(int notifId) async {
    await _plugin.cancel(notifId);
  }
}
