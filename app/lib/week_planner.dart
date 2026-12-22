part of 'main.dart';

extension _Planner on _HomeState {
  Widget _choiceRow(
    String label,
    String key,
    List<int> values,
    int fallback,
    Redraw r,
    String suffix,
  ) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      _heading(label),
      Wrap(
        spacing: 6,
        children: [
          for (final v in values)
            ChoiceChip(
              label: Text('$v$suffix'),
              selected: (local[key] ?? fallback) == v,
              onSelected: (_) => r(() => local[key] = v),
            ),
        ],
      ),
    ],
  );
  void _plan() => _week(false);
  void _couple() => _week(true);
  Widget _pairGuide(bool needsHelp) {
    const steps = [
      (
        'Compartilhar pelo computador',
        'No Google Agenda, em “Minhas agendas”, clique nos três pontos ao lado da sua agenda e abra “Configurações e compartilhamento”.',
      ),
      (
        'Enviar o convite',
        'Adicione o e-mail Google da outra pessoa. Escolha mostrar só os horários livres e ocupados e clique em “Enviar”.',
      ),
      (
        'Aceitar e sincronizar',
        'Abra o link do e-mail com a conta convidada. No menu do Google Agenda no Android, marque a agenda. Em Configurações, selecione a agenda e ative “Sincronizar”, se disponível.',
      ),
      (
        'Conferir neste celular',
        'Toque em “Atualizar agendas” e marque uma de cada pessoa. Confira se um horário ocupado ficou fora das sugestões.',
      ),
    ];
    return Material(
      color: gold.withValues(alpha: .07),
      borderRadius: BorderRadius.circular(18),
      clipBehavior: Clip.antiAlias,
      child: ExpansionTile(
        initiallyExpanded: needsHelp,
        shape: const Border(),
        collapsedShape: const Border(),
        title: Text(
          'Como integrar as agendas',
          style: TextStyle(color: fg, fontWeight: FontWeight.w700),
        ),
        childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 6),
        children: [
          for (final (index, step) in steps.indexed)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CircleAvatar(
                    radius: 12,
                    backgroundColor: gold,
                    foregroundColor: onAccent,
                    child: Text(
                      '${index + 1}',
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          step.$1,
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            color: fg,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(step.$2, style: TextStyle(color: fg)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  void _week(bool pair) {
    bool refreshing = false;
    _page(pair ? 'Agenda a dois' : 'Planejar semana', (c, r) {
      final cals = calendars
          .where((x) => x['visible'] == true && !hidden.contains(x['id']))
          .toList();
      final chosen = (local['pair'] as List? ?? const [])
          .whereType<int>()
          .where((id) => cals.any((cal) => cal['id'] == id))
          .toSet();
      final pairReady =
          chosen.length == 2 && !refreshing && !syncFailed && lastSync != null;
      final now = DateTime.now(), first = dayOnly(now);
      final destinations = plannerCalendars(writable, pair ? chosen : null);
      final source = events
          .where((e) => !pair || chosen.contains(e.calendarId))
          .toList();
      final int gap = local['buffer'] ?? 15,
          length = local['minutes'] ?? 60,
          threshold = local['load'] ?? 8;
      final priority = source.where(
        (e) =>
            e.activeAtOrAfter(now) &&
            e.start.isBefore(plusDays(first, 7)) &&
            local['item.${e.styleKey}']?['priority'] == 'Alta',
      );
      return [
        if (pair) ...[
          _pairGuide(cals.length < 2),
          const SizedBox(height: 12),
          Text(
            'Escolha uma agenda de cada pessoa',
            style: TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 17,
              color: fg,
            ),
          ),
          Text(
            '${chosen.length} de 2 selecionadas',
            style: TextStyle(color: fgSoft),
          ),
          for (final cal in cals)
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(cal['name']),
              subtitle:
                  cal['account'] == cal['name'] ||
                      (cal['account'] ?? '').isEmpty
                  ? null
                  : Text(cal['account']),
              secondary: () {
                final p = chosen.length == 2 ? _pairOwners() : null;
                final id = (cal['id'] as num).toInt();
                if (p == null || (id != p.$1 && id != p.$2)) return null;
                return OwnerTag(id == p.$1 ? 'me' : 'her');
              }(),
              value: chosen.contains(cal['id']),
              onChanged:
                  refreshing ||
                      (chosen.length >= 2 && !chosen.contains(cal['id']))
                  ? null
                  : (v) => r(() {
                      if (v == true) {
                        chosen.add(cal['id']);
                      } else {
                        chosen.remove(cal['id']);
                      }
                      local['pair'] = chosen.toList();
                    }),
            ),
          if (chosen.length == 2 && _pairOwners() != null)
            Padding(
              padding: const EdgeInsets.only(top: 4, bottom: 8),
              child: Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text('Compromissos que estão nas duas agendas aparecem uma vez, como "A dois".',
                      style: TextStyle(color: fgSoft, fontSize: 13.5)),
                  TextButton.icon(
                    icon: const Icon(Icons.swap_horiz, size: 18),
                    label: const Text('Trocar Meu e Dela'),
                    onPressed: () => r(() {
                      local['pairMine'] = _pairOwners()!.$2;
                      _persist();
                    }),
                  ),
                ],
              ),
            ),
          for (final cal in calendars.where((x) => x['visible'] != true && x['google'] == true))
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(cal['name'], style: TextStyle(color: fgSoft)),
              subtitle: const Text('Desligada no celular'),
              trailing: FilledButton(
                style: FilledButton.styleFrom(backgroundColor: gold, foregroundColor: onAccent),
                onPressed: refreshing
                    ? null
                    : () async {
                        r(() => refreshing = true);
                        await _enableCalendar(cal);
                        if (c.mounted && mounted) r(() => refreshing = false);
                      },
                child: const Text('Ligar'),
              ),
            ),
          OutlinedButton.icon(
            icon: const Icon(Icons.refresh),
            label: Text(refreshing ? 'Atualizando…' : 'Atualizar agendas'),
            onPressed: refreshing
                ? null
                : () async {
                    r(() => refreshing = true);
                    await _syncCalendarsNow();
                    if (c.mounted && mounted) r(() => refreshing = false);
                  },
          ),
          TextButton.icon(
            icon: const Icon(Icons.sync, size: 18),
            label: const Text('Falta uma agenda compartilhada? Abrir sincronização'),
            onPressed: () => _ch.invokeMethod('openSync').catchError((_) => null),
          ),
          if (syncFailed || lastSync == null)
            const Text(
              'Confira a permissão de calendário do app e tente atualizar novamente.',
            )
          else if (cals.length < 2)
            const Text(
              'Falta uma agenda? Confira Ajustes → Agendas visíveis. Alguns celulares não sincronizam apenas livre/ocupado. Verifique no Google Agenda antes de usar as sugestões.',
            )
          else if (chosen.length == 2)
            const Text(
              'Para trocar, desmarque uma agenda. Salvar um evento grava apenas na agenda escolhida e não convida a outra pessoa.',
            ),
          if (pairReady)
            TextButton.icon(
              onPressed: () {
                r(() => local['pair'] = chosen.toList());
                _pinWidget('pair');
              },
              icon: const Icon(Icons.widgets_outlined),
              label: const Text('Adicionar Nosso tempo'),
            ),
        ],
        if (!pair || pairReady)
          ExpansionTile(
            title: Text('Regras · $length min + $gap min de margem'),
            children: [
              _choiceRow('Início', 'from', [6, 8, 9, 10], 9, r, 'h'),
              _choiceRow('Fim', 'until', [16, 18, 20, 22], 18, r, 'h'),
              _choiceRow(
                'Tempo livre',
                'minutes',
                [30, 60, 90, 120],
                60,
                r,
                ' min',
              ),
              _choiceRow(
                'Margem para deslocamento',
                'buffer',
                [0, 15, 30, 60],
                15,
                r,
                ' min',
              ),
              _choiceRow(
                'Sobrecarga a partir de',
                'load',
                [4, 6, 8, 10],
                8,
                r,
                'h',
              ),
              SwitchListTile(
                title: const Text('Apenas dias úteis'),
                value: local['business'] == true,
                onChanged: (v) => r(() => local['business'] = v),
              ),
            ],
          ),
        if (!pair && priority.isNotEmpty)
          _group('Prioridade alta', priority.toList()),
        if (!pair && (syncFailed || lastSync == null))
          const Text("Atualize a agenda antes de planejar.")
        else if (!pair || pairReady) ...[
          const Text(
            'Abra o dia para escolher um horário. A barra indica quanto do limite diário já está ocupado.',
          ),
          for (int i = 0; i < 7; i++)
            if (local['business'] != true || plusDays(first, i).weekday < 6)
              Builder(
                builder: (_) {
                  final day = plusDays(first, i);
                  final slots = freeSlots(
                    source,
                    day,
                    now,
                    local['from'] ?? 9,
                    local['until'] ?? 18,
                    length,
                    gap,
                  ).toList();
                  return DayOptions(
                    day: day,
                    slots: slots,
                    minutes: length,
                    busy: occupiedMinutes(
                      source.where((e) => e.covers(day)),
                      day,
                    ),
                    limit: threshold * 60,
                    choose: (free) async {
                      if (destinations.isEmpty) {
                        _toast('Selecione uma agenda com permissão de edição.');
                        return;
                      }
                      await _edit(
                        allowedCalendars: pair ? chosen : null,
                        seed: Draft(
                          destinations.first['id'],
                          pair ? 'Tempo a dois' : '',
                          '',
                          free,
                          free.add(Duration(minutes: length)),
                          false,
                        ),
                      );
                      r(() {});
                    },
                  );
                },
              ),
        ],
      ];
    });
  }

  /// Pede ao Android para sincronizar as contas Google e espera a lista de agendas mudar.
  /// Agendas compartilhadas novas só chegam ao celular depois dessa sincronização.
  Future<void> _syncCalendarsNow() async {
    final before = calendars.length;
    int asked = 0;
    try {
      asked = await _ch.invokeMethod<int>('syncCalendars') ?? 0;
    } catch (_) {}
    await _check();
    if (asked == 0) return;
    for (var i = 0; i < 5 && calendars.length <= before; i++) {
      await Future.delayed(const Duration(seconds: 4));
      if (!mounted) return;
      await _check();
    }
    if (!mounted) return;
    if (calendars.length > before) {
      _toast('Agendas atualizadas. ✨');
    } else {
      _toast('Pedi a sincronização ao celular. Se a agenda ainda não aparecer, toque em "Abrir sincronização".');
    }
  }

  /// Liga a sincronização de uma agenda que o Android deixou desligada (comum em agendas
  /// compartilhadas) e recarrega até ela aparecer. Pede antes a permissão de editar a agenda.
  Future<void> _enableCalendar(Map cal) async {
    bool ok = false;
    try {
      final can = await _ch.invokeMethod<bool>('writePermission') ?? false;
      if (!can) {
        _toast('Para ligar a agenda, permita que o app edite a agenda.');
        return;
      }
      ok = await _ch.invokeMethod<bool>('enableCalendar', {'id': (cal['id'] as num).toInt()}) ?? false;
    } catch (_) {}
    if (!ok) {
      _toast('O celular não deixou ligar daqui. Use "Abrir sincronização".');
      return;
    }
    for (var i = 0; i < 4; i++) {
      await _check();
      if (!mounted) return;
      if (calendars.any((x) => x['id'] == cal['id'] && x['visible'] == true)) break;
      await Future.delayed(const Duration(seconds: 3));
    }
    _toast('Agenda ligada. Os compromissos dela chegam em alguns instantes. ✨');
  }
}
