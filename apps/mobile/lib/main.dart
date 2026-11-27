import "package:cloud_firestore/cloud_firestore.dart";
import "package:firebase_core/firebase_core.dart";
import "package:flutter/material.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:google_sign_in/google_sign_in.dart";

import "app.dart";
import "core/auth_service.dart";
import "firebase_options.dart";

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  // Offline reads of menu, card and statement are served from the local cache.
  FirebaseFirestore.instance.settings = const Settings(persistenceEnabled: true);

  final googleSignIn = GoogleSignIn.instance;
  await googleSignIn.initialize(
    serverClientId: "267283807316-ibraq6ui5uelc79r7aju1ctu2mntgm10.apps.googleusercontent.com",
  );

  // Restore the stored session before any Google callback can run.
  await authService.init();

  googleSignIn.authenticationEvents.listen((event) {
    if (event is GoogleSignInAuthenticationEventSignIn) {
      debugPrint("GSI event: signed in ${event.user.email}");
      authService.adoptGoogleAccount(event.user);
    }
  }, onError: (Object error) {
    debugPrint("GSI stream error: $error");
  });
  // Firebase Auth already restores the session from `authService.init()`.
  // Google's lightweight authentication opens an account chooser on some
  // Android builds, so it is not attempted at launch.

  runApp(const ProviderScope(child: MotherIndiaApp()));
}
