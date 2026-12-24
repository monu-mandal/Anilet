import 'dart:async';
import 'dart:io';
import 'dart:math';
import 'package:flutter/material.dart';
import 'model.dart';
import 'cloud.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter/services.dart';
import 'sprite.dart';
import 'package:url_launcher/url_launcher.dart' as urls;
part 'profile.dart';
part 'paper.dart';
part 'study.dart';
part 'accounts.dart';
part 'diary.dart';
part 'play.dart';
part 'journal.dart';
part 'courses.dart';
part 'companion.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  spriteAssets = (await AssetManifest.loadFromAssetBundle(
    rootBundle,
  )).listAssets().toSet();
  if (configured) {
    try {
      await startCloud();
    } catch (_) {
      cloudUnavailable = true;
    }
  }
  runApp(const Animelet(null));
}

class Animelet extends StatelessWidget {
  final Room? room;
  const Animelet(this.room, {super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Animelet',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      fontFamily: 'Zen',
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(
        seedColor: const Color(0xff79523f),
        surface: const Color(0xfffffcf7),
      ),
      scaffoldBackgroundColor: const Color(0xfff9f6ef),
      navigationBarTheme: const NavigationBarThemeData(
        backgroundColor: Colors.white,
        indicatorColor: Color(0xfff7d6de),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(minimumSize: const Size(48, 46)),
      ),
      inputDecorationTheme: const InputDecorationTheme(
        border: OutlineInputBorder(),
      ),
    ),
    home: room == null ? const Login() : Shell(room!),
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
    border: Border.all(color: const Color(0xffede6dc)),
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
  final CloudSave? cloud;
  const Shell(this.room, {this.cloud, super.key});
  @override
  State<Shell> createState() => Screen();
}

class Screen extends State<Shell> with WidgetsBindingObserver {
  Room get r => widget.room;
  void updateView(VoidCallback change) => setState(change);
  late final Timer timer;
  int lastTick = 0;
  int tab = 0, studyTab = 0;
  int? deck;
  String? course;
  int boardSize = 0, shopTab = 0;
  int diaryPage = -1;
  int journalTab = 0, weeksAgo = 0;
  void navigate(int page, [int sub = 0]) {
    setState(() {
      course = null;
      tab = page;
      studyTab = sub;
      deck = null;
      flipped = false;
    });
  }

  bool flipped = false;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // The model only advances on a tick or resume. The character has its own
    // animation controller, so frames never trigger game logic.
    timer = Timer.periodic(const Duration(milliseconds: 250), (_) {
      if (r.mode != 'ready' || r.now - lastTick >= 1000) {
        lastTick = r.now;
        r.refresh();
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) r.refresh();
    if (state == AppLifecycleState.paused || state == AppLifecycleState.resumed)
      widget.cloud?.flush();
  }

  @override
  void dispose() {
    widget.cloud?.close();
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
            environment: r.pet['environment'],
            hair: r.pet['hair'],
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
      return PopScope(
        canPop: course == null,
        onPopInvokedWithResult: (popped, result) {
          if (!popped && course != null) navigate(0);
        },
        child: Scaffold(
          drawer: selected ? menu() : null,
          // A pinned clock remains visible even if Start was below the fold.
          appBar: selected && r.mode != 'ready'
              ? AppBar(
                  automaticallyImplyLeading: false,
                  backgroundColor: r.mode == 'focus' ? pastels[0] : pastels[1],
                  title: InkWell(
                    onTap: () => navigate(1),
                    child: Row(
                      children: [
                        Icon(
                          r.mode == 'focus'
                              ? Icons.timer_outlined
                              : Icons.bedtime_outlined,
                          color: ink,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            r.mode == 'focus' ? r.subject : 'Break',
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 16, color: ink),
                          ),
                        ),
                        Text(
                          r.countdown,
                          key: const Key('liveClock'),
                          style: const TextStyle(
                            fontSize: 26,
                            fontWeight: FontWeight.bold,
                            color: ink,
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              : null,
          bottomNavigationBar: !selected
              ? null
              : NavigationBar(
                  selectedIndex: tab,
                  onDestinationSelected: (i) => navigate(i),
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
                  key: ValueKey('$selected-$tab-$studyTab-$course-$journalTab'),
                  padding: const EdgeInsets.fromLTRB(18, 16, 18, 30),
                  children: [
                    Row(
                      children: [
                        if (selected)
                          Builder(
                            builder: (ctx) => IconButton(
                              tooltip: course == null ? 'Menu' : 'Back',
                              onPressed: () {
                                if (course != null) {
                                  navigate(0);
                                } else {
                                  Scaffold.of(ctx).openDrawer();
                                }
                              },
                              icon: Icon(
                                course == null
                                    ? Icons.menu_rounded
                                    : Icons.arrow_back_rounded,
                              ),
                            ),
                          ),
                        Expanded(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: title(
                              [
                                course == null ? 'Animelet' : 'Course',
                                'StudyMate',
                                'Journal',
                                'Little shop',
                                'Playroom',
                              ][tab],
                              26,
                            ),
                          ),
                        ),
                        if (!selected && r.account != null)
                          IconButton(
                            tooltip: 'Sign out',
                            icon: const Icon(Icons.logout),
                            onPressed: () async {
                              if (widget.cloud != null)
                                await backend.auth.signOut(
                                  scope: SignOutScope.local,
                                );
                              await Room.bridge.invokeMethod<void>('logout');
                              if (context.mounted)
                                Navigator.of(context).pushAndRemoveUntil(
                                  MaterialPageRoute(
                                    builder: (_) => const Login(resume: false),
                                  ),
                                  (_) => false,
                                );
                            },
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
                        0 => course == null ? todayView() : courseView(course!),
                        1 => study(),
                        2 => journal(),
                        3 => shop(),
                        _ => games(),
                      },
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    },
  );
}
