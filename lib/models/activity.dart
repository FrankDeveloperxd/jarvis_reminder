class Activity {
  final String id;
  final String title;
  final DateTime dateTime;
  final String rawText; // lo que tú escribiste

  Activity({
    required this.id,
    required this.title,
    required this.dateTime,
    required this.rawText,
  });

  Map<String, dynamic> toMap() => {
        "id": id,
        "title": title,
        "dateTime": dateTime.toIso8601String(),
        "rawText": rawText,
      };

  static Activity fromMap(Map map) => Activity(
        id: map["id"],
        title: map["title"],
        dateTime: DateTime.parse(map["dateTime"]),
        rawText: map["rawText"],
      );
}
