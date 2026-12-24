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
  Widget partnerHeading() {
    final person = cast[r.who];
    return Row(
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
    );
  }

  Widget carePanel() => panel([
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
    const Text('Tap the portrait to pet your partner. Lower hunger is better.'),
  ]);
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

  void companionDetails() {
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
}
