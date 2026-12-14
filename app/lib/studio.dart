part of 'main.dart';

typedef Redraw = void Function(VoidCallback);

extension _Studio on _HomeState {
  void _persist() {
    local.addAll({'view': view, 'swipe': swipe, 'drag': drag});
    _assignTaskIds();
    final encoded = jsonEncode(local);
    if (prefs?.getString('studio') != encoded) {
      if(_dailyData!=lastWidgetData)_syncAppearance();
      prefs
          ?.setString('studio', encoded)
          .then((ok) {
            if (!ok) _toast('Não foi possível guardar os dados neste celular.');
          })
          .catchError((_) {
            _toast('Falha ao salvar os dados locais.');
          });
    }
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
      Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Material(
          color: th.panelSolid,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: BorderSide(color: fg.withValues(alpha: .1)),
          ),
          child: ListTile(
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 4,
            ),
            leading: Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: gold.withValues(alpha: .12),
                borderRadius: BorderRadius.circular(13),
              ),
              child: Icon(icon, color: gold),
            ),
            title: Text(
              title,
              style: TextStyle(color: fg, fontWeight: FontWeight.w600),
            ),
            subtitle: Text(sub, style: TextStyle(color: fgSoft, fontSize: 13)),
            trailing: Icon(Icons.chevron_right, color: fgSoft),
            onTap: open,
          ),
        ),
      );
  Widget _tools() => RoutineActions(studio: _studio, create: _newEvent);
  void _studio() => _changeTab(2);
  List<Widget> _routineItems() => [
    _link(
      Icons.auto_awesome,
      'Preparar pedido para o Muse',
      'Revisar e copiar horários livres',
      _prepareMuse,
    ),
    _link(
      Icons.edit_note,
      'Criar por texto',
      'Exemplo: Dentista sexta às 15h',
      _quick,
    ),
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
  ];

  void _personalization() => _page(
    'Personalização',
    (c, r) => [
      _link(
        Icons.palette_outlined,
        'Aparência',
        'Cores, meses e textos',
        _openCustomize,
      ),
      _link(
        Icons.dashboard_customize_outlined,
        'Editar início',
        'Escolher e ordenar os blocos',
        () async {
          await _layout();
          r(() {});
        },
      ),
      ExpansionTile(
        title: const Text('Visualização e gestos'),
        subtitle: Text('Agenda · $view'),
        children: [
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
          ListTile(
            title: const Text('Eventos por lista no Início'),
            trailing: DropdownButton<int>(
              value: groupSize,
              items: [
                for (final n in [1, 2, 4, 8])
                  DropdownMenuItem(value: n, child: Text('$n')),
              ],
              onChanged: (n) {
                if (n != null) {
                  r(() => groupSize = n);
                  prefs?.setInt('groupSize', n);
                }
              },
            ),
          ),
        ],
      ),
      ExpansionTile(
        title: const Text('Perfis'),
        children: [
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
                  look.showHero = p['showHero'] ?? look.showHero;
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
                    'showHero': look.showHero,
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
}
