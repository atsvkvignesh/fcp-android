import 'package:fcp_crm/core/access.dart';
import 'package:fcp_crm/core/db.dart';
import 'package:fcp_crm/features/ec/ec_data.dart';
import 'package:fcp_crm/features/home/daily_message.dart';
import 'package:flutter_test/flutter_test.dart';

EcReading r(String point, double ec, {double limit = 0.7, String date = '2026-12-06', String time = '10:00'}) => EcReading(
      id: '$point$ec$time',
      date: date,
      time: time,
      sampleNo: '1',
      point: point,
      yard: point == 'Yard' ? 'Balan L Bed' : '',
      condition: '',
      ec: ec,
      limit: limit,
      by: 'u1',
      byName: 'Test',
    );

void main() {
  test('India dates', () {
    expect(Ist.shift('2026-12-31', 1), '2027-01-01');
    expect(Ist.shift('2026-03-01', -1), '2026-02-28');
    expect(Ist.pretty('2026-12-06'), '6 Dec 2026');
    expect(Ist.daysBetween('2026-12-01', '2026-12-06'), 5);
  });

  test('number display', () {
    expect(num3(0.70), '0.7');
    expect(num3(1.125), '1.125');
    expect(num3(3), '3');
    expect(num3(null), '–');
  });

  test('EC stats and over limit', () {
    final rows = [r('Belt', 0.65), r('Belt', 0.75), r('Block', 1.2, limit: 1.1)];
    final s = EcStats.of(rows);
    expect(s.n, 3);
    expect(s.over, 2);
    expect(s.max, 1.2);
    expect(s.avg, 0.867);
    final by = EcStats.by(rows, (x) => x.point);
    expect(by['Belt']!.n, 2);
    expect(by['Block']!.over, 1);
  });

  test('config defaults and parsing', () {
    final c = EcConfig.from({'limits': {'Belt': 0.8}, 'yards': ['A', ' '], 'conditions': []});
    expect(c.limit('Belt'), 0.8);
    expect(c.limit('Block'), 1.1);
    expect(c.yards, ['A']);
    expect(c.conditions, EcConfig.defaults.conditions);
  });

  test('access levels', () {
    final u = UserProfile(uid: 'x', username: 'a', name: 'Anu Priya', role: 'user', active: true, perms: {'ec': Level.enter, 'stock': Level.view});
    expect(u.canEnter(Module.ec), true);
    expect(u.canView(Module.ec), false);
    expect(u.canManage(Module.ec), false);
    expect(u.canView(Module.stock), true);
    expect(u.canEnter(Module.stock), false);
    expect(u.hasAny(Module.fuel), false);
    expect(u.initials, 'AP');
    final both = UserProfile(uid: 'z', username: 'c', name: 'C', role: 'user', active: true, perms: {'ec': Level.both});
    expect(both.canEnter(Module.ec) && both.canView(Module.ec) && !both.canManage(Module.ec), true);
    final off = UserProfile(uid: 'y', username: 'b', name: 'B', role: 'admin', active: false, perms: {});
    expect(off.canView(Module.ec), false);
  });

  test('message to everyone: only today\'s, only when written', () {
    final m = DailyMessage.fromDoc({'date': '2026-12-06', 'text': ' Do it well. ', 'author': 'Shree', 'by': 'u1'}, '2026-12-06');
    expect(DailyMessage.fromDoc({'date': '2026-12-06', 'text': 'A quote', 'author': 'X', 'source': 'Wikiquote'}, '2026-12-06'), isNull);
    expect(m!.text, 'Do it well.');
    expect(DailyMessage.fromDoc({'date': '2026-12-05', 'text': 'old'}, '2026-12-06'), isNull);
    expect(DailyMessage.fromDoc(null, '2026-12-06'), isNull);
    expect(DailyMessage.fromDoc({'date': '', 'text': '-'}, '2026-12-06'), isNull);
  });
}
