part of 'main.dart';

extension Play on Screen {
  List<Widget> shop() => [
    stage(155),
    choices(
      ['Outfits', 'Room decor', 'Environments', 'Haircuts'],
      shopTab,
      (i) => updateView(() => shopTab = i),
    ),
    gap,
    tiles([for (int i = shopTab * 3; i < shopTab * 3 + 3; i++) product(i)]),
  ];
  Widget product(int i) {
    final item = goods[i];
    final key = ['outfit', 'room', 'environment', 'hair'][shopTab];
    final active = r.pet[key] == i, owned = r.owned.contains(i);
    final canBuy = owned || r.coins >= item.$2 && r.level >= item.$3;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AspectRatio(
          aspectRatio: 1,
          child: Container(
            padding: const EdgeInsets.all(5),
            decoration: BoxDecoration(
              color: active ? const Color(0xff70a186) : Colors.white,
              borderRadius: BorderRadius.circular(26),
            ),
            child: Sprite(
              r.who,
              'idle',
              outfit: shopTab == 0 ? i : r.pet['outfit'],
              room: shopTab == 1 ? i : r.pet['room'],
              environment: shopTab == 2 ? i : r.pet['environment'],
              hair: shopTab == 3 ? i : r.pet['hair'],
            ),
          ),
        ),
        const SizedBox(height: 6),
        title(item.$1, 16),
        Text(owned ? 'Owned' : '${item.$2} coins  ·  Lv. ${item.$3}'),
        FilledButton.tonal(
          onPressed: canBuy ? () => r.purchase(i) : null,
          child: Text(
            active
                ? 'Remove'
                : owned
                ? 'Equip'
                : r.level < item.$3
                ? 'Locked'
                : 'Buy',
          ),
        ),
      ],
    );
  }

  List<Widget> games() => [
    stage(135),
    const Text(
      'Clear levels in order. Each first win earns coins once. Replay any completed level for practice.',
    ),
    gap,
    for (int game = 0; game < 2; game++)
      panel([
        title(game == 0 ? 'Number trail' : 'Memory stars'),
        Text('${r.cleared(game)} of 10 cleared'),
        gap,
        LinearProgressIndicator(value: r.cleared(game) / 10),
        gap,
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (int n = 1; n <= 10; n++)
              SizedBox(
                width: 58,
                height: 52,
                child: FilledButton.tonal(
                  style: FilledButton.styleFrom(
                    padding: EdgeInsets.zero,
                    backgroundColor: n <= r.cleared(game)
                        ? pastels[1]
                        : pastels[2],
                  ),
                  onPressed: n > r.cleared(game) + 1
                      ? null
                      : () => playLevel(game, n),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('$n'),
                      if (n > r.cleared(game) + 1)
                        const Icon(Icons.lock_outline, size: 14)
                      else if (n <= r.cleared(game))
                        const Icon(Icons.done, size: 14)
                      else
                        Text('+${n + 2}'),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ]),
  ];
  Future<void> playLevel(int game, int level) async {
    final won = await showDialog<bool>(
      context: context,
      builder: (_) => Challenge(game, level),
    );
    if (won != true || !mounted) return;
    final gain = r.win(game, level);
    message(
      gain > 0
          ? 'Level $level cleared! +$gain coins'
          : 'Practice complete • Reward already earned',
    );
  }
}

class Challenge extends StatefulWidget {
  final int game, level;
  const Challenge(this.game, this.level, {super.key});
  @override
  State<Challenge> createState() => _ChallengeState();
}

class _ChallengeState extends State<Challenge> {
  final random = Random();
  static const symbols = ['★', '♥', '◆', '●', '▲', '☀'];
  int round = 0, index = 0, answer = 0;
  bool hidden = false, failed = false, finished = false;
  List<int> options = [];
  String question = '';
  Timer? hide;
  int get level => widget.level;
  int get rounds => widget.game == 0 ? 3 + level ~/ 3 : 2;
  @override
  void initState() {
    super.initState();
    generate();
  }

  @override
  void dispose() {
    hide?.cancel();
    super.dispose();
  }

  void generate() {
    index = 0;
    hidden = false;
    if (widget.game == 1) {
      options = List.generate(
        3 + level - 1,
        (_) => random.nextInt(min(6, 3 + level ~/ 2)),
      );
      hide = Timer(Duration(milliseconds: max(2400, 5100 - level * 240)), () {
        if (mounted) setState(() => hidden = true);
      });
      return;
    }
    final a = 2 + random.nextInt(5 * level),
        b = 2 + random.nextInt(5 + level),
        c = 2 + random.nextInt(4 * level);
    if (level <= 2) {
      question = '$a + $b';
      answer = a + b;
    } else if (level <= 4) {
      question = '${a + b} − $b';
      answer = a;
    } else if (level <= 6) {
      question = '$a × $b';
      answer = a * b;
    } else if (level <= 8) {
      question = '$a × $b + $c';
      answer = a * b + c;
    } else {
      question = '($a + $b) × $c';
      answer = (a + b) * c;
    }
    final choices = {answer};
    while (choices.length < 4) {
      choices.add((answer + random.nextInt(17) - 8).abs());
    }
    options = choices.toList()..shuffle(random);
  }

  void select(int value) {
    if (finished || failed) return;
    if (value != (widget.game == 0 ? answer : options[index])) {
      setState(() => failed = true);
      return;
    }
    if (widget.game == 1 && ++index < options.length) {
      setState(() {});
      return;
    }
    if (++round >= rounds) {
      finished = true;
      Navigator.pop(context, true);
      return;
    }
    setState(generate);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    scrollable: true,
    title: Text('Level $level  ·  ${round + 1}/$rounds'),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (failed)
          const Text('Almost! Try the level again from the beginning.')
        else if (widget.game == 0) ...[
          title(question, 24),
          gap,
          Wrap(
            spacing: 6,
            children: [
              for (final n in options)
                FilledButton.tonal(
                  onPressed: () => select(n),
                  child: Text('$n'),
                ),
            ],
          ),
        ] else if (!hidden) ...[
          const Text('Remember the order'),
          gap,
          title(options.map((i) => symbols[i]).join(' '), 25),
        ] else ...[
          Text('Repeat the sequence • $index/${options.length}'),
          gap,
          Wrap(
            spacing: 6,
            children: [
              for (int i = 0; i < min(6, 3 + level ~/ 2); i++)
                FilledButton.tonal(
                  onPressed: () => select(i),
                  child: Text(symbols[i], style: const TextStyle(fontSize: 20)),
                ),
            ],
          ),
        ],
      ],
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context, false),
        child: const Text('Close'),
      ),
    ],
  );
}
