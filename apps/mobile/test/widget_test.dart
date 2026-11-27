import "package:flutter/material.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:flutter_test/flutter_test.dart";

import "package:mother_india_mobile/app.dart";

void main() {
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
}
