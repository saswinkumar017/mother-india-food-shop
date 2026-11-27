import "package:flutter_test/flutter_test.dart";

import "package:mother_india_mobile/core/cart.dart";
import "package:mother_india_mobile/core/models.dart";
import "package:mother_india_mobile/core/theme.dart";

void main() {
  group("menu models", () {
    test("an offer reads the API shape including member metadata", () {
      final offer = Offer.fromMap({
        "id": "festival-public",
        "title": "Festival sweetness",
        "titleTa": "பண்டிகை இனிப்பு",
        "description": "10% off on all sweets",
        "audience": "public",
        "kind": "percent",
        "percentBps": 1000,
        "flatOffPaise": null,
        "isActive": true,
        "bannerImageUrl": "/images/hero-festive-sweets.jpg",
        "sortOrder": 1,
      });

      expect(offer.valueLabel, "10% off");
      expect(offer.isMemberOnly, isFalse);
      expect(offer.titleTa, isNotEmpty);
      expect(offer.flatOffPaise, 0);
    });

    test("a regular-only offer is recognised", () {
      final offer = Offer.fromMap({"id": "r1", "audience": "regular", "flatOffPaise": 5000});
      expect(offer.isMemberOnly, isTrue);
      expect(offer.valueLabel, "₹50 off");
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
