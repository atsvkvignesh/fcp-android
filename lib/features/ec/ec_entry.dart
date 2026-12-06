import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/access.dart';
import '../../core/db.dart';
import '../../core/firebase_config.dart';
import '../../core/session.dart';
import '../../ui/kit.dart';
import '../../ui/theme.dart';
import 'ec_data.dart';
import 'ec_widgets.dart';
import 'yard_map.dart';

/// New EC reading, and the person's own readings today.
class EcEntryPage extends StatefulWidget {
  const EcEntryPage({super.key, required this.config});
  final EcConfig config;

  @override
  State<EcEntryPage> createState() => _EcEntryPageState();
}

class _EcEntryPageState extends State<EcEntryPage> {
  final _sample = TextEditingController();
  final _note = TextEditingController();
  final _value = TextEditingController();
  final _valueFocus = FocusNode();
  String _point = 'Belt';
  String? _yard;
  String? _condition;
  int _round = 1;
  String _section = '';
  int _yardRound = 1; // the yard's current round, as stored
  EcReading? _editing;
  String _lastSample = '';

  @override
  void initState() {
    super.initState();
    _value.addListener(() => setState(() {}));
    // screenshot builds only: open with a yard picked
    final y = FcpFirebase.demoParam('pickyard');
    if (y != null) {
      _point = 'Yard';
      _condition = widget.config.conditions.first;
      _pickYard(y).then((_) => setState(() => _section = 'B7'));
    }
  }

  @override
  void dispose() {
    _sample.dispose();
    _note.dispose();
    _value.dispose();
    _valueFocus.dispose();
    super.dispose();
  }

  double? get _ec => double.tryParse(_value.text.trim().replaceAll(',', '.'));

  void _reset({bool keepPlace = true}) {
    setState(() {
      _editing = null;
      _value.clear();
      _note.clear();
      _section = '';
      final n = int.tryParse(_lastSample);
      _sample.text = n == null ? '' : '${n + 1}';
      if (!keepPlace) {
        _yard = null;
        _condition = null;
      }
    });
  }

  /// Picking a yard brings in the round it is in now.
  Future<void> _pickYard(String? y) async {
    setState(() {
      _yard = y;
      _section = '';
    });
    if (y == null || _editing != null) return;
    final r = await EcRepo.yardRoundNow(y);
    if (mounted && _yard == y) {
      setState(() {
        _round = r;
        _yardRound = r;
      });
    }
  }

  void _startEdit(EcReading r) {
    setState(() {
      _editing = r;
      _point = r.point;
      _yard = r.point == 'Yard' ? r.yard : null;
      _condition = r.point == 'Yard' ? r.condition : null;
      _round = r.round;
      _yardRound = r.round;
      _section = r.section;
      _sample.text = r.sampleNo;
      _value.text = num3(r.ec);
      _note.text = r.note;
    });
  }

  void _save() {
    final me = Scope.me(context);
    final ec = _ec;
    if (_point == 'Yard' && (_yard == null || _yard!.isEmpty)) return toast(context, 'Pick the yard.', bad: true);
    if (_point == 'Yard' && (_condition == null || _condition!.isEmpty)) {
      return toast(context, 'Pick the material condition.', bad: true);
    }
    if (_point == 'Yard' && (_round < 1 || _round > 99)) return toast(context, 'Round must be 1 to 99.', bad: true);
    final grid = _yard == null ? null : widget.config.grids[_yard];
    if (_point == 'Yard' && grid != null && !grid.contains(_section)) {
      return toast(context, 'Tap the square of the yard the sample came from.', bad: true);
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
        round: _round,
        note: _note.text,
        section: _section,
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
          onError: failed,
          round: _round,
          note: _note.text,
          section: _section);
      toast(context, 'Reading updated.');
    }
    // a new round number moves the whole yard to that round for everyone
    if (_point == 'Yard' && _yard != null && _round != _yardRound && edit == null) {
      EcRepo.setYardRound(_yard!, _round, note: _note.text, uid: me.uid, name: me.name, onError: failed);
      _yardRound = _round;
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
              onChanged: _pickYard,
            ),
          ),
          if (_yard != null) ...[
            const SizedBox(height: 14),
            LabeledField(
              label: 'Round',
              help: _round == _yardRound
                  ? 'This yard is in round $_yardRound. After spraying or any other process, change it to the next round.'
                  : 'Saving moves $_yard from round $_yardRound to round $_round for everyone. Say what was done in the note.',
              child: _RoundPicker(value: _round, onChanged: (v) => setState(() => _round = v)),
            ),
            if (c.grids[_yard] != null) ...[
              const SizedBox(height: 14),
              LabeledField(
                label: _section.isEmpty ? 'Where in the yard? Tap the square' : 'Square $_section',
                child: SectionPicker(
                  size: c.grids[_yard]!,
                  value: _section,
                  onChanged: (s) => setState(() => _section = s),
                ),
              ),
            ],
          ],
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
        const SizedBox(height: 14),
        LabeledField(
          label: 'Note (optional)',
          child: TextField(
            controller: _note,
            maxLength: 200,
            textInputAction: TextInputAction.done,
            decoration: InputDecoration(
              hintText: _point == 'Yard' ? 'e.g. after 2nd water spray, north end' : 'e.g. new batch started',
              counterText: '',
            ),
          ),
        ),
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
          body = Notice.bad(Auth.message(snap.error!));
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
    if (me.canManage(Module.ec)) return true;
    if (r.by != me.uid) return false;
    final at = r.at;
    return at == null || DateTime.now().difference(at).inHours < 12;
  }
}

/// Round number: minus, the number (typed or tapped), plus.
class _RoundPicker extends StatefulWidget {
  const _RoundPicker({required this.value, required this.onChanged});
  final int value;
  final void Function(int) onChanged;

  @override
  State<_RoundPicker> createState() => _RoundPickerState();
}

class _RoundPickerState extends State<_RoundPicker> {
  late final TextEditingController _t = TextEditingController(text: '${widget.value}');

  @override
  void didUpdateWidget(covariant _RoundPicker old) {
    super.didUpdateWidget(old);
    if (int.tryParse(_t.text) != widget.value) _t.text = '${widget.value}';
  }

  @override
  void dispose() {
    _t.dispose();
    super.dispose();
  }

  void _set(int v) => widget.onChanged(v.clamp(1, 99));

  @override
  Widget build(BuildContext context) {
    return Row(children: [
      OutlinedButton(
        onPressed: widget.value > 1 ? () => _set(widget.value - 1) : null,
        style: OutlinedButton.styleFrom(minimumSize: const Size(48, 48), padding: EdgeInsets.zero),
        child: const Icon(Icons.remove, size: 20),
      ),
      const SizedBox(width: 8),
      SizedBox(
        width: 90,
        child: TextField(
          controller: _t,
          textAlign: TextAlign.center,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(2)],
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
          decoration: const InputDecoration(prefixText: 'R '),
          onChanged: (s) {
            final v = int.tryParse(s);
            if (v != null && v >= 1) widget.onChanged(v);
          },
        ),
      ),
      const SizedBox(width: 8),
      OutlinedButton(
        onPressed: widget.value < 99 ? () => _set(widget.value + 1) : null,
        style: OutlinedButton.styleFrom(minimumSize: const Size(48, 48), padding: EdgeInsets.zero),
        child: const Icon(Icons.add, size: 20),
      ),
    ]);
  }
}
