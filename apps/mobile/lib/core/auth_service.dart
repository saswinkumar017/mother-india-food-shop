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

  /// The shop role from `/me`: `admin`, `developer`, `regular`, `pending`
  /// or `unknown`. `developer` has admin-console access plus developer tools.
  /// `regular` means any active authenticated customer; `pending` means the
  /// identity has no active customer record; `unknown` means the role could not
  /// be read. Neither may render the customer shell.
  final String role;
  final String photoUrl;

  /// Customer id assigned by the Worker (D1), taken from `/me`. The API
  /// authorizes writes against this id, not the Firebase identity id.
  final String? apiUid;

  bool get isDeveloper => role == "developer";
  bool get isAdmin => role == "admin" || role == "developer";
  bool get isMember => isAdmin || role == "regular";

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

const _validAccountRoles = {"admin", "developer", "regular", "pending", "unknown"};
const _confirmedAccountRoles = {"admin", "developer", "regular", "pending"};

/// Last confirmed role for an account when `/me` is unreachable. Prefers the
/// in-memory session, then the persisted snapshot; `unknown` never overrides
/// a confirmed role.
({String role, String? apiUid})? preservedOfflineAuth({
  required String uid,
  AuthUser? previous,
  AuthUser? cached,
}) {
  for (final candidate in [previous, cached]) {
    if (candidate == null || candidate.uid != uid) continue;
    if (!_confirmedAccountRoles.contains(candidate.role)) continue;
    return (role: candidate.role, apiUid: candidate.apiUid);
  }
  return null;
}

/// Rebuilds this device's last confirmed AuthUser from local preferences when
/// the persisted Firebase identity matches. Used only for offline-first paint;
/// the auth stream still revalidates `/me` when reachable.
AuthUser? restoredAuthUserFromCache({
  required String uid,
  String? email,
  String? displayName,
  String? photoUrl,
  required String? storedUid,
  required String? storedEmail,
  required String? storedName,
  required String? storedRole,
  String? storedPhotoUrl,
  String? storedApiUid,
}) {
  if (uid.isEmpty || storedUid != uid) return null;
  final role = storedRole?.trim() ?? "";
  if (!_validAccountRoles.contains(role)) return null;
  final effectiveEmail = (email?.trim().isNotEmpty ?? false) ? email!.trim() : (storedEmail ?? "");
  final firebaseName = displayName?.trim() ?? "";
  final cachedName = storedName?.trim() ?? "";
  final fallbackName = effectiveEmail.isNotEmpty ? effectiveEmail.split("@").first : "Customer";
  final effectiveName = firebaseName.isNotEmpty
      ? firebaseName
      : cachedName.isNotEmpty
          ? cachedName
          : fallbackName;
  final effectivePhoto = (photoUrl?.trim().isNotEmpty ?? false) ? photoUrl!.trim() : (storedPhotoUrl ?? "");
  final apiUid = storedApiUid == null || storedApiUid.isEmpty ? null : storedApiUid;
  return AuthUser(
    uid: uid,
    email: effectiveEmail,
    name: effectiveName,
    token: "",
    role: role,
    photoUrl: effectivePhoto,
    apiUid: apiUid,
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
  String? _pendingOtpUid;
  String? _pendingOtpEmail;
  String? _emailOtpToken;

  /// True after an email/password sign-in while the 6-digit email code is
  /// still waiting to be verified.
  bool get hasPendingEmailOtp => _pendingOtpUid != null && (_pendingOtpEmail ?? "").isNotEmpty;

  /// Email address that received the pending sign-in code.
  String? get pendingOtpEmail => _pendingOtpEmail;

  void _loadPendingOtp() {
    _pendingOtpUid = _prefs?.getString("otp_pending_uid");
    _pendingOtpEmail = _prefs?.getString("otp_pending_email");
  }

  Future<void> _setPendingOtp(String uid, String email) async {
    _pendingOtpUid = uid;
    _pendingOtpEmail = email;
    await Future.wait([
      if (_prefs != null) _prefs!.setString("otp_pending_uid", uid),
      if (_prefs != null) _prefs!.setString("otp_pending_email", email),
    ]);
  }

  Future<void> _storeEmailOtpToken(String? token) async {
    final value = token?.trim() ?? "";
    _emailOtpToken = value.isEmpty ? null : value;
    apiClient.setEmailOtpToken(_emailOtpToken);
    if (_prefs == null) return;
    if (_emailOtpToken == null) {
      await _prefs!.remove("email_otp_token");
    } else {
      await _prefs!.setString("email_otp_token", _emailOtpToken!);
    }
  }

  Future<void> _clearPendingOtpMarker() async {
    _pendingOtpUid = null;
    _pendingOtpEmail = null;
    final prefs = _prefs;
    if (prefs != null) {
      await Future.wait([
        prefs.remove("otp_pending_uid"),
        prefs.remove("otp_pending_email"),
      ]);
    }
  }

  Future<void> _sendEmailOtpCode(String email) async {
    try {
      await apiClient.post("/auth/email-otp/request", {"email": email});
    } on AuthFailure {
      rethrow;
    } catch (error) {
      throw AuthFailure(apiErrorMessage(error));
    }
  }

  // A password sign-in only becomes a session after the email code is
  // verified. Keep the Firebase user pending so the auth stream cannot adopt
  // it and open the shop early.
  Future<void> _startEmailOtp(User user, String email) async {
    await _storeEmailOtpToken(null);
    await _setPendingOtp(user.uid, email);
    await _sendEmailOtpCode(email);
  }

  /// Optional hook run before the session token is cleared, so a signed-out
  /// device can unregister its push token while the API still authorizes it.
  Future<void> Function()? beforeSignOut;

  Future<void> init() async {
    ready.value = false;
    try {
      _prefs = await SharedPreferences.getInstance();
      _loadPendingOtp();
      _emailOtpToken = _prefs?.getString("email_otp_token");
      apiClient.setEmailOtpToken(_emailOtpToken);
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
          final pendingUid = _pendingOtpUid ?? _prefs?.getString("otp_pending_uid");
          if (pendingUid != null && pendingUid == user.uid) return;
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
      // Firebase may still be loading its persisted session. Keep the local
      // snapshot until the auth stream actually reports signed out, so a cold
      // offline launch does not erase the restored customer's cached role.
      return;
    }
    final pendingUid = _pendingOtpUid ?? _prefs?.getString("otp_pending_uid");
    if (pendingUid != null && pendingUid.isNotEmpty) {
      if (pendingUid == user.uid) {
        // A password sign-in that never completed OTP verification must not
        // bypass the gate after an app restart. Sign out and ask again.
        _suppressAuthEvents = true;
        try {
          await _authOrNull?.signOut();
        } catch (error) {
          debugPrint("Pending OTP sign-out failed: $error");
        }
        _suppressAuthEvents = false;
        await _clearStored();
      } else {
        await _clearPendingOtpMarker();
      }
      return;
    }
    final cached = _cachedUser(user);
    if (cached != null) {
      // Last confirmed role/identity renders immediately (including offline).
      // The auth stream's initial emission revalidates /me in the background;
      // a live denial still flips the role and wipes private caches.
      current.value = cached;
      return;
    }
    // No cached role for this identity yet: wait for the authoritative lookup.
    await _adoptUser(user);
  }

  AuthUser? _cachedUser(User user) {
    final prefs = _prefs;
    if (prefs == null) return null;
    return restoredAuthUserFromCache(
      uid: user.uid,
      email: user.email,
      displayName: user.displayName,
      photoUrl: user.photoURL,
      storedUid: prefs.getString("uid"),
      storedEmail: prefs.getString("email"),
      storedName: prefs.getString("name"),
      storedRole: prefs.getString("role"),
      storedPhotoUrl: prefs.getString("photo_url"),
      storedApiUid: prefs.getString("api_uid"),
    );
  }

  Future<void> signUp({required String email, required String password, required String name}) async {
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
      // Refresh the ID token so the display name is present when the Worker
      // provisions the customer record on the first /me request.
      try {
        await user.getIdToken(true);
      } catch (error) {
        debugPrint("Token refresh after sign-up failed: $error");
      }
      await _startEmailOtp(user, email.trim());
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
    _suppressAuthEvents = true;
    try {
      final response = await auth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      final user = response.user;
      if (user == null) throw const AuthFailure("Sign-in failed. Try again.");
      await _startEmailOtp(user, email.trim());
    } on AuthFailure {
      rethrow;
    } catch (error) {
      throw AuthFailure(authErrorMessage(error));
    } finally {
      _suppressAuthEvents = false;
    }
  }

  /// Sends a fresh 6-digit code to the pending email sign-in.
  Future<void> resendEmailOtp() async {
    final user = _authOrNull?.currentUser;
    final email = _pendingOtpEmail ?? _prefs?.getString("otp_pending_email") ?? "";
    final pendingUid = _pendingOtpUid ?? _prefs?.getString("otp_pending_uid");
    if (user == null || email.isEmpty || pendingUid != user.uid) {
      throw const AuthFailure("Sign in again to request a new code.");
    }
    await _sendEmailOtpCode(email);
  }

  /// Checks the emailed 6-digit code and only then opens the shop session.
  Future<void> verifyEmailOtp(String code) async {
    final trimmed = code.trim();
    if (!RegExp(r"^\d{6}$").hasMatch(trimmed)) {
      throw const AuthFailure("Enter the 6-digit code from your email.");
    }
    final user = _authOrNull?.currentUser;
    final pendingUid = _pendingOtpUid ?? _prefs?.getString("otp_pending_uid");
    if (user == null || pendingUid == null || pendingUid != user.uid) {
      throw const AuthFailure("Sign in again to request a new code.");
    }
    Map<String, dynamic> response;
    try {
      response = await apiClient.post("/auth/email-otp/verify", {"code": trimmed});
    } on AuthFailure {
      rethrow;
    } catch (error) {
      throw AuthFailure(apiErrorMessage(error));
    }
    final grant = (response["emailOtpToken"] as String?)?.trim() ?? "";
    if (grant.isEmpty) {
      throw const AuthFailure("Email verification could not be completed. Sign in again.");
    }
    await _storeEmailOtpToken(grant);
    await _clearPendingOtpMarker();
    await _adoptUser(user);
  }

  /// Abandons the pending sign-in and returns to the email/password form.
  Future<void> cancelEmailOtp() async {
    await _clearPendingOtpMarker();
    await _clearStored();
    final auth = _authOrNull;
    if (auth != null) {
      try {
        await auth.signOut();
      } catch (error) {
        debugPrint("Firebase sign-out failed: $error");
      }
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
      await _clearPendingOtpMarker();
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
    final cached = _cachedUser(user);
    final lookup = await _lookupRole();
    if (epoch != _epoch || _authOrNull?.currentUser?.uid != user.uid) return;
    // A token refresh or offline cold launch must not demote a confirmed
    // customer just because /me was unreachable. Keep the last confirmed role
    // for this identity from memory or disk; a fresh sign-in with no cache
    // starts at `unknown`, never `regular`.
    final preserved = preservedOfflineAuth(uid: user.uid, previous: previous, cached: cached);
    final email = user.email ?? "";
    final displayName = user.displayName?.trim();
    final fallbackName = email.isNotEmpty ? email.split("@").first : "Customer";
    final authUser = AuthUser(
      uid: user.uid,
      email: email,
      name: displayName != null && displayName.isNotEmpty ? displayName : fallbackName,
      token: token,
      role: lookup.role ?? preserved?.role ?? "unknown",
      photoUrl: user.photoURL ?? "",
      apiUid: lookup.role != null ? lookup.apiUid : preserved?.apiUid,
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
          final data = error.response?.data;
          if (data is Map && data["error"] == "email_otp_required") {
            // The stored grant is missing, expired or tied to another sign-in.
            // Drop it so the next sign-in starts the email check cleanly.
            await _storeEmailOtpToken(null);
          }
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
    await _prefs?.setString("api_uid", next.apiUid ?? "");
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
        prefs.setString("photo_url", user.photoUrl),
        prefs.setString("api_uid", user.apiUid ?? ""),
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
        prefs.remove("photo_url"),
        prefs.remove("api_uid"),
        prefs.remove("otp_pending_uid"),
        prefs.remove("otp_pending_email"),
        prefs.remove("email_otp_token"),
      ]);
    }
    _pendingOtpUid = null;
    _pendingOtpEmail = null;
    _emailOtpToken = null;
    apiClient.setAccessToken(null);
    apiClient.setEmailOtpToken(null);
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
