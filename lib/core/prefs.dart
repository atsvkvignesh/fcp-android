import 'package:shared_preferences/shared_preferences.dart';

/// Small things this device remembers: light/dark choice, and the day the daily message was shown.
class Prefs {
  static SharedPreferences? _p;

  static Future<void> load() async {
    try {
      _p = await SharedPreferences.getInstance();
    } catch (_) {
      _p = null; // private browser windows etc.: just don't remember
    }
  }

  /// 'system', 'light' or 'dark'
  static String get theme => _p?.getString('theme') ?? 'system';
  static Future<void> setTheme(String v) async {
    await _p?.setString('theme', v);
  }

  static String get dailySeen => _p?.getString('daily_seen') ?? '';
  static Future<void> setDailySeen(String day) async {
    await _p?.setString('daily_seen', day);
  }
}
