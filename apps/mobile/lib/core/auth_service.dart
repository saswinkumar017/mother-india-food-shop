import "dart:async";

import "package:firebase_auth/firebase_auth.dart";
import "package:flutter/foundation.dart";
import "package:google_sign_in/google_sign_in.dart";
import "package:shared_preferences/shared_preferences.dart";

import "api_client.dart";
import "content_repository.dart";

class AuthUser {
  const AuthUser({
    required this.uid,
    required this.email,
    required this.name,
    required this.token,
    this.role = "regular",
    this.photoUrl = "",
  });

  final String uid;
  final String email;
  final String name;
  final String token;
  final String role;
  final String photoUrl;

  bool get isAdmin => role == "admin";

  AuthUser copyWith({String? token, String? role}) => AuthUser(
        uid: uid,
        email: email,
        name: name,
        token: token ?? this.token,
        role: role ?? this.role,
        photoUrl: photoUrl,
      );
}

/// Firebase Auth is the identity provider. Email/password and Google both
/// produce a Firebase ID token; the same token authorises every /api/v1 write.
/// The role shown in the app comes from the custom claim, with the Firestore
/// user record as the authoritative fallback.
class AuthService {
  final ValueNotifier<AuthUser?> current = ValueNotifier<AuthUser?>(null);
  SharedPreferences? _prefs;

  Future<void> init() async {
    _prefs = await SharedPreferences.getInstance();
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      await _clearStored();
      return;
    }
    await _adopt(user);
  }

  Future<void> signUp({required String email, required String password, required String name}) async {
    try {
      final credential = await FirebaseAuth.instance.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      final user = credential.user;
      if (user == null) throw const AuthFailure("Could not create the account.");
      if (name.trim().isNotEmpty) await user.updateDisplayName(name.trim());
      await user.reload();
      await _adopt(FirebaseAuth.instance.currentUser ?? user);
    } on FirebaseAuthException catch (error) {
      throw AuthFailure(_emailMessage(error));
    }
  }

  Future<void> signIn({required String email, required String password}) async {
    try {
      final credential = await FirebaseAuth.instance.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      final user = credential.user;
      if (user == null) throw const AuthFailure("Could not sign in.");
      await _adopt(user);
    } on FirebaseAuthException catch (error) {
      throw AuthFailure(_emailMessage(error));
    }
  }

  Future<void> resetPassword(String email) async {
    try {
      await FirebaseAuth.instance.sendPasswordResetEmail(email: email.trim());
    } on FirebaseAuthException catch (error) {
      throw AuthFailure(_emailMessage(error));
    }
  }

  /// Google OAuth is native on Android. Firebase Auth exchanges the Google
  /// credential for an ID token, which is then used on every /api/v1 request.
  Future<void> signInWithGoogle() async {
    try {
      final account = await GoogleSignIn.instance.authenticate();
      await _exchangeGoogleAccount(account);
    } on AuthFailure {
      rethrow;
    } catch (error) {
      debugPrint("Google sign-in error: $error");
      throw AuthFailure(_googleMessage(error));
    }
  }

  /// Used by the authenticationEvents stream when Google restores a session.
  Future<void> adoptGoogleAccount(GoogleSignInAccount account) async {
    try {
      await _exchangeGoogleAccount(account);
    } catch (error) {
      debugPrint("Google session restore failed: $error");
    }
  }

  /// A Google ID token is not a Firebase ID token. Firebase Auth must exchange
  /// it first; only the resulting Firebase ID token is valid on /api/v1.
  Future<void> _exchangeGoogleAccount(GoogleSignInAccount account) async {
    final idToken = account.authentication.idToken;
    if (idToken == null) {
      throw const AuthFailure("Google did not return an ID token. Check that the app's signing certificate is registered in Firebase.");
    }
    final credential = GoogleAuthProvider.credential(idToken: idToken);
    final userCredential = await FirebaseAuth.instance.signInWithCredential(credential);
    final user = userCredential.user;
    if (user == null) throw const AuthFailure("Google sign-in failed.");
    await _adopt(user);
  }

  Future<void> _adopt(User user) async {
    final token = await user.getIdToken() ?? "";
    // The provision call below is authenticated, so the token must be on the
    // client BEFORE any request is made.
    apiClient.setIdToken(token.isEmpty ? null : token);
    // Password and Google identities both reach this point. Ask the API to
    // create/refresh the authoritative user record; the app never writes
    // Firestore itself.
    String? provisionedRole;
    if (token.isNotEmpty) {
      provisionedRole = await _provision(user, token);
    }
    final result = await user.getIdTokenResult();
    final claimRole = result.claims?["role"] as String?;
    final authUser = AuthUser(
      uid: user.uid,
      email: user.email ?? "",
      name: user.displayName ?? user.email?.split("@").first ?? "Guest",
      token: token,
      // The server's Firestore role is authoritative; a stale custom claim
      // must not demote an administrator to a regular customer.
      role: provisionedRole ?? claimRole ?? "regular",
      photoUrl: user.photoURL ?? "",
    );
    await _persist(authUser);
    // Always refresh from Firestore: an admin role can be granted after the
    // account was first created, so even a valid claim can be stale.
    unawaited(_resolveRole(authUser));
  }

  /// Create/refresh users/{uid} through the API, retrying briefly so a cold
  /// API or a flaky connection does not leave an OAuth account without a
  /// Firestore record.
  Future<String?> _provision(User user, String token) async {
    for (var attempt = 0; attempt < 3; attempt++) {
      try {
        final response = await apiClient.post("/auth/provision", {
          "name": user.displayName ?? user.email?.split("@")[0] ?? "Customer",
        });
        final role = response["role"] as String?;
        if (role != null && role.isNotEmpty) return role;
      } catch (error) {
        debugPrint("User provisioning attempt ${attempt + 1} failed: $error");
      }
      if (attempt < 2) await Future<void>.delayed(Duration(milliseconds: 400 * (attempt + 1)));
    }
    return null;
  }

  Future<void> _resolveRole(AuthUser user) async {
    final record = await contentRepository.user(user.uid);
    final role = record?["role"] as String?;
    if (role == null || role == user.role) return;
    final updated = user.copyWith(role: role);
    await _persist(updated);
  }

  /// Refresh the token after an admin changes the role or the balance.
  Future<void> refresh() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user != null) await _adopt(user);
  }

  Future<void> _persist(AuthUser user) async {
    await _prefs?.setString("uid", user.uid);
    await _prefs?.setString("email", user.email);
    await _prefs?.setString("name", user.name);
    await _prefs?.setString("token", user.token);
    await _prefs?.setString("role", user.role);
    current.value = user;
  }

  Future<void> _clearStored() async {
    await _prefs?.remove("token");
    await _prefs?.remove("uid");
    await _prefs?.remove("email");
    await _prefs?.remove("name");
    await _prefs?.remove("role");
    apiClient.setIdToken(null);
    current.value = null;
  }

  Future<void> signOut() async {
    await _clearStored();
    try {
      await GoogleSignIn.instance.signOut();
    } catch (error) {
      debugPrint("Google sign-out failed: $error");
    }
    await FirebaseAuth.instance.signOut();
  }

  String _emailMessage(FirebaseAuthException error) {
    switch (error.code) {
      case "invalid-email":
        return "Enter a valid email address.";
      case "weak-password":
        return "Use at least 6 characters.";
      case "email-already-in-use":
        return "That email already has an account. Sign in instead.";
      case "invalid-credential":
      case "wrong-password":
      case "user-not-found":
        return "Email or password is incorrect.";
      case "too-many-requests":
        return "Too many attempts. Try again in a minute.";
      case "network-request-failed":
        return "Could not reach Firebase. Check your connection.";
      case "operation-not-allowed":
        return "Email sign-in is disabled for this project.";
      default:
        return error.message ?? "Authentication failed.";
    }
  }

  String _googleMessage(Object error) {
    final text = error.toString().toLowerCase();
    if (text.contains("canceled") || text.contains("cancelled")) {
      return "Google sign-in was cancelled. If you did not cancel it, the app's signing certificate is not registered for Google sign-in.";
    }
    if (text.contains("network")) return "Could not reach Google. Check your connection.";
    return error.toString();
  }
}

class AuthFailure implements Exception {
  const AuthFailure(this.message);
  final String message;

  @override
  String toString() => message;
}

final authService = AuthService();
