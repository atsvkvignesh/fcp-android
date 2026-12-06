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
import 'yard_map.dart';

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
  String? yard = FcpFirebase.demoParam('yard'); // narrows the Yards view to one yard
  String round = 'all'; // all, latest, or a round number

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
                Notice.bad(Auth.message(snap.error!))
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

  /// Every reading in time order, one x position each, as the old viewer did.
  /// Returns axis labels, read-out text (with the sample number) and one series per group.
  (List<String>, List<String>, List<ChartSeries>) _series(
      List<EcReading> rows, EcRange range, List<(String, Color, bool Function(EcReading))> groups) {
    final asc = rows.reversed.toList();
    final labels = [for (final r in asc) range.oneDay ? r.time : Ist.short(r.date)];
    final details = [
      for (final r in asc)
        '${range.oneDay ? '' : '${Ist.short(r.date)} '}${r.time} · #${r.sampleNo}'
            '${r.point == 'Yard' ? ' · R${r.round}${r.section.isEmpty ? '' : ' ${r.section}'}' : ''}'
            '${r.byName.isEmpty ? '' : ' · ${r.byName}'}'
    ];
    final series = [
      for (final g in groups) ChartSeries(g.$1, g.$2, [for (final r in asc) g.$3(r) ? r.ec : null]),
    ];
    return (labels, details, series);
  }

  List<Widget> _hall(List<EcReading> all, EcRange range) {
    final rows = all.where((r) => r.hall).toList();
    final c = widget.config;
    final (labels, details, series) = _series(rows, range, [
      ('Belt', Fcp.belt, (EcReading r) => r.point == 'Belt'),
      ('Block', Fcp.block, (EcReading r) => r.point == 'Block'),
    ]);
    final byPoint = EcStats.by(rows, (r) => r.point);
    return [
      Panel(
        title: 'Belt and block readings',
        subtitle: '${rows.length} sample${rows.length == 1 ? '' : 's'} in time order · tap a point for its sample number',
        child: rows.isEmpty
            ? const EmptyState(icon: Icons.show_chart, title: 'No machine hall readings', body: 'Pick other dates or another person.')
            : LineChart(labels: labels, details: details, series: series, refs: [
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

  /// One yard: its map (when it has a grid), round comparison, and its own graph coloured by round.
  Widget _yardPanel(String name, List<EcReading> all, List<EcReading> Function(List<EcReading>) inRound, EcRange range, double limit) {
    final rows = inRound(all);
    final st = rows.isEmpty ? null : EcStats.of(rows);
    final grid = widget.config.grids[name];
    final rounds = (rows.map((r) => r.round).toSet().toList())..sort();
    final (labels, details, series) = _series(rows, range, [
      for (final n in rounds)
        ('Round $n', Fcp.series[(n - 1) % Fcp.series.length], (EcReading r) => r.round == n),
    ]);
    final current = all.isEmpty ? 1 : all.fold<int>(0, (m, r) => r.round > m ? r.round : m);
    return Panel(
      title: name,
      subtitle: st == null
          ? 'No readings for these dates'
          : '${st.n} reading${st.n == 1 ? '' : 's'} · average ${num3(st.avg)} · highest ${num3(st.max)}'
              '${st.over > 0 ? ' · ${st.over} over limit' : ''} · now in round $current',
      trailing: st != null && st.over > 0 ? Tag.bad('${st.over} over') : (st == null ? null : const Tag.good('Within limit')),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (all.map((r) => r.round).toSet().length > 1) ...[
          RoundSummary(rows: all),
          const SizedBox(height: 14),
        ],
        if (grid != null) ...[
          YardMap(yard: name, size: grid, rows: rows, limit: limit),
          const SizedBox(height: 18),
        ],
        if (rows.isEmpty)
          Padding(padding: const EdgeInsets.all(8), child: Text('No readings for this yard in these dates.', style: TextStyle(color: Fcp.muted)))
        else
          LineChart(labels: labels, details: details, series: series, height: 200, refs: [
            RefLine('Yard limit', limit, Fcp.bad.withValues(alpha: 0.6)),
          ]),
      ]),
    );
  }

  Widget _overCell(EcStats? s) {
    final n = s?.over ?? 0;
    return Text('$n', style: TextStyle(color: n > 0 ? Fcp.bad : Fcp.text, fontWeight: n > 0 ? FontWeight.w700 : FontWeight.w400));
  }

  List<Widget> _yards(List<EcReading> all, EcRange range) {
    final yardRows = all.where((r) => r.point == 'Yard').toList();
    String nameOf(EcReading r) => r.yard.isEmpty ? 'Yard' : r.yard;
    final byYard = EcStats.by(yardRows, nameOf);
    final lastOf = <String, EcReading>{};
    for (final r in yardRows) {
      lastOf.putIfAbsent(nameOf(r), () => r); // rows are newest first
    }
    final names = byYard.keys.toList()
      ..sort((a, b) {
        final x = byYard[b]!.over.compareTo(byYard[a]!.over);
        if (x != 0) return x;
        return (byYard[b]!.avg ?? 0).compareTo(byYard[a]!.avg ?? 0);
      });
    // the picker lists every set-up yard, plus any older yard name found in the readings
    final choices = [...widget.config.yards, ...names.where((n) => !widget.config.yards.contains(n))];
    if (yard != null && !choices.contains(yard)) yard = null;
    final shown = yard == null ? names : [yard!];
    final limit = widget.config.limit('Yard');
    final rounds = (yardRows.map((r) => r.round).toSet().toList())..sort();
    if (round != 'all' && round != 'latest' && !rounds.contains(int.tryParse(round))) round = 'all';
    List<EcReading> inRound(List<EcReading> l) {
      if (round == 'all') return l;
      if (round == 'latest') {
        final top = l.fold<int>(0, (m, r) => r.round > m ? r.round : m);
        return l.where((r) => r.round == top).toList();
      }
      final n = int.parse(round);
      return l.where((r) => r.round == n).toList();
    }
    return [
      Wrap(spacing: 12, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
        SizedBox(
          width: 280,
          child: DropdownButtonFormField<String>(
            key: ValueKey('yard-pick-$yard-${choices.length}'),
            initialValue: yard ?? '',
            isExpanded: true,
            decoration: const InputDecoration(
              prefixIcon: Icon(Icons.grass_outlined, size: 18),
              contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            ),
            items: [
              const DropdownMenuItem(value: '', child: Text('All yards')),
              for (final n in choices) DropdownMenuItem(value: n, child: Text(n, overflow: TextOverflow.ellipsis)),
            ],
            onChanged: (v) => setState(() => yard = (v == null || v.isEmpty) ? null : v),
          ),
        ),
        SizedBox(
          width: 190,
          child: DropdownButtonFormField<String>(
            key: ValueKey('round-pick-$round-${rounds.length}'),
            initialValue: round,
            isExpanded: true,
            decoration: const InputDecoration(
              prefixIcon: Icon(Icons.replay_outlined, size: 18),
              contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            ),
            items: [
              const DropdownMenuItem(value: 'all', child: Text('All rounds')),
              const DropdownMenuItem(value: 'latest', child: Text('Latest round')),
              for (final n in rounds) DropdownMenuItem(value: '$n', child: Text('Round $n')),
            ],
            onChanged: (v) => setState(() => round = v ?? 'all'),
          ),
        ),
        Text(
          yard == null ? '${names.length} yard${names.length == 1 ? '' : 's'} with readings · ${range.label}' : range.label,
          style: TextStyle(color: Fcp.muted, fontSize: 13),
        ),
      ]),
      const SizedBox(height: 16),
      if (shown.isEmpty)
        const Panel(child: EmptyState(icon: Icons.grass_outlined, title: 'No yard readings', body: 'Pick other dates, another yard or another person.')),
      for (final n in shown) ...[
        _yardPanel(n, yardRows.where((r) => nameOf(r) == n).toList(), inRound, range, limit),
        const SizedBox(height: 16),
      ],
      Panel(
        title: 'All yards, worst first',
        subtitle: 'Tap a yard to show only its graph',
        padding: EdgeInsets.zero,
        child: names.isEmpty
            ? Padding(padding: EdgeInsets.all(16), child: Text('No yard readings for these dates.', style: TextStyle(color: Fcp.muted)))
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
          ? Padding(padding: EdgeInsets.all(16), child: Text('Nobody logged readings for these dates.', style: TextStyle(color: Fcp.muted)))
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
                        style: TextStyle(color: Fcp.muted),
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
