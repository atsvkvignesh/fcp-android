import 'package:material_ui/material_ui.dart';

import '../../core/db.dart';
import '../../ui/kit.dart';
import '../../ui/theme.dart';
import 'ec_data.dart';

/// What one square shows.
class GridCell {
  const GridCell({required this.fill, required this.ink, required this.main, this.sub, this.outline});
  final Color fill;
  final Color ink;
  final String main;
  final String? sub;
  final Color? outline;
}

/// A yard as a grid: column numbers across the top, row letters down the side.
class YardGrid extends StatelessWidget {
  const YardGrid({super.key, required this.size, required this.cell, this.onTap, this.maxCell = 64});
  final YardGridSize size;
  final GridCell Function(String section) cell;
  final void Function(String section)? onTap;
  final double maxCell;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (c, box) {
      const label = 22.0, gap = 3.0;
      final double w = ((box.maxWidth - label - gap * size.cols) / size.cols).clamp(22.0, maxCell).toDouble();
      final double h = w < 34 ? w : (w * 0.78).clamp(30.0, 52.0).toDouble();
      final small = w < 40;
      final grid = Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        Row(mainAxisSize: MainAxisSize.min, children: [
          const SizedBox(width: label),
          for (var col = 0; col < size.cols; col++)
            Container(
              width: w,
              margin: const EdgeInsets.only(left: gap),
              alignment: Alignment.center,
              child: Text('${col + 1}', style: TextStyle(fontSize: 10.5, color: Fcp.muted, fontWeight: FontWeight.w600)),
            ),
        ]),
        const SizedBox(height: 3),
        for (var r = 0; r < size.rows; r++)
          Padding(
            padding: const EdgeInsets.only(bottom: gap),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              SizedBox(
                width: label,
                child: Text(YardGridSize.rowName(r),
                    textAlign: TextAlign.center, style: TextStyle(fontSize: 11, color: Fcp.muted, fontWeight: FontWeight.w700)),
              ),
              for (var col = 0; col < size.cols; col++)
                Builder(builder: (_) {
                  final s = YardGridSize.cell(r, col);
                  final g = cell(s);
                  return Padding(
                    padding: const EdgeInsets.only(left: gap),
                    child: Material(
                      color: g.fill,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(5),
                        side: g.outline == null ? BorderSide.none : BorderSide(color: g.outline!, width: 2),
                      ),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(5),
                        onTap: onTap == null ? null : () => onTap!(s),
                        child: SizedBox(
                          width: w,
                          height: h,
                          child: Center(
                            child: Column(mainAxisSize: MainAxisSize.min, children: [
                              Text(g.main,
                                  maxLines: 1,
                                  overflow: TextOverflow.clip,
                                  style: TextStyle(fontSize: small ? 9.5 : 12, fontWeight: FontWeight.w700, color: g.ink)),
                              if (g.sub != null && !small)
                                Text(g.sub!,
                                    maxLines: 1,
                                    style: TextStyle(fontSize: 9, color: g.ink.withValues(alpha: 0.85))),
                            ]),
                          ),
                        ),
                      ),
                    ),
                  );
                }),
            ]),
          ),
      ]);
      // very wide grids scroll sideways on phones
      return SingleChildScrollView(scrollDirection: Axis.horizontal, child: grid);
    });
  }
}

/// Entry form: tap the square the sample came from.
class SectionPicker extends StatelessWidget {
  const SectionPicker({super.key, required this.size, required this.value, required this.onChanged});
  final YardGridSize size;
  final String value;
  final void Function(String) onChanged;

  @override
  Widget build(BuildContext context) {
    return YardGrid(
      size: size,
      maxCell: 44,
      onTap: onChanged,
      cell: (s) => s == value
          ? GridCell(fill: Fcp.primary, ink: Colors.white, main: s)
          : GridCell(fill: Fcp.bg, ink: Fcp.muted, main: s, outline: null),
    );
  }
}

/// Colour for an EC value against the yard limit: green, amber (within 15 % of the limit), red.
(Color, Color) ecColours(double? v, double limit) {
  if (v == null) return (Fcp.bg, Fcp.faint);
  if (v > limit) return (const Color(0xFFDC2626), Colors.white);
  if (v > limit * 0.85) return (const Color(0xFFF59E0B), const Color(0xFF1F1300));
  return (const Color(0xFF16A34A), Colors.white);
}

/// Overview: one yard as a colour map of its sections.
class YardMap extends StatefulWidget {
  const YardMap({super.key, required this.yard, required this.size, required this.rows, required this.limit});
  final String yard;
  final YardGridSize size;

  /// this yard's readings in the chosen dates and round, newest first
  final List<EcReading> rows;
  final double limit;

  @override
  State<YardMap> createState() => _YardMapState();
}

class _YardMapState extends State<YardMap> {
  String show = 'latest'; // latest or highest

  @override
  Widget build(BuildContext context) {
    final bySection = <String, List<EcReading>>{};
    for (final r in widget.rows) {
      if (r.section.isEmpty || !widget.size.contains(r.section)) continue;
      bySection.putIfAbsent(r.section, () => []).add(r);
    }
    final noSection = widget.rows.where((r) => r.section.isEmpty || !widget.size.contains(r.section)).length;
    double? value(String s) {
      final l = bySection[s];
      if (l == null || l.isEmpty) return null;
      if (show == 'latest') return l.first.ec;
      return l.map((r) => r.ec).reduce((a, b) => a > b ? a : b);
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
        SegmentedButton<String>(
          segments: const [
            ButtonSegment(value: 'latest', label: Text('Latest reading')),
            ButtonSegment(value: 'highest', label: Text('Highest')),
          ],
          selected: {show},
          showSelectedIcon: false,
          onSelectionChanged: (s) => setState(() => show = s.first),
        ),
        Text('Tap a square for its history', style: TextStyle(color: Fcp.muted, fontSize: 12.5)),
      ]),
      const SizedBox(height: 12),
      YardGrid(
        size: widget.size,
        onTap: (s) => _history(context, s, bySection[s] ?? const []),
        cell: (s) {
          final v = value(s);
          final (fill, ink) = ecColours(v, widget.limit);
          final n = bySection[s]?.length ?? 0;
          return GridCell(fill: fill, ink: ink, main: v == null ? s : num3(v), sub: v == null ? null : (n > 1 ? '$s · $n' : s));
        },
      ),
      const SizedBox(height: 10),
      Wrap(spacing: 14, runSpacing: 6, children: [
        _key(const Color(0xFF16A34A), 'Under the limit'),
        _key(const Color(0xFFF59E0B), 'Near the limit (85–100 %)'),
        _key(const Color(0xFFDC2626), 'Over ${num3(widget.limit)}'),
        _key(Fcp.bg, 'No reading'),
      ]),
      if (noSection > 0) ...[
        const SizedBox(height: 8),
        Text('$noSection reading${noSection == 1 ? '' : 's'} without a square are not on the map (older readings).',
            style: TextStyle(color: Fcp.faint, fontSize: 12)),
      ],
    ]);
  }

  Widget _key(Color c, String label) => Row(mainAxisSize: MainAxisSize.min, children: [
        Container(width: 14, height: 14, decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(3), border: Border.all(color: Fcp.line))),
        const SizedBox(width: 6),
        Text(label, style: TextStyle(fontSize: 12, color: Fcp.muted)),
      ]);

  void _history(BuildContext context, String section, List<EcReading> rows) {
    showDialog<void>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text('${widget.yard} · $section'),
        content: SizedBox(
          width: 440,
          child: rows.isEmpty
              ? Text('No readings in this square for these dates.', style: TextStyle(color: Fcp.muted))
              : SingleChildScrollView(
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    for (final r in rows)
                      Container(
                        padding: const EdgeInsets.symmetric(vertical: 9),
                        decoration: BoxDecoration(border: Border(bottom: BorderSide(color: Fcp.line))),
                        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Tag.info('R${r.round}'),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text('${Ist.short(r.date)} ${r.time} · #${r.sampleNo} · ${r.byName}',
                                  style: TextStyle(fontSize: 13, color: Fcp.text)),
                              if (r.condition.isNotEmpty || r.note.isNotEmpty)
                                Text([if (r.condition.isNotEmpty) r.condition, if (r.note.isNotEmpty) r.note].join(' · '),
                                    style: TextStyle(fontSize: 12, color: Fcp.muted)),
                            ]),
                          ),
                          Text(num3(r.ec),
                              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15, color: r.over ? Fcp.bad : Fcp.text)),
                        ]),
                      ),
                  ]),
                ),
        ),
        actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text('Close'))],
      ),
    );
  }
}

/// "R1 avg 0.42 · 6 over  →  R2 avg 0.28 · 0 over": did the treatment work?
class RoundSummary extends StatelessWidget {
  const RoundSummary({super.key, required this.rows});
  final List<EcReading> rows;

  @override
  Widget build(BuildContext context) {
    final by = EcStats.by(rows, (r) => r.round);
    final rounds = by.keys.toList()..sort();
    if (rounds.length < 2) return const SizedBox();
    return Wrap(spacing: 6, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
      for (var i = 0; i < rounds.length; i++) ...[
        if (i > 0) Icon(Icons.arrow_forward, size: 14, color: Fcp.faint),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: by[rounds[i]]!.over > 0 ? Fcp.badSoft : Fcp.goodSoft,
            borderRadius: BorderRadius.circular(6),
          ),
          child: Text(
            'R${rounds[i]}  avg ${num3(by[rounds[i]]!.avg)} · ${by[rounds[i]]!.over} over',
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: by[rounds[i]]!.over > 0 ? Fcp.bad : Fcp.good),
          ),
        ),
      ],
    ]);
  }
}
