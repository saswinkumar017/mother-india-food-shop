import "dart:typed_data";

import "package:dio/dio.dart";
import "package:flutter_test/flutter_test.dart";

import "package:mother_india_mobile/core/api_client.dart";

class _StubAdapter implements HttpClientAdapter {
  _StubAdapter(this.handler);

  final Future<ResponseBody> Function(RequestOptions options) handler;

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? requestStream, Future<void>? cancelFuture) =>
      handler(options);

  @override
  void close({bool force = false}) {}
}

ResponseBody _json(String body, int status) => ResponseBody.fromString(
      body,
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );

void main() {
  test("access token is attached only while signed in", () async {
    apiClient.setAccessToken("token-1");
    expect(await apiClient.currentTokenForTest(), "token-1");
    apiClient.setAccessToken(null);
    expect(await apiClient.currentTokenForTest(), isNull);
  });

  test("a 401 refreshes the token and replays the request once", () async {
    final seen = <String?>[];
    var calls = 0;
    final dio = Dio(BaseOptions(baseUrl: "https://counter.test"));
    dio.httpClientAdapter = _StubAdapter((options) async {
      calls++;
      seen.add(options.headers["Authorization"] as String?);
      return calls == 1 ? _json("{}", 401) : _json('{"ok":true}', 200);
    });
    final client = ApiClient(dio: dio);
    client.setAccessToken("stale");
    var refreshes = 0;
    client.refreshToken = () async {
      refreshes++;
      client.setAccessToken("fresh");
      return true;
    };

    final result = await client.get("/me");

    expect(result["ok"], true);
    expect(calls, 2);
    expect(refreshes, 1);
    expect(seen, ["Bearer stale", "Bearer fresh"]);
  });

  test("command requests carry an Idempotency-Key even when the caller omits one", () async {
    final keys = <String?>[];
    final dio = Dio(BaseOptions(baseUrl: "https://counter.test"));
    dio.httpClientAdapter = _StubAdapter((options) async {
      keys.add(options.headers["Idempotency-Key"] as String?);
      return _json('{"ok":true}', 200);
    });
    final client = ApiClient(dio: dio);

    await client.post("/orders", {});
    await client.patch("/admin/settings", {});
    await client.delete("/admin/products/p1");

    expect(keys, hasLength(3));
    expect(keys.every((key) => key != null && key.isNotEmpty), isTrue);
    expect(keys.toSet(), hasLength(3));
  });

  test("a caller-provided Idempotency-Key is reused when the request is retried", () async {
    final keys = <String?>[];
    var calls = 0;
    final dio = Dio(BaseOptions(baseUrl: "https://counter.test"));
    dio.httpClientAdapter = _StubAdapter((options) async {
      calls++;
      keys.add(options.headers["Idempotency-Key"] as String?);
      return calls == 1 ? _json("{}", 401) : _json('{"ok":true}', 200);
    });
    final client = ApiClient(dio: dio);
    client.setAccessToken("stale");
    client.refreshToken = () async {
      client.setAccessToken("fresh");
      return true;
    };

    await client.post("/orders", {}, idempotencyKey: "fixed-key");

    expect(keys, ["fixed-key", "fixed-key"]);
  });

  test("a 401 without a refresh available is surfaced without a retry", () async {
    var calls = 0;
    final dio = Dio(BaseOptions(baseUrl: "https://counter.test"));
    dio.httpClientAdapter = _StubAdapter((options) async {
      calls++;
      return _json("{}", 401);
    });
    final client = ApiClient(dio: dio);
    client.setAccessToken("stale");

    await expectLater(client.get("/me"), throwsA(isA<DioException>()));
    expect(calls, 1);
  });

  test("public GETs skip the token provider and never carry Authorization", () async {
    final seen = <String?>[];
    var tokenCalls = 0;
    var refreshes = 0;
    final dio = Dio(BaseOptions(baseUrl: "https://counter.test"));
    dio.httpClientAdapter = _StubAdapter((options) async {
      seen.add(options.headers["Authorization"] as String?);
      return _json('{"ok":true}', 200);
    });
    final client = ApiClient(dio: dio);
    client.setAccessToken("signed-in-token");
    client.tokenProvider = () async {
      tokenCalls++;
      return "firebase-token";
    };
    client.refreshToken = () async {
      refreshes++;
      return true;
    };

    final result = await client.get("/catalog", authenticated: false);

    expect(result["ok"], true);
    expect(tokenCalls, 0);
    expect(seen, [null]);
    expect(refreshes, 0);
  });

  test("a public GET is never replayed after a 401", () async {
    var calls = 0;
    var tokenCalls = 0;
    var refreshes = 0;
    final dio = Dio(BaseOptions(baseUrl: "https://counter.test"));
    dio.httpClientAdapter = _StubAdapter((options) async {
      calls++;
      return _json("{}", 401);
    });
    final client = ApiClient(dio: dio);
    client.tokenProvider = () async {
      tokenCalls++;
      return "firebase-token";
    };
    client.refreshToken = () async {
      refreshes++;
      return true;
    };

    await expectLater(client.get("/catalog", authenticated: false), throwsA(isA<DioException>()));
    expect(calls, 1);
    expect(tokenCalls, 0);
    expect(refreshes, 0);
  });

  test("authenticated GETs still attach the token provider's bearer token", () async {
    final seen = <String?>[];
    var tokenCalls = 0;
    final dio = Dio(BaseOptions(baseUrl: "https://counter.test"));
    dio.httpClientAdapter = _StubAdapter((options) async {
      seen.add(options.headers["Authorization"] as String?);
      return _json('{"ok":true}', 200);
    });
    final client = ApiClient(dio: dio);
    client.tokenProvider = () async {
      tokenCalls++;
      return "firebase-token";
    };

    await client.get("/me");

    expect(tokenCalls, 1);
    expect(seen, ["Bearer firebase-token"]);
  });

  test("API failures become counter language, never raw codes", () {
    DioException failure(Object data) => DioException(
          requestOptions: RequestOptions(path: "/orders"),
          response: Response(requestOptions: RequestOptions(path: "/orders"), statusCode: 409, data: data),
        );

    expect(apiErrorMessage(failure({"error": "product_unavailable", "message": "product_unavailable"})),
        "One of these items is sold out. Remove it and try again.");
    expect(apiErrorMessage(failure({"error": "invalid_transition", "message": "invalid_transition"})),
        isNot(contains("invalid_transition")));
    expect(apiErrorMessage(failure({"error": "server_error", "message": "server_error"})), isNot(contains("_")));
    expect(apiErrorMessage(failure({"error": "validation_error", "message": "Name is required"})), "Name is required");
  });
  test("email OTP grant header is attached only to authenticated requests", () async {
    final seen = <Map<String, dynamic>>[];
    final dio = Dio(BaseOptions(baseUrl: "https://counter.test"));
    dio.httpClientAdapter = _StubAdapter((options) async {
      seen.add(Map<String, dynamic>.from(options.headers));
      return _json('{"ok":true}', 200);
    });
    final client = ApiClient(dio: dio);
    client.setAccessToken("firebase-token");
    client.setEmailOtpToken("grant-token");

    await client.get("/me");
    await client.get("/catalog", authenticated: false);
    client.setEmailOtpToken(null);
    await client.get("/me");

    expect(seen[0]["Authorization"], "Bearer firebase-token");
    expect(seen[0]["X-Email-Otp-Token"], "grant-token");
    expect(seen[1]["Authorization"], isNull);
    expect(seen[1]["X-Email-Otp-Token"], isNull);
    expect(seen[2]["X-Email-Otp-Token"], isNull);
  });
}
