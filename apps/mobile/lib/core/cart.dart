import "package:flutter_riverpod/flutter_riverpod.dart";

class CartLine {
  const CartLine({
    required this.productId,
    required this.name,
    required this.pricePaise,
    this.imageUrl = "",
    this.qty = 1,
  });

  final String productId;
  final String name;
  final int pricePaise;
  final String imageUrl;
  final int qty;

  CartLine copyWith({int? qty}) => CartLine(
        productId: productId,
        name: name,
        pricePaise: pricePaise,
        imageUrl: imageUrl,
        qty: qty ?? this.qty,
      );
}

final cartProvider = StateProvider<List<CartLine>>((ref) => const []);

int cartTotal(List<CartLine> lines) => lines.fold(0, (sum, line) => sum + line.pricePaise * line.qty);
