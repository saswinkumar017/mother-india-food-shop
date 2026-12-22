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

    test("the intent carries the payee and note but never an amount", () {
      final uri = upiPayUri(
        upiId: "uvijayaragavan03@okaxis",
        payeeName: "Mother India Food Shop",
        note: "Preorder #12",
      );
      expect(uri, startsWith("upi://pay?"));
      expect(uri, contains("pa=uvijayaragavan03%40okaxis"));
      expect(uri, contains("pn=Mother%20India%20Food%20Shop"));
      expect(uri, contains("tn=Preorder%20%2312"));
      expect(uri.toLowerCase(), isNot(contains("am=")));
      expect(uri.toLowerCase(), isNot(contains("amount")));
    });
  });
}
