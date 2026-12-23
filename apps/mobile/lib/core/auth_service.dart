import "dart:async";

import "package:dio/dio.dart";
import "package:firebase_auth/firebase_auth.dart";
import "package:flutter/foundation.dart";
import "package:flutter/services.dart" show PlatformException;
import "package:google_sign_in/google_sign_in.dart";
import "package:shared_preferences/shared_preferences.dart";

import "api_client.dart";
import "chat.dart";
import "content_repository.dart";
import "firebase_config.dart";
import "local_cache.dart";

class AuthFailure implements Exception {
  const AuthFailure(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Maps Firebase Auth error codes and Google Sign-In failures to counter
/// language. Kept pure so error copy stays covered without a network call.
String authErrorMessage(Object error) {
  if (error is FirebaseAuthException) {
    return firebaseAuthErrorMessage(error.code);
  }
  if (error is PlatformException) {
    switch (error.code) {
      case GoogleSignIn.kSignInCanceledError:
        return "Google sign-in was cancelled.";
      case GoogleSignIn.kNetworkError:
        return "Could not reach the sign-in service.";
      case GoogleSignIn.kSignInFailedError:
      case GoogleSignIn.kSignInRequiredError:
        return "Google sign-in failed. Try again.";
    }
  }
  final text = error.toString().toLowerCase();
  if (text.contains("invalid login credentials") || text.contains("invalid-credential")) {
    return "Email or password is incorrect.";
  }
  if (text.contains("email not confirmed")) return "Confirm your email first.";
  if (text.contains("weak password")) return "Use a stronger password.";
  if (text.contains("user already registered") || text.contains("already exists")) {
    return "That email already has an account. Sign in instead.";
  }
  if (text.contains("network") || text.contains("socket")) {
    return "Could not reach the sign-in service.";
  }
  if (text.contains("cancel")) return "Google sign-in was cancelled.";
  return "Sign-in failed. Try again.";
}

/// Maps Firebase Auth error codes to counter language.
String firebaseAuthErrorMessage(String code) => switch (code) {
      "invalid-credential" ||
      "wrong-password" ||
      "user-not-found" ||
      "invalid-login-credentials" =>
        "Email or password is incorrect.",
      "email-already-in-use" => "That email already has an account. Sign in instead.",
      "credential-already-in-use" => "That Google account is already linked to another account.",
      "account-exists-with-different-credential" => "That email already uses another sign-in method.",
      "weak-password" => "Use a stronger password.",
      "invalid-email" || "missing-email" => "Enter a valid email address.",
      "user-disabled" => "This account has been disabled.",
      "too-many-requests" => "Too many attempts. Wait a minute and try again.",
      "network-request-failed" => "Could not reach the sign-in service.",
      "popup-closed-by-user" || "cancelled-popup-request" => "Google sign-in was cancelled.",
      "operation-not-allowed" => "This sign-in method is not enabled.",
      "requires-recent-login" => "Sign in again to continue.",
      _ => "Sign-in failed. Try again.",
    };

class AuthUser {
  const AuthUser({
    required this.uid,
    required this.email,
    required this.name,
    required this.token,
    required this.role,
    this.photoUrl = "",
    this.apiUid,
  });

  /// Firebase Authentication uid.
  final String uid;
  final String email;
  final String name;
  final String token;

  /// The shop role from `/me`: `admin`, `regular`, `pending` or `unknown`.
  /// `regular` means any active authenticated customer; `pending` means the
  /// identity has no active customer record; `unknown` means the role could not
  /// be read. Neither may render the customer shell.
  final String role;
  final String photoUrl;

  /// Customer id assigned by the Worker (D1), taken from `/me`. The API
  /// authorizes writes against this id, not the Firebase identity id.
  final String? apiUid;

  bool get isAdmin => role == "admin";
  bool get isMember => role == "admin" || role == "regular";

  AuthUser copyWith({String? token, String? role, String? apiUid, bool clearApiUid = false}) => AuthUser(
        uid: uid,
        email: email,
        name: name,
        token: token ?? this.token,
        role: role ?? this.role,
        photoUrl: photoUrl,
        apiUid: clearApiUid ? null : apiUid ?? this.apiUid,
      );
}

/// Firebase Authentication owns identity. The Worker owns the authoritative
/// shop role, read from `/me` on every app start. No client-supplied role
/// header exists.
class AuthService {
  final ValueNotifier<AuthUser?> current = ValueNotifier<AuthUser?>(null);

  /// False while [init] is restoring the signed-in session. The root gate
  /// waits on this instead of flashing the landing page at a returning user.
  /// Defaults to true so widget tests that inject [current] directly work.
  final ValueNotifier<bool> ready = ValueNotifier<bool>(true);

  SharedPreferences? _prefs;
  StreamSubscription<User?>? _authSubscription;
  GoogleSignIn? _googleSignIn;
  bool _suppressAuthEvents = false;
  int _epoch = 0;

  /// Optional hook run before the session token is cleared, so a signed-out
  /// device can unregister its push token while the API still authorizes it.
  Future<void> Function()? beforeSignOut;

  Future<void> init() async {
    ready.value = false;
    try {
      _prefs = await SharedPreferences.getInstance();
      apiClient.tokenProvider = () async {
        final user = _authOrNull?.currentUser;
        if (user == null) return null;
        try {
          return await user.getIdToken();
        } catch (error) {
          debugPrint("Session token unavailable: $error");
          return null;
        }
      };
      apiClient.refreshToken = refreshSessionToken;
      final auth = _authOrNull;
      if (auth != null) {
        await _authSubscription?.cancel();
        _authSubscription = auth.authStateChanges().listen((user) {
          if (_suppressAuthEvents) return;
          if (user == null) {
            unawaited(_clearStored());
            return;
          }
          unawaited(_adoptUser(user));
        });
      }
      await _restore();
    } finally {
      ready.value = true;
    }
  }

  Future<void> _restore() async {
    final user = _authOrNull?.currentUser;
    if (user == null) {
      await _clearStored();
      return;
    }
    await _adoptUser(user);
  }

  Future<bool> signUp({required String email, required String password, required String name}) async {
    final auth = _requireAuth();
    _suppressAuthEvents = true;
    try {
      final response = await auth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      final user = response.user;
      if (user == null) throw const AuthFailure("Sign-in failed. Try again.");
      final displayName = name.trim();
      if (displayName.isNotEmpty) {
        await user.updateDisplayName(displayName);
      }
      // Email verification is best-effort: Firebase keeps the account signed
      // in immediately, so a mail error must not strand the new customer.
      try {
        await user.sendEmailVerification();
      } catch (error) {
        debugPrint("Verification email failed: $error");
      }
      // Refresh the ID token so the display name is present when the Worker
      // provisions the customer record on the first /me request.
      try {
        await user.getIdToken(true);
      } catch (error) {
        debugPrint("Token refresh after sign-up failed: $error");
      }
      await _adoptUser(user);
      return true;
    } on AuthFailure {
      rethrow;
    } catch (error) {
      throw AuthFailure(authErrorMessage(error));
    } finally {
      _suppressAuthEvents = false;
    }
  }

  Future<void> signIn({required String email, required String password}) async {
    final auth = _requireAuth();
    try {
      final response = await auth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      final user = response.user;
      if (user == null) throw const AuthFailure("Sign-in failed. Try again.");
      await _adoptUser(user);
    } on AuthFailure {
      rethrow;
    } catch (error) {
      throw AuthFailure(authErrorMessage(error));
    }
  }

  Future<void> resetPassword(String email) async {
    final auth = _requireAuth();
    try {
      await auth.sendPasswordResetEmail(email: email.trim());
    } on AuthFailure {
      rethrow;
    } catch (error) {
      throw AuthFailure(authErrorMessage(error));
    }
  }

  Future<void> signInWithGoogle() async {
    final auth = _requireAuth();
    try {
      final google = _googleSignIn ??= GoogleSignIn(scopes: const ["email"]);
      final account = await google.signIn();
      if (account == null) {
        throw const AuthFailure("Google sign-in was cancelled.");
      }
      final authentication = await account.authentication;
      final idToken = authentication.idToken;
      if (idToken == null || idToken.isEmpty) {
        throw const AuthFailure("Google sign-in failed. Try again.");
      }
      final credential = GoogleAuthProvider.credential(
        idToken: idToken,
        accessToken: authentication.accessToken,
      );
      final response = await auth.signInWithCredential(credential);
      final user = response.user;
      if (user == null) throw const AuthFailure("Sign-in failed. Try again.");
      await _adoptUser(user);
    } on AuthFailure {
      rethrow;
    } catch (error) {
      throw AuthFailure(authErrorMessage(error));
    }
  }

  Future<void> refresh() => _restore();

  /// Forces Firebase to refresh the ID token after a 401. Returns true when a
  /// new token is available so the failed request can be replayed.
  Future<bool> refreshSessionToken() async {
    final user = _authOrNull?.currentUser;
    if (user == null) return false;
    try {
      final token = await user.getIdToken(true);
      if (token == null || token.isEmpty) return false;
      apiClient.setAccessToken(token);
      return true;
    } catch (error) {
      debugPrint("Session refresh failed: $error");
      return false;
    }
  }

  Future<void> _adoptUser(User user) async {
    final epoch = _epoch;
    var token = "";
    try {
      token = await user.getIdToken() ?? "";
    } catch (error) {
      debugPrint("Session token unavailable: $error");
    }
    if (epoch != _epoch || _authOrNull?.currentUser?.uid != user.uid) return;
    apiClient.setAccessToken(token.isEmpty ? null : token);
    final previous = current.value;
    final lookup = await _lookupRole();
    if (epoch != _epoch || _authOrNull?.currentUser?.uid != user.uid) return;
    // A token refresh must not demote a confirmed customer just because /me was
    // briefly unreachable. A failed lookup keeps the last confirmed role for
    // this same identity; a fresh sign-in starts at `unknown`, never `regular`.
    final keepPrevious = lookup.role == null && previous != null && previous.uid == user.uid;
    final email = user.email ?? "";
    final displayName = user.displayName?.trim();
    final fallbackName = email.isNotEmpty ? email.split("@").first : "Customer";
    final authUser = AuthUser(
      uid: user.uid,
      email: email,
      name: displayName != null && displayName.isNotEmpty ? displayName : fallbackName,
      token: token,
      role: lookup.role ?? (keepPrevious ? previous.role : "unknown"),
      photoUrl: user.photoURL ?? "",
      apiUid: lookup.role != null ? lookup.apiUid : (keepPrevious ? previous.apiUid : null),
    );
    await _persist(authUser);
  }

  /// Reads the authoritative role from `/me`. A 401 with a live Firebase
  /// session means D1 has no active customer for that identity (inactive or
  /// deactivated). Transport errors leave the role unknown instead of guessing.
  Future<({String? role, String? apiUid})> _lookupRole() async {
    for (var attempt = 0; attempt < 3; attempt++) {
      try {
        final response = await apiClient.get("/me").timeout(const Duration(seconds: 6));
        final session = response["session"] as Map?;
        final role = session?["role"] as String?;
        final apiUid = session?["uid"] as String?;
        if (role != null) return (role: role, apiUid: apiUid);
      } on DioException catch (error) {
        if (error.response?.statusCode == 401) {
          return (role: "pending", apiUid: null);
        }
        debugPrint("Session role lookup attempt ${attempt + 1}: $error");
      } catch (error) {
        debugPrint("Session role lookup attempt ${attempt + 1}: $error");
      }
      if (attempt < 2) await Future<void>.delayed(Duration(milliseconds: 300 * (attempt + 1)));
    }
    return (role: null, apiUid: null);
  }

  /// Re-reads the role when the app returns to the foreground or the customer
  /// asks again. Activation and deactivation take effect without a reinstall,
  /// and a network failure keeps the last confirmed role rather than downgrading.
  Future<void> refreshRole() async {
    final user = current.value;
    if (user == null) return;
    final epoch = _epoch;
    final lookup = await _lookupRole();
    if (lookup.role == null) return;
    if (epoch != _epoch || current.value?.uid != user.uid) return;
    if (lookup.role == user.role && lookup.apiUid == user.apiUid) return;
    final next = user.copyWith(
      role: lookup.role,
      apiUid: lookup.apiUid,
      clearApiUid: lookup.role == "pending" || lookup.role == "unknown",
    );
    // Drop cached private data when the account is deactivated or changes.
    contentRepository.reset();
    await chatStore.clearAll();
    await _prefs?.setString("role", next.role);
    current.value = next;
  }

  Future<void> _persist(AuthUser user) async {
    // Capture the persisted account first: a routine app restart has no
    // in-memory previous user, and its chat history must survive. Only a real
    // account switch or role change purges private local chat.
    final storedUid = _prefs?.getString("uid");
    final storedRole = _prefs?.getString("role");
    final prefs = _prefs;
    if (prefs != null) {
      // Independent keys: write them together instead of waiting on four
      // serial platform round-trips before the app can show the restored user.
      await Future.wait([
        prefs.setString("uid", user.uid),
        prefs.setString("email", user.email),
        prefs.setString("name", user.name),
        prefs.setString("role", user.role),
      ]);
    }
    final previous = current.value;
    final accountChanged = storedUid != null && storedUid != user.uid;
    final roleChanged = (storedUid == user.uid && storedRole != null && storedRole != user.role) ||
        (previous != null && previous.uid == user.uid && previous.role != user.role);
    // A routine token refresh keeps the same account and role; clearing the
    // catalogue then would blank the menu for no reason. Account or role
    // changes drop cached private data instead.
    if (previous == null || previous.uid != user.uid || previous.role != user.role) {
      contentRepository.reset();
    }
    if (accountChanged || roleChanged) {
      await chatStore.clearAll();
    }
    current.value = user;
  }

  Future<void> _clearStored() async {
    _epoch++;
    final prefs = _prefs;
    if (prefs != null) {
      await Future.wait([
        prefs.remove("uid"),
        prefs.remove("email"),
        prefs.remove("name"),
        prefs.remove("token"),
        prefs.remove("role"),
      ]);
    }
    apiClient.setAccessToken(null);
    await localCache.clearPrivate();
    await chatStore.clearAll();
    contentRepository.reset();
    current.value = null;
  }

  Future<void> signOut() async {
    try {
      await beforeSignOut?.call();
    } catch (error) {
      debugPrint("Pre-sign-out cleanup failed: $error");
    }
    await _clearStored();
    final auth = _authOrNull;
    if (auth != null) {
      try {
        await auth.signOut();
      } catch (error) {
        debugPrint("Firebase sign-out failed: $error");
      }
    }
    final google = _googleSignIn;
    if (google != null) {
      try {
        await google.signOut();
      } catch (error) {
        debugPrint("Google sign-out failed: $error");
      }
    }
  }

  FirebaseAuth? get _authOrNull => firebaseAuth;

  FirebaseAuth _requireAuth() {
    final auth = _authOrNull;
    if (auth == null) {
      throw const AuthFailure("Sign-in is not configured in this build.");
    }
    return auth;
  }
}

final authService = AuthService();
