import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:material_ui/material_ui.dart';

import 'app.dart';
import 'core/firebase_config.dart';
import 'core/prefs.dart';
import 'core/session.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Prefs.load();
  String? problem;
  if (!FcpFirebase.configured) {
    problem = 'not-configured';
  } else {
    try {
      await Firebase.initializeApp(options: FcpFirebase.options);
      // keep a copy of the data on the device: screens open at once and entries work offline
      FirebaseFirestore.instance.settings = const Settings(
        persistenceEnabled: true,
        cacheSizeBytes: Settings.CACHE_SIZE_UNLIMITED,
      );
      if (FcpFirebase.useEmulator) {
        FirebaseFirestore.instance.useFirestoreEmulator(FcpFirebase.emulatorHost, 8080);
        await FirebaseAuth.instance.useAuthEmulator(FcpFirebase.emulatorHost, 9099);
        // screenshot builds only: ?demo=<user> signs in as a seeded test user, ?demo=none signs out
        final demo = Uri.base.queryParameters['demo'];
        if (demo == 'none') {
          await FirebaseAuth.instance.signOut();
        } else if (demo != null) {
          await Auth.signIn(demo, 'demo-pass-123');
        }
      }
    } catch (e) {
      problem = e.toString();
    }
  }
  runApp(FcpApp(problem: problem));
}
