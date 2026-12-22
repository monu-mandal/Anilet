part of 'main.dart';

/// Credentials are checked on Android's storage worker before a save is read.
class Login extends StatefulWidget {
  const Login({super.key});
  @override
  State<Login> createState() => _LoginState();
}

class _LoginState extends State<Login> {
  final user = TextEditingController(),
      password = TextEditingController(),
      confirm = TextEditingController();
  bool create = false, busy = false, visible = false;
  String? error;
  @override
  void dispose() {
    user.dispose();
    password.dispose();
    confirm.dispose();
    super.dispose();
  }

  Future<void> submit() async {
    if (busy) return;
    final name = user.text.trim().toLowerCase();
    if (!RegExp(r'^[a-z0-9_.-]{3,24}$').hasMatch(name)) {
      setState(
        () => error = 'Use 3–24 letters, digits, dots, dashes or underscores.',
      );
      return;
    }
    if (password.text.length < 8 || password.text.length > 128) {
      setState(() => error = 'Use 8–128 characters for your password.');
      return;
    }
    if (create && password.text != confirm.text) {
      setState(() => error = 'The passwords don’t match.');
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final room = await Room.signIn(name, password.text, create);
      if (!mounted) return;
      Navigator.of(
        context,
      ).pushReplacement(MaterialPageRoute(builder: (_) => Shell(room)));
    } on PlatformException catch (e) {
      if (mounted)
        setState(() {
          busy = false;
          error = switch (e.code) {
            'taken' => 'That username is already on this phone.',
            'denied' => 'Check your username and password.',
            _ => 'Could not open the save. Please try again.',
          };
        });
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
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
                const SizedBox(height: 150, child: Sprite(0, 'happy')),
                gap,
                panel([
                  title(create ? 'Create a local account' : 'Welcome back', 24),
                  gap,
                  TextField(
                    controller: user,
                    enabled: !busy,
                    autocorrect: false,
                    decoration: const InputDecoration(
                      labelText: 'Username',
                      prefixIcon: Icon(Icons.person_outline),
                    ),
                  ),
                  gap,
                  TextField(
                    controller: password,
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
                  if (error != null) ...[
                    gap,
                    Text(error!, style: const TextStyle(color: Colors.red)),
                  ],
                  gap,
                  FilledButton(
                    onPressed: busy ? null : submit,
                    child: Text(
                      busy
                          ? 'Opening…'
                          : create
                          ? 'Create account'
                          : 'Sign in',
                    ),
                  ),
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
                ]),
                const Text(
                  'Saved on this phone only. Uninstalling clears your data. Keep your password safe, as there is no online reset.',
                  textAlign: TextAlign.center,
                ),
                if (create)
                  const Text(
                    'The first account inherits any existing local progress.',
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
