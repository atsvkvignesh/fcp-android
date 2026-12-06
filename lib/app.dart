import 'package:material_ui/material_ui.dart';

import 'core/firebase_config.dart';
import 'core/prefs.dart';
import 'core/session.dart';
import 'features/login/login_page.dart';
import 'ui/kit.dart';
import 'ui/shell.dart';
import 'ui/theme.dart';

class FcpApp extends StatefulWidget {
  const FcpApp({super.key, this.problem});

  /// Set when Firebase could not start; the app then only shows what is wrong.
  final String? problem;

  @override
  State<FcpApp> createState() => _FcpAppState();
}

/// Light or dark: 'system' (follow the phone), 'light' or 'dark'. Remembered on this device.
final themeChoice = ValueNotifier<String>(FcpFirebase.demoParam('theme') ?? Prefs.theme);

class _FcpAppState extends State<FcpApp> with WidgetsBindingObserver {
  Session? session;

  @override
  void initState() {
    super.initState();
    if (widget.problem == null) session = Session();
    WidgetsBinding.instance.addObserver(this);
    themeChoice.addListener(_changed);
  }

  void _changed() => setState(() {});

  @override
  void didChangePlatformBrightness() => setState(() {});

  @override
  void dispose() {
    themeChoice.removeListener(_changed);
    WidgetsBinding.instance.removeObserver(this);
    session?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final systemDark = WidgetsBinding.instance.platformDispatcher.platformBrightness == Brightness.dark;
    final choice = themeChoice.value;
    Fcp.dark = choice == 'dark' || (choice == 'system' && systemDark);
    return MaterialApp(
      title: 'Fibro Coir',
      debugShowCheckedModeBanner: false,
      theme: fcpTheme(),
      // a new key redraws every screen in the new colours
      home: KeyedSubtree(
        key: ValueKey('look-${Fcp.dark}'),
        child: session == null ? _NotReady(widget.problem ?? '') : Scope(session: session!, child: const _Gate()),
      ),
    );
  }
}

/// Sign-in page, or the app, or why the account can't be used.
class _Gate extends StatelessWidget {
  const _Gate();

  @override
  Widget build(BuildContext context) {
    final s = Scope.of(context);
    if (s.loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator(strokeWidth: 2.5)));
    }
    if (s.user == null) return const LoginPage();
    final p = s.profile;
    if (p == null || !p.active) {
      return _Blocked(
        title: p == null ? 'Account not set up' : 'Account switched off',
        body: s.problem ??
            (p == null
                ? 'You signed in, but no access has been given to this user yet. Ask the admin.'
                : 'The admin has switched this user off. Ask the admin if this is a mistake.'),
      );
    }
    return const AppShell();
  }
}

class _Blocked extends StatelessWidget {
  const _Blocked({required this.title, required this.body});
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Panel(
              child: EmptyState(
                icon: Icons.lock_outline,
                title: title,
                body: body,
                action: OutlinedButton(onPressed: Auth.signOut, child: const Text('Sign out')),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _NotReady extends StatelessWidget {
  const _NotReady(this.problem);
  final String problem;

  @override
  Widget build(BuildContext context) {
    final notSet = problem == 'not-configured';
    return Scaffold(
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Panel(
              child: EmptyState(
                icon: notSet ? Icons.cloud_off_outlined : Icons.error_outline,
                title: notSet ? 'Not connected yet' : 'Could not start',
                body: notSet
                    ? 'This test build is not connected to the Fibro Coir database yet. A new build will be '
                        'ready once Firebase is set up.'
                    : problem,
              ),
            ),
          ),
        ),
      ),
      backgroundColor: Fcp.bg,
    );
  }
}
