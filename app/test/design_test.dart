import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:minha_programacao/day_sky.dart';
import 'package:minha_programacao/design.dart';
import 'package:minha_programacao/model.dart';
import 'package:minha_programacao/planning.dart';
import 'package:minha_programacao/week.dart';

import 'regression_test.dart' as f;

void main() {
  testWidgets('Paisagem das quatro fases com movimento reduzido', (t) async {
    const key = Key('daylight');
    await t.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(disableAnimations: true),
        child: Center(
          child: RepaintBoundary(
            key: key,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final h in [8, 12, 17, 21])
                  SizedBox(
                    width: 240,
                    height: 100,
                    child: DaySky(now: DateTime(2026, 12, 15, h)),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(t.hasRunningAnimations, isFalse);
    await expectLater(
      find.byKey(key),
      matchesGoldenFile('goldens/horizon.png'),
    );
  });

  test('Categorias respeitam cores locais e ajustes manuais', () {
    final e = CalEvent.fromMap(f.ev(today(), title: 'Consulta'));
    expect(e.defaultColor, const Color(0xff246499));
    expect(
      e.styled(const EventStyle(category: 'work')).color,
      const Color(0xff634993),
    );
    expect(e.styled(const EventStyle(color: 4)).color, palette[4]);
    expect(e.styled(const EventStyle(alias: 'Encontro')).color, e.defaultColor);
  });

  testWidgets('Uma data e uma identidade nas três abas e no widget', (t) async {
    final next = plusDays(today(), 1);
    await f.start(
      t,
      h: 1100,
      width: 390,
      theme: 'lavanda',
      events: [f.ev(next.add(const Duration(hours: 9)), title: 'Consulta')],
      studio: '{"item.1:1":{"tasks":[{"name":"Exames","done":false}]}}',
    );
    final payload =
        f.calls.lastWhere((c) => c.method == 'setHidden').arguments['daily']
            as String;
    expect(jsonDecode(payload)['markers']['1:1'], 0xff246499);
    expect(payload, isNot(contains('Consulta')));
    await t.tap(find.text(dsem[next.weekday - 1]));
    await t.pumpAndSettle();
    double? left;
    for (final label in ['Hoje', 'Calendário', 'Rotina']) {
      if (label != 'Hoje') {
        await t.tap(find.text(label).last);
        await t.pumpAndSettle();
      }
      expect(t.widget<DaySelector>(find.byType(DaySelector)).selected, 1);
      final row = t.widget<AgendaRow>(find.byType(AgendaRow).first);
      expect(row.color, const Color(0xff246499));
      expect(row.time, '09:00');
      left ??= t.getTopLeft(find.text('Consulta')).dx;
      expect(t.getTopLeft(find.text('Consulta')).dx, closeTo(left, .5));
    }
  });

  for (final scale in [1.4, 2.0]) {
    testWidgets('320 dp com escala $scale e título longo', (t) async {
      t.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
      await f.start(
        t,
        width: 320,
        h: 1600,
        theme: 'ink',
        events: [f.ev(today(), title: 'Consulta com a equipe de fisioterapia')],
      );
      final numbers = find.descendant(
        of: find.byType(DaySelector),
        matching: find.byWidgetPredicate(
          (w) => w is Text && int.tryParse(w.data ?? '') != null,
        ),
      );
      expect(numbers, findsNWidgets(7));
      for (final el in numbers.evaluate()) {
        expect(
          t.getSize(find.byWidget(el.widget)).height,
          lessThan(32 * scale),
        );
      }
      for (final label in ['Calendário', 'Mês', 'Dia', 'Rotina']) {
        await t.tap(find.text(label).last);
        await t.pumpAndSettle();
        expect(t.takeException(), isNull);
        if (label == 'Mês') {
          final month = find.text(
            '${meses[today().month - 1]} ${today().year}',
          );
          expect(month, findsOneWidget);
          expect(
            find.ancestor(of: month, matching: find.byType(FittedBox)),
            findsNothing,
          );
        }
      }
    });
  }
}
