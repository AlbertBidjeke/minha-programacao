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
  void _week(bool pair) {
    final cals = calendars
        .where((x) => x['visible'] == true && !hidden.contains(x['id']))
        .toList();
    final chosen =
        (local['pair'] as List?)
            ?.cast<int>()
            .where((id) => cals.any((c) => c['id'] == id))
            .toSet() ??
        cals.take(2).map((x) => x['id'] as int).toSet();
    _page(pair ? 'Agenda a dois' : 'Planejar semana', (c, r) {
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
          const Text(
            'Selecione duas agendas já sincronizadas para encontrar tempo em comum. Nenhum convite é enviado.',
          ),
          for (final cal in cals)
            CheckboxListTile(
              title: Text(cal['name']),
              value: chosen.contains(cal['id']),
              onChanged: (v) => r(() {
                if (v == true) {
                  chosen.add(cal['id']);
                } else {
                  chosen.remove(cal['id']);
                }
                local['pair'] = chosen.toList();
              }),
            ),
          if (chosen.length == 2)
            TextButton.icon(
              onPressed: () {
                r(() => local['pair'] = chosen.toList());
                _pinWidget('pair');
              },
              icon: const Icon(Icons.widgets_outlined),
              label: const Text('Adicionar Nosso tempo'),
            ),
        ],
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
        if (syncFailed || lastSync == null)
          const Text("Atualize a agenda antes de planejar.")
        else if (!pair || chosen.length == 2) ...[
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
        ] else
          const Text('Escolha exatamente duas agendas.'),
      ];
    });
  }
}
