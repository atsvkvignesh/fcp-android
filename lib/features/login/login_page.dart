import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/db.dart';
import '../../core/session.dart';
import '../../ui/kit.dart';
import '../../ui/theme.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final user = TextEditingController();
  final pass = TextEditingController();
  final passFocus = FocusNode();
  bool hide = true;
  bool busy = false;
  String? error;

  @override
  void dispose() {
    user.dispose();
    pass.dispose();
    passFocus.dispose();
    super.dispose();
  }

  Future<void> _signIn() async {
    if (user.text.trim().isEmpty || pass.text.isEmpty) {
      setState(() => error = 'Enter your user name and password.');
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await Auth.signIn(user.text, pass.text);
    } catch (e) {
      if (mounted) setState(() => error = Auth.message(e));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _firstAdmin() async {
    final name = TextEditingController();
    final u = TextEditingController();
    final p = TextEditingController();
    String? err;
    var working = false;
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (c) => StatefulBuilder(builder: (c, setS) {
        Future<void> go() async {
          if (name.text.trim().isEmpty) return setS(() => err = 'Enter your name.');
          if (!Auth.validUsername(u.text)) return setS(() => err = 'User name: ${Auth.usernameRule}');
          if (p.text.length < 6) return setS(() => err = 'Password needs at least 6 characters.');
          setS(() {
            working = true;
            err = null;
          });
          try {
            await Auth.createFirstAdmin(name.text, u.text, p.text);
            if (c.mounted) Navigator.pop(c);
          } catch (e) {
            setS(() {
              working = false;
              err = Auth.message(e);
            });
          }
        }

        return AlertDialog(
          title: const Text('Create the admin account'),
          content: SizedBox(
            width: 400,
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              const Text('This is the first sign-in. The admin adds everyone else and decides what each person can use.',
                  style: TextStyle(color: Fcp.muted)),
              const SizedBox(height: 16),
              TextField(controller: name, decoration: const InputDecoration(labelText: 'Your name')),
              const SizedBox(height: 12),
              TextField(controller: u, decoration: const InputDecoration(labelText: 'User name', helperText: Auth.usernameRule)),
              const SizedBox(height: 12),
              TextField(controller: p, obscureText: true, decoration: const InputDecoration(labelText: 'Password')),
              if (err != null) ...[
                const SizedBox(height: 12),
                Text(err!, style: const TextStyle(color: Fcp.bad)),
              ],
            ]),
          ),
          actions: [
            TextButton(onPressed: working ? null : () => Navigator.pop(c), child: const Text('Cancel')),
            FilledButton(onPressed: working ? null : go, child: Text(working ? 'Creating…' : 'Create admin')),
          ],
        );
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 900;
    final form = ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 400),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (!wide) ...[
          const _Logo(dark: false),
          const SizedBox(height: 28),
        ],
        const Text('Sign in', style: TextStyle(fontSize: 26, fontWeight: FontWeight.w700, color: Fcp.text)),
        const SizedBox(height: 6),
        const Text('Use the user name and password the admin gave you.', style: TextStyle(color: Fcp.muted)),
        const SizedBox(height: 24),
        LabeledField(
          label: 'User name',
          child: TextField(
            controller: user,
            autocorrect: false,
            enableSuggestions: false,
            textInputAction: TextInputAction.next,
            autofillHints: const [AutofillHints.username],
            decoration: const InputDecoration(prefixIcon: Icon(Icons.person_outline, size: 20), hintText: 'e.g. selvarani'),
            onSubmitted: (_) => passFocus.requestFocus(),
          ),
        ),
        const SizedBox(height: 16),
        LabeledField(
          label: 'Password',
          child: TextField(
            controller: pass,
            focusNode: passFocus,
            obscureText: hide,
            autofillHints: const [AutofillHints.password],
            decoration: InputDecoration(
              prefixIcon: const Icon(Icons.lock_outline, size: 20),
              suffixIcon: IconButton(
                tooltip: hide ? 'Show password' : 'Hide password',
                icon: Icon(hide ? Icons.visibility_outlined : Icons.visibility_off_outlined, size: 20),
                onPressed: () => setState(() => hide = !hide),
              ),
            ),
            onSubmitted: (_) => _signIn(),
          ),
        ),
        if (error != null) ...[
          const SizedBox(height: 14),
          Notice(error!, tone: Fcp.bad, soft: Fcp.badSoft, icon: Icons.error_outline),
        ],
        const SizedBox(height: 20),
        FilledButton(
          onPressed: busy ? null : _signIn,
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
          child: Text(busy ? 'Signing in…' : 'Sign in'),
        ),
        const SizedBox(height: 16),
        StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
          stream: Db.setup.snapshots(),
          builder: (c, s) {
            if (s.hasData && !s.data!.exists) {
              return TextButton(onPressed: _firstAdmin, child: const Text('First time? Create the admin account'));
            }
            return const SizedBox();
          },
        ),
        const SizedBox(height: 8),
        const Center(child: Tag.warn('Test build')),
      ]),
    );
    if (!wide) {
      return Scaffold(
        backgroundColor: Colors.white,
        body: SafeArea(child: Center(child: SingleChildScrollView(padding: const EdgeInsets.all(24), child: form))),
      );
    }
    return Scaffold(
      body: Row(children: [
        Expanded(
          flex: 5,
          child: Container(
            color: Fcp.navy,
            padding: const EdgeInsets.all(48),
            child: const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              _Logo(dark: true),
              Spacer(),
              Text('Operations, in one place.',
                  style: TextStyle(color: Colors.white, fontSize: 34, fontWeight: FontWeight.w700, height: 1.2)),
              SizedBox(height: 14),
              Text('EC readings, husk purchase, fuel, stock and attendance for Fibro Coir Products and '
                  'Vignesh Coir Products.',
                  style: TextStyle(color: Fcp.navyText, fontSize: 16, height: 1.5)),
              SizedBox(height: 28),
              _Point('Each person sees only what the admin allows'),
              _Point('Entries save without signal and send themselves later'),
              _Point('Works on Android, and in a browser on iPhone and computer'),
              Spacer(),
              Text('Fibro Coir Products · Pollachi', style: TextStyle(color: Fcp.navyMuted, fontSize: 12.5)),
            ]),
          ),
        ),
        Expanded(
          flex: 6,
          child: Container(color: Colors.white, alignment: Alignment.center, padding: const EdgeInsets.all(32), child: form),
        ),
      ]),
    );
  }
}

class _Logo extends StatelessWidget {
  const _Logo({required this.dark});
  final bool dark;

  @override
  Widget build(BuildContext context) {
    return Row(mainAxisSize: MainAxisSize.min, children: [
      Container(
        width: 40,
        height: 40,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: Fcp.brand, borderRadius: BorderRadius.circular(10)),
        child: const Text('FC', style: TextStyle(color: Fcp.navy, fontWeight: FontWeight.w800, fontSize: 16)),
      ),
      const SizedBox(width: 12),
      Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        Text('Fibro Coir', style: TextStyle(color: dark ? Colors.white : Fcp.text, fontWeight: FontWeight.w700, fontSize: 18)),
        Text('Operations', style: TextStyle(color: dark ? Fcp.navyMuted : Fcp.muted, fontSize: 12.5)),
      ]),
    ]);
  }
}

class _Point extends StatelessWidget {
  const _Point(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(children: [
        const Icon(Icons.check_circle, size: 18, color: Fcp.brand),
        const SizedBox(width: 10),
        Expanded(child: Text(text, style: const TextStyle(color: Colors.white, fontSize: 14.5))),
      ]),
    );
  }
}
