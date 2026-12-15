import "package:flutter/material.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:flutter_test/flutter_test.dart";

import "package:mother_india_mobile/app.dart";
import "package:mother_india_mobile/core/auth_service.dart";

void main() {
  tearDown(() => authService.current.value = null);

  testWidgets("signed-out visitors see the shopfront landing page", (tester) async {
    await tester.pumpWidget(const ProviderScope(child: MotherIndiaApp()));
    await tester.pump(const Duration(milliseconds: 1000));

    expect(find.text("Fresh from the counter,\nevery morning."), findsOneWidget);
    expect(find.text("Step into the shop"), findsOneWidget);
    // The app itself is closed until authentication: no app navigation is shown.
    expect(find.byType(NavigationBar), findsNothing);
  });

  testWidgets("the shopfront opens the sign-in page", (tester) async {
    await tester.pumpWidget(const ProviderScope(child: MotherIndiaApp()));
    await tester.pump(const Duration(milliseconds: 1000));

    await tester.tap(find.text("Step into the shop"));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 700));

    expect(find.text("Welcome to the counter"), findsOneWidget);
    expect(find.text("Sign in"), findsWidgets);
    expect(find.text("Continue with Google"), findsOneWidget);
  });

  testWidgets("system back from the auth page returns to the landing page", (tester) async {
    await tester.pumpWidget(const ProviderScope(child: MotherIndiaApp()));
    await tester.pump(const Duration(milliseconds: 1000));

    await tester.tap(find.text("Step into the shop"));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 700));
    expect(find.text("Welcome to the counter"), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 700));

    expect(find.text("Step into the shop"), findsOneWidget);
    expect(find.text("Welcome to the counter"), findsNothing);
  });

  testWidgets("a pending account never reaches the customer or admin shell", (tester) async {
    authService.current.value = const AuthUser(
      uid: "supabase-uid",
      email: "pending@example.com",
      name: "Pending",
      token: "token",
      role: "pending",
    );
    await tester.pumpWidget(const ProviderScope(child: MotherIndiaApp()));
    await tester.pump(const Duration(milliseconds: 600));

    expect(find.text("Waiting for the counter"), findsOneWidget);
    expect(find.text("Check again"), findsOneWidget);
    expect(find.text("Sign out"), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
    expect(find.text("Privilege card"), findsNothing);
  });

  testWidgets("an unconfirmed role is not treated as a regular member", (tester) async {
    authService.current.value = const AuthUser(
      uid: "supabase-uid",
      email: "unknown@example.com",
      name: "Unknown",
      token: "token",
      role: "unknown",
    );
    await tester.pumpWidget(const ProviderScope(child: MotherIndiaApp()));
    await tester.pump(const Duration(milliseconds: 600));

    expect(find.text("Access not confirmed"), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
  });
}
