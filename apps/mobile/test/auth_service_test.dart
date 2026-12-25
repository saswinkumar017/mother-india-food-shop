import "package:flutter/services.dart";
import "package:flutter_test/flutter_test.dart";
import "package:google_sign_in/google_sign_in.dart";

import "package:mother_india_mobile/core/auth_service.dart";

AuthUser _offlineUser(String uid, String role, [String? apiUid]) => AuthUser(
      uid: uid,
      email: "user@example.com",
      name: "User",
      token: "",
      role: role,
      apiUid: apiUid,
    );

void main() {
  test("Firebase auth error codes map to counter language", () {
    expect(firebaseAuthErrorMessage("invalid-credential"), "Email or password is incorrect.");
    expect(firebaseAuthErrorMessage("wrong-password"), "Email or password is incorrect.");
    expect(firebaseAuthErrorMessage("user-not-found"), "Email or password is incorrect.");
    expect(firebaseAuthErrorMessage("email-already-in-use"), "That email already has an account. Sign in instead.");
    expect(firebaseAuthErrorMessage("weak-password"), "Use a stronger password.");
    expect(firebaseAuthErrorMessage("invalid-email"), "Enter a valid email address.");
    expect(firebaseAuthErrorMessage("user-disabled"), "This account has been disabled.");
    expect(firebaseAuthErrorMessage("too-many-requests"), "Too many attempts. Wait a minute and try again.");
    expect(firebaseAuthErrorMessage("network-request-failed"), "Could not reach the sign-in service.");
    expect(firebaseAuthErrorMessage("operation-not-allowed"), "This sign-in method is not enabled.");
    expect(firebaseAuthErrorMessage("popup-closed-by-user"), "Google sign-in was cancelled.");
    expect(firebaseAuthErrorMessage("something-unknown"), "Sign-in failed. Try again.");
  });

  group("restoredAuthUserFromCache", () {
    test("restores the last confirmed role for the same Firebase account", () {
      final user = restoredAuthUserFromCache(
        uid: "user-1",
        email: "fresh@example.com",
        displayName: "",
        photoUrl: "",
        storedUid: "user-1",
        storedEmail: "old@example.com",
        storedName: "Saved Name",
        storedRole: "regular",
        storedPhotoUrl: "https://example.com/photo.jpg",
        storedApiUid: "customer-1",
      );
      expect(user, isNotNull);
      expect(user!.uid, "user-1");
      expect(user.email, "fresh@example.com");
      expect(user.name, "Saved Name");
      expect(user.role, "regular");
      expect(user.photoUrl, "https://example.com/photo.jpg");
      expect(user.apiUid, "customer-1");
      expect(user.isMember, isTrue);
    });

    test("refuses another account, a missing role or an unknown role string", () {
      expect(
        restoredAuthUserFromCache(
          uid: "user-2",
          storedUid: "user-1",
          storedEmail: "old@example.com",
          storedName: "Saved Name",
          storedRole: "regular",
        ),
        isNull,
      );
      expect(
        restoredAuthUserFromCache(
          uid: "user-1",
          storedUid: "user-1",
          storedEmail: "old@example.com",
          storedName: "Saved Name",
          storedRole: "",
        ),
        isNull,
      );
      expect(
        restoredAuthUserFromCache(
          uid: "user-1",
          storedUid: "user-1",
          storedEmail: "old@example.com",
          storedName: "Saved Name",
          storedRole: "superuser",
        ),
        isNull,
      );
    });

    test("restores a confirmed developer with console and member capabilities", () {
      final user = restoredAuthUserFromCache(
        uid: "user-dev",
        storedUid: "user-dev",
        storedEmail: "developer@example.com",
        storedName: "Developer",
        storedRole: "developer",
        storedApiUid: "dev-developer",
      );
      expect(user, isNotNull);
      expect(user!.isDeveloper, isTrue);
      expect(user.isAdmin, isTrue);
      expect(user.isMember, isTrue);
      expect(user.apiUid, "dev-developer");
    });

    test("falls back to the email prefix when no cached name was saved", () {
      final user = restoredAuthUserFromCache(
        uid: "user-1",
        storedUid: "user-1",
        storedEmail: "aswinkumar17@example.com",
        storedName: "",
        storedRole: "pending",
      );
      expect(user?.name, "aswinkumar17");
      expect(user?.role, "pending");
      expect(user?.isMember, isFalse);
    });
  });

  group("preservedOfflineAuth", () {
    test("keeps the confirmed in-memory role first and ignores unknown", () {
      final previousRole = preservedOfflineAuth(
        uid: "user-1",
        previous: _offlineUser("user-1", "regular", "customer-1"),
        cached: _offlineUser("user-1", "admin", "customer-2"),
      );
      expect(previousRole?.role, "regular");
      expect(previousRole?.apiUid, "customer-1");

      final cachedRole = preservedOfflineAuth(
        uid: "user-1",
        previous: _offlineUser("user-1", "unknown"),
        cached: _offlineUser("user-1", "regular", "customer-1"),
      );
      expect(cachedRole?.role, "regular");
      expect(cachedRole?.apiUid, "customer-1");

      final developer = preservedOfflineAuth(
        uid: "user-dev",
        previous: _offlineUser("user-dev", "developer", "dev-developer"),
      );
      expect(developer?.role, "developer");
      expect(developer?.apiUid, "dev-developer");
    });

    test("ignores unknown, missing and other-account snapshots", () {
      expect(
        preservedOfflineAuth(
          uid: "user-1",
          previous: _offlineUser("user-1", "unknown"),
          cached: _offlineUser("user-1", "unknown"),
        ),
        isNull,
      );
      final pending = preservedOfflineAuth(
        uid: "user-1",
        previous: _offlineUser("user-2", "admin"),
        cached: _offlineUser("user-1", "pending"),
      );
      expect(pending?.role, "pending");
      expect(pending?.apiUid, isNull);
    });
  });

  test("Google Sign-In platform failures map without leaking codes", () {
    expect(
      authErrorMessage(PlatformException(code: GoogleSignIn.kSignInCanceledError)),
      "Google sign-in was cancelled.",
    );
    expect(
      authErrorMessage(PlatformException(code: GoogleSignIn.kNetworkError)),
      "Could not reach the sign-in service.",
    );
    expect(
      authErrorMessage(PlatformException(code: GoogleSignIn.kSignInFailedError)),
      "Google sign-in failed. Try again.",
    );
    expect(
      authErrorMessage(Exception("socket closed")),
      "Could not reach the sign-in service.",
    );
    expect(
      authErrorMessage(Exception("unexpected")),
      "Sign-in failed. Try again.",
    );
  });
}
