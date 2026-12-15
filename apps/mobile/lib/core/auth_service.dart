import "dart:async";

import "package:dio/dio.dart";
import "package:flutter/foundation.dart";
import "package:shared_preferences/shared_preferences.dart";
import "package:supabase_flutter/supabase_flutter.dart";

import "api_client.dart";
import "content_repository.dart";
import "local_cache.dart";
import "supabase_config.dart";

class AuthFailure implements Exception {
  const AuthFailure(this.message);
  final String message;
  @override
  String toString() => message;
}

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

  /// Supabase identity id.
  final String uid;
  final String email;
  final String name;
  final String token;

  /// The shop role from `/me`: `admin`, `regular`, `pending` or `unknown`.
  /// `pending` means identity exists but the shop has no active customer;
  /// `unknown` means the role could not be read. Neither may render member
  /// pricing, credit or the customer shell.
  final String role;
  final String photoUrl;

  /// Customer id assigned by the Worker (D1), taken from `/me`. The API
  /// authorizes writes against this id, not the Supabase identity id.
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

/// Supabase owns identity. The Worker owns the authoritative shop role, read
/// from `/me` on every app start. No client-supplied role header exists.
class AuthService {
  final ValueNotifier<AuthUser?> current = ValueNotifier<AuthUser?>(null);
  SharedPreferences? _prefs;

  Future<void> init() async {
    _prefs = await SharedPreferences.getInstance();
    apiClient.tokenProvider = () async => Supabase.instance.client.auth.currentSession?.accessToken;
    apiClient.refreshToken = refreshSessionToken;
    if (hasSupabaseConfig) {
      Supabase.instance.client.auth.onAuthStateChange.listen((event) {
        if (event.session == null) {
          unawaited(_clearStored());
          return;
        }
        unawaited(_adoptSession(event.session!));
      });
    }
    await _restore();
  }

  Future<void> _restore() async {
    if (!hasSupabaseConfig) {
      await _clearStored();
      return;
    }
    final session = Supabase.instance.client.auth.currentSession;
    if (session == null) {
      await _clearStored();
      return;
    }
    await _adoptSession(session);
  }

  Future<bool> signUp({required String email, required String password, required String name}) async {
    _ensureConfigured();
    try {
      final response = await Supabase.instance.client.auth.signUp(
        email: email.trim(),
        password: password,
        data: {"name": name.trim()},
      );
      if (response.session != null) {
        await _adoptSession(response.session!);
        return true;
      }
      // Supabase requires email confirmation before it issues a session.
      return false;
    } on AuthFailure {
      rethrow;
    } catch (error) {
      throw AuthFailure(_message(error));
    }
  }

  Future<void> signIn({required String email, required String password}) async {
    _ensureConfigured();
    try {
      final response = await Supabase.instance.client.auth.signInWithPassword(
        email: email.trim(),
        password: password,
      );
      await _adoptSession(response.session!);
    } catch (error) {
      throw AuthFailure(_message(error));
    }
  }

  Future<void> resetPassword(String email) async {
    _ensureConfigured();
    try {
      await Supabase.instance.client.auth.resetPasswordForEmail(email.trim(), redirectTo: authRedirect);
    } catch (error) {
      throw AuthFailure(_message(error));
    }
  }

  Future<void> signInWithGoogle() async {
    _ensureConfigured();
    try {
      await Supabase.instance.client.auth.signInWithOAuth(
        OAuthProvider.google,
        redirectTo: authRedirect,
      );
    } catch (error) {
      throw AuthFailure(_message(error));
    }
  }

  Future<void> refresh() => _restore();

  /// Forces Supabase to refresh the access token after a 401. Returns true when
  /// a new token is available so the failed request can be replayed.
  Future<bool> refreshSessionToken() async {
    if (!hasSupabaseConfig) return false;
    try {
      final response = await Supabase.instance.client.auth.refreshSession();
      final session = response.session;
      if (session == null) return false;
      apiClient.setAccessToken(session.accessToken);
      return true;
    } catch (error) {
      debugPrint("Session refresh failed: $error");
      return false;
    }
  }

  Future<void> _adoptSession(Session session) async {
    final user = session.user;
    final token = session.accessToken;
    apiClient.setAccessToken(token);
    final previous = current.value;
    final lookup = await _lookupRole();
    final metadata = user.userMetadata ?? const <String, dynamic>{};
    // A token refresh must not demote a confirmed member just because /me was
    // briefly unreachable. A failed lookup keeps the last confirmed role for
    // this same identity; a fresh sign-in starts at `unknown`, never `regular`.
    final keepPrevious = lookup.role == null && previous != null && previous.uid == user.id;
    final authUser = AuthUser(
      uid: user.id,
      email: user.email ?? "",
      name: (metadata["name"] as String?) ?? user.email?.split("@").first ?? "Customer",
      token: token,
      role: lookup.role ?? (keepPrevious ? previous.role : "unknown"),
      photoUrl: (metadata["avatar_url"] as String?) ?? "",
      apiUid: lookup.role != null ? lookup.apiUid : (keepPrevious ? previous.apiUid : null),
    );
    await _persist(authUser);
  }

  /// Reads the authoritative role from `/me`. A 401 with a live Supabase
  /// session means D1 has no active customer for that identity (pending or
  /// revoked). Transport errors leave the role unknown instead of guessing.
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
  /// asks again. Approval and revocation take effect without a reinstall, and
  /// a network failure keeps the last confirmed role rather than downgrading.
  Future<void> refreshRole() async {
    final user = current.value;
    if (user == null) return;
    final lookup = await _lookupRole();
    if (lookup.role == null) return;
    if (lookup.role == user.role && lookup.apiUid == user.apiUid) return;
    final next = user.copyWith(
      role: lookup.role,
      apiUid: lookup.apiUid,
      clearApiUid: lookup.role == "pending" || lookup.role == "unknown",
    );
    // Drop cached private data: a role change can remove member pricing,
    // member offers and card data from this device.
    contentRepository.reset();
    await _prefs?.setString("role", next.role);
    current.value = next;
  }

  Future<void> _persist(AuthUser user) async {
    await _prefs?.setString("uid", user.uid);
    await _prefs?.setString("email", user.email);
    await _prefs?.setString("name", user.name);
    await _prefs?.setString("role", user.role);
    final previous = current.value;
    // A routine token refresh keeps the same account and role; clearing the
    // catalogue then would blank the menu for no reason. Account or role
    // changes drop cached private data instead.
    if (previous == null || previous.uid != user.uid || previous.role != user.role) {
      contentRepository.reset();
    }
    current.value = user;
  }

  Future<void> _clearStored() async {
    await _prefs?.remove("uid");
    await _prefs?.remove("email");
    await _prefs?.remove("name");
    await _prefs?.remove("token");
    await _prefs?.remove("role");
    apiClient.setAccessToken(null);
    await localCache.clearPrivate();
    contentRepository.reset();
    current.value = null;
  }

  Future<void> signOut() async {
    await _clearStored();
    if (hasSupabaseConfig) {
      try {
        await Supabase.instance.client.auth.signOut();
      } catch (error) {
        debugPrint("Supabase sign-out failed: $error");
      }
    }
  }

  void _ensureConfigured() {
    if (!hasSupabaseConfig) {
      throw const AuthFailure("Sign-in is not configured in this build.");
    }
  }

  String _message(Object error) {
    final text = error.toString().toLowerCase();
    if (text.contains("invalid login credentials") || text.contains("invalid-credential")) {
      return "Email or password is incorrect.";
    }
    if (text.contains("email not confirmed")) return "Confirm your email first.";
    if (text.contains("weak password")) return "Use a stronger password.";
    if (text.contains("user already registered")) return "That email already has an account. Sign in instead.";
    if (text.contains("network") || text.contains("socket")) return "Could not reach the sign-in service.";
    return "Sign-in failed. Try again.";
  }
}

final authService = AuthService();
