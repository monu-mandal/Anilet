import 'package:animelet/main.dart';
import 'package:animelet/model.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Password confirmation rejects short or mismatched input', () {
    expect(passwordIssue('short', 'short'), isNotNull);
    expect(passwordIssue('example1', 'example2'), isNotNull);
    expect(passwordIssue('example12', 'example12'), isNull);
  });
  testWidgets(
    'Profile distinguishes local accounts and legacy pages open in the book',
    (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final r = Room({
        'who': 0,
        'diary': [
          {
            'date': '2026-12-23',
            'text': 'Kept my first note',
            'photos': [],
            'paper': 1,
            'stickers': '★',
          },
        ],
      }, account: 'reader');
      await tester.pumpWidget(Animelet(r));
      Future<void> tap(Finder target) async {
        await tester.tap(target.first);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 600));
      }

      await tap(find.byTooltip('Profile'));
      expect(find.text('@reader'), findsOneWidget);
      expect(find.text('Set or change password'), findsNothing);
      await tester.pageBack();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      await tap(find.text('Stats'));
      await tap(find.text('Diary'));
      await tap(find.text('OPEN BOOK'));
      expect(find.text('Page 1 of 1'), findsOneWidget);
      expect(find.text('Kept my first note'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    },
  );
}
