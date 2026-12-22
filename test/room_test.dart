import 'dart:convert';
import 'package:animelet/main.dart';
import 'package:animelet/model.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/material.dart';

void main() {
  test('SM-2 graduation, miss and ease floor', () {
    final c = <String, dynamic>{};
    final start = DateTime(2026, 12, 30);
    review(c, 4, start);
    expect(c['days'], 1);
    review(c, 4, date(start, 1));
    expect(c['due'], '2027-01-06');
    review(c, 4, date(start, 7));
    expect(c['days'], 15);
    for (int i = 0; i < 10; i++) {
      review(c, 1, start);
    }
    expect(c['n'], 0);
    expect(c['ease'], 1.3);
  });
  test('resume across both deadlines credits a session once', () {
    final r = Room({})
      ..choose(0)
      ..start();
    final end = r.data['end'] as int;
    final restored = Room(jsonDecode(jsonEncode(r.data)));
    restored.refresh(end + 360000);
    restored.refresh(end + 360001);
    expect(restored.logs.length, 1);
    expect(restored.coins, 50);
    expect(restored.mode, 'ready');
    expect(restored.logs.first['minutes'], 25);
  });
  test('early exit affects mood and never earns rewards', () {
    final r = Room({})
      ..choose(1)
      ..start()
      ..stop();
    expect(r.pet['mood'], 72);
    expect(r.coins, 25);
    expect(r.pose, 'sad');
  });
  test('decay, shared ownership and character-specific stats', () {
    final r = Room({})..choose(2);
    r.change('bond', 60);
    r.refresh(r.pet['last'] + 86400000 as int);
    expect(r.pet['bond'], 59);
    expect(r.pet['hunger'], 100);
    r.purchase(0);
    r.choose(3);
    expect(r.pet['bond'], 0);
    r.purchase(0);
    expect(r.coins, 5);
  });
  testWidgets('phone navigation, daily login, study, cards and games', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 760);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final r = Room({});
    await tester.pumpWidget(Animelet(r));
    Future<void> tap(String name) async {
      await tester.tap(find.text(name).first);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(tester.takeException(), isNull);
    }

    await tap('Sakura');
    await tap('Daily +15');
    expect(r.coins, 40);
    await tap('Study');
    await tap('Cards');
    expect(find.text('New deck'), findsOneWidget);
    await tap('Tasks');
    await tap('Stats');
    await tap('Shop');
    await tap('Games');
    await tester.pumpWidget(const SizedBox());
  });

  test('focus ends in a break and keeps the selected subject', () {
    final r = Room({'focus': 2, 'rest': 1, 'subject': 'Calculus'})
      ..choose(3)
      ..start();
    final end = r.data['end'] as int;
    r.refresh(end);
    expect(r.mode, 'break');
    expect(r.logs.single['subject'], 'Calculus');
    expect(r.coins, 27);
    r.refresh(end + 60000);
    expect(r.mode, 'ready');
    expect(r.logs.length, 1);
  });
  test('deck, scheduled task and outfit survive JSON storage', () {
    final r = Room({})..choose(1);
    r.decks.add({
      'name': 'Anatomy',
      'cards': [
        {'q': 'Heart', 'a': 'Pump'},
      ],
    });
    r.tasks.add({'title': 'Quiz', 'due': 123456, 'done': false});
    r.purchase(0);
    final restored = Room(jsonDecode(jsonEncode(r.data)));
    expect(restored.decks.single['cards'].first['a'], 'Pump');
    expect(restored.tasks.single['due'], 123456);
    expect(restored.pet['outfit'], 0);
    expect(restored.coins, 5);
    restored.purchase(0);
    expect(restored.coins, 5);
    expect(restored.pet['outfit'], isNull);
  });

  testWidgets('Course tools, weekly journal and scrapbook on a narrow phone', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final room = Room({
      'courses': <String, dynamic>{
        'DBMS': <String, dynamic>{
          'partner': 2,
          'goal': 300,
          'notes': [],
          'color': 1,
        },
      },
    })..choose(0);
    await tester.pumpWidget(Animelet(room));
    Future<void> tap(String name) async {
      await tester.tap(find.text(name).first);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 450));
      expect(tester.takeException(), isNull);
    }

    await tester.drag(find.byType(ListView).first, const Offset(0, -480));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.ensureVisible(find.text('DBMS').first);
    await tester.pump();
    await tap('DBMS');
    expect(find.text('Flashcards'), findsOneWidget);
    await tap('Set up session');
    expect(room.subject, 'DBMS');
    expect(room.who, 2);
    await tap('Stats');
    await tap('Scrapbook');
    expect(find.text('Achievements'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
}
