part of 'main.dart';

extension Diary on Screen {
  List<Widget> diary() => [
    FilledButton.icon(
      onPressed: () => writeEntry(),
      icon: const Icon(Icons.edit_note),
      label: const Text('Write about my day'),
    ),
    gap,
    if (r.diary.isEmpty)
      panel([
        title('My journal'),
        gap,
        const Text('Save a moment, attach photos and decorate the page.'),
      ], color: pastels[4]),
    for (final e in r.diary)
      panel([
        Row(
          children: [
            Expanded(child: caption(e['date'])),
            IconButton(
              tooltip: 'Edit entry',
              onPressed: () => writeEntry(e),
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
                if (yes == true) {
                  r.diary.remove(e);
                  r.save();
                  await discard(e['photos']);
                }
              },
              icon: const Icon(Icons.delete_outline),
            ),
          ],
        ),
        if (e['stickers'].isNotEmpty)
          Text(e['stickers'], style: const TextStyle(fontSize: 24)),
        gap,
        SelectableText(
          e['text'],
          style: const TextStyle(height: 1.6, fontSize: 16, color: ink),
        ),
        for (final photo in e['photos']) ...[
          gap,
          ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: picture(photo, 210),
          ),
        ],
      ], color: [Colors.white, pastels[4], pastels[0], pastels[2]][e['paper']]),
  ];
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
    String body = entry?['text'] ?? '', stickers = entry?['stickers'] ?? '';
    int paper = entry?['paper'] ?? 0;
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
          backgroundColor: [
            Colors.white,
            pastels[4],
            pastels[0],
            pastels[2],
          ][paper],
          title: const Text('About my day'),
          content: SizedBox(
            width: 420,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                caption(entry?['date'] ?? day(DateTime.now())),
                gap,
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
                    for (final icon in ['❤️', '💕', '💞', '⭐', '✨', '🌸'])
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
                  ['Ivory', 'Blush', 'Lilac', 'Honey'],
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
      'date': entry?['date'] ?? day(DateTime.now()),
      'text': body.trim(),
      'stickers': stickers,
      'paper': paper,
      'photos': photos,
    };
    if (entry == null) {
      r.diary.insert(0, value);
    } else {
      r.diary[r.diary.indexOf(entry)] = value;
    }
    r.save();
    await discard(previous.union(added).difference(photos.toSet()));
  }
}
