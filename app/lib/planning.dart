import 'package:material_ui/material_ui.dart';

import 'model.dart';
import 'widgets.dart';

String dateBR(DateTime day) => '${pad(day.day)}/${pad(day.month)}/${day.year}';
String hm(DateTime day) => '${pad(day.hour)}:${pad(day.minute)}';
DateTime plusDays(DateTime day, int n) => DateTime(
  day.year,
  day.month,
  day.day + n,
  day.hour,
  day.minute,
  day.second,
  day.millisecond,
);

List<CalEvent> overlapping(
  List<CalEvent> events,
  DateTime from,
  DateTime to, {
  String? except,
}) => events
    .where((e) => e.id != except && e.start.isBefore(to) && e.end.isAfter(from))
    .toList();

List<(DateTime, DateTime)> openings(
  List<CalEvent> events,
  DateTime start,
  int count,
  int minimum, {
  bool weekends = false,
}) {
  final ranges = <(DateTime, DateTime)>[];
  DateTime? first;
  for (int i = 0; i <= count; i++) {
    final day = plusDays(start, i);
    final free =
        i < count &&
        (!weekends || day.weekday >= 6) &&
        !events.any((e) => e.covers(day));
    if (free) {
      first ??= day;
    } else if (first != null) {
      if (daysBetween(first, day) >= minimum) {
        ranges.add((first, plusDays(day, -1)));
      }
      first = null;
    }
  }
  return ranges;
}

class FreeDays extends StatefulWidget {
  final DateTime start;
  final int months;
  final List<CalEvent> events;
  final ValueChanged<DateTime> onChoose;
  const FreeDays({
    super.key,
    required this.start,
    required this.months,
    required this.events,
    required this.onChoose,
  });
  @override
  State<FreeDays> createState() => _FreeState();
}

class _FreeState extends State<FreeDays> {
  int minimum = 1;
  @override
  Widget build(BuildContext context) {
    final start = widget.start;
    final end = DateTime(start.year, start.month + widget.months);
    final ranges = openings(
      widget.events,
      start,
      daysBetween(start, end),
      minimum == 0 ? 2 : minimum,
      weekends: minimum == 0,
    );
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Encontrar uma pausa', style: serif(22)),
          const Text(
            'Dias consecutivos sem eventos nas agendas visíveis. Toque para planejar.',
          ),
          Wrap(
            spacing: 6,
            children: [
              for (final n in [1, 2, 3, 5, 0])
                ChoiceChip(
                  label: Text(n == 0 ? 'Fim de semana' : '$n+ dias'),
                  selected: minimum == n,
                  onSelected: (_) => setState(() => minimum = n),
                ),
            ],
          ),
          if (ranges.isEmpty) const Text('Nenhum intervalo neste período.'),
          for (final r in ranges)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(Icons.event_available, color: gold),
              title: Text(
                r.$1 == r.$2
                    ? dateBR(r.$1)
                    : '${dateBR(r.$1)} a ${dateBR(r.$2)}',
              ),
              trailing: const Icon(Icons.add),
              onTap: () => widget.onChoose(r.$1),
            ),
        ],
      ),
    );
  }
}

class Draft {
  final int calendar;
  final String title, location;
  final DateTime start, end;
  final bool allDay;
  const Draft(
    this.calendar,
    this.title,
    this.location,
    this.start,
    this.end,
    this.allDay,
  );
  factory Draft.fromEvent(CalEvent e) =>
      Draft(e.calendarId, e.title, e.location, e.start, e.end, e.allDay);
  Draft move(DateTime date) {
    final diff = daysBetween(start, date);
    final begin = plusDays(start, diff);
    return Draft(
      calendar,
      title,
      location,
      begin,
      allDay ? plusDays(end, diff) : begin.add(end.difference(start)),
      allDay,
    );
  }

  int stamp(DateTime d) => allDay
      ? DateTime.utc(d.year, d.month, d.day).millisecondsSinceEpoch
      : d.millisecondsSinceEpoch;
  Map<String, dynamic> get fields => {
    'calendar': calendar,
    'title': title,
    'location': location,
    'begin': stamp(start),
    'end': stamp(end),
    'allDay': allDay,
  };
}

class EventForm extends StatefulWidget {
  final Draft initial;
  final List<DateTime> Function(DateTime, DateTime)? alternatives;
  final Future<bool> Function(Draft)? submit;
  final bool editing;
  final List<Map> calendars;
  final List<CalEvent> events;
  final String? except;
  final List<Map> templates;
  final Future<void> Function(List<Map>) saveTemplates;
  const EventForm({
    super.key,
    required this.initial,
    this.alternatives,
    this.submit,
    required this.editing,
    required this.calendars,
    required this.events,
    required this.except,
    required this.templates,
    required this.saveTemplates,
  });
  @override
  State<EventForm> createState() => _EventFormState();
}

class _EventFormState extends State<EventForm> {
  bool saving = false;
  Future<void> review() async {
    if (saving) return;
    final d = Draft(
      calendar,
      title.text.trim(),
      location.text.trim(),
      from,
      to,
      full,
    );
    if (widget.submit == null) {
      Navigator.pop(context, d);
      return;
    }
    setState(() => saving = true);
    try {
      final saved = await widget.submit!(d);
      if (saved && mounted && ModalRoute.of(context)?.isCurrent == true) {
        Navigator.pop(context);
      }
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  late final title = TextEditingController(text: widget.initial.title);
  late final location = TextEditingController(text: widget.initial.location);
  late int calendar = widget.initial.calendar;
  late DateTime from = widget.initial.start, to = widget.initial.end;
  late bool full = widget.initial.allDay;
  late final templates = [...widget.templates];
  @override
  void dispose() {
    title.dispose();
    location.dispose();
    super.dispose();
  }

  (DateTime, DateTime)? timed;
  Future<void> pick(bool begin, bool clock) async {
    final old = begin
        ? from
        : full
        ? plusDays(to, -1)
        : to;
    DateTime value;
    if (clock) {
      final x = await showTimePicker(
        context: context,
        initialTime: TimeOfDay.fromDateTime(old),
      );
      if (x == null) return;
      value = DateTime(old.year, old.month, old.day, x.hour, x.minute);
    } else {
      final x = await showDatePicker(
        context: context,
        initialDate: old,
        firstDate: DateTime(1),
        lastDate: DateTime(9999, 12, 31),
      );
      if (x == null) return;
      value = DateTime(x.year, x.month, x.day, old.hour, old.minute);
    }
    if (!mounted) return;
    setState(() {
      if (begin) {
        to = full
            ? plusDays(to, daysBetween(from, value))
            : value.add(to.difference(from));
        from = value;
      } else {
        to = full ? plusDays(value, 1) : value;
      }
    });
  }

  void apply(Map item) {
    setState(() {
      title.text = item['title'];
      location.text = item['location'] ?? '';
      full = item['allDay'] == true;
      from = DateTime(
        from.year,
        from.month,
        from.day,
        full ? 0 : item['hour'] ?? 9,
        full ? 0 : item['minute'] ?? 0,
      );
      to = full
          ? plusDays(from, item['days'] ?? 1)
          : from.add(Duration(minutes: item['duration'] ?? 60));
    });
  }

  @override
  Widget build(BuildContext context) {
    final clashes = to.isAfter(from)
        ? overlapping(widget.events, from, to, except: widget.except)
        : <CalEvent>[];
    final options = !full && clashes.isNotEmpty
        ? widget.alternatives?.call(from, to) ?? <DateTime>[]
        : <DateTime>[];
    final valid = title.text.trim().isNotEmpty && to.isAfter(from);
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.editing ? 'Editar compromisso' : 'Novo compromisso'),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(18),
          children: [
            if (!widget.editing) ...[
              Text('Começar com um modelo', style: serif(21)),
              Wrap(
                spacing: 6,
                children: [
                  for (final item in [
                    {'title': 'Auditoria', 'allDay': true},
                    {'title': 'Consulta', 'duration': 45},
                    {'title': 'Viagem', 'allDay': true, 'days': 2},
                  ])
                    ActionChip(
                      label: Text(item['title'] as String),
                      onPressed: () => apply(item),
                    ),
                  for (final item in templates)
                    InputChip(
                      label: Text(item['title']),
                      onPressed: () => apply(item),
                      onDeleted: () async {
                        setState(() => templates.remove(item));
                        await widget.saveTemplates(templates);
                      },
                    ),
                ],
              ),
              DropdownButtonFormField<int>(
                initialValue: calendar,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Agenda de destino',
                ),
                items: [
                  for (final c in widget.calendars)
                    DropdownMenuItem<int>(
                      value: c['id'],
                      child: Text(
                        "${c['name']} · ${c['account']}",
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: (i) => setState(() => calendar = i!),
              ),
            ],
            TextField(
              controller: title,
              decoration: const InputDecoration(labelText: 'Título'),
              onChanged: (_) => setState(() {}),
            ),
            TextField(
              controller: location,
              decoration: const InputDecoration(labelText: 'Local'),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Dia inteiro'),
              value: full,
              onChanged: (v) => setState(() {
                if (v) {
                  timed = (from, to);
                  to = plusDays(
                    dayOnly(to.subtract(const Duration(milliseconds: 1))),
                    1,
                  );
                  from = dayOnly(from);
                } else {
                  final previous = timed;
                  if (previous != null &&
                      sameDay(previous.$1, from) &&
                      sameDay(
                        previous.$2.subtract(const Duration(milliseconds: 1)),
                        plusDays(to, -1),
                      )) {
                    from = previous.$1;
                    to = previous.$2;
                  } else {
                    from = DateTime(from.year, from.month, from.day, 9);
                    final last = plusDays(to, -1);
                    to = DateTime(last.year, last.month, last.day, 10);
                  }
                }
                full = v;
              }),
            ),
            for (final begin in [true, false])
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(Icons.calendar_month, color: gold),
                title: Text(
                  begin
                      ? 'Início'
                      : full
                      ? 'Último dia'
                      : 'Fim',
                ),
                subtitle: Text(
                  dateBR(
                    begin
                        ? from
                        : full
                        ? plusDays(to, -1)
                        : to,
                  ),
                ),
                onTap: () => pick(begin, false),
                trailing: full
                    ? null
                    : OutlinedButton(
                        onPressed: () => pick(begin, true),
                        child: Text(hm(begin ? from : to)),
                      ),
              ),
            if (!to.isAfter(from))
              const Text('O fim deve ser depois do início.'),
            if (clashes.isNotEmpty)
              Panel(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Conflito de horário', style: serif(20, color: gold)),
                    for (final e in clashes.take(4))
                      Text(
                        '${e.title} · ${e.dateLabel().$1} · ${e.dateLabel().$2}',
                      ),
                    if (clashes.length > 4)
                      Text('Mais ${clashes.length - 4} compromissos'),
                    if (options.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      const Text('Sugestões nas agendas visíveis'),
                      Wrap(
                        spacing: 6,
                        children: [
                          for (final slot in options)
                            ActionChip(
                              label: Text(
                                '${pad(slot.day)}/${pad(slot.month)} · ${hm(slot)}',
                              ),
                              onPressed: () => setState(() {
                                to = slot.add(to.difference(from));
                                from = slot;
                              }),
                            ),
                        ],
                      ),
                    ],
                    if (!full)
                      TextButton(
                        onPressed: () => setState(() {
                          final duration = to.difference(from);
                          from = afterConflicts(
                            widget.events,
                            from,
                            duration,
                            except: widget.except,
                          );
                          to = from.add(duration);
                        }),
                        child: const Text('Mover para depois do conflito'),
                      ),
                  ],
                ),
              ),
            const SizedBox(height: 14),
            FilledButton(
              onPressed: valid && !saving ? review : null,
              child: const Text('Revisar e salvar'),
            ),
            TextButton.icon(
              icon: const Icon(Icons.bookmark_add_outlined),
              label: const Text('Salvar como modelo'),
              onPressed: valid
                  ? () async {
                      final item = {
                        'title': title.text.trim(),
                        'location': location.text.trim(),
                        'allDay': full,
                        'days': daysBetween(from, to),
                        'hour': from.hour,
                        'minute': from.minute,
                        'duration': to.difference(from).inMinutes,
                      };
                      setState(() {
                        templates.removeWhere(
                          (x) => x['title'] == item['title'],
                        );
                        templates.add(item);
                      });
                      await widget.saveTemplates(templates);
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Modelo salvo neste celular.'),
                          ),
                        );
                      }
                    }
                  : null,
            ),
          ],
        ),
      ),
    );
  }
}

DateTime afterConflicts(
  List<CalEvent> events,
  DateTime start,
  Duration length, {
  String? except,
}) {
  var candidate = start;
  for (final e in events.toList()..sort((a, b) => a.start.compareTo(b.start))) {
    if (e.id != except &&
        e.start.isBefore(candidate.add(length)) &&
        e.end.isAfter(candidate)) {
      candidate = e.end;
    }
  }
  return candidate;
}
