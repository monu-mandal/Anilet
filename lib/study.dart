part of 'main.dart';

extension Study on Screen {
  List<Widget> study() => [
    choices(
      ['Focus', 'Cards', 'Tasks'],
      studyTab,
      (i) => updateView(() => studyTab = i),
    ),
    gap,
    ...switch (studyTab) {
      0 => focus(),
      1 => cards(),
      _ => tasks(),
    },
  ];
  List<Widget> focus() {
    final ready = r.mode == 'ready';
    final seconds = ready ? r.focus * 60 : r.left;

    return [
      panel([
        Center(
          child: title(
            ready
                ? 'Ready to focus?'
                : r.mode == 'focus'
                ? 'Studying • ${r.subject}'
                : 'Rest your eyes',
            17,
          ),
        ),
        Center(child: FittedBox(child: title(r.countdown, 54))),
        gap,
        if (ready) ...[
          FilledButton(
            onPressed: () {
              r.start();
            },
            child: const Text('Start together'),
          ),
          gap,
          ListTile(
            leading: const Icon(Icons.bookmark_outline),
            title: Text(r.subject),
            trailing: const Icon(Icons.edit_outlined),
            onTap: () async {
              final v = await ask('Study subject', initial: r.subject);
              if (v != null) {
                r.data['subject'] = v;
                r.save();
              }
            },
          ),
          for (final entry in [
            ('focus', 'Focus', r.focus),
            ('rest', 'Break', r.rest),
          ])
            Row(
              children: [
                Expanded(child: Text(entry.$2)),
                IconButton(
                  onPressed: entry.$3 <= 1
                      ? null
                      : () {
                          r.data[entry.$1] = entry.$3 - 1;
                          r.save();
                        },
                  icon: const Icon(Icons.remove_circle_outline),
                ),
                Text('${entry.$3} min'),
                IconButton(
                  onPressed: entry.$3 >= 120
                      ? null
                      : () {
                          r.data[entry.$1] = entry.$3 + 1;
                          r.save();
                        },
                  icon: const Icon(Icons.add_circle_outline),
                ),
              ],
            ),
          gap,
        ] else ...[
          LinearProgressIndicator(
            value: (1 - seconds / ((r.mode == 'focus' ? r.focus : r.rest) * 60))
                .clamp(0, 1),
          ),
          gap,
          OutlinedButton(
            onPressed: () async {
              if (r.mode == 'break') {
                r.stop();
                return;
              }
              final end = r.data['end'];
              final yes = await showDialog<bool>(
                context: context,
                builder: (ctx) => AlertDialog(
                  title: const Text('End focus early?'),
                  content: const Text(
                    'This session won’t earn coins. Your companion will lose 8 mood points.',
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(ctx),
                      child: const Text('Keep studying'),
                    ),
                    TextButton(
                      onPressed: () => Navigator.pop(ctx, true),
                      child: const Text('End session'),
                    ),
                  ],
                ),
              );
              if (yes == true && end == r.data['end']) r.stop();
            },
            child: Text(r.mode == 'focus' ? 'End early' : 'Skip break'),
          ),
        ],
      ]),
      stage(170),
      const Text(
        'Finish a focus block to earn 1 coin and 1 bond point per minute. You can leave this screen safely.',
      ),
    ];
  }

  List<Widget> cards() {
    final today = day(DateTime.now());
    List due(dynamic deck) => (deck['cards'] as List)
        .where((c) => today.compareTo(c['due']) >= 0)
        .toList();
    if (deck == null)
      return [
        FilledButton.icon(
          onPressed: () async {
            final name = await ask('Deck name');
            if (name != null) {
              r.decks.add({'name': name, 'cards': []});
              deck = r.decks.length - 1;
              flipped = false;
              r.save();
            }
          },
          icon: const Icon(Icons.add),
          label: const Text('New deck'),
        ),
        gap,
        if (r.decks.isEmpty)
          panel([
            title('What are you learning?'),
            gap,
            const Text(
              'Create your first deck, then add questions and answers.',
            ),
          ]),
        for (int i = 0; i < r.decks.length; i++)
          panel([
            ListTile(
              title: Text(r.decks[i]['name']),
              subtitle: Text(
                '${due(r.decks[i]).length} due • ${r.decks[i]["cards"].length} total',
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => updateView(() {
                deck = i;
                flipped = false;
              }),
            ),
          ]),
      ];
    final d = r.decks[deck!], queue = due(d);
    return [
      Row(
        children: [
          IconButton(
            onPressed: () => updateView(() => deck = null),
            icon: const Icon(Icons.arrow_back),
          ),
          Expanded(child: title(d['name'])),
          TextButton(
            onPressed: () async {
              final q = await ask('Question');
              if (q == null || !mounted) return;
              final a = await ask('Answer');
              if (a == null) return;
              d['cards'].add({'q': q, 'a': a, 'due': today});
              r.save();
            },
            child: const Text('+ Card'),
          ),
        ],
      ),
      gap,
      if (queue.isEmpty)
        panel([
          title('All caught up'),
          gap,
          const Text('Add a card or return on the next review date.'),
        ])
      else
        panel([
          Text('${queue.length} due today'),
          gap,
          title(queue.first['q'], 24),
          gap,
          if (!flipped)
            FilledButton(
              onPressed: () => updateView(() => flipped = true),
              child: const Text('Reveal answer'),
            )
          else ...[
            const Divider(),
            gap,
            Text(queue.first['a'], style: const TextStyle(fontSize: 18)),
            gap,
            const Text('How well did you remember?'),
            Wrap(
              spacing: 6,
              children: [
                for (final grade in [
                  (1, 'Again'),
                  (3, 'Hard'),
                  (4, 'Good'),
                  (5, 'Easy'),
                ])
                  FilledButton.tonal(
                    onPressed: () {
                      review(queue.first, grade.$1, DateTime.now());
                      flipped = false;
                      if (grade.$1 >= 3) {
                        r.change('mood', 3);
                        r.react('happy', cast[r.who].$3);
                        message('Mood +3 • ${r.speech}');
                      } else {
                        r.save();
                      }
                    },
                    child: Text(grade.$2),
                  ),
              ],
            ),
          ],
        ]),
      for (final card in d['cards'])
        ListTile(
          title: Text(card['q']),
          subtitle: Text('Review ${card["due"]}'),
        ),
    ];
  }

  Future<void> addTask({
    String? subject,
    String kind = 'Task',
    bool onBoard = false,
    String initial = '',
  }) async {
    var name = initial;
    String? tag = subject;
    DateTime? deadline;
    String? error;
    final accepted = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, update) => AlertDialog(
          scrollable: true,
          title: Text('New ${kind.toLowerCase()}'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextFormField(
                initialValue: initial,
                autofocus: true,
                maxLength: 150,
                decoration: const InputDecoration(labelText: 'Title'),
                onChanged: (v) => name = v,
              ),
              if (subject == null)
                DropdownButtonFormField<String>(
                  value: tag ?? '',
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Course'),
                  items: [
                    const DropdownMenuItem(
                      value: '',
                      child: Text('General • no tag'),
                    ),
                    for (final n in subjects.keys)
                      DropdownMenuItem(
                        value: n,
                        child: Text(n, overflow: TextOverflow.ellipsis),
                      ),
                  ],
                  onChanged: (v) => update(() => tag = v == '' ? null : v),
                ),
              gap,
              OutlinedButton.icon(
                icon: const Icon(Icons.event_outlined),
                label: Text(
                  deadline == null
                      ? 'Add deadline'
                      : deadline.toString().substring(0, 16),
                ),
                onPressed: () async {
                  final now = DateTime.now();
                  final selected = await showDatePicker(
                    context: ctx,
                    firstDate: date(now),
                    lastDate: date(now, 3650),
                    initialDate: deadline ?? now,
                  );
                  if (selected == null || !ctx.mounted) return;
                  final time = await showTimePicker(
                    context: ctx,
                    initialTime: TimeOfDay.fromDateTime(
                      deadline ?? now.add(const Duration(hours: 1)),
                    ),
                  );
                  if (time != null && ctx.mounted)
                    update(
                      () => deadline = DateTime(
                        selected.year,
                        selected.month,
                        selected.day,
                        time.hour,
                        time.minute,
                      ),
                    );
                },
              ),
              if (deadline != null)
                TextButton(
                  onPressed: () => update(() => deadline = null),
                  child: const Text('Remove deadline'),
                ),
              if (error != null)
                Text(error!, style: const TextStyle(color: Colors.red)),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                if (name.trim().isEmpty) {
                  update(() => error = 'Enter a task title.');
                  return;
                }
                if (deadline != null && !deadline!.isAfter(DateTime.now())) {
                  update(() => error = 'Choose a future time.');
                  return;
                }
                Navigator.pop(ctx, true);
              },
              child: const Text('Add task'),
            ),
          ],
        ),
      ),
    );
    if (accepted != true || !mounted) return;
    final id = DateTime.now().microsecondsSinceEpoch;
    r.tasks.add({
      'id': id,
      'title': name.trim(),
      'course': tag,
      'kind': kind,
      'done': false,
      'due': deadline?.millisecondsSinceEpoch,
    });
    r.tasks.sort(
      (a, b) => (a['due'] ?? 8640000000000000).compareTo(
        b['due'] ?? 8640000000000000,
      ),
    );
    if (onBoard) placePin(name.trim(), id);
    r.save();
  }

  Widget taskRow(dynamic t, {bool removable = false, VoidCallback? refresh}) {
    final bool done = t['done'];
    return CheckboxListTile(
      contentPadding: EdgeInsets.zero,
      controlAffinity: ListTileControlAffinity.leading,
      value: done,
      onChanged: (v) {
        t['done'] = v;
        r.save();
        refresh?.call();
      },
      title: Text(
        t['title'],
        style: TextStyle(
          decoration: done ? TextDecoration.lineThrough : TextDecoration.none,
          color: done ? Colors.grey : ink,
        ),
      ),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (t['course'] != null)
            Container(
              margin: const EdgeInsets.only(top: 4),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: pastels[subjects[t['course']]?['color'] ?? 0],
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                t['kind'] == 'Task'
                    ? t['course']
                    : '${t['course']} • ${t['kind']}',
                style: const TextStyle(fontSize: 12, color: ink),
              ),
            ),
          if (t['due'] != null)
            Text(
              DateTime.fromMillisecondsSinceEpoch(
                t['due'],
              ).toString().substring(0, 16),
              style: TextStyle(
                color: !done && t['due'] < r.now ? Colors.red : null,
              ),
            ),
        ],
      ),
      secondary: removable
          ? IconButton(
              tooltip: 'Delete task',
              icon: const Icon(Icons.delete_outline),
              onPressed: () {
                r.tasks.remove(t);
                if (t['id'] != null) {
                  for (int i = 0; i < 3; i++) {
                    r.boardPins(i).removeWhere((p) => p['task'] == t['id']);
                  }
                }
                r.save();
              },
            )
          : null,
    );
  }

  List<Widget> taskGroups(Iterable items, {bool removable = false}) => [
    for (final finished in [false, true]) ...[
      gap,
      caption(finished ? 'Finished tasks' : 'To-do'),
      if (!items.any((t) => t['done'] == finished))
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Text(
            finished ? 'No finished tasks yet.' : 'Nothing left to do.',
          ),
        ),
      for (final t in items.where((t) => t['done'] == finished))
        taskRow(t, removable: removable),
    ],
  ];
  Widget alerts() => SwitchListTile(
    value: r.data['alerts'] == true,
    title: const Text('Local reminders'),
    subtitle: const Text('Deadlines, timer and daily companion check-in'),
    onChanged: (on) async {
      if (!await r.alerts(on) && on)
        message('Allow notifications in Android settings.');
    },
  );
  List<Widget> tasks() => [
    FilledButton.icon(
      onPressed: addTask,
      icon: const Icon(Icons.add_task),
      label: const Text('Add a to-do'),
    ),
    alerts(),
    panel(taskGroups(r.tasks, removable: true)),
  ];
  // A session belongs to the local calendar date on which focus finished.
  List<Widget> stats() {
    final now = DateTime.now();
    final days = [
      for (int i = 0; i < 7; i++) date(now, 1 - now.weekday + i - 7 * weeksAgo),
    ];
    final totals = <String, int>{}, subjects = <String, int>{};
    int sum = 0;
    for (final log in r.logs) {
      final key = day(DateTime.fromMillisecondsSinceEpoch(log['end']));
      final int minutes = log['minutes'];
      final String topic = log['subject'];
      totals[key] = (totals[key] ?? 0) + minutes;
      if (days.any((d) => day(d) == key)) {
        sum += minutes;
        subjects[topic] = (subjects[topic] ?? 0) + minutes;
      }
    }
    int streak = 0;
    for (
      int i = totals.containsKey(day(now)) ? 0 : 1;
      totals.containsKey(day(date(now, -i)));
      i++
    ) {
      streak++;
    }
    int minutes(DateTime d) => totals[day(d)] ?? 0;
    final peak = days.map(minutes).fold(1, max);
    return [
      panel([
        title('${sum ~/ 60}h ${sum % 60}m', 34),
        Text('Current streak • $streak days'),
        Row(
          children: [
            IconButton(
              onPressed: () => updateView(() => weeksAgo++),
              icon: const Icon(Icons.chevron_left),
            ),
            Expanded(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text('${day(days.first)} – ${day(days.last)}'),
              ),
            ),
            IconButton(
              onPressed: weeksAgo == 0
                  ? null
                  : () => updateView(() => weeksAgo--),
              icon: const Icon(Icons.chevron_right),
            ),
          ],
        ),
      ], color: const Color(0xfff5e3db)),
      panel([
        title('Minutes of focus'),
        gap,
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            for (final d in days)
              Expanded(
                child: Column(
                  children: [
                    FittedBox(child: Text('${minutes(d)}')),
                    Container(
                      height: 1 + 110 * minutes(d) / peak,
                      width: 22,
                      decoration: BoxDecoration(
                        color: day(d) == day(now)
                            ? colors[0]
                            : const Color(0xff95b59a),
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    Text(['M', 'T', 'W', 'T', 'F', 'S', 'S'][d.weekday - 1]),
                  ],
                ),
              ),
          ],
        ),
      ]),
      panel([
        title('By subject'),
        gap,
        if (sum == 0)
          const Text('Your first completed focus session will appear here.'),
        for (final e in subjects.entries) ...[
          Text('${e.key} • ${e.value} min'),
          LinearProgressIndicator(
            value: e.value / sum,
            color: colors[2],
            minHeight: 10,
            borderRadius: BorderRadius.circular(8),
          ),
          gap,
        ],
      ]),
    ];
  }
}
