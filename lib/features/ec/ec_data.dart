import 'package:cloud_firestore/cloud_firestore.dart';

import '../../core/db.dart';

/// EC set-up: limits per point, the yard list and the material conditions. config/ec
class EcConfig {
  const EcConfig({required this.limits, required this.yards, required this.conditions});

  final Map<String, double> limits;
  final List<String> yards;
  final List<String> conditions;

  static const points = ['Belt', 'Block', 'Yard'];

  static const defaults = EcConfig(
    limits: {'Belt': 0.70, 'Block': 1.10, 'Yard': 0.30},
    yards: [
      'Balan Kulivaial Yard 1',
      'Balan Kulivaial Yard 2',
      'Balan Kannimula Valial Yard',
      'Balan Mango Trees Yard',
      'Balan L Bed',
    ],
    conditions: ['Dry', 'Half dry — from the kumi', 'Half dry', 'Wet'],
  );

  double limit(String point) => limits[point] ?? defaults.limits[point] ?? defaults.limits['Yard']!;

  static EcConfig from(Map<String, dynamic>? m) {
    if (m == null) return defaults;
    final l = (m['limits'] as Map?) ?? const {};
    List<String> list(Object? v, List<String> fb) {
      if (v is List) {
        final out = v.map((e) => e.toString().trim()).where((e) => e.isNotEmpty).toList();
        if (out.isNotEmpty) return out;
      }
      return fb;
    }

    return EcConfig(
      limits: {
        for (final p in points) p: (l[p] is num) ? (l[p] as num).toDouble() : defaults.limits[p]!,
      },
      yards: list(m['yards'], defaults.yards),
      conditions: list(m['conditions'], defaults.conditions),
    );
  }

  Map<String, dynamic> toMap() => {'limits': limits, 'yards': yards, 'conditions': conditions};
}

/// One EC reading. ec_readings/{id}
class EcReading {
  EcReading({
    required this.id,
    required this.date,
    required this.time,
    required this.sampleNo,
    required this.point,
    required this.yard,
    required this.condition,
    required this.ec,
    required this.limit,
    required this.by,
    required this.byName,
    this.at,
    this.pending = false,
  });

  final String id;

  /// yyyy-MM-dd and HH:mm, India time, when the reading was taken
  final String date;
  final String time;
  final String sampleNo;

  /// Belt, Block or Yard
  final String point;

  /// yard name, only for Yard readings
  final String yard;
  final String condition;
  final double ec;

  /// the limit in force when it was entered
  final double limit;
  final String by;
  final String byName;
  final DateTime? at;

  /// saved on the phone, not yet on the server
  final bool pending;

  bool get over => ec > limit;
  bool get hall => point == 'Belt' || point == 'Block';
  String get place => point == 'Yard' ? (yard.isEmpty ? 'Yard' : yard) : point;
  String get key => '$date $time';

  static EcReading fromDoc(DocumentSnapshot<Map<String, dynamic>> d) {
    final m = d.data() ?? const <String, dynamic>{};
    final at = m['at'];
    return EcReading(
      id: d.id,
      date: (m['date'] ?? '').toString(),
      time: (m['time'] ?? '').toString(),
      sampleNo: (m['sampleNo'] ?? '').toString(),
      point: (m['point'] ?? '').toString(),
      yard: (m['yard'] ?? '').toString(),
      condition: (m['condition'] ?? '').toString(),
      ec: (m['ec'] is num) ? (m['ec'] as num).toDouble() : 0,
      limit: (m['limit'] is num) ? (m['limit'] as num).toDouble() : EcConfig.defaults.limit((m['point'] ?? '').toString()),
      by: (m['by'] ?? '').toString(),
      byName: (m['byName'] ?? '').toString(),
      at: at is Timestamp ? at.toDate() : null,
      pending: d.metadata.hasPendingWrites,
    );
  }
}

/// Count, over-limit count, average, lowest, highest.
class EcStats {
  int n = 0;
  int over = 0;
  double sum = 0;
  double? min;
  double? max;

  void add(EcReading r) {
    n++;
    if (r.over) over++;
    sum += r.ec;
    if (min == null || r.ec < min!) min = r.ec;
    if (max == null || r.ec > max!) max = r.ec;
  }

  double? get avg => n == 0 ? null : (sum / n * 1000).round() / 1000;
  int get overPct => n == 0 ? 0 : (over * 100 / n).round();

  static EcStats of(Iterable<EcReading> rs) {
    final s = EcStats();
    for (final r in rs) {
      s.add(r);
    }
    return s;
  }

  /// stats per key, in first-seen order
  static Map<K, EcStats> by<K>(Iterable<EcReading> rs, K Function(EcReading) key) {
    final out = <K, EcStats>{};
    for (final r in rs) {
      out.putIfAbsent(key(r), () => EcStats()).add(r);
    }
    return out;
  }
}

/// Reads and writes EC data.
class EcRepo {
  static Stream<EcConfig> config() => Db.ecConfig.snapshots().map((s) => EcConfig.from(s.data()));

  static Future<void> saveConfig(EcConfig c, String uid) =>
      Db.ecConfig.set({...c.toMap(), 'updatedAt': FieldValue.serverTimestamp(), 'updatedBy': uid});

  /// Readings between two dates (inclusive), newest first.
  static Stream<List<EcReading>> range(String from, String to) => Db.ecReadings
      .where('date', isGreaterThanOrEqualTo: from)
      .where('date', isLessThanOrEqualTo: to)
      .snapshots(includeMetadataChanges: true)
      .map((q) => _sorted(q.docs.map(EcReading.fromDoc)));

  /// One person's readings on one day, newest first.
  static Stream<List<EcReading>> mine(String uid, String date) => Db.ecReadings
      .where('by', isEqualTo: uid)
      .where('date', isEqualTo: date)
      .snapshots(includeMetadataChanges: true)
      .map((q) => _sorted(q.docs.map(EcReading.fromDoc)));

  static List<EcReading> _sorted(Iterable<EcReading> rs) {
    final l = rs.toList();
    l.sort((a, b) {
      final k = b.key.compareTo(a.key);
      if (k != 0) return k;
      return (b.at ?? DateTime(2100)).compareTo(a.at ?? DateTime(2100));
    });
    return l;
  }

  /// Saves a reading. Works with no signal: it is kept on the phone and sent later.
  /// Returns at once; errors (like no access) come back through [onError].
  static void add({
    required String point,
    required String yard,
    required String condition,
    required String sampleNo,
    required double ec,
    required double limit,
    required String uid,
    required String name,
    required void Function(String) onError,
  }) {
    final now = Ist.now();
    Db.ecReadings.doc().set({
      'date': Ist.date(now),
      'time': Ist.time(now),
      'sampleNo': sampleNo.trim(),
      'point': point,
      'yard': point == 'Yard' ? yard : '',
      'condition': point == 'Yard' ? condition : '',
      'ec': ec,
      'limit': limit,
      'by': uid,
      'byName': name,
      'at': FieldValue.serverTimestamp(),
    }).catchError((Object e) => onError(e.toString()));
  }

  static void update(
    EcReading r, {
    required String point,
    required String yard,
    required String condition,
    required String sampleNo,
    required double ec,
    required double limit,
    required String uid,
    required void Function(String) onError,
  }) {
    Db.ecReadings.doc(r.id).update({
      'sampleNo': sampleNo.trim(),
      'point': point,
      'yard': point == 'Yard' ? yard : '',
      'condition': point == 'Yard' ? condition : '',
      'ec': ec,
      'limit': limit,
      'editedBy': uid,
      'editedAt': FieldValue.serverTimestamp(),
    }).catchError((Object e) => onError(e.toString()));
  }

  static void remove(EcReading r, {required void Function(String) onError}) {
    Db.ecReadings.doc(r.id).delete().catchError((Object e) => onError(e.toString()));
  }
}
