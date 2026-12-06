import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/access.dart';
import '../../core/db.dart';
import '../../core/session.dart';
import '../../ui/kit.dart';
import '../../ui/theme.dart';
import 'ec_data.dart';
import 'ec_widgets.dart';

/// New EC reading, and the person's own readings today.
class EcEntryPage extends StatefulWidget {
  const EcEntryPage({super.key, required this.config});
  final EcConfig config;

  @override
  State<EcEntryPage> createState() => _EcEntryPageState();
}

class _EcEntryPageState extends State<EcEntryPage> {
  final _sample = TextEditingController();
  final _value = TextEditingController();
  final _valueFocus = FocusNode();
  String _point = 'Belt';
  String? _yard;
  String? _condition;
  EcReading? _editing;
  String _lastSample = '';

  @override
  void initState() {
    super.initState();
    _value.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _sample.dispose();
    _value.dispose();
    _valueFocus.dispose();
    super.dispose();
  }

  double? get _ec => double.tryParse(_value.text.trim().replaceAll(',', '.'));

  void _reset({bool keepPlace = true}) {
    setState(() {
      _editing = null;
      _value.clear();
      final n = int.tryParse(_lastSample);
      _sample.text = n == null ? '' : '${n + 1}';
      if (!keepPlace) {
        _yard = null;
        _condition = null;
      }
    });
  }

  void _startEdit(EcReading r) {
    setState(() {
      _editing = r;
      _point = r.point;
      _yard = r.point == 'Yard' ? r.yard : null;
      _condition = r.point == 'Yard' ? r.condition : null;
      _sample.text = r.sampleNo;
      _value.text = num3(r.ec);
    });
  }

  void _save() {
    final me = Scope.me(context);
    final ec = _ec;
    if (_point == 'Yard' && (_yard == null || _yard!.isEmpty)) return toast(context, 'Pick the yard.', bad: true);
    if (_point == 'Yard' && (_condition == null || _condition!.isEmpty)) {
      return toast(context, 'Pick the material condition.', bad: true);
    }
    if (_sample.text.trim().isEmpty) return toast(context, 'Enter the sample number.', bad: true);
    if (ec == null || ec < 0 || ec > 50) return toast(context, 'Enter the EC value, for example 0.65.', bad: true);
    final limit = widget.config.limit(_point);
    void failed(String e) => toast(context, 'Not saved: ${e.contains('permission') ? 'no access' : e}', bad: true);
    final edit = _editing;
    if (edit == null) {
      EcRepo.add(
        point: _point,
        yard: _yard ?? '',
        condition: _condition ?? '',
        sampleNo: _sample.text,
        ec: ec,
        limit: limit,
        uid: me.uid,
        name: me.name,
        onError: failed,
      );
      toast(context, ec > limit ? 'Saved — over the limit of ${num3(limit)}.' : 'Saved.', bad: ec > limit);
    } else {
      EcRepo.update(edit,
          point: _point,
          yard: _yard ?? '',
          condition: _condition ?? '',
          sampleNo: _sample.text,
          ec: ec,
          limit: limit,
          uid: me.uid,
          onError: failed);
      toast(context, 'Reading updated.');
    }
    _lastSample = _sample.text.trim();
    _reset();
  }

  @override
  Widget build(BuildContext context) {
    final me = Scope.me(context);
    final wide = isWide(context);
    final form = _form(context);
    final list = _today(context, me);
    return PageBody(children: [
      if (wide)
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(width: 420, child: form),
          const SizedBox(width: 16),
          Expanded(child: list),
        ])
      else ...[
        form,
        const SizedBox(height: 16),
        list,
      ],
    ]);
  }

  Widget _form(BuildContext context) {
    final c = widget.config;
    final ec = _ec;
    final limit = c.limit(_point);
    final over = ec != null && ec > limit;
    final yards = [...c.yards, if (_yard != null && !c.yards.contains(_yard)) _yard!];
    final conds = [...c.conditions, if (_condition != null && !c.conditions.contains(_condition)) _condition!];
    return Panel(
      title: _editing == null ? 'New reading' : 'Edit reading',
      subtitle: _editing == null
          ? 'Saved under your name, with today\'s date and time'
          : 'Sample ${_editing!.sampleNo}, taken at ${_editing!.time}',
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        LabeledField(
          label: 'Point',
          child: SegmentedButton<String>(
            segments: const [
              ButtonSegment(value: 'Belt', label: Text('Belt')),
              ButtonSegment(value: 'Block', label: Text('Block')),
              ButtonSegment(value: 'Yard', label: Text('Yard')),
            ],
            selected: {_point},
            showSelectedIcon: false,
            onSelectionChanged: (s) => setState(() => _point = s.first),
          ),
        ),
        if (_point == 'Yard') ...[
          const SizedBox(height: 14),
          LabeledField(
            label: 'Yard',
            child: DropdownButtonFormField<String>(
              key: ValueKey('yard-${_editing?.id}-$_yard'),
              initialValue: _yard,
              isExpanded: true,
              hint: const Text('Pick the yard'),
              items: [for (final y in yards) DropdownMenuItem(value: y, child: Text(y, overflow: TextOverflow.ellipsis))],
              onChanged: (v) => setState(() => _yard = v),
            ),
          ),
          const SizedBox(height: 14),
          LabeledField(
            label: 'Material condition',
            child: DropdownButtonFormField<String>(
              key: ValueKey('cond-${_editing?.id}-$_condition'),
              initialValue: _condition,
              isExpanded: true,
              hint: const Text('Pick the condition'),
              items: [for (final x in conds) DropdownMenuItem(value: x, child: Text(x, overflow: TextOverflow.ellipsis))],
              onChanged: (v) => setState(() => _condition = v),
            ),
          ),
        ],
        const SizedBox(height: 14),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: LabeledField(
              label: 'Sample no.',
              child: TextField(
                controller: _sample,
                keyboardType: TextInputType.number,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(hintText: 'e.g. 12'),
                onSubmitted: (_) => _valueFocus.requestFocus(),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: LabeledField(
              label: 'EC (mS/cm)',
              child: TextField(
                controller: _value,
                focusNode: _valueFocus,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
                textInputAction: TextInputAction.done,
                decoration: InputDecoration(
                  hintText: '0.00',
                  suffixIcon: ec == null
                      ? null
                      : Icon(over ? Icons.error_outline : Icons.check_circle_outline,
                          color: over ? Fcp.bad : Fcp.good, size: 20),
                ),
                onSubmitted: (_) => _save(),
              ),
            ),
          ),
        ]),
        const SizedBox(height: 10),
        Text(
          ec == null
              ? 'Limit for $_point: ${num3(limit)}'
              : over
                  ? 'Over the $_point limit of ${num3(limit)}'
                  : 'Within the $_point limit of ${num3(limit)}',
          style: TextStyle(
              fontSize: 12.5,
              color: ec == null
                  ? Fcp.muted
                  : over
                      ? Fcp.bad
                      : Fcp.good,
              fontWeight: FontWeight.w500),
        ),
        const SizedBox(height: 16),
        Row(children: [
          Expanded(
            child: FilledButton.icon(
              onPressed: _save,
              icon: Icon(_editing == null ? Icons.add : Icons.save_outlined, size: 18),
              label: Text(_editing == null ? 'Save reading' : 'Update reading'),
            ),
          ),
          if (_editing != null) ...[
            const SizedBox(width: 8),
            OutlinedButton(onPressed: () => _reset(), child: const Text('Cancel')),
          ],
        ]),
      ]),
    );
  }

  Widget _today(BuildContext context, UserProfile me) {
    final today = Ist.today();
    return StreamBuilder<List<EcReading>>(
      stream: EcRepo.mine(me.uid, today),
      builder: (c, snap) {
        final rows = snap.data ?? const <EcReading>[];
        if (rows.isNotEmpty && _lastSample.isEmpty) {
          _lastSample = rows.first.sampleNo;
          // suggest the next sample number once, when today's list first arrives
          final n = int.tryParse(_lastSample);
          if (n != null) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted && _editing == null && _sample.text.isEmpty) _sample.text = '${n + 1}';
            });
          }
        }
        final waiting = rows.where((r) => r.pending).length;
        Widget body;
        if (snap.hasError) {
          body = Notice(Auth.message(snap.error!), tone: Fcp.bad, soft: Fcp.badSoft, icon: Icons.error_outline);
        } else if (!snap.hasData) {
          body = const Busy();
        } else if (rows.isEmpty) {
          body = const EmptyState(
              icon: Icons.science_outlined,
              title: 'No readings yet today',
              body: 'Readings you save appear here. You can fix a mistake for 12 hours.');
        } else {
          body = EcReadingsTable(
            rows: rows,
            showWho: false,
            canEdit: (r) => _canChange(me, r),
            onEdit: _startEdit,
            onDelete: (r) async {
              if (await confirm(context, 'Delete sample ${r.sampleNo}?', 'This removes the reading for everyone.',
                  yes: 'Delete', danger: true)) {
                EcRepo.remove(r, onError: (e) => toast(context, 'Not deleted: $e', bad: true));
              }
            },
          );
        }
        return Panel(
          title: 'Your readings today',
          subtitle: '${Ist.pretty(today)} · ${rows.length} reading${rows.length == 1 ? '' : 's'}'
              '${waiting > 0 ? ' · $waiting waiting for signal' : ''}',
          padding: rows.isEmpty ? const EdgeInsets.all(16) : EdgeInsets.zero,
          child: body,
        );
      },
    );
  }

  bool _canChange(UserProfile me, EcReading r) {
    if (me.level(Module.ec).atLeast(Level.manage)) return true;
    if (r.by != me.uid) return false;
    final at = r.at;
    return at == null || DateTime.now().difference(at).inHours < 12;
  }
}
