import 'package:cloud_firestore/cloud_firestore.dart';

/// Where things live in Firestore.
class Db {
  static FirebaseFirestore get fs => FirebaseFirestore.instance;

  static CollectionReference<Map<String, dynamic>> get users => fs.collection('users');
  static CollectionReference<Map<String, dynamic>> get ecReadings => fs.collection('ec_readings');

  /// One record per yard: the round its testing is in now (ec_yards/{yard name}).
  static CollectionReference<Map<String, dynamic>> get ecYards => fs.collection('ec_yards');

  /// Public flag: set once the first admin exists.
  static DocumentReference<Map<String, dynamic>> get setup => fs.collection('config').doc('setup');
  static DocumentReference<Map<String, dynamic>> get ecConfig => fs.collection('config').doc('ec');

  /// Today's message shown on first opening (written by the FCP Bridge script or an admin).
  static DocumentReference<Map<String, dynamic>> get daily => fs.collection('config').doc('daily');
}

/// Dates and times in India time, whatever the phone or browser is set to.
class Ist {
  static const _offset = Duration(hours: 5, minutes: 30);
  static const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

  /// Now, as India wall-clock time (fields read as IST).
  static DateTime now() => DateTime.now().toUtc().add(_offset);

  static DateTime of(DateTime t) => t.toUtc().add(_offset);

  static String _two(int n) => n.toString().padLeft(2, '0');

  /// yyyy-MM-dd
  static String date(DateTime ist) => '${ist.year.toString().padLeft(4, '0')}-${_two(ist.month)}-${_two(ist.day)}';

  static String today() => date(now());

  /// HH:mm
  static String time(DateTime ist) => '${_two(ist.hour)}:${_two(ist.minute)}';

  static DateTime parse(String ymd) {
    final p = ymd.split('-');
    return DateTime.utc(int.parse(p[0]), int.parse(p[1]), int.parse(p[2]));
  }

  /// The day as a local DateTime (for date pickers).
  static DateTime localDay(String ymd) {
    final d = parse(ymd);
    return DateTime(d.year, d.month, d.day);
  }

  static String shift(String ymd, int days) => date(parse(ymd).add(Duration(days: days)));

  /// 6 Dec 2026
  static String pretty(String ymd) {
    if (ymd.length != 10) return ymd;
    final d = parse(ymd);
    return '${d.day} ${_months[d.month - 1]} ${d.year}';
  }

  /// 6 Dec
  static String short(String ymd) {
    if (ymd.length != 10) return ymd;
    final d = parse(ymd);
    return '${d.day} ${_months[d.month - 1]}';
  }

  /// Days from a to b (b - a).
  static int daysBetween(String a, String b) => parse(b).difference(parse(a)).inDays;
}

/// Number display without trailing zeros: 0.70 → 0.7, 1.125 → 1.125, 3 → 3.
String num3(double? v) {
  if (v == null) return '–';
  var s = v.toStringAsFixed(3);
  if (s.contains('.')) {
    s = s.replaceFirst(RegExp(r'0+$'), '');
    s = s.replaceFirst(RegExp(r'\.$'), '');
  }
  return s;
}
