import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:minha_programacao/main.dart';
import 'package:minha_programacao/model.dart';
import 'package:minha_programacao/widgets.dart';
import 'package:minha_programacao/update.dart';
import 'package:shared_preferences/shared_preferences.dart';

Map ev(
  DateTime start, {
  int id = 1,
  DateTime? end,
  bool allDay = false,
  String title = 'Reunião',
}) => {
  'calendarId': 1,
  'eventId': id,
  'title': title,
  'begin': start.millisecondsSinceEpoch,
  'end': (end ?? start.add(const Duration(hours: 1))).millisecondsSinceEpoch,
  'allDay': allDay,
};
const ch = MethodChannel('agenda/calendar');
final now = DateTime.now();
final month = DateTime(now.year, now.month);
List<MethodCall> calls = [];
Future<void> start(
  WidgetTester tester, {
  List<Map> events = const [],
  List<Map>? calendarList,
  List<int> ids = const [],
  List<String>? homeOrder,
  String? action,
  String? speech,
  String? target,
  bool sent = true,
  String? studio,
  Map<String, bool>? changes,
  bool update = false,
  double h = 1300,
  double width = 360,
  String theme = "sunset",
  String abi = 'arm64-v8a',
}) async {
  SharedPreferences.setMockInitialValues({
    'homeOrder': ?homeOrder,
    'studio': ?studio,
    'theme': theme,
    'tipWidget': true,
    'tipWeekly': true,
    'tipNew': true,
    'months': 2,
  });
  tester.view.physicalSize = Size(width, h);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  calls.clear();
  final messenger = tester.binding.defaultBinaryMessenger;
  addTearDown(() => messenger.setMockMethodCallHandler(ch, null));
  messenger.setMockMethodCallHandler(ch, (c) async {
    calls.add(c);
    switch (c.method) {
      case 'listen':
        return speech;
      case 'museTarget':
        return target;
      case 'sendMuse':
        return sent;
      case 'widgetAction':
        return action;
      case 'taskChanges':
        return changes;
      case 'pinWidget':
        return true;
      case 'openMuse':
        return 'opened';
      case 'appInfo':
        return {'version': '1.4.0', 'abi': abi};
      case 'checkUpdate':
        return update
            ? {
                'tag': 'v1.4.1',
                'notes': 'Teste',
                'assets': [
                  {
                    'name': 'Programacao-arm64.apk',
                    'url': 'https://example.org/arm64',
                    'size': 18000000,
                  },
                  {
                    'name': 'Programacao-armv7.apk',
                    'url': 'https://example.org/armv7',
                    'size': 16000000,
                  },
                ],
              }
            : null;
      case 'downloadUpdate':
        return 'fake.apk';
      case 'installUpdate':
        return 'needPermission';
      case 'openInstallPermission':
        return true;
      case 'status':
        return 'granted';
      case 'writePermission':
        return true;
      case 'shiftEvents':
        return (c.arguments['rows'] as List).length;
      case 'saveEvent':
        return 42;
      case 'calendars':
        return calendarList ?? [
          {
            'id': 1,
            'writable': true,
            'account': 'Teste',
            'name': 'Família',
            'visible': true,
            'google': true,
            'color': 0,
          },
        ];
      case 'events':
        return events;
      case 'weeklyStatus':
        return {'enabled': true, 'notif': true};
      case 'newEvents':
        return {'notify': true, 'ids': ids};
    }
    return null;
  });
  await tester.pumpWidget(const MaterialApp(home: Home()));
  await tester.pumpAndSettle();
}

void main() {
  test('resumo de janeiro recorta folga de 30/12 a 03/01', () {
    final item = CalEvent.fromMap(
      ev(
        DateTime.utc(2026, 12, 30),
        end: DateTime.utc(2027, 1, 4),
        title: 'Folga',
        allDay: true,
      ),
    );
    final p = periodData([item], DateTime(2027, 1, 1), 1);
    expect(p.byDay.length, 3);
  });
  testWidgets('Voltar fecha a permissão de instalar sem abrir configurações', (
    t,
  ) async {
    await start(t, update: true);
    await t.tap(find.text('Atualizar agora'));
    await t.pumpAndSettle();
    expect(find.text('Só falta uma permissão'), findsOneWidget);
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(calls.where((c) => c.method == 'openInstallPermission'), isEmpty);
  });
  testWidgets('ao tocar no próximo compromisso abre a ficha', (t) async {
    await start(t, h: 640, events: [ev(now)]);
    await t.tap(find.byType(DailyEntry));
    await t.pumpAndSettle();
    await t.pump(const Duration(seconds: 2));
    expect(find.text('Abrir no Google Agenda'), findsOneWidget);
  });
  testWidgets('ao avançar 13 meses consulta o período novo', (t) async {
    await start(t, h: 2200);
    await t.tap(find.text('Calendário'));
    await t.pumpAndSettle();
    await t.tap(find.text('Mês'));
    await t.pumpAndSettle();
    for (int i = 0; i < 13; i++) {
      await t.tap(find.bySemanticsLabel('Próximo mês'));
      await t.pumpAndSettle();
    }
    final last = calls.lastWhere((c) => c.method == 'events');
    final end = DateTime.fromMillisecondsSinceEpoch(last.arguments['to']);
    final header = t.widget<MonthPanel>(find.byType(MonthPanel));
    expect(end.isAfter(header.month), true);
  });
  testWidgets('série nova deve indicar próxima ocorrência e não a passada', (
    t,
  ) async {
    final past = DateTime(now.year, now.month - 1, 3, 10);
    final future = DateTime(now.year, now.month + 1, 3, 10);
    await start(t, events: [ev(past), ev(future)], ids: [1]);
    final card = t
        .widgetList<Text>(find.byType(Text))
        .map((e) => e.data)
        .whereType<String>()
        .where((e) => e.contains('Reunião ·'))
        .first;
    expect(card, contains('${pad(future.day)}/${pad(future.month)}'));
  });
  testWidgets('processador sem versão disponível não deve receber outro APK', (
    t,
  ) async {
    await start(t, update: true, abi: 'x86_64');
    await expectLater(Updater(ch).check(), throwsUnsupportedError);
  });

  testWidgets(
    'quando volta sem conceder permissão, pode cancelar a atualização',
    (t) async {
      await start(t, update: true);
      await t.tap(find.text('Atualizar agora'));
      await t.pumpAndSettle();
      await t.tap(find.text('Continuar'));
      await t.pumpAndSettle();
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await t.pumpAndSettle();
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      expect(calls.where((c) => c.method == 'openInstallPermission').length, 1);
    },
  );

  for (final theme in ['claro', 'sunset']) {
    testWidgets('semana e detalhes em tela compacta ($theme)', (t) async {
      final tomorrow = DateTime(now.year, now.month, now.day + 1, 12);
      await start(
        t,
        h: 640,
        width: 320,
        theme: theme,
        events: [ev(tomorrow, title: 'Dentista')],
      );
      await t.tap(find.text(pad(tomorrow.day)));
      await t.pumpAndSettle();
      expect(find.text('12:00'), findsOneWidget);
      expect(find.text('12:00').hitTestable(), findsOneWidget);
      await t.pumpAndSettle();
      await t.tap(find.text('12:00'));
      await t.pumpAndSettle();
      expect(find.text('Abrir no Google Agenda'), findsOneWidget);
    });
  }
  testWidgets('dois eventos no mesmo dia ocupam somente um dia no resumo', (
    t,
  ) async {
    await start(
      t,
      h: 1800,
      events: [
        ev(DateTime(now.year, now.month, 5, 12)),
        ev(DateTime(now.year, now.month, 5, 15), id: 2),
      ],
    );
    await t.tap(find.text('Rotina'));
    await t.pumpAndSettle();
    await t.tap(find.text('Mais opções'));
    await t.pumpAndSettle();
    await t.ensureVisible(find.text('Resumo'));
    await t.pumpAndSettle();
    await t.tap(find.text('Resumo'));
    await t.pumpAndSettle();
    expect(find.text('Dias livres'), findsOneWidget);
    final days = DateTime(now.year, now.month + 1, 0).day;
    expect(find.text('${days - 1} dias'), findsWidgets);
    expect(t.widget<SummaryPanel>(find.byType(SummaryPanel)).busyDays, 1);
  });

  testWidgets(
    'busca sem acentos por local e nome e inclui passados sob demanda',
    (t) async {
      final place = {'location': 'São Luís'};
      await start(
        t,
        events: [
          {...ev(now.add(const Duration(days: 1))), ...place},
          {
            ...ev(
              now.subtract(const Duration(days: 2)),
              id: 2,
              title: 'Reunião antiga',
            ),
            ...place,
          },
          ev(now.add(const Duration(days: 1)), id: 3, title: 'Folga'),
        ],
      );
      await t.tap(find.text('Calendário'));
      await t.pumpAndSettle();
      await t.tap(find.byTooltip('Buscar compromissos'));
      await t.pumpAndSettle();
      await t.enterText(find.byType(TextField), 'luis REUNIAO');
      await t.pumpAndSettle();
      expect(find.text('Reunião'), findsOneWidget);
      expect(find.text('Reunião antiga'), findsNothing);
      await t.tap(find.text('Incluir passados'));
      await t.pumpAndSettle();
      expect(find.text('Reunião antiga'), findsOneWidget);
      await t.tap(find.text('Reunião'));
      await t.pumpAndSettle();
      await t.tap(find.text('Editar na agenda do celular'));
      await t.pumpAndSettle();
      expect(
        calls.lastWhere((c) => c.method == 'editEvent').arguments['id'],
        1,
      );
    },
  );
  testWidgets(
    'personalização da série persiste ao atualizar e pode ser desfeita',
    (t) async {
      await start(
        t,
        h: 1500,
        events: [ev(now), ev(now.add(const Duration(days: 2)))],
      );
      Future<void> editor() async {
        await t.tap(find.byType(DailyEntry));
        await t.pumpAndSettle();
        await t.tap(find.text('Personalizar cartão'));
        await t.pumpAndSettle();
      }

      await editor();
      await t.tap(find.text('Saúde'));
      await t.tap(find.byTooltip('Coral'));
      await t.pumpAndSettle();
      await t.tap(find.text('Salvar personalização'));
      await t.pumpAndSettle();
      await t.tap(find.byTooltip('Atualizar agenda'));
      await t.pumpAndSettle();
      final event = t.widget<DailyEntry>(find.byType(DailyEntry)).event;
      expect(event.type.key, 'health');
      expect(event.color, palette[7]);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('eventStyles'), contains('health'));
      await editor();
      await t.tap(find.text('Restaurar padrão'));
      await t.pumpAndSettle();
      await t.tap(find.text('Salvar personalização'));
      await t.pumpAndSettle();
      expect(
        t.widget<DailyEntry>(find.byType(DailyEntry)).event.type.key,
        'work',
      );
      expect(prefs.getString('eventStyles'), '{}');
    },
  );

  for (final confirm in [true, false]) {
    testWidgets('grava só depois de confirmar ($confirm)', (t) async {
      await start(t, h: 1450);
      await t.tap(find.byTooltip('Novo evento'));
      await t.pumpAndSettle();
      await t.tap(find.text('Auditoria'));
      await t.pumpAndSettle();
      await t.tap(find.text('Revisar e salvar'));
      await t.pumpAndSettle();
      expect(calls.where((c) => c.method == 'writePermission'), isEmpty);
      await t.tap(find.text(confirm ? 'Salvar' : 'Cancelar'));
      await t.pumpAndSettle();
      expect(
        calls.where((c) => c.method == 'writePermission').length,
        confirm ? 1 : 0,
      );
      expect(
        calls.where((c) => c.method == 'saveEvent').length,
        confirm ? 1 : 0,
      );
      if (!confirm) {
        expect(
          t.widget<TextField>(find.byType(TextField).first).controller!.text,
          'Auditoria',
        );
      }
      if (confirm) {
        final data = calls.firstWhere((c) => c.method == 'saveEvent').arguments;
        expect(data['title'], 'Auditoria');
        expect(data['allDay'], isTrue);
        expect(data['calendar'], 1);
      }
    });
  }
}
