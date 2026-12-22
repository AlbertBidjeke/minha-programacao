import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import 'model.dart';
import 'widgets.dart';

const homeLabels = {
  'next': 'Próximo compromisso',
  'week': 'Semana',
  'links': 'Atalhos',
  'new': 'Novos eventos',
  'stars': 'Favoritos',
  'conflicts': 'Conflitos',
  'trips': 'Viagens',
  'tips': 'Dicas',
};
const initialOrder = ['week', 'new', 'next'];

Future<List<String>?> organize(BuildContext context, List<String> current) {
  final order = [
    ...current,
    ...homeLabels.keys.where((e) => !current.contains(e)),
  ];
  final active = current.toSet();
  return showModalBottomSheet<List<String>>(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, refresh) => SafeArea(
        child: SizedBox(
          height: MediaQuery.sizeOf(ctx).height * .76,
          child: Column(
            children: [
              Text('Editar início', style: serif(25)),
              const Padding(
                padding: EdgeInsets.all(12),
                child: Text(
                  'Arraste pelas alças para ordenar. Marque as seções que quer ver quando houver conteúdo.',
                ),
              ),
              Expanded(
                child: ReorderableListView(
                  buildDefaultDragHandles: false,
                  onReorderItem: (a, b) => refresh(() {
                    final key = order.removeAt(a);
                    order.insert(b, key);
                  }),
                  children: [
                    for (final (i, k) in order.indexed)
                      CheckboxListTile(
                        key: ValueKey(k),
                        title: Text(homeLabels[k]!),
                        value: active.contains(k),
                        onChanged: (v) => refresh(() {
                          if (v == true) {
                            active.add(k);
                          } else {
                            active.remove(k);
                          }
                        }),
                        secondary: ReorderableDragStartListener(
                          index: i,
                          child: const Icon(Icons.drag_handle),
                        ),
                      ),
                  ],
                ),
              ),
              FilledButton(
                onPressed: active.isEmpty
                    ? null
                    : () => Navigator.pop(
                        ctx,
                        order.where(active.contains).toList(),
                      ),
                child: const Text('Aplicar ao início'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(ctx, initialOrder),
                child: const Text('Restaurar padrão'),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

const widgetModes = {
  'day': 'Minha agenda',
  'next': 'Próximo compromisso',
  'now': 'Agora',
  'upcoming': 'A seguir',
  'week': 'Minha semana',
  'month': 'Mês',
  'two': 'Dois meses',
  'muse': 'Abrir o Muse',
  'tomorrow': 'Amanhã',
  'slot': 'Tempo livre',
  'travel': 'Viagens',
  'tasks': 'Checklist',
  'pair': 'Nosso tempo',
  'special': 'Datas especiais',
  'minimal': 'Agenda minimalista',
  'morning': 'Bom dia',
  'timeline': 'Linha do tempo',
  'list': 'Lista',
  'count': 'Contagem',
  'free': 'Dias livres',
  'auto': 'Automático',
};

Future<void> widgetEditor(
  BuildContext context,
  MethodChannel channel,
  List<Map> calendars,
  VoidCallback pin,
) async {
  final ids = await channel.invokeListMethod<int>('widgetIds') ?? [];
  if (!context.mounted) return;
  if (ids.isEmpty) {
    pin();
    return;
  }
  final id = ids.length == 1
      ? ids.first
      : await showModalBottomSheet<int>(
          context: context,
          builder: (ctx) => SafeArea(
            child: ListView(
              shrinkWrap: true,
              children: [
                for (final i in ids)
                  ListTile(
                    title: Text('Widget #$i'),
                    onTap: () => Navigator.pop(ctx, i),
                  ),
              ],
            ),
          ),
        );
  if (id == null) return;
  final opts = jsonDecode(
    await channel.invokeMethod<String>('widgetStyle', {'id': id}) ?? '{}',
  ) as Map;
  if (!context.mounted) return;
  final saved = await showModalBottomSheet<bool>(
    context: context,
    useSafeArea: true,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, refresh) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.all(18),
          children: [
            Text('Widget #$id', style: serif(24)),
            Wrap(
              spacing: 6,
              children: [
                for (final mode in widgetModes.entries)
                  ChoiceChip(
                    label: Text(mode.value),
                    selected: (opts['mode'] ?? 'list') == mode.key,
                    onSelected: (_) => refresh(() {
                      opts['mode'] = mode.key;
                      opts['today'] = false;
                    }),
                  ),
              ],
            ),
            if (opts['mode'] == 'month')
              const Text(
                'Amplie o widget para visualizar a grade. A cor destaca dias ocupados e o sublinhado indica hoje.',
              ),
            if (opts['mode'] == 'count')
              const Text('Estimativa atualizada periodicamente pelo Android.'),
            if (opts['mode'] == 'auto')
              const Text(
                'Mostra viagem em andamento, depois o dia ou o próximo evento.',
              ),
            const Text('Máximo de compromissos'),
            Wrap(
              spacing: 8,
              children: [
                for (int i = 1; i <= 4; i++)
                  ChoiceChip(
                    label: Text('$i'),
                    selected: (opts['limit'] ?? 4) == i,
                    onSelected: (_) => refresh(() => opts['limit'] = i),
                  ),
              ],
            ),
            for (final item in {
              if ((opts['mode'] ?? 'list') == 'list') 'today': 'Somente hoje',
              'private': 'Ocultar nomes e locais',
              'location': 'Mostrar local',
            }.entries)
              SwitchListTile(
                title: Text(item.value),
                value: opts[item.key] ?? (item.key == 'location'),
                onChanged: (v) => refresh(() => opts[item.key] = v),
              ),
            const Text('De quem'),
            Wrap(
              spacing: 6,
              children: [
                for (final w in const {
                  'all': 'Todos',
                  'mine': 'Só os meus',
                  'hers': 'Só os dela',
                }.entries)
                  ChoiceChip(
                    label: Text(w.value),
                    selected: (opts['who'] ?? 'all') == w.key,
                    onSelected: (_) => refresh(() => opts['who'] = w.key),
                  ),
              ],
            ),
            Text(
              '"Só os meus" esconde os compromissos Dela e mantém os A dois. Usa as duas agendas escolhidas em Rotina → A dois.',
              style: TextStyle(fontSize: 13.5, color: fgSoft),
            ),
            const Text('Agenda'),
            Wrap(
              spacing: 6,
              children: [
                ChoiceChip(
                  label: const Text('Todas'),
                  selected: (opts['calendar'] ?? -1) == -1,
                  onSelected: (_) => refresh(() => opts['calendar'] = -1),
                ),
                for (final c in calendars)
                  ChoiceChip(
                    label: Text(c['name']),
                    selected: opts['calendar'] == c['id'],
                    onSelected: (_) =>
                        refresh(() => opts['calendar'] = c['id']),
                  ),
              ],
            ),
            const Text('Fundo'),
            Wrap(
              spacing: 6,
              children: [
                ChoiceChip(
                  label: const Text('Padrão'),
                  selected: opts['background'] == null,
                  onSelected: (_) => refresh(() {
                    opts.remove('background');
                    opts.remove('opacity');
                  }),
                ),
                for (final a in {
                  'Noite': 0xff101927,
                  'Vinho': 0xff38192b,
                  'Floresta': 0xff132f24,
                }.entries)
                  ChoiceChip(
                    label: Text(a.key),
                    selected: opts['background'] == a.value,
                    onSelected: (_) =>
                        refresh(() => opts['background'] = a.value),
                  ),
              ],
            ),
            Text('Opacidade · ${opts['opacity'] ?? 90}%'),
            Slider(
              value: (opts['opacity'] ?? 90).toDouble(),
              min: 25,
              max: 100,
              divisions: 15,
              onChanged: (v) => refresh(() {
                opts['opacity'] = v.round();
                opts['background'] ??= 0xff101927;
              }),
            ),
            const Text('Cor dos horários'),
            Wrap(
              children: [
                for (final c in palette)
                  IconButton(
                    onPressed: () =>
                        refresh(() => opts['accent'] = c.toARGB32()),
                    icon: CircleAvatar(
                      radius: 16,
                      backgroundColor: c,
                      child: opts['accent'] == c.toARGB32()
                          ? Icon(Icons.done, color: textOn(c))
                          : null,
                    ),
                  ),
              ],
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Atualizar widget'),
            ),
            TextButton(
              onPressed: () {
                Navigator.pop(ctx, false);
                pin();
              },
              child: const Text('Adicionar outro widget'),
            ),
            TextButton(
              onPressed: () => refresh(opts.clear),
              child: const Text('Restaurar padrão'),
            ),
          ],
        ),
      ),
    ),
  );
  if (saved == true) {
    await channel.invokeMethod('widgetStyle', {
      'id': id,
      'value': jsonEncode(opts),
    });
  }
}
