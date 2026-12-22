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
    focusDate = dayOnly(d);
    _onLook();
  }

  Widget _modes() {
    final day = _focused;
    final step = agendaMode == 1 ? 7 : 1;
    final controls = [
      for (final (i, name) in [
        'Dia',
        'Semana',
        view == 'Lista' ? 'Lista' : 'Mês',
      ].indexed)
        Semantics(
          selected: agendaMode == i,
          child: TextButton(
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 7),
              backgroundColor: agendaMode == i ? AppColors.soft : null,
              foregroundColor: agendaMode == i ? gold : fgSoft,
            ),
            onPressed: () {
              agendaMode = i;
              _onLook();
            },
            child: Text(
              name,
              style: TextStyle(
                fontWeight: agendaMode == i ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ),
        ),
    ];
    final back = IconButton(
      tooltip: 'Anterior',
      icon: const Icon(Icons.chevron_left),
      onPressed: () => _jumpDay(plusDays(day, -step)),
    );
    final forward = IconButton(
      tooltip: 'Próximo',
      icon: const Icon(Icons.chevron_right),
      onPressed: () => _jumpDay(plusDays(day, step)),
    );
    final large = MediaQuery.textScalerOf(context).scale(16) > 18;
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              if (agendaMode != 2 && !large) back,
              Expanded(
                child: Wrap(
                  alignment: WrapAlignment.spaceEvenly,
                  children: controls,
                ),
              ),
              if (agendaMode != 2 && !large) forward,
            ],
          ),
          if (agendaMode != 2 && (large || !sameDay(day, _anchor)))
            Row(
              children: [
                if (large) back,
                Expanded(
                  child: TextButton(
                    onPressed: () => _jumpDay(_anchor),
                    child: const Text(
                      'Voltar a hoje',
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
                if (large) forward,
              ],
            ),
        ],
      ),
    );
  }

  /// Filtro rápido da aba Calendário: Todos, Meu, Dela ou A dois (fica salvo).
  /// Só aparece com as duas agendas escolhidas em Rotina → A dois.
  Widget _ownerFilterBar() {
    if (_pairOwners() == null) return const SizedBox.shrink();
    final current = local['ownerFilter'] as String?;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          for (final (key, label) in const [(null, 'Todos'), ('me', 'Meu'), ('her', 'Dela'), ('both', 'A dois')])
            ChoiceChip(
              label: Text(label, style: TextStyle(
                color: current == key ? (key == null ? onAccent : Colors.white) : fg,
                fontWeight: FontWeight.w600,
              )),
              avatar: key == null ? null : Icon(key == 'both' ? Icons.favorite : Icons.person, size: 16,
                  color: current == key ? Colors.white : ownerColor(key)),
              selected: current == key,
              showCheckmark: false,
              selectedColor: key == null ? gold : ownerColor(key),
              onSelected: (_) {
                if (key == null) {
                  local.remove('ownerFilter');
                } else {
                  local['ownerFilter'] = key;
                }
                _persist();
              },
            ),
        ],
      ),
    );
  }

  /// Liga/desliga "Esconder o que já passou" na aba Calendário (fica salvo).
  Widget _hidePastToggle() {
    final on = local['hidePast'] == true;
    return Align(
      alignment: Alignment.centerLeft,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: FilterChip(
          selected: on,
          showCheckmark: true,
          checkmarkColor: onAccent,
          selectedColor: gold,
          label: Text(
            'Esconder o que já passou',
            style: TextStyle(color: on ? onAccent : fg, fontWeight: FontWeight.w600),
          ),
          onSelected: (v) {
            local['hidePast'] = v;
            _persist();
          },
        ),
      ),
    );
  }

  Widget _dayOrWeek(List<CalEvent> items, DateTime now, VoidCallback share) {
    final day = _focused, week = agendaMode == 1;
    final offset = daysBetween(_anchor, day);
    final first = plusDays(day, -(offset % 7));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (week)
          DaySelector(
            anchor: first,
            selected: daysBetween(first, day),
            events: items,
            onSelect: (i) => _jumpDay(plusDays(first, i)),
          ),
        _calendarActions(items, now, share),
        _createRow(day),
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
    editing: agendaMode == 0,
  );
  Widget _routineLink() => Align(
    alignment: Alignment.centerLeft,
    child: TextButton.icon(
      onPressed: _studio,
      icon: const Icon(Icons.tune),
      label: const Text('Minha rotina'),
    ),
  );
  void _createGap(DateTime a, DateTime b, {int minutes = 60}) {
    if (writable.isEmpty) {
      _toast('Escolha uma agenda com permissão de edição em Ajustes.');
      return;
    }
    final hour = a.add(Duration(minutes: minutes));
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
    final request =
        'Ajude a planejar o dia ${dateBR(d)}. ${slots.isEmpty ? "Não há intervalos livres na jornada." : "Horários livres: $slots."}';
    await _requestReview(request, voice: false);
  }
}
