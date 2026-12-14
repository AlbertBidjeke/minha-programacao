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
    for (int i = selectedDay; i < 7; i++) {
      final day = plusDays(dayOnly(now), i);
      if (local['business'] == true && day.weekday > 5) continue;
      slot = freeSlot(items, day, now, _from, _until, length, buffer);
      if (slot != null) break;
    }
    if (slot == null) {
      return _link(
        Icons.calendar_month,
        'Sem horário disponível',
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
          length == 60 ? '1 hora livre' : '${elapsedLabel(length)} livres',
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
      color: const Color(0xff7dcf99).withValues(alpha: .18),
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
              if (box.maxWidth < 248 ||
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

  Widget _routineHeader(DateTime now) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Row(
        children: [
          Expanded(
            child: Text(
              'Minha rotina',
              style: TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.w800,
                color: fg,
              ),
            ),
          ),
          IconButton(
            tooltip: 'Buscar compromissos',
            onPressed: _search,
            icon: Icon(Icons.search, color: fg),
          ),
          IconButton(
            tooltip: 'Ajustes',
            onPressed: _menu,
            icon: Icon(Icons.settings_outlined, color: fg),
          ),
        ],
      ),
      Text(
        _dateLine(plusDays(now, selectedDay)),
        style: TextStyle(color: fg, fontSize: 16),
      ),
      const SizedBox(height: 12),
    ],
  );

  Widget _progressBanner(DateTime now, int total, int done) {
    final complete = total > 0 && total == done;
    final scene = routineScene(now.hour, complete);
    final label = selectedDay == 0
        ? 'Para hoje'
        : _weekdays[plusDays(now, selectedDay).weekday - 1];
    final shade = const [0xfff4dff7, 0xffffebce, 0xffe1defa, 0xffdaf3e9][scene];
    return Container(
      decoration: BoxDecoration(
        color: Color.alphaBlend(
          Color(shade).withValues(alpha: th.dark ? .15 : .97),
          th.panelSolid,
        ),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          Expanded(
            flex: 54,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(15, 14, 0, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(complete ? 'Tudo feito!' : label, style: serif(28)),
                  const SizedBox(height: 4),
                  Text(
                    total == 0
                        ? 'Sem tarefas'
                        : total == 1
                        ? (complete ? '1 tarefa feita' : '1 tarefa pendente')
                        : '$done de $total tarefas feitas',
                    style: TextStyle(color: fg, fontSize: 15),
                  ),
                  if (total > 0) ...[
                    const SizedBox(height: 12),
                    LinearProgressIndicator(
                      value: done / total,
                      minHeight: 9,
                      borderRadius: BorderRadius.circular(10),
                      color: gold,
                      backgroundColor: gold.withValues(alpha: .14),
                    ),
                  ],
                ],
              ),
            ),
          ),
          Expanded(
            flex: 46,
            child: AspectRatio(
              aspectRatio: 1.5,
              child: Image.asset(
                'assets/routine/$scene.webp',
                excludeFromSemantics: true,
                fit: BoxFit.contain,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _days(DateTime now) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 9),
    child: Row(
      children: [
        for (int i = 0; i < 7; i++)
          Expanded(
            child: Builder(
              builder: (c) {
                final day = plusDays(now, i);
                final active = i == selectedDay;
                return Semantics(
                  selected: active,
                  button: true,
                  label: _dateLine(day),
                  excludeSemantics: true,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(16),
                    onTap: () {
                      selectedDay = i;
                      _onLook();
                    },
                    child: Column(
                      children: [
                        FittedBox(
                          child: Text(
                            dsem[day.weekday - 1],
                            style: TextStyle(
                              fontWeight: active
                                  ? FontWeight.w800
                                  : FontWeight.w500,
                              color: active ? gold : fg,
                            ),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: active ? gold : null,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: FittedBox(
                            child: Text(
                              '${day.day}',
                              style: TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w700,
                                color: active ? onAccent : fg,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
      ],
    ),
  );

  Future<void> _addRoutineTask(DateTime date, List<CalEvent> options) async {
    String name = '';
    CalEvent? link;
    final result = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (ctx, update) => AlertDialog(
          scrollable: true,
          title: const Text('Nova tarefa'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Para ${dateBR(date)}'),
              TextField(
                autofocus: true,
                maxLength: 160,
                decoration: const InputDecoration(
                  hintText: 'O que precisa fazer?',
                ),
                onChanged: (v) => update(() => name = v.trim()),
              ),
              if (options.isNotEmpty) ...[
                const Text('Vincular a um compromisso'),
                DropdownButton<CalEvent>(
                  isExpanded: true,
                  value: link,
                  hint: const Text('Sem vínculo'),
                  items: [
                    const DropdownMenuItem(child: Text('Sem vínculo')),
                    for (final e in options)
                      DropdownMenuItem(
                        value: e,
                        child: Text(
                          '${dateBR(e.start).substring(0, 5)} · ${e.title}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                  onChanged: (e) => update(() => link = e),
                ),
                if (link != null)
                  const Text(
                    'A lista de tarefas é compartilhada por toda a série se o evento se repetir.',
                  ),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: name.isEmpty ? null : () => Navigator.pop(c, true),
              child: const Text('Adicionar'),
            ),
          ],
        ),
      ),
    );
    if (result != true || !mounted) return;
    final tasks = link == null
        ? _list('routineTasks')
        : _extra(link!).putIfAbsent('tasks', () => []) as List;
    tasks.add({'name': name, 'done': false, 'due': dayKey(date)});
    _persist();
  }

  Future<void> _editRoutineTask(Map task) async {
    final choice = await showModalBottomSheet<String>(
      context: context,
      builder: (c) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(title: Text(task['name'])),
            ListTile(
              leading: const Icon(Icons.edit_outlined),
              title: const Text('Renomear'),
              onTap: () => Navigator.pop(c, 'edit'),
            ),
            ListTile(
              leading: const Icon(Icons.delete_outline),
              title: const Text('Excluir tarefa'),
              onTap: () => Navigator.pop(c, 'delete'),
            ),
          ],
        ),
      ),
    );
    if (!mounted || choice == null) return;
    if (choice == 'edit') {
      final value = await _askText('Renomear tarefa', task['name']);
      if (!mounted || value == null) return;
      task['name'] = value;
    } else {
      final tasks = _list('routineTasks');
      tasks.remove(task);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Tarefa excluída'),
          action: SnackBarAction(
            label: 'Desfazer',
            onPressed: () {
              tasks.add(task);
              _persist();
            },
          ),
        ),
      );
    }
    _persist();
  }

  Widget _taskGroup(
    CalEvent? event,
    List<Map> tasks,
    DateTime date,
    DateTime now,
  ) {
    final tint = event?.type.key == 'travel'
        ? const Color(0xffffaa87)
        : const Color(0xffc893db);
    final title = event == null
        ? 'Minhas tarefas'
        : '${event.title}${event.allDay ? '' : ' · ${hm(event.start)}'}';
    final day = event?.startDay ?? date;
    return Stack(
      children: [
        Positioned(
          left: 77.5,
          top: 16,
          bottom: 4,
          child: Container(width: 2, color: tint.withValues(alpha: .45)),
        ),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 65,
              padding: const EdgeInsets.symmetric(vertical: 4),
              decoration: BoxDecoration(
                color: tint.withValues(alpha: .22),
                borderRadius: BorderRadius.circular(9),
              ),
              child: Text(
                sameDay(day, now)
                    ? 'Hoje'
                    : '${dsem[day.weekday - 1]} ${day.day}',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: fg,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            SizedBox(
              width: 27,
              child: Column(
                children: [
                  const SizedBox(height: 9),
                  Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(
                      color: tint,
                      shape: BoxShape.circle,
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  InkWell(
                    onTap: event == null ? null : () => _details(event),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        children: [
                          if (event?.type.key == 'travel') ...[
                            Icon(Icons.flight_takeoff, size: 20, color: fg),
                            const SizedBox(width: 6),
                          ],
                          Expanded(
                            child: Text(
                              title,
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                color: fg,
                                fontSize: 16,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  for (final task in tasks)
                    CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      dense: true,
                      visualDensity: VisualDensity.compact,
                      controlAffinity: ListTileControlAffinity.leading,
                      checkboxShape: const CircleBorder(),
                      activeColor: const Color(0xff408862),
                      value: task['done'] == true,
                      title: Wrap(
                        spacing: 6,
                        runSpacing: 3,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            task['name'],
                            style: TextStyle(
                              fontSize: 15,
                              color: task['done'] == true ? fgSoft : fg,
                              decoration: task['done'] == true
                                  ? TextDecoration.lineThrough
                                  : null,
                            ),
                          ),
                          if (task['done'] != true &&
                              task['due'] == dayKey(now) &&
                              !sameDay(day, now))
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 5,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: gold.withValues(alpha: .13),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                'Fazer hoje',
                                style: TextStyle(
                                  color: fg,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                        ],
                      ),
                      secondary: event == null
                          ? IconButton(
                              tooltip: 'Opções da tarefa',
                              icon: const Icon(Icons.more_horiz),
                              onPressed: () => _editRoutineTask(task),
                            )
                          : null,
                      onChanged: (v) {
                        task['done'] = v == true;
                        _persist();
                      },
                    ),
                  const SizedBox(height: 6),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _routineShortcut(
    String title,
    IconData icon,
    Color tint,
    VoidCallback open,
  ) => Expanded(
    child: TextButton.icon(
      style: TextButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 14),
        backgroundColor: tint.withValues(alpha: .22),
        foregroundColor: fg,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
      ),
      onPressed: open,
      icon: Icon(icon),
      label: Text(
        title,
        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
      ),
    ),
  );

  List<Widget> _routineItems(
    List<CalEvent> items,
    DateTime now,
    Widget? summary,
    VoidCallback share,
  ) {
    final date = plusDays(dayOnly(now), selectedDay);
    final limit = plusDays(dayOnly(now), 7);
    final seen = <String>{};
    final options = <CalEvent>[];
    final groups = <(DateTime, CalEvent?), List<Map>>{};
    final daily = <Map>[];
    void collect(CalEvent? e, Iterable tasks) {
      for (final task in tasks.cast<Map>()) {
        final due = task['due'] ?? dayKey(e?.startDay ?? date);
        final overdue = due.compareTo(dayKey(now)) < 0 && task['done'] != true;
        final here = due == dayKey(date);
        if (here) daily.add(task);
        if (here ||
            (selectedDay == 0 &&
                (overdue ||
                    (due.compareTo(dayKey(now)) >= 0 &&
                        due.compareTo(dayKey(limit)) < 0))) ||
            (e != null && e.covers(date))) {
          final day = e?.startDay ?? DateTime.parse(due);
          groups.putIfAbsent((day, e), () => []).add(task);
        }
      }
    }

    collect(null, local['routineTasks'] ?? const []);
    for (final e in items) {
      if (e.lastDay.isBefore(dayOnly(now)) ||
          !e.startDay.isBefore(limit) ||
          !seen.add(e.styleKey)) {
        continue;
      }
      if (!e.lastDay.isBefore(date)) options.add(e);
      collect(e, local['item.${e.styleKey}']?['tasks'] ?? const []);
    }
    final done = daily.where((t) => t['done'] == true).length;
    final (period, year) = periodLabel(start, look.months);
    return [
      _progressBanner(now, daily.length, done),
      _days(now),
      Text(
        selectedDay == 0 ? 'Nesta semana' : _routineDay(date, now),
        style: serif(24),
      ),
      const SizedBox(height: 8),
      if (groups.isEmpty)
        Text(
          'Adicione uma tarefa ou prepare um compromisso.',
          style: TextStyle(color: fgSoft),
        ),
      for (final entry
          in groups.entries.toList()..sort(
            (a, b) => (a.key.$2?.start ?? a.key.$1).compareTo(
              b.key.$2?.start ?? b.key.$1,
            ),
          ))
        _taskGroup(
          entry.key.$2,
          [
            ...entry.value.where((t) => t['done'] != true),
            ...entry.value.where((t) => t['done'] == true),
          ],
          entry.key.$1,
          now,
        ),
      Align(
        alignment: Alignment.centerLeft,
        child: TextButton.icon(
          onPressed: () => _addRoutineTask(date, options),
          icon: const Icon(Icons.add),
          label: const Text(
            'Adicionar tarefa',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
          ),
        ),
      ),
      if (!syncFailed && lastSync != null) _nextBreak(items, now),
      const SizedBox(height: 12),
      Row(
        children: [
          _routineShortcut(
            'Viagens',
            Icons.luggage_outlined,
            const Color(0xffffa576),
            _trips,
          ),
          const SizedBox(width: 10),
          _routineShortcut(
            'A dois',
            Icons.people_outline,
            const Color(0xffce8ddf),
            _couple,
          ),
        ],
      ),
      ExpansionTile(
        key: const ValueKey('routineMore'),
        title: const Text('Mais opções'),
        tilePadding: const EdgeInsets.symmetric(horizontal: 12),
        leading: Icon(Icons.more_horiz, color: fgSoft),
        children: [
          _routineAction(
            Icons.calendar_month_outlined,
            'Planejar semana',
            'Horários e duração dos intervalos',
            _plan,
          ),
          _routineAction(
            Icons.add,
            'Novo evento',
            'Criar um compromisso na agenda',
            _newEvent,
          ),
          _routineAction(
            Icons.share,
            'Compartilhar',
            'Ver a prévia da agenda',
            share,
          ),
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
