import "dart:convert";
import "dart:typed_data";

import "package:dio/dio.dart";
import "package:flutter/material.dart";
import "package:flutter_test/flutter_test.dart";
import "package:shared_preferences/shared_preferences.dart";

import "package:mother_india_mobile/core/api_client.dart";
import "package:mother_india_mobile/core/campaign_scope.dart";
import "package:mother_india_mobile/core/content_repository.dart";

class _StubAdapter implements HttpClientAdapter {
  _StubAdapter(this.handler);

  final Future<ResponseBody> Function(RequestOptions options) handler;

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? requestStream, Future<void>? cancelFuture) =>
      handler(options);

  @override
  void close({bool force = false}) {}
}

ResponseBody _json(Object body, {int status = 200}) => ResponseBody.fromString(
      jsonEncode(body),
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );

Map<String, dynamic> _christmasCampaign({int version = 1}) => {
      "id": "camp-christmas",
      "name": "Christmas at the counter",
      "slug": "christmas-at-the-counter",
      "status": "published",
      "startsAt": DateTime.now().subtract(const Duration(days: 1)).toUtc().toIso8601String(),
      "endsAt": DateTime.now().add(const Duration(days: 10)).toUtc().toIso8601String(),
      "theme": {
        "primary": "#0B3D2E",
        "accent": "#D4AF37",
        "surface": "#14503C",
        "onSurface": "#FBF3E3",
      },
      "hero": {
        "title": "Christmas at the counter",
        "subtitle": "Cakes, cookies and gift boxes",
        "imageUrl": "",
        "ctaLabel": "See the menu",
        "ctaHref": "/menu",
      },
      "sections": [
        {"type": "splash"},
      ],
      "version": version,
      "updatedAt": DateTime.now().toUtc().toIso8601String(),
    };

const _shopPayload = {
  "name": "Mother India Food Shop",
  "phone": "+91 86678 34495",
  "address": "Main Road",
  "hours": "Daily",
  "mapUrl": "https://maps.google.com/?q=Mother+India+Food+Shop",
  "whatsappNumber": "+918667834495",
  "upiId": "shop@okaxis",
  "defaultTheme": {
    "primary": "#7e1d2d",
    "accent": "#d99a1e",
    "surface": "#fbf3e3",
    "onSurface": "#2a1a13",
  },
};

void main() {
  late HttpClientAdapter originalAdapter;
  Map<String, dynamic>? published;
  bool failCampaign = false;
  var priceRequests = 0;
  var pricePaise = 10000;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    contentRepository.reset();
    publicContentRevision.value = 0;
    originalAdapter = apiClient.dio.httpClientAdapter;
    published = _christmasCampaign();
    failCampaign = false;
    priceRequests = 0;
    pricePaise = 10000;
    apiClient.dio.httpClientAdapter = _StubAdapter((options) async {
      if (options.path == "/content/shop") {
        return _json({"payload": _shopPayload});
      }
      if (options.path == "/content/campaign") {
        if (failCampaign) return _json({"error": "unavailable"}, status: 503);
        return _json({"payload": published});
      }
      if (options.path == "/prices") {
        priceRequests++;
        return _json({
          "prices": {
            "p-1": {"pricePaise": pricePaise, "offerId": null, "campaignId": "camp-christmas"},
          },
        });
      }
      return _json({"error": "not_found"}, status: 404);
    });
  });

  tearDown(() {
    apiClient.dio.httpClientAdapter = originalAdapter;
    contentRepository.reset();
  });

  Future<void> settleRefresh(WidgetTester tester) async {
    await tester.pump();
    await tester.pumpAndSettle();
  }

  testWidgets("CampaignHost applies a live campaign then falls back to Default on unpublish", (tester) async {
    await tester.pumpWidget(
      const CampaignHost(
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: Material(
            child: _Probe(),
          ),
        ),
      ),
    );
    await tester.pump();
    await settleRefresh(tester);

    expect(find.text("campaign:camp-christmas"), findsOneWidget);
    expect(find.text("primary:#0B3D2E"), findsOneWidget);
    expect(find.text("surface:#FBF4E6"), findsOneWidget);

    // The admin unpublishes the campaign while the app stays in the foreground.
    published = null;
    await tester.pump(CampaignHost.pollInterval);
    await settleRefresh(tester);

    expect(find.text("campaign:none"), findsOneWidget);
    expect(find.text("primary:#7E1D2D"), findsOneWidget);
    expect(find.text("surface:#FBF4E6"), findsOneWidget);

    // Publishing again switches back without a restart.
    published = _christmasCampaign(version: 2);
    await tester.pump(CampaignHost.pollInterval);
    await settleRefresh(tester);

    expect(find.text("campaign:camp-christmas"), findsOneWidget);
    expect(find.text("primary:#0B3D2E"), findsOneWidget);
  });

  testWidgets("a transient inactive lifecycle state does not stop foreground polling", (tester) async {
    await tester.pumpWidget(
      const CampaignHost(
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: Material(
            child: _Probe(),
          ),
        ),
      ),
    );
    await tester.pump();
    await settleRefresh(tester);
    expect(find.text("campaign:camp-christmas"), findsOneWidget);

    // Opening the notification shade or a system overlay delivers `inactive`
    // without a matching `paused`; the poll must keep running.
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    await tester.pump();

    published = null;
    await tester.pump(CampaignHost.pollInterval);
    await settleRefresh(tester);

    expect(find.text("campaign:none"), findsOneWidget);
    expect(find.text("primary:#7E1D2D"), findsOneWidget);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await settleRefresh(tester);
  });

  testWidgets("a failed poll keeps the last good campaign", (tester) async {
    await tester.pumpWidget(
      const CampaignHost(
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: Material(
            child: _Probe(),
          ),
        ),
      ),
    );
    await tester.pump();
    await settleRefresh(tester);
    expect(find.text("campaign:camp-christmas"), findsOneWidget);

    failCampaign = true;
    await tester.pump(CampaignHost.pollInterval);
    await settleRefresh(tester);

    expect(find.text("campaign:camp-christmas"), findsOneWidget);
    expect(find.text("primary:#0B3D2E"), findsOneWidget);
  });

  testWidgets("a campaign revision refreshes server prices and notifies open screens", (tester) async {
    await tester.pumpWidget(
      const CampaignHost(
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: Material(
            child: _Probe(),
          ),
        ),
      ),
    );
    await tester.pump();
    await settleRefresh(tester);
    final requestsBefore = priceRequests;
    final revisionBefore = publicContentRevision.value;
    expect(await contentRepository.prices(), {"p-1": 10000});

    published = _christmasCampaign(version: 2);
    pricePaise = 9000;
    await tester.pump(CampaignHost.pollInterval);
    await settleRefresh(tester);

    expect(priceRequests, greaterThan(requestsBefore));
    expect(publicContentRevision.value, greaterThan(revisionBefore));
    expect(await contentRepository.prices(), {"p-1": 9000});
  });
}

class _Probe extends StatelessWidget {
  const _Probe();

  @override
  Widget build(BuildContext context) {
    final scope = CampaignScope.maybeOf(context);
    final theme = Theme.of(context);
    final primary = theme.colorScheme.primary.toARGB32() & 0xFFFFFF;
    final surface = theme.scaffoldBackgroundColor.toARGB32() & 0xFFFFFF;
    return Column(
      children: [
        Text("campaign:${scope?.campaign?.id ?? "none"}"),
        Text("primary:#${primary.toRadixString(16).padLeft(6, "0").toUpperCase()}"),
        Text("surface:#${surface.toRadixString(16).padLeft(6, "0").toUpperCase()}"),
      ],
    );
  }
}
