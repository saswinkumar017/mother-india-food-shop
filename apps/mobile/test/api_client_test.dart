import "package:flutter_test/flutter_test.dart";

import "package:mother_india_mobile/core/api_client.dart";

void main() {
  test("demo role is sent as an authorization header to the shared API", () {
    apiClient.setRole("admin");
    expect(apiClient.dio.options.headers["x-demo-role"], "admin");
    expect(apiClient.dio.options.headers["x-demo-uid"], "demo-admin");

    apiClient.setRole("regular");
    expect(apiClient.dio.options.headers["x-demo-role"], "regular");
  });
}
