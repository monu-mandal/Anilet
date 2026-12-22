part of 'main.dart';

const pastels = [
  Color(0xffe8dcf3),
  Color(0xffd9ead8),
  Color(0xfffaedc6),
  Color(0xffcfe4f1),
  Color(0xfff8dadd),
];
String duration(int m) => m < 60 ? '${m}m' : '${m ~/ 60}h ${m % 60}m';
Widget caption(String s) => Text(
  s.toUpperCase(),
  style: const TextStyle(
    fontSize: 12,
    letterSpacing: 1.3,
    fontWeight: FontWeight.bold,
    color: Color(0xff806e62),
  ),
);
Widget tiles(List<Widget> items) => LayoutBuilder(
  builder: (_, box) {
    final width = box.maxWidth < 275 ? box.maxWidth : (box.maxWidth - 12) / 2;
    return Wrap(
      spacing: 12,
      runSpacing: 12,
      children: [for (final tile in items) SizedBox(width: width, child: tile)],
    );
  },
);

// Names are shared with existing timer logs, including sessions from v1.
extension Courses on Screen {
  RowData get subjects => r.data['courses'] ??= <String, dynamic>{};
  int total(Iterable entries) =>
      entries.fold<int>(0, (n, e) => n + (e['minutes'] as int));
  List sessions(String name) =>
      r.logs.where((e) => e['subject'] == name).toList();
  Future<void> addCourse() async {
    final name = await ask('Course name');
    if (name == null || !mounted) return;
    if (subjects.keys.any((s) => s.toLowerCase() == name.toLowerCase())) {
      message('That course already exists.');
      return;
    }
    final partner = await showDialog<int>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('Choose a course partner'),
        children: [
          for (int i = 0; i < cast.length; i++)
            ListTile(
              leading: CircleAvatar(
                backgroundColor: pastels[i],
                child: Text(cast[i].$1[0]),
              ),
              title: Text(cast[i].$1),
              subtitle: Text(cast[i].$2),
              onTap: () => Navigator.pop(ctx, i),
            ),
        ],
      ),
    );
    if (partner == null || !mounted) return;
    subjects[name] = {
      'partner': partner,
      'color': subjects.length % pastels.length,
      'goal': 1200,
      'notes': [],
    };
    course = name;
    r.save();
  }

  Widget courseTile(String name) {
    final entry = subjects[name];
    final int id = entry['partner'];
    return Material(
      color: pastels[entry['color']],
      borderRadius: BorderRadius.circular(22),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => updateView(() => course = name),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: Colors.white.withAlpha(221),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  name,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                    color: ink,
                  ),
                ),
              ),
              SizedBox(
                height: 82,
                width: double.infinity,
                child: CustomPaint(
                  painter: Studio(Sprite(id, 'idle'), .1, true),
                ),
              ),
              Text(
                '${cast[id].$1}  ·  ${duration(total(sessions(name)))}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ),
    );
  }

  void courseFocus(String name) {
    if (r.mode != 'ready') {
      message('Finish the current session first.');
      return;
    }
    r.data['subject'] = name;
    r.choose(subjects[name]['partner']);
    navigate(1);
  }

  int deckIndex(String name) => r.decks.indexWhere(
    (d) => d['course'] == name || (d['course'] == null && d['name'] == name),
  );
  void openCards(String name) {
    if (deckIndex(name) < 0)
      r.decks.add({'name': name, 'course': name, 'cards': []});
    navigate(1, 1);
    deck = deckIndex(name);
    r.save();
  }

  Future<void> setGoal(RowData target, String key, int current) async {
    final value = await ask('Goal in minutes', initial: '$current');
    if (value == null) return;
    final n = int.tryParse(value);
    if (n == null || n < 1 || n > 100000) {
      message('Enter a positive whole number up to 100000.');
      return;
    }
    target[key] = n;
    r.save();
  }

  List<Widget> courseView(String name) {
    final item = subjects[name] as RowData;
    final int partner = item['partner'], goal = item['goal'];
    final logs = sessions(name);
    final minutes = total(logs);
    final List cards = deckIndex(name) < 0
        ? []
        : r.decks[deckIndex(name)]['cards'];
    final List notes = item['notes'];
    return [
      Row(
        children: [
          Transform.rotate(
            angle: -.06,
            child: Material(
              elevation: 3,
              color: Colors.white,
              borderRadius: BorderRadius.circular(6),
              child: Padding(
                padding: const EdgeInsets.all(7),
                child: Column(
                  children: [
                    SizedBox(
                      width: 96,
                      height: 96,
                      child: Sprite(partner, 'idle'),
                    ),
                    Text(cast[partner].$1),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 18),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                caption('Course'),
                title(name, 24),
                Text('${logs.length} sessions • $minutes XP'),
              ],
            ),
          ),
        ],
      ),
      gap,
      panel([
        Row(
          children: [
            Expanded(child: title('Focus goal', 18)),
            IconButton(
              tooltip: 'Edit goal',
              onPressed: () => setGoal(item, 'goal', goal),
              icon: const Icon(Icons.edit_outlined),
            ),
          ],
        ),
        Text('${duration(minutes)} of ${duration(goal)}'),
        gap,
        LinearProgressIndicator(
          value: min(1.0, minutes / goal),
          minHeight: 9,
          color: const Color(0xff779b78),
          backgroundColor: Colors.white,
          borderRadius: BorderRadius.circular(8),
        ),
        gap,
        FilledButton.icon(
          onPressed: () => courseFocus(name),
          icon: const Icon(Icons.play_arrow),
          label: const Text('Set up session'),
        ),
      ], color: const Color(0xffeee9df)),
      tiles([
        for (final tool in [
          (
            'Flashcards',
            '${cards.length} cards',
            Icons.style_outlined,
            2,
            () => openCards(name),
          ),
          (
            'Notes',
            '${notes.length} saved',
            Icons.description_outlined,
            3,
            () => editNote(notes),
          ),
          (
            'Quiz',
            'Pick an answer',
            Icons.quiz_outlined,
            1,
            () => practice(cards, false),
          ),
          (
            'Matching',
            'Pair terms',
            Icons.grid_view_rounded,
            0,
            () => practice(cards, true),
          ),
        ])
          Material(
            color: pastels[tool.$4],
            borderRadius: BorderRadius.circular(22),
            child: InkWell(
              borderRadius: BorderRadius.circular(22),
              onTap: tool.$5,
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    CircleAvatar(
                      backgroundColor: Colors.white,
                      child: Icon(tool.$3, color: ink),
                    ),
                    gap,
                    title(tool.$1, 17),
                    Text(tool.$2),
                  ],
                ),
              ),
            ),
          ),
      ]),
      gap,
      if (notes.isNotEmpty)
        panel([
          caption('Course notes'),
          for (int i = 0; i < notes.length; i++)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(notes[i]),
              trailing: const Icon(Icons.edit_outlined),
              onTap: () => editNote(notes, i),
            ),
        ]),
      for (final kind in ['Assignment', 'Exam', 'Task'])
        panel([
          Row(
            children: [
              Expanded(child: caption('${kind}s')),
              TextButton(
                onPressed: () => addTask(subject: name, kind: kind),
                child: const Text('+ Add'),
              ),
            ],
          ),
          if (!r.tasks.any((t) => t['course'] == name && t['kind'] == kind))
            const Text('Nothing scheduled.'),
          for (final t in r.tasks.where(
            (t) => t['course'] == name && t['kind'] == kind,
          ))
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(t['title']),
              subtitle: Text(
                DateTime.fromMillisecondsSinceEpoch(
                  t['due'],
                ).toString().substring(0, 16),
              ),
              value: t['done'],
              onChanged: (v) {
                t['done'] = v;
                r.save();
              },
            ),
        ]),
    ];
  }

  Future<void> editNote(List notes, [int? index]) async {
    final text = await ask(
      'Course note',
      initial: index == null ? '' : notes[index],
    );
    if (text == null) return;
    if (index == null) {
      notes.add(text);
    } else {
      notes[index] = text;
    }
    r.save();
  }

  // Practice uses copies. Only self-graded reviews change the SM-2 schedule.
  void practice(List cards, bool match) {
    final seenQ = <String>{}, seenA = <String>{};
    final pool =
        cards.where((c) => seenQ.add(c['q']) && seenA.add(c['a'])).toList()
          ..shuffle();
    if (pool.length < 2) {
      message('Add two different questions and answers in Flashcards first.');
      return;
    }
    final rows = pool.take(4).toList();
    final answers = rows.toList()..shuffle();
    int step = 0;
    String hint = '';
    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (_, update) => AlertDialog(
          scrollable: true,
          title: Text(match ? 'Match the pairs' : 'Quick quiz'),
          content: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('${step + 1} / ${rows.length}'),
              gap,
              title(rows[step]['q']),
              gap,
              for (final option in answers)
                OutlinedButton(
                  onPressed: () {
                    if (option != rows[step]) {
                      update(() => hint = 'Try another answer.');
                      return;
                    }
                    if (step == rows.length - 1) {
                      Navigator.pop(ctx);
                      r.reward(4);
                      message('Round complete! +4 coins');
                      return;
                    }
                    update(() {
                      if (match) answers.remove(option);
                      step++;
                      hint = 'Correct!';
                    });
                  },
                  child: Text(option['a']),
                ),
              Text(hint),
            ],
          ),
        ),
      ),
    );
  }
}
