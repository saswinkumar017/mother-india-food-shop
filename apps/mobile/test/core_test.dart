import "package:flutter_test/flutter_test.dart";

import "package:mother_india_mobile/core/cart.dart";
import "package:mother_india_mobile/core/models.dart";
import "package:mother_india_mobile/core/theme.dart";

void main() {
  group("menu models", () {
    test("an offer reads the API shape", () {
      final offer = Offer.fromMap({
        "id": "festival-public",
        "title": "Festival sweetness",
        "titleTa": "பண்டிகை இனிப்பு",
        "description": "10% off on all sweets",
        "kind": "percent",
        "percentBps": 1000,
        "flatOffPaise": null,
        "isActive": true,
        "bannerImageUrl": "/images/hero-festive-sweets.jpg",
        "sortOrder": 1,
      });

      expect(offer.valueLabel, "10% off");
      expect(offer.titleTa, isNotEmpty);
      expect(offer.flatOffPaise, 0);
    });

    test("an offer label comes from its percent or flat value", () {
      final percent = Offer.fromMap({"id": "p1", "percentBps": 1000});
      final flat = Offer.fromMap({"id": "f1", "flatOffPaise": 5000});
      expect(percent.valueLabel, "10% off");
      expect(flat.valueLabel, "₹50 off");
      expect(Offer.fromMap({"id": "n1"}).valueLabel, "Counter offer");
    });

    test("products fall back to English when Tamil is unavailable", () {
      const product = Product(
        id: "laddu",
        name: "Laddu",
        nameTa: "",
        description: "",
        categoryId: "sweets",
        pricePaise: 13000,
        imageUrl: "/images/laddu.jpg",
      );
      expect(product.label(true), "Laddu");
      expect(product.label(false), "Laddu");
    });

    test("availability reads the API shape and falls back for older payloads", () {
      final soldOut = Product.fromMap({"id": "a", "availability": "sold_out", "isAvailable": false});
      final temporary = Product.fromMap({"id": "b", "availability": "temporarily_unavailable", "isAvailable": false});
      final legacy = Product.fromMap({"id": "c", "isAvailable": false});
      final available = Product.fromMap({"id": "d"});

      expect(soldOut.availabilityLabel, "Sold out");
      expect(soldOut.availabilityNote, "Sold out at the counter");
      expect(temporary.availabilityLabel, "Temporarily unavailable");
      expect(temporary.availabilityNote, "Temporarily unavailable");
      expect(legacy.availability, "sold_out");
      expect(available.availability, "available");
      expect(available.availabilityLabel, isEmpty);
    });

    test("a campaign reads its discount fields and tolerates older payloads", () {
      final discounted = Campaign.fromMap({
        "id": "camp-1",
        "discountPercent": 12,
        "discountProductIds": ["p-1", 42],
        "discountCategoryIds": ["cat-a"],
      });
      final legacy = Campaign.fromMap({"id": "camp-2"});

      expect(discounted.hasDiscount, isTrue);
      expect(discounted.discountPercent, 12);
      expect(discounted.discountProductIds, ["p-1"]);
      expect(discounted.discountCategoryIds, ["cat-a"]);
      expect(Campaign.fromMap({"id": "camp-3", "discountPercent": 250}).discountPercent, 100);
      expect(legacy.hasDiscount, isFalse);
      expect(legacy.discountPercent, 0);
      expect(legacy.discountProductIds, isEmpty);
      expect(legacy.discountCategoryIds, isEmpty);
    });
  });

  group("basket", () {
    test("totals every line in paise", () {
      const lines = [
        CartLine(productId: "a", name: "A", pricePaise: 5500, qty: 2),
        CartLine(productId: "b", name: "B", pricePaise: 13000, qty: 1),
      ];
      expect(cartTotal(lines), 24000);
    });

    test("money is always shown with two decimals", () {
      expect(formatPaise(24000), "₹240.00");
      expect(formatPaise(0), "₹0.00");
    });

    test("initials handle one-word and multi-word names", () {
      expect(initialsOf("Robert Gill"), "RG");
      expect(initialsOf("Lakshmi"), "LA");
      expect(initialsOf(""), "MI");
    });
  });
}
