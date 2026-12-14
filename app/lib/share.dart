import 'dart:ui' as ui;
import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'look.dart';
import 'model.dart';
import 'widgets.dart';

/// Tela "Compartilhar": escolhe 1 ou 2 meses e o formato, mostra a imagem pronta e manda para o WhatsApp etc.
class SharePage extends StatefulWidget {
  final DateTime start;
  final List<CalEvent> events; // todos os compromissos visíveis
  final Map<String, String> photos;
  final SharedPreferences? prefs;
  final MethodChannel channel;
  const SharePage({super.key, required this.start, required this.events, required this.photos, required this.prefs, required this.channel});

  @override
  State<SharePage> createState() => _SharePageState();
}

class _SharePageState extends State<SharePage> {
  final boundary = GlobalKey();
  bool busy = false;
  late int months = look.months;

  Future<void> _share() async {
    setState(() => busy = true);
    try {
      await Future.delayed(const Duration(milliseconds: 50));
      final ro = boundary.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final img = await ro.toImage(pixelRatio: look.vertical ? 1.0 : 1.6);
      final data = await img.toByteData(format: ui.ImageByteFormat.png);
      await widget.channel.invokeMethod('shareImage', {'png': data!.buffer.asUint8List()});
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Não consegui gerar a imagem. Tente de novo.')));
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Widget _choice(List<String> labels, List<IconData> icons, int selected, void Function(int) onTap) => Row(children: [
        for (var i = 0; i < labels.length; i++) ...[
          if (i > 0) const SizedBox(width: 8),
          Expanded(
            child: Material(
              color: i == selected ? gold : panelColor,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: BorderSide(color: i == selected ? gold : goldSoft, width: 1.5)),
              child: InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: () => onTap(i),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    Icon(icons[i], size: 20, color: i == selected ? onAccent : fg),
                    const SizedBox(width: 8),
                    Text(labels[i], style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700, color: i == selected ? onAccent : fg)),
                  ]),
                ),
              ),
            ),
          ),
        ],
      ]);

  @override
  Widget build(BuildContext context) {
    final (:inRange, :byDay) = periodData(widget.events, widget.start, months);
    return Scaffold(
      backgroundColor: th.bg[1],
      appBar: AppBar(backgroundColor: th.bg[1], foregroundColor: fg, title: const Text('Compartilhar')),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: Column(children: [
            _choice(const ['1 mês', '2 meses'], const [Icons.calendar_view_month, Icons.date_range], months - 1,
                (i) => setState(() => months = i + 1)),
            const SizedBox(height: 8),
            _choice(const ['Deitada', 'Em pé (Status)'], const [Icons.crop_landscape, Icons.crop_portrait], look.vertical ? 1 : 0,
                (i) => setState(() { look.vertical = i == 1; lookUpdated(widget.prefs); })),
          ]),
        ),
        Expanded(
          child: InteractiveViewer(
            maxScale: 4,
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: FittedBox(
                  child: RepaintBoundary(
                    key: boundary,
                    child: Poster(start: widget.start, months: months, vertical: look.vertical, events: inRange, byDay: byDay, photos: widget.photos),
                  ),
                ),
              ),
            ),
          ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
            child: SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: gold, foregroundColor: onAccent,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  textStyle: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                ),
                onPressed: busy ? null : _share,
                icon: busy ? SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2.5, color: onAccent)) : const Icon(Icons.share),
                label: Text(busy ? 'Preparando…' : 'Compartilhar'),
              ),
            ),
          ),
        ),
      ]),
    );
  }
}

/// A arte para compartilhar: deitada (como a imagem original) ou em pé (Status / Stories, 1080 × 1920).
class Poster extends StatelessWidget {
  final DateTime start;
  final int months;
  final bool vertical;
  final List<CalEvent> events;
  final Map<String, List<CalEvent>> byDay;
  final Map<String, String> photos;
  const Poster({super.key, required this.start, required this.months, required this.vertical, required this.events, required this.byDay, required this.photos});

  static const gap = 14.0;

  Widget _logo(double size) => Container(
        width: size, height: size,
        decoration: BoxDecoration(border: Border.all(color: fg, width: size / 17), borderRadius: BorderRadius.circular(size / 4.4)),
        child: Icon(Icons.calendar_view_month, color: fg, size: size * .57),
      );

  Widget _titles(double big) => FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(look.title, style: serif(big)),
          if (look.subtitle.trim().isNotEmpty) ...[const SizedBox(height: 4), Text(look.subtitle, style: serif(big * .48))],
        ]),
      );

  Widget _period(double big) {
    final (period, year) = periodLabel(start, months);
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(period, style: TextStyle(fontSize: big * .62, color: fg)),
        Text(year, style: serif(big, color: gold)),
      ]),
    );
  }

  bool get _phrase => look.showPhrases && look.tagline.trim().isNotEmpty;

  Widget _months() {
    final m2 = DateTime(start.year, start.month + 1);
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Expanded(child: MonthPanel(month: start, byDay: byDay, onTapDay: (_) {})),
      if (months == 2) ...[const SizedBox(width: gap), Expanded(child: MonthPanel(month: m2, byDay: byDay, onTapDay: (_) {}))],
    ]);
  }

  /// Legenda e resumo lado a lado (respeitando o que está ligado em Personalizar).
  Widget? _extras() {
    final items = <Widget>[
      if (look.showLegend) Expanded(flex: 10, child: LegendPanel(events: events)),
      if (look.showSummary) Expanded(flex: 13, child: SummaryPanel(events: events, byDay: byDay, busyDays: byDay.length, quote: look.quote)),
    ];
    if (items.isEmpty) return null;
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      for (var i = 0; i < items.length; i++) ...[if (i > 0) const SizedBox(width: gap), items[i]],
    ]);
  }

  @override
  Widget build(BuildContext context) => vertical ? _portrait() : _landscape();

  Widget _landscape() {
    final extras = _extras();
    return SizedBox(
      width: 1180,
      child: Background(
        child: Padding(
          padding: const EdgeInsets.all(26),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Row(children: [
              _logo(70),
              const SizedBox(width: 18),
              Flexible(flex: 5, child: _titles(58)),
              const SizedBox(width: 26),
              Container(width: 2, height: 90, color: goldSoft),
              const SizedBox(width: 22),
              Icon(Icons.flight, color: gold, size: 54),
              const SizedBox(width: 14),
              Flexible(flex: 3, child: _period(42)),
              const Spacer(),
              if (_phrase) ...[
                Container(width: 2, height: 90, color: goldSoft),
                const SizedBox(width: 18),
                Transform.rotate(angle: -.2, child: Text(look.tagline, textAlign: TextAlign.center, style: hand(30))),
                const SizedBox(width: 10),
              ],
            ]),
            const SizedBox(height: 22),
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(
                flex: months == 2 ? 2 : 3,
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  _months(),
                  if (extras != null) ...[const SizedBox(height: gap), extras],
                ]),
              ),
              const SizedBox(width: gap),
              Expanded(flex: months == 2 ? 1 : 2, child: TimelinePanel(events: events, photos: photos, maxItems: 8)),
            ]),
          ]),
        ),
      ),
    );
  }

  Widget _portrait() {
    final extras = _extras();
    return SizedBox(
      width: 1080, height: 1920,
      child: Background(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(36, 56, 36, 40),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              _logo(84),
              const SizedBox(width: 22),
              Expanded(child: _titles(66)),
            ]),
            const SizedBox(height: 24),
            Row(children: [
              Container(width: 2, height: 90, color: goldSoft),
              const SizedBox(width: 18),
              Icon(Icons.flight, color: gold, size: 56),
              const SizedBox(width: 14),
              Expanded(child: _period(46)),
              if (_phrase)
                Padding(
                  padding: const EdgeInsets.only(right: 20),
                  child: Transform.rotate(angle: -.15, child: Text(look.tagline, textAlign: TextAlign.center, style: hand(34))),
                ),
            ]),
            const SizedBox(height: 26),
            if (months == 2) _months() else Padding(padding: const EdgeInsets.symmetric(horizontal: 110), child: _months()),
            const SizedBox(height: gap),
            // a lista mostra quantos compromissos couberem; o resto vira "+ N compromissos"
            Expanded(
              child: FirstThatFits(children: [
                for (var n = events.length.clamp(1, 8); n >= 1; n--) TimelinePanel(events: events, photos: photos, maxItems: n),
              ]),
            ),
            if (extras != null) ...[const SizedBox(height: gap), extras],
          ]),
        ),
      ),
    );
  }
}
