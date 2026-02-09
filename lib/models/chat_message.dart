class ChatMessage {
  final String role; // "me" o "ia"
  final String text;
  final DateTime createdAt;

  ChatMessage({
    required this.role,
    required this.text,
    required this.createdAt,
  });

  Map<String, dynamic> toMap() => {
    "role": role,
    "text": text,
    "createdAt": createdAt.toIso8601String(),
  };

  static ChatMessage fromMap(Map map) => ChatMessage(
    role: map["role"],
    text: map["text"],
    createdAt: DateTime.parse(map["createdAt"]),
  );
}
