class DraftActivity {
  String? title;
  DateTime? day; // solo fecha sin hora
  int? hour;
  int? minute;
  final String rawText;

  DraftActivity({required this.rawText});

  bool get hasTitle => title != null && title!.trim().isNotEmpty;
  bool get hasDay => day != null;
  bool get hasTime => hour != null && minute != null;

  bool get isComplete => hasTitle && hasDay && hasTime;

  DateTime? buildDateTime() {
    if (!isComplete) return null;
    final d = day!;
    return DateTime(d.year, d.month, d.day, hour!, minute!);
  }
}
