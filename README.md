# Animelet · StudyMate

**Version 1.3** • [Set up Google, email, guest sign-in and cloud saves](CLOUD.md). Local saves work without cloud configuration.

[Download Android builds](https://github.com/monu-mandal/Anilet/actions/workflows/build-apk.yml)

Open a successful run and select **Animelet-APK** under **Artifacts**. Sign in to GitHub if needed. Extract the ZIP and open **Animelet.apk** on your Android phone. Each artifact is kept for 30 days. Use **Run workflow** on main to generate a fresh download.

The workflow builds a universal APK in release mode with the project's test signing configuration. Hosted runners normally generate a different test key on each run. Android requires a matching signature for in-place updates. Uninstalling clears local progress. To keep a consistent test key, set the repository Actions secret ANIMELET_DEBUG_KEYSTORE_BASE64 to the base64-encoded contents of your Android debug.keystore before the first build. Keep this key private.


One Android app with four original study partners. Each has personal stats, dialogue, a story, a room and an outfit. The wallet, inventory, tasks, decks and study history belong to the player.

## Build a release APK

Use Flutter 3.32.8 stable (Dart 3.8), JDK 17, Android SDK platform 36, Android SDK command-line tools and build tools 35.0.0. Android Studio's SDK Manager can install these. The first build needs internet to populate the development caches. Device profiles work offline. Cloud accounts need an internet connection for first sign-in and uploads.

From the extracted animelet directory, run

```sh
flutter doctor -v
flutter doctor --android-licenses
flutter pub get
flutter analyze
flutter test
flutter build apk --release
```

The universal APK will be at `build/app/outputs/flutter-apk/app-release.apk`. With USB debugging enabled and your phone authorized, run

```sh
adb install -r build/app/outputs/flutter-apk/app-release.apk
```

For a smaller APK on recent ARM phones, run `flutter build apk --release --target-platform android-arm64`. The Android project uses Flutter's default local debug signing for learning builds in release mode. Use your own permanent signing key before distribution. A different signing key requires uninstalling the old build first, which removes local progress. No signing secrets are included.

## Try the two modes together

1. Pick Sakura, Ren, Mio or Yuzu. Collect the daily reward. Tap the portrait or try Chat.
2. Open Study → Focus. Edit the subject and lower Focus to 1 minute for a quick test. Start and switch to Cards. Create a deck and add a question and answer. Reveal and grade yourself.
3. Return after a minute. Check the coins and Stats. Finish or skip the break. Ending focus early deliberately costs 8 mood points. Closing or backgrounding the app keeps the clock running.
4. In Tasks, enable local reminders and grant Android permission. Add a task a few minutes ahead. Delivery uses inexact Android alarms, so battery saving and Doze can delay it. Force-stopping the app may disable alarms until it is opened again.
5. Play Quick sums or Memory stars, then spend coins in Shop. Tap the top-right profile to change partners between sessions. Level 2 adds dialogue and a spoken line. Level 3 opens an illustrated story. Voice playback needs an offline English TTS voice installed on the device.

## Where to read the code

| File | Responsibility |
| --- | --- |
| lib/main.dart | App theme, shared widgets, lifecycle, navigation and the one-second clock |
| lib/model.dart | Room, character data, economy, timestamps, SM-2 and the storage bridge |
| lib/study.dart | Focus, decks, self-grading, deadlines and seven-day charts |
| lib/companion.dart | Adoption, care, dialogue, profile, shop and two mini-games |
| lib/sprite.dart | Animated scenery, poses, outfits and optional PNG loader |
| android/app/src/main/java/dev/lilac/animelet/MainActivity.java | SQLite, notification permission and offline speech |
| android/app/src/main/java/dev/lilac/animelet/Reminder.java | Android alarms, reboot handling and notifications |
| test/room_test.dart | Model tests and a phone-width widget walkthrough |

### Why ChangeNotifier?

Room is the single source of truth. For example, completing a focus block changes the study log, mood, bond, wallet and timer phase together. Room.save sends a snapshot through a Flutter MethodChannel and calls notifyListeners. ListenableBuilder redraws the current view from the same data. Passing Room through constructors makes it easy to test without an Android device. No state management dependency is needed.

Screen keeps temporary UI choices such as the selected tab and whether the answer is visible. The two part files extend Screen, so they share its helpers. Sprite owns its animation clock. A frame never awards coins. If the app grows, split the study and game views into individual widgets and listen to smaller pieces of state.

### Persistence and timing

SQLite stores one JSON snapshot in a single row. Native operations run on an ordered worker. This is easy to inspect for a learning project. Large decks would benefit from individual tables, indexed due dates and schema migrations. There is no cloud recovery. Android backup is disabled.

A focus deadline is an absolute millisecond timestamp. On resume, Room.refresh checks whether focus and break already ended. The mode transition prevents double credit. One completed focus minute gives one coin and one bond point, awarded together at completion. Each 30 points gives a level. Every hour away decreases mood by 2 and energy by 3, increases hunger by 4, and subtracts 1/24 bond point. Stats are clamped. Feeding lowers hunger. Decay is applied lazily when that partner is active. Changing the phone clock affects time-based features.

Weekly stats count each completed session on its local finish date. A streak ending yesterday stays active until today is over. SM-2 uses grades 1, 3, 4 and 5. Successful reviews wait 1 day, 6 days, then the previous interval multiplied by ease. Again resets repetitions and schedules tomorrow. The ease factor starts at 2.5 with a 1.3 floor.

### Art and sound

The built-in animated vector placeholders work without PNGs. Add transparent, centered PNGs to assets/sprites, then rebuild. Use lowercase names such as sakura_idle.png, ren_happy.png, mio_study.png and yuzu_sleep.png. Use idle, happy, sad, sleep, eat and study for each partner. The replacement image takes over the whole character including clothing. For custom outfit variants, add the outfit index to the path in Sprite. The background remains separate. Change palette and poses in Studio.paint. Voice lines use Android speech synthesis. Zen Maru Gothic Medium is bundled under the SIL Open Font License in assets/fonts/OFL.txt.

## Version 1.1 • Course journal

Home shows the daily total, upcoming tasks, course partners and a draggable note board. Open Care for feeding, gifts and chat. Use the side menu to browse deadlines by date. Each course links to its own deck, notes, exams, assignments and focus goal. Add at least two distinct questions and answers to use Quiz or Matching. Practice leaves scheduled reviews untouched.

Stats opens the weekly journal. Use the arrows to browse Monday–Sunday records. The goal ring always shows this week. Scrapbook badges reflect your local history. Tap one to read its requirements. Course progress counts one XP per completed minute and includes existing logs with an identical subject name.

The dashboard, calendar, pin board and badges live in lib/journal.dart. Course pages and practice activities live in lib/courses.dart. They share Room and its existing local SQLite snapshot.

## Version 1.2 • Accounts and daily life

Create a username and password on this phone. On an in-place upgrade, the first account claims the old single-user SQLite save. Later accounts start separately. Sign out from the menu. Only the active profile schedules alerts. Sign-out stops its alarms. The next login reconciles any running timer from its saved deadline.

Accounts use a salted PBKDF2 password verifier and private Android app storage. The database and photos are not separately encrypted. No email recovery, cloud synchronization or server backup is provided. Deleting app data or uninstalling removes every profile and photo. Keep the same Android signing key for upgrades.

- **Study** shows the live countdown above every tab. Choose Tasks to add a general or course-tagged item with an optional deadline. Check it to move it to Finished, or uncheck to reopen.
- **Home** has separate Large, Medium and Small pin layouts. Add a linked task and tap its pin to toggle completion. Unpinning leaves the task intact.
- **Stats → Diary** or the menu's Journal entry opens the diary. Write an entry, add up to four local photos, choose paper and add stickers.
- **Shop** shows previews by category. Wardrobe and scene selections are per partner.
- **Games** awards each of ten levels once per game. Course practice shares one daily coin reward across quiz and matching.

Profiles.java manages authentication and SQLite rows. accounts.dart handles sign-in, diary.dart edits entries, and play.dart contains the shop and level challenges. Room.win checks the next eligible level before adding coins. The countdown tests inject a clock so a minute can pass without a real-time wait.
