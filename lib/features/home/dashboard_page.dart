import 'package:material_ui/material_ui.dart';

import '../../core/access.dart';
import '../../core/db.dart';
import '../../core/session.dart';
import '../../ui/kit.dart';
import '../../ui/theme.dart';
import '../ec/ec_data.dart';
import '../ec/ec_widgets.dart';
import 'daily_message.dart';

/// Home: today at a glance, and every module with its status.
class DashboardPage extends StatelessWidget {
  const DashboardPage({super.key, required this.onOpen});
  final void Function(String key) onOpen;

  static const _days = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];

  String _hello(String name) {
    final h = Ist.now().hour;
    final parts = name.trim().split(RegExp(r'\s+'));
    final first = parts.firstWhere((p) => p.replaceAll('.', '').length > 2, orElse: () => name.trim());
    final part = h < 12 ? 'Good morning' : (h < 17 ? 'Good afternoon' : 'Good evening');
    return '$part, $first';
  }

  @override
  Widget build(BuildContext context) {
    final me = Scope.me(context);
    final today = Ist.today();
    final canSeeEc = me.canView(Module.ec);
    final canEnterEc = me.canEnter(Module.ec);
    return PageBody(children: [
      PageHeader(
        title: _hello(me.name),
        subtitle: '${_days[Ist.now().weekday - 1]}, ${Ist.pretty(today)}',
        actions: [
          if (canEnterEc)
            FilledButton.icon(
              onPressed: () => onOpen(Module.ec.key),
              icon: const Icon(Icons.add, size: 18),
              label: const Text('New EC reading'),
            ),
        ],
      ),
      const SizedBox(height: 20),
      if (canSeeEc)
        StreamBuilder<List<EcReading>>(
          stream: EcRepo.range(today, today),
          builder: (context, snap) {
            final rows = snap.data ?? const <EcReading>[];
            final all = EcStats.of(rows);
            final byPoint = EcStats.by(rows, (r) => r.point);
            String avg(String p) => num3(byPoint[p]?.avg);
            return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              AutoGrid(min: 180, children: [
                Kpi(label: 'EC readings today', value: '${all.n}', icon: Icons.science_outlined),
                Kpi(
                  label: 'Over limit today',
                  value: '${all.over}',
                  icon: Icons.warning_amber_rounded,
                  tone: all.over > 0 ? Fcp.bad : Fcp.good,
                  note: all.n == 0 ? 'No readings yet' : '${all.overPct}% of readings',
                ),
                Kpi(label: 'Belt average', value: avg('Belt'), icon: Icons.linear_scale, note: '${byPoint['Belt']?.n ?? 0} readings'),
                Kpi(label: 'Block average', value: avg('Block'), icon: Icons.view_module_outlined, note: '${byPoint['Block']?.n ?? 0} readings'),
                Kpi(label: 'Yard average', value: avg('Yard'), icon: Icons.grass_outlined, note: '${byPoint['Yard']?.n ?? 0} readings'),
              ]),
              const SizedBox(height: 16),
              Panel(
                title: 'Latest EC readings',
                subtitle: 'Today, newest first',
                trailing: TextButton(onPressed: () => onOpen(Module.ec.key), child: const Text('Open EC')),
                padding: rows.isEmpty ? const EdgeInsets.all(16) : EdgeInsets.zero,
                child: snap.hasError
                    ? Notice.bad(Auth.message(snap.error!))
                    : !snap.hasData
                        ? const Busy()
                        : rows.isEmpty
                            ? const EmptyState(icon: Icons.science_outlined, title: 'No EC readings yet today')
                            : EcReadingsTable(rows: rows.take(8).toList()),
              ),
              const SizedBox(height: 20),
            ]);
          },
        ),
      if (me.isAdmin) ...[
        const DailyMessagePanel(),
        const SizedBox(height: 20),
      ],
      Panel(
        title: 'Modules',
        subtitle: 'Built one at a time: EC first, then husk purchase, fuel and stock',
        child: AutoGrid(min: 240, children: [
          for (final m in Module.values)
            if (me.isAdmin || me.hasAny(m)) _ModuleCard(module: m, level: me.level(m), onOpen: () => onOpen(m.key)),
        ]),
      ),
    ]);
  }
}

class _ModuleCard extends StatelessWidget {
  const _ModuleCard({required this.module, required this.level, required this.onOpen});
  final Module module;
  final Level level;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final status = module.ready
        ? const Tag.good('Live')
        : module == Module.husk
            ? const Tag.info('Next')
            : const Tag('Planned');
    return Material(
      color: Fcp.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Fcp.radius), side: BorderSide(color: Fcp.line)),
      child: InkWell(
        borderRadius: BorderRadius.circular(Fcp.radius),
        onTap: onOpen,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(color: module.ready ? Fcp.primarySoft : Fcp.bg, borderRadius: BorderRadius.circular(8)),
              child: Icon(module.icon, size: 20, color: module.ready ? Fcp.primary : Fcp.muted),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Expanded(child: Text(module.title, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14.5))),
                  status,
                ]),
                const SizedBox(height: 4),
                Text(module.plan, style: TextStyle(color: Fcp.muted, fontSize: 12.5)),
                const SizedBox(height: 6),
                Text('Your access: ${level.label}', style: TextStyle(color: Fcp.faint, fontSize: 12)),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}
