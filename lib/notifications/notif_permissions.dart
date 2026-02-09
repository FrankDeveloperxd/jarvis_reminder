import 'package:permission_handler/permission_handler.dart';

class NotifPermissions {
  static Future<void> ensure() async {
    // Android 13+ requiere permiso runtime
    final status = await Permission.notification.status;
    if (!status.isGranted) {
      await Permission.notification.request();
    }
  }
}
