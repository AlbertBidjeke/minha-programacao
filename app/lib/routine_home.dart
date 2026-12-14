part of 'main.dart';

extension _RoutineHome on _HomeState {
  Future<void> _pickDate() async {
    final d = await showDatePicker(
      context: context,
      initialDate: _focused,
      firstDate: DateTime(_focused.year - 25),
      lastDate: DateTime(_focused.year + 25, 12, 31),
      helpText: 'Ir para uma data',
    );
    if (!mounted || d == null) return;
    agendaMode = 0;
    _changeTab(1);
    _jumpDay(d);
  }

  Widget _routineAction(
    IconData icon,
    String title,
    String hint,
    VoidCallback open, {
    Color? tint,
  }) => ListTile(
    contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
    leading: CircleAvatar(
      radius: 20,
      backgroundColor: (tint ?? gold).withValues(alpha: th.dark ? .32 : .18),
      child: Icon(icon, color: fg, size: 21),
    ),
    title: Text(
      title,
      style: TextStyle(color: fg, fontWeight: FontWeight.w700),
    ),
    subtitle: Text(hint, style: TextStyle(color: fgSoft)),
    trailing: Icon(Icons.chevron_right, color: fgSoft),
    onTap: open,
  );

  String _routineDay(DateTime date, DateTime now) {
    if (sameDay(date, now)) return 'Hoje';
    if (sameDay(date, plusDays(now, 1))) return 'Amanhã';
    return '${dsem[date.weekday - 1]}, ${pad(date.day)}/${pad(date.month)}';
  }

  Widget _nextBreak(List<CalEvent> items, DateTime now) {
    final int length = local['minutes'] ?? 60, buffer = local['buffer'] ?? 15;
    DateTime? slot;
    for (int i = 0; i < 7; i++) {
      final day = plusDays(dayOnly(now), i);
      if (local['business'] == true && day.weekday > 5) continue;
      slot = freeSlot(items, day, now, _from, _until, length, buffer);
      if (slot != null) break;
    }
    if (slot == null) {
      return _link(
        Icons.calendar_month,
        'Semana cheia',
        'Ver outras opções de horário',
        _plan,
      );
    }
    final begin = slot, end = slot.add(Duration(minutes: length));
    final when = _routineDay(begin, now);
    final time = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Próximo horário livre',
          style: TextStyle(color: fgSoft, fontSize: 14),
        ),
        const SizedBox(height: 3),
        Text(
          '$when · ${hm(begin)} – ${hm(end)}',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: fg,
          ),
        ),
      ],
    );
    final schedule = Tooltip(
      message: 'Reservar horário',
      child: FilledButton(
        style: FilledButton.styleFrom(
          minimumSize: const Size(0, 48),
          padding: const EdgeInsets.symmetric(horizontal: 14),
        ),
        onPressed: () => _createGap(begin, end, minutes: length),
        child: const Text('Agendar'),
      ),
    );
    return Material(
      color: gold.withValues(alpha: .09),
      borderRadius: BorderRadius.circular(18),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () {
          agendaMode = 0;
          _changeTab(1);
          _jumpDay(dayOnly(begin));
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: LayoutBuilder(
            builder: (context, box) {
              if (box.maxWidth < 290 ||
                  MediaQuery.textScalerOf(context).scale(16) > 17) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [time, const SizedBox(height: 8), schedule],
                );
              }
              return Row(
                children: [
                  Expanded(child: time),
                  const SizedBox(width: 6),
                  schedule,
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  List<Widget> _routineItems(
    List<CalEvent> items,
    List<CalEvent> inRange,
    DateTime now,
    Widget? summary,
  ) {
    final seen = <String>{};
    final tasks = <(CalEvent, Map)>[];
    final limit = plusDays(dayOnly(now), 7);
    for (final event in items) {
      if (!event.activeAtOrAfter(now) ||
          !event.start.isBefore(limit) ||
          !seen.add(event.styleKey)) {
        continue;
      }
      for (final task
          in local['item.${event.styleKey}']?['tasks'] ?? const []) {
        tasks.add((event, task as Map));
      }
    }
    final pending = tasks.where((pair) => pair.$2['done'] != true).toList();
    final done = tasks.length - pending.length;
    final visible = [
      ...pending,
      ...tasks.where((pair) => pair.$2['done'] == true),
    ];
    final nextTrip = inRange
        .where((e) => e.type.key == 'travel' && e.activeAtOrAfter(now))
        .firstOrNull;
    String contextFor(CalEvent event) =>
        '${event.covers(now) ? "Hoje" : _routineDay(event.start, now)} · ${event.title}';
    final (period, year) = periodLabel(start, look.months);
    return [
      const SizedBox(height: 16),
      if (tasks.isNotEmpty) ...[
        Text(
          tasks.length == 1
              ? 'Tarefa da semana'
              : 'Tarefas da semana · $done/${tasks.length}',
          style: TextStyle(
            color: fg,
            fontSize: 19,
            fontWeight: FontWeight.w700,
          ),
        ),
        if (tasks.length > 1) ...[
          const SizedBox(height: 10),
          LinearProgressIndicator(
            value: done / tasks.length,
            color: gold,
            backgroundColor: fgFaint,
          ),
        ],
        for (final (e, task) in visible.take(3))
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            title: Text(
              task['name'],
              style: TextStyle(
                decoration: task['done'] == true
                    ? TextDecoration.lineThrough
                    : null,
              ),
            ),
            subtitle: Text(
              contextFor(e),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            value: task['done'] == true,
            onChanged: (v) {
              task['done'] = v == true;
              _persist();
            },
            secondary: IconButton(
              tooltip: 'Detalhes de ${e.title}',
              onPressed: () => _details(e),
              icon: const Icon(Icons.chevron_right),
            ),
          ),
        if (tasks.length > 3)
          TextButton(
            onPressed: () => _page(
              'Tarefas da semana',
              (ctx, r) => [
                for (final (e, task) in visible)
                  CheckboxListTile(
                    title: Text(task['name']),
                    subtitle: Text(contextFor(e)),
                    value: task['done'] == true,
                    onChanged: (v) => r(() => task['done'] = v == true),
                  ),
              ],
            ),
            child: const Text('Ver todas as tarefas'),
          ),
      ],
      if (!syncFailed && lastSync != null) ...[
        if (tasks.isNotEmpty) const SizedBox(height: 10),
        _nextBreak(items, now),
      ],
      const SizedBox(height: 14),
      Material(
        color: th.panelSolid,
        borderRadius: BorderRadius.circular(18),
        clipBehavior: Clip.antiAlias,
        child: Column(
          children: [
            _routineAction(
              Icons.calendar_month_outlined,
              'Planejar semana',
              'Horários livres nos próximos 7 dias',
              _plan,
              tint: const Color(0xff6cafff),
            ),
            _routineAction(
              Icons.luggage_outlined,
              'Minhas viagens',
              nextTrip == null
                  ? 'Ver roteiros e organizar gastos'
                  : '${nextTrip.covers(now) ? "Em andamento" : _routineDay(nextTrip.start, now)} · ${nextTrip.title}',
              _trips,
              tint: const Color(0xff63d3a9),
            ),
            _routineAction(
              Icons.favorite_border,
              'Agenda a dois',
              'Ver quando os dois estão livres',
              _couple,
              tint: const Color(0xffff859e),
            ),
          ],
        ),
      ),
      ExpansionTile(
        key: const ValueKey('routineMore'),
        title: const Text('Mais opções'),
        tilePadding: const EdgeInsets.symmetric(horizontal: 12),
        leading: Icon(Icons.more_horiz, color: fgSoft),
        children: [
          _routineAction(
            Icons.mic_none_rounded,
            'Criar por voz',
            'Ditar um pedido e conferir o texto',
            _speak,
          ),
          _routineAction(
            Icons.auto_awesome,
            'Preparar pedido para o Muse',
            'Usar seus horários livres no pedido',
            _prepareMuse,
          ),
          ?summary,
          _routineAction(
            Icons.date_range,
            'Período da agenda',
            '$period · $year',
            _routinePeriod,
          ),
          _routineAction(
            Icons.library_add_check_outlined,
            'Editar em lote',
            'Alterar vários eventos de uma vez',
            _bulk,
          ),
          _routineAction(
            Icons.restore,
            'Histórico e lixeira',
            'Consultar ou recuperar eventos',
            _history,
          ),
        ],
      ),
    ];
  }

  Future<void> _routinePeriod() async {
    final date = await showDatePicker(
      context: context,
      initialDate: start,
      firstDate: DateTime(start.year - 25),
      lastDate: DateTime(start.year + 25, 12, 31),
      helpText: 'Escolha uma data no mês desejado',
    );
    if (mounted && date != null) _navigate(DateTime(date.year, date.month));
  }
}
