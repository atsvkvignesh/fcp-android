import 'package:material_ui/material_ui.dart';

import '../../core/access.dart';
import '../../ui/kit.dart';
import '../../ui/theme.dart';

/// Placeholder for modules not built yet: what they will do, taken from today's forms and sheets.
class ComingSoonPage extends StatelessWidget {
  const ComingSoonPage({super.key, required this.module});
  final Module module;

  static const _plans = <Module, List<String>>{
    Module.husk: [
      'Driver load entry in the app (replaces the "Husk Purchase VCP FCP" form): truck, vendor, driver, place, '
          'box size, height/width/length, green and brown husk count and price, unloading point',
      'Vendor entries (replaces the "HUSK Vendor DATA" form)',
      'Match our loads against vendor entries, mark loads missing on either side',
      'Summary: count and cost differences per vendor',
    ],
    Module.fuel: [
      'Diesel bills (replaces the "Diesel Fuel" form): bunk, date, bill no., litres, receipt no., amount, note, bill photo',
      'Fuel given to each vehicle, with odometer',
      'Monthly litres and cost per vehicle',
    ],
    Module.stock: [
      'Stock IN and OUT (replaces "COCO PEAT GODOWN STOCK"): material, condition (dry, half dry), bags, godown, yards',
      'Half dry and full dry stock counts per place',
      'Fibre: white and brown, counted in bundles and kilos',
      'Live stock per material, godown and yard, with history',
    ],
    Module.stores: ['Machine spares and tools, issue and receive, photos and QR codes'],
    Module.fleet: ['Vehicles, service reminders, papers and expiry dates'],
    Module.water: ['Water tanker loads from the gate NFC reader'],
    Module.attendance: [
      'Fingerprint device sends each punch here; a sheet copy stays up to date',
      'Daily attendance, overtime and the watchman on duty',
      'Add worker from the app puts the device in enrol mode',
    ],
  };

  @override
  Widget build(BuildContext context) {
    final items = _plans[module] ?? const <String>[];
    return PageBody(maxWidth: 900, children: [
      PageHeader(title: module.title, subtitle: module.plan),
      const SizedBox(height: 20),
      Panel(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          EmptyState(
            icon: module.icon,
            title: module == Module.husk ? 'Coming next' : 'Planned',
            body: 'This module is not built yet. Here is what it will do.',
          ),
          for (final t in items)
            Padding(
              padding: const EdgeInsets.only(bottom: 10, left: 8, right: 8),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Padding(
                  padding: EdgeInsets.only(top: 2),
                  child: Icon(Icons.check_circle_outline, size: 18, color: Fcp.primary),
                ),
                const SizedBox(width: 10),
                Expanded(child: Text(t, style: const TextStyle(fontSize: 14, height: 1.4))),
              ]),
            ),
        ]),
      ),
    ]);
  }
}
