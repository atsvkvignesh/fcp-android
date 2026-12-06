import 'package:material_ui/material_ui.dart';

import '../../core/access.dart';
import '../../core/firebase_config.dart';
import '../../core/db.dart';
import '../../core/session.dart';
import '../../ui/kit.dart';
import '../../ui/theme.dart';
import 'ec_data.dart';
import 'ec_entry.dart';
import 'ec_overview.dart';
import 'ec_readings.dart';
import 'ec_settings.dart';

/// Date range shared by the Overview and Readings tabs.
class EcRange extends ChangeNotifier {
  String kind = 'today'; // today, week, month, custom
  String from = Ist.today();
  String to = Ist.today();
  String person = '';

  void set(String k, {String? a, String? b}) {
    kind = k;
    final t = Ist.today();
    switch (k) {
      case 'today':
        from = t;
        to = t;
      case 'week':
        from = Ist.shift(t, -6);
        to = t;
      case 'month':
        from = Ist.shift(t, -29);
        to = t;
      default:
        from = a ?? from;
        to = b ?? to;
        if (from.compareTo(to) > 0) {
          final x = from;
          from = to;
          to = x;
        }
    }
    notifyListeners();
  }

  void setPerson(String p) {
    person = p;
    notifyListeners();
  }

  bool get oneDay => from == to;

  String get label => switch (kind) {
        'today' => 'Today',
        'week' => 'Last 7 days',
        'month' => 'Last 30 days',
        _ => oneDay ? Ist.pretty(from) : '${Ist.short(from)} – ${Ist.pretty(to)}',
      };
}

/// The EC module: tabs depend on what the person may do.
class EcModulePage extends StatefulWidget {
  const EcModulePage({super.key});

  @override
  State<EcModulePage> createState() => _EcModulePageState();
}

class _EcModulePageState extends State<EcModulePage> {
  final range = EcRange();

  @override
  void initState() {
    super.initState();
    final r = FcpFirebase.demoParam('range');
    if (r != null) range.set(r);
  }

  @override
  void dispose() {
    range.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final me = Scope.me(context);
    final lvl = me.level(Module.ec);
    final tabs = <(String, Widget Function(EcConfig))>[
      if (lvl.atLeast(Level.view)) ('Overview', (c) => EcOverview(config: c, range: range)),
      if (lvl.atLeast(Level.enter)) ('New reading', (c) => EcEntryPage(config: c)),
      if (lvl.atLeast(Level.view)) ('Readings', (c) => EcReadingsPage(config: c, range: range)),
      if (lvl.atLeast(Level.manage)) ('Settings', (c) => EcSettingsPage(config: c)),
    ];
    // people who only enter readings start on the entry form
    final names = [for (final t in tabs) t.$1];
    final asked = {'overview': 'Overview', 'entry': 'New reading', 'readings': 'Readings', 'settings': 'Settings'}[FcpFirebase.demoParam('tab')];
    final start = asked != null && names.contains(asked) ? names.indexOf(asked) : (lvl == Level.enter ? 1 : 0);
    return StreamBuilder<EcConfig>(
      stream: EcRepo.config(),
      builder: (context, snap) {
        final config = snap.data ?? EcConfig.defaults;
        return DefaultTabController(
          length: tabs.length,
          initialIndex: start.clamp(0, tabs.length - 1),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Container(
              color: Colors.white,
              padding: EdgeInsets.fromLTRB(pagePad(context).left, isPhone(context) ? 12 : 20, pagePad(context).right, 0),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                if (!isPhone(context))
                  const PageHeader(
                    title: 'EC readings',
                    subtitle: 'Electrical conductivity of coco peat — machine hall (belt, block) and yards',
                  ),
                if (!isPhone(context)) const SizedBox(height: 12),
                TabBar(
                  isScrollable: true,
                  tabs: [for (final t in tabs) Tab(text: t.$1, height: 44)],
                ),
              ]),
            ),
            const Divider(),
            Expanded(
              child: TabBarView(
                physics: const NeverScrollableScrollPhysics(),
                children: [for (final t in tabs) t.$2(config)],
              ),
            ),
          ]),
        );
      },
    );
  }
}

/// Today / 7 days / 30 days / custom dates, and who logged.
class RangeBar extends StatelessWidget {
  const RangeBar({super.key, required this.range, required this.people, this.trailing});
  final EcRange range;
  final List<String> people;
  final Widget? trailing;

  Future<void> _pickDates(BuildContext context) async {
    final first = DateTime(2024, 1, 1);
    final now = Ist.now();
    final r = await showDateRangePicker(
      context: context,
      firstDate: first,
      lastDate: DateTime(now.year, now.month, now.day),
      initialDateRange: DateTimeRange(
        start: Ist.localDay(range.from),
        end: Ist.localDay(range.to),
      ),
    );
    if (r != null) range.set('custom', a: Ist.date(r.start), b: Ist.date(r.end));
  }

  @override
  Widget build(BuildContext context) {
    Widget chip(String k, String label) => ChoiceChip(
          label: Text(label),
          selected: range.kind == k,
          showCheckmark: false,
          selectedColor: Fcp.primarySoft,
          labelStyle: TextStyle(
            color: range.kind == k ? Fcp.primary : Fcp.text,
            fontWeight: range.kind == k ? FontWeight.w600 : FontWeight.w500,
          ),
          side: BorderSide(color: range.kind == k ? Fcp.primary : Fcp.field),
          onSelected: (_) => k == 'custom' ? _pickDates(context) : range.set(k),
        );
    final who = [''] + people;
    return Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
      chip('today', 'Today'),
      chip('week', '7 days'),
      chip('month', '30 days'),
      chip('custom', range.kind == 'custom' ? range.label : 'Pick dates'),
      const SizedBox(width: 4),
      SizedBox(
        width: 200,
        child: DropdownButtonFormField<String>(
          key: ValueKey('who-${range.person}-${people.length}'),
          initialValue: who.contains(range.person) ? range.person : '',
          isExpanded: true,
          decoration: const InputDecoration(
            prefixIcon: Icon(Icons.person_outline, size: 18),
            contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          ),
          items: [
            for (final p in who) DropdownMenuItem(value: p, child: Text(p.isEmpty ? 'Everyone' : p, overflow: TextOverflow.ellipsis)),
          ],
          onChanged: (v) => range.setPerson(v ?? ''),
        ),
      ),
      if (trailing != null) trailing!,
    ]);
  }
}
