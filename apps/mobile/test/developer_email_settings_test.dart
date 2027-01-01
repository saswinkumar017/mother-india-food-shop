import "dart:convert";
import "dart:typed_data";

import "package:dio/dio.dart";
import "package:flutter/material.dart";
import "package:flutter_test/flutter_test.dart";
import "package:mother_india_mobile/core/api_client.dart";
import "package:mother_india_mobile/core/theme.dart";
import "package:mother_india_mobile/features/admin/admin_email_settings_page.dart";

class _StubAdapter implements HttpClientAdapter {
  _StubAdapter(this.handler);

  final Future<ResponseBody> Function(RequestOptions options) handler;

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? requestStream, Future<void>? cancelFuture) => handler(options);

  @override
  void close({bool force = false}) {}
}

ResponseBody _json(Object body) => ResponseBody.fromString(
      jsonEncode(body),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );

void main() {
  testWidgets("Developer can save Gmail sender and App Password without seeing the saved password", (tester) async {
    Map<String, dynamic>? savedBody;
    final requests = <String>[];
    apiClient.dio.httpClientAdapter = _StubAdapter((options) async {
      requests.add("${options.method} ${options.path}");
      if (options.path == "/developer/email-settings" && options.method == "GET") {
        return _json({
          "source": "developer",
          "username": "motherindia.shop@gmail.com",
          "hasPassword": true,
          "updatedAt": 1767139200000,
          "updatedBy": "dev-developer",
        });
      }
      if (options.path == "/developer/email-settings" && options.method == "PATCH") {
        savedBody = Map<String, dynamic>.from(options.data as Map);
        return _json({
          "source": "developer",
          "username": savedBody!["username"],
          "hasPassword": true,
          "updatedAt": 1767139300000,
          "updatedBy": "dev-developer",
        });
      }
      if (options.path == "/developer/email-settings/test" && options.method == "POST") {
        return _json({"sent": true, "to": savedBody?["username"] ?? "motherindia.shop@gmail.com"});
      }
      return _json({});
    });

    await tester.pumpWidget(
      MaterialApp(
        theme: appTheme,
        home: const Scaffold(body: AdminEmailSettingsPage()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text("Saved in the app"), findsOneWidget);
    expect(find.text("App Password saved"), findsOneWidget);
    expect(find.text("motherindia.shop@gmail.com"), findsWidgets);
    final passwordField = tester.widget<TextField>(find.byKey(const ValueKey("email-settings-password")));
    expect(passwordField.controller?.text, isEmpty);
    expect(passwordField.obscureText, isTrue);

    await tester.enterText(find.byKey(const ValueKey("email-settings-username")), "owner@shop.com");
    await tester.enterText(find.byKey(const ValueKey("email-settings-password")), "abcdefghijklmnop");
    await tester.scrollUntilVisible(find.byKey(const ValueKey("email-settings-save")), 120, scrollable: find.byType(Scrollable).first);
    await tester.tap(find.byKey(const ValueKey("email-settings-save")));
    await tester.pumpAndSettle();

    expect(savedBody?["username"], "owner@shop.com");
    expect(savedBody?["appPassword"], "abcdefghijklmnop");
    expect(find.text("Email settings saved. Login codes will use this Gmail account."), findsOneWidget);
    expect(find.text("abcdefghijklmnop"), findsNothing);

    await tester.scrollUntilVisible(find.byKey(const ValueKey("email-settings-test")), 120, scrollable: find.byType(Scrollable).first);
    await tester.tap(find.byKey(const ValueKey("email-settings-test")));
    await tester.pumpAndSettle();
    expect(find.text("Test email sent to owner@shop.com."), findsOneWidget);
    expect(requests, contains("PATCH /developer/email-settings"));
    expect(requests, contains("POST /developer/email-settings/test"));
  });
}
