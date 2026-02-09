import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;
import 'package:intl/intl.dart';

import '../brain/conversation_manager.dart';
import '../storage/local_db.dart';
import '../notifications/notif_service.dart';
import '../notifications/notif_bootstrap.dart';
import '../models/chat_message.dart';

class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key});

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final _controller = TextEditingController();
  final _scrollController = ScrollController();
  final stt.SpeechToText _speech = stt.SpeechToText();

  final ConversationManager _convo = ConversationManager();

  List<ChatMessage> messages = [];
  bool isListening = false;
  bool isSpeechAvailable = false;

  @override
  void initState() {
    super.initState();
    _loadMessages();
    _initSpeech();
  }

  Future<void> _initSpeech() async {
    isSpeechAvailable = await _speech.initialize(
      onError: (error) => debugPrint('Error: $error'),
      onStatus: (status) => debugPrint('Status: $status'),
    );
    setState(() {});
  }

  Future<void> _loadMessages() async {
    final saved = LocalDB.getChatMessages();
    setState(() {
      messages = saved.map((m) => ChatMessage.fromMap(m)).toList();
    });
    _scrollToBottom();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  void _startListening() async {
    if (!isSpeechAvailable) {
      _addMessage(ChatMessage(
        role: "ia",
        text: "Lo siento, no puedo acceder al micrófono 🎤",
        createdAt: DateTime.now(),
      ));
      return;
    }

    setState(() => isListening = true);

    await _speech.listen(
      onResult: (result) {
        setState(() {
          _controller.text = result.recognizedWords;
        });
      },
      localeId: 'es_ES',
    );
  }

  void _stopListening() async {
    await _speech.stop();
    setState(() => isListening = false);
    if (_controller.text.trim().isNotEmpty) {
      send();
    }
  }

  void _addMessage(ChatMessage msg) {
    setState(() => messages.add(msg));
    LocalDB.addChatMessage(msg.toMap());
    _scrollToBottom();
  }

  Future<void> send() async {
    final text = _controller.text.trim();
    if (text.isEmpty) return;

    _controller.clear();

    final userMsg = ChatMessage(
      role: "me",
      text: text,
      createdAt: DateTime.now(),
    );
    _addMessage(userMsg);

    // 1) La IA decide (conversación + borrador)
    final reply = _convo.handle(text);

    // 2) Comandos (listar eventos)
    if (reply.command != null) {
      _handleCommand(reply.command!);
      return;
    }

    // 3) Si NO hay activity, la IA está preguntando o chateando
    if (reply.activity == null) {
      _addMessage(ChatMessage(
        role: "ia",
        text: reply.text,
        createdAt: DateTime.now(),
      ));
      return;
    }

    // 4) Si ya hay activity: guardar + agendar notificación
    final a = reply.activity!;
    await LocalDB.addActivity(a);

    final notifId = NotifBootstrap.stableNotifId(a.id);

    await NotifService.scheduleReminder(
      notifId: notifId,
      title: a.title,
      dateTime: a.dateTime,
    );

    final dateStr = DateFormat('EEEE d \'de\' MMMM, h:mm a', 'es_ES')
        .format(a.dateTime);

    _addMessage(ChatMessage(
      role: "ia",
      text: "${reply.text}\n\n"
          "📌 ${a.title}\n"
          "📅 $dateStr\n\n"
          "Te avisaré a tiempo 🔔",
      createdAt: DateTime.now(),
    ));
  }

  void _handleCommand(String cmd) {
    if (cmd == "list_today") {
      _listEventsForDay(DateTime.now(), "hoy");
    } else if (cmd == "list_tomorrow") {
      final tomorrow = DateTime.now().add(const Duration(days: 1));
      _listEventsForDay(tomorrow, "mañana");
    } else {
      _addMessage(ChatMessage(
        role: "ia",
        text: "No reconozco ese comando 😅",
        createdAt: DateTime.now(),
      ));
    }
  }

  void _listEventsForDay(DateTime day, String label) {
    final events = LocalDB.getByDay(day);

    if (events.isEmpty) {
      _addMessage(ChatMessage(
        role: "ia",
        text: "No tienes nada agendado para $label 📭",
        createdAt: DateTime.now(),
      ));
      return;
    }

    final buffer = StringBuffer("Eventos para $label:\n\n");
    for (var e in events) {
      final timeStr = DateFormat('h:mm a', 'es_ES').format(e.dateTime);
      buffer.writeln("🔸 $timeStr - ${e.title}");
    }

    _addMessage(ChatMessage(
      role: "ia",
      text: buffer.toString().trim(),
      createdAt: DateTime.now(),
    ));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0A0E27),
      appBar: AppBar(
        backgroundColor: const Color(0xFF1A1F3A),
        elevation: 0,
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.blue.withOpacity(0.2),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(Icons.psychology, color: Colors.blue),
            ),
            const SizedBox(width: 12),
            const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text("Mi IA Personal", style: TextStyle(fontSize: 18)),
                Text(
                  "Siempre aprendiendo de ti",
                  style: TextStyle(fontSize: 12, color: Colors.grey),
                ),
              ],
            ),
          ],
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: messages.isEmpty
                ? _buildEmptyState()
                : ListView.builder(
              controller: _scrollController,
              padding: const EdgeInsets.all(16),
              itemCount: messages.length,
              itemBuilder: (context, i) => _buildMessage(messages[i]),
            ),
          ),
          _buildInputBar(),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.wb_sunny_outlined,
            size: 80,
            color: Colors.blue.withOpacity(0.3),
          ).animate(onPlay: (controller) => controller.repeat())
              .shimmer(duration: 2000.ms),
          const SizedBox(height: 20),
          Text(
            "¡Hola! Soy tu asistente personal",
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.bold,
              color: Colors.white.withOpacity(0.9),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            "Puedes hablarme o escribirme",
            style: TextStyle(
              fontSize: 16,
              color: Colors.white.withOpacity(0.6),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMessage(ChatMessage msg) {
    final isMe = msg.role == "me";

    return Align(
      alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.75,
        ),
        decoration: BoxDecoration(
          gradient: isMe
              ? const LinearGradient(
            colors: [Color(0xFF667EEA), Color(0xFF764BA2)],
          )
              : null,
          color: isMe ? null : const Color(0xFF1E2746),
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(20),
            topRight: const Radius.circular(20),
            bottomLeft: isMe ? const Radius.circular(20) : Radius.zero,
            bottomRight: isMe ? Radius.zero : const Radius.circular(20),
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.2),
              blurRadius: 8,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Text(
          msg.text,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 15,
            height: 1.4,
          ),
        ),
      ).animate().fadeIn(duration: 300.ms).slideX(begin: isMe ? 0.2 : -0.2),
    );
  }

  Widget _buildInputBar() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF1A1F3A),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.3),
            blurRadius: 10,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              decoration: BoxDecoration(
                color: const Color(0xFF0A0E27),
                borderRadius: BorderRadius.circular(25),
                border: Border.all(
                  color: Colors.blue.withOpacity(0.3),
                  width: 1.5,
                ),
              ),
              child: TextField(
                controller: _controller,
                style: const TextStyle(color: Colors.white),
                decoration: const InputDecoration(
                  hintText: "Escribe o habla...",
                  hintStyle: TextStyle(color: Colors.grey),
                  border: InputBorder.none,
                ),
                onSubmitted: (_) => send(),
              ),
            ),
          ),
          const SizedBox(width: 8),
          GestureDetector(
            onTapDown: (_) => _startListening(),
            onTapUp: (_) => _stopListening(),
            onTapCancel: () => _stopListening(),
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                gradient: isListening
                    ? const LinearGradient(
                  colors: [Colors.red, Colors.redAccent],
                )
                    : const LinearGradient(
                  colors: [Color(0xFF667EEA), Color(0xFF764BA2)],
                ),
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: (isListening ? Colors.red : Colors.blue)
                        .withOpacity(0.5),
                    blurRadius: 12,
                    spreadRadius: 2,
                  ),
                ],
              ),
              child: Icon(
                isListening ? Icons.mic : Icons.mic_none,
                color: Colors.white,
                size: 24,
              ),
            ).animate(onPlay: (controller) {
              if (isListening) controller.repeat();
            }).scale(duration: 800.ms),
          ),
          const SizedBox(width: 8),
          GestureDetector(
            onTap: send,
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF667EEA), Color(0xFF764BA2)],
                ),
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: Colors.blue.withOpacity(0.5),
                    blurRadius: 12,
                    spreadRadius: 2,
                  ),
                ],
              ),
              child: const Icon(Icons.send, color: Colors.white, size: 24),
            ),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    _scrollController.dispose();
    _speech.stop();
    super.dispose();
  }
}
