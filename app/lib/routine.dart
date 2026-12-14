import 'model.dart';
import 'planning.dart';

Draft? parseAppointment(String input, int calendar, DateTime now) {
  final match = RegExp(
    r'^(.+?)\s+(hoje|amanh[ãa]|segunda(?:-feira)?|ter[çc]a(?:-feira)?|quarta(?:-feira)?|quinta(?:-feira)?|sexta(?:-feira)?|s[áa]bado|domingo|\d{1,2}/\d{1,2}(?:/\d{4})?)(?:\s+[àa]s)?\s+(\d{1,2})(?:(?:[h:](\d{2}))|h)?(?:\s+por\s+(\d+)\s*(min|h))?(?:\s+em\s+(.+))?$',
    caseSensitive: false,
  ).firstMatch(input.trim());
  if (match == null) return null;
  final date = match[2]!.toLowerCase(),
      hour = int.parse(match[3]!),
      minute = int.parse(match[4] ?? '0');
  final duration =
      (int.tryParse(match[5] ?? '60') ?? 0) *
      (match[6]?.toLowerCase() == 'h' ? 60 : 1);
  if (hour > 23 || minute > 59 || duration < 1 || duration > 1440) return null;
  var d = plusDays(dayOnly(now), date.startsWith('amanh') ? 1 : 0);
  final weekday =
      [
        'segunda',
        'terça',
        'quarta',
        'quinta',
        'sexta',
        'sábado',
        'domingo',
      ].indexOf(
        date
            .split('-')
            .first
            .replaceAll('terca', 'terça')
            .replaceAll('sabado', 'sábado'),
      ) +
      1;
  if (weekday > 0) {
    final delta = (weekday - now.weekday) % 7;
    d = plusDays(d, delta == 0 ? 7 : delta);
  }
  if (date.contains('/')) {
    final p = date.split('/').map(int.parse).toList();
    final year = p.length == 3
        ? p[2]
        : now.year +
              ((p[1] < now.month || p[1] == now.month && p[0] < now.day)
                  ? 1
                  : 0);
    d = DateTime(year, p[1], p[0]);
    if (year < 1900 || year > 2100 || d.month != p[1] || d.day != p[0]) {
      return null;
    }
  }
  final start = DateTime(d.year, d.month, d.day, hour, minute);
  if (start.hour != hour) return null;
  return Draft(
    calendar,
    match[1]!.trim(),
    match[7] ?? '',
    start,
    start.add(Duration(minutes: duration)),
    false,
  );
}

// A long meeting may overlap several mutually disjoint shorter meetings.
List<CalEvent> conflictingEvents(Iterable<CalEvent> events) {
  final ordered = events.where((e) => e.end.isAfter(e.start)).toList()
    ..sort((a, b) => a.start.compareTo(b.start));
  final hits = <CalEvent>{};
  CalEvent? furthest;
  for (final e in ordered) {
    if (furthest != null && furthest.end.isAfter(e.start)) {
      hits.addAll([furthest, e]);
    }
    if (furthest == null || furthest.end.isBefore(e.end)) furthest = e;
  }
  return ordered.where(hits.contains).toList();
}

DateTime? freeSlot(
  List<CalEvent> events,
  DateTime day,
  DateTime now,
  int from,
  int until,
  int minutes,
  int buffer,
) => freeSlots(events, day, now, from, until, minutes, buffer).firstOrNull;

Iterable<DateTime> freeSlots(
  List<CalEvent> events,
  DateTime day,
  DateTime now,
  int from,
  int until,
  int minutes,
  int buffer,
) sync* {
  final end = DateTime(day.year, day.month, day.day, until);
  var t = DateTime(day.year, day.month, day.day, from);
  final gap = Duration(minutes: buffer);
  final length = Duration(minutes: minutes);
  final relevant = events
      .where(
        (e) => e.end.isAfter(t.subtract(gap)) && e.start.isBefore(end.add(gap)),
      )
      .toList();
  while (!t.add(length).isAfter(end)) {
    if (!t.isBefore(now) &&
        !relevant.any(
          (e) =>
              e.start.isBefore(t.add(length).add(gap)) &&
              e.end.isAfter(t.subtract(gap)),
        )) {
      yield t;
    }
    t = t.add(const Duration(minutes: 15));
  }
}

int occupiedMinutes(Iterable<CalEvent> events, DateTime day) {
  final end = plusDays(day, 1);
  DateTime cursor = day;
  int minutes = 0;
  for (final e in events.toList()..sort((a, b) => a.start.compareTo(b.start))) {
    if (!e.end.isAfter(cursor) || !e.start.isBefore(end)) continue;
    final stop = e.end.isAfter(end) ? end : e.end;
    minutes += stop
        .difference(cursor.isAfter(e.start) ? cursor : e.start)
        .inMinutes;
    cursor = stop;
  }
  return minutes;
}

int? cents(String value) {
  if (!RegExp(r'^\d{1,8}([,.]\d{1,2})?$').hasMatch(value.trim())) return null;
  final parts = value.trim().replaceAll(',', '.').split('.');
  return int.parse(parts.first) * 100 +
      (parts.length == 2 ? int.parse(parts.last.padRight(2, '0')) : 0);
}

String money(int amount) => 'R\$ ${amount ~/ 100},${pad(amount % 100)}';

List<List<CalEvent>> itineraries(List<CalEvent> items) {
  final list = <List<CalEvent>>[];
  DateTime? last;
  for (final e
      in items.where((e) => e.type.key == 'travel').toList()
        ..sort((a, b) => a.start.compareTo(b.start))) {
    if (last == null || daysBetween(last, e.startDay) > 1) list.add([]);
    list.last.add(e);
    if (last == null || e.lastDay.isAfter(last)) last = e.lastDay;
  }
  return list;
}

List<Map> plannerCalendars(List<Map> writable, Set<int>? selected) => writable
    .where((c) => selected == null || selected.contains(c['id']))
    .toList();

List<Map> preferredCalendars(List<Map> calendars, Map? preferred) {
  if (preferred == null) return calendars;
  final match = calendars
      .where(
        (c) =>
            c['id'] == preferred['id'] && c['account'] == preferred['account'],
      )
      .firstOrNull;
  return match == null
      ? calendars
      : [match, ...calendars.where((c) => c != match)];
}

List<String> preparationFor(CalEvent e) {
  final text = '${e.title} ${e.desc}'.toLowerCase();
  return [
    if (RegExp('voo|flight|aeroporto|embarque').hasMatch(text)) ...[
      'Fazer check-in',
      'Separar documento e cartão de embarque',
      'Conferir franquia de bagagem',
    ],
    if (RegExp('auditoria|visita t[ée]cnica').hasMatch(text)) ...[
      'Revisar documentação',
      'Confirmar acesso com o responsável',
    ],
    if (e.days > 1 || RegExp('hotel|hospedagem').hasMatch(text))
      'Confirmar hospedagem',
    'Planejar o deslocamento',
    'Conferir horário de saída',
  ];
}

/// Normaliza somente o trecho de horário. A frase original segue intacta para o Muse.
Draft? spokenAppointment(String words, int calendar, DateTime now) {
  var phrase = words
      .trim()
      .replaceFirst(
        RegExp(
          r'^(?:(?:oi|olá)[, ]+)?(?:muse[, ]+)?(?:marque|agende|marcar|agendar|adicionar|adicione|criar|crie|coloque)\s+(?:(?:uma?|o|a)\s+)?',
          caseSensitive: false,
        ),
        '',
      )
      .replaceAll(RegExp(r'[,.!?]+$'), '')
      .replaceAll(RegExp(r',\s+'), ' ')
      .replaceAll(RegExp(r'\s+'), ' ');
  phrase = phrase.replaceFirst(
    RegExp(
      r'\s+(?:na|no)\s+(?=(?:segunda|terça|quarta|quinta|sexta|sábado|domingo)\b)',
      caseSensitive: false,
    ),
    ' ',
  );
  phrase = phrase
      .replaceFirst(RegExp(r'\bmeio[- ]dia\b', caseSensitive: false), '12h')
      .replaceFirst(RegExp(r'\bmeia[- ]noite\b', caseSensitive: false), '0h')
      .replaceAllMapped(
        RegExp(
          r'\bpor (uma hora e meia|uma hora|duas horas|meia hora)\b',
          caseSensitive: false,
        ),
        (m) => switch (m[1]!.toLowerCase()) {
          'uma hora e meia' => 'por 90 min',
          'uma hora' => 'por 60 min',
          'duas horas' => 'por 120 min',
          _ => 'por 30 min',
        },
      )
      .replaceAllMapped(
        RegExp(r'\bpor (\d+) (minutos?|horas?)\b', caseSensitive: false),
        (m) =>
            'por ${m[1]} ${m[2]!.toLowerCase().startsWith("h") ? "h" : "min"}',
      );
  const numbers = [
    'zero',
    'uma',
    'duas',
    'três',
    'quatro',
    'cinco',
    'seis',
    'sete',
    'oito',
    'nove',
    'dez',
    'onze',
    'doze',
    'treze',
    'quatorze',
    'quinze',
    'dezesseis',
    'dezessete',
    'dezoito',
    'dezenove',
    'vinte',
    'vinte e uma',
    'vinte e duas',
    'vinte e três',
  ];
  final time = RegExp(
    r'(^|\s)(\d{1,2}|vinte e (?:uma|duas|três)|[a-zêéçã]+)(?:(?::|h)(\d{2})|h| horas?)?(?: e (meia|quinze|trinta|quarenta e cinco|\d{1,2})(?: minutos?)?)?(?: (?:da|de) (manhã|manha|tarde|noite))?(?=\s+(?:por|em|na|no)\s|$)',
    caseSensitive: false,
  );
  final tail = RegExp(
    r'\s+(?:hoje|amanh[ãa]|segunda|ter[çc]a|quarta|quinta|sexta|s[áa]bado|domingo|\d{1,2}/\d{1,2})(?:-feira)?(?:/\d{4})?\s+(?:[àa]s?\s+)?',
    caseSensitive: false,
  ).firstMatch(phrase);
  if (tail == null) return parseAppointment(phrase, calendar, now);
  final prefix = phrase
      .substring(0, tail.end)
      .replaceFirst(RegExp(r' [àa]s? $', caseSensitive: false), ' ');
  phrase =
      prefix +
      phrase.substring(tail.end).replaceFirstMapped(time, (m) {
        final word = m[2]!.toLowerCase();
        var hour = int.tryParse(word) ?? numbers.indexOf(word);
        if (hour < 0 || hour > 23) return m[0]!;
        final period = m[5]?.toLowerCase();
        if (period != null && hour <= 12) {
          if (period == 'tarde' || period == 'noite') {
            if (hour < 12) hour += 12;
          } else if (hour == 12) {
            hour = 0;
          }
        }
        final minute =
            m[3] ??
            switch (m[4]?.toLowerCase()) {
              'meia' || 'trinta' => '30',
              'quinze' => '15',
              'quarenta e cinco' => '45',
              final raw => (raw ?? '00').padLeft(2, '0'),
            };
        return '${m[1]}$hour:$minute';
      });
  phrase = phrase.replaceFirstMapped(
    RegExp(r'(:\d{2}(?: por \d+ (?:min|h))?) (?:na|no) ', caseSensitive: false),
    (m) => '${m[1]} em ',
  );
  return parseAppointment(phrase, calendar, now);
}

List<DateTime> suggestedTimes(
  List<CalEvent> events,
  DateTime begin,
  DateTime end,
  DateTime now, {
  required int from,
  required int until,
  required int buffer,
  required bool business,
  required DateTime? loadedFrom,
  required DateTime? loadedUntil,
  String? except,
}) {
  final duration = end.difference(begin);
  if (loadedFrom == null ||
      loadedUntil == null ||
      duration.inSeconds <= 0 ||
      duration.inMinutes > 1440) {
    return [];
  }
  final filtered = events.where((e) => e.id != except).toList();
  final result = <DateTime>[];
  final first = begin.isAfter(now) ? begin : now;
  for (var i = 0; i < 7; i++) {
    final day = plusDays(dayOnly(first), i);
    if (day.isBefore(loadedFrom) ||
        !day.isBefore(loadedUntil) ||
        (business && day.weekday > 5)) {
      continue;
    }
    final lower = result.isEmpty
        ? first
        : result.last.add(const Duration(minutes: 30));
    final slot = freeSlot(
      filtered,
      day,
      lower,
      from,
      until,
      (duration.inMilliseconds / 60000).ceil(),
      buffer,
    );
    if (slot == null) continue;
    result.add(slot);
    if (result.length == 3) break;
  }
  return result;
}

int routineScene(int hour, bool complete) {
  if (complete) return 3;
  if (hour < 6 || hour >= 18) return 2;
  return hour < 12 ? 0 : 1;
}
