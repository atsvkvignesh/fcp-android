import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart' show kIsWeb;

/// Firebase settings, passed in at build time (config/firebase.json → --dart-define-from-file).
/// None of these are secret: Firebase keeps data safe with the security rules, not the key.
class FcpFirebase {
  static const projectId = String.fromEnvironment('FCP_PROJECT', defaultValue: 'fibro-coir');
  static const apiKey = String.fromEnvironment('FCP_API_KEY');
  static const androidAppId = String.fromEnvironment('FCP_ANDROID_APP_ID');
  static const webAppId = String.fromEnvironment('FCP_WEB_APP_ID');
  static const senderId = String.fromEnvironment('FCP_SENDER_ID', defaultValue: '763602141191');

  /// Build number from GitHub (shown on screen so you can tell which version a phone has).
  static const build = String.fromEnvironment('FCP_BUILD', defaultValue: 'dev');

  /// Test builds that talk to the Firebase emulators instead of the real project.
  static const useEmulator = bool.fromEnvironment('FCP_EMULATOR');

  /// Screenshot builds only: a value from the page address, e.g. ?page=ec&tab=readings.
  static String? demoParam(String name) => useEmulator ? Uri.base.queryParameters[name] : null;

  static String get emulatorHost => kIsWeb ? '127.0.0.1' : '10.0.2.2';

  static String get _appId => kIsWeb ? webAppId : androidAppId;

  static bool get configured => useEmulator || (apiKey.isNotEmpty && _appId.isNotEmpty);

  static FirebaseOptions get options {
    if (useEmulator) {
      return const FirebaseOptions(
        apiKey: 'demo-key',
        appId: '1:000000000000:web:0000000000000000',
        messagingSenderId: '000000000000',
        projectId: 'demo-fcp',
      );
    }
    return FirebaseOptions(
      apiKey: apiKey,
      appId: _appId,
      messagingSenderId: senderId,
      projectId: projectId,
      authDomain: '$projectId.firebaseapp.com',
      storageBucket: '$projectId.firebasestorage.app',
    );
  }
}
