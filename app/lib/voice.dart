part of 'main.dart';

extension _Voice on _HomeState {
  Future<void> _speak() async {
    if (_listening || demo) return;
    _setListening(true);
    String? heard;
    try {
      heard = await _ch.invokeMethod<String>('listen');
    } catch (_) {
      if (mounted) {
        _setListening(false);
        await _voiceRetry(
          'Confira se há um serviço de voz ativo no Android e se ele pode usar o microfone.',
        );
      }
      return;
    }
    if (mounted) _setListening(false);
    if (!mounted || heard == null) return;
    if (heard.trim().isEmpty) {
      await _voiceRetry('Não consegui ouvir o pedido.');
      return;
    }
    await _requestReview(heard.trim(), voice: true);
  }

  Future<void> _voiceRetry(String message) async {
    final retry = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Voz indisponível'),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Novo evento'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Tentar de novo'),
          ),
        ],
      ),
    );
    if (!mounted || retry == null) return;
    if (retry) {
      _listening = false;
      await _speak();
    } else {
      _newEvent();
    }
  }

  Future<void> _requestReview(String initial, {required bool voice}) async {
    String? target;
    try {
      target = await _ch.invokeMethod<String>('museTarget');
    } catch (_) {
      target = null;
    }
    if (!mounted) return;
    var request = initial;
    final now = DateTime.now();
    final action = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, redraw) {
          final choice = writable.firstOrNull;
          final draft = voice && choice != null
              ? spokenAppointment(request, choice['id'], now)
              : null;
          return SafeArea(
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(
                20,
                0,
                20,
                16 + MediaQuery.viewInsetsOf(ctx).bottom,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    voice ? 'Confira o que ouvi' : 'Pedido para o Muse',
                    style: serif(24),
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    initialValue: initial,
                    maxLines: null,
                    onChanged: (value) => redraw(() => request = value),
                    decoration: const InputDecoration(labelText: 'Seu pedido'),
                  ),
                  const SizedBox(height: 12),
                  if (target != null)
                    Text(
                      'O Android vai abrir o compartilhamento com o Muse ($target). Confira o destino antes de enviar.',
                      style: TextStyle(color: fgSoft, fontSize: 13),
                    )
                  else
                    Text(
                      'Envio direto indisponível. Copie e cole o pedido no Muse. O texto ficará na área de transferência.',
                      style: TextStyle(color: fgSoft, fontSize: 13),
                    ),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    onPressed: request.trim().isEmpty
                        ? null
                        : () => Navigator.pop(
                            ctx,
                            target == null ? 'copy' : 'send',
                          ),
                    icon: const Icon(Icons.auto_awesome),
                    label: Text(
                      target == null
                          ? 'Copiar e abrir o Muse'
                          : 'Enviar ao Muse',
                    ),
                  ),
                  if (voice) ...[
                    const Divider(height: 24),
                    if (draft != null) ...[
                      Text(
                        '${draft.title} · ${dateBR(draft.start)} · ${hm(draft.start)} – ${hm(draft.end)}',
                        style: TextStyle(
                          color: fg,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      if (draft.start.isBefore(now))
                        const Text(
                          'Esse horário já passou. Confira a data antes de salvar.',
                        ),
                      OutlinedButton.icon(
                        onPressed: () => Navigator.pop(ctx, 'local'),
                        icon: const Icon(Icons.event_available),
                        label: const Text('Revisar na agenda'),
                      ),
                    ] else if (choice != null)
                      const Text(
                        'Para agendar aqui, diga algo como “Dentista amanhã às três da tarde”.',
                      ),
                    TextButton.icon(
                      onPressed: () => Navigator.pop(ctx, 'again'),
                      icon: const Icon(Icons.mic),
                      label: const Text('Falar de novo'),
                    ),
                  ],
                  TextButton(
                    onPressed: () => Navigator.pop(ctx),
                    child: const Text('Cancelar'),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
    if (!mounted || action == null) return;
    request = request.trim();
    if (action == 'again') {
      await _speak();
      return;
    }
    if (action == 'local') {
      if (writable.isEmpty) {
        _toast('Escolha uma agenda editável.');
        return;
      }
      final draft = spokenAppointment(request, writable.first['id'], now);
      if (draft != null) await _edit(seed: draft);
      return;
    }
    if (action == 'send') {
      bool opened = false;
      try {
        opened =
            await _ch.invokeMethod<bool>('sendMuse', {
              'text': request,
              'target': target,
            }) ??
            false;
      } catch (_) {
        opened = false;
      }
      if (opened || !mounted) return;
      final copy = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Não foi possível abrir o envio'),
          content: const Text('Se preferir, copie o pedido e cole no Muse.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Copiar e abrir o Muse'),
            ),
          ],
        ),
      );
      if (copy != true || !mounted) return;
    }
    try {
      await Clipboard.setData(ClipboardData(text: request));
      if (mounted) await _openMuse();
    } catch (_) {
      _toast('Não foi possível copiar o pedido.');
    }
  }
}
