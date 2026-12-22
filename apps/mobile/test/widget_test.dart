import "package:flutter/material.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:flutter_test/flutter_test.dart";

import "package:mother_india_mobile/app.dart";
import "package:mother_india_mobile/core/auth_service.dart";
import "package:mother_india_mobile/core/floating_nav_bar.dart";

void main() {
  tearDown(() => authService.current.value = null);

  testWidgets("signed-out visitors see the shopfront landing page", (tester) async {
    await tester.pumpWidget(const ProviderScope(child: MotherIndiaApp()));
    await tester.pump(const Duration(milliseconds: 1000));

    expect(find.byType(Image), findsWidgets);
    expect(find.text("Enter Shop"), findsOneWidget);
    // The app itself is closed until authentication: no app navigation is shown.
    expect(find.byType(NavigationBar), findsNothing);
    expect(find.byType(FloatingNavBar), findsNothing);
  });

  testWidgets("the shopfront opens the sign-in page", (tester) async {
    await tester.pumpWidget(const ProviderScope(child: MotherIndiaApp()));
    await tester.pump(const Duration(milliseconds: 1000));

    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    await tester.tap(find.text("Enter Shop"));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 700));

    expect(find.text("Welcome to the counter"), findsOneWidget);
    expect(find.text("Sign in"), findsWidgets);
    expect(find.text("Continue with Google"), findsOneWidget);
  });

  testWidgets("system back from the auth page returns to the landing page", (tester) async {
    await tester.pumpWidget(const ProviderScope(child: MotherIndiaApp()));
    await tester.pump(const Duration(milliseconds: 1000));

    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    await tester.tap(find.text("Enter Shop"));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 700));
    expect(find.text("Welcome to the counter"), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 700));

    expect(find.text("Enter Shop"), findsOneWidget);
    expect(find.text("Welcome to the counter"), findsNothing);
  });

  testWidgets("an inactive account never reaches the customer or admin shell", (tester) async {
    authService.current.value = const AuthUser(
      uid: "firebase-uid",
      email: "inactive@example.com",
      name: "Inactive",
      token: "token",
      role: "pending",
    );
    await tester.pumpWidget(const ProviderScope(child: MotherIndiaApp()));
    await tester.pump(const Duration(milliseconds: 600));

    expect(find.text("Account inactive"), findsOneWidget);
    expect(find.text("Check again"), findsOneWidget);
    expect(find.text("Sign out"), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
    expect(find.byType(FloatingNavBar), findsNothing);
    expect(find.text("Privilege card"), findsNothing);
  });

  testWidgets("an unconfirmed role is not treated as an active customer", (tester) async {
    authService.current.value = const AuthUser(
      uid: "firebase-uid",
      email: "unknown@example.com",
      name: "Unknown",
      token: "token",
      role: "unknown",
    );
    await tester.pumpWidget(const ProviderScope(child: MotherIndiaApp()));
    await tester.pump(const Duration(milliseconds: 600));

    expect(find.text("Access not confirmed"), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
    expect(find.byType(FloatingNavBar), findsNothing);
  });
}
