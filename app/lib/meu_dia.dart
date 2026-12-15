part of 'main.dart';

const _weekdays = [
  'Segunda',
  'Terça',
  'Quarta',
  'Quinta',
  'Sexta',
  'Sábado',
  'Domingo',
];
String _dateLine(DateTime day) =>
    '${_weekdays[day.weekday - 1]}, ${day.day} de ${meses[day.month - 1].toLowerCase()}';
String _greeting(int hour) => hour < 6
    ? 'Boa noite!'
    : hour < 12
    ? 'Bom dia!'
    : hour < 18
    ? 'Boa tarde!'
    : 'Boa noite!';

class DailyEntry extends StatelessWidget {
  final CalEvent event;
  final bool current, conflict;
  final String? remaining;
  final VoidCallback? directions;
  final VoidCallback open;
  const DailyEntry({
    super.key,
    required this.event,
    this.remaining,
    this.directions,
    required this.current,
    required this.conflict,
    required this.open,
  });
  @override
  Widget build(BuildContext context) => AgendaRow(
    time: event.allDay ? 'Dia todo' : hm(event.start),
    title: event.title,
    color: event.color,
    place: event.location.trim(),
    current: current,
    conflict: conflict,
    badge: remaining,
    detail: current ? remaining : null,
    open: open,
    trailing: directions == null
        ? null
        : IconButton(
            tooltip: 'Ver rota',
            onPressed: directions,
            icon: Icon(Icons.directions_outlined, color: gold),
          ),
  );
}

extension _MeuDia on _HomeState {
  Widget _strip(List<CalEvent> items, DateTime anchor) => DaySelector(
    anchor: anchor,
    selected: selectedDay,
    events: items,
    onSelect: (i) {
      selectedDay = i;
      _onLook();
    },
  );
  Widget _todayList(List<CalEvent> items, DateTime anchor, DateTime now) {
    final day = plusDays(anchor, selectedDay);
    final list = items.where((e) => e.covers(day)).toList()
      ..sort((a, b) => a.start.compareTo(b.start));
    final upcoming = selectedDay == 0
        ? list.where((e) => !e.allDay && e.start.isAfter(now)).firstOrNull
        : null;
    final trip = list.where((e) => e.type.key == 'travel').firstOrNull;
    final conflicts = conflictingEvents(list);
    final entries = <Widget>[];
    DateTime? last;
    for (final e in list) {
      final a = last;
      if (a != null &&
          e.start.difference(a).inMinutes >= 30 &&
          e.start.isAfter(now)) {
        final begin = a.isAfter(now)
            ? a
            : DateTime(now.year, now.month, now.day, now.hour, now.minute + 1);
        final diff = e.start.difference(begin).inMinutes;
        if (diff >= 30) {
          entries.add(
            InkWell(
              onTap: demo ? null : () => _createGap(begin, e.start),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Padding(
                  padding: EdgeInsets.fromLTRB(
                    AgendaRow.axis(context) + 14,
                    12,
                    0,
                    12,
                  ),
                  child: Text(
                    '${hm(begin)} – ${hm(e.start)}  ·  ${elapsedLabel(diff)} livres',
                    style: AppTypography.detail,
                  ),
                ),
              ),
            ),
          );
        }
      }
      if (last == null || e.end.isAfter(last)) last = e.end;
      entries.add(
        DailyEntry(
          event: e,
          remaining: upcoming == e ? countdown(e, now) : null,
          directions: upcoming == e && e.location.trim().isNotEmpty && !demo
              ? () => _openMap(e)
              : null,
          current: !e.allDay && !e.start.isAfter(now) && e.end.isAfter(now),
          conflict: conflicts.contains(e),
          open: () => _cardOptions(e),
        ),
      );
    }
    final tomorrow = plusDays(day, 1);
    final n = items.where((e) => e.covers(tomorrow)).length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        OverflowBar(
          alignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              selectedDay == 0 ? 'Hoje' : _dateLine(day),
              style: AppTypography.section,
            ),
            if (!demo && trip != null)
              TextButton.icon(
                icon: const Icon(Icons.luggage_outlined, size: 20),
                label: const Text('Roteiro'),
                onPressed: () => _page(
                  'Roteiro da viagem',
                  (c, r) => _tripContent(c, r, focus: trip),
                ),
              ),
            if (!demo)
              Tooltip(
                message: 'Novo evento',
                child: TextButton.icon(
                  onPressed: _newEvent,
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('Novo evento'),
                ),
              ),
          ],
        ),
        const SizedBox(height: 6),
        if (entries.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 22),
            child: Text(
              'Dia livre · sem compromissos',
              style: TextStyle(color: fgSoft, fontSize: 16),
            ),
          )
        else
          Stack(
            children: [
              if (entries.length > 1)
                Positioned(
                  left: AgendaRow.axis(context) - .5,
                  top: 25,
                  bottom: 33,
                  child: ColoredBox(
                    color: AppColors.divider,
                    child: const SizedBox(width: 1),
                  ),
                ),
              Column(children: entries),
            ],
          ),
        const SizedBox(height: 10),
        Divider(color: AppColors.divider),
        ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 6),
          title: Text(
            '${selectedDay == 0 ? "Amanhã" : _weekdays[tomorrow.weekday - 1]}  ·  ${n == 0
                ? "Dia livre"
                : n == 1
                ? "1 compromisso"
                : "$n compromissos"}',
            style: TextStyle(
              color: fg,
              fontWeight: FontWeight.w600,
              fontSize: 14,
            ),
          ),
          trailing: Icon(Icons.chevron_right, color: fg),
          onTap: () {
            if (selectedDay < 6) {
              selectedDay++;
              _onLook();
            } else {
              agendaMode = 0;
              _changeTab(1);
              _jumpDay(tomorrow);
            }
          },
        ),
      ],
    );
  }
}
