import "dart:io";

import "package:firebase_core/firebase_core.dart";

/// Public Android client identifiers — safe to commit.
class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (Platform.isAndroid) return android;
    throw UnsupportedError("This app targets Android only.");
  }

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: "AIzaSyBJUY7KF-KDX-vpetmBw-W_zSfQKrSnvd4",
    appId: "1:267283807316:android:66dec82ce6e6ca09cd81c1",
    messagingSenderId: "267283807316",
    projectId: "mother-india-food-shop",
    storageBucket: "mother-india-food-shop.firebasestorage.app",
  );
}
