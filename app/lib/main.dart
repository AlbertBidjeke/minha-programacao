import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'model.dart';
import 'widgets.dart';
import 'share.dart';
import 'update.dart';

const _ch = MethodChannel('agenda/calendar');
const _defTagline = 'Juntos\nem todos\nos planos ♡';
const _defQuote = 'Bora viver\ntudo isso\njuntos! ♡';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent, statusBarIconBrightness: Brightness.light,
    systemNavigationBarColor: Color(0xFF0A0F1A), systemNavigationBarIconBrightness: Brightness.light,
  ));
  runApp(const AgendaApp());
}

class AgendaApp extends StatelessWidget {
  const AgendaApp({super.key});
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Minha Programação',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark, colorSchemeSeed: gold, useMaterial3: true,
        fontFamily: GoogleFonts.inter().fontFamily,
        scaffoldBackgroundColor: const Color(0xFF0B1220),
      ),
      home: const Home(),
    );
  }
}

class Home extends StatefulWidget {
  const Home({super.key});
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> with WidgetsBindingObserver {
  SharedPreferences? prefs;
  String perm = 'loading'; // loading | granted | ask | blocked
  bool demo = false;
  List<CalEvent> all = [];
  List<Map> calendars = [];
  Set<int> hidden = {};
  late DateTime start;
  DateTime? lastSync;
  String tagline = _defTagline, quote = _defQuote;
  String? flashId;
  final scroll = ScrollController();
  final cardKeys = <String, GlobalKey>{};
  Map<String, String> photos = {};
  bool weekly = false;
  final updater = Updater(_ch);
  UpdateInfo? upd;
  String updState = 'idle'; // idle | downloading | permission
  String? updPath;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final t = today();
    start = DateTime(t.year, t.month);
    _init();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  // Ao voltar para o app (ou das configurações), atualiza sozinho.
  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.resumed) {
      _check();
      if (updState == 'permission' && updPath != null) {
        _installUpdate();
      } else {
        _autoCheckUpdate();
      }
    }
  }

  Future<void> _init() async {
    prefs = await SharedPreferences.getInstance();
    hidden = (prefs!.getStringList('hidden') ?? []).map(int.parse).toSet();
    tagline = prefs!.getString('tagline') ?? _defTagline;
    quote = prefs!.getString('quote') ?? _defQuote;
    try { photos = Map<String, String>.from(jsonDecode(prefs!.getString('photos') ?? '{}') as Map); } catch (_) {}
    try { await updater.loadInfo(); } catch (_) {}
    await _check();
    _autoCheckUpdate();
  }

  Future<void> _check() async {
    String p;
    try { p = await _ch.invokeMethod<String>('status') ?? 'ask'; } catch (_) { p = 'ask'; }
    if (!mounted) return;
    setState(() => perm = p);
    if (p == 'granted') await _load();
  }

  Future<void> _load() async {
    final t = today();
    try {
      final cals = await _ch.invokeListMethod<Map>('calendars') ?? [];
      final evs = await _ch.invokeListMethod<Map>('events', {
        'from': DateTime(t.year, t.month - 6).millisecondsSinceEpoch,
        'to': DateTime(t.year, t.month + 13).millisecondsSinceEpoch,
      }) ?? [];
      if (!mounted) return;
      setState(() {
        calendars = cals;
        all = colorize(evs.map(CalEvent.fromMap).toList());
        lastSync = DateTime.now();
      });
      _ch.invokeMethod('setHidden', {'ids': hidden.map((e) => '$e').toList()}).catchError((_) => null);
      final w = await _ch.invokeMapMethod<String, dynamic>('weeklyStatus');
      if (mounted && w != null) setState(() => weekly = w['enabled'] == true);
    } catch (e) {
      _toast('Não consegui ler a agenda agora. Tente de novo.');
    }
  }

  Future<void> _ask() async {
    String p;
    try { p = await _ch.invokeMethod<String>('request') ?? 'ask'; } catch (_) { p = 'ask'; }
    setState(() { perm = p; demo = false; });
    if (p == 'granted') {
      final t = today();
      start = DateTime(t.year, t.month);
      await _load();
      _toast('Pronto! Sua agenda está aqui. 🎉');
    }
  }

  void _toast(String m) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m, style: const TextStyle(fontSize: 15)), behavior: SnackBarBehavior.floating));
  }

  /* ----- dados exibidos ----- */
  List<CalEvent> get events {
    if (demo) return demoCache ??= demoEvents();
    final visible = {for (final c in calendars) if (c['visible'] == true) (c['id'] as num).toInt()};
    return all.where((e) => visible.contains(e.calendarId) && !hidden.contains(e.calendarId)).toList();
  }
  List<CalEvent>? demoCache;

  void _shift(int n) => setState(() => start = DateTime(start.year, start.month + n));
  void _goToday() { final t = today(); setState(() => start = DateTime(t.year, t.month)); }

  void _focusDay(DateTime d, List<CalEvent> inRange) {
    final hit = inRange.where((e) => e.covers(d)).toList();
    if (hit.isEmpty) return;
    final ctx = cardKeys[hit.first.id]?.currentContext;
    if (ctx != null) Scrollable.ensureVisible(ctx, duration: const Duration(milliseconds: 450), alignment: .3, curve: Curves.easeOut);
    setState(() => flashId = hit.first.id);
    Timer(const Duration(milliseconds: 1400), () { if (mounted) setState(() => flashId = null); });
  }

  void _open(CalEvent e) {
    if (demo) return;
    _ch.invokeMethod('openEvent', {'id': e.eventId, 'begin': e.beginMs, 'end': e.endMs}).catchError((_) => null);
  }

  /* ----- atualizações ----- */
  Future<void> _autoCheckUpdate() async {
    if (!updater.configured || updState != 'idle') return;
    final last = prefs?.getInt('lastUpdateCheck') ?? 0;
    if (DateTime.now().millisecondsSinceEpoch - last < 6 * 3600 * 1000 && upd == null) return;
    try {
      final u = await updater.check();
      prefs?.setInt('lastUpdateCheck', DateTime.now().millisecondsSinceEpoch);
      if (mounted) setState(() => upd = u);
    } catch (_) {/* sem internet: tenta depois */}
  }

  Future<void> _manualCheckUpdate() async {
    if (!updater.configured) { _toast('As atualizações ainda não foram configuradas.'); return; }
    _toast('Procurando atualização…');
    try {
      final u = await updater.check();
      prefs?.setInt('lastUpdateCheck', DateTime.now().millisecondsSinceEpoch);
      if (!mounted) return;
      setState(() => upd = u);
      if (u == null) _toast('Você já está com a versão mais nova (${updater.version}). ✅');
      if (u != null) scroll.animateTo(0, duration: const Duration(milliseconds: 400), curve: Curves.easeOut);
    } catch (_) {
      _toast('Não consegui verificar agora. Confira a internet e tente de novo.');
    }
  }

  Future<void> _doUpdate() async {
    final u = upd; if (u == null) return;
    setState(() => updState = 'downloading');
    try {
      updPath = await updater.download(u);
      await _installUpdate();
    } catch (_) {
      if (mounted) setState(() => updState = 'idle');
      _toast('O download não deu certo. Confira a internet e tente de novo.');
    }
  }

  Future<void> _installUpdate() async {
    final path = updPath; if (path == null) return;
    final r = await updater.install(path).catchError((_) => 'erro');
    if (!mounted) return;
    if (r == 'installing') { setState(() => updState = 'idle'); return; }
    if (r == 'needPermission') {
      setState(() => updState = 'permission');
      await showDialog(context: context, builder: (ctx) => AlertDialog(
        title: const Text('Só falta uma permissão'),
        content: const Text('Na próxima tela, ligue a opção "Permitir desta fonte" e depois volte para o app. '
            'A atualização continua sozinha.\n\nIsso só é pedido uma vez.', style: TextStyle(fontSize: 16, height: 1.5)),
        actions: [FilledButton(onPressed: () => Navigator.pop(ctx), child: const Text('Continuar'))],
      ));
      await updater.openPermission();
      return;
    }
    setState(() => updState = 'idle');
    _toast('Não consegui abrir a instalação. Tente de novo.');
  }

  Widget _updateCard() {
    final u = upd!;
    final downloading = updState == 'downloading';
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Panel(
        gradient: const LinearGradient(colors: [Color(0xFF3A2F14), Color(0xE60D1420)]),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Icon(Icons.system_update, color: gold, size: 30),
            const SizedBox(width: 10),
            Expanded(child: Text('Nova versão ${u.version} disponível',
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: Colors.white))),
          ]),
          if (u.notes.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(u.notes, style: const TextStyle(fontSize: 15, height: 1.45, color: Color(0xFFD5DAE3))),
          ],
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: gold, foregroundColor: const Color(0xFF1A1405),
                  padding: const EdgeInsets.symmetric(vertical: 14), textStyle: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
              onPressed: downloading ? null : (updState == 'permission' ? _installUpdate : _doUpdate),
              icon: downloading
                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2.5, color: Color(0xFF1A1405)))
                  : const Icon(Icons.download),
              label: Text(downloading ? 'Baixando… (${u.sizeMb})' : updState == 'permission' ? 'Continuar atualização' : 'Atualizar agora'),
            ),
          ),
          const SizedBox(height: 6),
          const Text('Suas fotos e configurações continuam salvas.', style: TextStyle(fontSize: 13, color: Colors.white60)),
        ]),
      ),
    );
  }

  void _savePhotos() => prefs?.setString('photos', jsonEncode(photos));

  Future<void> _pickPhoto(CalEvent e) async {
    final path = await _ch.invokeMethod<String>('pickPhoto').catchError((_) => null);
    if (path == null || !mounted) return;
    final old = photos[photoKey(e)];
    setState(() => photos[photoKey(e)] = path);
    _savePhotos();
    if (old != null) _ch.invokeMethod('deletePhoto', {'path': old}).catchError((_) => null);
  }

  void _removePhoto(CalEvent e) {
    final old = photos.remove(photoKey(e));
    setState(() {});
    _savePhotos();
    if (old != null) _ch.invokeMethod('deletePhoto', {'path': old}).catchError((_) => null);
  }

  void _cardOptions(CalEvent e) {
    final hasPhoto = photos.containsKey(photoKey(e));
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF0F1724),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22)), side: BorderSide(color: goldSoft)),
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(22, 20, 22, 8),
            child: Text(e.title, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700)),
          ),
          if (!demo)
            ListTile(
              leading: const Icon(Icons.open_in_new, color: gold),
              title: const Text('Abrir no Google Agenda', style: TextStyle(fontSize: 16.5)),
              onTap: () { Navigator.pop(ctx); _open(e); },
            ),
          ListTile(
            leading: const Icon(Icons.photo_library_outlined, color: gold),
            title: Text(hasPhoto ? 'Trocar a foto' : 'Escolher uma foto', style: const TextStyle(fontSize: 16.5)),
            subtitle: const Text('Aparece no cartão e na imagem para compartilhar'),
            onTap: () { Navigator.pop(ctx); _pickPhoto(e); },
          ),
          if (hasPhoto)
            ListTile(
              leading: const Icon(Icons.hide_image_outlined, color: Colors.white70),
              title: const Text('Remover a foto', style: TextStyle(fontSize: 16.5)),
              onTap: () { Navigator.pop(ctx); _removePhoto(e); },
            ),
          const SizedBox(height: 10),
        ]),
      ),
    );
  }

  /* ----- widget e resumo da semana ----- */
  Future<void> _pinWidget() async {
    prefs?.setBool('tipWidget', true);
    final ok = await _ch.invokeMethod<bool>('pinWidget').catchError((_) => false) ?? false;
    if (!mounted) return;
    setState(() {});
    if (!ok) {
      showDialog(context: context, builder: (ctx) => AlertDialog(
        title: const Text('Colocar na tela inicial'),
        content: const Text('1. Toque e segure num espaço vazio da tela inicial\n'
            '2. Toque em "Widgets"\n'
            '3. Procure "Programação" e arraste para a tela',
            style: TextStyle(fontSize: 16, height: 1.6)),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Entendi'))],
      ));
    }
  }

  Future<void> _setWeekly(bool on) async {
    prefs?.setBool('tipWeekly', true);
    final res = await _ch.invokeMethod<bool>('setWeekly', {'on': on}).catchError((_) => false) ?? false;
    if (!mounted) return;
    setState(() => weekly = res);
    if (on && res) _toast('Combinado! Toda segunda, às 8h, chega o resumo da sua semana.');
    if (on && !res) _toast('Para receber o resumo, permita as notificações do app.');
  }

  void _openShare(List<CalEvent> inRange, Map<String, List<CalEvent>> byDay) {
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => SharePage(
      start: start, events: inRange, byDay: byDay, photos: photos, tagline: tagline, quote: quote, channel: _ch)));
  }

  Widget _tip({required IconData icon, required String title, required String text, required String action,
      required VoidCallback onAction, required VoidCallback onLater}) => Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Panel(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Icon(icon, color: gold, size: 28),
              const SizedBox(width: 10),
              Expanded(child: Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: Colors.white))),
            ]),
            const SizedBox(height: 8),
            Text(text, style: const TextStyle(fontSize: 15.5, height: 1.45, color: Color(0xFFD5DAE3))),
            const SizedBox(height: 12),
            Row(children: [
              FilledButton(
                style: FilledButton.styleFrom(backgroundColor: gold, foregroundColor: const Color(0xFF1A1405)),
                onPressed: onAction, child: Text(action)),
              const SizedBox(width: 8),
              TextButton(onPressed: onLater, child: const Text('Agora não', style: TextStyle(color: Colors.white70))),
            ]),
          ]),
        ),
      );

  Widget? _currentTip() {
    if (demo || prefs == null) return null;
    if (prefs!.getBool('tipWidget') != true) {
      return _tip(icon: Icons.widgets_outlined, title: 'Sua agenda na tela inicial',
          text: 'Veja os próximos compromissos direto na tela do celular, sem precisar abrir o app.',
          action: 'Colocar na tela inicial', onAction: _pinWidget,
          onLater: () { prefs!.setBool('tipWidget', true); setState(() {}); });
    }
    if (!weekly && prefs!.getBool('tipWeekly') != true) {
      return _tip(icon: Icons.notifications_active_outlined, title: 'Resumo da semana',
          text: 'Quer receber toda segunda, às 8h, um aviso com os compromissos da semana?',
          action: 'Sim, quero', onAction: () => _setWeekly(true),
          onLater: () { prefs!.setBool('tipWeekly', true); setState(() {}); });
    }
    return null;
  }

  /* ----- telas ----- */
  @override
  Widget build(BuildContext context) {
    if (perm == 'loading') return const Scaffold(body: Background(child: SizedBox.expand()));
    if (perm != 'granted' && !demo) {
      return PermissionScreen(blocked: perm == 'blocked', onAllow: _ask,
          onSettings: () => _ch.invokeMethod('openSettings'), onDemo: () => setState(() { demo = true; start = DateTime(2026, 11); }));
    }

    final evs = events;
    final m1 = start, m2 = DateTime(start.year, start.month + 1);
    final rangeEnd = DateTime(start.year, start.month + 2, 0);
    final inRange = evs.where((e) => !e.lastDay.isBefore(m1) && !e.startDay.isAfter(rangeEnd)).toList();
    final byDay = <String, List<CalEvent>>{};
    for (final e in inRange) {
      for (var d = e.startDay; !d.isAfter(e.lastDay); d = DateTime(d.year, d.month, d.day + 1)) {
        (byDay[dayKey(d)] ??= []).add(e);
      }
    }
    final t = today();
    final next = evs.where((e) => !e.lastDay.isBefore(t)).firstOrNull;
    final noGoogle = !demo && !calendars.any((c) => c['google'] == true);

    return Scaffold(
      body: Background(
        child: SafeArea(
          bottom: false,
          child: RefreshIndicator(
            color: gold,
            onRefresh: () async { if (!demo) await _load(); },
            child: ListView(
              controller: scroll,
              physics: const AlwaysScrollableScrollPhysics(),
              padding: EdgeInsets.fromLTRB(14, 10, 14, 30 + MediaQuery.paddingOf(context).bottom),
              children: [
                Header(start: start, tagline: tagline, onPrev: () => _shift(-1), onNext: () => _shift(1), onToday: _goToday, onMenu: _menu,
                    onShare: () => _openShare(inRange, byDay)),
                const SizedBox(height: 14),
                if (upd != null) _updateCard(),
                if (demo) _demoBar(),
                if (noGoogle) _noGoogleTip(),
                ?_currentTip(),
                if (next != null) ...[
                  HeroCard(e: next, onTap: () {
                    setState(() => start = DateTime(next.startDay.year, next.startDay.month));
                    WidgetsBinding.instance.addPostFrameCallback((_) => _focusDay(next.startDay, [next]));
                  }),
                  const SizedBox(height: 14),
                ],
                GestureDetector(
                  onHorizontalDragEnd: (d) {
                    final v = d.primaryVelocity ?? 0;
                    if (v.abs() > 250) _shift(v < 0 ? 1 : -1);
                  },
                  child: Column(children: [
                    MonthPanel(month: m1, byDay: byDay, onTapDay: (d) => _focusDay(d, inRange)),
                    const SizedBox(height: 14),
                    MonthPanel(month: m2, byDay: byDay, onTapDay: (d) => _focusDay(d, inRange)),
                  ]),
                ),
                const SizedBox(height: 14),
                TimelinePanel(
                  events: inRange, photos: photos, flashId: flashId,
                  keyFor: (e) => cardKeys.putIfAbsent(e.id, () => GlobalKey()),
                  onTap: _cardOptions,
                ),
                const SizedBox(height: 14),
                LegendPanel(events: inRange),
                const SizedBox(height: 14),
                SummaryPanel(events: inRange, busyDays: byDay.length, quote: quote),
                const SizedBox(height: 16),
                if (lastSync != null && !demo)
                  Text('Atualizado às ${pad(lastSync!.hour)}:${pad(lastSync!.minute)} · puxe para baixo para atualizar',
                      textAlign: TextAlign.center, style: const TextStyle(fontSize: 13, color: Color(0xFF9AA3B2))),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _demoBar() => Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Container(
          padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
          decoration: BoxDecoration(color: const Color(0x24D8B25C), borderRadius: BorderRadius.circular(14), border: Border.all(color: gold)),
          child: Row(children: [
            const Expanded(child: Text('Este é só um exemplo.', style: TextStyle(fontSize: 15.5, color: Colors.white))),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: gold, foregroundColor: const Color(0xFF1A1405)),
              onPressed: () { final t = today(); setState(() { demo = false; start = DateTime(t.year, t.month); }); },
              child: const Text('Ver minha agenda'),
            ),
          ]),
        ),
      );

  Widget _noGoogleTip() => Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Panel(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Não encontrei sua conta Google neste celular',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: Colors.white)),
            const SizedBox(height: 6),
            const Text('Para a agenda do Google aparecer aqui, ela precisa estar sincronizada no celular. '
                'Abra a sincronização, toque na sua conta Google e deixe "Agenda" ligada.',
                style: TextStyle(fontSize: 15, color: Color(0xFFD5DAE3), height: 1.45)),
            const SizedBox(height: 12),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: gold, foregroundColor: const Color(0xFF1A1405)),
              onPressed: () => _ch.invokeMethod('openSync'),
              child: const Text('Abrir sincronização'),
            ),
          ]),
        ),
      );

  void _menu() {
    final tagCtl = TextEditingController(text: tagline), quoteCtl = TextEditingController(text: quote);
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF0F1724),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22)), side: BorderSide(color: goldSoft)),
      builder: (ctx) => StatefulBuilder(builder: (ctx, setSheet) {
        final cals = calendars.where((c) => c['visible'] == true).toList();
        return Padding(
          padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
          child: DraggableScrollableSheet(
            expand: false, initialChildSize: .75, maxChildSize: .95,
            builder: (ctx, sc) => ListView(controller: sc, padding: const EdgeInsets.fromLTRB(20, 12, 20, 30), children: [
              Center(child: Container(width: 40, height: 4, decoration: BoxDecoration(color: Colors.white30, borderRadius: BorderRadius.circular(4)))),
              const SizedBox(height: 14),
              const Text('Menu', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700)),
              if (cals.isNotEmpty) ...[
                const SizedBox(height: 16),
                const Text('Agendas que aparecem', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                for (final c in cals)
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    value: !hidden.contains((c['id'] as num).toInt()),
                    activeColor: gold,
                    secondary: CircleAvatar(radius: 8, backgroundColor: Color((c['color'] as num).toInt() | 0xFF000000)),
                    title: Text('${c['name']}'),
                    subtitle: Text('${c['account']}', style: const TextStyle(fontSize: 12.5, color: Colors.white60)),
                    onChanged: (v) {
                      final id = (c['id'] as num).toInt();
                      setState(() => v == true ? hidden.remove(id) : hidden.add(id));
                      prefs?.setStringList('hidden', hidden.map((e) => '$e').toList());
                      _ch.invokeMethod('setHidden', {'ids': hidden.map((e) => '$e').toList()}).catchError((_) => null);
                      setSheet(() {});
                    },
                  ),
              ],
              if (!demo) ...[
                const SizedBox(height: 8),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  activeThumbColor: gold,
                  value: weekly,
                  title: const Text('Resumo da semana'),
                  subtitle: const Text('Um aviso toda segunda, às 8h'),
                  onChanged: (v) async { await _setWeekly(v); setSheet(() {}); },
                ),
                if (weekly)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton(
                      onPressed: () => _ch.invokeMethod('testWeekly'),
                      child: const Text('Ver como fica o aviso agora', style: TextStyle(color: gold)),
                    ),
                  ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.widgets_outlined, color: gold),
                  title: const Text('Colocar a agenda na tela inicial'),
                  onTap: () { Navigator.pop(ctx); _pinWidget(); },
                ),
              ],
              const SizedBox(height: 16),
              TextField(controller: tagCtl, maxLines: 3, minLines: 2,
                  decoration: const InputDecoration(labelText: 'Frase do topo', border: OutlineInputBorder()),
                  onChanged: (v) { setState(() => tagline = v); prefs?.setString('tagline', v); }),
              const SizedBox(height: 14),
              TextField(controller: quoteCtl, maxLines: 3, minLines: 2,
                  decoration: const InputDecoration(labelText: 'Frase do resumo', border: OutlineInputBorder()),
                  onChanged: (v) { setState(() => quote = v); prefs?.setString('quote', v); }),
              const SizedBox(height: 8),
              const ExpansionTile(
                tilePadding: EdgeInsets.zero,
                title: Text('Dicas para seus eventos ficarem bonitos', style: TextStyle(fontWeight: FontWeight.w600)),
                children: [
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'Crie os eventos no Google Agenda, como sempre. O app mostra sozinho:\n\n'
                      '✈️  Viagem: use "Viagem" ou "Auditoria" no nome\n'
                      '🛏️  Folga: "Folga", "Férias" ou "Feriado"\n'
                      '🎓  Formatura   💍  Casamento   🎂  Aniversário\n'
                      '🎨  A cor que você escolher no evento aparece aqui\n'
                      '📍  O local do evento aparece em destaque\n'
                      '👆  Toque num cartão para abrir no Google Agenda ou escolher uma foto\n'
                      '📤  Botão de compartilhar (no topo): manda a programação como imagem',
                      style: TextStyle(fontSize: 14.5, height: 1.55, color: Color(0xFFD5DAE3)),
                    ),
                  ),
                ],
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.system_update, color: gold),
                title: const Text('Procurar atualização'),
                subtitle: Text(updater.version.isEmpty ? '' : 'Versão instalada: ${updater.version}',
                    style: const TextStyle(fontSize: 12.5, color: Colors.white60)),
                onTap: () { Navigator.pop(ctx); _manualCheckUpdate(); },
              ),
              const SizedBox(height: 10),
              if (!demo)
                OutlinedButton(
                  onPressed: () { Navigator.pop(ctx); setState(() { demo = true; start = DateTime(2026, 11); }); },
                  child: const Text('Ver o exemplo'),
                ),
              const SizedBox(height: 8),
              FilledButton(
                style: FilledButton.styleFrom(backgroundColor: gold, foregroundColor: const Color(0xFF1A1405)),
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Fechar'),
              ),
            ]),
          ),
        );
      }),
    );
  }
}

/* ---------------------------------------------------------------------------
   Primeira tela: pedir permissão para ler a agenda
   --------------------------------------------------------------------------- */
class PermissionScreen extends StatelessWidget {
  final bool blocked;
  final VoidCallback onAllow, onSettings, onDemo;
  const PermissionScreen({super.key, required this.blocked, required this.onAllow, required this.onSettings, required this.onDemo});

  @override
  Widget build(BuildContext context) {
    Widget step(int n, String text) => Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          decoration: BoxDecoration(color: Colors.white.withValues(alpha: .06), borderRadius: BorderRadius.circular(14)),
          child: Row(children: [
            CircleAvatar(radius: 15, backgroundColor: gold,
                child: Text('$n', style: const TextStyle(color: Color(0xFF1A1405), fontWeight: FontWeight.w700))),
            const SizedBox(width: 12),
            Expanded(child: Text(text, style: const TextStyle(fontSize: 17, height: 1.35, color: Colors.white))),
          ]),
        );

    return Scaffold(
      body: Background(
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(22),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: Column(children: [
                  Container(
                    width: 68, height: 68,
                    decoration: BoxDecoration(border: Border.all(color: Colors.white, width: 3), borderRadius: BorderRadius.circular(16)),
                    child: const Icon(Icons.calendar_view_month, color: Colors.white, size: 38),
                  ),
                  const SizedBox(height: 18),
                  Text('Minha Programação', textAlign: TextAlign.center, style: serif(40)),
                  const SizedBox(height: 10),
                  const Text('Sua agenda do Google, bonita e organizada, sempre atualizada.',
                      textAlign: TextAlign.center, style: TextStyle(fontSize: 18, height: 1.45, color: Color(0xFFE2E6EE))),
                  const SizedBox(height: 26),
                  if (!blocked) ...[
                    step(1, 'Toque no botão dourado abaixo'),
                    step(2, 'Na pergunta do celular, toque em "Permitir"'),
                    const SizedBox(height: 10),
                    _big('Permitir acesso à agenda', onAllow),
                  ] else ...[
                    const Text('O acesso à agenda está desligado. É rapidinho ligar:',
                        textAlign: TextAlign.center, style: TextStyle(fontSize: 16.5, color: Colors.white)),
                    const SizedBox(height: 16),
                    step(1, 'Toque no botão dourado abaixo'),
                    step(2, 'Toque em "Permissões"'),
                    step(3, 'Toque em "Agenda" e escolha "Permitir"'),
                    step(4, 'Volte para cá'),
                    const SizedBox(height: 10),
                    _big('Abrir configurações', onSettings),
                  ],
                  const SizedBox(height: 16),
                  const Text('🔒 O app só olha a agenda que já está no seu celular. Ele não muda, não apaga e não envia nada para ninguém.',
                      textAlign: TextAlign.center, style: TextStyle(fontSize: 14.5, height: 1.5, color: Color(0xFFC7CDD8))),
                  const SizedBox(height: 10),
                  TextButton(onPressed: onDemo,
                      child: const Text('Ver um exemplo antes', style: TextStyle(fontSize: 15.5, color: Color(0xFFC9D0DB), decoration: TextDecoration.underline))),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _big(String text, VoidCallback onTap) => SizedBox(
        width: double.infinity,
        child: FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: gold, foregroundColor: const Color(0xFF1A1405),
            padding: const EdgeInsets.symmetric(vertical: 18),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            textStyle: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700),
          ),
          onPressed: onTap,
          child: Text(text),
        ),
      );
}
