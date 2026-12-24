part of 'main.dart';

bool cloudUnavailable = false;
bool get cloudReady => configured && !cloudUnavailable;

class Login extends StatefulWidget {
  final bool resume;
  const Login({super.key, this.resume = true});
  @override
  State<Login> createState() => _LoginState();
}

class _LoginState extends State<Login> {
  bool importOld = false, addedPassword = false;
  final oldName = TextEditingController(),
      oldPassword = TextEditingController();
  final user = TextEditingController(),
      password = TextEditingController(),
      confirm = TextEditingController();
  bool create = false,
      busy = false,
      visible = false,
      local = !cloudReady,
      opening = false,
      leaving = false;
  String? error;
  StreamSubscription<AuthState>? auth;
  CloudSave? choosing;
  @override
  void initState() {
    super.initState();
    if (cloudReady) {
      auth = backend.auth.onAuthStateChange.listen(
        (event) {
          if (event.event == AuthChangeEvent.signedIn && event.session != null)
            openCloud();
        },
        onError: (_) {
          if (mounted)
            setState(() => error = 'Sign-in could not finish. Try again.');
        },
      );
    }
    if (widget.resume) restore();
  }

  Future<void> restore() async {
    if (cloudReady && backend.auth.currentSession != null) {
      await openCloud();
      return;
    }
    try {
      final saved = await deviceRoom('resume');
      if (saved != null && !opening && !busy) enter(saved);
    } on MissingPluginException {
      // Widget tests have no Android storage channel.
    } on PlatformException {
      if (mounted) setState(() => error = 'Could not resume. Sign in again.');
    }
  }

  @override
  void dispose() {
    auth?.cancel();
    oldName.dispose();
    oldPassword.dispose();
    user.dispose();
    password.dispose();
    confirm.dispose();
    super.dispose();
  }

  void enter(Room room, [CloudSave? cloud]) {
    if (!mounted || leaving) return;
    leaving = true;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => Shell(room, cloud: cloud)),
    );
  }

  Future<void> openCloud() async {
    if (opening || leaving || choosing != null || !mounted) return;
    final account = backend.auth.currentUser;
    if (account == null) return;
    opening = true;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final save = await CloudSave.open(account.id);
      var name = await save.handle();
      if (name == null && account.isAnonymous) {
        name = 'guest-${account.id}';
        await save.claim(name);
      }
      if (!mounted) return;
      if (name == null) {
        user.clear();
        password.clear();
        confirm.clear();
        setState(() {
          choosing = save;
          addedPassword = false;
        });
      } else {
        await save.attach(name);
        enter(save.room, save);
      }
    } catch (_) {
      if (mounted)
        setState(
          () => error =
              'Could not open your cloud profile. Check your connection and database setup.',
        );
    } finally {
      opening = false;
      if (mounted && !leaving) setState(() => busy = false);
    }
  }

  Future<void> perform(Future<void> Function() action) async {
    if (busy || leaving) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await action();
    } on PlatformException catch (e) {
      error = e.code == 'taken'
          ? 'That local account exists.'
          : 'Check your local username and password.';
    } on AuthException catch (e) {
      error = e.message;
    } on PostgrestException catch (e) {
      error = e.code == '23505'
          ? 'Username taken. Choose another.'
          : 'Could not reserve your name.';
    } catch (_) {
      error = 'Unable to connect. Please try again.';
    } finally {
      if (mounted && !leaving && !opening) setState(() => busy = false);
    }
  }

  Future<void> submit() => perform(() async {
    final name = user.text.trim();
    if (choosing != null) {
      if (!validHandle(name)) {
        error =
            'Use 3–24 letters, digits or underscores. Guest names are reserved.';
        return;
      }
      final save = choosing!;
      // Local credentials never become part of the cloud payload.
      final legacy = importOld
          ? await save.prepareImport(
              oldName.text.trim().toLowerCase(),
              oldPassword.text,
            )
          : null;
      await save.claim(name);
      if (legacy != null) {
        save.data.addAll(legacy);
        save.data['_pending'] = true;
      }
      oldPassword.clear();
      choosing = null;
      await save.attach(name);
      enter(save.room, save);
      return;
    }
    if (name.isEmpty || password.text.isEmpty) {
      error = 'Fill in both fields.';
      return;
    }
    if (create &&
        (password.text.length < 8 ||
            password.text.length > 128 ||
            password.text != confirm.text)) {
      error = 'Use matching passwords of 8–128 characters.';
      return;
    }
    if (local) {
      if (!RegExp(r'^[a-z0-9_.-]{3,24}$').hasMatch(name.toLowerCase())) {
        error = 'Use a 3–24 character local username.';
        return;
      }
      enter(await Room.signIn(name.toLowerCase(), password.text, create));
      return;
    }
    if (create) {
      final result = await backend.auth.signUp(
        email: name,
        password: password.text,
        emailRedirectTo: callbackUrl,
      );
      if (result.session == null) {
        error = 'Check your email to verify your account, then sign in.';
        create = false;
        return;
      }
    } else {
      await backend.auth.signInWithPassword(
        email: name,
        password: password.text,
      );
    }
    await openCloud();
  });
  Future<void> guest() => perform(() async {
    if (cloudReady && !local) {
      await backend.auth.signInAnonymously();
      await openCloud();
    } else {
      enter((await deviceRoom('guest'))!);
    }
  });
  Future<void> google() => perform(() async {
    // Keep the PKCE verifier in Supabase. A Custom Tab shares browser cookies
    // without sending the user to a separate Chrome window on supported phones.
    final request = await backend.auth.getOAuthSignInUrl(
      provider: OAuthProvider.google,
      redirectTo: callbackUrl,
    );
    final launched = await urls.launchUrl(
      Uri.parse(request.url),
      mode: urls.LaunchMode.inAppBrowserView,
    );
    if (!launched) error = 'Could not open Google sign-in.';
  });
  @override
  Widget build(BuildContext context) {
    final signed = cloudReady && backend.auth.currentSession != null;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(22),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 430),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(child: title('Animelet', 31)),
                  gap,
                  const SizedBox(height: 134, child: Sprite(0, 'happy')),
                  gap,
                  panel([
                    if (choosing != null) ...[
                      title('Choose a username', 23),
                      gap,
                      const Text(
                        'One name across Animelet. Capitalization doesn’t make a name unique.',
                      ),
                      gap,
                      TextField(
                        controller: user,
                        enabled: !busy,
                        maxLength: 24,
                        decoration: const InputDecoration(
                          prefixText: '@',
                          labelText: 'Username',
                        ),
                      ),
                      if (googleLinked(backend.auth.currentUser)) ...[
                        gap,
                        if (addedPassword)
                          const Text(
                            'Password saved. Next time you can use your email.',
                          )
                        else
                          OutlinedButton.icon(
                            icon: const Icon(Icons.password),
                            label: const Text(
                              'Add Animelet password (optional)',
                            ),
                            onPressed: busy
                                ? null
                                : () async {
                                    final saved = await passwordDialog(
                                      context,
                                      choosing!.uid,
                                    );
                                    if (mounted && saved)
                                      setState(() => addedPassword = true);
                                  },
                          ),
                      ],
                      CheckboxListTile(
                        contentPadding: EdgeInsets.zero,
                        value: importOld,
                        onChanged: busy
                            ? null
                            : (v) => setState(() => importOld = v ?? false),
                        title: const Text('Copy an existing local profile'),
                      ),
                      if (importOld) ...[
                        const Text(
                          'Upload a copy of your progress, diary and photos to this new account. The original stays on this phone.',
                        ),
                        gap,
                        TextField(
                          controller: oldName,
                          decoration: const InputDecoration(
                            labelText: 'Previous local username',
                          ),
                        ),
                        gap,
                        TextField(
                          controller: oldPassword,
                          obscureText: true,
                          enableSuggestions: false,
                          autocorrect: false,
                          decoration: const InputDecoration(
                            labelText: 'Previous local password',
                          ),
                        ),
                        gap,
                      ],
                      FilledButton(
                        onPressed: busy ? null : submit,
                        child: Text(
                          importOld
                              ? 'Claim and copy profile'
                              : 'Claim username',
                        ),
                      ),
                    ] else if (signed) ...[
                      title('Opening your profile…'),
                      gap,
                      if (!busy)
                        FilledButton(
                          onPressed: openCloud,
                          child: const Text('Retry'),
                        ),
                    ] else ...[
                      title(create ? 'Create an account' : 'Welcome back', 24),
                      gap,
                      if (!local &&
                          const bool.fromEnvironment('GOOGLE_ENABLED')) ...[
                        OutlinedButton.icon(
                          onPressed: busy ? null : google,
                          icon: const Icon(Icons.login),
                          label: const Text('Continue with Google'),
                        ),
                        gap,
                      ],
                      TextField(
                        controller: user,
                        autofillHints: local
                            ? null
                            : const [
                                AutofillHints.username,
                                AutofillHints.email,
                              ],
                        enabled: !busy,
                        autocorrect: false,
                        keyboardType: local
                            ? TextInputType.text
                            : TextInputType.emailAddress,
                        decoration: InputDecoration(
                          labelText: local ? 'Local username' : 'Email address',
                          prefixIcon: Icon(
                            local ? Icons.person_outline : Icons.mail_outline,
                          ),
                        ),
                      ),
                      gap,
                      TextField(
                        controller: password,
                        autofillHints: [
                          create
                              ? AutofillHints.newPassword
                              : AutofillHints.password,
                        ],
                        enabled: !busy,
                        obscureText: !visible,
                        autocorrect: false,
                        enableSuggestions: false,
                        decoration: InputDecoration(
                          labelText: 'Password',
                          prefixIcon: const Icon(Icons.lock_outline),
                          suffixIcon: IconButton(
                            tooltip: 'Show or hide password',
                            icon: Icon(
                              visible ? Icons.visibility_off : Icons.visibility,
                            ),
                            onPressed: () => setState(() => visible = !visible),
                          ),
                        ),
                        onSubmitted: create ? null : (_) => submit(),
                      ),
                      if (create) ...[
                        gap,
                        TextField(
                          controller: confirm,
                          enabled: !busy,
                          obscureText: true,
                          decoration: const InputDecoration(
                            labelText: 'Confirm password',
                          ),
                          onSubmitted: (_) => submit(),
                        ),
                      ],
                      gap,
                      FilledButton(
                        onPressed: busy ? null : submit,
                        child: Text(create ? 'Create account' : 'Sign in'),
                      ),
                      if (!local || !cloudReady)
                        TextButton(
                          onPressed: busy
                              ? null
                              : () => setState(() {
                                  create = !create;
                                  error = null;
                                  password.clear();
                                  confirm.clear();
                                  visible = false;
                                }),
                          child: Text(
                            create
                                ? 'Already registered? Sign in'
                                : 'New here? Create account',
                          ),
                        ),
                      OutlinedButton(
                        onPressed: busy ? null : guest,
                        child: Text(
                          local
                              ? 'Continue as device guest'
                              : 'Continue as guest',
                        ),
                      ),
                      if (cloudReady)
                        TextButton(
                          onPressed: busy
                              ? null
                              : () => setState(() {
                                  local = !local;
                                  create = false;
                                  user.clear();
                                  password.clear();
                                  confirm.clear();
                                  error = null;
                                }),
                          child: Text(
                            local
                                ? 'Use cloud sign-in'
                                : 'Open a previous local account',
                          ),
                        ),
                    ],
                    if (busy) ...[gap, const LinearProgressIndicator()],
                    if (error != null) ...[
                      gap,
                      Text(error!, style: const TextStyle(color: Colors.red)),
                    ],
                    if (signed)
                      TextButton(
                        onPressed: busy
                            ? null
                            : () => perform(() async {
                                await backend.auth.signOut(
                                  scope: SignOutScope.local,
                                );
                                choosing = null;
                                importOld = false;
                                oldPassword.clear();
                                oldName.clear();
                                user.clear();
                              }),
                        child: const Text('Use another account'),
                      ),
                  ]),
                  Text(
                    local
                        ? 'Device only • Saves stay on this phone. Uninstalling clears them.'
                        : 'Signed-in profiles sync progress and journal photos. Guest access can be lost on sign-out or uninstall.',
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
