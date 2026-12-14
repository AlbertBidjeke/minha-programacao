part of 'main.dart';

typedef Redraw = void Function(VoidCallback);

extension _Studio on _HomeState {
  void _persist() {
    local.addAll({'view': view, 'swipe': swipe, 'drag': drag});
    prefs?.setString('studio', jsonEncode(local));
    _onLook();
  }

  List _list(String key) => local.putIfAbsent(key, () => []);
  Map _extra(CalEvent e) =>
      local.putIfAbsent('item.${e.styleKey}', () => <String, dynamic>{});
  Future<String?> _askText(String title, String hint) async {
    String value = '';
    return showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(title),
        content: TextField(
          autofocus: true,
          maxLength: 160,
          decoration: InputDecoration(hintText: hint, hintMaxLines: 3),
          onChanged: (v) => value = v.trim(),
          onSubmitted: (v) {
            if (v.trim().isNotEmpty) Navigator.pop(c, v.trim());
          },
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () {
              if (value.isNotEmpty) Navigator.pop(c, value);
            },
            child: const Text('Continuar'),
          ),
        ],
      ),
    );
  }

  Future<void> _page(
    String title,
    List<Widget> Function(BuildContext, Redraw) body,
  ) => Navigator.of(context).push<void>(
    MaterialPageRoute(
      builder: (c) => StatefulBuilder(
        builder: (c, redraw) => Scaffold(
          appBar: AppBar(title: Text(title)),
          body: SafeArea(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 48),
              children: body(c, (fn) {
                if (c.mounted && mounted) {
                  redraw(fn);
                  _persist();
                }
              }),
            ),
          ),
        ),
      ),
    ),
  );
  Widget _heading(String text) => Padding(
    padding: const EdgeInsets.only(top: 18, bottom: 8),
    child: Text(text, style: serif(22)),
  );
  Widget _link(IconData icon, String title, String sub, VoidCallback open) =>
      ListTile(
        contentPadding: EdgeInsets.zero,
        leading: Icon(icon, color: gold),
        title: Text(title),
        subtitle: Text(sub),
        trailing: const Icon(Icons.chevron_right),
        onTap: open,
      );
  Widget _tools() => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          FilledButton.tonalIcon(
            onPressed: _studio,
            icon: const Icon(Icons.tune),
            label: const Text('Minha rotina'),
          ),
          const SizedBox(width: 10),
          ActionChip(
            label: const Text('Criar por texto'),
            avatar: const Icon(Icons.auto_awesome),
            onPressed: _quick,
          ),
          const SizedBox(width: 10),
          ActionChip(
            label: const Text('Viagens'),
            avatar: const Icon(Icons.flight),
            onPressed: _trips,
          ),
        ],
      ),
    ),
  );
  void _studio() => _page(
    'Minha rotina',
    (c, r) => [
      _link(
        Icons.date_range,
        'Planejar semana',
        'Sugestões, prioridades e deslocamentos',
        _plan,
      ),
      _link(
        Icons.people_outline,
        'Agenda a dois',
        'Cruzar horários de duas agendas visíveis',
        _couple,
      ),
      _link(
        Icons.flight,
        'Minhas viagens',
        'Roteiros, dias fora e gastos',
        _trips,
      ),
      _link(
        Icons.library_add_check_outlined,
        'Editar em lote',
        'Datas, favoritos e categorias',
        _bulk,
      ),
      _link(
        Icons.restore,
        'Histórico e lixeira',
        'Recuperar os dados de um evento',
        _history,
      ),
      _link(
        Icons.notifications_outlined,
        'Avisos inteligentes',
        'Resumo diário, mudanças e lembretes',
        _alerts,
      ),
      _heading('Visual da aba Agenda'),
      Wrap(
        spacing: 8,
        children: [
          for (final v in ['Completa', 'Mês', 'Lista'])
            ChoiceChip(
              label: Text(v),
              selected: view == v,
              onSelected: (_) => r(() => view = v),
            ),
        ],
      ),
      SwitchListTile(
        title: const Text('Deslizar para mudar o mês'),
        value: swipe,
        onChanged: (v) => r(() => swipe = v),
      ),
      SwitchListTile(
        title: const Text('Arrastar para remarcar'),
        value: drag,
        onChanged: (v) => r(() => drag = v),
      ),
      _heading('Perfis'),
      const Text(
        'Guarde o tema, as agendas visíveis, os blocos do Início, a visualização e os gestos atuais.',
      ),
      for (final p in _list('profiles'))
        ListTile(
          leading: const Icon(Icons.person_outline),
          title: Text(p['name']),
          subtitle: Text('Aplicar · ${p['view']}'),
          trailing: IconButton(
            tooltip: 'Apagar perfil',
            icon: const Icon(Icons.close),
            onPressed: () => r(() => _list('profiles').remove(p)),
          ),
          onTap: () async {
            final ids = List<String>.from(p['hidden']);
            try {
              await _ch.invokeMethod('setHidden', {'ids': ids});
            } catch (_) {
              _toast('Não consegui aplicar as agendas.');
              return;
            }
            if (!c.mounted) return;
            r(() {
              hidden = ids.map(int.parse).toSet();
              look.themeId = p['theme'];
              look.months = p['months'];
              homeOrder = List<String>.from(p['order']);
              groupSize = p['size'];
              view = p['view'];
              swipe = p['swipe'];
              drag = p['drag'];
              prefs?.setStringList('hidden', ids);
              prefs?.setStringList('homeOrder', homeOrder);
              prefs?.setInt('groupSize', groupSize);
              lookUpdated(prefs);
            });
            Navigator.pop(c);
          },
        ),
      OutlinedButton.icon(
        icon: const Icon(Icons.add),
        label: const Text('Salvar perfil atual'),
        onPressed: () async {
          final name = await _askText(
            'Nome do perfil',
            'Trabalho, casa ou férias',
          );
          if (name != null) {
            r(
              () => _list('profiles').add({
                'name': name,
                'theme': look.themeId,
                'months': look.months,
                'hidden': hidden.map((i) => '$i').toList(),
                'order': homeOrder,
                'size': groupSize,
                'view': view,
                'swipe': swipe,
                'drag': drag,
              }),
            );
          }
        },
      ),
    ],
  );
  Future<void> _quick() async {
    if (writable.isEmpty) {
      _toast('Habilite uma agenda editável em Ajustes.');
      return;
    }
    final text = await _askText(
      'Criar por texto',
      'Consulta amanhã às 14h por 45 min em Recife',
    );
    if (text == null || !mounted || writable.isEmpty) return;
    final d = parseAppointment(text, writable.first['id'], DateTime.now());
    if (d == null) {
      _toast('Use, por exemplo, “Almoço 20/12 às 12:30”.');
      return;
    }
    await _edit(seed: d);
  }

  void _history() => _page(
    'Histórico e lixeira',
    (c, r) => [
      SwitchListTile(
        title: const Text('Guardar versões no celular'),
        value: local['historyOn'] == true,
        onChanged: (v) => r(() => local['historyOn'] = v),
      ),
      const Text(
        'Até 30 alterações ou exclusões feitas aqui. Recuperar cria uma cópia com nome, local, data e horário. Convites e outros dados não são restaurados.',
      ),
      if (_list('history').isNotEmpty)
        TextButton(
          onPressed: () async {
            final clear = await showDialog<bool>(
              context: c,
              builder: (d) => AlertDialog(
                title: const Text('Limpar o histórico deste celular?'),
                content: const Text(
                  'Isso apaga as cópias locais, inclusive as de agendas ocultas. Os eventos atuais serão mantidos.',
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(d),
                    child: const Text('Cancelar'),
                  ),
                  FilledButton(
                    onPressed: () => Navigator.pop(d, true),
                    child: const Text('Limpar'),
                  ),
                ],
              ),
            );
            if (clear == true) r(() => local['history'] = []);
          },
          child: const Text('Limpar histórico e lixeira'),
        ),
      for (final h in _list('history'))
        if (writable.any((x) => x['id'] == h['calendar']))
          ListTile(
            leading: Icon(h['removed'] ? Icons.delete_outline : Icons.history),
            title: Text(h['title']),
            subtitle: Text(
              '${h['removed'] ? 'Excluído' : 'Alterado'} em ${dateBR(DateTime.fromMillisecondsSinceEpoch(h['when']))} · Recuperar cópia',
            ),
            trailing: IconButton(
              tooltip: 'Esquecer',
              icon: const Icon(Icons.close),
              onPressed: () => r(() => _list('history').remove(h)),
            ),
            onTap: () => _edit(
              seed: Draft.fromEvent(
                CalEvent.fromMap({
                  ...h,
                  'calendarId': h['calendar'],
                  'eventId': 0,
                }),
              ),
            ),
          ),
      if (_list('history').isEmpty)
        const ListTile(title: Text('Sem versões salvas.')),
    ],
  );
  Future<void> _shiftBatch(
    BuildContext page,
    Set<String> keys,
    List<CalEvent> items,
    int days,
  ) async {
    if (_writing || keys.isEmpty) return;
    final ids = items
        .where((e) => keys.contains(e.styleKey))
        .map((e) => e.id)
        .toSet();
    final source = all.where((e) => ids.contains(e.id)).toList();
    if (source.isEmpty ||
        source.length != keys.length ||
        source.length > 40 ||
        source.any((e) => !writable.any((c) => c['id'] == e.calendarId))) {
      _toast('Escolha até 40 eventos individuais de agendas editáveis.');
      return;
    }
    final moved = [
      for (final e in source)
        Draft.fromEvent(e).move(plusDays(e.startDay, days)),
    ];
    final remaining = events.where((e) => !keys.contains(e.styleKey)).toList();
    final ok = await showDialog<bool>(
      context: page,
      builder: (dialog) => AlertDialog(
        title: Text('Remarcar ${source.length} compromisso(s)?'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Altera as agendas sincronizadas. Somente eventos individuais sem convidados. Categorias e favoritos não serão alterados.',
              ),
              for (final (i, d) in moved.indexed)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(d.title),
                  subtitle: Text(
                    '${dateBR(source[i].start)} → ${dateBR(d.start)} ${d.allDay ? "" : hm(d.start)}${overlapping(remaining, d.start, d.end).isNotEmpty ? " · Conflito" : ""}',
                  ),
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: const Text('Confirmar datas'),
          ),
        ],
      ),
    );
    if (ok != true || !page.mounted || _writing) return;
    _writing = true;
    try {
      if (await _ch.invokeMethod<bool>('writePermission') != true) {
        _toast('É preciso permitir a edição da agenda.');
        return;
      }
      if (!page.mounted) return;
      final count = await _ch.invokeMethod<int>('shiftEvents', {
        'rows': [
          for (final (i, e) in source.indexed)
            {
              ...moved[i].fields,
              'id': e.eventId,
              'originalBegin': e.beginMs,
              'originalEnd': e.endMs,
            },
        ],
      });
      if (count != source.length) throw StateError('batch');
      if (local['historyOn'] == true) {
        local['history'] = [
          for (final e in source)
            {
              ...Draft.fromEvent(e).fields,
              'when': DateTime.now().millisecondsSinceEpoch,
              'removed': false,
            },
          ..._list('history'),
        ].take(30).toList();
        _persist();
      }
      if (page.mounted) Navigator.pop(page);
      _toast('$count compromisso(s) remarcado(s).');
    } catch (_) {
      _toast(
        'Não foi possível remarcar a seleção. Confira séries, convites e alterações recentes.',
      );
    } finally {
      _writing = false;
      await _check();
    }
  }

  void _bulk() {
    final selected = <String>{};
    final items = periodData(events, start, look.months).inRange;
    String? category;
    bool? star;
    _page(
      'Editar em lote',
      (c, r) => [
        _heading('Remarcar na agenda'),
        const Text(
          'Selecione os compromissos abaixo e escolha o deslocamento para revisar as novas datas.',
        ),
        Wrap(
          spacing: 8,
          children: [
            for (final n in [-7, -1, 1, 7])
              ActionChip(
                label: Text('${n > 0 ? "+" : ""}$n d'),
                onPressed: selected.isEmpty
                    ? null
                    : () => _shiftBatch(c, selected, items, n),
              ),
          ],
        ),
        _heading('Personalizar cartões'),
        const Text(
          'As alterações valem para os cartões neste app, incluindo toda a série em eventos recorrentes.',
        ),
        _heading('Favorito'),
        Wrap(
          spacing: 6,
          children: [
            for (final v in [null, true, false])
              ChoiceChip(
                label: Text(
                  v == null
                      ? 'Manter'
                      : v
                      ? 'Sim'
                      : 'Não',
                ),
                selected: star == v,
                onSelected: (_) => r(() => star = v),
              ),
          ],
        ),
        _heading('Categoria'),
        Wrap(
          spacing: 6,
          children: [
            for (final t in [
              ...types,
              otherType,
              ...customCategories.keys.map((k) => customType(k)!),
            ])
              FilterChip(
                label: Text(t.one),
                selected: category == t.key,
                onSelected: (v) => r(() => category = v ? t.key : null),
              ),
          ],
        ),
        FilledButton(
          onPressed: selected.isEmpty || category == null && star == null
              ? null
              : () async {
                  final updated = {...styles};
                  for (final k in selected) {
                    updated[k] = EventStyle.fromJson({
                      ...?styles[k]?.toJson(),
                      'category': ?category,
                      'favorite': ?star,
                    });
                  }
                  if (await prefs?.setString(
                            'eventStyles',
                            jsonEncode(updated),
                          ) ==
                          true &&
                      c.mounted) {
                    styles = updated;
                    _onLook();
                    Navigator.pop(c);
                  }
                },
          child: Text('Aplicar a ${selected.length} cartões'),
        ),
        for (final e in items)
          CheckboxListTile(
            title: Text(e.title),
            subtitle: Text(e.dateLabel().$1),
            value: selected.contains(e.styleKey),
            onChanged: (v) => r(
              () => v == true
                  ? selected.add(e.styleKey)
                  : selected.remove(e.styleKey),
            ),
          ),
      ],
    );
  }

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
  void _trips() {
    List<List<CalEvent>> currentTrips() =>
        itineraries(periodData(events, start, look.months).inRange);
    _page('Minhas viagens', (c, r) {
      final trips = currentTrips();
      return [
        Text(
          'A partir de ${meses[start.month - 1]} · ${look.months} mês(es). Viagens em dias seguidos formam um roteiro.',
        ),
        if (trips.isEmpty)
          const ListTile(
            title: Text('Sem viagens neste período.'),
            subtitle: Text('Use a categoria de viagem em Personalizar cartão.'),
          ),
        for (final trip in trips) ...[
          _heading(
            '${dateBR(trip.first.start)} · ${daysBetween(trip.first.startDay, trip.map((e) => e.lastDay).reduce((a, b) => a.isAfter(b) ? a : b)) + 1} dia(s) fora',
          ),
          Text(
            'Gastos por série · ${money({for (final e in trip) e.styleKey: _total(e)}.values.fold<int>(0, (a, b) => a + b))}',
          ),
          for (final e in trip)
            Card(
              child: Column(
                children: [
                  ListTile(
                    title: Text(e.title),
                    subtitle: Text('${e.dateLabel().$1} · ${e.location}'),
                    onTap: () => _cardOptions(e),
                  ),
                  Wrap(
                    children: [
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
                        TextButton(
                          onPressed: () async {
                            try {
                              await _ch.invokeMethod('forecast', {
                                'place': e.location,
                              });
                            } catch (_) {
                              _toast('Não foi possível abrir o navegador.');
                            }
                          },
                          child: const Text('Previsão na web ↗'),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
        ],
      ];
    });
  }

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
    final chosen = cals.take(2).map((x) => x['id'] as int).toSet();
    _page(pair ? 'Agenda a dois' : 'Planejar semana', (c, r) {
      final now = DateTime.now(), first = dayOnly(now);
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
              onChanged: (v) => r(
                () => v == true
                    ? chosen.add(cal['id'])
                    : chosen.remove(cal['id']),
              ),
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
        if (!pair || chosen.length == 2) ...[
          const Text(
            'Primeiro horário disponível de cada dia. Toque para preparar um compromisso.',
          ),
          for (int i = 0; i < 7; i++)
            if (local['business'] != true || plusDays(first, i).weekday < 6)
              Builder(
                builder: (_) {
                  final day = plusDays(first, i);
                  final free = freeSlot(
                    source,
                    day,
                    now,
                    local['from'] ?? 9,
                    local['until'] ?? 18,
                    length,
                    gap,
                  );
                  final busy = occupiedMinutes(
                    source.where((e) => e.covers(day)),
                    day,
                  );
                  final heavy = busy >= threshold * 60;
                  return ListTile(
                    leading: Icon(
                      heavy ? Icons.warning_amber : Icons.schedule,
                      color: heavy ? gold : null,
                    ),
                    title: Text(
                      '${dsem[day.weekday - 1]}, ${day.day} · ${free == null ? "Sem janela" : hm(free)}',
                    ),
                    subtitle: Text(
                      '${busy ~/ 60}h${pad(busy % 60)} ocupado(s)${heavy ? " · Sobrecarga" : ""}',
                    ),
                    onTap: free == null
                        ? null
                        : () {
                            if (writable.isEmpty) {
                              _toast('Nenhuma agenda editável.');
                              return;
                            }
                            _edit(
                              seed: Draft(
                                writable.first['id'],
                                pair ? 'Tempo a dois' : '',
                                '',
                                free,
                                free.add(Duration(minutes: length)),
                                false,
                              ),
                            ).then((_) => r(() {}));
                          },
                  );
                },
              ),
        ] else
          const Text('Escolha exatamente duas agendas.'),
      ];
    });
  }

  void _alerts() {
    final settings = Map<String, dynamic>.from(local['alerts'] ?? {});
    _page(
      'Avisos inteligentes',
      (c, r) => [
        for (final entry in const {
          'daily': 'Resumo diário a partir das 8h',
          'changes': 'Mudanças de horário, título ou local',
          'quiet': 'Silenciar avisos das 22h às 7h',
        }.entries)
          SwitchListTile(
            title: Text(entry.value),
            value: settings[entry.key] == true,
            onChanged: (v) => r(() => settings[entry.key] = v),
          ),
        _heading('Lembretes por categoria'),
        const Text(
          'Eventos com horário, identificados pelo título e pela descrição originais. O Android pode atrasar o aviso.',
        ),
        Wrap(
          spacing: 8,
          children: [
            for (final entry in const {
              'travel': 'Viagens',
              'work': 'Reuniões',
              'health': 'Consultas',
              'all': 'Todos',
            }.entries)
              FilterChip(
                label: Text(entry.value),
                selected: settings[entry.key] == true,
                onSelected: (v) => r(() => settings[entry.key] = v),
              ),
          ],
        ),
        _heading('Antecedência'),
        Wrap(
          spacing: 8,
          children: [
            for (final n in [30, 60, 120])
              ChoiceChip(
                label: Text('$n min'),
                selected: (settings['lead'] ?? 60) == n,
                onSelected: (_) => r(() => settings['lead'] = n),
              ),
          ],
        ),
        const SizedBox(height: 20),
        FilledButton(
          onPressed: () async {
            try {
              final ok = await _ch.invokeMethod<bool>('alerts', {
                'settings': jsonEncode(settings),
              });
              if (!c.mounted) return;
              if (ok != true) {
                _toast('Ative as notificações no Android.');
                return;
              }
              r(() => local['alerts'] = settings);
              Navigator.pop(c);
              _toast('Avisos salvos.');
            } catch (_) {
              _toast('Não foi possível configurar os avisos.');
            }
          },
          child: const Text('Salvar avisos'),
        ),
      ],
    );
  }
}
