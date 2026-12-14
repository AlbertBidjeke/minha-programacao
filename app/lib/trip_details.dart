part of 'main.dart';

extension _TripDetails on _HomeState {
  Future<void> _details(CalEvent e) {
    final data = _extra(e);
    final tasks = data.putIfAbsent('tasks', () => []) as List,
        files = data.putIfAbsent('files', () => []) as List,
        costs = data.putIfAbsent('costs', () => []) as List;
    return _page(
      e.title,
      (c, r) => [
        const Text('Dados locais do compromisso ou da série.'),
        _heading('Prioridade'),
        Wrap(
          spacing: 8,
          children: [
            for (final p in ['Baixa', 'Normal', 'Alta'])
              ChoiceChip(
                label: Text(p),
                selected: (data['priority'] ?? 'Normal') == p,
                onSelected: (_) => r(() => data['priority'] = p),
              ),
          ],
        ),
        _heading(
          'Tarefas · ${tasks.where((t) => t['done'] == true).length}/${tasks.length}',
        ),
        if (e.type.key == 'travel')
          Wrap(
            spacing: 6,
            children: [
              for (final suggestion in preparationFor(e))
                if (!tasks.any((t) => t['name'] == suggestion))
                  ActionChip(
                    avatar: const Icon(Icons.add, size: 16),
                    label: Text(suggestion),
                    onPressed: () =>
                        r(() => tasks.add({'name': suggestion, 'done': false})),
                  ),
            ],
          ),
        for (final t in tasks)
          CheckboxListTile(
            title: Text(t['name']),
            value: t['done'],
            onChanged: (v) => r(() => t['done'] = v),
            secondary: IconButton(
              tooltip: 'Excluir tarefa',
              icon: const Icon(Icons.close),
              onPressed: () => r(() => tasks.remove(t)),
            ),
          ),
        OutlinedButton(
          onPressed: () async {
            final name = await _askText('Nova tarefa', 'Fazer check-in');
            if (name != null) r(() => tasks.add({'name': name, 'done': false}));
          },
          child: const Text('Adicionar tarefa'),
        ),
        _heading('Anexos'),
        for (final file in files)
          ListTile(
            title: Text(file['name']),
            leading: const Icon(Icons.attach_file),
            onTap: () async {
              try {
                await _ch.invokeMethod('openFile', file);
              } catch (_) {
                _toast('Arquivo indisponível ou sem leitor.');
              }
            },
            trailing: IconButton(
              tooltip: 'Desvincular',
              icon: const Icon(Icons.close),
              onPressed: () async {
                r(() => files.remove(file));
                final linked = local.entries
                    .where((e) => e.key.startsWith('item.'))
                    .any(
                      (entry) => ((entry.value['files'] ?? []) as List).any(
                        (item) => item['uri'] == file['uri'],
                      ),
                    );
                if (!linked) {
                  try {
                    await _ch.invokeMethod('releaseFile', file);
                  } catch (_) {
                    _toast(
                      'Arquivo desvinculado. Confira o acesso no Android.',
                    );
                  }
                }
              },
            ),
          ),
        OutlinedButton(
          onPressed: () async {
            try {
              final file = await _ch.invokeMapMethod<String, dynamic>('attach');
              if (file != null) r(() => files.add(file));
            } catch (_) {
              _toast('Não foi possível vincular este arquivo.');
            }
          },
          child: const Text('Vincular arquivo do celular'),
        ),
        _heading('Despesas · ${money(_total(e))}'),
        for (final cost in costs)
          ListTile(
            title: Text(cost['label']),
            subtitle: Text(money(cost['amount'])),
            trailing: IconButton(
              tooltip: 'Excluir despesa',
              icon: const Icon(Icons.close),
              onPressed: () => r(() => costs.remove(cost)),
            ),
          ),
        OutlinedButton(
          onPressed: () async {
            final label = await _askText('Despesa', 'Hospedagem');
            if (label == null || !c.mounted) return;
            final price = await _askText('Valor em reais', '125,90');
            if (price == null) return;
            final value = cents(price);
            if (value == null || value == 0) {
              _toast('Valor inválido. Use 125,90.');
              return;
            }
            r(() => costs.add({'label': label, 'amount': value}));
          },
          child: const Text('Lançar despesa'),
        ),
      ],
    );
  }

  int _total(CalEvent e) =>
      ((local['item.${e.styleKey}']?['costs'] ?? []) as List).fold<int>(
        0,
        (s, v) => s + (v['amount'] as int),
      );
  String _tripTitle(List<CalEvent> trip) {
    final end = trip
        .map((e) => e.lastDay)
        .reduce((a, b) => a.isAfter(b) ? a : b);
    final days = daysBetween(trip.first.startDay, end) + 1;
    return '${dateBR(trip.first.start)} · $days ${days == 1 ? "dia" : "dias"} fora';
  }

  void _trips() => _page('Minhas viagens', _tripContent);
  List<Widget> _tripContent(BuildContext c, Redraw r, {CalEvent? focus}) {
    final trips = itineraries(
      focus == null ? periodData(events, start, look.months).inRange : events,
    ).where((group) => focus == null || group.any((e) => e.id == focus.id));
    return [
      if (!demo && focus == null)
        FilledButton.icon(
          onPressed: () {
            if (writable.isEmpty) {
              _toast('Sem agenda editável.');
              return;
            }
            final a = _focused.add(const Duration(hours: 9));
            _edit(
              seed: Draft(
                writable.first['id'],
                'Viagem',
                '',
                a,
                a.add(const Duration(hours: 1)),
                false,
              ),
            );
          },
          icon: const Icon(Icons.add),
          label: const Text('Nova viagem'),
        ),
      if (focus == null) ...[
        const SizedBox(height: 10),
        Text(
          'Voos, reservas e hospedagens em dias seguidos formam um roteiro. Para corrigir a categoria, toque no evento e personalize o cartão.',
          style: TextStyle(color: fgSoft),
        ),
      ],
      if (trips.isEmpty)
        const ListTile(
          title: Text('Sem viagens neste período.'),
          subtitle: Text('Use a categoria de viagem em Personalizar cartão.'),
        ),
      for (final trip in trips) ...[
        _heading(_tripTitle(trip)),
        Text(
          'Gastos por série · ${money({for (final e in trip) e.styleKey: _total(e)}.values.fold<int>(0, (a, b) => a + b))}',
        ),
        for (final e in trip)
          Card(
            color: panelColor,
            child: Column(
              children: [
                ListTile(
                  title: Text(e.title),
                  subtitle: Text(
                    [
                      e.dateLabel().$1,
                      if (e.location.isNotEmpty) e.location,
                    ].join(' · '),
                  ),
                  onTap: () => _cardOptions(e),
                ),
                Wrap(
                  children: [
                    if (!demo)
                      TextButton(
                        onPressed: () async {
                          await _details(e);
                          r(() {});
                        },
                        child: const Text('Organizar'),
                      ),
                    if (e.location.trim().isNotEmpty) ...[
                      TextButton(
                        onPressed: () => _openMap(e),
                        child: const Text('Mapa'),
                      ),
                    ],
                    TextButton(
                      onPressed: () => Navigator.push(
                        c,
                        MaterialPageRoute(
                          builder: (_) =>
                              WeatherPage(first: e.startDay, last: e.lastDay),
                        ),
                      ),
                      child: const Text('Previsão'),
                    ),
                  ],
                ),
              ],
            ),
          ),
      ],
    ];
  }
}
