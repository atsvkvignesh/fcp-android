import 'package:cloud_firestore/cloud_firestore.dart';

import '../../core/db.dart';

/// EC set-up: limits per point, the yard list and the material conditions. config/ec
/// A yard drawn as a grid of sections: rows A, B, C ... and columns 1, 2, 3 ...
class YardGridSize {
  const YardGridSize(this.rows, this.cols);
  final int rows;
  final int cols;

  static String rowName(int r) => String.fromCharCode(65 + r);
  static String cell(int r, int c) => '${rowName(r)}${c + 1}';

  bool contains(String section) {
    if (section.length < 2) return false;
    final r = section.codeUnitAt(0) - 65;
    final c = int.tryParse(section.substring(1));
    return r >= 0 && r < rows && c != null && c >= 1 && c <= cols;
  }

  Map<String, int> toMap() => {'rows': rows, 'cols': cols};
}

class EcConfig {
  const EcConfig({required this.limits, required this.yards, required this.conditions, this.grids = const {}});

  final Map<String, double> limits;
  final List<String> yards;
  final List<String> conditions;

  /// yard name → its grid of sections; yards without one have no map
  final Map<String, YardGridSize> grids;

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
      grids: {
        for (final e in ((m['grids'] as Map?) ?? const {}).entries)
          if (e.value is Map && (e.value as Map)['rows'] is num && (e.value as Map)['cols'] is num)
            e.key.toString(): YardGridSize(
              ((e.value as Map)['rows'] as num).toInt().clamp(1, 26),
              ((e.value as Map)['cols'] as num).toInt().clamp(1, 30),
            ),
      },
    );
  }

  Map<String, dynamic> toMap() => {
        'limits': limits,
        'yards': yards,
        'conditions': conditions,
        'grids': {for (final e in grids.entries) e.key: e.value.toMap()},
      };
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
    this.round = 1,
    this.note = '',
    this.section = '',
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

  /// testing round of the yard (1, 2, 3 ...): a new round after spraying or any other process.
  /// Readings from before rounds existed count as round 1.
  final int round;

  /// optional: what was done or where (e.g. "after 2nd water spray, north end")
  final String note;

  /// square of the yard's grid the sample came from, e.g. C4 ('' if not given)
  final String section;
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
      round: (m['round'] is num) ? (m['round'] as num).toInt() : 1,
      note: (m['note'] ?? '').toString(),
      section: (m['section'] ?? '').toString(),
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
  static String yardKey(String yard) => yard.replaceAll('/', '-').trim();

  /// The round a yard is in now (1 if nobody has set one).
  static Stream<int> yardRound(String yard) => Db.ecYards
      .doc(yardKey(yard))
      .snapshots()
      .map((s) => (s.data()?['round'] is num) ? (s.data()!['round'] as num).toInt() : 1);

  static Future<int> yardRoundNow(String yard) async {
    try {
      final s = await Db.ecYards.doc(yardKey(yard)).get().timeout(const Duration(seconds: 4));
      final r = s.data()?['round'];
      return r is num ? r.toInt() : 1;
    } catch (_) {
      return 1;
    }
  }

  /// Moves a yard to another round; everyone's next reading of that yard uses it.
  static void setYardRound(String yard, int round,
      {String note = '', required String uid, required String name, required void Function(String) onError}) {
    Db.ecYards.doc(yardKey(yard)).set({
      'yard': yard,
      'round': round,
      'note': note.trim(),
      'by': uid,
      'byName': name,
      'at': FieldValue.serverTimestamp(),
    }).catchError((Object e) => onError(e.toString()));
  }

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
    int round = 1,
    String note = '',
    String section = '',
  }) {
    final now = Ist.now();
    Db.ecReadings.doc().set({
      'date': Ist.date(now),
      'time': Ist.time(now),
      'sampleNo': sampleNo.trim(),
      'point': point,
      'yard': point == 'Yard' ? yard : '',
      'condition': point == 'Yard' ? condition : '',
      'round': point == 'Yard' ? round : 1,
      'note': note.trim(),
      'section': point == 'Yard' ? section : '',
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
    int round = 1,
    String? note,
    String? section,
  }) {
    Db.ecReadings.doc(r.id).update({
      if (note != null) 'note': note.trim(),
      if (section != null) 'section': point == 'Yard' ? section : '',
      'sampleNo': sampleNo.trim(),
      'point': point,
      'yard': point == 'Yard' ? yard : '',
      'condition': point == 'Yard' ? condition : '',
      'round': point == 'Yard' ? round : 1,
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
