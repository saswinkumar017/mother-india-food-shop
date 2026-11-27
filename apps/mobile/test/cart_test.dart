import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:flutter_test/flutter_test.dart";

import "package:mother_india_mobile/core/cart.dart";

void main() {
  test("cart totals use integer paise", () {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    container.read(cartProvider.notifier).state = [
      const CartLine(productId: "wheat-halwa", name: "Wheat Halwa", pricePaise: 9000, qty: 2),
      const CartLine(productId: "murukku", name: "Murukku", pricePaise: 10000),
    ];
    expect(cartTotal(container.read(cartProvider)), 28000);
  });

  test("quantity changes produce a new line without mutating the original", () {
    const line = CartLine(productId: "a", name: "A", pricePaise: 500);
    final next = line.copyWith(qty: 3);
    expect(line.qty, 1);
    expect(next.qty, 3);
    expect(next.productId, "a");
  });
}
