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

  Widget _shortcut(IconData icon, String name, Color tint, VoidCallback open) =>
      Material(
        color: Color.alphaBlend(
          tint.withValues(alpha: th.dark ? .2 : .16),
          th.panelSolid,
        ),
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          onTap: open,
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(icon, color: fg, size: 25),
                const SizedBox(height: 8),
                Text(
                  name,
                  style: TextStyle(
                    color: fg,
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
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
    final when = sameDay(begin, now)
        ? 'Hoje'
        : sameDay(begin, plusDays(now, 1))
        ? 'Amanhã'
        : _dateLine(begin);
    return Material(
      color: gold.withValues(alpha: .09),
      borderRadius: BorderRadius.circular(18),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        title: Text(
          'Próximo horário livre',
          style: TextStyle(color: fgSoft, fontSize: 14),
        ),
        subtitle: Text(
          '$when · ${hm(begin)} – ${hm(end)}',
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w700,
            color: fg,
          ),
        ),
        trailing: IconButton.filled(
          tooltip: 'Reservar horário',
          onPressed: () => _createGap(begin, end, minutes: length),
          icon: Icon(Icons.add, color: onAccent),
        ),
        onTap: () {
          agendaMode = 0;
          _changeTab(1);
          _jumpDay(dayOnly(begin));
        },
      ),
    );
  }

  List<Widget> _routineItems(List<CalEvent> items, DateTime now) {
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
    final done = tasks.where((pair) => pair.$2['done'] == true).length;
    final (period, year) = periodLabel(start, look.months);
    return [
      const SizedBox(height: 16),
      if (!syncFailed && lastSync != null) _nextBreak(items, now),
      if (tasks.isNotEmpty) ...[
        _heading('Tarefas da semana · $done/${tasks.length}'),
        const SizedBox(height: 8),
        LinearProgressIndicator(
          value: done / tasks.length,
          color: gold,
          backgroundColor: fgFaint,
        ),
        for (final (e, task) in tasks.take(3))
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
              e.title,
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
                for (final (e, task) in tasks)
                  CheckboxListTile(
                    title: Text(task['name']),
                    subtitle: Text(e.title),
                    value: task['done'] == true,
                    onChanged: (v) => r(() => task['done'] = v == true),
                  ),
              ],
            ),
            child: const Text('Ver todas as tarefas'),
          ),
      ],
      const SizedBox(height: 14),
      for (final pair in [
        [
          _shortcut(
            Icons.calendar_month_outlined,
            'Planejar semana',
            const Color(0xff6cafff),
            _plan,
          ),
          _shortcut(
            Icons.favorite_border,
            'Agenda a dois',
            const Color(0xffff859e),
            _couple,
          ),
        ],
        [
          _shortcut(
            Icons.flight_takeoff,
            'Minhas viagens',
            const Color(0xff63d3a9),
            _trips,
          ),
          _shortcut(
            Icons.mic_none_rounded,
            'Criar por voz',
            const Color(0xffffad66),
            _speak,
          ),
        ],
      ])
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: pair.first),
                const SizedBox(width: 10),
                Expanded(child: pair.last),
              ],
            ),
          ),
        ),
      _link(
        Icons.auto_awesome,
        'Preparar pedido para o Muse',
        'Revisar e copiar horários livres',
        _prepareMuse,
      ),
      const Divider(),
      ListTile(
        contentPadding: EdgeInsets.zero,
        leading: Icon(Icons.date_range, color: gold),
        title: const Text('Período da agenda'),
        subtitle: Text('$period · $year'),
        onTap: _routinePeriod,
        trailing: const Icon(Icons.expand_more),
      ),
      ListTile(
        contentPadding: EdgeInsets.zero,
        leading: Icon(Icons.library_add_check_outlined, color: gold),
        title: const Text('Editar em lote'),
        trailing: const Icon(Icons.chevron_right),
        onTap: _bulk,
      ),
      ListTile(
        contentPadding: EdgeInsets.zero,
        leading: Icon(Icons.restore, color: gold),
        title: const Text('Histórico e lixeira'),
        trailing: const Icon(Icons.chevron_right),
        onTap: _history,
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
