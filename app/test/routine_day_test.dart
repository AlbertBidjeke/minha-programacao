import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:minha_programacao/model.dart';
import 'package:minha_programacao/planning.dart';
import 'package:minha_programacao/day_sky.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'regression_test.dart' as f;

void main() {
  test('A paisagem segue o relógio em todas as abas', () {
    for (final h in [0, 5, 18, 23]) {
      expect(lightAt(h), Daylight.night);
    }
    for (final h in [6, 11]) {
      expect(lightAt(h), Daylight.morning);
    }
    for (final h in [12, 15]) {
      expect(lightAt(h), Daylight.afternoon);
    }
    for (final h in [16, 17]) {
      expect(lightAt(h), Daylight.sunset);
    }
  });
  Future<void> tap(WidgetTester t, String label) async {
    final item = find.text(label).first;
    await t.ensureVisible(item);
    await t.pumpAndSettle();
    await t.tap(item);
    await t.pumpAndSettle();
  }

  testWidgets(
    'Tarefa avulsa usa o dia escolhido e permite desfazer conclusão',
    (t) async {
      await f.start(t, width: 360, h: 1200);
      await tap(t, 'Rotina');
      final date = plusDays(today(), 1);
      await tap(t, dsem[date.weekday - 1]);
      await tap(t, 'Nova tarefa');
      await t.enterText(find.byType(TextField), 'Comprar frutas');
      await tap(t, 'Adicionar');
      expect(find.text('1 tarefa pendente'), findsOneWidget);
      await tap(t, 'Comprar frutas');
      expect(find.text('Tudo feito!'), findsOneWidget);
      await tap(t, 'Concluídas (1)');
      await tap(t, 'Comprar frutas');
      expect(find.text('1 tarefa pendente'), findsOneWidget);
      final prefs = await SharedPreferences.getInstance();
      expect(
        jsonDecode(prefs.getString('studio')!)['routineTasks'][0]['due'],
        dayKey(date),
      );
      expect(f.calls.where((c) => c.method == 'saveEvent'), isEmpty);
    },
  );
  testWidgets('Preparação de hoje para um voo futuro com texto longo', (
    t,
  ) async {
    final flight = plusDays(today(), 3);
    await f.start(
      t,
      width: 320,
      h: 1200,
      events: [f.ev(flight, title: 'Voo para Recife')],
    );
    await tap(t, 'Rotina');
    await tap(t, 'Nova tarefa');
    await t.enterText(
      find.byType(TextField),
      'Separar documentos e comprovantes para a viagem',
    );
    await tap(t, 'Sem vínculo');
    await t.tap(find.textContaining('Voo para Recife').last);
    await t.pumpAndSettle();
    await tap(t, 'Adicionar');
    expect(find.text('Fazer hoje'), findsOneWidget);
    expect(find.text('1 tarefa pendente'), findsOneWidget);
    await tap(t, 'Separar documentos e comprovantes para a viagem');
    expect(find.text('Tudo feito!'), findsOneWidget);
    expect(find.text('Fazer hoje'), findsNothing);
    expect(f.calls.where((c) => c.method == 'saveEvent'), isEmpty);
  });
}
