import '../storage/local_db.dart';
import 'notif_service.dart';

class NotifBootstrap {
  static Future<void> rescheduleFutureActivities() async {
    final now = DateTime.now();
    final all = LocalDB.getAllActivities();

    for (final a in all) {
      if (a.dateTime.isAfter(now)) {
        final notifId = stableNotifId(a.id);
        await NotifService.scheduleReminder(
          notifId: notifId,
          title: a.title,
          dateTime: a.dateTime,
        );
      }
    }
  }

  // ID estable (no dependemos de substring ni hashCode del runtime)
  static int stableNotifId(String s) {
    // FNV-1a 32-bit
    const int fnvPrime = 16777619;
    int hash = 2166136261;

    for (int i = 0; i < s.length; i++) {
      hash ^= s.codeUnitAt(i);
      hash = (hash * fnvPrime) & 0x7fffffff;
    }

    // Nunca 0 por seguridad
    return hash == 0 ? 1 : hash;
  }
}
