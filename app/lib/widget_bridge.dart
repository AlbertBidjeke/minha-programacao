part of 'main.dart';

Map<String, List> _taskLists(Map<String, dynamic> data) {
  final result = <String, List>{};
  for (final entry in data.entries) {
    if (!entry.key.startsWith('item.') || entry.value is! Map) continue;
    final tasks = entry.value['tasks'];
    if (tasks is List && tasks.isNotEmpty) {
      result[entry.key.substring(5)] = tasks;
    }
  }
  return result;
}

extension _WidgetBridge on _HomeState {
  bool _assignTaskIds() {
    var changed = false;
    for (final entry in _taskLists(local).entries) {
      for (final (index, task) in entry.value.indexed) {
        if (task['id'] == null) {
          task['id'] =
              '${entry.key}.${DateTime.now().microsecondsSinceEpoch}.$index';
          changed = true;
        }
      }
    }
    return changed;
  }

  // Share only resolved marker colors and IDs, never the titles or locations.
  Map<String, int> _widgetMarkers() {
    final now = today();
    final from = plusDays(now, -35), until = plusDays(now, 92);
    return {
      for (final e in events)
        if (!e.lastDay.isBefore(from) && e.startDay.isBefore(until))
          e.styleKey: e.color.toARGB32(),
    };
  }

  String get _dailyData => jsonEncode({
    'tasks': _taskLists(local),
    'markers': _widgetMarkers(),
    'from': _from,
    'until': _until,
    'pair': local['pair'] ?? [],
    // (minha, dela) para as etiquetas Meu / Dela / A dois nos widgets
    'pairOwners': switch (_pairOwners()) { final p? => [p.$1, p.$2], _ => [] },
    'forecast': local['forecast'] ?? {},
  });

  Future<void> _applyTaskChanges() async {
    final values = await _ch.invokeMapMethod<String, bool>('taskChanges');
    if (!mounted || values == null || values.isEmpty) return;
    for (final tasks in _taskLists(local).values) {
      for (final t in tasks) {
        final change = values['toggle.${t["id"]}'];
        if (change != null) t['done'] = change;
      }
    }
    _onLook();
    if (await prefs?.setString('studio', jsonEncode(local)) == true) {
      await _ch.invokeMethod('ackTasks', {'values': values});
    }
  }

  Future<void> _handleWidget() async {
    if (!mounted || demo || perm != 'granted') return;
    final action = await _ch.invokeMethod<String>('widgetAction');
    if (action == null || !mounted) return;
    if (action.startsWith('day:')) {
      final d = DateTime.tryParse(action.substring(4));
      if (d == null || daysBetween(today(), d).abs() > 100) return;
      agendaMode = 0;
      _changeTab(1);
      _jumpDay(d);
    } else if (action == 'today' || action == 'new') {
      _changeTab(0, todayOnly: true);
      if (action == 'new' && ModalRoute.of(context)?.isCurrent == true) {
        _newEvent();
      }
    }
  }

  Future<void> _chooseWidget() async {
    final choice = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) => SafeArea(
        child: FractionallySizedBox(
          heightFactor: .8,
          child: ListView(
            padding: const EdgeInsets.symmetric(horizontal: 18),
            children: [
              Text('Adicionar widget', style: serif(24)),
              const Text('Escolha um modelo para a tela do celular.'),
              for (final entry in widgetModes.entries.take(17))
                ListTile(
                  leading: Icon(Icons.widgets_outlined, color: gold),
                  title: Text(entry.value),
                  trailing: const Icon(Icons.add),
                  onTap: () => Navigator.pop(ctx, entry.key),
                ),
            ],
          ),
        ),
      ),
    );
    if (choice != null && mounted) await _pinWidget(choice);
  }

  void _weatherWidget() {
    Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (c) => WeatherPage(
          first: today(),
          last: plusDays(today(), 15),
          saveForecast: (data) {
            local['forecast'] = data;
            _persist();
            Navigator.pop(c);
            _toast('Previsão do widget atualizada.');
          },
        ),
      ),
    );
  }
}
