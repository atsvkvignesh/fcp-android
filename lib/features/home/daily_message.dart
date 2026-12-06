import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/db.dart';
import '../../core/firebase_config.dart';
import '../../core/prefs.dart';
import '../../core/session.dart';
import '../../ui/kit.dart';
import '../../ui/theme.dart';

/// A message from Shree (an admin) for today: config/daily = {date, text, author}.
/// Shown once to each person the first time they open the app that day. No message, no pop-up.
class DailyMessage {
  const DailyMessage(this.text, this.author);
  final String text;
  final String author;

  String get key => '${Ist.today()}|${text.hashCode}';

  static DailyMessage? fromDoc(Map<String, dynamic>? m, String day) {
    if (m == null || m['date'] != day) return null;
    // only messages an admin wrote in the app (they carry `by`); quotes from the old bridge script are ignored
    if ((m['by'] ?? '').toString().isEmpty) return null;
    final t = (m['text'] ?? '').toString().trim();
    if (t.isEmpty) return null;
    return DailyMessage(t, (m['author'] ?? '').toString().trim());
  }

  /// Today's message, if an admin wrote one.
  static Future<DailyMessage?> today() async {
    try {
      final d = await Db.daily.get().timeout(const Duration(seconds: 5));
      return fromDoc(d.data(), Ist.today());
    } catch (_) {
      return null;
    }
  }

  /// Shows today's message once on this device (again if it is changed later that day).
  static Future<void> showIfNew(BuildContext context) async {
    if (FcpFirebase.useEmulator && FcpFirebase.demoParam('daily') != 'on') return;
    final m = await today();
    if (m == null || Prefs.dailySeen == m.key || !context.mounted) return;
    await Prefs.setDailySeen(m.key);
    if (context.mounted) await show(context, m);
  }

  static Future<void> show(BuildContext context, DailyMessage m) {
    return showDialog<void>(
      context: context,
      builder: (c) => AlertDialog(
        contentPadding: const EdgeInsets.fromLTRB(24, 24, 24, 8),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Container(
                width: 40,
                height: 40,
                alignment: Alignment.center,
                decoration: const BoxDecoration(color: Fcp.brand, shape: BoxShape.circle),
                child: const Icon(Icons.campaign_outlined, size: 22, color: Color(0xFF0F1B2D)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${m.author.isEmpty ? 'Shree' : m.author} has something to tell you',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: Fcp.text)),
                  const SizedBox(height: 2),
                  Text(Ist.pretty(Ist.today()), style: TextStyle(fontSize: 12.5, color: Fcp.muted)),
                ]),
              ),
            ]),
            const SizedBox(height: 20),
            Container(
              padding: const EdgeInsets.fromLTRB(14, 4, 4, 4),
              decoration: const BoxDecoration(border: Border(left: BorderSide(color: Fcp.brand, width: 3))),
              child: Text(m.text,
                  style: TextStyle(fontSize: 17, height: 1.45, fontStyle: FontStyle.italic, color: Fcp.text)),
            ),
            if (m.author.isNotEmpty) ...[
              const SizedBox(height: 10),
              Padding(
                padding: const EdgeInsets.only(left: 17),
                child: Text('— ${m.author}', style: TextStyle(color: Fcp.muted, fontWeight: FontWeight.w500)),
              ),
            ],
          ]),
        ),
        actions: [
          FilledButton(onPressed: () => Navigator.pop(c), child: const Text('OK')),
        ],
      ),
    );
  }
}

/// Dashboard card for admins: send a message to everyone for today, change it or take it back.
class DailyMessagePanel extends StatelessWidget {
  const DailyMessagePanel({super.key});

  Future<void> _write(BuildContext context, DailyMessage? current) async {
    final me = Scope.me(context);
    final text = TextEditingController(text: current?.text ?? '');
    final author = TextEditingController(text: current?.author ?? me.name.split(' ').first);
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Message to everyone'),
        content: SizedBox(
          width: 460,
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('It pops up once for each person the next time they open the app today.',
                style: TextStyle(color: Fcp.muted)),
            const SizedBox(height: 14),
            TextField(controller: text, minLines: 3, maxLines: 6, maxLength: 400, autofocus: true,
                decoration: const InputDecoration(hintText: 'Write the message')),
            const SizedBox(height: 8),
            TextField(controller: author, decoration: const InputDecoration(labelText: 'From')),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Send to everyone')),
        ],
      ),
    );
    if (ok != true || text.text.trim().isEmpty) return;
    try {
      await Db.daily.set({
        'date': Ist.today(),
        'text': text.text.trim(),
        'author': author.text.trim(),
        'at': FieldValue.serverTimestamp(),
        'by': me.uid,
      }).timeout(const Duration(seconds: 15));
      if (context.mounted) toast(context, 'Message sent. Everyone sees it on their next open today.');
    } catch (e) {
      if (context.mounted) toast(context, 'Not sent: ${Auth.message(e)}', bad: true);
    }
  }

  Future<void> _remove(BuildContext context) async {
    if (!await confirm(context, 'Take back today\'s message?', 'People who have not opened the app yet will not see it.',
        yes: 'Take back')) {
      return;
    }
    try {
      await Db.daily.set({'date': '', 'text': '-', 'author': '', 'at': FieldValue.serverTimestamp()})
          .timeout(const Duration(seconds: 15));
    } catch (e) {
      if (context.mounted) toast(context, 'Not changed: ${Auth.message(e)}', bad: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: Db.daily.snapshots(),
      builder: (context, snap) {
        final m = DailyMessage.fromDoc(snap.data?.data(), Ist.today());
        return Panel(
          title: 'Message to everyone',
          subtitle: m == null ? 'Nothing sent today. Write one and it pops up once for each person.' : 'Sent today',
          trailing: Wrap(spacing: 4, children: [
            if (m != null) TextButton(onPressed: () => DailyMessage.show(context, m), child: const Text('Preview')),
            if (m != null) TextButton(onPressed: () => _remove(context), child: const Text('Take back')),
            TextButton(onPressed: () => _write(context, m), child: Text(m == null ? 'Write a message' : 'Change')),
          ]),
          child: m == null
              ? Text('No message today.', style: TextStyle(color: Fcp.muted))
              : Text('“${m.text}”${m.author.isEmpty ? '' : '  — ${m.author}'}',
                  style: TextStyle(fontStyle: FontStyle.italic, color: Fcp.text, height: 1.4)),
        );
      },
    );
  }
}
