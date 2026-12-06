import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/access.dart';
import '../../core/db.dart';
import '../../core/session.dart';
import '../../ui/kit.dart';
import '../../ui/theme.dart';
import 'ec_data.dart';
import 'ec_module.dart';
import 'ec_widgets.dart';

/// Every reading in the chosen dates, with filters.
class EcReadingsPage extends StatefulWidget {
  const EcReadingsPage({super.key, required this.config, required this.range});
  final EcConfig config;
  final EcRange range;

  @override
  State<EcReadingsPage> createState() => _EcReadingsPageState();
}

class _EcReadingsPageState extends State<EcReadingsPage> {
  String point = 'all'; // all, hall, Belt, Block, Yard
  String yard = '';
  String cond = '';
  bool overOnly = false;
  final search = TextEditingController();
  int shown = 50;

  @override
  void initState() {
    super.initState();
    search.addListener(() => setState(() => shown = 50));
  }

  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  bool _keep(EcReading r) {
    if (point == 'hall' && !r.hall) return false;
    if (point != 'all' && point != 'hall' && r.point != point) return false;
    if (yard.isNotEmpty && r.yard != yard) return false;
    if (cond.isNotEmpty && r.condition != cond) return false;
    if (overOnly && !r.over) return false;
    final t = search.text.trim().toLowerCase();
    if (t.isNotEmpty && !'${r.sampleNo} ${r.place} ${r.condition} ${r.byName} ${r.point == 'Yard' ? 'round ${r.round} r${r.round}' : ''} ${r.note}'.toLowerCase().contains(t)) return false;
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final me = Scope.me(context);
    final manage = me.canManage(Module.ec);
    return ListenableBuilder(
      listenable: widget.range,
      builder: (context, _) {
        final range = widget.range;
        return StreamBuilder<List<EcReading>>(
          stream: EcRepo.range(range.from, range.to),
          builder: (context, snap) {
            final all = snap.data ?? const <EcReading>[];
            final people = (all.map((r) => r.byName).where((n) => n.isNotEmpty).toSet().toList())..sort();
            final byPerson = range.person.isEmpty ? all : all.where((r) => r.byName == range.person).toList();
            final rows = byPerson.where(_keep).toList();
            final yards = (all.where((r) => r.point == 'Yard' && r.yard.isNotEmpty).map((r) => r.yard).toSet().toList())..sort();
            final conds = (all.where((r) => r.condition.isNotEmpty).map((r) => r.condition).toSet().toList())..sort();
            return PageBody(children: [
              RangeBar(range: range, people: people),
              const SizedBox(height: 12),
              _filters(yards, conds),
              const SizedBox(height: 16),
              Panel(
                title: '${rows.length} reading${rows.length == 1 ? '' : 's'}',
                subtitle: '${range.label}${range.person.isEmpty ? '' : ' · ${range.person}'} · newest first',
                padding: rows.isEmpty || snap.hasError ? const EdgeInsets.all(16) : EdgeInsets.zero,
                child: snap.hasError
                    ? Notice.bad(Auth.message(snap.error!))
                    : !snap.hasData
                        ? const Busy()
                        : rows.isEmpty
                            ? const EmptyState(icon: Icons.filter_alt_off_outlined, title: 'No readings match', body: 'Change the dates or the filters.')
                            : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                                EcReadingsTable(
                                  rows: rows.take(shown).toList(),
                                  showDate: !range.oneDay,
                                  canEdit: (r) => manage,
                                  onEdit: (r) => showEcEditDialog(context, r, widget.config),
                                  onDelete: (r) async {
                                    if (await confirm(context, 'Delete sample ${r.sampleNo}?',
                                        '${r.place}, ${Ist.pretty(r.date)} ${r.time}, by ${r.byName}. This cannot be undone.',
                                        yes: 'Delete', danger: true)) {
                                      EcRepo.remove(r, onError: (e) => toast(context, 'Not deleted: $e', bad: true));
                                    }
                                  },
                                ),
                                if (rows.length > shown)
                                  Padding(
                                    padding: const EdgeInsets.all(12),
                                    child: Center(
                                      child: OutlinedButton(
                                        onPressed: () => setState(() => shown += 50),
                                        child: Text('Show more (${rows.length - shown} left)'),
                                      ),
                                    ),
                                  ),
                              ]),
              ),
            ]);
          },
        );
      },
    );
  }

  Widget _filters(List<String> yards, List<String> conds) {
    Widget drop(String value, String all, List<String> items, void Function(String) set, {double w = 200}) => SizedBox(
          width: w,
          child: DropdownButtonFormField<String>(
            key: ValueKey('$all-$value-${items.length}'),
            initialValue: items.contains(value) ? value : '',
            isExpanded: true,
            items: [
              DropdownMenuItem(value: '', child: Text(all)),
              for (final i in items) DropdownMenuItem(value: i, child: Text(i, overflow: TextOverflow.ellipsis)),
            ],
            onChanged: (v) => setState(() {
              set(v ?? '');
              shown = 50;
            }),
          ),
        );
    return Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
      SizedBox(
        width: 170,
        child: DropdownButtonFormField<String>(
          key: ValueKey('point-$point'),
          initialValue: point,
          isExpanded: true,
          items: const [
            DropdownMenuItem(value: 'all', child: Text('All points')),
            DropdownMenuItem(value: 'hall', child: Text('Machine hall')),
            DropdownMenuItem(value: 'Belt', child: Text('Belt')),
            DropdownMenuItem(value: 'Block', child: Text('Block')),
            DropdownMenuItem(value: 'Yard', child: Text('Yards')),
          ],
          onChanged: (v) => setState(() {
            point = v ?? 'all';
            shown = 50;
          }),
        ),
      ),
      drop(yard, 'All yards', yards, (v) => yard = v, w: 220),
      drop(cond, 'Any condition', conds, (v) => cond = v),
      FilterChip(
        label: const Text('Over limit only'),
        selected: overOnly,
        showCheckmark: true,
        selectedColor: Fcp.badSoft,
        checkmarkColor: Fcp.bad,
        onSelected: (v) => setState(() {
          overOnly = v;
          shown = 50;
        }),
      ),
      SizedBox(
        width: 220,
        child: TextField(
          controller: search,
          decoration: const InputDecoration(prefixIcon: Icon(Icons.search, size: 18), hintText: 'Search sample, yard, person'),
        ),
      ),
    ]);
  }
}

/// Fix a reading (managers).
Future<void> showEcEditDialog(BuildContext context, EcReading r, EcConfig config) async {
  final me = Scope.me(context);
  final sample = TextEditingController(text: r.sampleNo);
  final value = TextEditingController(text: num3(r.ec));
  var point = r.point;
  var yard = r.point == 'Yard' ? r.yard : '';
  var cond = r.point == 'Yard' ? r.condition : '';
  final round = TextEditingController(text: '${r.round}');
  final note = TextEditingController(text: r.note);
  final square = TextEditingController(text: r.section);
  await showDialog<void>(
    context: context,
    builder: (c) => StatefulBuilder(builder: (c, setS) {
      final yards = [...config.yards, if (yard.isNotEmpty && !config.yards.contains(yard)) yard];
      final conds = [...config.conditions, if (cond.isNotEmpty && !config.conditions.contains(cond)) cond];
      return AlertDialog(
        title: Text('Edit sample ${r.sampleNo}'),
        content: SizedBox(
          width: 420,
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('${Ist.pretty(r.date)} ${r.time} · by ${r.byName}', style: TextStyle(color: Fcp.muted)),
            const SizedBox(height: 14),
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'Belt', label: Text('Belt')),
                ButtonSegment(value: 'Block', label: Text('Block')),
                ButtonSegment(value: 'Yard', label: Text('Yard')),
              ],
              selected: {point},
              showSelectedIcon: false,
              onSelectionChanged: (s) => setS(() => point = s.first),
            ),
            if (point == 'Yard') ...[
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: yard.isEmpty ? null : yard,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Yard'),
                items: [for (final y in yards) DropdownMenuItem(value: y, child: Text(y, overflow: TextOverflow.ellipsis))],
                onChanged: (v) => setS(() => yard = v ?? ''),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: cond.isEmpty ? null : cond,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Condition'),
                items: [for (final x in conds) DropdownMenuItem(value: x, child: Text(x, overflow: TextOverflow.ellipsis))],
                onChanged: (v) => setS(() => cond = v ?? ''),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: round,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(2)],
                decoration: const InputDecoration(labelText: 'Round'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: square,
                textCapitalization: TextCapitalization.characters,
                decoration: const InputDecoration(labelText: 'Square (e.g. C4)'),
              ),
            ],
            const SizedBox(height: 12),
            TextField(controller: note, maxLength: 200, decoration: const InputDecoration(labelText: 'Note', counterText: '')),
            const SizedBox(height: 12),
            Row(children: [
              Expanded(child: TextField(controller: sample, decoration: const InputDecoration(labelText: 'Sample no.'))),
              const SizedBox(width: 12),
              Expanded(
                child: TextField(
                  controller: value,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
                  decoration: const InputDecoration(labelText: 'EC (mS/cm)'),
                ),
              ),
            ]),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('Cancel')),
          FilledButton(
            onPressed: () {
              final ec = double.tryParse(value.text.trim().replaceAll(',', '.'));
              if (ec == null || sample.text.trim().isEmpty || (point == 'Yard' && (yard.isEmpty || cond.isEmpty))) {
                toast(context, 'Fill in every field.', bad: true);
                return;
              }
              EcRepo.update(r,
                  point: point,
                  yard: yard,
                  condition: cond,
                  sampleNo: sample.text,
                  ec: ec,
                  limit: point == r.point ? r.limit : config.limit(point),
                  uid: me.uid,
                  round: (int.tryParse(round.text) ?? 1).clamp(1, 99),
                  note: note.text,
                  section: square.text.trim().toUpperCase(),
                  onError: (e) => toast(context, 'Not saved: $e', bad: true));
              Navigator.pop(c);
              toast(context, 'Reading updated.');
            },
            child: const Text('Save'),
          ),
        ],
      );
    }),
  );
}
