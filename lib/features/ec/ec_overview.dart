import 'package:material_ui/material_ui.dart';

import '../../core/db.dart';
import '../../core/firebase_config.dart';
import '../../core/session.dart';
import '../../ui/chart.dart';
import '../../ui/kit.dart';
import '../../ui/theme.dart';
import 'ec_data.dart';
import 'ec_module.dart';
import 'ec_widgets.dart';

/// Figures, charts and tables for the chosen dates.
class EcOverview extends StatefulWidget {
  const EcOverview({super.key, required this.config, required this.range});
  final EcConfig config;
  final EcRange range;

  @override
  State<EcOverview> createState() => _EcOverviewState();
}

class _EcOverviewState extends State<EcOverview> {
  String area = FcpFirebase.demoParam('area') ?? 'hall'; // hall or yards
  String? yard; // narrows the Yards view to one yard

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.range,
      builder: (context, _) {
        final range = widget.range;
        return StreamBuilder<List<EcReading>>(
          stream: EcRepo.range(range.from, range.to),
          builder: (context, snap) {
            final all = snap.data ?? const <EcReading>[];
            final people = (all.map((r) => r.byName).where((n) => n.isNotEmpty).toSet().toList())..sort();
            final rows = range.person.isEmpty ? all : all.where((r) => r.byName == range.person).toList();
            return PageBody(children: [
              RangeBar(range: range, people: people),
              const SizedBox(height: 16),
              if (snap.hasError)
                Notice(Auth.message(snap.error!), tone: Fcp.bad, soft: Fcp.badSoft, icon: Icons.error_outline)
              else if (!snap.hasData)
                const Busy(height: 240)
              else ...[
                _kpis(rows),
                const SizedBox(height: 16),
                Align(
                  alignment: Alignment.centerLeft,
                  child: SegmentedButton<String>(
                    segments: const [
                      ButtonSegment(value: 'hall', label: Text('Machine hall'), icon: Icon(Icons.precision_manufacturing_outlined, size: 18)),
                      ButtonSegment(value: 'yards', label: Text('Yards'), icon: Icon(Icons.grass_outlined, size: 18)),
                    ],
                    selected: {area},
                    showSelectedIcon: false,
                    onSelectionChanged: (s) => setState(() => area = s.first),
                  ),
                ),
                const SizedBox(height: 16),
                if (area == 'hall') ..._hall(rows, range) else ..._yards(rows, range),
                const SizedBox(height: 16),
                _who(rows),
              ],
            ]);
          },
        );
      },
    );
  }

  Widget _kpis(List<EcReading> rows) {
    final s = EcStats.of(rows);
    final last = rows.isEmpty ? null : rows.first;
    return AutoGrid(min: isPhone(context) ? 150 : 190, children: [
      Kpi(label: 'Readings', value: '${s.n}', icon: Icons.science_outlined, note: widget.range.label),
      Kpi(
        label: 'Over limit',
        value: '${s.over}',
        icon: Icons.warning_amber_rounded,
        tone: s.over > 0 ? Fcp.bad : Fcp.good,
        note: s.n == 0 ? 'No readings' : '${s.overPct}% of readings',
      ),
      Kpi(label: 'Average EC', value: num3(s.avg), icon: Icons.functions, note: 'mS/cm'),
      Kpi(label: 'Highest EC', value: num3(s.max), icon: Icons.arrow_upward, note: s.min == null ? null : 'Lowest ${num3(s.min)}'),
      Kpi(
        label: 'Last reading',
        value: last == null ? '–' : num3(last.ec),
        icon: Icons.schedule,
        tone: last != null && last.over ? Fcp.bad : null,
        note: last == null ? null : '${last.place} · ${Ist.short(last.date)} ${last.time} · ${last.byName}',
      ),
    ]);
  }

  /// x labels and values: one point per reading for a single day, a daily average otherwise.
  (List<String>, List<ChartSeries>) _series(
      List<EcReading> rows, EcRange range, List<(String, Color, bool Function(EcReading))> groups) {
    final asc = rows.reversed.toList();
    if (range.oneDay) {
      final labels = [for (final r in asc) r.time];
      final series = [
        for (final g in groups) ChartSeries(g.$1, g.$2, [for (final r in asc) g.$3(r) ? r.ec : null]),
      ];
      return (labels, series);
    }
    final days = <String>[];
    for (var d = range.from; d.compareTo(range.to) <= 0; d = Ist.shift(d, 1)) {
      days.add(d);
      if (days.length > 400) break;
    }
    final series = <ChartSeries>[];
    for (final g in groups) {
      final byDay = EcStats.by(asc.where(g.$3), (r) => r.date);
      series.add(ChartSeries(g.$1, g.$2, [for (final d in days) byDay[d]?.avg]));
    }
    return ([for (final d in days) Ist.short(d)], series);
  }

  List<Widget> _hall(List<EcReading> all, EcRange range) {
    final rows = all.where((r) => r.hall).toList();
    final c = widget.config;
    final (labels, series) = _series(rows, range, [
      ('Belt', Fcp.belt, (EcReading r) => r.point == 'Belt'),
      ('Block', Fcp.block, (EcReading r) => r.point == 'Block'),
    ]);
    final byPoint = EcStats.by(rows, (r) => r.point);
    return [
      Panel(
        title: range.oneDay ? 'Belt and block readings' : 'Belt and block — daily average',
        subtitle: range.oneDay ? 'Each dot is one sample' : 'Average of the day\'s samples',
        child: rows.isEmpty
            ? const EmptyState(icon: Icons.show_chart, title: 'No machine hall readings', body: 'Pick other dates or another person.')
            : LineChart(labels: labels, series: series, refs: [
                RefLine('Belt limit', c.limit('Belt'), Fcp.belt.withValues(alpha: 0.55)),
                RefLine('Block limit', c.limit('Block'), Fcp.block.withValues(alpha: 0.55)),
              ]),
      ),
      const SizedBox(height: 16),
      Panel(
        title: 'By point',
        padding: EdgeInsets.zero,
        child: SimpleTable(
          columns: const ['Point', 'Limit', 'Readings', 'Over', 'Average', 'Lowest', 'Highest'],
          numeric: const {1, 2, 3, 4, 5, 6},
          minWidth: 560,
          rows: [
            for (final p in ['Belt', 'Block'])
              [
                Row(mainAxisSize: MainAxisSize.min, children: [
                  Container(width: 8, height: 8, decoration: BoxDecoration(color: pointColor(p), shape: BoxShape.circle)),
                  const SizedBox(width: 6),
                  Text(p, style: const TextStyle(fontWeight: FontWeight.w600)),
                ]),
                Text(num3(c.limit(p))),
                Text('${byPoint[p]?.n ?? 0}'),
                _overCell(byPoint[p]),
                Text(num3(byPoint[p]?.avg)),
                Text(num3(byPoint[p]?.min)),
                Text(num3(byPoint[p]?.max)),
              ],
          ],
        ),
      ),
    ];
  }

  Widget _overCell(EcStats? s) {
    final n = s?.over ?? 0;
    return Text('$n', style: TextStyle(color: n > 0 ? Fcp.bad : Fcp.text, fontWeight: n > 0 ? FontWeight.w700 : FontWeight.w400));
  }

  List<Widget> _yards(List<EcReading> all, EcRange range) {
    final yardRows = all.where((r) => r.point == 'Yard').toList();
    final byYard = EcStats.by(yardRows, (r) => r.yard.isEmpty ? 'Yard' : r.yard);
    final lastOf = <String, EcReading>{};
    for (final r in yardRows) {
      lastOf.putIfAbsent(r.yard.isEmpty ? 'Yard' : r.yard, () => r); // rows are newest first
    }
    final names = byYard.keys.toList()
      ..sort((a, b) {
        final x = byYard[b]!.over.compareTo(byYard[a]!.over);
        if (x != 0) return x;
        return (byYard[b]!.avg ?? 0).compareTo(byYard[a]!.avg ?? 0);
      });
    if (yard != null && !byYard.containsKey(yard)) yard = null;
    final shown = yard == null ? names.take(6).toList() : [yard!];
    final groups = <(String, Color, bool Function(EcReading))>[
      for (var i = 0; i < shown.length; i++)
        (shown[i], Fcp.series[i % Fcp.series.length], (EcReading r) => (r.yard.isEmpty ? 'Yard' : r.yard) == shown[i]),
    ];
    final (labels, series) = _series(yardRows, range, groups);
    return [
      Panel(
        title: yard == null ? 'Yards${names.length > 6 ? ' — 6 worst shown' : ''}' : yard!,
        subtitle: range.oneDay ? 'Each dot is one sample' : 'Daily average per yard',
        trailing: yard == null ? null : TextButton(onPressed: () => setState(() => yard = null), child: const Text('All yards')),
        child: yardRows.isEmpty
            ? const EmptyState(icon: Icons.grass_outlined, title: 'No yard readings', body: 'Pick other dates or another person.')
            : LineChart(labels: labels, series: series, refs: [
                RefLine('Yard limit', widget.config.limit('Yard'), Fcp.bad.withValues(alpha: 0.6)),
              ]),
      ),
      const SizedBox(height: 16),
      Panel(
        title: 'Yards, worst first',
        subtitle: 'Tap a yard to see only that yard',
        padding: EdgeInsets.zero,
        child: names.isEmpty
            ? const Padding(padding: EdgeInsets.all(16), child: Text('No yard readings for these dates.', style: TextStyle(color: Fcp.muted)))
            : SimpleTable(
                columns: const ['Yard', 'Readings', 'Over', 'Average', 'Highest', 'Last reading'],
                flex: const [5, 2, 2, 2, 2, 4],
                numeric: const {1, 2, 3, 4},
                minWidth: 620,
                onTap: (i) => setState(() => yard = names[i]),
                rows: [
                  for (final n in names)
                    [
                      Text(n, overflow: TextOverflow.ellipsis, style: TextStyle(fontWeight: FontWeight.w600, color: n == yard ? Fcp.primary : Fcp.text)),
                      Text('${byYard[n]!.n}'),
                      _overCell(byYard[n]),
                      Text(num3(byYard[n]!.avg)),
                      Text(num3(byYard[n]!.max)),
                      Padding(
                        padding: const EdgeInsets.only(left: 16),
                        child: Text(
                          lastOf[n] == null ? '–' : '${num3(lastOf[n]!.ec)} · ${Ist.short(lastOf[n]!.date)} ${lastOf[n]!.time}',
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: lastOf[n]?.over == true ? Fcp.bad : Fcp.muted),
                        ),
                      ),
                    ],
                ],
              ),
      ),
    ];
  }

  Widget _who(List<EcReading> rows) {
    final byPerson = EcStats.by(rows, (r) => r.byName.isEmpty ? '(unknown)' : r.byName);
    final lastOf = <String, EcReading>{};
    for (final r in rows) {
      lastOf.putIfAbsent(r.byName.isEmpty ? '(unknown)' : r.byName, () => r);
    }
    final names = byPerson.keys.toList()..sort((a, b) => byPerson[b]!.n.compareTo(byPerson[a]!.n));
    return Panel(
      title: 'Who logged',
      padding: EdgeInsets.zero,
      child: names.isEmpty
          ? const Padding(padding: EdgeInsets.all(16), child: Text('Nobody logged readings for these dates.', style: TextStyle(color: Fcp.muted)))
          : SimpleTable(
              columns: const ['Person', 'Readings', 'Over', 'Last reading'],
              flex: const [4, 2, 2, 5],
              numeric: const {1, 2},
              minWidth: 520,
              rows: [
                for (final n in names)
                  [
                    Row(mainAxisSize: MainAxisSize.min, children: [
                      Avatar(_initials(n), size: 26),
                      const SizedBox(width: 8),
                      Flexible(child: Text(n, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600))),
                    ]),
                    Text('${byPerson[n]!.n}'),
                    _overCell(byPerson[n]),
                    Padding(
                      padding: const EdgeInsets.only(left: 16),
                      child: Text(
                        '${lastOf[n]!.place} · ${Ist.short(lastOf[n]!.date)} ${lastOf[n]!.time}',
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: Fcp.muted),
                      ),
                    ),
                  ],
              ],
            ),
    );
  }

  static String _initials(String n) {
    final p = n.trim().split(RegExp(r'\s+')).where((e) => e.isNotEmpty).toList();
    if (p.isEmpty) return '?';
    return (p.first[0] + (p.length > 1 ? p.last[0] : '')).toUpperCase();
  }
}
