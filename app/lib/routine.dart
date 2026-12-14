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
