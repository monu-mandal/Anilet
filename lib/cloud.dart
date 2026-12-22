import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:path_provider/path_provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'model.dart';

const callbackUrl = 'dev.lilac.animelet://auth-callback/';
const projectUrl = String.fromEnvironment('SUPABASE_URL');
const publishableKey = String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY');
const configured = projectUrl != '' && publishableKey != '';
SupabaseClient get backend => Supabase.instance.client;

bool validHandle(String name) =>
    RegExp(r'^[a-zA-Z0-9_]{3,24}$').hasMatch(name) &&
    !name.toLowerCase().startsWith('guest');

class TokenVault extends LocalStorage {
  static const vault = FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
  );
  String get key => 'anilet.${Uri.parse(projectUrl).host}';
  @override
  Future<void> initialize() async {}
  @override
  Future<bool> hasAccessToken() async => await accessToken() != null;
  @override
  Future<String?> accessToken() => vault.read(key: key);
  @override
  Future<void> removePersistedSession() => vault.delete(key: key);
  @override
  Future<void> persistSession(String persistSessionString) =>
      vault.write(key: key, value: persistSessionString);
}

Future<void> startCloud() async {
  if (!configured) return;
  await Supabase.initialize(
    url: projectUrl,
    anonKey: publishableKey,
    authOptions: FlutterAuthClientOptions(
      authFlowType: AuthFlowType.pkce,
      localStorage: TokenVault(),
    ),
  );
}

Future<Room?> deviceRoom(String method, [String? uid]) async {
  final raw = await Room.bridge.invokeMethod<String>(method, {'id': uid});
  if (raw == null) return null;
  final envelope = jsonDecode(raw);
  final r = Room(
    jsonDecode(envelope['body']),
    native: true,
    account: envelope['key'],
  );
  if (uid == null) r.refresh();
  return r;
}

// One owner per cache. Remote saves only contain portable photo names.
// The local outbox survives closing the app, network failure and process death.
class CloudSave {
  final Room room;
  final String uid;
  CloudSave(this.room, this.uid);
  RowData get data => room.data;
  int get revision => data['_revision'] ?? 0;
  bool get dirty => data['_pending'] == true;
  bool get current => backend.auth.currentUser?.id == uid && !closed;
  bool closed = false;
  Timer? delay;
  Future<void>? running;
  int generation = 0;
  String? problem;
  static const bucket = 'animelet-journal';
  static final photoName = RegExp(r'^journal_[A-Za-z0-9_-]+\.jpg$');
  static Iterable<List> images(RowData body) sync* {
    for (final page in body['diary'] ?? []) {
      yield page['photos'] as List;
    }
  }

  static Future<CloudSave> open(String userId) async {
    final r = (await deviceRoom('cloud', userId))!;
    return CloudSave(r, userId);
  }

  Future<String?> handle() async {
    final cached = data['_username'] as String?;
    if (cached != null) return cached;
    final row = await backend
        .from('animelet_profiles')
        .select('username')
        .eq('user_id', uid)
        .maybeSingle();
    return row?['username'];
  }

  Future<RowData> prepareImport(String name, String password) async {
    final raw = await Room.bridge.invokeMethod<String>('copyLocal', {
      'name': name,
      'password': password,
    });
    final snapshot = Map<String, dynamic>.from(jsonDecode(raw!));
    snapshot.removeWhere((k, _) => k.startsWith('_'));
    if (images(snapshot).every((photos) => photos.isEmpty)) return snapshot;
    final dir = Directory(
      '${(await getApplicationDocumentsDirectory()).path}/$uid',
    );
    await dir.create(recursive: true);
    // Separate files let either account delete a page independently.
    for (final photos in images(snapshot)) {
      for (int i = 0; i < photos.length; i++) {
        final source = File(photos[i]);
        final photo = source.uri.pathSegments.last;
        if (!photoName.hasMatch(photo))
          throw const FormatException('Invalid image');
        photos[i] = (await source.copy('${dir.path}/$photo')).path;
      }
    }
    return snapshot;
  }

  Future<void> claim(String handle) async {
    await backend.from('animelet_profiles').insert({'username': handle});
  }

  Future<void> attach(String username) async {
    data['_username'] = username;
    if (!dirty) {
      try {
        await pull().timeout(const Duration(seconds: 20));
      } catch (_) {
        if (revision == 0 && !room.chosen) rethrow;
        problem = 'Offline • using this phone’s save';
      }
    }
    room.onEdit = queue;
    room.save(localOnly: true);
    room.refresh();
    if (dirty) unawaited(flush());
  }

  Future<void> pull() async {
    final row = await backend
        .from('animelet_saves')
        .select('revision,body')
        .eq('user_id', uid)
        .maybeSingle();
    if (row == null || row['revision'] == revision) return;
    final body = Map<String, dynamic>.from(row['body']);
    body.removeWhere((key, _) => key.startsWith('_'));
    final folder = Directory(
      '${(await getApplicationDocumentsDirectory()).path}/$uid',
    );
    await folder.create(recursive: true);
    final known = <String>{};
    for (final photos in images(body)) {
      for (int i = 0; i < photos.length; i++) {
        final String name = photos[i];
        if (!photoName.hasMatch(name))
          throw const FormatException('Invalid photo');
        final file = File('${folder.path}/$name');
        if (!await file.exists()) {
          final bytes = await backend.storage
              .from(bucket)
              .download('$uid/$name');
          await file.writeAsBytes(bytes, flush: true);
        }
        photos[i] = file.path;
        known.add(name);
      }
    }
    if (!current || dirty || room.onEdit != null) return;
    final name = data['_username'], alerts = data['alerts'];
    data
      ..clear()
      ..addAll(body)
      ..addAll({
        '_username': name,
        '_revision': row['revision'],
        '_photos': known.toList(),
        'alerts': alerts ?? false,
      });
  }

  void queue() {
    if (closed) return;
    data['_pending'] = true;
    generation++;
    delay?.cancel();
    delay = Timer(const Duration(seconds: 2), flush);
  }

  Future<void> flush() {
    delay?.cancel();
    return running ??= push().whenComplete(() {
      running = null;
    });
  }

  Future<void> push() async {
    if (!current || !dirty) return;
    final before = generation;
    final body = jsonDecode(jsonEncode(data)) as RowData;
    body.removeWhere((k, _) => k.startsWith('_') || k == 'alerts');
    final old = Set<String>.from(data['_photos'] ?? []);
    final known = <String>{};
    try {
      for (final photos in images(body)) {
        for (int i = 0; i < photos.length; i++) {
          final file = File(photos[i]);
          final name = file.uri.pathSegments.last;
          if (!photoName.hasMatch(name))
            throw const FormatException('Photo name');
          if (!old.contains(name)) {
            try {
              await backend.storage
                  .from(bucket)
                  .upload(
                    '$uid/$name',
                    file,
                    fileOptions: const FileOptions(contentType: 'image/jpeg'),
                  );
            } on StorageException catch (e) {
              if (e.statusCode != '409') rethrow;
            }
          }
          photos[i] = name;
          known.add(name);
        }
      }
      if (!current) return;
      final table = backend.from('animelet_saves');
      final row = revision == 0
          ? await table.insert({'body': body}).select('revision').single()
          : await table
                .update({'body': body})
                .eq('user_id', uid)
                .eq('revision', revision)
                .select('revision')
                .maybeSingle();
      if (!current) return;
      if (row == null) {
        problem = 'Newer cloud save • local changes kept';
        return;
      }
      data['_revision'] = row['revision'];
      data['_photos'] = known.toList();
      data['_pending'] = generation != before;
      problem = null;
      room.save(localOnly: true);
      final removed = old.difference(known);
      if (removed.isNotEmpty) {
        await backend.storage
            .from(bucket)
            .remove(removed.map((n) => '$uid/$n').toList());
      }
    } on PostgrestException catch (e) {
      problem = e.code == '23505'
          ? 'Newer cloud save • local changes kept'
          : 'Sync pending • retry';
    } catch (_) {
      problem = 'Offline • sync pending';
    } finally {
      if (current) {
        room.signal();
        if (dirty) {
          delay?.cancel();
          delay = Timer(
            Duration(seconds: generation != before ? 2 : 60),
            flush,
          );
        }
      }
    }
  }

  void close() {
    closed = true;
    delay?.cancel();
    room.onEdit = null;
  }
}
