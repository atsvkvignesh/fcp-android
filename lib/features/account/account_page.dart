import 'package:material_ui/material_ui.dart';

import '../../app.dart';
import '../../core/access.dart';
import '../../core/prefs.dart';
import '../../core/session.dart';
import '../../ui/kit.dart';
import '../../ui/theme.dart';

/// The signed-in person: who they are, what they can use, change password, sign out.
class AccountPage extends StatefulWidget {
  const AccountPage({super.key});

  @override
  State<AccountPage> createState() => _AccountPageState();
}

class _AccountPageState extends State<AccountPage> {
  final current = TextEditingController();
  final next = TextEditingController();
  final again = TextEditingController();
  bool busy = false;

  @override
  void dispose() {
    current.dispose();
    next.dispose();
    again.dispose();
    super.dispose();
  }

  Future<void> _change() async {
    if (next.text.length < 6) return toast(context, 'New password needs at least 6 characters.', bad: true);
    if (next.text != again.text) return toast(context, 'The two new passwords are not the same.', bad: true);
    setState(() => busy = true);
    try {
      await Auth.changeMyPassword(current.text, next.text);
      current.clear();
      next.clear();
      again.clear();
      toast(context, 'Password changed.');
    } catch (e) {
      toast(context, Auth.message(e), bad: true);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final me = Scope.me(context);
    final profile = Panel(
      title: 'Profile',
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Avatar(me.initials, size: 52),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(me.name, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
              const SizedBox(height: 2),
              Text('@${me.username}', style: TextStyle(color: Fcp.muted)),
            ]),
          ),
          me.isAdmin ? const Tag.info('Admin') : const Tag('Staff'),
        ]),
        const SizedBox(height: 20),
        const Text('Your access', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
        const SizedBox(height: 8),
        for (final m in Module.values)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: Row(children: [
              Icon(m.icon, size: 18, color: Fcp.muted),
              const SizedBox(width: 10),
              Expanded(child: Text(m.title)),
              Text(me.level(m).label,
                  style: TextStyle(color: me.level(m) == Level.none ? Fcp.faint : Fcp.text, fontWeight: FontWeight.w500)),
            ]),
          ),
        const SizedBox(height: 16),
        OutlinedButton.icon(onPressed: Auth.signOut, icon: const Icon(Icons.logout, size: 18), label: const Text('Sign out')),
      ]),
    );
    final look = Panel(
      title: 'Appearance',
      subtitle: 'Saved on this device',
      child: ValueListenableBuilder<String>(
        valueListenable: themeChoice,
        builder: (c, v, _) => SegmentedButton<String>(
          segments: const [
            ButtonSegment(value: 'system', label: Text('Phone setting'), icon: Icon(Icons.brightness_auto_outlined, size: 18)),
            ButtonSegment(value: 'light', label: Text('Light'), icon: Icon(Icons.light_mode_outlined, size: 18)),
            ButtonSegment(value: 'dark', label: Text('Dark'), icon: Icon(Icons.dark_mode_outlined, size: 18)),
          ],
          selected: {v},
          showSelectedIcon: false,
          onSelectionChanged: (s) {
            Prefs.setTheme(s.first);
            themeChoice.value = s.first;
          },
        ),
      ),
    );
    final password = Panel(
      title: 'Change password',
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        LabeledField(label: 'Current password', child: TextField(controller: current, obscureText: true)),
        const SizedBox(height: 12),
        LabeledField(label: 'New password', child: TextField(controller: next, obscureText: true)),
        const SizedBox(height: 12),
        LabeledField(label: 'New password again', child: TextField(controller: again, obscureText: true)),
        const SizedBox(height: 16),
        Align(
          alignment: Alignment.centerRight,
          child: FilledButton(onPressed: busy ? null : _change, child: Text(busy ? 'Saving…' : 'Change password')),
        ),
      ]),
    );
    return PageBody(maxWidth: 1000, children: [
      const PageHeader(title: 'My account'),
      const SizedBox(height: 20),
      if (isWide(context))
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: profile),
          const SizedBox(width: 16),
          Expanded(child: Column(children: [look, const SizedBox(height: 16), password])),
        ])
      else ...[
        look,
        const SizedBox(height: 16),
        profile,
        const SizedBox(height: 16),
        password,
      ],
    ]);
  }
}
