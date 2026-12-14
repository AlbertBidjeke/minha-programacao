part of 'main.dart';

extension _Writes on _HomeState {
  List<Map> get writable => preferredCalendars(
    calendars
        .where(
          (c) =>
              c['writable'] == true &&
              c['visible'] == true &&
              !hidden.contains(c['id']),
        )
        .toList(),
    local["preferred"],
  );
  Future<void> _edit({
    CalEvent? event,
    DateTime? date,
    bool copy = false,
    Draft? seed,
    Set<int>? allowedCalendars,
  }) async {
    if (demo) {
      _toast('Saia do exemplo para alterar a agenda.');
      return;
    }
    final choices = plannerCalendars(writable, allowedCalendars);
    final source = event == null
        ? null
        : all.where((x) => x.id == event.id).firstOrNull;
    if (choices.isEmpty ||
        (seed != null && !choices.any((c) => c["id"] == seed.calendar)) ||
        (!copy &&
            event != null &&
            (source == null ||
                !choices.any((c) => c['id'] == event.calendarId)))) {
      _toast('Escolha uma agenda com permissão de edição em Ajustes.');
      return;
    }
    final d = date ?? today();
    final now = DateTime.now();
    final begin = DateTime(
      d.year,
      d.month,
      d.day,
      sameDay(d, today()) ? now.hour + 1 : 9,
    );
    final initial =
        seed ??
        (source == null
            ? Draft(
                choices.first['id'],
                '',
                '',
                begin,
                begin.add(const Duration(hours: 1)),
                false,
              )
            : Draft.fromEvent(source));
    await Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) => EventForm(
          alternatives: syncFailed
              ? null
              : (a, b) => suggestedTimes(
                  events,
                  a,
                  b,
                  DateTime.now(),
                  from: _from,
                  until: _until,
                  buffer: local['buffer'] ?? 15,
                  business: local['business'] == true,
                  loadedFrom: rangeStart,
                  loadedUntil: rangeEnd,
                  except: copy ? null : event?.id,
                ),
          submit: (draft) => _commit(draft, source: copy ? null : source),
          initial: copy
              ? Draft(
                  choices.any((c) => c['id'] == initial.calendar)
                      ? initial.calendar
                      : choices.first['id'],
                  initial.title,
                  initial.location,
                  initial.start,
                  initial.end,
                  initial.allDay,
                )
              : initial,
          editing: event != null && !copy,
          calendars: choices,
          events: events,
          except: copy ? null : event?.id,
          templates: (jsonDecode(prefs?.getString('models') ?? '[]') as List)
              .cast<Map>(),
          saveTemplates: (list) async {
            await prefs?.setString('models', jsonEncode(list));
          },
        ),
      ),
    );
  }

  Future<void> _move(CalEvent event, DateTime day) async {
    final source = all.where((e) => e.id == event.id).firstOrNull;
    if (source == null || demo || sameDay(source.start, day)) return;
    await _commit(Draft.fromEvent(source).move(day), source: source);
  }

  Future<bool> _commit(
    Draft d, {
    CalEvent? source,
    bool remove = false,
    bool undo = false,
    Map<String, dynamic>? basis,
  }) async {
    if (_writing) return false;
    _writing = true;
    try {
      final cal = writable.where((c) => c['id'] == d.calendar).firstOrNull;
      if (cal == null) {
        _toast('Agenda sem acesso de edição.');
        return false;
      }
      final conflicts = overlapping(events, d.start, d.end, except: source?.id);
      final when = d.allDay
          ? '${dateBR(d.start)} até ${dateBR(plusDays(d.end, -1))} · dia inteiro'
          : '${dateBR(d.start)} ${hm(d.start)} até ${dateBR(d.end)} ${hm(d.end)}';
      if (!undo) {
        final yes = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: Text(
              remove
                  ? 'Excluir compromisso?'
                  : source == null
                  ? 'Criar compromisso?'
                  : 'Confirmar alteração?',
            ),
            scrollable: true,
            content: Text(
              [
                d.title,
                when,
                if (d.location.isNotEmpty) d.location,
                "${cal['name']} · ${cal['account']}",
                if (remove)
                  'A exclusão também será sincronizada com a conta.'
                else if (conflicts.isNotEmpty)
                  'Conflito com ${conflicts.first.title}.',
                if (!remove)
                  'Verificação limitada aos eventos visíveis carregados.',
              ].join('\n'),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Cancelar'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: Text(remove ? 'Excluir' : 'Salvar'),
              ),
            ],
          ),
        );
        if (yes != true || !mounted) return false;
      }
      if (await _ch.invokeMethod<bool>('writePermission') != true) {
        _toast('Permita editar a agenda nas configurações do Android.');
        return false;
      }
      if (!mounted) return false;
      final id = await _ch.invokeMethod<int>('saveEvent', {
        ...d.fields,
        'delete': remove,
        if (source != null) ...{
          'id': source.eventId,
          'originalBegin': source.beginMs,
          'originalEnd': source.endMs,
          'originalTitle': source.title,
          'originalLocation': source.location,
        },
        ...?basis,
      });
      if (!mounted || id == null) return false;
      if (source != null && !undo && local['historyOn'] == true) {
        final past = _list('history');
        past.insert(0, {
          'removed': remove,
          'when': DateTime.now().millisecondsSinceEpoch,
          ...Draft.fromEvent(source).fields,
        });
        local['history'] = past.take(30).toList();
        _persist();
      }
      if (!undo && !remove && source != null) {
        final bar = ScaffoldMessenger.of(context);
        bar.clearSnackBars();
        bar.showSnackBar(
          SnackBar(
            content: const Text('Compromisso alterado.'),
            duration: const Duration(seconds: 8),
            action: SnackBarAction(
              label: 'Desfazer',
              onPressed: () => _commit(
                Draft.fromEvent(source),
                source: source,
                undo: true,
                basis: {
                  'originalBegin': d.stamp(d.start),
                  'originalEnd': d.stamp(d.end),
                  'originalTitle': d.title,
                  'originalLocation': d.location,
                },
              ),
            ),
          ),
        );
      } else {
        _toast(
          remove
              ? 'Compromisso excluído.'
              : undo
              ? 'Alteração desfeita.'
              : 'Compromisso salvo.',
        );
      }
      await _check();
      return true;
    } catch (_) {
      _toast(
        'Não foi possível salvar. Atualize a agenda. Para séries e convites, use o editor do celular.',
      );
      return false;
    } finally {
      _writing = false;
    }
  }
}
