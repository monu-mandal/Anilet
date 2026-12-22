import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'model.dart';
import 'package:flutter/services.dart';
import 'sprite.dart';
part 'study.dart';
part 'companion.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  spriteAssets = (await AssetManifest.loadFromAssetBundle(
    rootBundle,
  )).listAssets().toSet();
  try {
    runApp(Animelet(await Room.open()));
  } catch (e) {
    runApp(
      const MaterialApp(
        home: Scaffold(
          body: Center(
            child: Text('Could not open your save. Restart Animelet.'),
          ),
        ),
      ),
    );
  }
}

class Animelet extends StatelessWidget {
  final Room room;
  const Animelet(this.room, {super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Animelet',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      fontFamily: 'Zen',
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(
        seedColor: const Color(0xff8863c6),
        surface: const Color(0xfffffaff),
      ),
      scaffoldBackgroundColor: const Color(0xfffaf6ff),
      navigationBarTheme: const NavigationBarThemeData(
        backgroundColor: Colors.white,
        indicatorColor: Color(0xffe8dcff),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(minimumSize: const Size(48, 46)),
      ),
      inputDecorationTheme: const InputDecorationTheme(
        border: OutlineInputBorder(),
      ),
    ),
    home: Shell(room),
  );
}

const gap = SizedBox(height: 14);
Widget title(String text, [double size = 20]) => Text(
  text,
  style: TextStyle(
    fontSize: size,
    fontWeight: FontWeight.bold,
    color: ink,
    height: 1.3,
  ),
);
Widget panel(List<Widget> children, {Color color = Colors.white}) => Container(
  padding: const EdgeInsets.all(16),
  margin: const EdgeInsets.only(bottom: 12),
  decoration: BoxDecoration(
    color: color,
    borderRadius: BorderRadius.circular(24),
  ),
  child: Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: children,
  ),
);
Widget choices(List<String> options, int current, ValueChanged<int> onChange) =>
    Wrap(
      spacing: 6,
      children: [
        for (int i = 0; i < options.length; i++)
          ChoiceChip(
            showCheckmark: false,
            label: Text(options[i]),
            selected: i == current,
            onSelected: (_) => onChange(i),
          ),
      ],
    );

class Shell extends StatefulWidget {
  final Room room;
  const Shell(this.room, {super.key});
  @override
  State<Shell> createState() => Screen();
}

class Screen extends State<Shell> with WidgetsBindingObserver {
  Room get r => widget.room;
  void updateView(VoidCallback change) => setState(change);
  late final Timer timer;
  int tab = 0, studyTab = 0;
  int? deck;
  bool flipped = false;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // The model only advances on a tick or resume. The character has its own
    // animation controller, so frames never trigger game logic.
    timer = Timer.periodic(const Duration(seconds: 1), (_) => r.refresh());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) r.refresh();
  }

  @override
  void dispose() {
    timer.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  void message(String s) {
    if (mounted)
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(s)));
  }

  Future<String?> ask(String label, {String initial = ''}) async {
    String value = initial;
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(label),
        content: TextFormField(
          initialValue: initial,
          autofocus: true,
          maxLength: 200,
          maxLines: 3,
          minLines: 1,
          onChanged: (v) => value = v,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              if (value.trim().isNotEmpty) Navigator.pop(ctx, value.trim());
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  Widget stage([double h = 220]) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      GestureDetector(
        onTap: () => r.care(0),
        child: SizedBox(
          height: h,
          child: Sprite(
            r.who,
            r.pose,
            outfit: r.pet['outfit'],
            room: r.pet['room'],
          ),
        ),
      ),
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Text(
          '“${r.speech}”',
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 17, color: ink),
        ),
      ),
    ],
  );
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: r,
    builder: (context, _) {
      final selected = r.chosen;
      return Scaffold(
        bottomNavigationBar: !selected
            ? null
            : NavigationBar(
                selectedIndex: tab,
                onDestinationSelected: (i) => setState(() => tab = i),
                destinations: const [
                  NavigationDestination(
                    icon: Icon(Icons.cottage_outlined),
                    label: 'Home',
                  ),
                  NavigationDestination(
                    icon: Icon(Icons.menu_book_rounded),
                    label: 'Study',
                  ),
                  NavigationDestination(
                    icon: Icon(Icons.bar_chart_rounded),
                    label: 'Stats',
                  ),
                  NavigationDestination(
                    icon: Icon(Icons.storefront_rounded),
                    label: 'Shop',
                  ),
                  NavigationDestination(
                    icon: Icon(Icons.extension_outlined),
                    label: 'Games',
                  ),
                ],
              ),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 620),
              child: ListView(
                key: ValueKey('$selected-$tab-$studyTab'),
                padding: const EdgeInsets.fromLTRB(18, 16, 18, 30),
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: title(
                          [
                            'Animelet',
                            'StudyMate',
                            'Your week',
                            'Little shop',
                            'Playroom',
                          ][tab],
                          28,
                        ),
                      ),
                      if (selected) ...[
                        Chip(
                          avatar: const Icon(
                            Icons.paid,
                            color: Color(0xffbf7b1f),
                          ),
                          label: Text('${r.coins}'),
                        ),
                        IconButton(
                          tooltip: 'Profile',
                          onPressed: profile,
                          icon: const Icon(
                            Icons.account_circle_outlined,
                            size: 30,
                          ),
                        ),
                      ],
                    ],
                  ),
                  if (r.failed)
                    const Text(
                      'Save or reminder failed. Check your device storage and notification settings.',
                    ),
                  gap,
                  if (!selected)
                    ...picker()
                  else
                    ...switch (tab) {
                      0 => home(),
                      1 => study(),
                      2 => stats(),
                      3 => shop(),
                      _ => games(),
                    },
                ],
              ),
            ),
          ),
        ),
      );
    },
  );
}
