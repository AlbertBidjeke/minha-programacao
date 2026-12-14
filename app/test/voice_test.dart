import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:minha_programacao/day_sky.dart';
import 'package:minha_programacao/model.dart';
import 'package:minha_programacao/routine.dart';

import 'regression_test.dart' as f;

void main() {
  final now = DateTime(2026, 12, 31, 10);
  test('voz em português reconhece período, local e duração', () {
    final d = spokenAppointment(
      'Agende uma consulta amanhã às três e meia da tarde por uma hora e meia na Clínica Azul.',
      1,
      now,
    )!;
    expect(d.title, 'consulta');
    expect(d.location, 'Clínica Azul');
    expect(d.start, DateTime(2027, 1, 1, 15, 30));
    expect(d.end, DateTime(2027, 1, 1, 17));
    expect(
      spokenAppointment('Dentista amanhã às três da tarde', 1, now)!.start.hour,
      15,
    );
    expect(
      spokenAppointment('Jantar sexta às 7 da noite', 1, now)!.start.hour,
      19,
    );
    expect(spokenAppointment('Organize minha semana', 1, now), isNull);
    expect(spokenAppointment('Dentista amanhã às 29 horas', 1, now), isNull);
  });
  test('sol nasce, atinge o ponto alto ao meio-dia e deixa lugar à lua', () {
    const dawn = SkyPainter(360, 1),
        noon = SkyPainter(720, 1),
        dusk = SkyPainter(1079, 1);
    expect(dawn.night, false);
    expect(noon.center.dy, lessThan(dawn.center.dy));
    expect(dusk.center.dx, greaterThan(noon.center.dx));
    expect(dusk.center.dy, greaterThan(noon.center.dy));
    expect(const SkyPainter(1080, 1).night, true);
    expect(const SkyPainter(359, 1).night, true);
  });
  test(
    'alternativas respeitam horários, margens, dias úteis e dados carregados',
    () {
      final busy = CalEvent.fromMap(f.ev(now));
      final slots = suggestedTimes(
        [busy],
        now,
        now.add(const Duration(minutes: 90)),
        now,
        from: 9,
        until: 18,
        buffer: 15,
        business: true,
        loadedFrom: dayOnly(now),
        loadedUntil: DateTime(2027, 1, 5),
      );
      expect(slots, [
        DateTime(2026, 12, 31, 11, 15),
        DateTime(2027, 1, 1, 9),
        DateTime(2027, 1, 4, 9),
      ]);
    },
  );
  Future<void> speak(WidgetTester t) async {
    await t.tap(find.byTooltip('Criar por voz'));
    await t.pumpAndSettle();
  }

  testWidgets(
    'o pedido revisado só sai após escolha do Muse e não grava evento',
    (t) async {
      await f.start(
        t,
        speech: 'Planeje minha semana',
        target: 'app.muse',
        width: 320,
        h: 640,
      );
      await speak(t);
      expect(f.calls.any((c) => c.method == 'sendMuse'), false);
      await t.enterText(find.byType(TextField), 'Planeje minha segunda');
      await t.pumpAndSettle();
      await t.tap(find.text('Enviar ao Muse'));
      await t.pumpAndSettle();
      expect(f.calls.singleWhere((c) => c.method == 'sendMuse').arguments, {
        'target': 'app.muse',
        'text': 'Planeje minha segunda',
      });
      expect(f.calls.any((c) => c.method == 'saveEvent'), false);
    },
  );
  testWidgets('cancelar reconhecimento não abre outro app', (t) async {
    await f.start(t);
    await speak(t);
    expect(find.text('Confira o que ouvi'), findsNothing);
    expect(
      f.calls.any(
        (c) => ['openMuse', 'sendMuse', 'saveEvent'].contains(c.method),
      ),
      false,
    );
  });
  testWidgets('sem integração direta oferece cópia e permite cancelar', (
    t,
  ) async {
    await f.start(t, speech: 'Dentista amanhã às três da tarde');
    await speak(t);
    expect(find.text('Copiar e abrir o Muse'), findsOneWidget);
    expect(find.text('Revisar na agenda'), findsOneWidget);
    await t.tap(find.text('Cancelar'));
    await t.pumpAndSettle();
    expect(
      f.calls.any(
        (c) => ['openMuse', 'sendMuse', 'saveEvent'].contains(c.method),
      ),
      false,
    );
  });
  testWidgets(
    'falha ao abrir compartilhamento pede confirmação antes de copiar',
    (t) async {
      await f.start(
        t,
        speech: 'Organize meu dia',
        target: 'app.muse',
        sent: false,
      );
      await speak(t);
      await t.tap(find.text('Enviar ao Muse'));
      await t.pumpAndSettle();
      expect(find.text('Copiar e abrir o Muse'), findsOneWidget);
      expect(f.calls.any((c) => c.method == 'openMuse'), false);
    },
  );
  testWidgets('sem fala compreensível permite nova tentativa', (t) async {
    await f.start(t, speech: '');
    await speak(t);
    expect(find.text('Tentar de novo'), findsOneWidget);
  });
}
