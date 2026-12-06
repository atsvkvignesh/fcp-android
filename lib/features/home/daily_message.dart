import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/db.dart';
import '../../core/firebase_config.dart';
import '../../core/prefs.dart';
import '../../core/session.dart';
import '../../ui/kit.dart';
import '../../ui/theme.dart';

/// Today's message: config/daily = {date, text, author, source, custom}.
/// The FCP Bridge script fetches a new one from the internet every morning; an admin can write their own.
class DailyMessage {
  const DailyMessage(this.text, this.author, this.source);
  final String text;
  final String author;
  final String source;

  String get key => '${Ist.today()}|${text.hashCode}';

  /// Used when nothing came from the internet today (no signal, or the script isn't set up).
  static const _fallback = <(String, String)>[
    ('The only way to do great work is to love what you do.', 'Steve Jobs'),
    ('We are what we repeatedly do. Excellence, then, is not an act, but a habit.', 'Will Durant'),
    ('Well done is better than well said.', 'Benjamin Franklin'),
    ('Success is the sum of small efforts, repeated day in and day out.', 'Robert Collier'),
    ('It is not what we do once in a while that shapes our lives, but what we do consistently.', 'Tony Robbins'),
    ('Motivation is what gets you started. Habit is what keeps you going.', 'Jim Ryun'),
    ('Nothing will work unless you do.', 'Maya Angelou'),
    ('Hard work beats talent when talent does not work hard.', 'Tim Notke'),
    ('A river cuts through rock not because of its power, but because of its persistence.', 'Jim Watkins'),
    ('Small deeds done are better than great deeds planned.', 'Peter Marshall'),
    ('Do what you can, with what you have, where you are.', 'Theodore Roosevelt'),
    ('Effort brings wealth; the lack of effort lets poverty in.', 'Thirukkural 616'),
    ('Do not lose heart thinking a task is too hard. Effort brings greatness.', 'Thirukkural 611'),
    ('Even when fate is against it, effort pays the wage of honest toil.', 'Thirukkural 619'),
    ('Those who work on without slackening and without tiring will see even fate step aside.', 'Thirukkural 620'),
    ('A careful EC reading today saves a rejected container next month.', ''),
    ('Good coco peat is made the same way every day: the same checks, the same care.', ''),
    ('One clean, honest entry is worth more than ten rushed ones.', ''),
    ('Quality is decided in small moments: a washed block, a checked bag, a correct label.', ''),
    ('Work done together with a smile is work done better. Enjoy the day.', ''),
    ('Our buyers abroad never meet us. They meet our care in every bag we pack.', ''),
    ('Consistency beats speed: the same good work today, tomorrow and next month.', ''),
    ('Clean yard, clean data, clean product. Each one makes the next one easier.', ''),
    ('Notice something that could be better? Saying it out loud is part of the job.', ''),
  ];

  static DailyMessage fallbackFor(String day) {
    final d = Ist.parse(day);
    final n = d.difference(DateTime.utc(d.year)).inDays + d.year;
    final f = _fallback[n % _fallback.length];
    return DailyMessage(f.$1, f.$2, '');
  }

  static DailyMessage? fromDoc(Map<String, dynamic>? m, String day) {
    if (m == null || m['date'] != day) return null;
    final t = (m['text'] ?? '').toString().trim();
    if (t.isEmpty) return null;
    return DailyMessage(t, (m['author'] ?? '').toString().trim(), (m['source'] ?? '').toString());
  }

  /// Today's message: from Firebase if there is one for today, otherwise from the built-in list.
  static Future<DailyMessage> today() async {
    final day = Ist.today();
    try {
      final d = await Db.daily.get().timeout(const Duration(seconds: 5));
      return fromDoc(d.data(), day) ?? fallbackFor(day);
    } catch (_) {
      return fallbackFor(day);
    }
  }

  /// Shows today's message once a day on this device (again if the admin changes it later that day).
  static Future<void> showIfNew(BuildContext context) async {
    if (FcpFirebase.useEmulator && FcpFirebase.demoParam('daily') != 'on') return;
    final m = await today();
    if (Prefs.dailySeen == m.key || !context.mounted) return;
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
                child: const Icon(Icons.wb_sunny_outlined, size: 22, color: Color(0xFF0F1B2D)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Shree has something to tell you',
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
            if (m.source.isNotEmpty && m.source != 'Shree') ...[
              const SizedBox(height: 14),
              Text('Found today on ${m.source}', style: TextStyle(fontSize: 11, color: Fcp.faint)),
            ],
          ]),
        ),
        actions: [
          FilledButton(onPressed: () => Navigator.pop(c), child: const Text('Let\'s start the day')),
        ],
      ),
    );
  }
}

/// Dashboard card for admins: today's message, show it again, or write your own.
class DailyMessagePanel extends StatelessWidget {
  const DailyMessagePanel({super.key});

  Future<void> _write(BuildContext context, DailyMessage current) async {
    final me = Scope.me(context);
    final text = TextEditingController(text: current.source == 'Shree' ? current.text : '');
    final author = TextEditingController(text: current.source == 'Shree' ? current.author : me.name.split(' ').first);
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Today\'s message'),
        content: SizedBox(
          width: 460,
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('Everyone sees it the next time they open the app today. Tomorrow a new one comes from the internet.',
                style: TextStyle(color: Fcp.muted)),
            const SizedBox(height: 14),
            TextField(controller: text, minLines: 3, maxLines: 6, maxLength: 400, decoration: const InputDecoration(hintText: 'Write the message')),
            const SizedBox(height: 8),
            TextField(controller: author, decoration: const InputDecoration(labelText: 'Signed by')),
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
        'source': 'Shree',
        'custom': true,
        'at': FieldValue.serverTimestamp(),
        'by': me.uid,
      }).timeout(const Duration(seconds: 15));
      if (context.mounted) toast(context, 'Today\'s message is set.');
    } catch (e) {
      if (context.mounted) toast(context, 'Not saved: ${Auth.message(e)}', bad: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final day = Ist.today();
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: Db.daily.snapshots(),
      builder: (context, snap) {
        final fromDb = DailyMessage.fromDoc(snap.data?.data(), day);
        final m = fromDb ?? DailyMessage.fallbackFor(day);
        final where = fromDb == null
            ? 'From the built-in list (nothing fetched from the internet today yet)'
            : m.source == 'Shree'
                ? 'Written by you today'
                : 'Fetched from the internet this morning';
        return Panel(
          title: 'Today\'s message',
          subtitle: where,
          trailing: Wrap(spacing: 4, children: [
            TextButton(onPressed: () => DailyMessage.show(context, m), child: const Text('Preview')),
            TextButton(onPressed: () => _write(context, m), child: const Text('Write my own')),
          ]),
          child: Text('“${m.text}”${m.author.isEmpty ? '' : '  — ${m.author}'}',
              style: TextStyle(fontStyle: FontStyle.italic, color: Fcp.text, height: 1.4)),
        );
      },
    );
  }
}
