import "package:dio/dio.dart";

/// Writes only. Reads come from Firestore via FirestoreRepository.
const apiBaseUrl = String.fromEnvironment(
  "API_BASE_URL",
  defaultValue: "https://api.motherindia.shop/api/v1",
);

const assetBaseUrl = String.fromEnvironment(
  "ASSET_BASE_URL",
  defaultValue: "https://mother-india-food-shop.web.app",
);

String mediaUrl(String path) {
  if (path.startsWith("http")) return path;
  return "$assetBaseUrl$path";
}

class ApiClient {
  ApiClient({Dio? dio}) : _dio = dio ?? Dio(BaseOptions(baseUrl: apiBaseUrl));

  final Dio _dio;

  Dio get dio => _dio;

  /// The Android app sends a real Firebase ID token, never the web demo role.
  void setIdToken(String? token) {
    if (token == null) {
      _dio.options.headers.remove("Authorization");
    } else {
      _dio.options.headers["Authorization"] = "Bearer $token";
    }
  }

  void setRole(String role) {
    _dio.options.headers["x-demo-role"] = role;
    _dio.options.headers["x-demo-uid"] = role == "admin" ? "demo-admin" : "demo-regular";
  }

  Future<Map<String, dynamic>> get(String path) async {
    final response = await _dio.get<Map<String, dynamic>>(path);
    return response.data ?? <String, dynamic>{};
  }

  Future<Map<String, dynamic>> post(String path, Map<String, dynamic> body, {String? idempotencyKey}) async {
    final options = idempotencyKey == null
        ? Options()
        : Options(headers: {"Idempotency-Key": idempotencyKey});
    final response = await _dio.post<Map<String, dynamic>>(path, data: body, options: options);
    return response.data ?? <String, dynamic>{};
  }

  Future<Map<String, dynamic>> patch(String path, Map<String, dynamic> body) async {
    final response = await _dio.patch<Map<String, dynamic>>(path, data: body);
    return response.data ?? <String, dynamic>{};
  }

  Future<Map<String, dynamic>> delete(String path) async {
    final response = await _dio.delete<Map<String, dynamic>>(path);
    return response.data ?? <String, dynamic>{};
  }
}

final apiClient = ApiClient();
