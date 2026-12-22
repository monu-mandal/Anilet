part of 'main.dart';

extension Companion on Screen {
  List<Widget> picker({BuildContext? sheet}) => [
    title('Choose your study partner'),
    gap,
    for (int i = 0; i < cast.length; i++)
      panel([
        InkWell(
          onTap: () {
            r.choose(i);
            if (sheet != null) Navigator.pop(sheet);
          },
          child: Row(
            children: [
              SizedBox(width: 92, height: 100, child: Sprite(i, 'idle')),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    title(cast[i].$1),
                    Text(cast[i].$2),
                    Text(cast[i].$3),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right),
            ],
          ),
        ),
      ]),
  ];
  List<Widget> home() {
    final person = cast[r.who];
    return [
      Row(
        children: [
          Expanded(child: title('${person.$1}  •  Lv. ${r.level}')),
          if (r.data['daily'] != day(DateTime.now()))
            FilledButton.tonalIcon(
              icon: const Icon(Icons.redeem),
              label: const Text('Daily +15'),
              onPressed: () {
                final today = day(DateTime.now());
                if (r.data['daily'] == today) return;
                r.data['daily'] = today;
                r.reward(15);
              },
            ),
        ],
      ),
      gap,
      stage(),
      panel([
        for (final pair in [
          ('Mood', 'mood'),
          ('Hunger', 'hunger'),
          ('Energy', 'energy'),
          ('Bond', 'bond'),
        ])
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              children: [
                SizedBox(width: 72, child: Text(pair.$1)),
                Expanded(
                  child: LinearProgressIndicator(
                    value: pair.$2 == 'bond'
                        ? (r.pet['bond'] % 30) / 30
                        : r.pet[pair.$2] / 100,
                    minHeight: 9,
                    borderRadius: BorderRadius.circular(8),
                    backgroundColor: const Color(0xfff3edf8),
                    color: switch (pair.$2) {
                      'mood' => colors[0],
                      'energy' => colors[2],
                      'hunger' => colors[3],
                      _ => const Color(0xffa086d3),
                    },
                  ),
                ),
                SizedBox(
                  width: 62,
                  child: Text(
                    pair.$2 == 'bond'
                        ? '${r.pet["bond"].floor() % 30}/30'
                        : '${r.pet[pair.$2].round()}%',
                    textAlign: TextAlign.end,
                  ),
                ),
              ],
            ),
          ),
        gap,
        Wrap(
          spacing: 6,
          runSpacing: 6,
          alignment: WrapAlignment.center,
          children: [
            for (final item in [
              (1, 'Feed · 3', Icons.ramen_dining),
              (2, 'Nap', Icons.bedtime_outlined),
              (3, 'Gift · 8', Icons.card_giftcard),
              (4, 'Chat', Icons.chat_bubble_outline),
            ])
              FilledButton.tonalIcon(
                onPressed: () => item.$1 == 4 ? chat() : r.care(item.$1),
                icon: Icon(item.$3, size: 18),
                label: Text(item.$2),
              ),
          ],
        ),
      ]),
      FilledButton.icon(
        onPressed: () => updateView(() => tab = 1),
        icon: const Icon(Icons.timer_outlined),
        label: Text(r.mode == 'ready' ? 'Study together' : 'Return to timer'),
      ),
      gap,
      const Center(
        child: Text('Tap your partner to pet them. Lower hunger is better.'),
      ),
    ];
  }

  void chat() {
    final p = cast[r.who];
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.all(18),
          children: [
            title('Talk to ${p.$1}'),
            gap,
            for (final option in [
              ('How are you?', p.$3),
              ('Let’s study!', p.$4),
              if (r.level >= 2) ('Tell me a secret', p.$5),
            ])
              ListTile(
                title: Text(option.$1),
                trailing: const Icon(Icons.chevron_right),
                onTap: () {
                  Navigator.pop(ctx);
                  r.change('bond', 1);
                  r.change('mood', 3);
                  r.react('happy', option.$2, seconds: 7);
                },
              ),
            if (r.level < 2)
              const ListTile(
                leading: Icon(Icons.lock_outline),
                title: Text('Secret • Bond level 2'),
              ),
          ],
        ),
      ),
    );
  }

  void profile() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => FractionallySizedBox(
        heightFactor: .84,
        child: SafeArea(
          child: ListenableBuilder(
            listenable: r,
            builder: (_, child) {
              final p = cast[r.who];
              return ListView(
                padding: const EdgeInsets.all(18),
                children: [
                  title('${p.$1} • ${p.$2}'),
                  Text(
                    'Bond level ${r.level} • ${r.pet["bond"].floor()} points',
                  ),
                  gap,
                  alerts(),
                  for (final row in [(1, p.$3), (2, p.$5)])
                    ListTile(
                      leading: Icon(
                        r.level >= row.$1
                            ? Icons.volume_up_outlined
                            : Icons.lock_outline,
                      ),
                      title: Text(
                        r.level >= row.$1 ? row.$2 : 'Voice • Level ${row.$1}',
                      ),
                      onTap: r.level < row.$1
                          ? null
                          : () async {
                              final ok = await Room.bridge.invokeMethod<bool>(
                                'speak',
                                row.$2,
                              );
                              if (ok != true && ctx.mounted)
                                showDialog(
                                  context: ctx,
                                  builder: (_) => const AlertDialog(
                                    content: Text(
                                      'Install an offline English voice in Android text-to-speech settings.',
                                    ),
                                  ),
                                );
                            },
                    ),
                  if (r.level >= 3)
                    panel([
                      title('Our secret place'),
                      gap,
                      SizedBox(
                        height: 170,
                        child: Sprite(r.who, 'happy', room: 5),
                      ),
                      gap,
                      Text(p.$6),
                    ])
                  else
                    const ListTile(
                      leading: Icon(Icons.lock_outline),
                      title: Text('Story scene • Level 3'),
                    ),
                  gap,
                  if (r.mode == 'ready')
                    ...picker(sheet: ctx)
                  else
                    const Text('Finish your timer before switching partners.'),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  List<Widget> shop() => [
    stage(155),
    for (int i = 0; i < goods.length; i++) ...[
      if (i == 0 || i == 3) ...[title(i == 0 ? 'Outfits' : 'Room decor'), gap],
      panel([
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: Icon(
            i < 3 ? Icons.checkroom : Icons.wallpaper,
            color: colors[i % 4],
          ),
          title: Text(goods[i].$1),
          subtitle: Text('Level ${goods[i].$3}'),
          trailing: FilledButton.tonal(
            onPressed:
                !r.owned.contains(i) &&
                    (r.level < goods[i].$3 || r.coins < goods[i].$2)
                ? null
                : () => r.purchase(i),
            child: Text(
              r.owned.contains(i)
                  ? r.pet[i < 3 ? 'outfit' : 'room'] == i
                        ? 'Remove'
                        : 'Use'
                  : '${goods[i].$2} coins',
            ),
          ),
        ),
      ]),
    ],
  ];
  List<Widget> games() => [
    stage(170),
    for (final item in [
      (true, 'Quick sums', 'Pick the right answer. Win 3 coins.'),
      (false, 'Memory stars', 'Remember three symbols in order. Win 5 coins.'),
    ])
      panel([
        title(item.$2),
        gap,
        Text(item.$3),
        gap,
        FilledButton(onPressed: () => play(item.$1), child: const Text('Play')),
      ]),
  ];
  // Dialog state is temporary. Only a win writes progress into Room.
  void play(bool math) {
    final random = Random();
    final a = random.nextInt(20) + 2, b = random.nextInt(20) + 2;
    final answers = [a + b, a + b - 2, a + b + 3]..shuffle();
    const symbols = ['★', '♥', '◆', '●'];
    final sequence = List.generate(3, (_) => random.nextInt(4));
    bool hidden = false;
    int index = 0;
    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (_, update) {
          void finish(bool win) {
            Navigator.pop(ctx);
            if (win) {
              r.reward(math ? 3 : 5);
            } else {
              r.react('idle', 'So close! Try again.');
            }
          }

          return AlertDialog(
            title: Text(
              math
                  ? '$a + $b = ?'
                  : hidden
                  ? 'Tap in order • $index/3'
                  : 'Remember these',
            ),
            content: Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                if (math)
                  for (final n in answers)
                    FilledButton.tonal(
                      onPressed: () => finish(n == a + b),
                      child: Text('$n'),
                    ),
                if (!math && !hidden) ...[
                  title(sequence.map((i) => symbols[i]).join('   '), 29),
                  FilledButton(
                    onPressed: () => update(() => hidden = true),
                    child: const Text('Hide symbols'),
                  ),
                ],
                if (!math && hidden)
                  for (int i = 0; i < 4; i++)
                    FilledButton.tonal(
                      onPressed: () {
                        if (sequence[index] != i) {
                          finish(false);
                        } else if (index == 2) {
                          finish(true);
                        } else {
                          update(() => index++);
                        }
                      },
                      child: Text(
                        symbols[i],
                        style: const TextStyle(fontSize: 24),
                      ),
                    ),
              ],
            ),
          );
        },
      ),
    );
  }
}
