import '../models/activity.dart';
import '../models/draft_activity.dart';
import '../nlp/parser.dart';

class ConversationReply {
  final String text;
  final Activity? activity;
  final String? command;

  ConversationReply({
    required this.text,
    this.activity,
    this.command,
  });
}

class ConversationManager {
  DraftActivity? _draft;

  bool get hasDraft => _draft != null;

  ConversationReply handle(String userText) {
    final raw = userText.trim();
    if (raw.isEmpty) {
      return ConversationReply(text: "Dime algo 😅");
    }

    // Si hay borrador activo: seguimos “modo preguntas”
    if (_draft != null) {
      return _continueDraft(raw);
    }

    // Si no hay borrador: intentamos parse normal
    final result = Parser.parse(raw);

    // Comandos
    if (result.command != null) {
      return ConversationReply(
        text: "",
        command: result.command,
      );
    }

    // Chat normal
    if (result.reply != null) {
      return ConversationReply(text: result.reply!);
    }

    // Si no pudo crear Activity, iniciamos borrador y preguntamos
    if (result.activity == null) {
      _draft = DraftActivity(rawText: raw);
      return ConversationReply(
        text:
        "No lo entendí del todo 🤔\n¿Eso es un recordatorio? Si sí, dime el título (ej: 'reunión con Juan').",
      );
    }

    // Si sí creó activity, antes de agendar podemos validar cosas
    // (por ahora: agendamos directo)
    return ConversationReply(
      text: "✅ Listo, lo agendo.",
      activity: result.activity!,
    );
  }

  ConversationReply _continueDraft(String raw) {
    final d = _draft!;

    // 1) Pedimos título primero
    if (!d.hasTitle) {
      d.title = raw;
      return ConversationReply(
        text: "Perfecto.\n¿Para qué día es? (hoy, mañana, lunes, 29/12)",
      );
    }

    // 2) Luego pedimos día
    if (!d.hasDay) {
      final day = Parser.tryExtractDayOnly(raw);
      if (day == null) {
        return ConversationReply(
          text:
          "No entendí el día 😅\nDime: hoy, mañana, lunes, o una fecha como 29/12.",
        );
      }
      d.day = day;
      return ConversationReply(
        text: "Listo.\n¿A qué hora? (10am, 7pm, 18:30, etc.)",
      );
    }

    // 3) Luego pedimos hora
    if (!d.hasTime) {
      final hm = Parser.tryExtractTimeOnly(raw);
      if (hm == null) {
        return ConversationReply(
          text:
          "No entendí la hora 😅\nPrueba: 10am, 7pm, 18:30.",
        );
      }
      d.hour = hm.$1;
      d.minute = hm.$2;
    }

    // Si está completo -> Activity
    final dt = d.buildDateTime();
    if (dt == null) {
      return ConversationReply(text: "Me faltó algo… ¿me repites?");
    }

    final id = DateTime.now().millisecondsSinceEpoch.toString();
    final activity = Activity(
      id: id,
      title: d.title!.trim(),
      dateTime: dt,
      rawText: d.rawText,
    );

    _draft = null; // limpiar borrador
    return ConversationReply(
      text: "✅ Perfecto. Ya quedó agendado.",
      activity: activity,
    );
  }
}
