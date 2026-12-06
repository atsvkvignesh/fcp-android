import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:material_ui/material_ui.dart';

import 'access.dart';
import 'db.dart';
import 'firebase_config.dart';

/// Who is signed in, and their profile (access rights) as it changes.
class Session extends ChangeNotifier {
  Session() {
    _authSub = FirebaseAuth.instance.authStateChanges().listen(_onAuth);
  }

  StreamSubscription<User?>? _authSub;
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _profileSub;

  User? user;
  UserProfile? profile;

  /// true until we know whether someone is signed in and have their profile.
  bool loading = true;
  String? problem;

  void _onAuth(User? u) {
    _profileSub?.cancel();
    user = u;
    profile = null;
    problem = null;
    if (u == null) {
      loading = false;
      notifyListeners();
      return;
    }
    loading = true;
    notifyListeners();
    _profileSub = Db.users.doc(u.uid).snapshots().listen((s) {
      profile = s.exists ? UserProfile.fromDoc(s) : null;
      loading = false;
      problem = null;
      notifyListeners();
    }, onError: (Object e) {
      loading = false;
      problem = Auth.message(e);
      notifyListeners();
    });
  }

  @override
  void dispose() {
    _authSub?.cancel();
    _profileSub?.cancel();
    super.dispose();
  }
}

/// Gives every screen the session: Scope.of(context).
class Scope extends InheritedNotifier<Session> {
  const Scope({super.key, required Session session, required super.child}) : super(notifier: session);

  static Session of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<Scope>()!.notifier!;

  /// The signed-in profile. Only use below the sign-in gate.
  static UserProfile me(BuildContext context) => of(context).profile!;
}

/// Sign-in with a user name. Firebase needs an e-mail address, so each user name maps to
/// one that is never mailed: name@app.fibrocoirproducts.com
class Auth {
  static const domain = 'app.fibrocoirproducts.com';

  static String clean(String username) => username.trim().toLowerCase();

  static String emailFor(String username) => '${clean(username)}@$domain';

  static String usernameOf(String? email) => (email ?? '').split('@').first;

  static bool validUsername(String u) => RegExp(r'^[a-z0-9._-]{3,30}$').hasMatch(clean(u));

  static const usernameRule = '3 to 30 letters, numbers, dot, dash or underscore. No spaces.';

  static Future<void> signIn(String username, String password) =>
      FirebaseAuth.instance.signInWithEmailAndPassword(email: emailFor(username), password: password);

  static Future<void> signOut() => FirebaseAuth.instance.signOut();

  /// Creates a sign-in for someone else without signing the admin out: it runs on a second,
  /// throw-away Firebase app. Returns the new person's uid.
  static Future<String> createLogin(String username, String password) async {
    final app = await Firebase.initializeApp(
      name: 'add-user-${DateTime.now().microsecondsSinceEpoch}',
      options: Firebase.app().options,
    );
    try {
      final auth = FirebaseAuth.instanceFor(app: app);
      if (FcpFirebase.useEmulator) {
        await auth.useAuthEmulator(FcpFirebase.emulatorHost, 9099);
      }
      final cred = await auth.createUserWithEmailAndPassword(email: emailFor(username), password: password);
      final uid = cred.user!.uid;
      await auth.signOut();
      return uid;
    } finally {
      await app.delete();
    }
  }

  /// First run only: makes the first admin, signs them in, and closes first-run set-up.
  static Future<void> createFirstAdmin(String name, String username, String password) async {
    final cred = await FirebaseAuth.instance
        .createUserWithEmailAndPassword(email: emailFor(username), password: password);
    final uid = cred.user!.uid;
    final batch = Db.fs.batch();
    batch.set(Db.users.doc(uid), {
      'username': clean(username),
      'name': name.trim(),
      'role': 'admin',
      'active': true,
      'perms': <String, String>{},
      'createdAt': FieldValue.serverTimestamp(),
      'createdBy': uid,
    });
    batch.set(Db.setup, {'done': true, 'at': FieldValue.serverTimestamp(), 'by': uid});
    await batch.commit();
  }

  static Future<void> changeMyPassword(String current, String next) async {
    final u = FirebaseAuth.instance.currentUser;
    if (u == null || u.email == null) throw StateError('Not signed in.');
    await u.reauthenticateWithCredential(EmailAuthProvider.credential(email: u.email!, password: current));
    await u.updatePassword(next);
  }

  /// Plain words for the errors people actually hit.
  static String message(Object e) {
    if (e is FirebaseAuthException) {
      switch (e.code) {
        case 'invalid-credential':
        case 'wrong-password':
        case 'user-not-found':
        case 'invalid-email':
          return 'User name or password is wrong.';
        case 'user-disabled':
          return 'This user has been switched off. Ask the admin.';
        case 'too-many-requests':
          return 'Too many tries. Wait a few minutes and try again.';
        case 'email-already-in-use':
          return 'That user name is already taken.';
        case 'weak-password':
          return 'Password needs at least 6 characters.';
        case 'network-request-failed':
          return 'No internet connection.';
        case 'requires-recent-login':
          return 'Sign in again, then try once more.';
        case 'operation-not-allowed':
          return 'Sign-in is not switched on in Firebase yet (Authentication → Email/Password).';
      }
      if ('${e.message}'.contains('CONFIGURATION_NOT_FOUND')) {
        return 'Sign-in is not switched on in Firebase yet (Authentication → Email/Password).';
      }
      return e.message ?? e.code;
    }
    if (e is FirebaseException) {
      if (e.code == 'permission-denied') return 'You do not have access to this.';
      if (e.code == 'unavailable') return 'No connection to the server.';
      return e.message ?? e.code;
    }
    return e.toString();
  }
}
