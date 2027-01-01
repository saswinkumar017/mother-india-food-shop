import "package:intl/intl.dart";

/// Small, pure helpers shared by the admin customer and campaign screens.
/// They live outside the widgets so behaviour such as search and schedule text
/// can be unit tested without a network or a device.

String adminDateLabel(Object? value, {String pattern = "d MMM yyyy"}) {
  final raw = value?.toString().trim() ?? "";
  if (raw.isEmpty) return "Not set";
  final parsed = DateTime.tryParse(raw);
  if (parsed == null) return "Not set";
  return DateFormat(pattern).format(parsed.toLocal());
}

String adminScheduleLabel(Map<String, dynamic> campaign) {
  final start = adminDateLabel(campaign["startsAt"]);
  final end = adminDateLabel(campaign["endsAt"]);
  return "$start – $end";
}

String campaignSlugFor(String name) {
  final slug = name
      .toLowerCase()
      .replaceAll(RegExp(r"[^a-z0-9]+"), "-")
      .replaceAll(RegExp(r"^-+|-+$"), "");
  return slug.isEmpty ? "festival" : slug;
}

String productSlugFor(String name) {
  final slug = name
      .toLowerCase()
      .replaceAll(RegExp(r"[^a-z0-9]+"), "-")
      .replaceAll(RegExp(r"^-+|-+$"), "");
  return slug.isEmpty ? "product" : slug;
}

String categorySlugFor(String name) {
  final slug = name
      .toLowerCase()
      .replaceAll(RegExp(r"[^a-z0-9]+"), "-")
      .replaceAll(RegExp(r"^-+|-+$"), "");
  return slug.isEmpty ? "category" : slug;
}

/// The fields the category editor owns. An existing category keeps its slug
/// so older menu links and campaign scopes keep pointing at the same row.
Map<String, dynamic> categoryPayloadFor({
  Map<String, dynamic>? existing,
  required String name,
  required String nameTa,
  required int sortOrder,
  required bool isActive,
}) {
  final existingSlug = existing?["slug"] as String? ?? "";
  return {
    "slug": existingSlug.trim().isEmpty ? categorySlugFor(name) : existingSlug.trim(),
    "name": name.trim(),
    "nameTa": nameTa.trim(),
    "sortOrder": sortOrder,
    "isActive": isActive,
  };
}

/// Case-insensitive search across the English name, Tamil name and tags.
bool matchesProductQuery(Map<String, dynamic> product, String query) {
  final needle = query.trim().toLowerCase();
  if (needle.isEmpty) return true;
  final tags = ((product["tags"] as List?) ?? const []).join(" ").toLowerCase();
  return (product["name"] as String? ?? "").toLowerCase().contains(needle) ||
      (product["nameTa"] as String? ?? "").toLowerCase().contains(needle) ||
      tags.contains(needle);
}

/// The fields the mobile editor owns. A new product also gets a slug; an
/// existing product keeps the slug it already has, so shared links keep
/// working after a rename. Fields the editor does not expose (Tamil
/// description, tags, featured flag) are left untouched by the partial update.
Map<String, dynamic> productPayloadFor({
  Map<String, dynamic>? existing,
  required String name,
  required String nameTa,
  required String description,
  required String categoryId,
  required int pricePaise,
  required String imageUrl,
  required String availability,
}) {
  return {
    if (existing == null) "slug": productSlugFor(name),
    "name": name.trim(),
    "nameTa": nameTa.trim(),
    "description": description.trim(),
    "categoryId": categoryId,
    "pricePaise": pricePaise,
    "imageUrl": imageUrl.trim(),
    // The boolean stays for older API clients; the three-state field is the
    // source the customer app displays.
    "isAvailable": availability == "available",
    "availability": availability,
    // New products go to the end of the menu; an existing product keeps its
    // position. The API default would otherwise be 0 and jump the queue.
    "sortOrder": (existing?["sortOrder"] as num?)?.toInt() ?? 99,
  };
}

/// The whole offer record: the API validates create requests strictly and the
/// editor must not drop a schedule, banner or product list it does not show.
Map<String, dynamic> offerPayloadFor({
  Map<String, dynamic>? existing,
  required String title,
  required String titleTa,
  required String description,
  required String kind,
  int? percentBps,
  int? flatOffPaise,
  required bool isActive,
  required DateTime now,
}) {
  return {
    "title": title.trim(),
    "titleTa": titleTa.trim(),
    "description": description.trim(),
    "kind": kind,
    "percentBps": kind == "percent" ? percentBps : null,
    "flatOffPaise": kind == "flat" ? flatOffPaise : null,
    "productIds": (existing?["productIds"] as List?) ?? const <dynamic>[],
    "startsAt": existing?["startsAt"] ?? now.toUtc().toIso8601String(),
    "endsAt": existing?["endsAt"] ?? "2099-12-31T23:59:59+05:30",
    "isActive": isActive,
    "bannerImageUrl": existing?["bannerImageUrl"] ?? "/images/hero-festive-sweets.jpg",
    "sortOrder": (existing?["sortOrder"] as num?)?.toInt() ?? 99,
  };
}

/// Case-insensitive name/phone match. Phone matching ignores spaces, dashes
/// and country-code punctuation, so entering the last digits is enough.
bool matchesCustomerQuery(Map<String, dynamic> customer, String query) {
  final needle = query.trim().toLowerCase();
  if (needle.isEmpty) return true;
  final name = (customer["name"] ?? "").toString().toLowerCase();
  final phone = (customer["phone"] ?? "").toString().toLowerCase();
  if (name.contains(needle) || phone.contains(needle)) return true;
  final needleDigits = needle.replaceAll(RegExp(r"\D"), "");
  if (needleDigits.isEmpty) return false;
  return phone.replaceAll(RegExp(r"\D"), "").contains(needleDigits);
}

/// `developer`, `admin`, `regular` (any active customer) or `inactive`.
/// Staff roles stay visible even when inactive; other active rows are customers.
String customerRoleOf(Map<String, dynamic> customer) {
  if (customer["role"] == "developer") return "developer";
  if (customer["role"] == "admin") return "admin";
  return customer["isActive"] == true ? "regular" : "inactive";
}

String customerRoleLabel(Map<String, dynamic> customer) => switch (customerRoleOf(customer)) {
      "developer" => "DEVELOPER",
      "admin" => "ADMIN",
      "regular" => "CUSTOMER",
      _ => "INACTIVE",
    };

String campaignStatusOf(Map<String, dynamic> campaign) =>
    campaign["status"] == "published" ? "live" : "draft";

String campaignSectionLabel(String? type) => switch (type) {
      "productCarousel" => "Product row",
      "offerGrid" => "Offers",
      "textBlock" => "Text",
      "banner" => "Photo banner",
      "splash" => "Opening screen",
      "offerPopup" => "Offer popup",
      _ => "Section",
    };

/// Where a campaign button or banner can send the customer, in the same order
/// the editor shows them. The key is the stored href.
const campaignDestinations = <(String, String)>[
  ("/menu", "Menu"),
  ("/offers", "Offers"),
  ("/visit", "Visit us"),
];

/// Dropdown value used when the link is not one of the standard pages.
const campaignCustomDestination = "custom";

/// Maps a stored href to the friendly destination dropdown value. Returns an
/// empty string for "no link" when [allowNone] is true.
String campaignDestinationChoiceFor(String href, {bool allowNone = false}) {
  final value = href.trim();
  if (value.isEmpty) return allowNone ? "" : campaignCustomDestination;
  for (final destination in campaignDestinations) {
    if (destination.$1 == value) return destination.$1;
  }
  return campaignCustomDestination;
}

/// Human-readable destination for campaign previews and detail rows.
String campaignDestinationLabel(String href) {
  final value = href.trim();
  if (value.isEmpty) return "No link";
  for (final destination in campaignDestinations) {
    if (destination.$1 == value) return destination.$2;
  }
  return value;
}

/// One-line summary of a campaign's automatic price discount.
String adminDiscountLabel(Map<String, dynamic> campaign) {
  final percent = ((campaign["discountPercent"] as num?)?.toInt() ?? 0).clamp(0, 100);
  if (percent <= 0) return "No discount";
  final products = ((campaign["discountProductIds"] as List?) ?? const []).whereType<String>().length;
  final categories = ((campaign["discountCategoryIds"] as List?) ?? const []).whereType<String>().length;
  final scope = products > 0
      ? "$products ${products == 1 ? "product" : "products"}"
      : categories > 0
          ? "$categories ${categories == 1 ? "category" : "categories"}"
          : "whole menu";
  return "$percent% off - $scope";
}

/// The sections the published campaign renders, in order. Unknown block types
/// are preserved as-is so the editor never drops content it does not show.
List<Map<String, dynamic>> campaignSectionsFor(Map<String, dynamic> campaign) {
  final raw = (campaign["sections"] as List?) ?? const [];
  final sections = <Map<String, dynamic>>[];
  for (final item in raw) {
    if (item is! Map) continue;
    sections.add(item.map((key, value) => MapEntry(key.toString(), value)));
  }
  return sections;
}

/// Order states that still need counter action.
const adminOpenOrderStatuses = <String>{"placed", "confirmed", "ready"};

bool adminOrderIsOpen(String status) => adminOpenOrderStatuses.contains(status);

String adminOrderStatusLabel(String status) => switch (status) {
      "placed" => "New",
      "confirmed" => "Confirmed",
      "ready" => "Ready for pickup",
      "completed" => "Completed",
      "cancelled" => "Cancelled",
      "rejected" => "Rejected",
      _ => "Order",
    };

String adminOrderNextStatus(String status) => switch (status) {
      "placed" => "confirmed",
      "confirmed" => "ready",
      "ready" => "completed",
      _ => "",
    };

String adminOrderActionLabel(String nextStatus) => switch (nextStatus) {
      "confirmed" => "Confirm order",
      "ready" => "Mark ready",
      "completed" => "Complete order",
      _ => "Update order",
    };

String adminOrderShortCode(String id) {
  final trimmed = id.trim();
  if (trimmed.isEmpty) return "Preorder";
  final tail = trimmed.split("-").last;
  final code = tail.isEmpty ? trimmed : tail;
  return "#${code.toUpperCase()}";
}

List<Map<String, dynamic>> adminOrderItems(Map<String, dynamic> order) {
  final raw = (order["items"] as List?) ?? const [];
  return [
    for (final item in raw)
      if (item is Map) item.map((key, value) => MapEntry(key.toString(), value)),
  ];
}

DateTime? _parseOrderDate(Object? value) {
  final raw = value?.toString().trim() ?? "";
  if (raw.isEmpty) return null;
  return DateTime.tryParse(raw)?.toLocal();
}

bool _sameLocalDay(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;

/// Today / Tomorrow wording for the pickup slot, with a full date otherwise.
String adminOrderPickupLabel(Object? value, {DateTime? now}) {
  final pickup = _parseOrderDate(value);
  if (pickup == null) return "Not set";
  final current = (now ?? DateTime.now()).toLocal();
  final time = DateFormat("h:mm a").format(pickup);
  if (_sameLocalDay(pickup, current)) return "Today, $time";
  final tomorrow = DateTime(current.year, current.month, current.day).add(const Duration(days: 1));
  final yesterday = DateTime(current.year, current.month, current.day).subtract(const Duration(days: 1));
  if (_sameLocalDay(pickup, tomorrow)) return "Tomorrow, $time";
  if (_sameLocalDay(pickup, yesterday)) return "Yesterday, $time";
  final pattern = pickup.year == current.year ? "d MMM, h:mm a" : "d MMM yyyy, h:mm a";
  return DateFormat(pattern).format(pickup);
}

bool adminOrderIsPickupToday(Object? value, {DateTime? now}) {
  final pickup = _parseOrderDate(value);
  if (pickup == null) return false;
  return _sameLocalDay(pickup, (now ?? DateTime.now()).toLocal());
}

/// Search across order code, customer, phone, note and item names.
bool matchesAdminOrderQuery(Map<String, dynamic> order, String query) {
  final needle = query.trim().toLowerCase();
  if (needle.isEmpty) return true;
  final id = (order["id"] ?? "").toString().toLowerCase();
  final name = (order["customerName"] ?? "").toString().toLowerCase();
  final phone = (order["customerPhone"] ?? "").toString().toLowerCase();
  final note = (order["note"] ?? "").toString().toLowerCase();
  final shortCode = adminOrderShortCode(id).toLowerCase();
  if (id.contains(needle) || shortCode.contains(needle) || name.contains(needle) || phone.contains(needle) || note.contains(needle)) {
    return true;
  }
  final digits = needle.replaceAll(RegExp(r"\D"), "");
  if (digits.isNotEmpty && phone.replaceAll(RegExp(r"\D"), "").contains(digits)) return true;
  for (final item in adminOrderItems(order)) {
    if ((item["name"] ?? "").toString().toLowerCase().contains(needle)) return true;
  }
  return false;
}
