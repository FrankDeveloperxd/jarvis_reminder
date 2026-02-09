import 'package:hive/hive.dart';
import '../models/activity.dart';

class LocalDB {
  static const String boxName = "activities";
  static const String chatBox = "chat_history";

  static Future<void> init() async {
    await Hive.openBox(boxName);
    await Hive.openBox(chatBox);
  }

  // =============== ACTIVIDADES ===============

  static Future<void> addActivity(Activity a) async {
    final box = Hive.box(boxName);
    await box.put(a.id, a.toMap());
  }

  static Future<void> deleteActivity(String id) async {
    final box = Hive.box(boxName);
    await box.delete(id);
  }

  static List<Activity> getAllActivities() {
    final box = Hive.box(boxName);
    return box.values
        .map((e) => Activity.fromMap(Map<String, dynamic>.from(e)))
        .toList()
      ..sort((a, b) => a.dateTime.compareTo(b.dateTime));
  }

  static List<Activity> getByDay(DateTime day) {
    final all = getAllActivities();
    return all.where((a) =>
        a.dateTime.year == day.year &&
        a.dateTime.month == day.month &&
        a.dateTime.day == day.day).toList();
  }

  // =============== CHAT ===============

  static Future<void> addChatMessage(Map<String, dynamic> msg) async {
    final box = Hive.box(chatBox);
    await box.add(msg);
  }

  static List<Map<String, dynamic>> getChatMessages() {
    final box = Hive.box(chatBox);
    return box.values.map((e) => Map<String, dynamic>.from(e)).toList();
  }

  static Future<void> clearChatHistory() async {
    final box = Hive.box(chatBox);
    await box.clear();
  }
}