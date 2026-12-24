import "dart:io";
import "dart:typed_data";

import "package:dio/dio.dart";
import "package:flutter_test/flutter_test.dart";
import "package:shared_preferences/shared_preferences.dart";

import "package:mother_india_mobile/core/api_client.dart";
import "package:mother_india_mobile/core/splash_artwork_cache.dart";

class _StubAdapter implements HttpClientAdapter {
  _StubAdapter(this.handler);

  final Future<ResponseBody> Function(RequestOptions options) handler;

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? requestStream, Future<void>? cancelFuture) =>
      handler(options);

  @override
  void close({bool force = false}) {}
}

ResponseBody _bytes(List<int> bytes) => ResponseBody.fromBytes(
      Uint8List.fromList(bytes),
      200,
      headers: {
        Headers.contentTypeHeader: ["image/webp"],
      },
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late HttpClientAdapter originalAdapter;
  late Directory tempDir;

  setUp(() async {
    originalAdapter = apiClient.dio.httpClientAdapter;
    SharedPreferences.setMockInitialValues({});
    tempDir = await Directory.systemTemp.createTemp("mifs-splash-cache-");
  });

  tearDown(() async {
    apiClient.dio.httpClientAdapter = originalAdapter;
    if (await tempDir.exists()) await tempDir.delete(recursive: true);
  });

  test("downloads uploaded splash once and restores it on an offline cold start", () async {
    const raw = "/api/v1/media/pongal-splash";
    final requested = <String>[];
    apiClient.dio.httpClientAdapter = _StubAdapter((options) async {
      requested.add(options.uri.toString());
      expect(options.headers["Authorization"], isNull);
      return _bytes([1, 2, 3, 4, 5]);
    });

    final cache = SplashArtworkCache(directoryProvider: () async => tempDir);
    await cache.init();
    expect(cache.pathFor(raw), isNull);

    await cache.ensure(raw);
    final path = cache.pathFor(raw);
    expect(path, isNotNull);
    expect(await File(path!).readAsBytes(), [1, 2, 3, 4, 5]);
    expect(requested, [mediaUrl(raw)]);

    // A repeat ensure while online does not download the same artwork again.
    await cache.ensure(raw);
    expect(requested, hasLength(1));
    cache.dispose();

    // Cold instance with no network still resolves the persisted file.
    apiClient.dio.httpClientAdapter = _StubAdapter((options) async => throw StateError("offline"));
    final cold = SplashArtworkCache(directoryProvider: () async => tempDir);
    await cold.init();
    expect(cold.pathFor(raw), path);
    await cold.ensure(raw);
    expect(cold.pathFor(raw), path);
    cold.dispose();
  });

  test("a failed download leaves no cache path and does not throw", () async {
    const raw = "/api/v1/media/pongal-splash";
    apiClient.dio.httpClientAdapter = _StubAdapter((options) async => throw StateError("offline"));
    final cache = SplashArtworkCache(directoryProvider: () async => tempDir);
    await cache.ensure(raw);
    expect(cache.pathFor(raw), isNull);
    cache.dispose();
  });
}
