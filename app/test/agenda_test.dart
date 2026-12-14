import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';
import 'package:minha_programacao/main.dart';
import 'package:minha_programacao/model.dart';
import 'package:minha_programacao/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('ignora compromissos encerrados, mantém o atual e o dia inteiro', () {
    final now = DateTime(2026, 12, 4, 12);
    CalEvent event(int hour) => CalEvent.fromMap({
      'eventId': hour,
      'calendarId': 1,
      'begin': DateTime(2026, 12, 4, hour).millisecondsSinceEpoch,
      'end': DateTime(2026, 12, 4, hour + 1).millisecondsSinceEpoch,
    });
    final list = [event(11), event(12), event(17)];
    expect(nextEvent(list, now)?.eventId, 12);
    expect(nextEvent(list, now.add(const Duration(minutes: 10)))?.eventId, 12);
    expect(nextEvent(list, now.add(const Duration(hours: 1)))?.eventId, 17);
    expect(nextEvent(list, now.add(const Duration(hours: 6))), isNull);
    expect(nextEvent(demoEvents(), now)?.title, 'Folga');
  });

  testWidgets('falha, nova tentativa, navegação e avisos bloqueados', (
    tester,
  ) async {
    GoogleFonts.config.allowRuntimeFetching = false;
    final original = FlutterError.onError;
    FlutterError.onError = (details) {
      if (!details.exceptionAsString().contains('google_fonts')) {
        original?.call(details);
      }
    };
    SharedPreferences.setMockInitialValues({
      'tipWidget': true,
      'tipWeekly': true,
      'tipNew': true,
    });
    tester.view.physicalSize = const Size(360, 1100);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    var fail = true;
    var settingsOpened = false;
    const channel = MethodChannel('agenda/calendar');
    final messenger = tester.binding.defaultBinaryMessenger;
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    messenger.setMockMethodCallHandler(channel, (call) async {
      switch (call.method) {
        case 'status':
          return 'granted';
        case 'calendars':
          return [
            {'id': 1, 'visible': true, 'google': true, 'color': 0},
          ];
        case 'events':
          if (fail) throw PlatformException(code: 'agenda');
          final now = DateTime.now();
          return [
            {
              'eventId': 1,
              'calendarId': 1,
              'title': 'Consulta',
              'begin': now.millisecondsSinceEpoch,
              'end': now.add(const Duration(hours: 1)).millisecondsSinceEpoch,
            },
          ];
        case 'weeklyStatus':
          return {'enabled': true, 'notif': false};
        case 'newEvents':
          return {'notify': true, 'ids': []};
        case 'openNotifications':
          settingsOpened = true;
          return true;
        default:
          return null;
      }
    });
    await tester.pumpWidget(const MaterialApp(home: Home()));
    await tester.pumpAndSettle();
    expect(find.text('Tentar de novo'), findsOneWidget);
    expect(find.byType(MonthPanel), findsNothing);
    fail = false;
    await tester.tap(find.text('Tentar de novo'));
    await tester.pumpAndSettle();
    expect(find.byType(HeroCard), findsOneWidget);
    await tester.tap(find.text('Agenda'));
    await tester.pumpAndSettle();
    final first = tester.widget<Header>(find.byType(Header)).start;
    await tester.tap(find.bySemanticsLabel('Próximo mês'));
    await tester.pumpAndSettle();
    expect(
      tester.widget<Header>(find.byType(Header)).start,
      DateTime(first.year, first.month + 1),
    );
    await tester.tap(find.text('Hoje'));
    await tester.pumpAndSettle();
    expect(tester.widget<Header>(find.byType(Header)).start, first);
    await tester.tap(find.text('Início'));
    await tester.pumpAndSettle();
    fail = true;
    await tester.tap(find.byTooltip('Atualizar agenda'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Última leitura'), findsOneWidget);
    expect(find.byType(HeroCard), findsOneWidget);
    await tester.tap(find.byTooltip('Menu'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Notificações desativadas no Android'));
    await tester.pumpAndSettle();
    expect(settingsOpened, isTrue);
  });
}
