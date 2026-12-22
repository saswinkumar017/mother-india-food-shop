import "dart:async";

import "package:flutter/material.dart";
import "package:flutter_test/flutter_test.dart";
import "package:mother_india_mobile/features/admin/stock_status_picker.dart";

Widget _host(StockStatusPicker picker) => MaterialApp(home: Scaffold(body: picker));

StockStatusChip _chip(WidgetTester tester, String status) =>
    tester.widget<StockStatusChip>(find.byKey(ValueKey("stock-$status")));

void main() {
  testWidgets("a stock change is optimistic and rolls back with an inline error on failure", (tester) async {
    final pending = Completer<void>();
    await tester.pumpWidget(_host(
      StockStatusPicker(initialStatus: "available", onSet: (_) => pending.future),
    ));

    expect(_chip(tester, "available").selected, isTrue);

    await tester.tap(find.text("Sold out"));
    await tester.pump();

    // Applied immediately, before the request finishes.
    expect(_chip(tester, "sold_out").selected, isTrue);
    expect(_chip(tester, "sold_out").busy, isTrue);

    pending.completeError(Exception("offline"));
    await tester.pumpAndSettle();

    // Rolled back to the last confirmed state, with the reason inline.
    expect(_chip(tester, "available").selected, isTrue);
    expect(_chip(tester, "sold_out").selected, isFalse);
    expect(find.text("Something went wrong. Try again."), findsOneWidget);
  });

  testWidgets("a successful stock change keeps the new state", (tester) async {
    String? sent;
    await tester.pumpWidget(_host(
      StockStatusPicker(initialStatus: "available", onSet: (status) async => sent = status),
    ));

    await tester.tap(find.text("Temporarily unavailable"));
    await tester.pumpAndSettle();

    expect(sent, "temporarily_unavailable");
    expect(_chip(tester, "temporarily_unavailable").selected, isTrue);
    expect(find.text("Something went wrong. Try again."), findsNothing);
  });

  testWidgets("each state carries its own icon and label", (tester) async {
    await tester.pumpWidget(_host(
      StockStatusPicker(initialStatus: "sold_out", onSet: (_) async {}),
    ));

    expect(find.text("Available"), findsOneWidget);
    expect(find.text("Sold out"), findsOneWidget);
    expect(find.text("Temporarily unavailable"), findsOneWidget);
    expect(find.byIcon(Icons.check_circle_outline_rounded), findsOneWidget);
    expect(find.byIcon(Icons.block_rounded), findsOneWidget);
    expect(find.byIcon(Icons.pause_circle_outline_rounded), findsOneWidget);
    expect(_chip(tester, "sold_out").selected, isTrue);
  });
}
