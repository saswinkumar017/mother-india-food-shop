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
    this.availability = "available",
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

  /// `available`, `sold_out` or `temporarily_unavailable`.
  final String availability;

  String label(bool tamil) => tamil && nameTa.isNotEmpty ? nameTa : name;

  /// Short status shown on cards and buttons; empty when orderable.
  String get availabilityLabel => switch (availability) {
        "sold_out" => "Sold out",
        "temporarily_unavailable" => "Temporarily unavailable",
        _ => "",
      };

  /// Longer explanation for the product sheet.
  String get availabilityNote => switch (availability) {
        "sold_out" => "Sold out at the counter",
        "temporarily_unavailable" => "Temporarily unavailable",
        _ => "",
      };

  factory Product.fromMap(Map<String, dynamic> map) {
    final available = map["isAvailable"] as bool? ?? true;
    return Product(
      id: map["id"] as String? ?? "",
      name: map["name"] as String? ?? "",
      nameTa: map["nameTa"] as String? ?? "",
      description: map["description"] as String? ?? "",
      categoryId: map["categoryId"] as String? ?? "",
      pricePaise: (map["pricePaise"] as num?)?.toInt() ?? 0,
      imageUrl: map["imageUrl"] as String? ?? "",
      tags: ((map["tags"] as List?) ?? const []).cast<String>(),
      isFeatured: map["isFeatured"] as bool? ?? false,
      isAvailable: available,
      availability: map["availability"] as String? ?? (available ? "available" : "sold_out"),
    );
  }
}

class Offer {
  const Offer({
    required this.id,
    required this.title,
    required this.titleTa,
    required this.description,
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
  final int percentBps;
  final int flatOffPaise;
  final bool isActive;
  final String bannerImageUrl;
  final int sortOrder;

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
        percentBps: (map["percentBps"] as num?)?.toInt() ?? 0,
        flatOffPaise: (map["flatOffPaise"] as num?)?.toInt() ?? 0,
        isActive: map["isActive"] as bool? ?? true,
        bannerImageUrl: map["bannerImageUrl"] as String? ?? "",
        sortOrder: (map["sortOrder"] as num?)?.toInt() ?? 0,
      );
}

/// Colours a campaign (or the shop's default theme) asks the app to wear.
/// Values stay as the API sends them; [CampaignPalette] parses them safely.
class CampaignTheme {
  const CampaignTheme({
    required this.primary,
    required this.accent,
    required this.surface,
    required this.onSurface,
  });

  final String primary;
  final String accent;
  final String surface;
  final String onSurface;

  static CampaignTheme? fromMap(Object? value) {
    if (value is! Map) return null;
    final map = value.cast<String, dynamic>();
    return CampaignTheme(
      primary: map["primary"] as String? ?? "",
      accent: map["accent"] as String? ?? "",
      surface: map["surface"] as String? ?? "",
      onSurface: map["onSurface"] as String? ?? "",
    );
  }
}

class CampaignHero {
  const CampaignHero({
    required this.title,
    required this.subtitle,
    required this.imageUrl,
    required this.ctaLabel,
    required this.ctaHref,
  });

  final String title;
  final String subtitle;
  final String imageUrl;
  final String ctaLabel;
  final String ctaHref;

  static const empty = CampaignHero(title: "", subtitle: "", imageUrl: "", ctaLabel: "", ctaHref: "");

  factory CampaignHero.fromMap(Object? value) {
    if (value is! Map) return CampaignHero.empty;
    final map = value.cast<String, dynamic>();
    return CampaignHero(
      title: map["title"] as String? ?? "",
      subtitle: map["subtitle"] as String? ?? "",
      imageUrl: map["imageUrl"] as String? ?? "",
      ctaLabel: map["ctaLabel"] as String? ?? "",
      ctaHref: map["ctaHref"] as String? ?? "",
    );
  }
}

/// One block of the published campaign. The API accepts any shape, so unknown
/// types are kept and ignored by the renderer instead of crashing the screen.
class CampaignSection {
  const CampaignSection({
    required this.type,
    required this.title,
    required this.body,
    required this.imageUrl,
    required this.href,
    this.productIds = const [],
    this.offerIds = const [],
  });

  final String type;
  final String title;
  final String body;
  final String imageUrl;
  final String href;
  final List<String> productIds;
  final List<String> offerIds;

  factory CampaignSection.fromMap(Map<String, dynamic> map) => CampaignSection(
        type: map["type"] as String? ?? "",
        title: map["title"] as String? ?? "",
        body: map["body"] as String? ?? "",
        imageUrl: map["imageUrl"] as String? ?? "",
        href: map["href"] as String? ?? "",
        productIds: ((map["productIds"] as List?) ?? const []).whereType<String>().toList(),
        offerIds: ((map["offerIds"] as List?) ?? const []).whereType<String>().toList(),
      );
}

class Campaign {
  const Campaign({
    required this.id,
    required this.name,
    required this.slug,
    required this.theme,
    required this.hero,
    required this.sections,
    required this.version,
    required this.updatedAt,
    this.startsAt,
    this.endsAt,
    this.discountPercent = 0,
    this.discountProductIds = const [],
    this.discountCategoryIds = const [],
  });

  final String id;
  final String name;
  final String slug;
  final CampaignTheme? theme;
  final CampaignHero hero;
  final List<CampaignSection> sections;
  final int version;
  final DateTime? updatedAt;
  final DateTime? startsAt;
  final DateTime? endsAt;

  /// Whole-number percentage off the menu while this campaign is live. Zero
  /// means a theme-only campaign.
  final int discountPercent;

  /// Products chosen for the campaign discount. When both this and
  /// [discountCategoryIds] are empty, the whole menu is included.
  final List<String> discountProductIds;
  final List<String> discountCategoryIds;

  bool get hasDiscount => discountPercent > 0;

  /// A campaign asks for the launch screen with a `splash` section.
  bool get hasSplash => sections.any((section) => section.type == "splash");

  /// Admin can opt a campaign into an app-entry popup with an `offerPopup`
  /// section. The popup reuses the campaign hero content.
  CampaignSection? get offerPopupSection {
    for (final section in sections) {
      if (section.type == "offerPopup") return section;
    }
    return null;
  }

  bool get hasOfferPopup => offerPopupSection != null;

  /// Custom full-screen launch artwork uploaded in the campaign editor. Empty
  /// means the entry screen uses the bundled design matched by [slug].
  String get splashImageUrl {
    for (final section in sections) {
      if (section.type == "splash" && section.imageUrl.trim().isNotEmpty) {
        return section.imageUrl.trim();
      }
    }
    return "";
  }

  /// The API publishes a campaign regardless of its schedule; the client is
  /// responsible for hiding it before it starts and after it ends.
  bool isLiveAt(DateTime now) {
    final start = startsAt;
    final end = endsAt;
    if (start != null && now.isBefore(start)) return false;
    if (end != null && !now.isBefore(end)) return false;
    return true;
  }

  factory Campaign.fromMap(Map<String, dynamic> map) => Campaign(
        id: map["id"] as String? ?? "",
        name: map["name"] as String? ?? "",
        slug: map["slug"] as String? ?? "",
        theme: CampaignTheme.fromMap(map["theme"]),
        hero: CampaignHero.fromMap(map["hero"]),
        sections: ((map["sections"] as List?) ?? const [])
            .whereType<Map>()
            .map((row) => CampaignSection.fromMap(row.cast<String, dynamic>()))
            .where((section) => section.type.isNotEmpty)
            .toList(),
        version: (map["version"] as num?)?.toInt() ?? 0,
        updatedAt: DateTime.tryParse(map["updatedAt"] as String? ?? ""),
        startsAt: DateTime.tryParse(map["startsAt"] as String? ?? ""),
        endsAt: DateTime.tryParse(map["endsAt"] as String? ?? ""),
        discountPercent: ((map["discountPercent"] as num?)?.toInt() ?? 0).clamp(0, 100),
        discountProductIds: ((map["discountProductIds"] as List?) ?? const []).whereType<String>().toList(),
        discountCategoryIds: ((map["discountCategoryIds"] as List?) ?? const []).whereType<String>().toList(),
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
    this.upiId = "",
    this.defaultTheme,
  });

  final String name;
  final String phone;
  final String address;
  final String hours;
  final String mapUrl;
  final String whatsappNumber;

  /// Owner-published UPI VPA (e.g. `name@bank`). Empty when not configured.
  final String upiId;

  /// The shop's own base palette, used when no campaign is live.
  final CampaignTheme? defaultTheme;

  factory Shop.fromMap(Map<String, dynamic> map) => Shop(
        name: map["name"] as String? ?? "Mother India Food Shop",
        phone: map["phone"] as String? ?? "",
        address: map["address"] as String? ?? "",
        hours: map["hours"] as String? ?? "",
        mapUrl: map["mapUrl"] as String? ?? "",
        whatsappNumber: map["whatsappNumber"] as String? ?? "",
        upiId: map["upiId"] as String? ?? "",
        defaultTheme: CampaignTheme.fromMap(map["defaultTheme"]),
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
