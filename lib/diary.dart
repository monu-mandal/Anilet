part of 'main.dart';

extension Diary on Screen {
  List<Widget> diary() {
    final pages = r.diary;
    final i = diaryPage >= pages.length ? -1 : diaryPage;
    final dynamic entry = i < 0 ? null : pages[i];
    void turn(int page) => updateView(() => diaryPage = page);
    final heading = (entry?['heading'] ?? '').toString();
    final paper = entry?['paper'] as int? ?? 0;
    return [
      if (i < 0)
        InkWell(
          onTap: () => pages.isEmpty ? writeEntry() : turn(0),
          child: stationery(
            5,
            AspectRatio(
              aspectRatio: .79,
              child: Center(
                child: Transform.rotate(
                  angle: -.04,
                  child: Container(
                    margin: const EdgeInsets.symmetric(horizontal: 38),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 16,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xfffffaf0),
                      border: Border.all(
                        color: const Color(0xffcbbda6),
                        width: 3,
                      ),
                      boxShadow: const [
                        BoxShadow(blurRadius: 5, color: Colors.black26),
                      ],
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text(
                          'My journal',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontFamily: 'serif',
                            fontStyle: FontStyle.italic,
                            fontSize: 30,
                            color: ink,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          '${pages.length} ${pages.length == 1 ? 'memory' : 'memories'}',
                        ),
                        gap,
                        scrapLabel(pages.isEmpty ? 'BEGIN' : 'OPEN BOOK'),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            cover: true,
          ),
        )
      else ...[
        Row(
          children: [
            IconButton(
              tooltip: 'Book cover',
              onPressed: () => turn(-1),
              icon: const Icon(Icons.menu_book),
            ),
            Expanded(
              child: Center(child: Text('Page ${i + 1} of ${pages.length}')),
            ),
            IconButton(
              tooltip: 'Edit entry',
              onPressed: () => writeEntry(entry),
              icon: const Icon(Icons.edit_outlined),
            ),
            IconButton(
              tooltip: 'Delete entry',
              onPressed: () async {
                final yes = await showDialog<bool>(
                  context: context,
                  builder: (ctx) => AlertDialog(
                    title: const Text('Delete this entry?'),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(ctx),
                        child: const Text('Cancel'),
                      ),
                      TextButton(
                        onPressed: () => Navigator.pop(ctx, true),
                        child: const Text('Delete'),
                      ),
                    ],
                  ),
                );
                if (yes == true && mounted) {
                  pages.remove(entry);
                  turn(min(i, pages.length - 1));
                  r.save();
                  await discard(entry['photos'] ?? []);
                }
              },
              icon: const Icon(Icons.delete_outline),
            ),
          ],
        ),
        GestureDetector(
          onHorizontalDragEnd: (end) {
            final speed = end.primaryVelocity ?? 0;
            if (speed > 100) turn(i - 1);
            if (speed < -100 && i + 1 < pages.length) turn(i + 1);
          },
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 230),
            child: KeyedSubtree(
              key: ValueKey(i),
              child: stationery(
                paper,
                Container(
                  constraints: const BoxConstraints(minHeight: 398),
                  padding: const EdgeInsets.fromLTRB(33, 28, 25, 55),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Align(
                        alignment: Alignment.centerLeft,
                        child: scrapLabel(entry['date'] ?? ''),
                      ),
                      gap,
                      Text(
                        heading.isEmpty ? 'About my day' : heading,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontFamily: 'serif',
                          fontSize: 29,
                          fontStyle: FontStyle.italic,
                          color: ink,
                        ),
                      ),
                      gap,
                      for (final path in entry['photos'] ?? []) ...[
                        Stack(
                          alignment: Alignment.topCenter,
                          children: [
                            Container(
                              margin: const EdgeInsets.only(top: 9),
                              padding: const EdgeInsets.fromLTRB(7, 7, 7, 20),
                              decoration: const BoxDecoration(
                                color: Color(0xfffffdf5),
                                boxShadow: [
                                  BoxShadow(
                                    blurRadius: 5,
                                    color: Colors.black26,
                                    offset: Offset(2, 3),
                                  ),
                                ],
                              ),
                              child: picture(path, 208),
                            ),
                            Transform.rotate(
                              angle: -.12,
                              child: Container(
                                height: 19,
                                width: 95,
                                color: const Color(0xbb8aa5c1),
                                child: const Center(
                                  child: Text(
                                    '✧   ✧   ✧',
                                    style: TextStyle(
                                      color: Colors.white,
                                      height: 1,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        gap,
                      ],
                      SelectableText(
                        entry['text'] ?? '',
                        style: const TextStyle(
                          fontFamily: 'serif',
                          height: 1.65,
                          fontSize: 18,
                          color: ink,
                        ),
                      ),
                      gap,
                      Text(
                        entry['stickers'] ?? '',
                        textAlign: TextAlign.end,
                        style: const TextStyle(fontSize: 24),
                      ),
                      const Align(
                        alignment: Alignment.centerRight,
                        child: Text(
                          '♥  ♥  ♥',
                          style: TextStyle(color: Color(0xff577897)),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            TextButton(
              onPressed: () => turn(i - 1),
              child: Text(i == 0 ? '‹  Cover' : '‹  Newer'),
            ),
            TextButton(
              onPressed: i + 1 < pages.length ? () => turn(i + 1) : null,
              child: const Text('Older  ›'),
            ),
          ],
        ),
      ],
      FilledButton.icon(
        onPressed: () => writeEntry(),
        icon: const Icon(Icons.edit_note),
        label: const Text('Write about my day'),
      ),
      if (i < 0 && pages.isNotEmpty) ...[
        gap,
        title('Contents'),
        for (int n = 0; n < pages.length; n++)
          ListTile(
            onTap: () => turn(n),
            leading: Text('${n + 1}'),
            title: Text(
              (pages[n]['heading'] ?? '') == ''
                  ? 'About my day'
                  : pages[n]['heading'],
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            subtitle: Text(pages[n]['date'] ?? ''),
            trailing: const Icon(Icons.chevron_right),
          ),
      ],
    ];
  }

  Widget picture(String path, double height) => Image.file(
    File(path),
    height: height,
    width: double.infinity,
    fit: BoxFit.contain,
    cacheWidth: 900,
    errorBuilder: (_, error, stack) => const Text('Photo unavailable'),
  );
  Future<void> discard(Iterable paths) async {
    for (final path in paths) {
      try {
        await File(path).delete();
      } on FileSystemException {
        continue;
      }
    }
  }

  Future<void> writeEntry([dynamic entry]) async {
    String heading = entry?['heading'] ?? '';
    String body = entry?['text'] ?? '', stickers = entry?['stickers'] ?? '';
    int paper = entry?['paper'] ?? 4;
    final photos = List<String>.from(entry?['photos'] ?? []);
    final previous = photos.toSet(), added = <String>{};
    bool picking = false;
    String? error;
    final ok = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, update) => AlertDialog(
          scrollable: true,
          insetPadding: const EdgeInsets.all(14),
          backgroundColor: Color(Stationery.shades[paper]),
          title: const Text('About my day'),
          content: SizedBox(
            width: 420,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                caption(entry?['date'] ?? day(DateTime.now())),
                gap,
                TextFormField(
                  initialValue: heading,
                  maxLength: 60,
                  decoration: const InputDecoration(
                    hintText: 'Give this page a title',
                  ),
                  onChanged: (v) => heading = v,
                ),
                TextFormField(
                  initialValue: body,
                  minLines: 5,
                  maxLines: 12,
                  maxLength: 3000,
                  decoration: const InputDecoration(
                    hintText: 'What do you want to remember?',
                  ),
                  onChanged: (v) => body = v,
                ),
                Text(stickers, style: const TextStyle(fontSize: 22)),
                Wrap(
                  children: [
                    for (final icon in [
                      '❤️',
                      '💕',
                      '💞',
                      '⭐',
                      '✨',
                      '🌸',
                      '🦋',
                      '🌿',
                      '💙',
                      '🌙',
                    ])
                      IconButton(
                        onPressed: () => update(() {
                          if (stickers.length < 50) stickers += icon;
                        }),
                        icon: Text(icon, style: const TextStyle(fontSize: 19)),
                      ),
                    IconButton(
                      tooltip: 'Clear stickers',
                      onPressed: () => update(() => stickers = ''),
                      icon: const Icon(Icons.backspace_outlined),
                    ),
                  ],
                ),
                choices(
                  ['Ivory', 'Blush', 'Lilac', 'Honey', 'Sky', 'Sage'],
                  paper,
                  (i) => update(() => paper = i),
                ),
                for (final path in photos)
                  Stack(
                    children: [
                      picture(path, 130),
                      Positioned(
                        right: 0,
                        child: IconButton.filledTonal(
                          onPressed: () => update(() => photos.remove(path)),
                          icon: const Icon(Icons.close),
                        ),
                      ),
                    ],
                  ),
                if (photos.length < 4)
                  OutlinedButton.icon(
                    onPressed: picking
                        ? null
                        : () async {
                            update(() {
                              picking = true;
                              error = null;
                            });
                            try {
                              final path = await Room.bridge
                                  .invokeMethod<String>('photo');
                              if (path != null) {
                                if (!ctx.mounted) {
                                  await discard([path]);
                                  return;
                                }
                                added.add(path);
                                photos.add(path);
                              }
                            } on PlatformException {
                              error =
                                  'Could not open that photo. Try another image.';
                            } finally {
                              if (ctx.mounted) update(() => picking = false);
                            }
                          },
                    icon: const Icon(Icons.add_photo_alternate_outlined),
                    label: Text(picking ? 'Opening…' : 'Add photo'),
                  ),
                if (error != null) Text(error!),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: picking
                  ? null
                  : () {
                      if (body.trim().isEmpty &&
                          photos.isEmpty &&
                          stickers.isEmpty) {
                        update(
                          () => error =
                              'Write something or add a photo or sticker.',
                        );
                        return;
                      }
                      Navigator.pop(ctx, true);
                    },
              child: const Text('Save entry'),
            ),
          ],
        ),
      ),
    );
    if (ok != true) {
      await discard(added);
      return;
    }
    final value = {
      'heading': heading.trim(),
      'date': entry?['date'] ?? day(DateTime.now()),
      'text': body.trim(),
      'stickers': stickers,
      'paper': paper,
      'photos': photos,
    };
    if (entry == null) {
      diaryPage = 0;
      r.diary.insert(0, value);
    } else {
      r.diary[r.diary.indexOf(entry)] = value;
    }
    r.save();
    await discard(previous.union(added).difference(photos.toSet()));
  }
}
