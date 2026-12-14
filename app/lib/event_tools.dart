import 'package:material_ui/material_ui.dart';

import 'model.dart';
import 'widgets.dart';

Map<String, String> get categories => {
  for (final entry in customCategories.entries) entry.key: entry.value["name"],
  'travel': 'Viagem',
  'off': 'Folga',
  'grad': 'Formatura',
  'wedding': 'Casamento',
  'bday': 'Aniversário',
  'health': 'Saúde',
  'work': 'Trabalho',
  'love': 'A dois',
  'other': 'Outros',
};
const colors = [
  'Azul',
  'Verde',
  'Amarelo',
  'Lilás',
  'Rosa',
  'Laranja',
  'Celeste',
  'Coral',
  'Esmeralda',
  'Lavanda',
];

String normalizeSearch(String s) {
  const original = 'áàâãäéèêëíìîïóòôõöúùûüç';
  const plain = 'aaaaaeeeeiiiiooooouuuuc';
  return s
      .toLowerCase()
      .replaceAllMapped(
        RegExp('[áàâãäéèêëíìîïóòôõöúùûüç]'),
        (m) => plain[original.indexOf(m[0]!)],
      )
      .replaceAll(RegExp(r'[\u0300-\u036f]'), '');
}

class EventSearch extends StatefulWidget {
  final List<CalEvent> events;
  const EventSearch({super.key, required this.events});
  @override
  State<EventSearch> createState() => _SearchState();
}

class _SearchState extends State<EventSearch> {
  final controller = TextEditingController();
  String? category;
  bool history = false;
  late final index = {
    for (final e in widget.events)
      e: normalizeSearch('${e.title} ${e.location} ${categories[e.type.key]}'),
  };
  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final terms = normalizeSearch(controller.text).trim().split(RegExp(r'\s+'));
    final now = DateTime.now();
    final results = widget.events
        .where(
          (e) =>
              (category == null || category == e.type.key) &&
              (history || e.activeAtOrAfter(now)) &&
              terms.every(index[e]!.contains),
        )
        .toList();
    final available = widget.events.map((e) => e.type.key).toSet();
    return Scaffold(
      appBar: AppBar(title: const Text('Buscar na agenda')),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 6),
              child: TextField(
                controller: controller,
                autofocus: true,
                onChanged: (_) => setState(() {}),
                onSubmitted: (_) => FocusScope.of(context).unfocus(),
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                  hintText: 'Nome, local ou categoria',
                  prefixIcon: const Icon(Icons.search),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  suffixIcon: controller.text.isEmpty
                      ? null
                      : IconButton(
                          tooltip: 'Limpar busca',
                          icon: const Icon(Icons.clear),
                          onPressed: () => setState(controller.clear),
                        ),
                ),
              ),
            ),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  FilterChip(
                    label: const Text('Incluir passados'),
                    selected: history,
                    onSelected: (v) => setState(() => history = v),
                  ),
                  for (final item in categories.entries.where(
                    (x) => available.contains(x.key),
                  ))
                    Padding(
                      padding: const EdgeInsets.only(left: 8),
                      child: ChoiceChip(
                        label: Text(item.value),
                        selected: category == item.key,
                        onSelected: (v) =>
                            setState(() => category = v ? item.key : null),
                      ),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(12),
              child: Text(
                '${results.length} ${results.length == 1 ? "resultado" : "resultados"} na agenda carregada',
                style: TextStyle(color: fgSoft),
              ),
            ),
            Expanded(
              child: results.isEmpty
                  ? ListView(
                      children: [
                        const Center(
                          child: Text('Nenhum resultado com esses filtros.'),
                        ),
                        TextButton(
                          onPressed: () => setState(() {
                            controller.clear();
                            category = null;
                            history = true;
                          }),
                          child: const Text('Ver todos os carregados'),
                        ),
                      ],
                    )
                  : ListView.builder(
                      key: ValueKey((category, history, controller.text)),
                      keyboardDismissBehavior:
                          ScrollViewKeyboardDismissBehavior.onDrag,
                      itemCount: results.length,
                      itemBuilder: (ctx, i) {
                        final e = results[i];
                        return ListTile(
                          leading: CircleAvatar(
                            backgroundColor: e.color,
                            foregroundColor: textOn(e.color),
                            child: Icon(e.type.icon),
                          ),
                          title: Text(e.title),
                          subtitle: Text(
                            [
                              '${e.dateLabel().$1}/${e.startDay.year} · ${e.dateLabel().$2}',
                              if (e.location.isNotEmpty) e.location,
                            ].join('\n'),
                          ),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () => Navigator.pop(context, e),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

Future<EventStyle?> chooseStyle(
  BuildContext context,
  CalEvent event,
  EventStyle original,
  Future<void> Function() saveCategories,
) {
  String? type = original.category;
  int? color = original.color;
  String alias = original.alias;
  bool favorite = original.favorite,
      compact = original.compact,
      hide = original.hideLocation;
  int reset = 0;
  return showModalBottomSheet<EventStyle>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, refresh) {
        final current = EventStyle(
          category: type,
          color: color,
          alias: alias.trim(),
          favorite: favorite,
          compact: compact,
          hideLocation: hide,
        );
        final preview = event.styled(current);
        return SafeArea(
          child: ListView(
            shrinkWrap: true,
            padding: EdgeInsets.fromLTRB(
              20,
              0,
              20,
              20 + MediaQuery.viewInsetsOf(ctx).bottom,
            ),
            children: [
              Text('Personalizar cartão', style: serif(25)),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: CircleAvatar(
                  backgroundColor: preview.color,
                  foregroundColor: textOn(preview.color),
                  child: Icon(preview.type.icon),
                ),
                title: Text(event.title),
                subtitle: Text(categories[preview.type.key]!),
              ),
              const Text(
                'Vale para todas as ocorrências deste evento no app e nas imagens compartilhadas. A agenda original e o widget mantêm as cores de origem.',
              ),
              TextFormField(
                key: ValueKey(reset),
                initialValue: alias,
                maxLength: 60,
                decoration: const InputDecoration(
                  labelText: 'Título alternativo',
                ),
                onChanged: (v) => refresh(() => alias = v),
              ),
              SwitchListTile(
                title: const Text('Favorito'),
                value: favorite,
                onChanged: (v) => refresh(() => favorite = v),
              ),
              SwitchListTile(
                title: const Text('Cartão compacto'),
                value: compact,
                onChanged: (v) => refresh(() => compact = v),
              ),
              SwitchListTile(
                title: const Text('Ocultar local no cartão'),
                value: hide,
                onChanged: (v) => refresh(() => hide = v),
              ),
              const SizedBox(height: 18),
              const Text(
                'Categoria',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              Wrap(
                spacing: 8,
                children: [
                  ChoiceChip(
                    label: const Text('Automática'),
                    selected: type == null,
                    onSelected: (_) => refresh(() => type = null),
                  ),
                  ActionChip(
                    label: const Text('+ Categoria'),
                    onPressed: () async {
                      final category = await makeCategory(ctx);
                      if (category == null || !ctx.mounted) return;
                      final id =
                          'custom-${DateTime.now().microsecondsSinceEpoch}';
                      customCategories[id] = category;
                      refresh(() {
                        type = id;
                        color = null;
                      });
                      await saveCategories();
                    },
                  ),
                  for (final item in categories.entries)
                    ChoiceChip(
                      label: Text(item.value),
                      selected: type == item.key,
                      onSelected: (v) =>
                          refresh(() => type = v ? item.key : null),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              const Text(
                'Cor do cartão',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              Wrap(
                children: [
                  IconButton(
                    tooltip: 'Cor automática',
                    onPressed: () => refresh(() => color = null),
                    icon: Icon(
                      color == null
                          ? Icons.check_circle
                          : Icons.auto_awesome_outlined,
                    ),
                  ),
                  for (int i = 0; i < palette.length; i++)
                    IconButton(
                      tooltip: colors[i],
                      onPressed: () => refresh(() => color = i),
                      icon: CircleAvatar(
                        radius: 16,
                        backgroundColor: palette[i],
                        child: color == i
                            ? Icon(Icons.check, color: textOn(palette[i]))
                            : null,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 14),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, current),
                child: const Text('Salvar personalização'),
              ),
              TextButton(
                onPressed: () => refresh(() {
                  type = null;
                  color = null;
                  alias = '';
                  favorite = false;
                  compact = false;
                  hide = false;
                  reset++;
                }),
                child: const Text('Restaurar padrão'),
              ),
            ],
          ),
        );
      },
    ),
  );
}

Future<Map?> makeCategory(BuildContext context) {
  String name = '';
  int icon = 0, color = 0;
  return showDialog<Map>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, refresh) => AlertDialog(
        scrollable: true,
        title: const Text('Criar categoria'),
        content: Column(
          children: [
            TextField(
              maxLength: 25,
              decoration: const InputDecoration(labelText: 'Nome'),
              onChanged: (v) => refresh(() => name = v.trim()),
            ),
            Wrap(
              children: [
                for (final (i, item) in categoryIcons.indexed)
                  IconButton(
                    icon: Icon(
                      item,
                      color: icon == i ? palette[color] : fgSoft,
                    ),
                    onPressed: () => refresh(() => icon = i),
                  ),
              ],
            ),
            Wrap(
              children: [
                for (final (i, c) in palette.indexed)
                  IconButton(
                    icon: CircleAvatar(
                      radius: 15,
                      backgroundColor: c,
                      child: i == color
                          ? Icon(Icons.check, color: textOn(c))
                          : null,
                    ),
                    onPressed: () => refresh(() => color = i),
                  ),
              ],
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed:
                name.isEmpty ||
                    categories.values.any(
                      (v) => v.toLowerCase() == name.toLowerCase(),
                    )
                ? null
                : () => Navigator.pop(ctx, {
                    'name': name,
                    'icon': icon,
                    'color': color,
                  }),
            child: const Text('Criar'),
          ),
        ],
      ),
    ),
  );
}
