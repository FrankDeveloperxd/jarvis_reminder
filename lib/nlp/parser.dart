import '../models/activity.dart';

class ParseResult {
  final Activity? activity;
  final String? error;
  final String? reply;
  final String? command; // "list_today", "list_tomorrow", etc.

  ParseResult.success(this.activity)
      : error = null,
        reply = null,
        command = null;

  ParseResult.fail(this.error)
      : activity = null,
        reply = null,
        command = null;

  ParseResult.chat(this.reply)
      : activity = null,
        error = null,
        command = null;

  ParseResult.command(this.command, this.reply)
      : activity = null,
        error = null;
}

class Parser {
  // Regex mejorados
  static final RegExp reTime = RegExp(
    r'(\d{1,2})(?::(\d{2}))?\s*(am|pm|hs)?',
    caseSensitive: false,
  );

  static final RegExp reAgendaKeywords = RegExp(
    r'\b(reunión|reunion|tarea|recordar|recordatorio|cita|evento|clase|entrenar|entreno|estudiar|examen|ir|hacer|pagar|comprar|visitar|llamar|agendar|agenda)\b',
    caseSensitive: false,
    unicode: true,
  );

  static ParseResult parse(String text) {
    final raw = text.trim();
    if (raw.isEmpty) return ParseResult.fail("Escribe algo");

    final lower = raw.toLowerCase();

    // 1) Comandos especiales (listar eventos)
    final cmdResult = _tryCommand(lower);
    if (cmdResult != null) return cmdResult;

    // 2) Chat natural
    final chatReply = _tryChatReply(lower);
    if (chatReply != null) return ParseResult.chat(chatReply);

    // 3) ¿Parece tarea/evento?
    final seemsAgenda = reTime.hasMatch(lower) ||
        _hasDateKeyword(lower) ||
        reAgendaKeywords.hasMatch(lower);

    if (!seemsAgenda) {
      return ParseResult.chat(_fallbackChat(lower));
    }

    // 4) Parsear fecha y hora
    final dateTime = _extractDateTime(lower, raw);
    if (dateTime == null) {
      return ParseResult.fail("No pude entender la fecha/hora");
    }

    // 5) Extraer título
    String title = _extractTitle(raw, lower);
    if (title.isEmpty) title = "Recordatorio";

    final id = DateTime.now().millisecondsSinceEpoch.toString();

    return ParseResult.success(Activity(
      id: id,
      title: title,
      dateTime: dateTime,
      rawText: raw,
    ));
  }

  // ==================== COMANDOS ====================
  static ParseResult? _tryCommand(String lower) {
    // "qué tengo hoy", "eventos de hoy", "lista hoy"
    if (RegExp(r'\b(qu[eé]\s+(tengo|hay)|eventos?|lista)\s+(hoy|para\s+hoy)\b',
            unicode: true, caseSensitive: false)
        .hasMatch(lower)) {
      return ParseResult.command("list_today", null);
    }

    // "qué tengo mañana", "eventos mañana"
    if (RegExp(r'\b(qu[eé]\s+(tengo|hay)|eventos?|lista)\s+(ma[ñn]ana|para\s+ma[ñn]ana)\b',
            unicode: true, caseSensitive: false)
        .hasMatch(lower)) {
      return ParseResult.command("list_tomorrow", null);
    }

    return null;
  }

  // ==================== FECHA/HORA ====================
  static DateTime? _extractDateTime(String lower, String raw) {
    DateTime now = DateTime.now();
    DateTime targetDay = DateTime(now.year, now.month, now.day);

    // Detectar día
    targetDay = _extractDay(lower, targetDay);

    // Detectar hora
    int hour = 20; // default: 8pm
    int minute = 0;

    final match = reTime.firstMatch(lower);
    if (match != null) {
      hour = int.parse(match.group(1)!);
      minute = match.group(2) != null ? int.parse(match.group(2)!) : 0;
      final ampm = match.group(3)?.toLowerCase();

      if (ampm == "pm" && hour < 12) hour += 12;
      if (ampm == "am" && hour == 12) hour = 0;

      hour = hour.clamp(0, 23);
      minute = minute.clamp(0, 59);
    }

    return DateTime(
      targetDay.year,
      targetDay.month,
      targetDay.day,
      hour,
      minute,
    );
  }

  static DateTime _extractDay(String lower, DateTime base) {
    // "hoy" - ya es base
    if (RegExp(r'\bhoy\b', unicode: true).hasMatch(lower)) {
      return base;
    }

    // "mañana", "mñn", "tmrw"
    if (RegExp(r'\b(ma[ñn]ana|m[ñn]n|tmrw)\b', unicode: true).hasMatch(lower)) {
      return base.add(const Duration(days: 1));
    }

    // "pasado mañana", "pasado mñn"
    if (RegExp(r'\b(pasad[oa]\s+ma[ñn]ana|pasad[oa]\s+m[ñn]n)\b', unicode: true)
        .hasMatch(lower)) {
      return base.add(const Duration(days: 2));
    }

    // Días de la semana
    final weekdayMatch = RegExp(
      r'\b(el\s+)?(lunes|martes|mi[eé]rcoles|jueves|viernes|s[aá]bado|domingo)\b',
      unicode: true,
    ).firstMatch(lower);

    if (weekdayMatch != null) {
      final dayName = weekdayMatch.group(2)!;
      return _getNextWeekday(base, dayName);
    }

    // Fecha específica: "29 de diciembre", "29/12", "29-12"
    final dateMatch = RegExp(
      r'(\d{1,2})\s*(?:de\s+)?([a-záéíóú]+|\d{1,2})',
      unicode: true,
    ).firstMatch(lower);

    if (dateMatch != null) {
      final day = int.parse(dateMatch.group(1)!);
      final monthStr = dateMatch.group(2)!;
      
      int? month;
      if (RegExp(r'^\d+$').hasMatch(monthStr)) {
        month = int.parse(monthStr);
      } else {
        month = _parseMonthName(monthStr);
      }

      if (month != null && day > 0 && day <= 31) {
        int year = base.year;
        // Si la fecha ya pasó este año, usar el próximo
        final tentative = DateTime(year, month, day);
        if (tentative.isBefore(base)) {
          year++;
        }
        return DateTime(year, month, day);
      }
    }

    return base;
  }

  static DateTime _getNextWeekday(DateTime from, String dayName) {
    const weekdays = {
      'lunes': 1,
      'martes': 2,
      'miércoles': 3,
      'miercoles': 3,
      'jueves': 4,
      'viernes': 5,
      'sábado': 6,
      'sabado': 6,
      'domingo': 7,
    };

    final targetWeekday = weekdays[dayName.toLowerCase()] ?? 1;
    final currentWeekday = from.weekday;

    int daysToAdd = targetWeekday - currentWeekday;
    if (daysToAdd <= 0) daysToAdd += 7; // Próxima semana

    return from.add(Duration(days: daysToAdd));
  }

  static int? _parseMonthName(String name) {
    const months = {
      'enero': 1,
      'febrero': 2,
      'marzo': 3,
      'abril': 4,
      'mayo': 5,
      'junio': 6,
      'julio': 7,
      'agosto': 8,
      'septiembre': 9,
      'octubre': 10,
      'noviembre': 11,
      'diciembre': 12,
    };
    return months[name.toLowerCase()];
  }

  static bool _hasDateKeyword(String lower) {
    return RegExp(
      r'\b(hoy|ma[ñn]ana|m[ñn]n|pasad[oa]|lunes|martes|mi[eé]rcoles|jueves|viernes|s[aá]bado|domingo|\d{1,2}\s*de\s+[a-záéíóú]+|\d{1,2}/\d{1,2})\b',
      unicode: true,
    ).hasMatch(lower);
  }

  // ==================== TÍTULO ====================
  static String _extractTitle(String raw, String lower) {
    var title = raw;

    // Quitar palabras de tiempo
    title = title.replaceAll(
      RegExp(
        r'\b(hoy|ma[ñn]ana|m[ñn]n|pasad[oa]\s+ma[ñn]ana|pasad[oa]\s+m[ñn]n|el\s+)?(lunes|martes|mi[eé]rcoles|jueves|viernes|s[aá]bado|domingo)\b',
        unicode: true,
        caseSensitive: false,
      ),
      '',
    );

    title = title.replaceAll(reTime, '');
    title = title.replaceAll(
      RegExp(r'\d{1,2}\s*(?:de\s+)?[a-záéíóú]+', unicode: true),
      '',
    );
    title = title.replaceAll(RegExp(r'\s{2,}'), ' ').trim();

    // Capitalizar primera letra
    if (title.isNotEmpty) {
      title = title[0].toUpperCase() + title.substring(1);
    }

    return title;
  }

  // ==================== CHAT ====================
  static String? _tryChatReply(String lower) {
    if (RegExp(r'^\s*(hola+|buenas+|hey+|holi+|ey+)\s*$', unicode: true)
        .hasMatch(lower)) {
      return "¡Hola! 😊 ¿Qué tal? ¿Quieres que te ayude con algo?";
    }

    if (RegExp(r'\b(c[oó]mo\s+est[aá]s|qu[eé]\s+tal|todo\s+bien)\b', unicode: true)
        .hasMatch(lower)) {
      return "¡Bien! 😄 ¿Y tú? Cuéntame, ¿qué necesitas?";
    }

    if (RegExp(r'\b(gracias|thx|thanks)\b', unicode: true).hasMatch(lower)) {
      return "¡De nada! 😊 Siempre aquí para ayudarte.";
    }

    if (RegExp(r'\b(buenos?\s+d[ií]as)\b', unicode: true).hasMatch(lower)) {
      return "¡Buenos días! ☀️ ¿Qué tienes planeado hoy?";
    }

    if (RegExp(r'\b(buenas?\s+tardes)\b', unicode: true).hasMatch(lower)) {
      return "¡Buenas tardes! 🌤️ ¿En qué te ayudo?";
    }

    if (RegExp(r'\b(buenas?\s+noches)\b', unicode: true).hasMatch(lower)) {
      return "¡Buenas noches! 🌙 ¿Algo que agendar para mañana?";
    }

    return null;
  }

  static String _fallbackChat(String lower) {
    if (lower.length <= 3) return "¿Me dices un poco más? 😅";

    if (lower.contains("?")) {
      return "Interesante pregunta... Si quieres agendar algo, solo dímelo. Ejemplo: 'mañana 7pm reunión'";
    }

    return "Entiendo. Si quieres crear un recordatorio, puedes decirme: 'el lunes 3pm clase' o 'mañana pagar internet'";
  }

  // ==================== HELPERS PUBLICOS ====================
  // Extrae SOLO el día (si puede) usando tu lógica existente
  static DateTime? tryExtractDayOnly(String text) {
    final lower = text.toLowerCase().trim();
    final now = DateTime.now();
    final base = DateTime(now.year, now.month, now.day);
    final day = _extractDay(lower, base);
    return DateTime(day.year, day.month, day.day);
  }

  // Extrae SOLO hora/minuto (si puede)
  static (int, int)? tryExtractTimeOnly(String text) {
    final lower = text.toLowerCase().trim();
    final match = reTime.firstMatch(lower);
    if (match == null) return null;

    int hour = int.parse(match.group(1)!);
    int minute = match.group(2) != null ? int.parse(match.group(2)!) : 0;
    final ampm = match.group(3)?.toLowerCase();

    if (ampm == "pm" && hour < 12) hour += 12;
    if (ampm == "am" && hour == 12) hour = 0;

    hour = hour.clamp(0, 23);
    minute = minute.clamp(0, 59);

    return (hour, minute);
  }

}

