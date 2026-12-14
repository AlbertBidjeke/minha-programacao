import 'package:minha_programacao/planning.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:minha_programacao/day_timeline.dart';
import 'package:minha_programacao/model.dart';
import 'package:minha_programacao/routine.dart';

import 'regression_test.dart' as f;

void main() {
  final day = DateTime(2026, 12, 14);
  DateTime at(int h) => day.add(Duration(hours: h));
  CalEvent event(int a, int b) => CalEvent.fromMap(f.ev(at(a), end: at(b)));
  test('intervalos juntam sobreposições e respeitam os limites da jornada', () {
    expect(
      gapsFor(
        [event(11, 12), event(8, 13), event(16, 20), event(12, 14)],
        day,
        9,
        18,
      ),
      [(at(14), at(16))],
    );
    expect(gapsFor([event(0, 24)], day, 9, 18), isEmpty);
    expect(countdown(event(11, 12), at(10)), 'Em 1h');
  });
  test('mover preserva a duração e redimensionar preserva o início', () {
    final e = event(23, 24);
    expect(adjustTime(e, 4, false), (at(24), at(25)));
    expect(adjustTime(e, -6, true), (
      at(23),
      at(23).add(const Duration(minutes: 15)),
    ));
  });
  test('a agenda padrão depende também da conta', () {
    final c = [
      {'id': 1, 'account': 'A'},
      {'id': 2, 'account': 'B'},
    ];
    expect(preferredCalendars(c, c.last).first, c.last);
    expect(preferredCalendars(c, {'id': 2, 'account': 'C'}).first, c.first);
    expect(plannerCalendars(preferredCalendars(c, c.last), {1}), [c.first]);
  });
  Future<void> tap(WidgetTester t, String label) async {
    final x = find.text(label).first;
    await t.ensureVisible(x);
    await t.pumpAndSettle();
    await t.tap(x);
    await t.pumpAndSettle();
  }

  testWidgets('Dia e Semana abrem a linha do tempo e Mês restaura a grade', (
    t,
  ) async {
    await f.start(t, h: 1600);
    await tap(t, 'Calendário');
    for (final mode in ['Dia', 'Semana']) {
      await tap(t, mode);
      expect(find.byType(DayTimeline), findsOneWidget);
      await t.tap(find.byTooltip('Próximo'));
      await t.pumpAndSettle();
      await tap(t, 'Voltar a hoje');
      expect(t.widget<DayTimeline>(find.byType(DayTimeline)).day, today());
    }
    await tap(t, 'Mês');
    expect(find.byType(DayTimeline), findsNothing);
  });
  testWidgets('arrastar exige confirmação e cancelar não grava', (t) async {
    final a = today().add(const Duration(hours: 12));
    await f.start(t, h: 1600, events: [f.ev(a)]);
    await tap(t, "Calendário");
    await tap(t, "Dia");
    for (final icon in [Icons.drag_indicator, Icons.expand]) {
      await t.drag(find.byIcon(icon), const Offset(0, 72));
      await t.pumpAndSettle();
      expect(find.text('Confirmar alteração?'), findsOneWidget);
      expect(f.calls.where((c) => c.method == 'saveEvent'), isEmpty);
      await tap(t, icon == Icons.expand ? 'Salvar' : 'Cancelar');
    }
    final args = f.calls.singleWhere((c) => c.method == 'saveEvent').arguments;
    expect(args['begin'], a.millisecondsSinceEpoch);
    expect(
      args['end'],
      greaterThan(a.add(const Duration(hours: 1)).millisecondsSinceEpoch),
    );
  });
  testWidgets('voo oferece preparação local e não duplica o item', (t) async {
    await f.start(
      t,
      h: 1500,
      events: [f.ev(today(), title: 'Voo para Recife')],
    );
    await tap(t, 'Rotina');
    await tap(t, 'Minhas viagens');
    await tap(t, 'Organizar');
    await tap(t, 'Fazer check-in');
    expect(find.text('Fazer check-in'), findsOneWidget);
    expect(find.byType(CheckboxListTile), findsOneWidget);
    expect(f.calls.where((c) => c.method == 'saveEvent'), isEmpty);
  });
  testWidgets('pedido do Muse começa sem títulos e permite cancelar', (
    t,
  ) async {
    await f.start(
      t,
      h: 1700,
      events: [f.ev(today(), title: 'Projeto confidencial')],
    );
    await tap(t, 'Rotina');
    await tap(t, 'Mais opções');
    await tap(t, 'Preparar pedido para o Muse');
    final request = t
        .widget<TextField>(find.byType(TextField))
        .controller!
        .text;
    expect(request, contains(dateBR(today())));
    expect(request, isNot(contains('confidencial')));
    await tap(t, 'Cancelar');
    expect(f.calls.where((c) => c.method == 'openMuse'), isEmpty);
  });
}
