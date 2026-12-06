import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/access.dart';
import '../../core/db.dart';
import '../../core/session.dart';
import '../../ui/kit.dart';
import '../../ui/theme.dart';

/// Admin: everyone who can sign in, and what each person may use.
class UsersPage extends StatelessWidget {
  const UsersPage({super.key});

  @override
  Widget build(BuildContext context) {
    final me = Scope.me(context);
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: Db.users.snapshots(),
      builder: (context, snap) {
        final users = (snap.data?.docs ?? const []).map(UserProfile.fromDoc).toList()
          ..sort((a, b) {
            if (a.active != b.active) return a.active ? -1 : 1;
            return a.name.toLowerCase().compareTo(b.name.toLowerCase());
          });
        final active = users.where((u) => u.active).length;
        return PageBody(children: [
          PageHeader(
            title: 'Users & access',
            subtitle: '$active active user${active == 1 ? '' : 's'} · each person sees only the modules you allow',
            actions: [
              FilledButton.icon(
                onPressed: () => showUserDialog(context, null),
                icon: const Icon(Icons.person_add_alt_1_outlined, size: 18),
                label: const Text('Add user'),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Panel(
            padding: EdgeInsets.zero,
            child: snap.hasError
                ? Padding(
                    padding: const EdgeInsets.all(16),
                    child: Notice(Auth.message(snap.error!), tone: Fcp.bad, soft: Fcp.badSoft, icon: Icons.error_outline),
                  )
                : !snap.hasData
                    ? const Busy()
                    : SimpleTable(
                        columns: const ['Name', 'Role', 'Access', 'Status'],
                        flex: const [4, 2, 7, 2],
                        minWidth: 820,
                        onTap: (i) => showUserDialog(context, users[i]),
                        rows: [
                          for (final u in users)
                            [
                              Row(children: [
                                Avatar(u.initials, size: 32),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                    Text(u.name + (u.uid == me.uid ? ' (you)' : ''),
                                        overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600)),
                                    Text('@${u.username}', style: const TextStyle(color: Fcp.muted, fontSize: 12.5)),
                                  ]),
                                ),
                              ]),
                              u.isAdmin ? const Tag.info('Admin') : const Tag('Staff'),
                              _AccessChips(u),
                              u.active ? const Tag.good('Active') : const Tag.bad('Off'),
                            ],
                        ],
                      ),
          ),
          const SizedBox(height: 12),
          const Text('Tap a person to change their access or switch them off.', style: TextStyle(color: Fcp.muted, fontSize: 12.5)),
        ]);
      },
    );
  }
}

class _AccessChips extends StatelessWidget {
  const _AccessChips(this.u);
  final UserProfile u;

  @override
  Widget build(BuildContext context) {
    if (u.isAdmin) return const Text('Everything', style: TextStyle(color: Fcp.muted));
    final given = [for (final m in Module.values) if (u.level(m) != Level.none) m];
    if (given.isEmpty) return const Text('No modules yet', style: TextStyle(color: Fcp.faint));
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Wrap(spacing: 6, runSpacing: 6, children: [
        for (final m in given)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(border: Border.all(color: Fcp.line), borderRadius: BorderRadius.circular(6)),
            child: Text('${m.title} · ${u.level(m).label}', style: const TextStyle(fontSize: 12)),
          ),
      ]),
    );
  }
}

/// Add a user (existing == null) or change one.
Future<void> showUserDialog(BuildContext context, UserProfile? existing) async {
  final me = Scope.me(context);
  final name = TextEditingController(text: existing?.name ?? '');
  final username = TextEditingController(text: existing?.username ?? '');
  final password = TextEditingController();
  var role = existing?.role ?? 'user';
  var active = existing?.active ?? true;
  final perms = <String, Level>{for (final m in Module.values) m.key: existing?.perms[m.key] ?? Level.none};
  String? err;
  var working = false;
  final isMe = existing?.uid == me.uid;

  await showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (c) => StatefulBuilder(builder: (c, setS) {
      Future<void> save() async {
        if (name.text.trim().isEmpty) return setS(() => err = 'Enter the person\'s name.');
        if (existing == null) {
          if (!Auth.validUsername(username.text)) return setS(() => err = 'User name: ${Auth.usernameRule}');
          if (password.text.length < 6) return setS(() => err = 'Password needs at least 6 characters.');
        }
        setS(() {
          working = true;
          err = null;
        });
        final data = <String, dynamic>{
          'name': name.text.trim(),
          'role': role,
          'active': active,
          'perms': UserProfile.permsToMap(perms),
          'updatedAt': FieldValue.serverTimestamp(),
          'updatedBy': me.uid,
        };
        try {
          if (existing == null) {
            final uid = await Auth.createLogin(username.text, password.text);
            await Db.users.doc(uid).set({
              ...data,
              'username': Auth.clean(username.text),
              'createdAt': FieldValue.serverTimestamp(),
              'createdBy': me.uid,
            });
          } else {
            await Db.users.doc(existing.uid).update(data);
          }
          if (c.mounted) Navigator.pop(c);
          if (context.mounted) {
            toast(context, existing == null ? 'User added. Give them the user name and password.' : 'Changes saved.');
          }
        } catch (e) {
          setS(() {
            working = false;
            err = Auth.message(e);
          });
        }
      }

      final admin = role == 'admin';
      return AlertDialog(
        title: Text(existing == null ? 'Add user' : 'Edit ${existing.name}'),
        content: SizedBox(
          width: 560,
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(child: LabeledField(label: 'Full name', child: TextField(controller: name))),
                const SizedBox(width: 12),
                Expanded(
                  child: LabeledField(
                    label: 'User name',
                    child: TextField(
                      controller: username,
                      enabled: existing == null,
                      autocorrect: false,
                      decoration: InputDecoration(hintText: 'e.g. selvarani', fillColor: existing == null ? Colors.white : Fcp.bg),
                    ),
                  ),
                ),
              ]),
              if (existing == null) ...[
                const SizedBox(height: 12),
                LabeledField(
                  label: 'Password',
                  help: 'At least 6 characters. Tell the person; they can change it under My account.',
                  child: TextField(controller: password),
                ),
              ],
              const SizedBox(height: 16),
              LabeledField(
                label: 'Role',
                child: SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(value: 'user', label: Text('Staff'), icon: Icon(Icons.badge_outlined, size: 18)),
                    ButtonSegment(value: 'admin', label: Text('Admin'), icon: Icon(Icons.admin_panel_settings_outlined, size: 18)),
                  ],
                  selected: {role},
                  showSelectedIcon: false,
                  onSelectionChanged: isMe ? null : (s) => setS(() => role = s.first),
                ),
              ),
              const SizedBox(height: 16),
              const Text('Access per module', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
              const SizedBox(height: 4),
              Text(
                admin
                    ? 'Admins can use every module and manage users.'
                    : 'Enter only: adds entries, sees just their own. View only: sees all records and reports. '
                        'Enter & view: both. Manage: also edits, deletes and sets the module up.',
                style: const TextStyle(fontSize: 12, color: Fcp.muted),
              ),
              const SizedBox(height: 8),
              Container(
                decoration: BoxDecoration(border: Border.all(color: Fcp.line), borderRadius: BorderRadius.circular(8)),
                child: Column(children: [
                  for (var i = 0; i < Module.values.length; i++)
                    Container(
                      decoration: BoxDecoration(border: i == 0 ? null : const Border(top: BorderSide(color: Fcp.line))),
                      padding: const EdgeInsets.fromLTRB(12, 6, 8, 6),
                      child: Row(children: [
                        Icon(Module.values[i].icon, size: 18, color: Fcp.muted),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            Module.values[i].title + (Module.values[i].ready ? '' : '  (coming)'),
                            style: const TextStyle(fontSize: 13.5),
                          ),
                        ),
                        SizedBox(
                          width: 160,
                          child: DropdownButtonFormField<Level>(
                            key: ValueKey('${Module.values[i].key}-$admin'),
                            initialValue: admin ? Level.manage : perms[Module.values[i].key],
                            isExpanded: true,
                            items: [for (final l in Level.values) DropdownMenuItem(value: l, child: Text(l.label))],
                            onChanged: admin ? null : (v) => setS(() => perms[Module.values[i].key] = v ?? Level.none),
                          ),
                        ),
                      ]),
                    ),
                ]),
              ),
              if (existing != null) ...[
                const SizedBox(height: 16),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Can sign in'),
                  subtitle: const Text('Switch off to block this person at once. Their past entries stay.'),
                  value: active,
                  onChanged: isMe ? null : (v) => setS(() => active = v),
                ),
                const Notice(
                  'To reset a forgotten password: for now, switch this user off and add them again with a new user name. '
                  'Admin password reset comes with the server script.',
                  icon: Icons.key_outlined,
                ),
              ],
              if (err != null) ...[
                const SizedBox(height: 12),
                Notice(err!, tone: Fcp.bad, soft: Fcp.badSoft, icon: Icons.error_outline),
              ],
            ]),
          ),
        ),
        actions: [
          TextButton(onPressed: working ? null : () => Navigator.pop(c), child: const Text('Cancel')),
          FilledButton(onPressed: working ? null : save, child: Text(working ? 'Saving…' : (existing == null ? 'Add user' : 'Save'))),
        ],
      );
    }),
  );
}
