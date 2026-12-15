import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:minha_programacao/model.dart';
import 'package:minha_programacao/travel.dart';

import 'regression_test.dart' as f;

void main() {
  test('Voos, reservas e trechos sem a palavra viagem', () {
    for (final name in [
      'GRU → REC',
      'G3 1234',
      'LA3456',
      'CGH-SDU',
      'Reserva de pousada',
      'Ônibus para Búzios',
      'Voo para Lisboa',
      'Auditoria',
      'Visita técnica',
      'Viagem em família',
      'Passagem de trem',
    ]) {
      expect(isTravel(name, '', ''), isTrue, reason: name);
    }
    expect(isTravel('Check-in', '', 'Hotel Central'), isTrue);
    expect(isTravel('Minha reserva', 'Cartão de embarque', ''), isTrue);
    expect(isTravel('Chegada', '', 'Aeroporto do Recife'), isTrue);
  });
  test('Evita deslocamentos locais, cancelamentos e coincidências', () {
    for (final name in [
      'Jantar no hotel',
      'Encontro no aeroporto',
      'Reunião sobre a viagem',
      'Voo cancelado LA3456',
      'Auditoria remota',
      'Aula de voo',
      'Strip dance',
      'Enviar PDF/PNG',
      'Visita técnica online',
      'Buscar Ana no aeroporto',
      'Consulta',
      'Check-in semanal',
      'Planejar viagem',
    ]) {
      expect(
        isTravel(name, 'Perto do aeroporto', 'Hotel Central'),
        isFalse,
        reason: name,
      );
    }
  });
  test('Respeita categoria manual e preserva classificação com apelido', () {
    final e = CalEvent.fromMap(f.ev(f.now, title: 'GRU → REC'));
    expect(e.styled(const EventStyle(alias: 'Surpresa')).type.key, 'travel');
    expect(e.styled(const EventStyle(category: 'work')).type.key, 'work');
    expect(
      CalEvent.fromMap(f.ev(f.now))
          .styled(const EventStyle(category: 'travel'))
          .type
          .key,
      'travel',
    );
  });
  test('App e widgets usam os mesmos padrões', () {
    final kt = File(
      'android/app/src/main/kotlin/br/pessoal/minha_programacao/TripDetector.kt',
    ).readAsStringSync();
    final dart = File('lib/travel.dart').readAsStringSync();
    final patterns = RegExp("r'([^']+)'")
        .allMatches(dart)
        .map((m) => m[1])
        .toList();
    expect(patterns, hasLength(9));
    expect(RegExp('"""([^"]+)"""').allMatches(kt).map((m) => m[1]), patterns);
  });
  testWidgets('Muse e voz no topo e somente o roteiro do dia', (t) async {
    final day = DateTime(f.now.year, f.now.month, f.now.day, 9);
    await f.start(
      t,
      width: 320,
      h: 640,
      events: [
        f.ev(day, title: 'GRU → REC'),
        f.ev(day.add(const Duration(days: 1)), id: 2, title: 'Hotel Mar'),
        f.ev(day.add(const Duration(days: 6)), id: 3, title: 'Voo de volta'),
      ],
    );
    final speak = find.text('Falar com o Muse').hitTestable();
    expect(
      t.getCenter(speak).dy,
      closeTo(t.getCenter(find.text('Abrir Muse')).dy, 2),
    );
    await t.tap(find.text('Roteiro'));
    await t.pumpAndSettle();
    expect(find.text('Roteiro da viagem'), findsOneWidget);
    expect(find.text('Hotel Mar'), findsOneWidget);
    expect(find.text('Voo de volta'), findsNothing);
    expect(f.calls.where((c) => c.method == 'saveEvent'), isEmpty);
  });
  testWidgets('Dia comum sem atalho de viagem', (t) async {
    await f.start(t, events: [f.ev(f.now, title: 'Jantar no hotel')]);
    expect(find.text('Roteiro'), findsNothing);
  });
}
