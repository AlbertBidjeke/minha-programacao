import 'package:material_ui/material_ui.dart';

import 'model.dart';
import 'design.dart';
import 'planning.dart';
import 'routine.dart';
import 'widgets.dart';

typedef TimeChange = void Function(
  CalEvent event,
  DateTime begin,
  DateTime end,
);
typedef GapTap = void Function(DateTime begin, DateTime end);

String elapsedLabel(int minutes) {
  final h = minutes ~/ 60, m = minutes % 60;
  return [if (h > 0) '${h}h', if (m != 0 || h == 0) '$m min'].join(' ');
}

String countdown(CalEvent e, DateTime now) {
  if (e.allDay) {
    final days = daysBetween(now, e.start);
    return e.covers(dayOnly(now))
        ? 'Dia inteiro'
        : days == 1
        ? 'Amanhã'
        : 'Em $days dias';
  }
  if (!e.start.isAfter(now)) return 'Em andamento';
  final minutes = (e.start.difference(now).inMilliseconds / 60000).ceil();
  return minutes >= 1440
      ? 'Em ${minutes ~/ 1440}d ${(minutes % 1440) ~/ 60}h'
      : 'Em ${elapsedLabel(minutes)}';
}

List<(DateTime, DateTime)> gapsFor(
  Iterable<CalEvent> events,
  DateTime day,
  int from,
  int until,
) {
  final result = <(DateTime, DateTime)>[];
  var cursor = DateTime(day.year, day.month, day.day, from);
  final stop = DateTime(day.year, day.month, day.day, until);
  for (final e in events.toList()..sort((a, b) => a.start.compareTo(b.start))) {
    if (!e.end.isAfter(cursor) || !e.end.isAfter(e.start)) continue;
    if (!e.start.isBefore(stop)) break;
    if (e.start.isAfter(cursor)) result.add((cursor, e.start));
    cursor = e.end;
  }
  if (cursor.isBefore(stop)) result.add((cursor, stop));
  return result;
}

String dayBrief(
  List<CalEvent> items,
  DateTime day,
  int from,
  int until, {
  DateTime? now,
}) {
  final list = items.where((e) => e.covers(day)).toList();
  final minutes = gapsFor(list, day, from, until).fold<int>(
    0,
    (a, g) =>
        a +
        (now != null && now.isAfter(g.$1)
            ? g.$2.difference(now).inMinutes.clamp(0, 1440)
            : g.$2.difference(g.$1).inMinutes),
  );
  final count = list.isEmpty
      ? 'Sem compromissos'
      : list.length == 1
      ? '1 compromisso'
      : '${list.length} compromissos';
  return '$count · ${minutes == 0 ? "sem intervalo" : "${elapsedLabel(minutes)} livres"} entre ${from}h e ${until}h';
}

(DateTime, DateTime) adjustTime(CalEvent event, int steps, bool resize) {
  final delta = Duration(minutes: 15 * steps);
  final begin = resize ? event.start : event.start.add(delta);
  var end = event.end.add(delta);
  if (!end.isAfter(begin)) end = begin.add(const Duration(minutes: 15));
  return (begin, end);
}

class DayTimeline extends StatelessWidget {
  final DateTime day, now;
  final List<CalEvent> events;
  final int from, until;
  final ValueChanged<CalEvent> open;
  final TimeChange? change;
  final GapTap? create;
  final String? featured;
  final bool editing;
  const DayTimeline({
    super.key,
    required this.day,
    required this.now,
    required this.events,
    required this.open,
    this.change,
    this.create,
    this.from = 9,
    this.until = 18,
    this.featured,
    this.editing = true,
  });

  @override
  Widget build(BuildContext context) {
    final list = events.where((e) => e.covers(day)).toList();
    final conflicts = conflictingEvents(list).toSet();
    final upcoming = sameDay(day, now)
        ? list.where((x) => !x.allDay && x.start.isAfter(now)).firstOrNull
        : null;
    final entries = <(DateTime, Widget)>[];
    for (final e in list) {
      entries.add((
        e.start,
        _EventLine(
          key: ValueKey(e.id),
          current:
              sameDay(day, now) &&
              !e.allDay &&
              !now.isBefore(e.start) &&
              now.isBefore(e.end),
          editing: editing,
          badge: e == upcoming ? countdown(e, now) : null,
          event: e,
          open: open,
          change: e.allDay ? null : change,
          conflict: conflicts.contains(e),
          featured: featured == e.id && !e.start.isAfter(now),
        ),
      ));
    }
    for (final (a, b) in gapsFor(list, day, from, until)) {
      final current = !now.isBefore(a) && now.isBefore(b);
      final start = current
          ? DateTime(now.year, now.month, now.day, now.hour, now.minute + 1)
          : a;
      if (!b.isAfter(start)) continue;
      final enabled = create != null && b.isAfter(now);
      entries.add((
        current ? now.add(const Duration(seconds: 1)) : a,
        InkWell(
          onTap: enabled ? () => create!(start, b) : null,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 11),
            child: Row(
              children: [
                SizedBox(
                  width: AgendaRow.axis(context) - 6,
                  child: Text(
                    hm(start),
                    style: TextStyle(color: fgSoft, fontSize: 13),
                  ),
                ),
                Icon(Icons.circle_outlined, size: 12, color: fgSoft),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Livre até ${hm(b)} · ${elapsedLabel(b.difference(start).inMinutes)}',
                    style: TextStyle(color: fgSoft, fontSize: 13),
                  ),
                ),
                if (enabled) Icon(Icons.add, size: 20, color: gold),
              ],
            ),
          ),
        ),
      ));
    }
    if (editing && sameDay(day, now)) {
      entries.add((
        now,
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(
            children: [
              SizedBox(
                width: AgendaRow.axis(context) - 6,
                child: Text(
                  hm(now),
                  style: TextStyle(
                    color: gold,
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              Icon(Icons.circle, size: 12, color: gold),
              Expanded(child: Divider(color: gold)),
              Text(
                ' Agora',
                style: TextStyle(
                  color: gold,
                  fontWeight: FontWeight.w600,
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ),
      ));
    }
    entries.sort((a, b) => a.$1.compareTo(b.$1));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          dayBrief(list, day, from, until, now: sameDay(day, now) ? now : null),
          style: TextStyle(fontSize: 13, color: fgSoft),
        ),
        const SizedBox(height: 8),
        Stack(
          children: [
            Positioned(
              left: AgendaRow.axis(context) - .5,
              top: 0,
              bottom: 0,
              child: ColoredBox(
                color: fg.withValues(alpha: .17),
                child: const SizedBox(width: 1),
              ),
            ),
            Column(children: [for (final row in entries) row.$2]),
          ],
        ),
      ],
    );
  }
}

class _EventLine extends StatefulWidget {
  final bool editing, current;
  final String? badge;
  final CalEvent event;
  final ValueChanged<CalEvent> open;
  final TimeChange? change;
  final bool conflict, featured;
  const _EventLine({
    required this.editing,
    required this.current,
    required this.badge,
    super.key,
    required this.event,
    required this.open,
    this.change,
    required this.conflict,
    required this.featured,
  });
  @override
  State<_EventLine> createState() => _EventLineState();
}

class _EventLineState extends State<_EventLine> {
  bool expanded = false;
  double offset = 0;
  bool? resizing;
  int get steps => (offset / 18).round();
  Widget handle(bool resize) => Semantics(
    label: resize ? 'Ajustar duração' : 'Mudar horário',
    onIncrease: () => applyChange(1, resize),
    onDecrease: () => applyChange(-1, resize),
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onVerticalDragStart: (_) => setState(() {
        resizing = resize;
        offset = 0;
      }),
      onVerticalDragUpdate: (d) => setState(() => offset += d.delta.dy),
      onVerticalDragCancel: () => setState(() => resizing = null),
      onVerticalDragEnd: (_) {
        final amount = steps;
        setState(() => resizing = null);
        if (amount != 0) applyChange(amount, resize);
      },
      child: Tooltip(
        message: resize
            ? 'Arraste para ajustar a duração'
            : 'Arraste para mudar o horário',
        child: SizedBox(
          width: 44,
          height: 46,
          child: Icon(
            resize ? Icons.expand : Icons.drag_indicator,
            color: resizing == resize ? gold : fgSoft,
            size: 21,
          ),
        ),
      ),
    ),
  );
  void applyChange(int n, bool resize) {
    final (a, b) = adjustTime(widget.event, n, resize);
    if (a != widget.event.start || b != widget.event.end) {
      widget.change?.call(widget.event, a, b);
    }
  }

  @override
  Widget build(BuildContext context) {
    final e = widget.event;
    final (a, b) = adjustTime(
      e,
      resizing == null ? 0 : steps,
      resizing == true,
    );
    return AgendaRow(
      time: e.allDay ? 'Dia todo' : hm(a),
      end: e.allDay ? null : hm(b),
      color: e.color,
      title: widget.featured ? 'Em andamento' : e.title,
      tag: e.owner == null ? null : OwnerTag(e.owner!),
      place: widget.featured ? null : e.location,
      current: widget.current,
      badge: widget.badge,
      detail: !e.allDay && (resizing != null || !sameDay(a, b))
          ? '${dateBR(a)} · ${hm(a)} – ${sameDay(a, b) ? "" : dateBR(b)} ${hm(b)} · ${elapsedLabel(b.difference(a).inMinutes)}'
          : null,
      open: () => widget.open(e),
      conflict: widget.conflict,
      trailing: widget.change == null
          ? null
          : widget.editing || expanded
          ? Column(children: [handle(false), handle(true)])
          : IconButton(
              tooltip: 'Ajustar horário',
              icon: Icon(Icons.more_horiz, color: fgSoft),
              onPressed: () => setState(() => expanded = true),
            ),
    );
  }
}
