import "package:flutter/services.dart";
import "package:flutter_test/flutter_test.dart";
import "package:google_sign_in/google_sign_in.dart";

import "package:mother_india_mobile/core/auth_service.dart";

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
