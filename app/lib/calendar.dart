part of 'main.dart';

extension _Calendar on _HomeState {
  Widget _monthNavigation() {
    final back = IconButton(
      onPressed: () => _shift(-1),
      icon: const Icon(Icons.chevron_left, semanticLabel: 'Mês anterior'),
    );
    final forward = IconButton(
      onPressed: () => _shift(1),
      icon: const Icon(Icons.chevron_right, semanticLabel: 'Próximo mês'),
    );
    final title = TextButton(
      style: TextButton.styleFrom(padding: EdgeInsets.zero),
      onPressed: _pickDate,
      child: Text(
        '${meses[start.month - 1]} ${start.year}',
        textAlign: TextAlign.center,
        style: AppTypography.section,
      ),
    );
    final today = TextButton(
      onPressed: _goToday,
      child: const Text('Mês atual'),
    );
    final compact =
        MediaQuery.sizeOf(context).width < 400 ||
        MediaQuery.textScalerOf(context).scale(16) > 17;
    return Column(
      children: [
        Row(
          children: [
            back,
            Expanded(child: title),
            if (!compact) today,
            forward,
          ],
        ),
        if (compact) today,
      ],
    );
  }

  Widget _createRow(DateTime day, {bool viewDay = false}) => OverflowBar(
    alignment: MainAxisAlignment.spaceBetween,
    children: [
      Text(
        sameDay(day, _anchor) ? 'Hoje' : _weekdays[day.weekday - 1],
        style: AppTypography.section,
      ),
      if (viewDay)
        TextButton(
          onPressed: () {
            agendaMode = 0;
            _onLook();
            if (scroll.hasClients) scroll.jumpTo(0);
          },
          child: const Text('Ver dia'),
        ),
      if (!demo)
        TextButton.icon(
          onPressed: _newEvent,
          icon: const Icon(Icons.add, size: 18),
          label: const Text('Novo evento'),
        ),
    ],
  );
  Widget _calendarActions(
    List<CalEvent> items,
    DateTime now,
    VoidCallback share,
  ) {
    final style = TextButton.styleFrom(
      minimumSize: const Size(0, 48),
      backgroundColor: AppColors.soft,
      padding: const EdgeInsets.symmetric(horizontal: 4),
    );
    final free = TextButton.icon(
      style: style,
      onPressed: syncFailed || syncing || lastSync == null
          ? null
          : () => _findTime(items, now),
      icon: const Icon(Icons.access_time, size: 17),
      label: const Text('Horários livres', textAlign: TextAlign.center),
    );
    final send = TextButton.icon(
      style: style,
      onPressed: share,
      icon: const Icon(Icons.share, size: 17),
      label: const Text('Compartilhar'),
    );
    if (demo) return send;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: MediaQuery.textScalerOf(context).scale(16) > 19
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [free, const SizedBox(height: 6), send],
            )
          : Row(
              children: [
                Expanded(child: free),
                const SizedBox(width: 8),
                Expanded(child: send),
              ],
            ),
    );
  }

  List<Widget> _monthView(
    List<CalEvent> items,
    List<CalEvent> period,
    Map<String, List<CalEvent>> byDay,
    DateTime now,
    VoidCallback share,
  ) {
    final day = _focused;
    final selected = byDay[dayKey(day)] ?? const <CalEvent>[];
    final conflicts = conflictingEvents(selected);
    final next = DateTime(start.year, start.month + 1);
    final list = view == 'Lista';
    Widget grid(DateTime month, {Widget? navigation}) => MonthPanel(
      month: month,
      byDay: byDay,
      selected: day,
      navigation: navigation,
      indicator: (e) => AppColors.marker(e.color),
      onMove: demo || !drag ? null : _move,
      onTapDay: (d) {
        _jumpDay(d);
        if (month == next && scroll.hasClients) scroll.jumpTo(0);
      },
    );
    final timeline = TimelinePanel(
      events: period,
      photos: photos,
      newIds: demo ? const {} : newIds,
      onTap: _cardOptions,
    );
    return [
      _calendarActions(items, now, share),
      if (list)
        _monthNavigation()
      else
        GestureDetector(
          onHorizontalDragEnd: !swipe
              ? null
              : (details) {
                  final speed = details.primaryVelocity ?? 0;
                  if (speed.abs() > 250) _shift(speed < 0 ? 1 : -1);
                },
          child: grid(start, navigation: _monthNavigation()),
        ),
      _createRow(day, viewDay: !list),
      if (!list) ...[
        if (selected.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Row(
              children: [
                Icon(Icons.event_available_outlined, color: gold),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    syncFailed
                        ? 'Atualize para conferir este dia.'
                        : 'Nenhum compromisso neste dia.',
                    style: TextStyle(color: fgSoft),
                  ),
                ),
              ],
            ),
          ),
        for (final event in selected)
          DailyEntry(
            event: event,
            current:
                !event.allDay &&
                sameDay(day, now) &&
                !event.start.isAfter(now) &&
                event.end.isAfter(now),
            conflict: conflicts.contains(event),
            open: () => _cardOptions(event),
            remaining: event.allDay ? null : _span(event, day),
            directions: !demo && event.location.trim().isNotEmpty
                ? () => _openMap(event)
                : null,
          ),
        if (look.months == 2)
          ExpansionTile(
            key: ValueKey(next),
            title: Text('Ver ${meses[next.month - 1].toLowerCase()} também'),
            leading: const Icon(Icons.calendar_month_outlined),
            children: [grid(next)],
          ),
      ],
      if (list)
        timeline
      else if (view != 'Mês')
        ExpansionTile(
          title: const Text('Todos os compromissos'),
          leading: const Icon(Icons.list_alt),
          children: [timeline],
        ),
      if (look.showLegend)
        ExpansionTile(
          title: const Text('Legenda'),
          leading: const Icon(Icons.palette_outlined),
          children: [LegendPanel(events: period)],
        ),
    ];
  }

  String _span(CalEvent e, DateTime day) {
    if (!sameDay(e.startDay, day)) return 'Desde ${dateBR(e.start)}';
    if (!sameDay(e.lastDay, day)) return 'Até ${dateBR(e.end)} às ${hm(e.end)}';
    return 'Até ${hm(e.end)} · ${elapsedLabel(e.end.difference(e.start).inMinutes)}';
  }

  Widget _availableDay(
    DateTime date,
    List<DateTime> slots,
    bool expanded,
    VoidCallback toggle,
    ValueChanged<DateTime> choose,
  ) {
    // Offer an early, middle and late start without hiding the full list.
    final times = expanded || slots.length <= 3
        ? slots
        : [slots.first, slots[slots.length ~/ 2], slots.last];
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  _dateLine(date),
                  style: TextStyle(
                    color: fg,
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (slots.length > 3)
                TextButton(
                  onPressed: toggle,
                  child: Text(expanded ? 'Recolher' : 'Ver todos'),
                ),
            ],
          ),
          Wrap(
            spacing: 8,
            children: [
              for (final time in times)
                OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    backgroundColor: gold.withValues(alpha: .05),
                    side: BorderSide(color: gold.withValues(alpha: .25)),
                  ),
                  onPressed: () => choose(time),
                  child: Text(hm(time)),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _findTime(List<CalEvent> items, DateTime now) async {
    final past = _focused.isBefore(dayOnly(now));
    final base = past ? dayOnly(now) : _focused;
    final buffer = (local['buffer'] ?? 15) as int;
    int length = local['minutes'] ?? 60;
    final durations = ({30, 60, 90, 120, length}.toList()..sort());
    DateTime? expandedDay;
    final result = await showModalBottomSheet<DateTime>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (ctx) => StatefulBuilder(
        builder: (c, refresh) {
          final slots = <DateTime, List<DateTime>>{};
          for (int i = 0; i < 7; i++) {
            final day = plusDays(base, i);
            if (local['business'] == true && day.weekday > 5) continue;
            final times = freeSlots(
              items,
              day,
              now,
              _from,
              _until,
              length,
              buffer,
            ).toList();
            if (times.isNotEmpty) slots[day] = times;
          }
          return FractionallySizedBox(
            heightFactor: .82,
            child: SafeArea(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                children: [
                  Text('Quanto tempo você precisa?', style: serif(23)),
                  if (past)
                    const Text(
                      'A data escolhida já passou. Buscando a partir de hoje.',
                    ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 6,
                    children: [
                      for (final minutes in durations)
                        ChoiceChip(
                          label: Text(elapsedLabel(minutes)),
                          showCheckmark: false,
                          selected: minutes == length,
                          selectedColor: gold,
                          labelStyle: TextStyle(
                            color: minutes == length ? onAccent : fg,
                          ),
                          onSelected: (_) => refresh(() => length = minutes),
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    '${dateBR(base)} a ${dateBR(plusDays(base, 6))} · ${_from}h às ${_until}h${local["business"] == true ? " · dias úteis" : ""}',
                    style: TextStyle(color: fgSoft),
                  ),
                  Text(
                    buffer == 0
                        ? 'Sem margem entre compromissos.'
                        : 'Margem de $buffer min entre compromissos.',
                    style: TextStyle(color: fgSoft),
                  ),
                  const SizedBox(height: 14),
                  if (slots.isEmpty)
                    const Text(
                      'Nenhum horário livre nesse período. Tente uma duração menor ou outra data.',
                    ),
                  for (final entry in slots.entries)
                    _availableDay(
                      entry.key,
                      entry.value,
                      expandedDay == entry.key,
                      () => refresh(
                        () => expandedDay = expandedDay == entry.key
                            ? null
                            : entry.key,
                      ),
                      (time) => Navigator.pop(c, time),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
    if (result == null || !mounted) return;
    final end = result.add(Duration(minutes: length));
    final margin = Duration(minutes: buffer);
    if (syncFailed ||
        syncing ||
        result.isBefore(DateTime.now()) ||
        overlapping(
          events,
          result.subtract(margin),
          end.add(margin),
        ).isNotEmpty) {
      _toast('Confira a disponibilidade novamente.');
      return;
    }
    _jumpDay(dayOnly(result));
    _createGap(result, end, minutes: length);
  }
}
