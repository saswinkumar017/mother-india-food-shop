import "package:firebase_auth/firebase_auth.dart";
import "package:firebase_core/firebase_core.dart";
import "package:flutter/foundation.dart";

/// Firebase client configuration comes from the platform files generated from
/// `android/app/google-services.json`. No secret key belongs in this app.
bool get hasFirebaseConfig {
  try {
    return Firebase.apps.isNotEmpty;
  } catch (_) {
    return false;
  }
}

/// Initializes the default Firebase app once from `google-services.json`.
/// Missing or broken platform configuration leaves auth unconfigured and push
/// disabled instead of crashing app startup.
Future<void> initFirebase() async {
  if (hasFirebaseConfig) return;
  try {
    await Firebase.initializeApp();
  } catch (error) {
    debugPrint("Firebase initialization failed: $error");
  }
}

/// The Firebase Auth client when Firebase has been initialized, otherwise null.
FirebaseAuth? get firebaseAuth {
  if (!hasFirebaseConfig) return null;
  try {
    return FirebaseAuth.instance;
  } catch (_) {
    return null;
  }
}
