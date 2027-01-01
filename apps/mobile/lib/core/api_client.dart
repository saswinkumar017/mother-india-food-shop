import "dart:math";
import "dart:typed_data";

import "package:dio/dio.dart";
import "package:flutter/foundation.dart" show visibleForTesting;

/// The shared Hono API is the only writer and the only source of live reads.
/// Every build, including debug APKs, targets the deployed Cloudflare Worker.
/// The API base URL must never point at localhost or a developer machine.
const workerApiBaseUrl = "https://mother-india-api-dev.robertgill1604.workers.dev/api/v1";

bool _isLoopbackApiBase(String value) {
  final uri = Uri.tryParse(value);
  if (uri == null || !uri.hasScheme || uri.host.isEmpty) return true;
  final host = uri.host.toLowerCase();
  return host == "localhost" || host == "127.0.0.1" || host == "::1" || host == "0.0.0.0" || host == "10.0.2.2";
}

const _configuredApiBaseUrl = String.fromEnvironment(
  "API_BASE_URL",
  defaultValue: workerApiBaseUrl,
);

final String apiBaseUrl = _isLoopbackApiBase(_configuredApiBaseUrl) ? workerApiBaseUrl : _configuredApiBaseUrl;

/// Remote media host. Empty by default: product photography is bundled in the
/// APK and uploaded images arrive as absolute Cloudinary URLs in API payloads.
/// Set `ASSET_BASE_URL` only when public images are served from another host.
const assetBaseUrl = String.fromEnvironment("ASSET_BASE_URL", defaultValue: "");

String mediaUrl(String path) {
  if (path.startsWith("http://") || path.startsWith("https://")) return path;
  if (assetBaseUrl.isNotEmpty) {
    final base = assetBaseUrl.replaceFirst(RegExp(r"/+$"), "");
    final relative = path.replaceFirst(RegExp(r"^/+"), "");
    return "$base/$relative";
  }
  // Root-relative paths such as `/api/v1/media/<id>` are served by the same
  // origin as the API, so uploaded campaign images resolve without branding
  // the URL to a single tunnel hostname.
  if (path.startsWith("/")) {
    final origin = Uri.tryParse(apiBaseUrl)?.origin ?? "";
    if (origin.isNotEmpty && origin != "null") return "$origin$path";
  }
  return path;
}

class ApiClient {
  ApiClient({Dio? dio}) : _dio = dio ?? Dio(BaseOptions(baseUrl: apiBaseUrl)) {
    _dio.interceptors.add(_AccessTokenInterceptor(
      token: () => _currentToken(),
      emailOtpToken: () => _emailOtpToken,
      dio: _dio,
      refresh: () => refreshToken?.call() ?? Future.value(false),
    ));
  }

  final Dio _dio;

  Dio get dio => _dio;

  /// Firebase Authentication owns the session. Reading the token at request
  /// time keeps every call authenticated; no identity is ever taken from a
  /// client-supplied header.
  Future<String?> Function()? tokenProvider;

  /// Called once when the API rejects a request as unauthenticated (401).
  /// Return true when a fresh access token is available, so the request is
  /// replayed instead of surfacing "Sign in to continue" to a signed-in user.
  Future<bool> Function()? refreshToken;

  /// A fixed token for callers that do not have a Firebase session (tests and
  /// tooling). Cleared on sign-out so a guest request is never authorized.
  void setAccessToken(String? token) => _accessToken = token;

  /// Opaque grant issued by /auth/email-otp/verify after
  /// the customer enters their email code. Sent with every signed-in request
  /// so the API can enforce the second factor server-side.
  void setEmailOtpToken(String? token) {
    final trimmed = token?.trim() ?? "";
    _emailOtpToken = trimmed.isEmpty ? null : trimmed;
  }

  String? _accessToken;
  String? _emailOtpToken;

  @visibleForTesting
  Future<String?> currentTokenForTest() => _currentToken();

  Future<String?> _currentToken() async {
    if (tokenProvider != null) return await tokenProvider!();
    return _accessToken;
  }

  Future<Map<String, dynamic>> get(String path, {bool authenticated = true}) async {
    final options = authenticated ? null : Options(extra: const {_publicRequestKey: true});
    final response = await _dio.get<Map<String, dynamic>>(path, options: options);
    return response.data ?? <String, dynamic>{};
  }

  /// Downloads public media bytes (for device-side splash caching) without
  /// attaching a Firebase token or triggering a 401 token refresh.
  Future<Uint8List> getBytes(String path) async {
    final response = await _dio.get<List<int>>(
      path,
      options: Options(
        responseType: ResponseType.bytes,
        extra: const {_publicRequestKey: true},
      ),
    );
    final data = response.data;
    if (data == null) return Uint8List(0);
    return data is Uint8List ? data : Uint8List.fromList(data);
  }

  Future<Map<String, dynamic>> post(String path, Map<String, dynamic> body, {String? idempotencyKey}) async {
    final options = Options(headers: {"Idempotency-Key": idempotencyKey ?? newIdempotencyKey()});
    final response = await _dio.post<Map<String, dynamic>>(path, data: body, options: options);
    return response.data ?? <String, dynamic>{};
  }

  Future<Map<String, dynamic>> patch(String path, Map<String, dynamic> body, {String? idempotencyKey}) async {
    final options = Options(headers: {"Idempotency-Key": idempotencyKey ?? newIdempotencyKey()});
    final response = await _dio.patch<Map<String, dynamic>>(path, data: body, options: options);
    return response.data ?? <String, dynamic>{};
  }

  /// Uploads raw image bytes (JPEG/PNG/WebP) to the admin media endpoint.
  Future<Map<String, dynamic>> uploadImage(List<int> bytes, {required String contentType}) async {
    final options = Options(
      contentType: contentType,
      headers: {"Idempotency-Key": newIdempotencyKey()},
    );
    final response = await _dio.post<Map<String, dynamic>>(
      "/admin/media",
      data: Uint8List.fromList(bytes),
      options: options,
    );
    return response.data ?? <String, dynamic>{};
  }

  Future<Map<String, dynamic>> delete(String path, {String? idempotencyKey}) async {
    final options = Options(headers: {"Idempotency-Key": idempotencyKey ?? newIdempotencyKey()});
    final response = await _dio.delete<Map<String, dynamic>>(path, options: options);
    return response.data ?? <String, dynamic>{};
  }
}

/// A short, human-readable reason for a failed API call. The API returns
/// `{ error, message }`; validation failures and domain codes are mapped to
/// counter language so screens never show a raw code or a stack trace.
String apiErrorMessage(Object error) {
  if (error is DioException) {
    final data = error.response?.data;
    if (data is Map) {
      final code = data["error"] is String ? data["error"] as String : "";
      final message = data["message"];
      final mapped = switch (code) {
        "product_unavailable" => message is String && message.isNotEmpty && !RegExp(r"^[a-z0-9_]+$").hasMatch(message)
            ? message
            : "One of these items is sold out. Remove it and try again.",
        "product_not_found" => "An item is no longer on the counter. Refresh the menu and try again.",
        "fresh_auth_required" =>
          "Sign out and sign in again, then retry. The server only accepts this action within 15 minutes of sign-in.",
        "forbidden_admin" => "This account no longer has admin access.",
        "forbidden_developer" => "Only the developer account can change this.",
        "invalid_email" => "Enter a valid Gmail address.",
        "invalid_app_password" => "Enter the 16-character Gmail App Password.",
        "email_test_failed" => message is String && message.isNotEmpty && !RegExp(r"^[a-z0-9_]+$").hasMatch(message)
            ? message
            : "Gmail rejected the login or connection. Check the Gmail address and App Password.",
        "unauthorized" => "Sign in again to continue.",
        "empty_order" => "The basket is empty.",
        "invalid_quantity" => "Choose a quantity between 1 and 20.",
        "conflict" => "That record already exists.",
        "invalid_transition" => "That order has already moved on. Refresh and try again.",
        "order_not_found" => "That order is no longer at the counter.",
        "customer_not_found" => "That customer record is no longer available.",
        "media_too_large" => "That image is too large. Choose a smaller photo.",
        "unsupported_media" => "Choose a JPEG, PNG or WebP image.",
        "empty_media" => "Choose an image to upload.",
        "not_found" => "That record is no longer available.",
        "email_otp_required" => "Verify your email to continue.",
        "otp_invalid" => "That code isn't right. Check the email and try again.",
        "otp_expired" => "That code has expired. Request a new one.",
        "otp_too_many_attempts" => "Too many incorrect attempts. Request a new code.",
        "otp_rate_limited" => message is String && message.isNotEmpty && !RegExp(r"^[a-z0-9_]+$").hasMatch(message)
            ? message
            : "Please wait a moment before requesting another code.",
        "email_unavailable" => message is String && message.isNotEmpty && !RegExp(r"^[a-z0-9_]+$").hasMatch(message)
            ? message
            : "Email verification is not available right now.",
        _ => message is String && message.isNotEmpty && !RegExp(r"^[a-z0-9_]+$").hasMatch(message) ? message : "",
      };
      if (mapped.isNotEmpty) return mapped;
    }
    if (error.type == DioExceptionType.connectionError ||
        error.type == DioExceptionType.connectionTimeout ||
        error.type == DioExceptionType.receiveTimeout ||
        error.type == DioExceptionType.sendTimeout) {
      return "The counter is out of reach. Check the connection and try again.";
    }
    final status = error.response?.statusCode;
    if (status != null) return "The counter rejected the request ($status). Try again.";
  }
  return "Something went wrong. Try again.";
}

/// Details attached to a `product_unavailable` rejection, such as the item id,
/// name and current availability, or null when the response carries none.
Map<String, dynamic>? productUnavailableDetails(Object error) {
  if (error is! DioException) return null;
  final data = error.response?.data;
  if (data is! Map || data["error"] != "product_unavailable") return null;
  final details = data["details"];
  if (details is! Map) return null;
  return Map<String, dynamic>.from(details);
}

/// The API requires an Idempotency-Key on every command request. Callers that
/// do not pass one get a unique key per call, matching the web client.
String newIdempotencyKey() {
  final random = Random.secure();
  final bytes = List<int>.generate(16, (_) => random.nextInt(256));
  return bytes.map((byte) => byte.toRadixString(16).padLeft(2, "0")).join();
}

const _publicRequestKey = "mifsPublicRequest";

class _AccessTokenInterceptor extends Interceptor {
  const _AccessTokenInterceptor({
    required this.token,
    required this.emailOtpToken,
    required this.dio,
    required this.refresh,
  });

  final Future<String?> Function() token;
  final String? Function() emailOtpToken;
  final Dio dio;
  final Future<bool> Function() refresh;

  static const _emailOtpHeader = "X-Email-Otp-Token";

  static const _retriedKey = "mifsRetriedAfterRefresh";

  static bool _isPublic(RequestOptions options) => options.extra[_publicRequestKey] == true;

  @override
  Future<void> onRequest(RequestOptions options, RequestInterceptorHandler handler) async {
    // Public reads never need a Firebase ID token: skip the platform token
    // call and keep the request anonymous even when someone is signed in.
    if (_isPublic(options)) {
      options.headers.remove("Authorization");
      options.headers.remove(_emailOtpHeader);
      handler.next(options);
      return;
    }
    final value = await token();
    if (value == null || value.isEmpty) {
      options.headers.remove("Authorization");
    } else {
      options.headers["Authorization"] = "Bearer $value";
    }
    final grant = emailOtpToken();
    if (grant == null || grant.isEmpty) {
      options.headers.remove(_emailOtpHeader);
    } else {
      options.headers[_emailOtpHeader] = grant;
    }
    handler.next(options);
  }

  @override
  Future<void> onError(DioException err, ErrorInterceptorHandler handler) async {
    final options = err.requestOptions;
    if (_isPublic(options) || err.response?.statusCode != 401 || options.extra[_retriedKey] == true) {
      return handler.next(err);
    }
    options.extra[_retriedKey] = true;
    bool refreshed;
    try {
      refreshed = await refresh();
    } catch (_) {
      refreshed = false;
    }
    if (!refreshed) return handler.next(err);
    try {
      final fresh = await token();
      if (fresh == null || fresh.isEmpty) return handler.next(err);
      options.headers["Authorization"] = "Bearer $fresh";
      final response = await dio.fetch<dynamic>(options);
      handler.resolve(response);
    } on DioException catch (error) {
      handler.next(error);
    }
  }
}

final apiClient = ApiClient();
