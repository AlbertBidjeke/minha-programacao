import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:minha_programacao/model.dart';
import 'package:minha_programacao/planning.dart';
import 'package:minha_programacao/share.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'regression_test.dart' as f;

void main() {
  Future<void> tap(WidgetTester t, String name) async {
    await t.tap(find.text(name).hitTestable().first);
    await t.pumpAndSettle();
  }

  for (final tab in ['Calendário', 'Rotina']) {
    testWidgets('$tab abre prévia de compartilhamento sem enviar arquivos', (
      t,
    ) async {
      await f.start(t, width: 320, h: 720, events: [f.ev(today())]);
      await tap(t, tab);
      expect(find.byIcon(Icons.share), findsOneWidget);
      expect(find.byIcon(Icons.ios_share), findsNothing);
      await tap(t, 'Compartilhar');
      expect(find.byType(SharePage), findsOneWidget);
      expect(f.calls.where((call) => call.method.startsWith('share')), isEmpty);
    });
  }
  testWidgets(
    'O horário sugerido usa a duração de 90 minutos do planejamento',
    (t) async {
      await f.start(t, studio: '{"minutes":90}');
      await tap(t, 'Rotina');
      await t.tap(find.byTooltip('Reservar horário'));
      await t.pumpAndSettle();
      final draft = t.widget<EventForm>(find.byType(EventForm)).initial;
      expect(draft.end.difference(draft.start).inMinutes, 90);
      expect(f.calls.where((c) => c.method == 'saveEvent'), isEmpty);
    },
  );
  testWidgets(
    'Tarefa marcada na rotina é local e aparece uma única vez por série',
    (t) async {
      await f.start(
        t,
        events: [f.ev(plusDays(today(), 1)), f.ev(plusDays(today(), 2))],
        studio:
            '{"item.1:1":{"tasks":[{"name":"Comprar bilhete","done":false}]}}',
      );
      await tap(t, 'Rotina');
      expect(find.text('Comprar bilhete'), findsOneWidget);
      await tap(t, 'Comprar bilhete');
      expect(find.text('Tarefas da semana · 1/1'), findsOneWidget);
      final prefs = await SharedPreferences.getInstance();
      expect(
        jsonDecode(prefs.getString('studio')!)['item.1:1']['tasks'][0]['done'],
        true,
      );
      expect(f.calls.where((c) => c.method == 'saveEvent'), isEmpty);
    },
  );
  testWidgets(
    'Mesmo em dia ocupado é possível criar um evento na data tocada',
    (t) async {
      final day = DateTime(today().year, today().month, 8);
      await f.start(t, events: [f.ev(day)]);
      await tap(t, 'Calendário');
      await tap(t, '8');
      expect(find.text('Ver dia'), findsOneWidget);
      await tap(t, 'Novo evento');
      expect(
        dayOnly(t.widget<EventForm>(find.byType(EventForm)).initial.start),
        day,
      );
    },
  );
}
