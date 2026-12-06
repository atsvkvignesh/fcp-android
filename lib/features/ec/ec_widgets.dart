import 'package:material_ui/material_ui.dart';

import '../../core/db.dart';
import '../../ui/kit.dart';
import '../../ui/theme.dart';
import 'ec_data.dart';

Color pointColor(String point) => switch (point) {
      'Belt' => Fcp.belt,
      'Block' => Fcp.block,
      _ => Fcp.yard,
    };

/// Readings as a table on wide screens and as a list on phones.
class EcReadingsTable extends StatelessWidget {
  const EcReadingsTable({
    super.key,
    required this.rows,
    this.showWho = true,
    this.showDate = false,
    this.canEdit,
    this.onEdit,
    this.onDelete,
  });

  final List<EcReading> rows;
  final bool showWho;
  final bool showDate;
  final bool Function(EcReading)? canEdit;
  final void Function(EcReading)? onEdit;
  final void Function(EcReading)? onDelete;

  Widget _status(EcReading r) {
    if (r.pending) return const Tag.warn('Waiting', icon: Icons.cloud_upload_outlined);
    return r.over ? const Tag.bad('Over limit') : const Tag.good('OK');
  }

  Widget? _menu(EcReading r) {
    if (canEdit == null || !canEdit!(r)) return null;
    return SizedBox(
      width: 36,
      height: 36,
      child: PopupMenuButton<String>(
      padding: EdgeInsets.zero,
      icon: Icon(Icons.more_vert, size: 18, color: Fcp.muted),
      tooltip: 'More',
      onSelected: (v) {
        if (v == 'edit') onEdit?.call(r);
        if (v == 'delete') onDelete?.call(r);
      },
      itemBuilder: (c) => [
        if (onEdit != null) const PopupMenuItem(value: 'edit', child: Text('Edit')),
        if (onDelete != null) const PopupMenuItem(value: 'delete', child: Text('Delete')),
      ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (isPhone(context)) {
      return Column(children: [
        for (var i = 0; i < rows.length; i++)
          Container(
            decoration: BoxDecoration(border: i == 0 ? null : Border(top: BorderSide(color: Fcp.line))),
            padding: const EdgeInsets.fromLTRB(14, 10, 4, 10),
            child: Row(children: [
              Container(width: 4, height: 38, color: pointColor(rows[i].point)),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('#${rows[i].sampleNo} · ${rows[i].place}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                  const SizedBox(height: 2),
                  Text(
                    [
                      if (showDate) Ist.short(rows[i].date),
                      rows[i].time,
                      if (rows[i].point == 'Yard') 'R${rows[i].round}${rows[i].section.isEmpty ? '' : ' ${rows[i].section}'}',
                      if (rows[i].condition.isNotEmpty) rows[i].condition,
                      if (rows[i].note.isNotEmpty) rows[i].note,
                      if (showWho) rows[i].byName,
                    ].join(' · '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: Fcp.muted, fontSize: 12.5),
                  ),
                ]),
              ),
              Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Text(num3(rows[i].ec),
                    style: TextStyle(
                        fontWeight: FontWeight.w700, fontSize: 16, color: rows[i].over ? Fcp.bad : Fcp.text)),
                const SizedBox(height: 2),
                _status(rows[i]),
              ]),
              SizedBox(width: 40, child: _menu(rows[i]) ?? const SizedBox()),
            ]),
          ),
      ]);
    }
    final cols = [
      if (showDate) 'Date',
      'Time',
      'Sample',
      'Point',
      'Yard',
      'Condition / note',
      if (showWho) 'By',
      'EC',
      'Status',
      '',
    ];
    final flex = [
      if (showDate) 3,
      2,
      2,
      2,
      5,
      4,
      if (showWho) 3,
      2,
      3,
      2,
    ];
    final ecCol = cols.indexOf('EC');
    return SimpleTable(
      columns: cols,
      flex: flex,
      numeric: {ecCol},
      minWidth: 760,
      rows: [
        for (final r in rows)
          [
            if (showDate) Text(Ist.short(r.date)),
            Text(r.time),
            Text(r.sampleNo, style: const TextStyle(fontWeight: FontWeight.w600)),
            Row(mainAxisSize: MainAxisSize.min, children: [
              Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(color: pointColor(r.point), shape: BoxShape.circle)),
              const SizedBox(width: 6),
              Text(r.point),
            ]),
            r.point == 'Yard'
                ? Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                    Text(r.yard, overflow: TextOverflow.ellipsis),
                    Text('Round ${r.round}${r.section.isEmpty ? '' : ' · square ${r.section}'}',
                        style: TextStyle(fontSize: 12, color: Fcp.muted)),
                  ])
                : const Text('—'),
            r.note.isEmpty
                ? Text(r.condition.isEmpty ? '—' : r.condition, overflow: TextOverflow.ellipsis)
                : Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                    Text(r.condition.isEmpty ? '—' : r.condition, overflow: TextOverflow.ellipsis),
                    Text(r.note, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, color: Fcp.muted)),
                  ]),
            if (showWho) Text(r.byName, overflow: TextOverflow.ellipsis),
            Text(num3(r.ec),
                style: TextStyle(fontWeight: FontWeight.w700, color: r.over ? Fcp.bad : Fcp.text)),
            Padding(padding: const EdgeInsets.only(left: 12), child: _status(r)),
            _menu(r) ?? const SizedBox(),
          ],
      ],
    );
  }
}
