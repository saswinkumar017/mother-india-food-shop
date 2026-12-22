import "dart:typed_data";

import "package:dio/dio.dart";
import "package:flutter/material.dart";
import "package:flutter_test/flutter_test.dart";
import "package:mother_india_mobile/core/api_client.dart";
import "package:mother_india_mobile/core/auth_service.dart";
import "package:mother_india_mobile/core/theme.dart";
import "package:mother_india_mobile/features/auth/account_status_page.dart";

class _OfflineAdapter implements HttpClientAdapter {
  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? requestStream, Future<void>? cancelFuture) {
    throw DioException(requestOptions: options, type: DioExceptionType.connectionError, error: "offline");
  }

  @override
  void close({bool force = false}) {}
}

AuthUser _user(String role) => AuthUser(
      uid: "firebase-uid",
      email: "$role@example.com",
      name: "Customer",
      token: "token",
      role: role,
    );

Future<void> _pumpStatus(WidgetTester tester, String role) async {
  authService.current.value = _user(role);
  await tester.pumpWidget(
    MaterialApp(
      theme: campaignThemeFor(CampaignPalette.base),
      home: AccountStatusPage(user: authService.current.value!),
    ),
  );
  await tester.pump();
}

Future<void> _retryOffline(WidgetTester tester) async {
  await tester.tap(find.text("Check again"));
  await tester.pump();
  expect(find.byType(CircularProgressIndicator), findsOneWidget);
  await tester.pump(const Duration(milliseconds: 400));
  await tester.pump(const Duration(milliseconds: 700));
  await tester.pump();
}

void main() {
  late HttpClientAdapter originalAdapter;

  setUp(() {
    originalAdapter = apiClient.dio.httpClientAdapter;
    apiClient.dio.httpClientAdapter = _OfflineAdapter();
  });

  tearDown(() {
    apiClient.dio.httpClientAdapter = originalAdapter;
    authService.current.value = null;
  });

  testWidgets("Check again on an unconfirmed role keeps connection wording instead of inactive", (tester) async {
    await _pumpStatus(tester, "unknown");
    expect(find.text("Access not confirmed"), findsOneWidget);
    expect(find.text("This account is still inactive."), findsNothing);

    await _retryOffline(tester);

    expect(find.text("Access not confirmed"), findsOneWidget);
    expect(find.text("This account is still inactive."), findsNothing);
    expect(find.text("Still cannot reach the shop. Check the connection and try again."), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.text("Check again"), findsOneWidget);
  });

  testWidgets("Check again on an inactive account still reports that it is inactive", (tester) async {
    await _pumpStatus(tester, "pending");
    expect(find.text("Account inactive"), findsOneWidget);
    expect(find.text("This account is still inactive."), findsNothing);

    await _retryOffline(tester);

    expect(find.text("Account inactive"), findsOneWidget);
    expect(find.text("This account is still inactive."), findsOneWidget);
    expect(find.text("Still cannot reach the shop. Check the connection and try again."), findsNothing);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.text("Check again"), findsOneWidget);
  });
}
