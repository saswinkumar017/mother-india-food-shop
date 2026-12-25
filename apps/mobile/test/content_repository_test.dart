import "dart:async";
import "dart:typed_data";

import "package:dio/dio.dart";
import "package:flutter_test/flutter_test.dart";
import "package:shared_preferences/shared_preferences.dart";

import "package:mother_india_mobile/core/api_client.dart";
import "package:mother_india_mobile/core/content_repository.dart";
import "package:mother_india_mobile/core/local_cache.dart";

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

String _menu(String productName) =>
    '{"categories":[{"id":"c","name":"Counter","nameTa":"","sortOrder":0}],'
    '"products":[{"id":"p1","name":"$productName","nameTa":"","description":"",'
    '"categoryId":"c","pricePaise":1200,"imageUrl":"sweet-bread.jpg"}]}';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await localCache.clearAll();
  });

  test("refresh fetches live content and keeps the last good menu when offline", () async {
    var calls = 0;
    var fail = false;
    apiClient.dio.httpClientAdapter = _StubAdapter((options) async {
      calls++;
      if (fail) {
        return _json("{}", 503);
      }
      return _json(_menu("Fresh"), 200);
    });
    final repository = ContentRepository();

    final first = await repository.menu();
    expect(first.products.single.name, "Fresh");
    expect(calls, 1);

    // Simulate an older disk copy left behind while the in-memory menu is good.
    await localCache.write(LocalCache.publicScope, "menu", {
      "categories": const [],
      "products": const [],
    });
    fail = true;
    final kept = await repository.menu(refresh: true);
    expect(kept.products.single.name, "Fresh");
    expect(calls, 2);
  });

  test("a cold repository serves the disk cache until an explicit refresh", () async {
    var calls = 0;
    apiClient.dio.httpClientAdapter = _StubAdapter((options) async {
      calls++;
      return _json(_menu("Cached"), 200);
    });
    await ContentRepository().menu();
    expect(calls, 1);

    final cold = await ContentRepository().menu();
    expect(cold.products.single.name, "Cached");
    expect(calls, 1);

    await ContentRepository().menu(refresh: true);
    expect(calls, 2);
  });

  test("requireLive rethrows instead of falling back when nothing is saved", () async {
    apiClient.dio.httpClientAdapter = _StubAdapter((options) async => _json("{}", 503));
    final repository = ContentRepository();
    await expectLater(repository.menu(requireLive: true), throwsA(isA<DioException>()));
  });

  test("concurrent reads share one in-flight request", () async {
    final gate = Completer<ResponseBody>();
    final started = Completer<void>();
    var calls = 0;
    apiClient.dio.httpClientAdapter = _StubAdapter((options) async {
      calls++;
      if (!started.isCompleted) started.complete();
      return gate.future;
    });
    final repository = ContentRepository();
    final first = repository.menu();
    await started.future.timeout(const Duration(seconds: 2));
    final second = repository.menu();
    expect(calls, 1);

    gate.complete(_json(_menu("Shared"), 200));
    final results = await Future.wait([first, second]);
    expect(results.map((menu) => menu.products.single.name), ["Shared", "Shared"]);
    expect((await repository.menu()).products.single.name, "Shared");
    expect(calls, 1);
  });

  test("a refresh does not join an in-flight cache-first read", () async {
    final firstGate = Completer<ResponseBody>();
    final secondGate = Completer<ResponseBody>();
    final firstStarted = Completer<void>();
    final secondStarted = Completer<void>();
    var calls = 0;
    apiClient.dio.httpClientAdapter = _StubAdapter((options) async {
      calls++;
      if (calls == 1) {
        firstStarted.complete();
        return firstGate.future;
      }
      secondStarted.complete();
      return secondGate.future;
    });
    final repository = ContentRepository();
    final cacheFirst = repository.menu();
    await firstStarted.future.timeout(const Duration(seconds: 2));
    final refresh = repository.menu(refresh: true);
    await secondStarted.future.timeout(const Duration(seconds: 2));
    expect(calls, 2);

    firstGate.complete(_json(_menu("Cache first"), 200));
    secondGate.complete(_json(_menu("Fresh"), 200));
    expect((await cacheFirst).products.single.name, "Cache first");
    expect((await refresh).products.single.name, "Fresh");
  });

  test("a requireLive read does not join a fallback-capable in-flight read", () async {
    await localCache.write(LocalCache.publicScope, "menu", {
      "categories": [
        {"id": "c", "name": "Counter", "nameTa": "", "sortOrder": 0},
      ],
      "products": [
        {
          "id": "p1",
          "name": "Cached",
          "nameTa": "",
          "description": "",
          "categoryId": "c",
          "pricePaise": 1200,
          "imageUrl": "sweet-bread.jpg",
        },
      ],
    });
    final gates = [Completer<ResponseBody>(), Completer<ResponseBody>()];
    final started = [Completer<void>(), Completer<void>()];
    var calls = 0;
    apiClient.dio.httpClientAdapter = _StubAdapter((options) async {
      final index = calls++;
      started[index].complete();
      return gates[index].future;
    });
    final repository = ContentRepository();
    final fallback = repository.menu(refresh: true);
    await started[0].future.timeout(const Duration(seconds: 2));
    final live = repository.menu(refresh: true, requireLive: true);
    await started[1].future.timeout(const Duration(seconds: 2));
    expect(calls, 2);

    gates[0].complete(_json("{}", 503));
    gates[1].complete(_json("{}", 503));
    expect((await fallback).products.single.name, "Cached");
    await expectLater(live, throwsA(isA<DioException>()));
  });

  test("a cached offline campaign survives cache age until an online null answer clears it", () async {
    await localCache.write(
      LocalCache.publicScope,
      "campaign",
      {
        "payload": {
          "id": "camp-pongal",
          "name": "Pongal at the counter",
          "slug": "pongal",
          "sections": [
            {"type": "splash", "imageUrl": "/api/v1/media/pongal-splash"},
          ],
          "version": 2,
          "updatedAt": "2026-01-01T00:00:00.000Z",
          "startsAt": "2020-01-01T00:00:00.000Z",
          "endsAt": "2030-01-01T00:00:00.000Z",
        },
      },
      savedAt: DateTime.utc(2020, 1, 1),
    );
    var calls = 0;
    apiClient.dio.httpClientAdapter = _StubAdapter((options) async {
      calls++;
      return _json('{"payload":null}', 200);
    });
    final repository = ContentRepository();
    final cached = await repository.campaign();
    expect(cached?.id, "camp-pongal");
    expect(cached?.splashImageUrl, "/api/v1/media/pongal-splash");
    expect(calls, 0);

    expect(await repository.campaign(refresh: true), isNull);
    expect(calls, 1);

    // A later cold launch with no network keeps the authoritative null answer.
    apiClient.dio.httpClientAdapter = _StubAdapter((options) async {
      throw DioException(requestOptions: options, type: DioExceptionType.connectionError);
    });
    expect(await ContentRepository().campaign(), isNull);
  });

  test("applyShop updates the cached shop and disk copy without another request", () async {
    var calls = 0;
    apiClient.dio.httpClientAdapter = _StubAdapter((options) async {
      calls++;
      return _json(
        '{"payload":{"name":"Old Shop","phone":"","address":"","hours":"","whatsappNumber":"","upiId":"old@okaxis"}}',
        200,
      );
    });
    final repository = ContentRepository();
    expect((await repository.shop()).upiId, "old@okaxis");
    expect(calls, 1);

    await repository.applyShop({
      "name": "New Shop",
      "phone": "",
      "address": "",
      "hours": "",
      "whatsappNumber": "",
      "upiId": "new@okaxis",
    });
    final applied = await repository.shop();
    expect(applied.name, "New Shop");
    expect(applied.upiId, "new@okaxis");
    expect(calls, 1);

    // The next cold launch reads the freshly saved details from disk.
    final cold = await ContentRepository().shop();
    expect(cold.upiId, "new@okaxis");
    expect(calls, 1);
  });

  test("reset stops new callers from joining a request started before sign-out", () async {
    final gates = [Completer<ResponseBody>(), Completer<ResponseBody>()];
    final started = [Completer<void>(), Completer<void>()];
    var calls = 0;
    apiClient.dio.httpClientAdapter = _StubAdapter((options) async {
      final index = calls++;
      started[index].complete();
      return gates[index].future;
    });
    final repository = ContentRepository();
    final before = repository.menu();
    await started[0].future.timeout(const Duration(seconds: 2));
    expect(calls, 1);

    repository.reset();
    final after = repository.menu();
    await started[1].future.timeout(const Duration(seconds: 2));
    expect(calls, 2);

    gates[0].complete(_json(_menu("Before"), 200));
    gates[1].complete(_json(_menu("After"), 200));
    expect((await before).products.single.name, "Before");
    expect((await after).products.single.name, "After");
  });
}
