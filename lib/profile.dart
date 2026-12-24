part of 'main.dart';

bool googleLinked(User? user) =>
    user != null &&
    (user.appMetadata['provider'] == 'google' ||
        (user.identities?.any((i) => i.provider == 'google') ?? false));

String? passwordIssue(String first, String second) {
  if (first.trim().isEmpty || first.length < 8 || first.length > 128)
    return 'Use 8–128 characters.';
  if (first != second) return 'The two passwords do not match.';
  return null;
}

// Passwords go directly to Supabase Auth, never into Room or its JSON backup.
Future<bool> passwordDialog(BuildContext context, String owner) async {
  final account = backend.auth.currentUser;
  if (account == null ||
      account.id != owner ||
      account.isAnonymous ||
      account.email == null)
    return false;
  String first = '', second = '';
  String? error;
  bool saving = false;
  return await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (ctx) => StatefulBuilder(
          builder: (ctx, update) => PopScope(
            canPop: !saving,
            child: AlertDialog(
              scrollable: true,
              title: const Text('Animelet password'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Sign in directly with ${account.email}. Choose a separate password for Animelet. Your Google password stays unchanged.',
                  ),
                  for (final repeat in [false, true]) ...[
                    gap,
                    TextField(
                      enabled: !saving,
                      obscureText: true,
                      autocorrect: false,
                      enableSuggestions: false,
                      autofillHints: const [AutofillHints.newPassword],
                      decoration: InputDecoration(
                        labelText: repeat ? 'Confirm password' : 'New password',
                      ),
                      onChanged: (value) {
                        if (repeat) {
                          second = value;
                        } else {
                          first = value;
                        }
                      },
                    ),
                  ],
                  if (error != null)
                    Text(
                      error!,
                      style: TextStyle(color: Theme.of(ctx).colorScheme.error),
                    ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: saving ? null : () => Navigator.pop(ctx, false),
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  onPressed: saving
                      ? null
                      : () async {
                          update(() => error = passwordIssue(first, second));
                          if (error != null) return;
                          update(() => saving = true);
                          try {
                            if (backend.auth.currentUser?.id != owner)
                              throw StateError('Session changed');
                            await backend.auth.updateUser(
                              UserAttributes(password: first),
                            );
                            if (ctx.mounted) Navigator.pop(ctx, true);
                            return;
                          } on AuthException catch (e) {
                            error = e.message;
                          } catch (_) {
                            error =
                                'Could not save. Check your connection and sign in again.';
                          }
                          if (ctx.mounted) update(() => saving = false);
                        },
                  child: Text(saving ? 'Saving…' : 'Save password'),
                ),
              ],
            ),
          ),
        ),
      ) ??
      false;
}

extension AccountPage on Screen {
  void profile() {
    final cloud = widget.cloud;
    final account = cloud == null ? null : backend.auth.currentUser;
    final guest =
        account?.isAnonymous ?? (r.account?.startsWith('@guest-') ?? true);
    final name = guest
        ? 'Guest'
        : (r.data['_username'] ?? r.account ?? 'Student');
    final joined = DateTime.tryParse(account?.createdAt ?? '')?.toLocal();
    final google = googleLinked(account);
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (ctx) => Scaffold(
          appBar: AppBar(title: title('My profile')),
          body: SafeArea(
            child: ListenableBuilder(
              listenable: r,
              builder: (_, child) {
                final days = r.logs.map((e) => day(endOf(e))).toSet();
                final now = DateTime.now();
                int streak = 0;
                final offset = days.contains(day(now)) ? 0 : 1;
                while (days.contains(day(date(now, -offset - streak)))) {
                  streak++;
                }
                return ListView(
                  padding: const EdgeInsets.all(18),
                  children: [
                    panel([
                      SizedBox(
                        height: 132,
                        child: Sprite(r.who, 'happy', room: 5),
                      ),
                      gap,
                      Center(child: title(guest ? 'Guest' : '@$name', 24)),
                      Center(
                        child: Text(
                          account?.email ??
                              (guest ? 'Guest session' : 'On this device'),
                          textAlign: TextAlign.center,
                        ),
                      ),
                      if (joined != null)
                        Center(child: Text('Member since ${day(joined)}')),
                    ], color: pastels[4]),
                    panel([
                      title('Account', 18),
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.verified_user_outlined),
                        title: Text(
                          cloud == null
                              ? 'Device only'
                              : guest
                              ? 'Guest access'
                              : google
                              ? 'Google linked'
                              : 'Email account',
                        ),
                        subtitle: Text(
                          guest
                              ? 'Signing out may lose access to this guest profile.'
                              : account == null
                              ? 'Local profile'
                              : account.emailConfirmedAt == null
                              ? 'Email unconfirmed'
                              : 'Verified email',
                        ),
                      ),
                      if (cloud != null)
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: const Icon(Icons.cloud_outlined),
                          title: Text(
                            cloud.problem ??
                                (cloud.dirty
                                    ? 'Sync pending'
                                    : 'Saved to cloud'),
                          ),
                          subtitle: Text('Save revision ${cloud.revision}'),
                        ),
                      if (cloud != null &&
                          account?.id == cloud.uid &&
                          !guest &&
                          account?.email != null)
                        OutlinedButton.icon(
                          onPressed: () async {
                            final ok = await passwordDialog(ctx, cloud.uid);
                            if (ok && ctx.mounted)
                              ScaffoldMessenger.of(ctx).showSnackBar(
                                const SnackBar(
                                  content: Text(
                                    'Password saved. Sign in with your email next time.',
                                  ),
                                ),
                              );
                          },
                          icon: const Icon(Icons.lock_outline),
                          label: const Text('Set or change password'),
                        ),
                    ]),
                    panel([
                      title('Study record', 18),
                      gap,
                      for (final pair in [
                        ('Focus time', duration(total(r.logs))),
                        ('Sessions', '${r.logs.length}'),
                        ('Current streak', '$streak days'),
                        ('Courses', '${subjects.length}'),
                        ('Card decks', '${r.decks.length}'),
                        ('Journal entries', '${r.diary.length}'),
                        ('Coins', '${r.coins}'),
                      ])
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 5),
                          child: Row(
                            children: [
                              Expanded(child: Text(pair.$1)),
                              title(pair.$2, 16),
                            ],
                          ),
                        ),
                    ]),
                    panel([
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: title(cast[r.who].$1),
                        subtitle: Text(
                          'Bond level ${r.level} · Companion & alerts',
                        ),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: companionDetails,
                      ),
                    ], color: pastels[0]),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}
