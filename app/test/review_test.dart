import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:minha_programacao/look.dart';
import 'package:minha_programacao/model.dart';
import 'package:minha_programacao/planning.dart';
import 'package:minha_programacao/routine.dart';
import 'package:minha_programacao/share.dart';
import 'package:minha_programacao/weather.dart';
import 'package:minha_programacao/widgets.dart';

import 'regression_test.dart' as fixture;

void main() {
  final day = DateTime(2027, 1, 4);
  DateTime at(int h, [int m = 0]) => DateTime(2027, 1, 4, h, m);
  CalEvent item(int h, int end) => CalEvent.fromMap({
    ...fixture.ev(at(h), id: h, end: at(end), title: 'Privado'),
    'location': 'Sala X',
  });
  test('conflitos aninhados, adjacentes e fora de ordem', () {
    final a = item(8, 15), b = item(9, 10), c = item(12, 13), d = item(15, 16);
    expect(conflictingEvents([d, b, c, a]), [a, b, c]);
    expect(conflictingEvents([a, d]), isEmpty);
  });
  test('reagendamento avança por toda a cadeia de conflitos', () {
    expect(
      afterConflicts(
        [item(11, 13), item(9, 11), item(14, 15)],
        at(10),
        const Duration(hours: 1),
      ),
      at(13),
    );
  });
  test(
    'margem entre agendas e todas as janelas de quinze em quinze minutos',
    () {
      expect(freeSlots([item(9, 10), item(12, 13)], day, day, 9, 13, 60, 15), [
        at(10, 15),
        at(10, 30),
        at(10, 45),
      ]);
    },
  );
  test('texto reconhece próxima semana e rejeita hora incompleta', () {
    expect(
      parseAppointment('Dentista segunda-feira às 9h', 2, day)!.start,
      DateTime(2027, 1, 11, 9),
    );
    expect(
      parseAppointment('Dentista terça 13:15', 2, day)!.start,
      DateTime(2027, 1, 5, 13, 15),
    );
    expect(parseAppointment('Dentista hoje 15:', 2, day), isNull);
  });
  test('PDF inclui horários e omite identificadores em modo privado', () {
    final data = pdfRows([item(9, 10)], true).single;
    expect(data, contains('09:00 – 10:00'));
    expect(data, contains('Ocupado'));
    expect(data, isNot(contains('Privado')));
    expect(data, isNot(contains('Sala X')));
    expect(pdfRows([item(9, 10)], false).single, contains('Sala X'));
  });
  testWidgets('imagem privada remove textos pessoais nos dois formatos', (
    t,
  ) async {
    t.view.physicalSize = const Size(1500, 2400);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    for (final vertical in [false, true]) {
      await t.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: Poster(
                start: day,
                months: 1,
                vertical: vertical,
                events: const [],
                byDay: const {},
                photos: const {},
                heading: 'Segredo',
                privacy: true,
              ),
            ),
          ),
        ),
      );
      for (final value in [
        look.title,
        look.subtitle,
        look.tagline,
        look.quote,
        'Segredo',
      ]) {
        expect(find.text(value), findsNothing);
      }
      expect(find.text('Disponibilidade'), findsOneWidget);
    }
  });
  test('previsão só consulta cidade e coordenadas e limita datas', () async {
    final matches = await cities('Recife', (uri) async {
      expect(uri.queryParameters['name'], 'Recife');
      return {
        'results': [
          {'latitude': -8, 'longitude': -34},
        ],
      };
    });
    final lines = await forecast(matches.single, day, day, (uri) async {
      expect(uri.queryParameters.containsKey('name'), isFalse);
      expect(uri.queryParameters['latitude'], '-8');
      return {
        'daily': {
          'time': ['2027-01-03', '2027-01-04'],
          'temperature_2m_min': [16, 18],
          'temperature_2m_max': [29, 30],
          'precipitation_probability_max': [20, null],
        },
      };
    });
    expect(lines.single, contains('18° a 30°C'));
    expect(lines.single, contains('chuva  –'));
  });
  testWidgets('alternar dia inteiro preserva horário do evento original', (
    t,
  ) async {
    t.view.physicalSize = const Size(400, 1200);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(
        home: EventForm(
          initial: Draft(1, 'Reunião', '', at(13, 30), at(14, 45), false),
          editing: true,
          calendars: const [
            {'id': 1, 'name': 'Conta'},
          ],
          events: const [],
          except: null,
          templates: const [],
          saveTemplates: (_) async {},
        ),
      ),
    );
    for (int i = 0; i < 2; i++) {
      await t.tap(find.text('Dia inteiro'));
      await t.pumpAndSettle();
    }
    expect(find.text('13:30'), findsOneWidget);
    expect(find.text('14:45'), findsOneWidget);
  });
  testWidgets('toque num dia sem eventos seleciona a data', (t) async {
    DateTime? picked;
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: MonthPanel(
            month: day,
            byDay: const {},
            onTapDay: (d) => picked = d,
          ),
        ),
      ),
    );
    await t.tap(find.text('12'));
    expect(picked, at(0).add(const Duration(days: 8)));
  });

  test('Agenda a dois não oferece gravação em outra conta', () {
    final editable = [
      {'id': 1},
      {'id': 3},
    ];
    expect(plannerCalendars(editable, {2, 3}), [
      {'id': 3},
    ]);
    expect(plannerCalendars(editable, {2, 4}), isEmpty);
    expect(plannerCalendars(editable, null), editable);
  });
}
