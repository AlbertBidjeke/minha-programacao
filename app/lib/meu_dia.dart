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

(Color, IconData) _badge(CalEvent e) {
  final name = e.title.toLowerCase();
  final (color, glyph) = switch (e.type.key) {
    'health' => (0xff61adff, Icons.medical_services_outlined),
    'travel' => (
      0xff6bcab5,
      switch (name) {
        _
            when RegExp(
              r'\b(hotel|pousada|hospedagem|airbnb|pernoite|hostel)\b',
            ).hasMatch('$name ${e.location.toLowerCase()}') =>
          Icons.hotel_outlined,
        _ when RegExp(r'[oô]nibus|rodovi[aá]ria').hasMatch(name) =>
          Icons.directions_bus_outlined,
        _ when RegExp(r'\btrem\b').hasMatch(name) => Icons.train_outlined,
        _ => Icons.flight,
      },
    ),
    'bday' => (0xffee87af, Icons.cake_outlined),
    'wedding' => (0xffeb94c3, Icons.diamond_outlined),
    'work' => (0xff86a7ed, Icons.work_outline),
    'grad' => (0xff79cfa2, Icons.school_outlined),
    'off' => (0xff9aca61, Icons.spa_outlined),
    _ when name.contains('caf') => (0xffc18aea, Icons.coffee_outlined),
    _ when RegExp('manicure|unha|salão|pedicure').hasMatch(name) => (
      0xffff9e79,
      Icons.colorize_outlined,
    ),
    _ when RegExp('jantar|almoço|restaurante').hasMatch(name) => (
      0xffff839a,
      Icons.restaurant,
    ),
    'love' => (0xfff78da0, Icons.favorite_border),
    _ => (0xffc095ed, Icons.event_outlined),
  };
  return (e.appearance.color == null ? Color(color) : e.color, glyph);
}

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
  Widget build(BuildContext context) {
    final e = event;
    final (accent, glyph) = _badge(e);
    final small =
        MediaQuery.sizeOf(context).width < 350 ||
        MediaQuery.textScalerOf(context).scale(16) > 19;
    final place = e.location.trim();
    final label = e.allDay ? 'Dia todo' : hm(e.start);
    final chip = Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
      decoration: BoxDecoration(
        color: const Color(0xffd9efbf),
        borderRadius: BorderRadius.circular(14),
      ),
      child: const Text(
        'Agora',
        style: TextStyle(
          color: Color(0xff205517),
          fontSize: 12,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Container(
            width: 9,
            height: 9,
            decoration: BoxDecoration(shape: BoxShape.circle, color: gold),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Material(
              color: Color.alphaBlend(
                accent.withValues(alpha: th.dark ? .22 : .20),
                th.panelSolid,
              ),
              borderRadius: BorderRadius.circular(12),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: open,
                child: Container(
                  decoration: BoxDecoration(
                    border: Border(left: BorderSide(color: accent, width: 7)),
                  ),
                  constraints: const BoxConstraints(minHeight: 56),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 10,
                  ),
                  child: Row(
                    children: [
                      SizedBox(
                        width: small ? 54 : 60,
                        child: Text(
                          label,
                          style: TextStyle(
                            fontSize: 16,
                            color: fg,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      if (!small) ...[
                        Container(width: 1, height: 24, color: fgFaint),
                        const SizedBox(width: 9),
                        CircleAvatar(
                          radius: 17,
                          backgroundColor: accent.withValues(alpha: .21),
                          child: Icon(glyph, size: 20, color: fg),
                        ),
                      ],
                      const SizedBox(width: 9),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              e.title,
                              style: TextStyle(
                                fontSize: 16,
                                height: 1.16,
                                color: fg,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            if (place.isNotEmpty)
                              Text(
                                place,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(color: fgSoft, fontSize: 13),
                              ),
                            if (remaining != null)
                              Text(
                                remaining!,
                                style: TextStyle(
                                  fontWeight: FontWeight.w600,
                                  color: gold,
                                  fontSize: 13,
                                ),
                              ),
                            if (conflict)
                              Text(
                                'Horários sobrepostos',
                                style: TextStyle(color: gold, fontSize: 12),
                              ),
                            if (small && current) chip,
                          ],
                        ),
                      ),
                      if (directions != null)
                        IconButton(
                          tooltip: 'Ver rota',
                          onPressed: directions,
                          icon: Icon(Icons.directions_outlined, color: gold),
                        ),
                      if (current && !small) ...[
                        const SizedBox(width: 4),
                        chip,
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

extension _MeuDia on _HomeState {
  Widget _greetingBar(DateTime now) => Padding(
    padding: const EdgeInsets.only(top: 8, bottom: 18),
    child: Row(
      children: [
        IconButton(
          padding: EdgeInsets.zero,
          tooltip: demo || syncing || syncFailed ? null : 'Atualizar agenda',
          onPressed: demo || syncing || syncFailed ? null : _check,
          icon: DaySky(now: now),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _greeting(now.hour),
                style: TextStyle(
                  fontSize: 30,
                  fontWeight: FontWeight.w800,
                  color: fg,
                  height: 1.18,
                ),
              ),
              Text(_dateLine(now), style: TextStyle(color: fg, fontSize: 15)),
            ],
          ),
        ),
        IconButton(
          tooltip: 'Ajustes',
          onPressed: _menu,
          icon: Icon(Icons.settings_outlined, color: fg, size: 27),
        ),
      ],
    ),
  );
  Widget _strip(List<CalEvent> items, DateTime anchor) => Padding(
    padding: const EdgeInsets.only(top: 6, bottom: 18),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (int i = 0; i < 7; i++)
          Expanded(
            child: Builder(
              builder: (context) {
                final day = plusDays(anchor, i), active = i == selectedDay;
                final events = items.where((e) => e.covers(day));
                final textColor = active ? onAccent : fg;
                return Semantics(
                  button: true,
                  selected: active,
                  label: '${_dateLine(day)}, ${events.length} compromissos',
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 2),
                    child: Material(
                      color: active ? gold : panelColor,
                      elevation: active ? 2 : 1,
                      shadowColor: fgFaint,
                      borderRadius: BorderRadius.circular(10),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(10),
                        onTap: () {
                          selectedDay = i;
                          _onLook();
                        },
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            vertical: 9,
                            horizontal: 2,
                          ),
                          child: Column(
                            children: [
                              FittedBox(
                                child: Text(
                                  dsem[day.weekday - 1],
                                  style: TextStyle(
                                    color: textColor,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                              Text(
                                pad(day.day),
                                style: TextStyle(
                                  color: textColor,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 19,
                                ),
                              ),
                              const SizedBox(height: 5),
                              Container(
                                width: 23,
                                height: 5,
                                decoration: BoxDecoration(
                                  color: !active && events.isNotEmpty
                                      ? _badge(events.first).$1
                                      : Colors.transparent,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
      ],
    ),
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
              child: Padding(
                padding: const EdgeInsets.fromLTRB(34, 9, 0, 9),
                child: Text(
                  '${hm(begin)} – ${hm(e.start)}  ·  ${elapsedLabel(diff)} livres',
                  style: TextStyle(color: fg, fontSize: 15),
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
        Row(
          children: [
            Expanded(
              child: Text(
                selectedDay == 0 ? 'Hoje' : _dateLine(day),
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: selectedDay == 0 ? 26 : 20,
                  color: fg,
                ),
              ),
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
              IconButton.filled(
                tooltip: 'Novo evento',
                onPressed: _newEvent,
                icon: const Icon(Icons.add, size: 26),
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
                  left: 4,
                  top: 33,
                  bottom: 33,
                  child: ColoredBox(
                    color: goldSoft,
                    child: const SizedBox(width: 1),
                  ),
                ),
              Column(children: entries),
            ],
          ),
        const SizedBox(height: 10),
        Divider(color: fgFaint),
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
              fontSize: 17,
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
