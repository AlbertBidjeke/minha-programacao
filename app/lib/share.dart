import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'model.dart';
import 'widgets.dart';

/// Tela "Compartilhar": mostra a imagem pronta e manda para o WhatsApp etc.
class SharePage extends StatefulWidget {
  final DateTime start;
  final List<CalEvent> events; // já filtrados para os 2 meses
  final Map<String, List<CalEvent>> byDay;
  final Map<String, String> photos;
  final String tagline, quote;
  final MethodChannel channel;
  const SharePage({super.key, required this.start, required this.events, required this.byDay, required this.photos,
      required this.tagline, required this.quote, required this.channel});

  @override
  State<SharePage> createState() => _SharePageState();
}

class _SharePageState extends State<SharePage> {
  final boundary = GlobalKey();
  bool busy = false;

  Future<void> _share() async {
    setState(() => busy = true);
    try {
      await Future.delayed(const Duration(milliseconds: 50));
      final ro = boundary.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final img = await ro.toImage(pixelRatio: 1.6);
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0B1220),
      appBar: AppBar(
        backgroundColor: const Color(0xFF0B1220),
        foregroundColor: Colors.white,
        title: const Text('Compartilhar'),
      ),
      body: Column(children: [
        const Padding(
          padding: EdgeInsets.fromLTRB(20, 4, 20, 12),
          child: Text('Assim vai ficar a imagem. Toque no botão para mandar no WhatsApp ou onde quiser.',
              style: TextStyle(fontSize: 15.5, color: Color(0xFFD5DAE3), height: 1.4)),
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
                    child: Poster(start: widget.start, events: widget.events, byDay: widget.byDay, photos: widget.photos,
                        tagline: widget.tagline, quote: widget.quote),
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
                  backgroundColor: gold, foregroundColor: const Color(0xFF1A1405),
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  textStyle: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                ),
                onPressed: busy ? null : _share,
                icon: busy
                    ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2.5, color: Color(0xFF1A1405)))
                    : const Icon(Icons.share),
                label: Text(busy ? 'Preparando…' : 'Compartilhar'),
              ),
            ),
          ),
        ),
      ]),
    );
  }
}

/// A arte em formato paisagem, como a imagem original.
class Poster extends StatelessWidget {
  final DateTime start;
  final List<CalEvent> events;
  final Map<String, List<CalEvent>> byDay;
  final Map<String, String> photos;
  final String tagline, quote;
  const Poster({super.key, required this.start, required this.events, required this.byDay, required this.photos,
      required this.tagline, required this.quote});

  @override
  Widget build(BuildContext context) {
    final m2 = DateTime(start.year, start.month + 1);
    final year = start.year == m2.year ? '${start.year}' : '${start.year}/${m2.year % 100}';
    return SizedBox(
      width: 1180,
      child: Background(
        child: Padding(
          padding: const EdgeInsets.all(26),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            // cabeçalho
            Row(children: [
              Container(
                width: 70, height: 70,
                decoration: BoxDecoration(border: Border.all(color: Colors.white, width: 4), borderRadius: BorderRadius.circular(16)),
                child: const Icon(Icons.calendar_view_month, color: Colors.white, size: 40),
              ),
              const SizedBox(width: 18),
              Flexible(
                flex: 5,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('Minha Programação', style: serif(58)),
                    const SizedBox(height: 4),
                    Text('Trabalho, Viagens e Compromissos', style: serif(28)),
                  ]),
                ),
              ),
              const SizedBox(width: 26),
              Container(width: 2, height: 90, color: goldSoft),
              const SizedBox(width: 22),
              const Icon(Icons.flight, color: gold, size: 54),
              const SizedBox(width: 14),
              Flexible(
                flex: 3,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('${meses[start.month - 1]} e ${meses[m2.month - 1]}', style: const TextStyle(fontSize: 26, color: Colors.white)),
                    Text(year, style: serif(42, color: gold)),
                  ]),
                ),
              ),
              const Spacer(),
              Container(width: 2, height: 90, color: goldSoft),
              const SizedBox(width: 18),
              Transform.rotate(angle: -.2, child: Text(tagline, textAlign: TextAlign.center, style: hand(30))),
              const SizedBox(width: 10),
            ]),
            const SizedBox(height: 22),
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(
                flex: 2,
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Expanded(child: MonthPanel(month: start, byDay: byDay, onTapDay: (_) {})),
                    const SizedBox(width: 14),
                    Expanded(child: MonthPanel(month: m2, byDay: byDay, onTapDay: (_) {})),
                  ]),
                  const SizedBox(height: 14),
                  Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Expanded(flex: 10, child: LegendPanel(events: events)),
                    const SizedBox(width: 14),
                    Expanded(flex: 13, child: SummaryPanel(events: events, busyDays: byDay.length, quote: quote)),
                  ]),
                ]),
              ),
              const SizedBox(width: 14),
              Expanded(child: TimelinePanel(events: events, photos: photos, maxItems: 8)),
            ]),
          ]),
        ),
      ),
    );
  }
}
