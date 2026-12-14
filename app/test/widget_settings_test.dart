import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:minha_programacao/preferences_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'regression_test.dart' as fixture;

void main() {
  for (final item in {
    'list': 'Lista',
    'next': 'Próximo',
    'week': 'Semana',
    'month': 'Mês',
    'travel': 'Viagens',
    'count': 'Contagem',
    'free': 'Dias livres',
    'auto': 'Automático',
  }.entries) {
    testWidgets('Widget • ${item.value}', (t) async {
      t.view.physicalSize = const Size(340, 2200);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      const channel = MethodChannel('widgetTest');
      final binding = t.binding.defaultBinaryMessenger;
      final writes = <Map>[];
      binding.setMockMethodCallHandler(channel, (call) async {
        if (call.method == 'widgetIds') return [5, 7];
        if (call.method == 'widgetStyle') {
          if (call.arguments['value'] != null) writes.add(call.arguments);
          return '{"private":true,"calendar":15}';
        }
        throw ArgumentError(call.method);
      });
      addTearDown(() => binding.setMockMethodCallHandler(channel, null));
      await t.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: FilledButton(
                onPressed: () => widgetEditor(context, channel, [
                  {'id': 15, 'name': 'Casa'},
                ], () {}),
                child: const Text('Abrir'),
              ),
            ),
          ),
        ),
      );
      for (final name in [
        'Abrir',
        'Widget #7',
        item.value,
        'Atualizar widget',
      ]) {
        final finder = find.text(name).first;
        await t.ensureVisible(finder);
        await t.pumpAndSettle();
        await t.tap(finder);
        await t.pumpAndSettle();
      }
      expect(writes.single['id'], 7);
      final data = jsonDecode(writes.single['value']);
      expect(data['mode'], item.key);
      expect(data['private'], true);
      expect(data['calendar'], 15);
    });
  }
  testWidgets('Avisos somente com adesão explícita', (t) async {
    await fixture.start(t, h: 1700);
    final writes = <MethodCall>[];
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(fixture.ch, (
      call,
    ) async {
      writes.add(call);
      return true;
    });
    for (final name in [
      'Ajustes',
      'Notificações',
      'Avisos inteligentes',
      'Resumo diário a partir das 8h',
      'Silenciar avisos das 22h às 7h',
      'Reuniões',
      '120 min',
      'Salvar avisos',
    ]) {
      expect(writes, isEmpty);
      await t.tap(
        name == "Ajustes" ? find.byTooltip(name) : find.text(name).first,
      );
      await t.pumpAndSettle();
    }
    expect(writes.single.method, 'alerts');
    final data = jsonDecode(writes.single.arguments['settings']);
    expect(data, {'daily': true, 'quiet': true, 'work': true, 'lead': 120});
    final prefs = await SharedPreferences.getInstance();
    expect(jsonDecode(prefs.getString('studio')!)['alerts'], data);
  });
}
