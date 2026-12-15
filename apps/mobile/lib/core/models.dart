class Category {
  const Category({required this.id, required this.name, required this.nameTa, this.sortOrder = 0});

  final String id;
  final String name;
  final String nameTa;
  final int sortOrder;

  factory Category.fromMap(Map<String, dynamic> map) => Category(
        id: map["id"] as String? ?? "",
        name: map["name"] as String? ?? "",
        nameTa: map["nameTa"] as String? ?? "",
        sortOrder: (map["sortOrder"] as num?)?.toInt() ?? 0,
      );
}

class Product {
  const Product({
    required this.id,
    required this.name,
    required this.nameTa,
    required this.description,
    required this.categoryId,
    required this.pricePaise,
    required this.imageUrl,
    this.tags = const [],
    this.isFeatured = false,
    this.isAvailable = true,
  });

  final String id;
  final String name;
  final String nameTa;
  final String description;
  final String categoryId;
  final int pricePaise;
  final String imageUrl;
  final List<String> tags;
  final bool isFeatured;
  final bool isAvailable;

  String label(bool tamil) => tamil && nameTa.isNotEmpty ? nameTa : name;

  factory Product.fromMap(Map<String, dynamic> map) => Product(
        id: map["id"] as String? ?? "",
        name: map["name"] as String? ?? "",
        nameTa: map["nameTa"] as String? ?? "",
        description: map["description"] as String? ?? "",
        categoryId: map["categoryId"] as String? ?? "",
        pricePaise: (map["pricePaise"] as num?)?.toInt() ?? 0,
        imageUrl: map["imageUrl"] as String? ?? "",
        tags: ((map["tags"] as List?) ?? const []).cast<String>(),
        isFeatured: map["isFeatured"] as bool? ?? false,
        isAvailable: map["isAvailable"] as bool? ?? true,
      );
}

class Offer {
  const Offer({
    required this.id,
    required this.title,
    required this.titleTa,
    required this.description,
    required this.audience,
    required this.percentBps,
    required this.flatOffPaise,
    required this.isActive,
    required this.bannerImageUrl,
    this.sortOrder = 0,
  });

  final String id;
  final String title;
  final String titleTa;
  final String description;
  final String audience;
  final int percentBps;
  final int flatOffPaise;
  final bool isActive;
  final String bannerImageUrl;
  final int sortOrder;

  bool get isMemberOnly => audience == "regular" || audience == "members";

  String get valueLabel {
    if (percentBps > 0) return "${(percentBps / 100).toStringAsFixed(percentBps % 100 == 0 ? 0 : 1)}% off";
    if (flatOffPaise > 0) return "₹${(flatOffPaise / 100).toStringAsFixed(0)} off";
    return "Counter offer";
  }

  factory Offer.fromMap(Map<String, dynamic> map) => Offer(
        id: map["id"] as String? ?? "",
        title: map["title"] as String? ?? "",
        titleTa: map["titleTa"] as String? ?? "",
        description: map["description"] as String? ?? "",
        audience: map["audience"] as String? ?? "public",
        percentBps: (map["percentBps"] as num?)?.toInt() ?? 0,
        flatOffPaise: (map["flatOffPaise"] as num?)?.toInt() ?? 0,
        isActive: map["isActive"] as bool? ?? true,
        bannerImageUrl: map["bannerImageUrl"] as String? ?? "",
        sortOrder: (map["sortOrder"] as num?)?.toInt() ?? 0,
      );
}

class Shop {
  const Shop({
    required this.name,
    required this.phone,
    required this.address,
    required this.hours,
    required this.mapUrl,
    required this.whatsappNumber,
    this.creditLimitPaise = 0,
    this.discountRateBps = 0,
  });

  final String name;
  final String phone;
  final String address;
  final String hours;
  final String mapUrl;
  final String whatsappNumber;

  /// Server-owned shop rules. Zero means the value was not published, and the
  /// UI must not invent a limit or a discount.
  final int creditLimitPaise;
  final int discountRateBps;

  factory Shop.fromMap(Map<String, dynamic> map) => Shop(
        name: map["name"] as String? ?? "Mother India Food Shop",
        phone: map["phone"] as String? ?? "",
        address: map["address"] as String? ?? "",
        hours: map["hours"] as String? ?? "",
        mapUrl: map["mapUrl"] as String? ?? "",
        whatsappNumber: map["whatsappNumber"] as String? ?? "",
        creditLimitPaise: (map["creditLimitPaise"] as num?)?.toInt() ?? 0,
        discountRateBps: (map["discountRateBps"] as num?)?.toInt() ?? 0,
      );

  static const fallback = Shop(
    name: "Mother India Food Shop",
    phone: "+91 00000 00000",
    address: "Shop address to be confirmed",
    hours: "Daily, 8:00 AM – 9:00 PM",
    mapUrl: "https://maps.google.com/?q=Mother+India+Food+Shop",
    whatsappNumber: "+910000000000",
  );
}

class MenuContent {
  const MenuContent({required this.categories, required this.products});

  final List<Category> categories;
  final List<Product> products;

  factory MenuContent.fromMap(Map<String, dynamic> map) => MenuContent(
        categories: ((map["categories"] as List?) ?? const [])
            .map((row) => Category.fromMap((row as Map).cast<String, dynamic>()))
            .toList()
          ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder)),
        products: ((map["products"] as List?) ?? const [])
            .map((row) => Product.fromMap((row as Map).cast<String, dynamic>()))
            .toList(),
      );

  List<Product> inCategory(String id) => products.where((product) => product.categoryId == id).toList();

  static const empty = MenuContent(categories: [], products: []);
}
