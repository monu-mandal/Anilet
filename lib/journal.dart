part of 'main.dart';

extension Journal on Screen {
  DateTime endOf(dynamic e) => DateTime.fromMillisecondsSinceEpoch(e['end']);
  List get todayLogs =>
      r.logs.where((e) => day(endOf(e)) == day(DateTime.now())).toList();
  Widget menu() => Drawer(
    backgroundColor: const Color(0xfffaf7f0),
    child: SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(18),
        children: [
          panel([
            const Icon(Icons.mark_email_read_outlined, size: 38, color: ink),
            gap,
            Center(child: title('Animelet', 26)),
            Center(child: Text('${cast[r.who].$1} • Bond level ${r.level}')),
          ], color: pastels[4]),
          for (final item in <(String, IconData, VoidCallback)>[
            ('Today', Icons.home_outlined, () => navigate(0)),
            ('Calendar', Icons.calendar_month_outlined, calendar),
            ('Study', Icons.menu_book_outlined, () => navigate(1)),
            ('To-do', Icons.check_circle_outline, () => navigate(1, 2)),
            (
              'Journal',
              Icons.auto_stories_outlined,
              () {
                journalTab = 2;
                navigate(2);
              },
            ),
            ('Shop', Icons.shopping_bag_outlined, () => navigate(3)),
            ('Games', Icons.extension_outlined, () => navigate(4)),
            ('Profile', Icons.person_outline, profile),
          ])
            ListTile(
              leading: Icon(item.$2, color: ink),
              title: title(item.$1, 17),
              onTap: () {
                Navigator.pop(context);
                item.$3();
              },
            ),
          const Divider(),
          alerts(),
          if (widget.cloud != null)
            ListTile(
              leading: const Icon(Icons.cloud_sync_outlined),
              title: Text(
                widget.cloud!.problem ??
                    (widget.cloud!.dirty ? 'Sync pending' : 'Saved to cloud'),
              ),
              subtitle: const Text('Tap to retry pending uploads'),
              onTap: () => widget.cloud!.flush(),
            ),
          if (r.account != null)
            ListTile(
              leading: const Icon(Icons.logout),
              title: const Text('Sign out'),
              subtitle: Text(
                widget.cloud != null
                    ? '@${r.data['_username']}'
                    : r.account!.startsWith('@guest-')
                    ? 'Device guest'
                    : '${r.account} • local',
              ),
              onTap: () async {
                Navigator.pop(context);
                if (widget.cloud != null) {
                  if (backend.auth.currentUser?.isAnonymous == true) {
                    final yes = await showDialog<bool>(
                      context: context,
                      builder: (ctx) => AlertDialog(
                        title: const Text('Leave guest profile?'),
                        content: const Text(
                          'You won’t be able to sign back into this guest account.',
                        ),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(ctx),
                            child: const Text('Cancel'),
                          ),
                          TextButton(
                            onPressed: () => Navigator.pop(ctx, true),
                            child: const Text('Sign out'),
                          ),
                        ],
                      ),
                    );
                    if (yes != true) return;
                  }
                  try {
                    await widget.cloud!.flush().timeout(
                      const Duration(seconds: 10),
                    );
                    if (widget.cloud!.dirty) {
                      if (!mounted) return;
                      final leave = await showDialog<bool>(
                        context: context,
                        builder: (ctx) => AlertDialog(
                          title: const Text('Changes still on this device'),
                          content: const Text(
                            'The last upload did not finish. Leaving keeps the unsynced copy on this device only.',
                          ),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.pop(ctx),
                              child: const Text('Stay'),
                            ),
                            TextButton(
                              onPressed: () => Navigator.pop(ctx, true),
                              child: const Text('Sign out anyway'),
                            ),
                          ],
                        ),
                      );
                      if (leave != true) return;
                    }
                    await backend.auth.signOut(scope: SignOutScope.local);
                    widget.cloud!.close();
                  } catch (_) {
                    message('Could not complete sign-out. Please retry.');
                    return;
                  }
                }
                await Room.bridge.invokeMethod<void>('logout');
                if (mounted)
                  Navigator.of(context).pushAndRemoveUntil(
                    MaterialPageRoute(
                      builder: (_) => const Login(resume: false),
                    ),
                    (_) => false,
                  );
              },
            ),
        ],
      ),
    ),
  );
  void calendar() {
    var selected = DateTime.now();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => StatefulBuilder(
        builder: (_, update) {
          final entries = r.tasks.where(
            (t) =>
                t['due'] != null &&
                day(DateTime.fromMillisecondsSinceEpoch(t['due'])) ==
                    day(selected),
          );
          return SafeArea(
            child: SizedBox(
              height: MediaQuery.sizeOf(ctx).height * .78,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  title('Calendar'),
                  CalendarDatePicker(
                    initialDate: selected,
                    firstDate: DateTime(2000),
                    lastDate: DateTime(2200),
                    onDateChanged: (v) => update(() => selected = v),
                  ),
                  caption(
                    '${day(selected)} • ${duration(total(r.logs.where((e) => day(endOf(e)) == day(selected))))} studied',
                  ),
                  gap,
                  if (entries.isEmpty) const Text('No deadlines on this day.'),
                  for (final t in entries)
                    taskRow(t, refresh: () => update(() {})),
                  TextButton(
                    onPressed: () {
                      Navigator.pop(ctx);
                      navigate(1, 2);
                    },
                    child: const Text('Manage deadlines'),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget shortcut(
    IconData icon,
    String name,
    String detail,
    VoidCallback tap,
  ) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Material(
      color: Colors.white,
      shape: RoundedRectangleBorder(
        side: const BorderSide(color: Color(0xffe8e1d8)),
        borderRadius: BorderRadius.circular(20),
      ),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: const Color(0xfff3eee6),
          child: Icon(icon, color: ink),
        ),
        title: title(name, 17),
        subtitle: Text(detail, maxLines: 2, overflow: TextOverflow.ellipsis),
        onTap: tap,
        trailing: const Icon(Icons.chevron_right),
      ),
    ),
  );
  List<Widget> todayView() {
    final tasks = r.tasks.where((t) => t['done'] != true);
    final now = DateTime.now();
    return [
      Row(
        children: [
          Expanded(child: title('Today', 24)),
          Text(
            '${duration(total(todayLogs))} studied  ·  ${tasks.length} to do',
          ),
        ],
      ),
      gap,
      Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(26),
          boxShadow: const [
            BoxShadow(
              color: Color(0x0f654331),
              blurRadius: 14,
              offset: Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          children: [
            partnerHeading(),
            const SizedBox(height: 8),
            stage(155),
            ExpansionTile(
              tilePadding: EdgeInsets.zero,
              shape: const Border(),
              title: Text('Care  ·  Mood ${r.pet["mood"].round()}%'),
              children: [carePanel()],
            ),
          ],
        ),
      ),
      gap,
      shortcut(
        Icons.play_arrow_rounded,
        r.mode == 'ready' ? 'Start a session' : 'Return to timer',
        '${r.subject}  ·  ${r.focus} min focus',
        () => navigate(1),
      ),
      shortcut(
        Icons.done_rounded,
        'To-do',
        tasks.isEmpty
            ? 'Add a to-do'
            : tasks.first['course'] == null
            ? tasks.first['title']
            : '${tasks.first['course']} • ${tasks.first['title']}',
        () => navigate(1, 2),
      ),
      gap,
      Row(
        children: [
          Expanded(child: caption('Your courses')),
          Text('${subjects.length}'),
        ],
      ),
      gap,
      tiles([
        for (final name in subjects.keys) courseTile(name),
        OutlinedButton(
          style: OutlinedButton.styleFrom(
            minimumSize: const Size(0, 155),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(22),
            ),
            side: const BorderSide(color: Color(0xffd9cbbf)),
          ),
          onPressed: addCourse,
          child: const Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.add_circle_outline, size: 30),
              SizedBox(height: 6),
              Text('Add course'),
            ],
          ),
        ),
        if (subjects.isEmpty)
          Container(
            height: 155,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: pastels[2],
              borderRadius: BorderRadius.circular(22),
            ),
            child: Center(
              child: Text(
                'Pick a partner for each course and track your goals.',
                style: const TextStyle(color: ink),
              ),
            ),
          ),
      ]),
      gap,
      Row(
        children: [
          Expanded(child: caption('My board')),
          IconButton(
            tooltip: 'Pin a note',
            icon: const Icon(Icons.add_circle_outline),
            onPressed: pin,
          ),
        ],
      ),
      choices(
        ['Large', 'Medium', 'Small'],
        boardSize,
        (i) => updateView(() => boardSize = i),
      ),
      gap,
      board(),
      gap,
      FilledButton.tonalIcon(
        onPressed: () => addTask(onBoard: true),
        icon: const Icon(Icons.playlist_add),
        label: const Text('Add to board & to-do list'),
      ),
      gap,
      Center(child: Text('Updated ${day(now)}')),
    ];
  }

  List get pins => r.boardPins(boardSize);
  void placePin(String value, [int? task]) {
    pins.add({
      'text': value,
      'task': task,
      'x': pins.length % 2 * .85,
      'y': pins.length % 3 * .4,
    });
  }

  dynamic linked(dynamic pin) => r.tasks
      .where((t) => pin['task'] != null && t['id'] == pin['task'])
      .firstOrNull;
  Future<void> pin([int? i]) async {
    final value = await ask(
      'Pin a note',
      initial: i == null ? '' : pins[i]['text'],
    );
    if (value == null) return;
    if (i == null) {
      placePin(value);
    } else {
      pins[i]['text'] = value;
    }
    r.save();
  }

  // Relative positions keep the notes on the corkboard after rotation.
  Widget board() => Container(
    height: [320.0, 240.0, 164.0][boardSize],
    clipBehavior: Clip.antiAlias,
    decoration: BoxDecoration(
      color: const Color(0xffdfb991),
      borderRadius: BorderRadius.circular(22),
      border: Border.all(color: const Color(0xffab805e), width: 7),
    ),
    child: LayoutBuilder(
      builder: (_, box) {
        final w = max(1.0, box.maxWidth - 124),
            h = max(1.0, box.maxHeight - 102);
        return Stack(
          children: [
            if (pins.isEmpty)
              const Center(
                child: Text(
                  'Pin a note, then drag it here.',
                  style: TextStyle(color: ink),
                ),
              ),
            Positioned(
              bottom: 0,
              right: 4,
              child: SizedBox(
                width: 60,
                height: 60,
                child: CustomPaint(
                  painter: Studio(Sprite(r.who, 'happy'), 0, true),
                ),
              ),
            ),
            for (int i = 0; i < pins.length; i++)
              Positioned(
                left: pins[i]['x'] * w,
                top: pins[i]['y'] * h,
                width: 124,
                height: 102,
                child: GestureDetector(
                  onPanUpdate: (d) => updateView(() {
                    final p = pins[i];
                    p['x'] = (p['x'] + d.delta.dx / w).clamp(0.0, 1.0);
                    p['y'] = (p['y'] + d.delta.dy / h).clamp(0.0, 1.0);
                  }),
                  onPanEnd: (_) => r.save(),
                  onTap: () {
                    final task = linked(pins[i]);
                    if (task == null) {
                      pin(i);
                    } else {
                      task['done'] = !task['done'];
                      r.save();
                    }
                  },
                  child: Card(
                    color: pastels[i % 5],
                    child: Column(
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Icon(
                              linked(pins[i]) == null
                                  ? Icons.push_pin
                                  : linked(pins[i])['done']
                                  ? Icons.check_box
                                  : Icons.check_box_outline_blank,
                              size: 16,
                            ),
                            IconButton(
                              tooltip: 'Unpin',
                              visualDensity: VisualDensity.compact,
                              onPressed: () {
                                pins.removeAt(i);
                                r.save();
                              },
                              icon: const Icon(Icons.close, size: 16),
                            ),
                          ],
                        ),
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 7),
                            child: Text(
                              pins[i]['text'],
                              style: TextStyle(
                                decoration: linked(pins[i])?['done'] == true
                                    ? TextDecoration.lineThrough
                                    : null,
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    ),
  );
  List<Widget> journal() {
    final now = DateTime.now();
    final monday = date(now, 1 - now.weekday);
    final week = total(
      r.logs.where(
        (e) => !endOf(e).isBefore(monday) && endOf(e).isBefore(date(monday, 7)),
      ),
    );
    final int goal = r.data['weekly'] ?? 900;
    final minutes = total(r.logs);
    final count = r.logs.length;
    final days = r.logs.map((e) => day(endOf(e))).toSet().length;
    final cards = r.decks.fold<int>(
      0,
      (n, d) => n + (d['cards'] as List).length,
    );
    final badges = [
      ('First page', Icons.play_arrow, count > 0, 'Finish one session'),
      ('In rhythm', Icons.timer_outlined, count >= 5, 'Finish five sessions'),
      (
        'Golden hour',
        Icons.wb_sunny_outlined,
        minutes >= 60,
        'Study for an hour',
      ),
      ('Collector', Icons.style_outlined, cards >= 5, 'Make five cards'),
      (
        'Explorer',
        Icons.school_outlined,
        subjects.length >= 2,
        'Add two courses',
      ),
      (
        'Early bird',
        Icons.light_mode_outlined,
        r.logs.any((e) => endOf(e).hour < 9),
        'Finish before 9 am',
      ),
      (
        'Night owl',
        Icons.nights_stay_outlined,
        r.logs.any((e) => endOf(e).hour >= 21),
        'Finish after 9 pm',
      ),
      (
        'Regular',
        Icons.calendar_month,
        days >= 3,
        'Study on three different days',
      ),
      ('Bookworm', Icons.auto_stories, minutes >= 300, 'Study for five hours'),
    ];
    return [
      choices(
        ['Progress', 'Scrapbook', 'Diary'],
        journalTab,
        (i) => updateView(() => journalTab = i),
      ),
      gap,
      if (journalTab == 2)
        ...diary()
      else if (journalTab == 1)
        panel([
          title('Achievements'),
          Text(
            '${badges.where((b) => b.$3).length} of ${badges.length} earned • Tap a badge for its goal',
          ),
          gap,
          LayoutBuilder(
            builder: (_, box) => Wrap(
              runSpacing: 20,
              children: [
                for (int i = 0; i < badges.length; i++)
                  SizedBox(
                    width: box.maxWidth / (box.maxWidth < 265 ? 2 : 3),
                    child: InkWell(
                      onTap: () => message(badges[i].$4),
                      child: Column(
                        children: [
                          CircleAvatar(
                            radius: 31,
                            backgroundColor: badges[i].$3
                                ? pastels[i % 5]
                                : const Color(0xffeeeae5),
                            child: Icon(
                              badges[i].$3 ? badges[i].$2 : Icons.lock_outline,
                              color: ink,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(badges[i].$1, textAlign: TextAlign.center),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
          gap,
        ])
      else ...[
        panel([
          Row(
            children: [
              SizedBox.square(
                dimension: 76,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    SizedBox.expand(
                      child: CircularProgressIndicator(
                        value: min(1.0, week / goal),
                        strokeWidth: 8,
                        backgroundColor: const Color(0xfff3eee6),
                      ),
                    ),
                    Text('${(100 * week / goal).round()}%'),
                  ],
                ),
              ),
              const SizedBox(width: 20),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    caption('This week'),
                    title('${duration(week)} of ${duration(goal)}', 18),
                    TextButton(
                      onPressed: () => setGoal(r.data, 'weekly', goal),
                      child: const Text('Change goal'),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ]),
        ...stats(),
        panel([
          caption('All time'),
          gap,
          title('${duration(minutes)} • $count sessions'),
          Text('$days study days  ·  ${subjects.length} courses'),
        ]),
        panel([
          caption('Study history'),
          gap,
          if (count == 0)
            const Text('Your completed sessions will appear here.'),
          for (final e in r.logs.reversed)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: CircleAvatar(
                radius: 7,
                backgroundColor: pastels[subjects[e['subject']]?['color'] ?? 0],
              ),
              title: Text(e['subject']),
              subtitle: Text(endOf(e).toString().substring(0, 16)),
              trailing: title(duration(e['minutes']), 16),
            ),
        ]),
      ],
    ];
  }
}
