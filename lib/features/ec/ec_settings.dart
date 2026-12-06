import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/session.dart';
import '../../ui/kit.dart';
import '../../ui/theme.dart';
import 'ec_data.dart';

/// Limits, yards and conditions (managers only).
class EcSettingsPage extends StatefulWidget {
  const EcSettingsPage({super.key, required this.config});
  final EcConfig config;

  @override
  State<EcSettingsPage> createState() => _EcSettingsPageState();
}

class _EcSettingsPageState extends State<EcSettingsPage> {
  late Map<String, TextEditingController> limits;
  late List<String> yards;
  late List<String> conditions;
  bool dirty = false;
  bool saving = false;

  @override
  void initState() {
    super.initState();
    _load(widget.config);
  }

  void _load(EcConfig c) {
    limits = {for (final p in EcConfig.points) p: TextEditingController(text: c.limit(p).toString())};
    for (final t in limits.values) {
      t.addListener(() => setState(() => dirty = true));
    }
    yards = [...c.yards];
    conditions = [...c.conditions];
    dirty = false;
  }

  @override
  void didUpdateWidget(covariant EcSettingsPage old) {
    super.didUpdateWidget(old);
    if (!dirty && old.config != widget.config) _load(widget.config);
  }

  Future<void> _save() async {
    final l = <String, double>{};
    for (final p in EcConfig.points) {
      final v = double.tryParse(limits[p]!.text.trim().replaceAll(',', '.'));
      if (v == null || v <= 0) return toast(context, 'Enter a limit above 0 for $p.', bad: true);
      l[p] = v;
    }
    if (yards.isEmpty) return toast(context, 'Keep at least one yard.', bad: true);
    if (conditions.isEmpty) return toast(context, 'Keep at least one condition.', bad: true);
    setState(() => saving = true);
    try {
      await EcRepo.saveConfig(EcConfig(limits: l, yards: yards, conditions: conditions), Scope.me(context).uid)
          .timeout(const Duration(seconds: 15));
      setState(() => dirty = false);
      toast(context, 'Settings saved. New readings use these limits.');
    } on TimeoutException {
      setState(() => dirty = false);
      toast(context, 'Saved on this device. It reaches everyone once there is signal.');
    } catch (e) {
      toast(context, 'Not saved: ${Auth.message(e)}', bad: true);
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  Future<String?> _ask(String title, {String initial = ''}) async {
    final t = TextEditingController(text: initial);
    final r = await showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(title),
        content: SizedBox(width: 380, child: TextField(controller: t, autofocus: true, onSubmitted: (v) => Navigator.pop(c, v))),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(c, t.text), child: const Text('OK')),
        ],
      ),
    );
    final v = r?.trim() ?? '';
    return v.isEmpty ? null : v;
  }

  Widget _list(String title, String help, List<String> items, String noun) {
    return Panel(
      title: title,
      subtitle: help,
      trailing: TextButton.icon(
        onPressed: () async {
          final v = await _ask('Add $noun');
          if (v != null && !items.contains(v)) setState(() { items.add(v); dirty = true; });
        },
        icon: const Icon(Icons.add, size: 18),
        label: Text('Add $noun'),
      ),
      padding: EdgeInsets.zero,
      child: Column(children: [
        for (var i = 0; i < items.length; i++)
          Container(
            decoration: BoxDecoration(border: i == 0 ? null : const Border(top: BorderSide(color: Fcp.line))),
            padding: const EdgeInsets.only(left: 16, right: 4),
            child: Row(children: [
              Expanded(child: Text(items[i], style: const TextStyle(fontSize: 14))),
              IconButton(
                tooltip: 'Move up',
                icon: const Icon(Icons.arrow_upward, size: 18, color: Fcp.muted),
                onPressed: i == 0
                    ? null
                    : () => setState(() {
                          final x = items.removeAt(i);
                          items.insert(i - 1, x);
                          dirty = true;
                        }),
              ),
              IconButton(
                tooltip: 'Rename',
                icon: const Icon(Icons.edit_outlined, size: 18, color: Fcp.muted),
                onPressed: () async {
                  final v = await _ask('Rename $noun', initial: items[i]);
                  if (v != null) setState(() { items[i] = v; dirty = true; });
                },
              ),
              IconButton(
                tooltip: 'Remove',
                icon: const Icon(Icons.close, size: 18, color: Fcp.muted),
                onPressed: () => setState(() { items.removeAt(i); dirty = true; }),
              ),
            ]),
          ),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final limitsPanel = Panel(
      title: 'EC limits',
      subtitle: 'A reading above its limit shows as over. Each reading keeps the limit it was entered with.',
      child: Wrap(spacing: 12, runSpacing: 12, children: [
        for (final p in EcConfig.points)
          SizedBox(
            width: 160,
            child: LabeledField(
              label: p,
              child: TextField(
                controller: limits[p],
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
                decoration: const InputDecoration(suffixText: 'mS/cm'),
              ),
            ),
          ),
      ]),
    );
    return PageBody(maxWidth: 900, children: [
      limitsPanel,
      const SizedBox(height: 16),
      _list('Yards', 'Shown when someone enters a yard reading', yards, 'yard'),
      const SizedBox(height: 16),
      _list('Material conditions', 'Shown for yard readings', conditions, 'condition'),
      const SizedBox(height: 16),
      Row(mainAxisAlignment: MainAxisAlignment.end, children: [
        if (dirty) const Padding(padding: EdgeInsets.only(right: 12), child: Text('Unsaved changes', style: TextStyle(color: Fcp.warn))),
        OutlinedButton(onPressed: dirty ? () => setState(() => _load(widget.config)) : null, child: const Text('Undo')),
        const SizedBox(width: 8),
        FilledButton(onPressed: saving || !dirty ? null : _save, child: Text(saving ? 'Saving…' : 'Save settings')),
      ]),
    ]);
  }
}
