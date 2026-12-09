// Confere que as telas não "estouram" o layout (texto cortado, overflow) com os dados de exemplo.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:minha_programacao/model.dart';
import 'package:minha_programacao/share.dart';
import 'package:minha_programacao/widgets.dart';

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  // Erros de fonte (sem internet no teste) não interessam; overflow sim.
  void ignoreFontErrors() {
    final orig = FlutterError.onError;
    FlutterError.onError = (d) {
      final msg = d.exceptionAsString();
      if (msg.contains('GoogleFonts') || msg.contains('google_fonts') || msg.contains('font')) return;
      orig?.call(d);
    };
  }

  Map<String, List<CalEvent>> byDayOf(List<CalEvent> evs) {
    final m = <String, List<CalEvent>>{};
    for (final e in evs) {
      for (var d = e.startDay; !d.isAfter(e.lastDay); d = DateTime(d.year, d.month, d.day + 1)) {
        (m[dayKey(d)] ??= []).add(e);
      }
    }
    return m;
  }

  testWidgets('pôster de compartilhar sem overflow', (tester) async {
    ignoreFontErrors();
    final evs = demoEvents();
    tester.view.physicalSize = const Size(1300, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: SingleChildScrollView(child: Poster(
        start: DateTime(2026, 11), events: evs, byDay: byDayOf(evs), photos: const {},
        tagline: 'Juntos\nem todos\nos planos ♡', quote: 'Bora viver\ntudo isso\njuntos! ♡'))),
    ));
    await tester.pump();
    final size = tester.getSize(find.byType(Poster));
    // ignore: avoid_print
    print('Pôster: ${size.width.round()} x ${size.height.round()}');
    expect(size.width, 1180);
  });

  testWidgets('cartões, legenda e resumo cabem num celular pequeno', (tester) async {
    ignoreFontErrors();
    final evs = demoEvents();
    tester.view.physicalSize = const Size(360, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: SingleChildScrollView(child: Padding(padding: const EdgeInsets.all(14), child: Column(children: [
        Header(start: DateTime(2026, 11), tagline: 'Juntos\nem todos\nos planos ♡',
            onPrev: () {}, onNext: () {}, onToday: () {}, onMenu: () {}, onShare: () {}),
        HeroCard(e: evs.last, onTap: () {}),
        MonthPanel(month: DateTime(2026, 12), byDay: byDayOf(evs), onTapDay: (_) {}),
        TimelinePanel(events: evs, photos: const {}),
        LegendPanel(events: evs),
        SummaryPanel(events: evs, busyDays: 14, quote: 'Bora viver'),
      ])))),
    ));
    await tester.pump();
    expect(find.text('Detalhe da Programação'), findsOneWidget);
  });
}
