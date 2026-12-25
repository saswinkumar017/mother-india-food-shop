import "package:flutter/material.dart";
import "package:flutter_test/flutter_test.dart";
import "package:mother_india_mobile/core/contact_actions.dart";

Widget _host(Widget child) => MaterialApp(home: Scaffold(body: SingleChildScrollView(child: child)));

void main() {
  // UPI widget tests are intentionally skipped: ALL UPI testing is on hold by
  // request (no payment controls, intents, payment apps or payment links).
  testWidgets(
    "UPI action shows the recipient and falls back to a copy sheet when no app is installed",
    (tester) async {
      await tester.pumpWidget(_host(
        UpiPayAction(
          upiId: "uvijayaragavan03@okaxis",
          payeeName: "Mother India Food Shop",
          amountPaise: 6500,
          reference: "ord-12345",
          canLaunch: (_) async => false,
          launch: (_) async => false,
        ),
      ));

      expect(find.text("Mother India Food Shop"), findsOneWidget);
      expect(find.text("uvijayaragavan03@okaxis"), findsOneWidget);
      expect(find.text("After paying, show the payment screen to staff at the counter."), findsOneWidget);
      expect(find.textContaining("65.00"), findsOneWidget);

      await tester.tap(find.text("Open UPI app"));
      await tester.pumpAndSettle();

      expect(find.text("Copy UPI ID"), findsOneWidget);
      expect(find.text("No UPI app was found on this device. Copy the UPI ID and pay from any UPI app."), findsOneWidget);
    },
    skip: true,
  );

  testWidgets(
    "UPI action launches the intent when a handler exists",
    (tester) async {
      Uri? opened;
      await tester.pumpWidget(_host(
        UpiPayAction(
          upiId: "uvijayaragavan03@okaxis",
          payeeName: "Mother India Food Shop",
          amountPaise: 6500,
          reference: "ord-12345",
          canLaunch: (_) async => true,
          launch: (uri) async {
            opened = uri;
            return true;
          },
        ),
      ));

      await tester.tap(find.text("Open UPI app"));
      await tester.pumpAndSettle();

      expect(opened, isNotNull);
      expect(opened!.scheme, "upi");
      expect(opened!.queryParameters["pa"], "uvijayaragavan03@okaxis");
      expect(opened!.queryParameters["am"], "65.00");
      expect(opened!.queryParameters["cu"], "INR");
      expect(opened!.queryParameters["tr"], "ord12345");
      expect(find.text("Copy UPI ID"), findsNothing);
    },
    skip: true,
  );

  testWidgets("WhatsApp action falls back to the number when it cannot open", (tester) async {
    await tester.pumpWidget(_host(
      WhatsAppAction(
        number: "8667834495",
        canLaunch: (_) async => false,
        launch: (_) async => false,
      ),
    ));

    await tester.tap(find.text("WhatsApp"));
    await tester.pumpAndSettle();

    expect(find.text("+918667834495"), findsOneWidget);
    expect(find.text("Copy number"), findsOneWidget);
  });

  testWidgets("WhatsApp action opens the wa.me link with the public order-help message", (tester) async {
    Uri? opened;
    await tester.pumpWidget(_host(
      WhatsAppAction(
        number: "8667834495",
        message: "Hi, I need help with order ord-1",
        label: "WhatsApp about this order",
        launch: (uri) async {
          opened = uri;
          return true;
        },
      ),
    ));

    await tester.tap(find.text("WhatsApp about this order"));
    await tester.pumpAndSettle();

    expect(opened, isNotNull);
    expect(opened.toString(), "https://wa.me/918667834495?text=Hi%2C%20I%20need%20help%20with%20order%20ord-1");
    expect(find.text("Copy number"), findsNothing);
  });

  testWidgets("WhatsApp action stays hidden when the shop number is missing or a placeholder", (tester) async {
    await tester.pumpWidget(_host(
      const Column(
        children: [
          WhatsAppAction(number: ""),
          WhatsAppAction(number: "914310000000"),
        ],
      ),
    ));

    expect(find.byType(OutlinedButton), findsNothing);
    expect(find.text("WhatsApp"), findsNothing);
  });
}
