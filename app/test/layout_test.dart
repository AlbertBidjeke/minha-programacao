// Confere que as telas não "estouram" o layout (texto cortado, overflow) com os dados de exemplo,
// em todos os temas, com 1 ou 2 meses e nos dois formatos de imagem.
// Para salvar as imagens do pôster: defina a variável POSTER_DIR com uma pasta.
import 'dart:io';
import 'dart:ui' as ui;
import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:minha_programacao/customize.dart';
import 'package:minha_programacao/look.dart';
import 'package:minha_programacao/model.dart';
import 'package:minha_programacao/share.dart';
import 'package:minha_programacao/widgets.dart';

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);
  final outDir = Platform.environment['POSTER_DIR'];

  // Erros de fonte (sem internet no teste) não interessam; overflow sim.
  void ignoreFontErrors() {
    final orig = FlutterError.onError;
    FlutterError.onError = (d) {
      final msg = d.exceptionAsString();
      if (msg.contains('GoogleFonts') || msg.contains('google_fonts') || msg.contains('font')) return;
      orig?.call(d);
    };
  }

  for (final t in themes) {
    for (final months in [1, 2]) {
      for (final vertical in [false, true]) {
        final name = '${t.id}-${months}m-${vertical ? 'empe' : 'deitada'}';
        testWidgets('pôster $name sem overflow', (tester) async {
          ignoreFontErrors();
          look.themeId = t.id;
          final start = DateTime(2026, months == 1 ? 12 : 11);
          final (:inRange, :byDay) = periodData(demoEvents(), start, months);
          tester.view.physicalSize = const Size(1300, 2100);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.reset);
          final key = GlobalKey();
          await tester.pumpWidget(MaterialApp(
            home: Scaffold(body: SingleChildScrollView(child: RepaintBoundary(key: key,
                child: Poster(start: start, months: months, vertical: vertical, events: inRange, byDay: byDay, photos: const {})))),
          ));
          await tester.pump();
          final size = tester.getSize(find.byType(Poster));
          // ignore: avoid_print
          print('$name: ${size.width.round()} x ${size.height.round()}');
          if (vertical) expect(size, const Size(1080, 1920));
          if (outDir != null) {
            await tester.runAsync(() async {
              final ro = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
              final img = await ro.toImage(pixelRatio: .5);
              final data = await img.toByteData(format: ui.ImageByteFormat.png);
              File('$outDir/$name.png').writeAsBytesSync(data!.buffer.asUint8List());
            });
          }
        });
      }
    }
  }

  testWidgets('pôster com legenda, resumo e frases desligados', (tester) async {
    ignoreFontErrors();
    look
      ..themeId = 'sunset'
      ..showLegend = false
      ..showSummary = false
      ..showPhrases = false;
    addTearDown(() => look
      ..showLegend = true
      ..showSummary = true
      ..showPhrases = true);
    final start = DateTime(2026, 11);
    final (:inRange, :byDay) = periodData(demoEvents(), start, 2);
    tester.view.physicalSize = const Size(1300, 2100);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    for (final vertical in [false, true]) {
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(body: SingleChildScrollView(child: Poster(start: start, months: 2, vertical: vertical, events: inRange, byDay: byDay, photos: const {}))),
      ));
      await tester.pump();
    }
    expect(find.text('Legenda'), findsNothing);
  });

  for (final t in themes) {
    testWidgets('tela principal e Personalizar cabem num celular pequeno (${t.id})', (tester) async {
      ignoreFontErrors();
      look.themeId = t.id;
      final evs = demoEvents();
      final (:inRange, :byDay) = periodData(evs, DateTime(2026, 11), 2);
      tester.view.physicalSize = const Size(360, 3200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(body: SingleChildScrollView(child: Padding(padding: const EdgeInsets.all(14), child: Column(children: [
          Header(start: DateTime(2026, 11), tagline: look.tagline, onPrev: () {}, onNext: () {}, onToday: () {}, onMenu: () {}, onShare: () {}),
          HeroCard(e: evs.last, onTap: () {}),
          MonthPanel(month: DateTime(2026, 12), byDay: byDay, onTapDay: (_) {}),
          TimelinePanel(events: inRange, photos: const {}, newIds: {inRange.first.eventId, inRange.last.eventId}),
          LegendPanel(events: inRange),
          SummaryPanel(events: inRange, busyDays: 14, quote: look.quote),
        ])))),
      ));
      await tester.pump();
      expect(find.text('Detalhe da Programação'), findsOneWidget);

      await tester.pumpWidget(const MaterialApp(home: CustomizePage(prefs: null)));
      await tester.pump();
      expect(find.text('Personalizar'), findsOneWidget);
    });
  }
}
