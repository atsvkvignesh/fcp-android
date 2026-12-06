import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';

/// What a person may do in one module. Each level includes the ones below it.
enum Level {
  none(0, 'No access'),
  view(1, 'View'),
  enter(2, 'Enter'),
  manage(3, 'Manage');

  const Level(this.rank, this.label);
  final int rank;
  final String label;

  String get help => switch (this) {
        Level.none => 'Cannot see this module',
        Level.view => 'Sees records and reports',
        Level.enter => 'Adds entries, sees records',
        Level.manage => 'Edits, deletes and sets the module up',
      };

  static Level parse(Object? v) =>
      Level.values.firstWhere((l) => l.name == v, orElse: () => Level.none);

  bool atLeast(Level other) => rank >= other.rank;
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

  bool can(Module m, Level l) => active && level(m).atLeast(l);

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
