part of 'main.dart';

extension _Alerts on _HomeState {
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
          'Vale para eventos com horário. A categoria escolhida no cartão tem prioridade sobre a leitura do título. O Android pode atrasar o aviso.',
        ),
        Wrap(
          spacing: 8,
          children: [
            for (final entry in <String, String>{
              'travel': 'Viagens',
              'work': 'Reuniões',
              'health': 'Consultas',
              for (final type in types)
                if (!['travel', 'health', 'work'].contains(type.key))
                  type.key: type.many,
              for (final item in customCategories.entries)
                item.key: item.value['name'],
              'other': 'Outros',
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
