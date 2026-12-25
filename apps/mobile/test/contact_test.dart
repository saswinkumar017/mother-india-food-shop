import "package:flutter_test/flutter_test.dart";
import "package:mother_india_mobile/core/contact.dart";

void main() {
  group("placeholder contacts", () {
    test("the seeded fake numbers are treated as placeholders", () {
      expect(isPlaceholderPhone("+91 431 000 0000"), isTrue);
      expect(isPlaceholderPhone("914310000000"), isTrue);
      expect(isPlaceholderPhone("+910000000000"), isTrue);
    });

    test("missing and too-short numbers are placeholders", () {
      expect(isPlaceholderPhone(null), isTrue);
      expect(isPlaceholderPhone(""), isTrue);
      expect(isPlaceholderPhone("12345"), isTrue);
    });

    test("a real-looking number is not a placeholder", () {
      expect(isPlaceholderPhone("+91 98765 43210"), isFalse);
    });

    test("Indian WhatsApp numbers get the country code exactly once", () {
      expect(whatsappDialDigits("8667834495"), "918667834495");
      expect(whatsappDialDigits("+91 86678 34495"), "918667834495");
      expect(whatsappDialDigits("918667834495"), "918667834495");
      expect(whatsappDialDigits("914310000000"), isNull);
      expect(whatsappDialDigits(""), isNull);
    });

    test("WhatsApp links encode the message and never add one when empty", () {
      expect(whatsappLink("8667834495"), "https://wa.me/918667834495");
      expect(
        whatsappLink("8667834495", message: "Hi, I need help with order ord-1"),
        "https://wa.me/918667834495?text=Hi%2C%20I%20need%20help%20with%20order%20ord-1",
      );
      expect(whatsappLink("914310000000"), "");
    });
  });

  group("WhatsApp test configuration", () {
    test("a test-build override redirects to the test number without touching the published one", () {
      expect(
        whatsappContactLink("8667834495", testOverride: "917806802873"),
        "https://wa.me/917806802873",
      );
      expect(
        whatsappContactLink(
          "8667834495",
          message: "Hi, I have a question about Coconut Bun",
          testOverride: "917806802873",
        ),
        "https://wa.me/917806802873?text=Hi%2C%20I%20have%20a%20question%20about%20Coconut%20Bun",
      );
      expect(whatsappTargetDigits("8667834495", testOverride: "917806802873"), "917806802873");
      // The published shop contact is never rewritten by the test override.
      expect(whatsappLink("8667834495"), "https://wa.me/918667834495");
    });

    test("the test override also works when the shop number is a placeholder", () {
      expect(
        whatsappContactLink("914310000000", testOverride: "917806802873"),
        "https://wa.me/917806802873",
      );
    });

    test("an empty or placeholder override falls back to the published shop number", () {
      expect(whatsappTargetDigits("8667834495", testOverride: ""), "918667834495");
      expect(whatsappTargetDigits("8667834495", testOverride: "914310000000"), "918667834495");
      expect(whatsappContactLink("8667834495", testOverride: ""), "https://wa.me/918667834495");
    });

    test("missing or placeholder WhatsApp numbers hide the action gracefully", () {
      expect(whatsappTargetDigits("", testOverride: ""), isNull);
      expect(whatsappTargetDigits("914310000000", testOverride: ""), isNull);
      expect(whatsappTargetDigits(null, testOverride: ""), isNull);
      expect(whatsappContactLink("914310000000", testOverride: ""), "");
    });

    test("the build-time WHATSAPP_TEST_NUMBER define is empty in normal runs", () {
      if (whatsappTestNumber.isEmpty) {
        expect(whatsappTargetDigits("8667834495"), "918667834495");
        expect(whatsappContactLink("8667834495"), "https://wa.me/918667834495");
      } else {
        // Verified when running with
        // `--dart-define=WHATSAPP_TEST_NUMBER=917806802873`.
        expect(whatsappTestNumber, "917806802873");
        expect(whatsappTargetDigits("8667834495"), "917806802873");
        expect(whatsappContactLink("8667834495"), "https://wa.me/917806802873");
      }
    });
  });

  group("shop contact validation", () {
    test("accepts common Indian formats and rejects placeholders", () {
      expect(isValidShopPhone("+91 86678 34495"), isTrue);
      expect(isValidShopPhone("8667834495"), isTrue);
      expect(isValidShopPhone("0431 2345678"), isTrue);
      expect(isValidShopPhone("+91 431 000 0000"), isFalse);
      expect(isValidShopPhone("12345"), isFalse);
      expect(isValidShopPhone(""), isFalse);
    });

    test("shop phone dial digits are null for unusable numbers", () {
      expect(shopPhoneDialDigits("+91 86678 34495"), "918667834495");
      expect(shopPhoneDialDigits("8667834495"), "8667834495");
      expect(shopPhoneDialDigits("0431 2345678"), "04312345678");
      expect(shopPhoneDialDigits("+91 431 000 0000"), isNull);
      expect(shopPhoneDialDigits("not a phone"), isNull);
    });

    test("shop WhatsApp validation rejects placeholders and partial numbers", () {
      expect(isValidShopWhatsapp("8667834495"), isTrue);
      expect(isValidShopWhatsapp("+91 86678 34495"), isTrue);
      expect(isValidShopWhatsapp("914310000000"), isFalse);
      expect(isValidShopWhatsapp("12345"), isFalse);
      expect(isValidShopWhatsapp(""), isFalse);
    });
  });

  group("shop open status", () {
    test("reads a daily range in Indian Standard Time", () {
      final open = shopOpenStatus("Daily, 8:00 AM - 9:00 PM", now: DateTime.utc(2026, 12, 22, 4, 0));
      expect(open?.isOpen, isTrue);
      expect(open?.label, "Open now · closes 9:00 PM");

      final closed = shopOpenStatus("Daily, 8:00 AM - 9:00 PM", now: DateTime.utc(2026, 12, 22, 16, 0));
      expect(closed?.isOpen, isFalse);
      expect(closed?.label, "Closed now · opens 8:00 AM");
    });

    test("is open at opening time and closed at closing time", () {
      // 08:00 IST and 21:00 IST.
      final justOpen = shopOpenStatus("Daily, 8:00 AM - 9:00 PM", now: DateTime.utc(2026, 12, 22, 2, 30));
      expect(justOpen?.isOpen, isTrue);
      final justClosed = shopOpenStatus("Daily, 8:00 AM - 9:00 PM", now: DateTime.utc(2026, 12, 22, 15, 30));
      expect(justClosed?.isOpen, isFalse);
    });

    test("handles ranges that cross midnight", () {
      final late = shopOpenStatus("Daily, 5:00 PM - 2:00 AM", now: DateTime.utc(2026, 12, 22, 17, 30));
      expect(late?.isOpen, isTrue);
      final afterMidnight = shopOpenStatus("Daily, 5:00 PM - 2:00 AM", now: DateTime.utc(2026, 12, 22, 19, 0));
      expect(afterMidnight?.isOpen, isTrue);
      final morning = shopOpenStatus("Daily, 5:00 PM - 2:00 AM", now: DateTime.utc(2026, 12, 22, 4, 30));
      expect(morning?.isOpen, isFalse);
      expect(morning?.label, "Closed now · opens 5:00 PM");
    });

    test("leaves non-daily or free-text hours without a guessed status", () {
      expect(shopOpenStatus("Mon-Sat, 8:00 AM - 9:00 PM"), isNull);
      expect(shopOpenStatus("Call before visiting"), isNull);
      expect(shopOpenStatus(""), isNull);
    });
  });

  group("UPI", skip: "UPI testing is on hold by request.", () {
    test("accepts one @ with a bank handle and rejects malformed ids", () {
      expect(isValidUpiId("uvijayaragavan03@okaxis"), isTrue);
      expect(isValidUpiId("shop@okhdfcbank"), isTrue);
      expect(isValidUpiId("no-at-sign"), isFalse);
      expect(isValidUpiId("two@at@bank"), isFalse);
      expect(isValidUpiId("@bank"), isFalse);
      expect(isValidUpiId("shop@"), isFalse);
      expect(isValidUpiId(""), isFalse);
    });

    test("the intent carries payee, note, amount and order reference", () {
      final uri = upiPayUri(
        upiId: "uvijayaragavan03@okaxis",
        payeeName: "Mother India Food Shop",
        note: "Preorder #12",
        amountPaise: 6500,
        reference: "ord-12345",
      );
      expect(uri, startsWith("upi://pay?"));
      expect(uri, contains("pa=uvijayaragavan03%40okaxis"));
      expect(uri, contains("pn=Mother%20India%20Food%20Shop"));
      expect(uri, contains("tn=Preorder%20%2312"));
      expect(uri, contains("am=65.00"));
      expect(uri, contains("cu=INR"));
      expect(uri, contains("tr=ord12345"));
    });
  });
}
