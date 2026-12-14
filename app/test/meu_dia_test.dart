import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:minha_programacao/main.dart';
import 'package:minha_programacao/day_timeline.dart';
import 'package:minha_programacao/model.dart';
import 'package:minha_programacao/preferences_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'regression_test.dart' as f;

void main() {
  test('Catálogo de 17 widgets instalado no manifesto e com prévias', () {
    final root = 'android/app/src/main';
    final manifest = File('$root/AndroidManifest.xml').readAsStringSync();
    final providers = File(
      '$root/kotlin/br/pessoal/minha_programacao/WidgetCatalog.kt',
    ).readAsStringSync();
    for (final key in widgetModes.keys.take(17)) {
      expect(manifest, contains('@xml/widget_$key"'));
      expect(providers, contains('"$key" to'));
      final info = File('$root/res/xml/widget_$key.xml').readAsStringSync();
      final layout = RegExp('previewLayout="@layout/([a-z_]+)"')
          .firstMatch(info)![1];
      expect(File('$root/res/layout/$layout.xml').existsSync(), isTrue);
    }
  });
  testWidgets('Início mantém Muse, três abas e uma linha por evento', (
    t,
  ) async {
    final now = DateTime.now();
    await f.start(
      t,
      h: 740,
      width: 340,
      events: [f.ev(now, title: 'Consulta')],
    );
    expect(find.text('Abrir o Muse').hitTestable(), findsOneWidget);
    expect(find.text('Consulta'), findsOneWidget);
    expect(find.byType(DailyEntry), findsOneWidget);
    expect(find.byType(NavigationDestination), findsNWidgets(3));
    expect(find.byTooltip('Novo evento').hitTestable(), findsOneWidget);
  });
  testWidgets('Widget abre data no calendário sem criar evento', (t) async {
    final d = DateTime(today().year, today().month + 1, 3);
    await f.start(t, action: 'day:${d.toIso8601String().split("T").first}');
    expect(t.widget<DayTimeline>(find.byType(DayTimeline)).day, d);
    expect(f.calls.where((c) => c.method == 'saveEvent'), isEmpty);
  });
  testWidgets('Atalho de criação do widget exige revisão', (t) async {
    await f.start(t, action: 'new');
    expect(find.text('Revisar e salvar'), findsOneWidget);
    expect(f.calls.where((c) => c.method == 'saveEvent'), isEmpty);
  });
  testWidgets('Checklist marcado no widget é incorporado sem editar a agenda', (
    t,
  ) async {
    await f.start(
      t,
      studio: jsonEncode({
        'item.1:1': {
          'tasks': [
            {'id': 'one', 'name': 'Cartão', 'done': false},
          ],
        },
      }),
      changes: {'toggle.one': true},
    );
    final prefs = await SharedPreferences.getInstance();
    expect(
      jsonDecode(prefs.getString('studio')!)['item.1:1']['tasks'][0]['done'],
      true,
    );
    expect(f.calls.where((c) => c.method == 'ackTasks'), hasLength(1));
    expect(f.calls.where((c) => c.method == 'saveEvent'), isEmpty);
  });
  testWidgets(
    'Escolher Próximo compromisso solicita o modelo correto ao Android',
    (t) async {
      await f.start(t, h: 1450);
      await t.tap(find.byTooltip('Ajustes'));
      await t.pumpAndSettle();
      for (final name in [
        'Widgets',
        'Adicionar widget',
        'Próximo compromisso',
      ]) {
        await t.tap(find.text(name).first);
        await t.pumpAndSettle();
      }
      expect(
        f.calls.singleWhere((c) => c.method == 'pinWidget').arguments['mode'],
        'next',
      );
    },
  );
}
