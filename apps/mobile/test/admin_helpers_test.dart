import "package:flutter_test/flutter_test.dart";
import "package:mother_india_mobile/features/admin/admin_helpers.dart";
import "package:mother_india_mobile/features/admin/admin_usage_page.dart";

void main() {
  group("cloudflare usage formatting", () {
    test("groups request counts and clamps progress", () {
      expect(formatCloudflareCount(0), "0");
      expect(formatCloudflareCount(999), "999");
      expect(formatCloudflareCount(100000), "100,000");
      expect(formatCloudflareCount(5000000), "5,000,000");
      expect(cloudflareUsageProgress(250, 100000), closeTo(0.0025, 0.000001));
      expect(cloudflareUsageProgress(200000, 100000), 1);
      expect(cloudflareUsageProgress(10, 0), 0);
    });
  });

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

    test("developers stay developers even when inactive", () {
      final Map<String, dynamic> developer = {"role": "developer", "isActive": true};
      expect(customerRoleOf(developer), "developer");
      expect(customerRoleLabel(developer), "DEVELOPER");
      expect(customerRoleOf({"role": "developer", "isActive": false}), "developer");
    });

    test("active customers are labelled customers and inactive rows inactive", () {
      expect(customerRoleOf({"role": "regular", "isActive": true}), "regular");
      expect(customerRoleOf({"role": "regular", "isActive": false}), "inactive");
      expect(customerRoleOf({"role": "regular"}), "inactive");
      expect(customerRoleLabel({"role": "regular", "isActive": true}), "CUSTOMER");
      expect(customerRoleLabel({"role": "regular", "isActive": false}), "INACTIVE");
    });
  });

  group("campaign sections", () {
    final Map<String, dynamic> campaign = {
      "sections": [
        {"type": "productCarousel", "title": "From the counter"},
        {"type": "textBlock", "title": "A note"},
        {"type": "futureBlock", "title": "Preserved"},
      ],
    };

    test("every section is returned in order for every customer", () {
      final sections = campaignSectionsFor(campaign);
      expect(sections.map((section) => section["type"]), ["productCarousel", "textBlock", "futureBlock"]);
    });

    test("status and section labels are human readable", () {
      expect(campaignStatusOf({"status": "published"}), "live");
      expect(campaignStatusOf({"status": "draft"}), "draft");
      expect(campaignSectionLabel("productCarousel"), "Product row");
      expect(campaignSectionLabel("offerGrid"), "Offers");
      expect(campaignSectionLabel("textBlock"), "Text");
      expect(campaignSectionLabel("banner"), "Photo banner");
      expect(campaignSectionLabel("splash"), "Opening screen");
      expect(campaignSectionLabel("unknown"), "Section");
    });

    test("maps stored links to friendly destinations", () {
      expect(campaignDestinationChoiceFor("/menu"), "/menu");
      expect(campaignDestinationChoiceFor("/offers"), "/offers");
      expect(campaignDestinationChoiceFor("/visit"), "/visit");
      expect(campaignDestinationChoiceFor("/menu", allowNone: true), "/menu");
      expect(campaignDestinationChoiceFor("", allowNone: true), "");
      expect(campaignDestinationChoiceFor(""), campaignCustomDestination);
      expect(campaignDestinationChoiceFor("https://example.com"), campaignCustomDestination);
      expect(campaignDestinationLabel("/menu"), "Menu");
      expect(campaignDestinationLabel("/offers"), "Offers");
      expect(campaignDestinationLabel("/visit"), "Visit us");
      expect(campaignDestinationLabel(""), "No link");
      expect(campaignDestinationLabel("https://example.com"), "https://example.com");
    });
  });

  group("adminDiscountLabel", () {
    test("describes no discount, whole-menu discounts and scoped discounts", () {
      expect(adminDiscountLabel({}), "No discount");
      expect(adminDiscountLabel({"discountPercent": 0, "discountProductIds": ["a"]}), "No discount");
      expect(adminDiscountLabel({"discountPercent": 10}), "10% off - whole menu");
      expect(adminDiscountLabel({"discountPercent": 15, "discountCategoryIds": ["cat-a", "cat-b"]}), "15% off - 2 categories");
      expect(adminDiscountLabel({"discountPercent": 5, "discountProductIds": ["p-1"]}), "5% off - 1 product");
      expect(adminDiscountLabel({"discountPercent": 200}), "100% off - whole menu");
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
        imageUrl: "",
        availability: "available",
      );
      expect(payload["slug"], "qa-halwa");
      expect(payload["name"], "QA Halwa");
      expect(payload["nameTa"], "ஹல்வா");
      expect(payload["description"], "Fresh");
      expect(payload["pricePaise"], 12000);
      expect(payload.containsKey("regularPricePaise"), isFalse);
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
        imageUrl: "/images/new.jpg",
        availability: "temporarily_unavailable",
      );
      expect(payload.containsKey("slug"), isFalse);
      expect(payload["pricePaise"], 14000);
      expect(payload.containsKey("regularPricePaise"), isFalse);
      expect(payload["isAvailable"], isFalse);
      expect(payload["availability"], "temporarily_unavailable");
      expect(payload["sortOrder"], 4);
    });
  });

  group("categoryPayloadFor", () {
    test("a new category gets a usable slug and the editor fields", () {
      final payload = categoryPayloadFor(
        name: " Festival Sweets ",
        nameTa: " Tamil ",
        sortOrder: 3,
        isActive: false,
      );
      expect(payload["slug"], "festival-sweets");
      expect(payload["name"], "Festival Sweets");
      expect(payload["nameTa"], "Tamil");
      expect(payload["sortOrder"], 3);
      expect(payload["isActive"], false);
    });

    test("an existing category keeps its slug when renamed", () {
      final payload = categoryPayloadFor(
        existing: {"id": "cat-1", "slug": "old-slug"},
        name: "New name",
        nameTa: "",
        sortOrder: 1,
        isActive: true,
      );
      expect(payload["slug"], "old-slug");
      expect(payload["name"], "New name");
    });
  });

  group("offerPayloadFor", () {
    final now = DateTime.utc(2026, 12, 10, 3, 30);

    test("a new percent offer starts now and nulls the flat amount", () {
      final payload = offerPayloadFor(
        title: " Diwali ",
        titleTa: "",
        description: "",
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
      expect(payload.containsKey("audience"), isFalse);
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
      expect(payload.containsKey("audience"), isFalse);
    });
  });

  group("admin order helpers", () {
    test("status labels, open states and next actions are plain language", () {
      expect(adminOrderStatusLabel("placed"), "New");
      expect(adminOrderStatusLabel("confirmed"), "Confirmed");
      expect(adminOrderStatusLabel("ready"), "Ready for pickup");
      expect(adminOrderStatusLabel("completed"), "Completed");
      expect(adminOrderStatusLabel("cancelled"), "Cancelled");
      expect(adminOrderStatusLabel("rejected"), "Rejected");
      expect(adminOrderIsOpen("placed"), isTrue);
      expect(adminOrderIsOpen("ready"), isTrue);
      expect(adminOrderIsOpen("completed"), isFalse);
      expect(adminOrderNextStatus("placed"), "confirmed");
      expect(adminOrderNextStatus("confirmed"), "ready");
      expect(adminOrderNextStatus("ready"), "completed");
      expect(adminOrderNextStatus("completed"), "");
      expect(adminOrderActionLabel("confirmed"), "Confirm order");
      expect(adminOrderActionLabel("ready"), "Mark ready");
      expect(adminOrderActionLabel("completed"), "Complete order");
    });

    test("order codes are short and pickup labels are friendly around today", () {
      expect(adminOrderShortCode("ord-abc-7f3a2"), "#7F3A2");
      expect(adminOrderShortCode(""), "Preorder");
      final now = DateTime(2026, 12, 24, 10, 0);
      String iso(DateTime local) => local.toUtc().toIso8601String();
      expect(adminOrderPickupLabel(iso(DateTime(2026, 12, 24, 17, 30)), now: now), "Today, 5:30 PM");
      expect(adminOrderPickupLabel(iso(DateTime(2026, 12, 25, 9, 5)), now: now), "Tomorrow, 9:05 AM");
      expect(adminOrderPickupLabel(iso(DateTime(2026, 12, 23, 8, 0)), now: now), "Yesterday, 8:00 AM");
      expect(adminOrderPickupLabel(iso(DateTime(2027, 1, 3, 12, 0)), now: now), "3 Jan 2027, 12:00 PM");
      expect(adminOrderPickupLabel(null, now: now), "Not set");
      expect(adminOrderIsPickupToday(iso(DateTime(2026, 12, 24, 23, 0)), now: now), isTrue);
      expect(adminOrderIsPickupToday(iso(DateTime(2026, 12, 25, 9, 0)), now: now), isFalse);
    });

    test("order search covers code, customer, phone digits, note and items", () {
      final Map<String, dynamic> order = {
        "id": "ord-abc-7f3a2",
        "customerName": "Anand Kumar",
        "customerPhone": "+91 90000 11111",
        "note": "Less sugar",
        "items": [
          {"name": "Gulab Jamun", "qty": 2},
        ],
      };
      expect(matchesAdminOrderQuery(order, ""), isTrue);
      expect(matchesAdminOrderQuery(order, "#7f3a"), isTrue);
      expect(matchesAdminOrderQuery(order, "anand"), isTrue);
      expect(matchesAdminOrderQuery(order, "900001"), isTrue);
      expect(matchesAdminOrderQuery(order, "sugar"), isTrue);
      expect(matchesAdminOrderQuery(order, "jamun"), isTrue);
      expect(matchesAdminOrderQuery(order, "murukku"), isFalse);
    });
  });
}
