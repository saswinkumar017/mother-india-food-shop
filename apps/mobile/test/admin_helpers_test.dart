import "package:flutter_test/flutter_test.dart";
import "package:mother_india_mobile/features/admin/admin_helpers.dart";

void main() {
  group("adminDateLabel", () {
    test("formats a local ISO date", () {
      expect(adminDateLabel("2026-12-03T12:00:00"), "3 Dec 2026");
      expect(adminDateLabel("2026-12-03T12:00:00", pattern: "d MMM"), "3 Dec");
    });

    test("returns a readable placeholder for missing or invalid values", () {
      expect(adminDateLabel(null), "Not set");
      expect(adminDateLabel(""), "Not set");
      expect(adminDateLabel("not-a-date"), "Not set");
    });

    test("formats a campaign window", () {
      final Map<String, dynamic> campaign = {
        "startsAt": "2026-12-03T12:00:00",
        "endsAt": "2027-01-01T12:00:00",
      };
      expect(adminScheduleLabel(campaign), "3 Dec 2026 – 1 Jan 2027");
    });
  });

  group("campaignSlugFor", () {
    test("lowercases and joins words with dashes", () {
      expect(campaignSlugFor("Festival of Sweets"), "festival-of-sweets");
      expect(campaignSlugFor("  Halwa & payasam!  "), "halwa-payasam");
    });

    test("always returns a usable slug", () {
      expect(campaignSlugFor(""), "festival");
      expect(campaignSlugFor("!!!"), "festival");
    });
  });

  group("matchesCustomerQuery", () {
    final Map<String, dynamic> customer = {
      "name": "Robert Gill",
      "phone": "+91 90000 11111",
    };

    test("matches name and formatted phone parts", () {
      expect(matchesCustomerQuery(customer, "rob"), isTrue);
      expect(matchesCustomerQuery(customer, "GILL"), isTrue);
      expect(matchesCustomerQuery(customer, "90000"), isTrue);
      expect(matchesCustomerQuery(customer, "90000 111"), isTrue);
      expect(matchesCustomerQuery(customer, "11111"), isTrue);
    });

    test("does not match another name or an empty phone fragment", () {
      expect(matchesCustomerQuery(customer, "saswin"), isFalse);
      expect(matchesCustomerQuery(customer, "--"), isFalse);
    });

    test("an empty query keeps every row", () {
      expect(matchesCustomerQuery(customer, ""), isTrue);
      expect(matchesCustomerQuery(customer, "   "), isTrue);
    });
  });

  group("customer roles", () {
    test("admins stay admins even when inactive", () {
      final Map<String, dynamic> admin = {"role": "admin", "isActive": false};
      expect(customerRoleOf(admin), "admin");
      expect(customerRoleLabel(admin), "ADMIN");
    });

    test("active regulars are regulars and inactive rows are pending", () {
      expect(customerRoleOf({"role": "regular", "isActive": true}), "regular");
      expect(customerRoleOf({"role": "regular", "isActive": false}), "pending");
      expect(customerRoleOf({"role": "regular"}), "pending");
      expect(customerRoleLabel({"role": "regular", "isActive": true}), "REGULAR");
      expect(customerRoleLabel({"role": "regular", "isActive": false}), "PENDING");
    });
  });

  group("campaign audiences", () {
    final Map<String, dynamic> campaign = {
      "sections": [
        {"type": "productCarousel", "title": "From the counter"},
        {"type": "regularOffers", "title": "Extra for regulars"},
        {"type": "textBlock", "title": "A note"},
      ],
    };

    test("guests never see the member-offer block", () {
      final guest = campaignSectionsFor(campaign, asMember: false);
      expect(guest.map((section) => section["type"]), ["productCarousel", "textBlock"]);
    });

    test("members see every section", () {
      final member = campaignSectionsFor(campaign, asMember: true);
      expect(member.length, 3);
      expect(member.last["type"], "textBlock");
    });

    test("status and section labels are human readable", () {
      expect(campaignStatusOf({"status": "published"}), "live");
      expect(campaignStatusOf({"status": "draft"}), "draft");
      expect(campaignSectionLabel("regularOffers"), "Member offers");
      expect(campaignSectionLabel("productCarousel"), "Product carousel");
      expect(campaignSectionLabel("unknown"), "Section");
    });
  });

  group("productSlugFor", () {
    test("lowercases a name and always returns a usable slug", () {
      expect(productSlugFor("Mysore Pak"), "mysore-pak");
      expect(productSlugFor("  Sweet & Savoury!  "), "sweet-savoury");
      expect(productSlugFor("!!!"), "product");
    });
  });

  group("matchesProductQuery", () {
    final Map<String, dynamic> product = {
      "name": "Sweet Bread 320 g",
      "nameTa": "இனிப்பு பிரெட் 320 கி",
      "tags": ["bakery", "fresh"],
    };

    test("matches the English name, Tamil name and tags", () {
      expect(matchesProductQuery(product, "sweet"), isTrue);
      expect(matchesProductQuery(product, "இனிப்பு"), isTrue);
      expect(matchesProductQuery(product, "BAKERY"), isTrue);
    });

    test("empty queries keep every product and misses return false", () {
      expect(matchesProductQuery(product, ""), isTrue);
      expect(matchesProductQuery(product, "   "), isTrue);
      expect(matchesProductQuery(product, "halwa"), isFalse);
    });
  });

  group("productPayloadFor", () {
    test("a new product gets a slug and only the editor fields", () {
      final payload = productPayloadFor(
        name: " QA Halwa ",
        nameTa: " ஹல்வா ",
        description: " Fresh ",
        categoryId: "cat-sweets",
        pricePaise: 12000,
        regularPricePaise: null,
        imageUrl: "",
        isAvailable: true,
      );
      expect(payload["slug"], "qa-halwa");
      expect(payload["name"], "QA Halwa");
      expect(payload["nameTa"], "ஹல்வா");
      expect(payload["description"], "Fresh");
      expect(payload["regularPricePaise"], isNull);
      expect(payload["sortOrder"], 99);
    });

    test("an existing product keeps its slug and can be marked sold out", () {
      final payload = productPayloadFor(
        existing: {"id": "p-1", "slug": "old-slug", "sortOrder": 4},
        name: "New name",
        nameTa: "",
        description: "",
        categoryId: "cat-sweets",
        pricePaise: 14000,
        regularPricePaise: 16000,
        imageUrl: "/images/new.jpg",
        isAvailable: false,
      );
      expect(payload.containsKey("slug"), isFalse);
      expect(payload["pricePaise"], 14000);
      expect(payload["regularPricePaise"], 16000);
      expect(payload["isAvailable"], isFalse);
      expect(payload["sortOrder"], 4);
    });
  });

  group("offerPayloadFor", () {
    final now = DateTime.utc(2026, 12, 10, 3, 30);

    test("a new percent offer starts now and nulls the flat amount", () {
      final payload = offerPayloadFor(
        title: " Diwali ",
        titleTa: "",
        description: "",
        audience: "public",
        kind: "percent",
        percentBps: 1200,
        flatOffPaise: null,
        isActive: true,
        now: now,
      );
      expect(payload["title"], "Diwali");
      expect(payload["percentBps"], 1200);
      expect(payload["flatOffPaise"], isNull);
      expect(payload["startsAt"], "2026-12-10T03:30:00.000Z");
      expect(payload["endsAt"], "2099-12-31T23:59:59+05:30");
      expect(payload["isActive"], isTrue);
      expect(payload["productIds"], isEmpty);
    });

    test("editing preserves the schedule, banner and product list", () {
      final Map<String, dynamic> existing = {
        "startsAt": "2026-01-01T00:00:00+05:30",
        "endsAt": "2026-02-01T00:00:00+05:30",
        "bannerImageUrl": "/images/old.jpg",
        "productIds": ["p-1"],
        "sortOrder": 3,
      };
      final payload = offerPayloadFor(
        existing: existing,
        title: "Paused offer",
        titleTa: "",
        description: "",
        audience: "regular",
        kind: "flat",
        percentBps: null,
        flatOffPaise: 5000,
        isActive: false,
        now: now,
      );
      expect(payload["startsAt"], "2026-01-01T00:00:00+05:30");
      expect(payload["endsAt"], "2026-02-01T00:00:00+05:30");
      expect(payload["bannerImageUrl"], "/images/old.jpg");
      expect(payload["productIds"], ["p-1"]);
      expect(payload["sortOrder"], 3);
      expect(payload["kind"], "flat");
      expect(payload["percentBps"], isNull);
      expect(payload["flatOffPaise"], 5000);
      expect(payload["isActive"], isFalse);
    });
  });
}
