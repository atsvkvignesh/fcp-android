import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';

/// What a person may do in one module. Entering and viewing are separate: an operator can
/// enter readings without seeing the reports, and a viewer can see reports without entering.
enum Level {
  none('No access'),
  enter('Enter only'),
  view('View only'),
  both('Enter & view'),
  manage('Manage');

  const Level(this.label);
  final String label;

  String get help => switch (this) {
        Level.none => 'Cannot see this module',
        Level.enter => 'Adds entries and sees only their own',
        Level.view => 'Sees all records and reports',
        Level.both => 'Adds entries and sees all records and reports',
        Level.manage => 'Also edits, deletes and sets the module up',
      };

  bool get canEnter => this == Level.enter || this == Level.both || this == Level.manage;
  bool get canView => this == Level.view || this == Level.both || this == Level.manage;
  bool get canManage => this == Level.manage;

  static Level parse(Object? v) =>
      Level.values.firstWhere((l) => l.name == v, orElse: () => Level.none);
}

/// The parts of the app. Access is given per module.
enum Module {
  ec('ec', 'EC readings', Icons.science_outlined, ready: true),
  husk('husk', 'Husk purchase', Icons.local_shipping_outlined),
  fuel('fuel', 'Fuel', Icons.local_gas_station_outlined),
  stock('stock', 'Stock', Icons.inventory_2_outlined),
  stores('stores', 'Stores', Icons.handyman_outlined),
  fleet('fleet', 'Fleet', Icons.directions_car_outlined),
  water('water', 'Water tanker', Icons.water_drop_outlined),
  attendance('attendance', 'Attendance', Icons.fingerprint);

  const Module(this.key, this.title, this.icon, {this.ready = false});
  final String key;
  final String title;
  final IconData icon;

  /// false: shown as "coming" until it is built.
  final bool ready;

  String get plan => switch (this) {
        Module.ec => 'Belt, block and yard EC readings',
        Module.husk => 'Our load readings against vendor entries',
        Module.fuel => 'Diesel bills and vehicle fuel',
        Module.stock => 'Coco peat, chips and fibre in and out',
        Module.stores => 'Machine spares and tools',
        Module.fleet => 'Vehicles, service and papers',
        Module.water => 'Tanker loads from the gate reader',
        Module.attendance => 'Fingerprint attendance and overtime',
      };
}

/// The signed-in person, from users/{uid}.
class UserProfile {
  UserProfile({
    required this.uid,
    required this.username,
    required this.name,
    required this.role,
    required this.active,
    required this.perms,
  });

  final String uid;
  final String username;
  final String name;

  /// 'admin' or 'user'
  final String role;
  final bool active;
  final Map<String, Level> perms;

  bool get isAdmin => role == 'admin';

  Level level(Module m) => isAdmin ? Level.manage : (perms[m.key] ?? Level.none);

  bool canEnter(Module m) => active && level(m).canEnter;
  bool canView(Module m) => active && level(m).canView;
  bool canManage(Module m) => active && level(m).canManage;
  bool hasAny(Module m) => active && level(m) != Level.none;

  String get initials {
    final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return '?';
    if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
    return (parts.first.substring(0, 1) + parts.last.substring(0, 1)).toUpperCase();
  }

  static UserProfile fromDoc(DocumentSnapshot<Map<String, dynamic>> d) {
    final m = d.data() ?? const <String, dynamic>{};
    final raw = (m['perms'] as Map?) ?? const {};
    return UserProfile(
      uid: d.id,
      username: (m['username'] ?? '').toString(),
      name: (m['name'] ?? m['username'] ?? '').toString(),
      role: m['role'] == 'admin' ? 'admin' : 'user',
      active: m['active'] != false,
      perms: {for (final e in raw.entries) e.key.toString(): Level.parse(e.value)},
    );
  }

  static Map<String, String> permsToMap(Map<String, Level> p) => {
        for (final e in p.entries)
          if (e.value != Level.none) e.key: e.value.name,
      };
}
