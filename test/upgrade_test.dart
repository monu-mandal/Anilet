import 'dart:convert';
import 'package:animelet/main.dart';
import 'package:animelet/model.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'Rewards require the next uncleared level and persist across restart',
    () {
      final r = Room({})..choose(0);
      expect(r.win(0, 2), 0);
      expect(r.win(0, 1), 3);
      expect(r.win(0, 1), 0);
      expect(r.awardPractice(), true);
      final loaded = Room(jsonDecode(jsonEncode(r.data)));
      expect(loaded.win(0, 1), 0);
      expect(loaded.win(1, 1), 3);
      expect(loaded.awardPractice(), false);
      for (var i = 2; i <= 10; i++) {
        expect(loaded.win(0, i), i + 2);
      }
      expect(loaded.win(0, 11), 0);
    },
  );
  test(
    'Independent boards, diary and cosmetics survive local serialization',
    () {
      final r = Room({'coins': 500})..choose(1);
      for (int i = 0; i < 3; i++) {
        r.boardPins(i).add({'text': 'Board $i'});
      }
      r.diary.add({'text': 'My first day', 'photos': [], 'stickers': '⭐'});
      for (final index in [0, 3, 6, 9]) {
        r.purchase(index);
      }
      final loaded = Room(jsonDecode(jsonEncode(r.data)));
      expect(loaded.pet['environment'], 6);
      expect(loaded.pet['hair'], 9);
      expect(loaded.pet['outfit'], 0);
      expect(loaded.pet['room'], 3);
      expect(loaded.diary.single['text'], 'My first day');
      for (int i = 0; i < 3; i++) {
        expect(loaded.boardPins(i).single['text'], 'Board $i');
      }
    },
  );
  testWidgets('Live countdown moves between tabs, then enters a break', (
    tester,
  ) async {
    var now = DateTime.now().millisecondsSinceEpoch;
    final r = Room({'focus': 1, 'rest': 2}, clock: () => now)..choose(0);
    await tester.pumpWidget(Animelet(r));
    await tester.tap(find.text('Study'));
    await tester.pump();
    final start = find.text('Start together');
    await tester.scrollUntilVisible(
      start,
      180,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(start);
    await tester.pump();
    String clock() =>
        tester.widget<Text>(find.byKey(const Key('liveClock'))).data!;
    expect(clock(), '01:00');
    now += 1000;
    await tester.pump(const Duration(seconds: 1));
    expect(clock(), '00:59');
    await tester.tap(find.text('Home'));
    await tester.pump();
    now += 2000;
    await tester.pump(const Duration(seconds: 2));
    expect(clock(), '00:57');
    now += 57000;
    await tester.pump(const Duration(seconds: 1));
    expect(clock(), '02:00');
    expect(r.logs.length, 1);
    await tester.pumpWidget(const SizedBox());
  });
  testWidgets('Course tag, strikethrough, finished list and undo', (
    tester,
  ) async {
    final r = Room({})..choose(0);
    r.tasks.add({
      'title': 'Finish diagrams',
      'course': 'DBMS',
      'kind': 'Task',
      'done': false,
      'due': null,
    });
    await tester.pumpWidget(Animelet(r));
    await tester.tap(find.text('Study'));
    await tester.pump();
    await tester.tap(find.text('Tasks'));
    await tester.pump();
    expect(find.text('DBMS'), findsOneWidget);
    await tester.tap(find.text('Finish diagrams'));
    await tester.pump();
    expect(r.tasks.first['done'], true);
    final label = find.text('Finish diagrams');
    await tester.ensureVisible(label);
    await tester.pump();
    expect(
      tester.widget<Text>(label).style!.decoration,
      TextDecoration.lineThrough,
    );
    expect(
      tester.getTopLeft(label).dy,
      greaterThan(tester.getTopLeft(find.text('FINISHED TASKS')).dy),
    );
    await tester.tap(label);
    await tester.pump();
    expect(r.tasks.first['done'], false);
    await tester.pumpWidget(const SizedBox());
  });
  testWidgets('Login offers registration and hides the password', (
    tester,
  ) async {
    await tester.pumpWidget(const Animelet(null));
    expect(find.text('Sign in'), findsOneWidget);
    expect(
      tester.widgetList<TextField>(find.byType(TextField)).last.obscureText,
      true,
    );
    final create = find.text('New here? Create account');
    await tester.ensureVisible(create);
    await tester.pump();
    await tester.tap(create);
    await tester.pump();
    expect(find.text('Confirm password'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
}
