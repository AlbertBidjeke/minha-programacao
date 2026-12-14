part of 'main.dart';

extension _Daily on _HomeState {
  int get _from => local['from'] ?? 9;
  int get _until => local['until'] ?? 18;
  DateTime get _anchor => demo ? DateTime(2026, 11, 16) : today();
  DateTime get _focused =>
      focusDate ??
      (start.year == _anchor.year && start.month == _anchor.month
          ? _anchor
          : start);
  void _jumpDay(DateTime d) {
    if (d.month != start.month || d.year != start.year) {
      _navigate(DateTime(d.year, d.month));
    }
    focusDate = d;
    _onLook();
  }

  Widget _modes() => Padding(
    padding: const EdgeInsets.symmetric(vertical: 10),
    child: SegmentedButton<int>(
      showSelectedIcon: false,
      segments: [
        const ButtonSegment(value: 0, label: Text('Dia')),
        const ButtonSegment(value: 1, label: Text('Semana')),
        ButtonSegment(value: 2, label: Text(view == 'Lista' ? 'Lista' : 'Mês')),
      ],
      selected: {agendaMode},
      onSelectionChanged: (v) {
        agendaMode = v.first;
        _onLook();
      },
    ),
  );
  Widget _dayOrWeek(List<CalEvent> items, DateTime now) {
    final day = _focused, week = agendaMode == 1, step = week ? 7 : 1;
    final monday = plusDays(day, 1 - day.weekday);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            IconButton(
              tooltip: 'Anterior',
              icon: const Icon(Icons.chevron_left),
              onPressed: () => _jumpDay(plusDays(day, -step)),
            ),
            TextButton(
              onPressed: () => _jumpDay(_anchor),
              child: const Text('Voltar a hoje'),
            ),
            IconButton(
              tooltip: 'Próximo',
              icon: const Icon(Icons.chevron_right),
              onPressed: () => _jumpDay(plusDays(day, step)),
            ),
          ],
        ),
        if (week)
          WeekView(
            anchor: monday,
            selected: day.weekday - 1,
            events: items,
            onSelect: (i) => _jumpDay(plusDays(monday, i)),
            heading: 'Semana',
          ),
        _timeline(day, now, items),
      ],
    );
  }

  Widget _timeline(
    DateTime d,
    DateTime now,
    List<CalEvent> items, {
    String? featured,
  }) => DayTimeline(
    day: d,
    now: now,
    events: items,
    open: _cardOptions,
    change: demo || !drag ? null : _retime,
    create: demo ? null : _createGap,
    from: _from,
    until: _until,
    featured: featured,
  );
  Widget _homeWeek(
    List<CalEvent> items,
    DateTime anchor,
    DateTime now,
    CalEvent? next,
  ) {
    final key = GlobalObjectKey(this);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        WeekView(
          anchor: anchor,
          selected: selectedDay,
          events: items,
          onSelect: (i) {
            selectedDay = i;
            _onLook();
            WidgetsBinding.instance.addPostFrameCallback((_) {
              final target = key.currentContext;
              if (target != null) {
                Scrollable.ensureVisible(
                  target,
                  alignment: .25,
                  duration: const Duration(milliseconds: 220),
                );
              }
            });
          },
        ),
        const SizedBox(height: 16),
        KeyedSubtree(
          key: key,
          child: _timeline(
            plusDays(anchor, selectedDay),
            now,
            items,
            featured:
                selectedDay == 0 && homeOrder.contains('next') && look.showHero
                ? next?.id
                : null,
          ),
        ),
      ],
    );
  }

  Widget _routineLink() => Align(
    alignment: Alignment.centerLeft,
    child: TextButton.icon(
      onPressed: _studio,
      icon: const Icon(Icons.tune),
      label: const Text('Minha rotina'),
    ),
  );
  Widget _tomorrow(List<CalEvent> items, DateTime anchor) {
    final d = plusDays(anchor, 1);
    return ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text('Amanhã', style: serif(21)),
      subtitle: Text(dayBrief(items, d, _from, _until)),
      trailing: const Icon(Icons.chevron_right),
      onTap: () {
        agendaMode = 0;
        _changeTab(1);
        _jumpDay(d);
      },
    );
  }

  void _createGap(DateTime a, DateTime b) {
    if (writable.isEmpty) {
      _toast('Escolha uma agenda com permissão de edição em Ajustes.');
      return;
    }
    final hour = a.add(const Duration(hours: 1));
    _edit(
      seed: Draft(
        writable.first['id'],
        '',
        '',
        a,
        b.isBefore(hour) ? b : hour,
        false,
      ),
    );
  }

  void _retime(CalEvent e, DateTime a, DateTime b) {
    final source = all.where((x) => x.id == e.id).firstOrNull;
    if (source == null ||
        source.allDay ||
        source.end != e.end ||
        source.start != e.start) {
      _toast('Confira o horário atualizado antes de editar.');
      return;
    }
    _commit(
      Draft(source.calendarId, source.title, source.location, a, b, false),
      source: source,
    );
  }

  Widget _quickTimes(BuildContext ctx, CalEvent e) => Wrap(
    alignment: WrapAlignment.center,
    spacing: 6,
    children: [
      for (final (label, n, resize) in [
        ('−15 min', -1, false),
        ('+15 min', 1, false),
        ('Estender 15 min', 1, true),
      ])
        ActionChip(
          label: Text(label),
          onPressed: () {
            Navigator.pop(ctx);
            final (a, b) = adjustTime(e, n, resize);
            _retime(e, a, b);
          },
        ),
    ],
  );
  Widget _defaultCalendarTile(BuildContext ctx) {
    final pref = local['preferred'];
    final chosen = writable
        .where(
          (c) => c['id'] == pref?['id'] && c['account'] == pref?['account'],
        )
        .firstOrNull;
    return ListTile(
      leading: const Icon(Icons.event_available),
      title: const Text('Agenda padrão'),
      subtitle: Text(
        chosen?['name'] ??
            (pref == null
                ? 'Primeira agenda editável'
                : 'Indisponível · confira a agenda ao criar'),
      ),
      onTap: () {
        Navigator.pop(ctx);
        _page(
          'Agenda padrão',
          (c, r) => [
            ListTile(
              title: const Text('Primeira agenda editável'),
              selected: pref == null,
              onTap: () {
                local.remove('preferred');
                _persist();
                Navigator.pop(c);
              },
            ),
            for (final cal in writable)
              ListTile(
                title: Text(cal['name'] ?? 'Agenda'),
                subtitle: Text(cal['account'] ?? ''),
                selected: chosen == cal,
                onTap: () {
                  local['preferred'] = {
                    'id': cal['id'],
                    'account': cal['account'],
                  };
                  _persist();
                  Navigator.pop(c);
                },
              ),
          ],
        );
      },
    );
  }

  Future<void> _prepareMuse() async {
    final d = tab == 1 && agendaMode != 2
        ? _focused
        : plusDays(today(), selectedDay);
    final now = DateTime.now();
    final slots = gapsFor(events, d, _from, _until)
        .where((g) => g.$2.isAfter(now))
        .map((g) => '${hm(g.$1.isBefore(now) ? now : g.$1)}–${hm(g.$2)}')
        .join(', ');
    var request =
        'Ajude a planejar o dia ${dateBR(d)}. ${slots.isEmpty ? "Não há intervalos livres na jornada." : "Horários livres: $slots."}';
    final copy = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        scrollable: true,
        title: const Text('Pedido para o Muse'),
        content: Column(
          children: [
            TextFormField(
              initialValue: request,
              maxLines: null,
              onChanged: (s) => request = s,
            ),
            const Text(
              'Cole o pedido no Muse. Nenhum compromisso será enviado automaticamente.',
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Copiar e abrir o Muse'),
          ),
        ],
      ),
    );
    if (copy != true || request.trim().isEmpty || !mounted) return;
    try {
      await Clipboard.setData(ClipboardData(text: request));
      if (mounted) await _openMuse();
    } catch (_) {
      _toast('Não foi possível copiar o pedido.');
    }
  }
}
