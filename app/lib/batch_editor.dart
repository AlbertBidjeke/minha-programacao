part of 'main.dart';

extension _BatchEditor on _HomeState {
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
                    _syncAppearance();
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
}
