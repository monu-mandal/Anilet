import 'dart:convert';
import 'package:animelet/main.dart';
import 'package:animelet/model.dart';
import 'package:animelet/cloud.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Account naming rules reserve generated guest identities', () {
    expect(validHandle('Monu_7'), isTrue);
    for (final name in [
      'hi',
      'guestFoo',
      'GuEsT_87',
      'a b',
      'someone@example.org',
      'abcdefghijklmnopqrstuvwxyz',
    ]) {
      expect(validHandle(name), isFalse);
    }
  });
  testWidgets('Restore a previous device session on cold start', (
    tester,
  ) async {
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(Room.bridge, (call) async {
      if (call.method == 'resume')
        return jsonEncode({
          'key': 'monu',
          'body': jsonEncode({'who': 1, 'coins': 91}),
        });
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(Room.bridge, null));
    await tester.pumpWidget(const Animelet(null));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump();
    expect(find.text('91'), findsOneWidget);
    expect(find.text('Sign in'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });
  test('A cloud edit persists the pending flag until acknowledged', () {
    final room = Room({});
    final save = CloudSave(room, 'example');
    room.onEdit = save.queue;
    room.save();
    expect(save.dirty, true);
    save.close();
    expect(
      CloudSave(Room(jsonDecode(jsonEncode(room.data))), 'example').dirty,
      true,
    );
  });

  testWidgets(
    'Import reads a verified local snapshot without copying private sync metadata',
    (tester) async {
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(Room.bridge, (call) async {
        expect(call.method, 'copyLocal');
        expect(call.arguments['name'], 'localstudent');
        return jsonEncode({
          'coins': 47,
          'who': 2,
          '_revision': 300,
          '_username': 'old',
          'diary': [],
        });
      });
      addTearDown(() => messenger.setMockMethodCallHandler(Room.bridge, null));
      final save = CloudSave(Room({}), 'example');
      final copy = await save.prepareImport('localstudent', 'example password');
      expect(copy['coins'], 47);
      expect(copy.containsKey('_username'), false);
      expect(copy.containsKey('_revision'), false);
      expect(save.data, isEmpty);
    },
  );
}
