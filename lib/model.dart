import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

// Each character owns a separate relationship. Study history and coins belong
// to the player, so switching partners never hides a deck or resets a streak.
const cast = [
  (
    'Sakura',
    'Cheerful',
    'Tiny steps still count!',
    'Let’s race the clock!',
    'I saved you the first cherry of spring.',
    'We fill a picnic basket with notes from our favorite lessons.',
  ),
  (
    'Ren',
    'Tsundere',
    'I made extra tea. Obviously.',
    'Don’t make me study alone.',
    'Fine, I like our quiet mornings.',
    'Ren slides over a notebook. Every page has a tiny drawing of you.',
  ),
  (
    'Mio',
    'Calm',
    'Breathe. One page at a time.',
    'Let’s listen to the rain.',
    'The room feels warmer when you’re here.',
    'Mio opens the window. Together you name the stars above the library.',
  ),
  (
    'Yuzu',
    'Mischievous',
    'Guess who hid a snack in your book?',
    'Beat my score, genius!',
    'You found my secret study spot!',
    'A trail of paper foxes leads to a rooftop study fort built for two.',
  ),
];
const goods = [
  ('Rose cardigan', 20, 1),
  ('Mint sweater', 35, 2),
  ('Night sky jacket', 55, 3),
  ('Peach wallpaper', 15, 1),
  ('Garden window', 30, 1),
  ('Dusk lanterns', 50, 2),
  ('Sakura park', 30, 1),
  ('Ocean sunset', 45, 2),
  ('Starry ridge', 65, 3),
  ('Twin buns', 20, 1),
  ('Long bob', 30, 1),
  ('High ponytail', 45, 2),
];
String day(DateTime t) => t.toIso8601String().substring(0, 10);
DateTime date(DateTime t, [int offset = 0]) =>
    DateTime(t.year, t.month, t.day + offset);
typedef RowData = Map<String, dynamic>;

// SM-2 uses grades 0..5. A miss restarts the sequence, but keeps the
// adjusted ease. Calendar dates avoid 23/25 hour daylight-saving days.
void review(RowData card, int grade, DateTime now) {
  final int n = card['n'] ?? 0;
  final double ease = card['ease'] ?? 2.5;
  final interval = grade < 3 || n == 0
      ? 1
      : n == 1
      ? 6
      : ((card['days'] as int) * ease).round();
  final d = 5 - grade;
  card.addAll({
    'n': grade < 3 ? 0 : n + 1,
    'ease': max(1.3, ease + 0.1 - d * (0.08 + d * 0.02)),
    'days': interval,
    'due': day(date(now, interval)),
  });
}

class Room extends ChangeNotifier {
  static const bridge = MethodChannel('animelet/local');
  final RowData data;
  final bool native;
  final String? account;
  final int Function()? clock;
  Room(this.data, {this.native = false, this.account, this.clock});
  static Future<Room> signIn(
    String name,
    String password,
    bool register,
  ) async {
    final raw = await bridge.invokeMethod<String>('account', {
      'name': name,
      'password': password,
      'register': register,
    });
    final r = Room(jsonDecode(raw!), native: true, account: name);
    r.refresh();
    return r;
  }

  int get who => data['who'] ?? 0;
  bool get chosen => data.containsKey('who');
  RowData get pet => data['p$who'] ??= <String, dynamic>{
    'mood': 80,
    'energy': 85,
    'hunger': 15,
    'bond': 0,
    'last': now,
  };
  int get now => clock?.call() ?? DateTime.now().millisecondsSinceEpoch;
  int get coins => data['coins'] ?? 25;
  int get level => 1 + (pet['bond'] as num) ~/ 30;
  List get tasks => data['tasks'] ??= [];
  List get decks => data['decks'] ??= [];
  List get logs => data['logs'] ??= [];
  List get owned => data['owned'] ??= [];
  int get focus => data['focus'] ?? 25;
  int get rest => data['rest'] ?? 5;
  String get subject => data['subject'] ?? 'General';
  String get mode => data['mode'] ?? 'ready';
  int get left => mode == 'ready'
      ? focus * 60
      : max(0, ((data['end'] as int) - now + 999) ~/ 1000);
  String get countdown {
    final s = left;
    return '${(s ~/ 60).toString().padLeft(2, '0')}:${(s % 60).toString().padLeft(2, '0')}';
  }

  // A saved high-water mark makes a first-clear reward idempotent.
  int cleared(int game) => data['game$game'] ?? 0;
  int win(int game, int level) {
    if (level < 1 || level > 10 || level != cleared(game) + 1) return 0;
    data['game$game'] = level;
    final prize = level + 2;
    reward(prize);
    return prize;
  }

  bool awardPractice() {
    final today = day(DateTime.now());
    if (data['practiceDay'] == today) return false;
    data['practiceDay'] = today;
    reward(4);
    return true;
  }

  List boardPins(int size) => data[size == 0 ? 'pins' : 'pins$size'] ??= [];
  List get diary => data['diary'] ??= [];

  String action = '', line = '';
  int until = 0;
  String get pose => now < until
      ? action
      : mode == 'focus'
      ? 'study'
      : mode == 'break' || pet['energy'] < 10
      ? 'sleep'
      : pet['mood'] < 30
      ? 'sad'
      : 'idle';
  String get speech => now < until
      ? line
      : mode == 'focus'
      ? cast[who].$4
      : mode == 'break'
      ? 'Time to recharge…'
      : cast[who].$3;
  bool failed = false;
  // MethodChannel calls arrive in order. The native side serializes SQLite
  // writes on one worker. Animations and one-second ticks never write to disk.
  VoidCallback? onEdit;
  void signal() => notifyListeners();
  void save({bool localOnly = false}) {
    if (!localOnly) onEdit?.call();
    if (native) {
      bridge
          .invokeMethod<void>('save', {
            'name': account,
            'body': jsonEncode(data),
          })
          .catchError((Object e) {
            failed = true;
            notifyListeners();
          });
    }
    notifyListeners();
  }

  Future<bool> alerts(bool enable) async {
    if (!native) return false;
    final ok = await bridge.invokeMethod<bool>('alerts', enable) ?? false;
    data['alerts'] = ok;
    save();
    return ok;
  }

  void change(String key, num by) {
    pet[key] = ((pet[key] as num) + by).clamp(0, key == 'bond' ? 99999 : 100);
  }

  void react(String state, String text, {int seconds = 4}) {
    action = state;
    line = text;
    until = now + seconds * 1000;
    save();
  }

  void choose(int i) {
    if (mode != 'ready') return;
    data['who'] = i;
    until = 0;
    refresh();
    save();
  }

  // Store wall-clock deadlines, not a decrementing integer. Backgrounding
  // doesn't interrupt a session. A completed interval is credited exactly once.
  void refresh([int? stamp]) {
    if (!chosen) return;
    final t = stamp ?? now;
    final elapsed = max(0, t - (pet['last'] as int));
    bool dirty = false;
    if (elapsed >= 60000) {
      final hours = elapsed / 3600000;
      change('mood', -hours * 2);
      change('energy', -hours * 3);
      change('hunger', hours * 4);
      change('bond', -hours / 24);
      pet['last'] = t;
      dirty = true;
    }
    if (mode != 'ready' && t >= data['end']) {
      final int end = data['end'];
      if (mode == 'focus') {
        logs.add({'subject': subject, 'minutes': focus, 'end': end});
        data['coins'] = coins + focus;
        change('bond', focus);
        change('mood', 10);
        data['mode'] = 'break';
        data['end'] = end + rest * 60000;
        action = 'happy';
        line = 'We did it! +$focus coins';
        until = now + 5000;
      }
      if (mode == 'break' && t >= data['end']) {
        data['mode'] = 'ready';
        change('energy', 10);
      }
      dirty = true;
    }
    if (dirty)
      save();
    else {
      notifyListeners();
    }
  }

  void start() {
    if (mode != 'ready') return;
    data['mode'] = 'focus';
    data['end'] = now + focus * 60000;
    until = 0;
    save();
  }

  void stop() {
    refresh();
    final quit = mode == 'focus';
    data['mode'] = 'ready';
    if (quit) {
      change('mood', -8);
      react('sad', 'Let’s try again when you’re ready.');
    } else {
      until = 0;
      save();
    }
  }

  void reward(int amount) {
    data['coins'] = coins + amount;
    change('mood', 4);
    change('bond', 2);
    react('happy', 'Nice work! +$amount coins');
  }

  void care(int i) {
    final cost = [0, 3, 0, 8][i];
    if (coins < cost) {
      react('sad', 'Earn some coins in Games.');
      return;
    }
    data['coins'] = coins - cost;
    change('mood', i == 3 ? 15 : 4);
    change('bond', i == 3 ? 6 : 1);
    if (i == 1) change('hunger', -30);
    if (i == 2) change('energy', 25);
    react(
      ['happy', 'eat', 'sleep', 'happy'][i],
      [cast[who].$3, 'Delicious!', 'Just five more minutes…', cast[who].$4][i],
    );
  }

  void purchase(int i) {
    final item = goods[i];
    if (!owned.contains(i)) {
      if (coins < item.$2 || level < item.$3) return;
      data['coins'] = coins - item.$2;
      owned.add(i);
    }
    final key = ['outfit', 'room', 'environment', 'hair'][i ~/ 3];
    pet[key] = pet[key] == i ? null : i;
    save();
  }
}
