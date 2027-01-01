import "dart:typed_data";

import "package:flutter/material.dart";
import "package:image_picker/image_picker.dart";
import "package:intl/intl.dart";

import "../../core/api_client.dart";
import "../../core/content_repository.dart";
import "../../core/images.dart";
import "../../core/models.dart";
import "../../core/shop_chrome.dart";
import "../../core/theme.dart";
import "../landing/entry_screen.dart";
import "admin_helpers.dart";

/// The colours a campaign can recolour: the heritage maroon (brand) and the
/// marigold highlight. Page surfaces stay fixed cream/paper, so only these two
/// are editable in the campaign form.
String hexFromColor(Color color) {
  final rgb = color.toARGB32() & 0xFFFFFF;
  return "#${rgb.toRadixString(16).padLeft(6, "0").toUpperCase()}";
}

/// Accepts `#rrggbb` or `rrggbb` (with optional whitespace) and returns the
/// canonical uppercase form, or null when the input is not a 6-digit hex.
String? normalizeHexColor(String raw) {
  final value = raw.trim().replaceFirst("#", "");
  if (!RegExp(r"^[0-9a-fA-F]{6}$").hasMatch(value)) return null;
  return "#${value.toUpperCase()}";
}

class CampaignColorPreset {
  const CampaignColorPreset(this.name, this.primary, this.accent);

  final String name;
  final Color primary;
  final Color accent;
}

const campaignColorPresets = [
  CampaignColorPreset("Classic maroon", Color(0xFF7E1D2D), Color(0xFFD99A1E)),
  CampaignColorPreset("Christmas green", Color(0xFF0B3D2E), Color(0xFFD4AF37)),
  CampaignColorPreset("New Year navy", Color(0xFF0B1030), Color(0xFFD9B97A)),
  CampaignColorPreset("Leaf green", Color(0xFF1D5A3A), Color(0xFFE6A41C)),
  CampaignColorPreset("Marigold", Color(0xFFA35F05), Color(0xFF7E1D2D)),
  CampaignColorPreset("Dark ink", Color(0xFF241512), Color(0xFFE6A41C)),
];

/// Reads image bytes picked from the device gallery, resized and compressed so
/// the upload stays comfortably inside the API's media limit.
class CampaignPickedImage {
  const CampaignPickedImage({required this.bytes, required this.contentType});

  final Uint8List bytes;
  final String contentType;
}

String _contentTypeForBytes(Uint8List bytes) {
  if (bytes.length >= 3 && bytes[0] == 0xFF && bytes[1] == 0xD8 && bytes[2] == 0xFF) return "image/jpeg";
  if (bytes.length >= 8 && bytes[0] == 0x89 && bytes[1] == 0x50 && bytes[2] == 0x4E && bytes[3] == 0x47) {
    return "image/png";
  }
  if (bytes.length >= 12 &&
      bytes[0] == 0x52 &&
      bytes[1] == 0x49 &&
      bytes[2] == 0x46 &&
      bytes[3] == 0x46 &&
      bytes[8] == 0x57 &&
      bytes[9] == 0x45 &&
      bytes[10] == 0x42 &&
      bytes[11] == 0x50) {
    return "image/webp";
  }
  return "image/jpeg";
}

Future<CampaignPickedImage?> pickCampaignImageFromGallery() async {
  final file = await ImagePicker().pickImage(
    source: ImageSource.gallery,
    maxWidth: 1280,
    maxHeight: 1280,
    imageQuality: 80,
  );
  if (file == null) return null;
  final bytes = await file.readAsBytes();
  return CampaignPickedImage(bytes: bytes, contentType: _contentTypeForBytes(bytes));
}

/// Image chooser shared by the hero and banner sections: a compact preview,
/// a phone upload button, and an optional fallback artwork preview (used by
/// the opening screen so admins see what customers get until they upload).
class CampaignImageField extends StatefulWidget {
  const CampaignImageField({
    super.key,
    required this.label,
    required this.controller,
    this.keyName = "campaign-image",
    this.onChanged,
    this.pickImage,
    this.tall = false,
    this.fallbackAsset,
    this.previewWidth,
    this.previewHeight,
    this.onUploadingChanged,
  });

  final String label;
  final TextEditingController controller;
  final String keyName;
  final ValueChanged<String>? onChanged;
  final Future<CampaignPickedImage?> Function()? pickImage;

  /// Optional fixed preview size, used when the image is shown in a square slot.
  final double? previewWidth;
  final double? previewHeight;

  /// Called when an upload starts or finishes so a surrounding editor can
  /// hold its save button until the image URL is ready.
  final ValueChanged<bool>? onUploadingChanged;

  /// Portrait phone-shaped preview for the opening screen.
  final bool tall;

  /// Bundled artwork shown (with a "Built-in" badge) until a photo is chosen.
  final String? fallbackAsset;

  @override
  State<CampaignImageField> createState() => _CampaignImageFieldState();
}

class _CampaignImageFieldState extends State<CampaignImageField> {
  // Matches the API media limit with headroom for request overhead.
  static const _maxBytes = 900_000;

  bool _uploading = false;
  bool _showLink = false;
  Uint8List? _pendingBytes;
  String? _error;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onTextChanged);
  }

  @override
  void didUpdateWidget(CampaignImageField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_onTextChanged);
      widget.controller.addListener(_onTextChanged);
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onTextChanged);
    super.dispose();
  }

  void _onTextChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _pick() async {
    if (_uploading) return;
    CampaignPickedImage? picked;
    try {
      picked = await (widget.pickImage ?? pickCampaignImageFromGallery)();
    } catch (_) {
      if (mounted) {
        setState(() => _error = "Could not open your photos. Try choosing a photo again, or use an image link instead.");
      }
      return;
    }
    if (picked == null || !mounted) return;
    if (picked.bytes.isEmpty) {
      setState(() => _error = "That photo file is empty. Choose another photo.");
      return;
    }
    if (picked.bytes.length > _maxBytes) {
      setState(() => _error = "That image is too large. Choose a smaller photo.");
      return;
    }
    setState(() {
      _uploading = true;
      _pendingBytes = picked!.bytes;
      _error = null;
    });
    widget.onUploadingChanged?.call(true);
    try {
      final result = await apiClient.uploadImage(picked.bytes, contentType: picked.contentType);
      final url = result["url"] as String? ?? "";
      if (url.isEmpty) throw StateError("missing media url");
      if (!mounted) return;
      widget.controller.text = url;
      widget.onChanged?.call(url);
      widget.onUploadingChanged?.call(false);
      setState(() {
        _uploading = false;
        _pendingBytes = null;
      });
    } catch (error) {
      if (!mounted) return;
      widget.onUploadingChanged?.call(false);
      setState(() {
        _uploading = false;
        _pendingBytes = null;
        _error = apiErrorMessage(error);
      });
    }
  }

  void _remove() {
    widget.controller.clear();
    widget.onChanged?.call("");
    setState(() => _error = null);
  }

  @override
  Widget build(BuildContext context) {
    final path = widget.controller.text.trim();
    final hasImage = path.isNotEmpty;
    final primary = Theme.of(context).colorScheme.primary;
    final fallback = widget.fallbackAsset;
    final previewWidth = widget.previewWidth ?? (widget.tall ? 86.0 : 98.0);
    final previewHeight = widget.previewHeight ?? (widget.tall ? 146.0 : 78.0);
    final status = _uploading
        ? "Uploading photo…"
        : hasImage
            ? "Photo added"
            : fallback != null
                ? "Built-in picture in use"
                : "No photo chosen";
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(widget.label, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12.5, color: ink)),
        const SizedBox(height: 8),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: SizedBox(
                width: previewWidth,
                height: previewHeight,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    if (_pendingBytes != null)
                      Image.memory(_pendingBytes!, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const ColoredBox(color: cream))
                    else if (hasImage)
                      CounterImage(path: path, radius: 0, scrim: false)
                    else if (fallback != null)
                      Image.asset(fallback, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const ColoredBox(color: cream))
                    else
                      const ColoredBox(
                        color: cream,
                        child: Center(child: Icon(Icons.photo_outlined, size: 26, color: muted)),
                      ),
                    if (hasImage && !_uploading && _pendingBytes == null)
                      Positioned(
                        left: 4,
                        bottom: 4,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                          decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.58), borderRadius: BorderRadius.circular(5)),
                          child: const Text("Your photo", style: TextStyle(color: paper, fontSize: 8.5, fontWeight: FontWeight.w600)),
                        ),
                      )
                    else if (!hasImage && _pendingBytes == null && fallback != null)
                      Positioned(
                        left: 4,
                        bottom: 4,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                          decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.58), borderRadius: BorderRadius.circular(5)),
                          child: const Text("Built-in", style: TextStyle(color: paper, fontSize: 8.5, fontWeight: FontWeight.w600)),
                        ),
                      ),
                    if (_uploading)
                      ColoredBox(
                        color: Colors.black.withValues(alpha: 0.45),
                        child: const Center(
                          child: SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5, color: paper)),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(status, style: const TextStyle(fontSize: 12, color: muted, fontWeight: FontWeight.w500)),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          key: ValueKey("${widget.keyName}-upload"),
                          onPressed: _uploading ? null : _pick,
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(0, 40),
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                            visualDensity: VisualDensity.compact,
                            foregroundColor: primary,
                            side: BorderSide(color: primary.withValues(alpha: 0.35)),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(11)),
                            textStyle: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                          ),
                          icon: const Icon(Icons.photo_library_outlined, size: 16),
                          label: Text(
                            _uploading ? "Uploading…" : (hasImage ? "Change photo" : "Choose from phone"),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                      if (hasImage) ...[
                        const SizedBox(width: 4),
                        IconButton(
                          key: ValueKey("${widget.keyName}-remove"),
                          tooltip: "Remove photo",
                          onPressed: _uploading ? null : _remove,
                          visualDensity: VisualDensity.compact,
                          constraints: const BoxConstraints.tightFor(width: 38, height: 40),
                          padding: EdgeInsets.zero,
                          icon: const Icon(Icons.delete_outline_rounded, color: brand, size: 20),
                        ),
                      ],
                    ],
                  ),
                  if (fallback != null && !hasImage && !_uploading) ...[
                    const SizedBox(height: 4),
                    const Text(
                      "Shown until you choose a photo.",
                      style: TextStyle(color: muted, fontSize: 10.5, height: 1.3),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton(
            key: ValueKey("${widget.keyName}-link-toggle"),
            onPressed: _uploading ? null : () => setState(() => _showLink = !_showLink),
            style: TextButton.styleFrom(
              foregroundColor: primary,
              padding: const EdgeInsets.symmetric(horizontal: 2),
              minimumSize: const Size(0, 32),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              visualDensity: VisualDensity.compact,
              textStyle: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
            ),
            child: Text(_showLink ? "Hide image link" : "Or use an image link instead"),
          ),
        ),
        if (_showLink) ...[
          const SizedBox(height: 4),
          TextField(
            key: ValueKey("${widget.keyName}-url"),
            controller: widget.controller,
            onChanged: (value) => widget.onChanged?.call(value),
            decoration: const InputDecoration(
              hintText: "Paste an image link",
              helperText: "Only if someone sent you a link.",
              helperMaxLines: 2,
            ),
          ),
        ],
        if (_error != null) ...[
          const SizedBox(height: 6),
          Text(_error!, style: const TextStyle(color: brand, fontSize: 12, height: 1.4)),
        ],
      ],
    );
  }
}

class _CampaignColorField extends StatefulWidget {
  const _CampaignColorField({
    required this.label,
    required this.caption,
    required this.value,
    required this.onChanged,
    required this.keyName,
  });

  final String label;
  final String caption;
  final Color value;
  final ValueChanged<Color> onChanged;
  final String keyName;

  @override
  State<_CampaignColorField> createState() => _CampaignColorFieldState();
}

class _CampaignColorFieldState extends State<_CampaignColorField> {
  late final TextEditingController _controller = TextEditingController(text: hexFromColor(widget.value));
  String? _error;

  @override
  void didUpdateWidget(_CampaignColorField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.value != widget.value && normalizeHexColor(_controller.text) != hexFromColor(widget.value)) {
      // Sync the text after the frame so typing a valid hex value never
      // triggers a nested rebuild while the parent is building.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        if (normalizeHexColor(_controller.text) == hexFromColor(widget.value)) return;
        _controller.text = hexFromColor(widget.value);
        setState(() => _error = null);
      });
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _textChanged(String raw) {
    final normalized = normalizeHexColor(raw);
    if (normalized == null) {
      setState(() => _error = "Enter a colour code like #0B3D2E.");
      return;
    }
    setState(() => _error = null);
    widget.onChanged(colorFromHex(normalized, fallback: widget.value));
  }

  Future<void> _openPicker() async {
    final picked = await showDialog<Color>(
      context: context,
      builder: (context) => _ColorPickerDialog(initial: widget.value, title: widget.label),
    );
    if (picked == null || !mounted) return;
    _controller.text = hexFromColor(picked);
    setState(() => _error = null);
    widget.onChanged(picked);
  }

  void _applyPreset(Color color) {
    _controller.text = hexFromColor(color);
    setState(() => _error = null);
    widget.onChanged(color);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(widget.label, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12.5, color: ink)),
        const SizedBox(height: 1),
        Text(widget.caption, style: const TextStyle(color: muted, fontSize: 11, height: 1.35)),
        const SizedBox(height: 7),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Tooltip(
              message: "Pick a colour",
              child: InkWell(
                key: ValueKey("${widget.keyName}-swatch"),
                onTap: _openPicker,
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    color: widget.value,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: line, width: 1.5),
                  ),
                  child: Icon(Icons.palette_outlined, color: readableTextOn(widget.value, preferred: paper), size: 20),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: TextField(
                key: ValueKey("${widget.keyName}-field"),
                controller: _controller,
                onChanged: _textChanged,
                textCapitalization: TextCapitalization.characters,
                decoration: InputDecoration(
                  hintText: "#0B3D2E",
                  errorText: _error,
                  errorMaxLines: 2,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            for (final color in _quickSwatches)
              InkWell(
                key: ValueKey("${widget.keyName}-quick-${hexFromColor(color)}"),
                onTap: () => _applyPreset(color),
                customBorder: const CircleBorder(),
                child: Container(
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(
                    color: color,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: widget.value == color ? ink : line,
                      width: widget.value == color ? 2.5 : 1.5,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

const _quickSwatches = [
  Color(0xFF7E1D2D),
  Color(0xFFA5121F),
  Color(0xFF0B3D2E),
  Color(0xFF1D5A3A),
  Color(0xFF0B1030),
  Color(0xFF5B2E91),
  Color(0xFFD99A1E),
  Color(0xFFD4AF37),
  Color(0xFF241512),
];

class _ColorPickerDialog extends StatefulWidget {
  const _ColorPickerDialog({required this.initial, required this.title});

  final Color initial;
  final String title;

  @override
  State<_ColorPickerDialog> createState() => _ColorPickerDialogState();
}

class _ColorPickerDialogState extends State<_ColorPickerDialog> {
  late HSVColor _hsv = HSVColor.fromColor(widget.initial);

  @override
  Widget build(BuildContext context) {
    final color = _hsv.toColor();
    return AlertDialog(
      title: Text(widget.title),
      content: SizedBox(
        width: double.maxFinite,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                height: 72,
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: line),
                ),
                alignment: Alignment.center,
                child: Text(
                  hexFromColor(color),
                  style: TextStyle(color: readableTextOn(color, preferred: paper), fontWeight: FontWeight.w700, fontSize: 15),
                ),
              ),
              const SizedBox(height: 14),
              _sliderLabel("Colour", "${_hsv.hue.round()}°"),
              Slider(
                value: _hsv.hue.clamp(0, 360).toDouble(),
                min: 0,
                max: 360,
                activeColor: color,
                onChanged: (value) => setState(() => _hsv = _hsv.withHue(value == 360 ? 0 : value)),
              ),
              _sliderLabel("Intensity", "${(_hsv.saturation * 100).round()}%"),
              Slider(
                value: _hsv.saturation,
                activeColor: color,
                onChanged: (value) => setState(() => _hsv = _hsv.withSaturation(value)),
              ),
              _sliderLabel("Brightness", "${(_hsv.value * 100).round()}%"),
              Slider(
                value: _hsv.value,
                activeColor: color,
                onChanged: (value) => setState(() => _hsv = _hsv.withValue(value)),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text("Cancel")),
        FilledButton(
          key: const ValueKey("color-picker-use"),
          onPressed: () => Navigator.pop(context, color),
          child: const Text("Use colour"),
        ),
      ],
    );
  }

  Widget _sliderLabel(String label, String value) => Row(
        children: [
          Text(label, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
          const Spacer(),
          Text(value, style: const TextStyle(fontSize: 12, color: muted)),
        ],
      );
}

class CampaignEditorSheet extends StatefulWidget {
  const CampaignEditorSheet({super.key, this.campaign});

  final Map<String, dynamic>? campaign;

  @override
  State<CampaignEditorSheet> createState() => _CampaignEditorSheetState();
}

class _CampaignEditorSheetState extends State<CampaignEditorSheet> {
  late String? _campaignId = widget.campaign?["id"] as String?;
  late final bool _startedPublished = widget.campaign?["status"] == "published";
  late final TextEditingController _name;
  late final TextEditingController _slug;
  late final TextEditingController _heroTitle;
  late final TextEditingController _heroSubtitle;
  late final TextEditingController _ctaLabel;
  late final TextEditingController _ctaHref;
  late final TextEditingController _imageUrl;
  late final TextEditingController _splashImage;
  late final TextEditingController _discountPercent;
  late String _ctaDestination;
  late DateTime _startsAt;
  late DateTime _endsAt;
  late Color _primary;
  late Color _accent;
  late String _surfaceHex;
  late String _onSurfaceHex;
  late List<Map<String, dynamic>> _sections;

  /// Campaign discount scope: the whole menu, chosen categories or chosen
  /// products. The server never stacks a campaign discount with an offer.
  late String _discountScope;
  late final Set<String> _discountCategoryIds;
  late final Set<String> _discountProductIds;

  /// Campaign-specific app-entry popup. Stored as an `offerPopup` section
  /// alongside the other sections so no API or database migration is needed.
  late bool _offerPopup;
  List<Category> _categories = const [];
  List<Product> _products = const [];
  bool _catalogLoading = false;
  bool _catalogLoaded = false;
  String? _catalogError;
  bool _slugTouched = false;
  bool _saving = false;
  String? _error;

  bool get _editing => _campaignId != null;

  @override
  void initState() {
    super.initState();
    final campaign = widget.campaign ?? const <String, dynamic>{};
    final hero = (campaign["hero"] as Map?)?.cast<String, dynamic>() ?? const <String, dynamic>{};
    final sourceTheme = (campaign["theme"] as Map?)?.cast<String, dynamic>() ?? const <String, dynamic>{};
    _name = TextEditingController(text: campaign["name"] as String? ?? "");
    _slug = TextEditingController(text: campaign["slug"] as String? ?? "");
    _heroTitle = TextEditingController(text: hero["title"] as String? ?? "");
    _heroSubtitle = TextEditingController(text: hero["subtitle"] as String? ?? "");
    _ctaLabel = TextEditingController(text: hero["ctaLabel"] as String? ?? "See the menu");
    _ctaHref = TextEditingController(text: hero["ctaHref"] as String? ?? "/menu");
    _ctaDestination = campaignDestinationChoiceFor(_ctaHref.text);
    _imageUrl = TextEditingController(text: hero["imageUrl"] as String? ?? "");
    _startsAt = DateTime.tryParse(campaign["startsAt"] as String? ?? "")?.toLocal() ?? DateTime.now();
    _endsAt = DateTime.tryParse(campaign["endsAt"] as String? ?? "")?.toLocal() ?? DateTime.now().add(const Duration(days: 30));
    if (!_endsAt.isAfter(_startsAt)) _endsAt = _startsAt.add(const Duration(days: 30));
    final preset = campaignColorPresets.first; // Heritage maroon unless the campaign overrides it.
    _primary = colorFromHex(sourceTheme["primary"] as String? ?? "", fallback: preset.primary);
    _accent = colorFromHex(sourceTheme["accent"] as String? ?? "", fallback: preset.accent);
    _surfaceHex = normalizeHexColor(sourceTheme["surface"] as String? ?? "") ?? "#FBF4E6";
    _onSurfaceHex = normalizeHexColor(sourceTheme["onSurface"] as String? ?? "") ?? "#FFFBF3";
    _sections = [
      for (final section in campaignSectionsFor(campaign)) Map<String, dynamic>.from(section),
    ];
    _offerPopup = _sections.any((section) => section["type"] == "offerPopup");
    final existingSplash = _sections.firstWhere(
      (section) => section["type"] == "splash",
      orElse: () => const <String, dynamic>{},
    );
    _splashImage = TextEditingController(text: (existingSplash["imageUrl"] as String? ?? "").trim());
    final initialPercent = (campaign["discountPercent"] as num?)?.toInt() ?? 0;
    _discountPercent = TextEditingController(text: initialPercent > 0 ? "$initialPercent" : "");
    final categoryIds = ((campaign["discountCategoryIds"] as List?) ?? const []).whereType<String>().toList();
    final productIds = ((campaign["discountProductIds"] as List?) ?? const []).whereType<String>().toList();
    _discountCategoryIds = {...categoryIds};
    _discountProductIds = {...productIds};
    _discountScope = productIds.isNotEmpty
        ? "products"
        : categoryIds.isNotEmpty
            ? "categories"
            : "all";
    _slugTouched = _editing;
    _loadCatalog();
  }

  Future<void> _loadCatalog() async {
    if (_catalogLoading || _catalogLoaded) return;
    _catalogLoading = true;
    try {
      final data = await apiClient.get("/catalog");
      if (!mounted) return;
      setState(() {
        _categories = ((data["categories"] as List?) ?? const [])
            .whereType<Map>()
            .map((row) => Category.fromMap(row.cast<String, dynamic>()))
            .where((category) => category.id.isNotEmpty)
            .toList();
        _products = ((data["products"] as List?) ?? const [])
            .whereType<Map>()
            .map((row) => Product.fromMap(row.cast<String, dynamic>()))
            .where((product) => product.id.isNotEmpty)
            .toList();
        _catalogLoaded = true;
        _catalogError = null;
      });
    } catch (error) {
      if (mounted) setState(() => _catalogError = apiErrorMessage(error));
    } finally {
      _catalogLoading = false;
      if (mounted) setState(() {});
    }
  }

  int? _parsedDiscountPercent() {
    final raw = _discountPercent.text.trim();
    if (raw.isEmpty) return 0;
    final value = int.tryParse(raw);
    if (value == null || value < 0 || value > 100) return null;
    return value;
  }

  @override
  void dispose() {
    for (final controller in [_name, _slug, _heroTitle, _heroSubtitle, _ctaLabel, _ctaHref, _imageUrl, _splashImage, _discountPercent]) {
      controller.dispose();
    }
    super.dispose();
  }

  void _nameChanged(String value) {
    if (_slugTouched) return;
    final slug = campaignSlugFor(value);
    if (_slug.text != slug) _slug.text = slug;
  }

  String? _validate() {
    if (_name.text.trim().isEmpty) return "Enter a campaign name.";
    final slug = _slug.text.trim();
    if (slug.isEmpty) return "Enter a short campaign code.";
    if (!RegExp(r"^[a-z0-9]+(?:-[a-z0-9]+)*$").hasMatch(slug)) {
      return "Use only lowercase letters, numbers and dashes in the campaign code (for example christmas-2026).";
    }
    if (!_endsAt.isAfter(_startsAt)) return "The end date must be after the start date.";
    if (_heroTitle.text.trim().isEmpty) return "Enter a headline for the main banner.";
    if (_ctaLabel.text.trim().isEmpty) return "Enter the text for the button.";
    if (_ctaHref.text.trim().isEmpty) return "Choose where the button goes, or add another link.";
    final percent = _parsedDiscountPercent();
    if (percent == null) return "Enter a whole-number discount between 0 and 100.";
    if (percent > 0 && _discountScope == "categories" && _discountCategoryIds.isEmpty) {
      return "Choose at least one category for the discount, or apply it to the whole menu.";
    }
    if (percent > 0 && _discountScope == "products" && _discountProductIds.isEmpty) {
      return "Choose at least one product for the discount, or apply it to the whole menu.";
    }
    return null;
  }

  Future<void> _pickDate(bool start) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: start ? _startsAt : _endsAt,
      firstDate: DateTime(2024),
      lastDate: DateTime(2100),
      helpText: start ? "Campaign starts" : "Campaign ends",
      // The calendar is a light paper dialog; use the base light theme so its
      // day grid never inherits stray colours.
      builder: (context, child) => Theme(data: appTheme, child: child ?? const SizedBox.shrink()),
    );
    if (picked == null || !mounted) return;
    setState(() {
      if (start) {
        _startsAt = DateTime(picked.year, picked.month, picked.day, _startsAt.hour, _startsAt.minute);
        if (!_endsAt.isAfter(_startsAt)) _endsAt = _startsAt.add(const Duration(days: 1));
      } else {
        _endsAt = DateTime(picked.year, picked.month, picked.day, _endsAt.hour, _endsAt.minute);
        if (!_endsAt.isAfter(_startsAt)) _startsAt = _endsAt.subtract(const Duration(days: 1));
      }
      _error = null;
    });
  }

  Future<void> _pickTime(bool start) async {
    final current = start ? _startsAt : _endsAt;
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(current),
      helpText: start ? "Campaign starts at" : "Campaign ends at",
      builder: (context, child) => Theme(data: appTheme, child: child ?? const SizedBox.shrink()),
    );
    if (picked == null || !mounted) return;
    setState(() {
      final updated = DateTime(current.year, current.month, current.day, picked.hour, picked.minute);
      if (start) {
        _startsAt = updated;
        if (!_endsAt.isAfter(_startsAt)) _endsAt = _startsAt.add(const Duration(days: 1));
      } else {
        _endsAt = updated;
        if (!_endsAt.isAfter(_startsAt)) _startsAt = _endsAt.subtract(const Duration(days: 1));
      }
      _error = null;
    });
  }

  void _moveSection(int index, int delta) {
    final target = index + delta;
    if (target < 0 || target >= _sections.length) return;
    setState(() {
      final section = _sections.removeAt(index);
      _sections.insert(target, section);
    });
  }

  Future<void> _removeSection(int index) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text("Remove this section?"),
        content: const Text("It is removed when you save the campaign."),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text("Keep")),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: brand),
            onPressed: () => Navigator.pop(context, true),
            child: const Text("Remove"),
          ),
        ],
      ),
    );
    if (ok == true && mounted) {
      setState(() {
        final removed = _sections.removeAt(index);
        if (removed["type"] == "splash") _splashImage.clear();
        if (removed["type"] == "offerPopup") _offerPopup = false;
      });
    }
  }

  Future<void> _addSection() async {
    final type = await showDialog<String>(
      context: context,
      builder: (context) => SimpleDialog(
        title: const Text("Add a section"),
        children: [
          for (final entry in const [
            ("textBlock", "Text", "A title and a paragraph"),
            ("banner", "Photo banner", "A photo with an optional link"),
            ("productCarousel", "Product row", "Pick products from the menu"),
            ("offerGrid", "Offers", "Pick running offers"),
            ("splash", "Opening screen", "Full-screen photo when the app opens"),
          ])
            SimpleDialogOption(
              onPressed: () => Navigator.pop(context, entry.$1),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(entry.$2, style: const TextStyle(fontWeight: FontWeight.w600)),
                  const SizedBox(height: 1),
                  Text(entry.$3, style: const TextStyle(fontSize: 11.5, color: muted)),
                ],
              ),
            ),
        ],
      ),
    );
    if (type == null || !mounted) return;
    final draft = await Navigator.of(context).push<Map<String, dynamic>>(
      MaterialPageRoute(
        builder: (_) => CampaignSectionEditorPage(
          type: type,
          initial: type == "splash"
              ? {
                  "type": "splash",
                  if (_splashImage.text.trim().isNotEmpty) "imageUrl": _splashImage.text.trim(),
                }
              : null,
        ),
      ),
    );
    if (draft != null && mounted) {
      setState(() {
        _sections.add(draft);
        if (type == "splash") _splashImage.text = draft["imageUrl"] as String? ?? "";
      });
    }
  }

  Future<void> _editSection(int index) async {
    final current = _sections[index];
    final type = current["type"] as String? ?? "";
    final updated = await Navigator.of(context).push<Map<String, dynamic>>(
      MaterialPageRoute(
        builder: (_) => CampaignSectionEditorPage(type: type, initial: current),
      ),
    );
    if (updated != null && mounted) {
      setState(() {
        _sections[index] = updated;
        if (type == "splash") _splashImage.text = updated["imageUrl"] as String? ?? "";
      });
    }
  }

  Future<void> _save({required bool publish}) async {
    final validation = _validate();
    if (validation != null) {
      setState(() => _error = validation);
      return;
    }
    if (_saving) return;
    if (publish) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text("Publish this campaign?"),
          content: const Text(
            "Customers will see this campaign right away. "
            "Any other live campaign is replaced.",
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text("Cancel")),
            FilledButton(
              key: const ValueKey("campaign-confirm-publish"),
              onPressed: () => Navigator.pop(context, true),
              child: const Text("Publish"),
            ),
          ],
        ),
      );
      if (ok != true || !mounted) return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    // The splash image is edited above the section list; keep the first
    // `splash` section in sync (and create one if the admin uploads artwork
    // for a campaign that has no launch-screen section yet).
    final sections = [for (final section in _sections) Map<String, dynamic>.from(section)];
    final splashArtwork = _splashImage.text.trim();
    final splashIndex = sections.indexWhere((section) => section["type"] == "splash");
    if (splashIndex >= 0) {
      if (splashArtwork.isEmpty) {
        sections[splashIndex].remove("imageUrl");
      } else {
        sections[splashIndex]["imageUrl"] = splashArtwork;
      }
    } else if (splashArtwork.isNotEmpty) {
      sections.add({"type": "splash", "title": "Launch screen", "imageUrl": splashArtwork});
    }
    // Keep the popup marker in sync with the dedicated switch above.
    final popupIndex = sections.indexWhere((section) => section["type"] == "offerPopup");
    if (_offerPopup) {
      if (popupIndex < 0) sections.add({"type": "offerPopup"});
    } else {
      sections.removeWhere((section) => section["type"] == "offerPopup");
    }
    final discountPercent = _parsedDiscountPercent() ?? 0;
    final body = <String, dynamic>{
      "name": _name.text.trim(),
      "slug": _slug.text.trim(),
      "startsAt": _startsAt.toUtc().toIso8601String(),
      "endsAt": _endsAt.toUtc().toIso8601String(),
      "theme": {
        "primary": hexFromColor(_primary),
        "accent": hexFromColor(_accent),
        "surface": _surfaceHex,
        "onSurface": _onSurfaceHex,
      },
      "hero": {
        "title": _heroTitle.text.trim(),
        "subtitle": _heroSubtitle.text.trim(),
        "imageUrl": _imageUrl.text.trim(),
        "ctaLabel": _ctaLabel.text.trim(),
        "ctaHref": _ctaHref.text.trim(),
      },
      "sections": sections,
      "discountPercent": discountPercent,
      "discountProductIds": discountPercent > 0 && _discountScope == "products"
          ? (_discountProductIds.toList()..sort())
          : <String>[],
      "discountCategoryIds": discountPercent > 0 && _discountScope == "categories"
          ? (_discountCategoryIds.toList()..sort())
          : <String>[],
    };
    try {
      String id;
      if (_editing) {
        id = _campaignId!;
        await apiClient.patch("/admin/campaigns/$id", body);
      } else {
        final created = await apiClient.post("/admin/campaigns", {...body, "status": "draft"});
        id = ((created["item"] as Map?)?["id"] as String?) ?? "";
        if (id.isEmpty) {
          // The API returns the created item; if it was not readable, look up
          // the draft by slug so publishing can still finish in one flow.
          final listed = await apiClient.get("/admin/campaigns");
          final campaigns = ((listed["campaigns"] as List?) ?? const []).whereType<Map>();
          for (final row in campaigns) {
            if (row["slug"] == body["slug"]) {
              id = row["id"] as String? ?? "";
              break;
            }
          }
        }
        _campaignId = id.isEmpty ? null : id;
      }
      if (publish) {
        if (id.isEmpty) throw StateError("missing campaign id");
        await apiClient.post("/admin/campaigns/$id/publish", {});
      }
      if (mounted) Navigator.pop(context, publish ? "published" : "saved");
    } catch (error) {
      if (mounted) setState(() => _error = apiErrorMessage(error));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _reset() async {
    final id = _campaignId;
    if (id == null || _saving) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text("Reset this campaign?"),
        content: const Text(
          "The campaign becomes a draft and its discount is removed. If it is live now, customers go back to the shop's normal look and prices.",
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text("Cancel")),
          FilledButton(
            key: const ValueKey("campaign-confirm-reset"),
            onPressed: () => Navigator.pop(context, true),
            child: const Text("Reset"),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await apiClient.post("/admin/campaigns/$id/reset", {});
      if (mounted) Navigator.pop(context, "reset");
    } catch (error) {
      if (mounted) setState(() => _error = apiErrorMessage(error));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final canPublish = !_startedPublished;
    return Padding(
      padding: EdgeInsets.only(bottom: media.viewInsets.bottom),
      child: SizedBox(
        height: (media.size.height - media.viewInsets.bottom) * 0.94,
        child: ClipRRect(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          child: ColoredBox(
            color: cream,
            child: Theme(
              data: _editorTheme(context),
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(18, 12, 8, 8),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _editing ? "Edit campaign" : "New campaign",
                                style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: ink, height: 1.2),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                _startedPublished
                                    ? "Live now. Saving updates what customers see."
                                    : _editing
                                        ? "Only you can see drafts. Publish when it is ready."
                                        : "Nothing is shown to customers until you publish.",
                                style: const TextStyle(color: muted, fontSize: 12, height: 1.3),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: "Close",
                          onPressed: _saving ? null : () => Navigator.pop(context),
                          icon: const Icon(Icons.close_rounded, color: ink),
                        ),
                      ],
                    ),
                  ),
                  const Divider(height: 1, color: line),
                  Expanded(
                    child: ListView(
                      key: const ValueKey("campaign-editor-list"),
                      padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
                      children: [
                        _EditorCard(
                          icon: Icons.storefront_outlined,
                          title: "Campaign details",
                          children: [
                            const _FieldLabel("Campaign name"),
                            const SizedBox(height: 6),
                            TextField(
                              key: const ValueKey("campaign-name"),
                              controller: _name,
                              onChanged: _nameChanged,
                              textCapitalization: TextCapitalization.words,
                              decoration: const InputDecoration(hintText: "Christmas at the counter"),
                            ),
                            const SizedBox(height: 12),
                            const _FieldLabel("Campaign code"),
                            const SizedBox(height: 6),
                            TextField(
                              key: const ValueKey("campaign-slug"),
                              controller: _slug,
                              onChanged: (_) => _slugTouched = true,
                              decoration: const InputDecoration(
                                hintText: "christmas-2026",
                                helperText: "Used in web links. Lowercase letters, numbers and dashes only.",
                              ),
                            ),
                            const SizedBox(height: 14),
                            const _FieldLabel("Starts"),
                            const SizedBox(height: 6),
                            Row(
                              children: [
                                Expanded(
                                  child: _PickerField(
                                    key: const ValueKey("campaign-start-date"),
                                    value: adminDateLabel(_startsAt.toIso8601String()),
                                    icon: Icons.calendar_today_outlined,
                                    onTap: () => _pickDate(true),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                SizedBox(
                                  width: 124,
                                  child: _PickerField(
                                    key: const ValueKey("campaign-start-time"),
                                    value: DateFormat.jm().format(_startsAt),
                                    icon: Icons.schedule_rounded,
                                    onTap: () => _pickTime(true),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            const _FieldLabel("Ends"),
                            const SizedBox(height: 6),
                            Row(
                              children: [
                                Expanded(
                                  child: _PickerField(
                                    key: const ValueKey("campaign-end-date"),
                                    value: adminDateLabel(_endsAt.toIso8601String()),
                                    icon: Icons.event_rounded,
                                    onTap: () => _pickDate(false),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                SizedBox(
                                  width: 124,
                                  child: _PickerField(
                                    key: const ValueKey("campaign-end-time"),
                                    value: DateFormat.jm().format(_endsAt),
                                    icon: Icons.schedule_rounded,
                                    onTap: () => _pickTime(false),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        _EditorCard(
                          icon: Icons.campaign_outlined,
                          title: "Main banner",
                          subtitle: "The top card customers see on the home screen.",
                          children: [
                            const _FieldLabel("Headline"),
                            const SizedBox(height: 6),
                            TextField(
                              key: const ValueKey("campaign-hero-title"),
                              controller: _heroTitle,
                              textCapitalization: TextCapitalization.sentences,
                              maxLines: 2,
                              minLines: 1,
                              decoration: const InputDecoration(hintText: "Christmas at the counter"),
                            ),
                            const SizedBox(height: 12),
                            const _FieldLabel("Short message"),
                            const SizedBox(height: 6),
                            TextField(
                              key: const ValueKey("campaign-hero-subtitle"),
                              controller: _heroSubtitle,
                              textCapitalization: TextCapitalization.sentences,
                              maxLines: 2,
                              minLines: 1,
                              decoration: const InputDecoration(hintText: "One or two lines under the headline"),
                            ),
                            const SizedBox(height: 12),
                            const _FieldLabel("Button text"),
                            const SizedBox(height: 6),
                            TextField(
                              key: const ValueKey("campaign-cta-label"),
                              controller: _ctaLabel,
                              textCapitalization: TextCapitalization.sentences,
                              decoration: const InputDecoration(hintText: "See the menu"),
                            ),
                            const SizedBox(height: 12),
                            const _FieldLabel("Where the button goes"),
                            const SizedBox(height: 6),
                            DropdownButtonFormField<String>(
                              key: const ValueKey("campaign-cta-destination"),
                              initialValue: _ctaDestination,
                              isExpanded: true,
                              style: const TextStyle(fontSize: 14, color: ink),
                              icon: const Icon(Icons.expand_more_rounded, color: muted),
                              decoration: const InputDecoration(contentPadding: EdgeInsets.symmetric(horizontal: 13, vertical: 4)),
                              items: [
                                for (final destination in campaignDestinations)
                                  DropdownMenuItem(value: destination.$1, child: Text(destination.$2)),
                                const DropdownMenuItem(value: campaignCustomDestination, child: Text("Another link")),
                              ],
                              onChanged: (value) {
                                if (value == null) return;
                                final wasCustom = _ctaDestination == campaignCustomDestination;
                                setState(() {
                                  _ctaDestination = value;
                                  if (value == campaignCustomDestination) {
                                    if (!wasCustom) _ctaHref.text = "";
                                  } else {
                                    _ctaHref.text = value;
                                  }
                                  _error = null;
                                });
                              },
                            ),
                            if (_ctaDestination == campaignCustomDestination) ...[
                              const SizedBox(height: 10),
                              const _FieldLabel("Link"),
                              const SizedBox(height: 6),
                              TextField(
                                key: const ValueKey("campaign-cta-href"),
                                controller: _ctaHref,
                                decoration: const InputDecoration(
                                  hintText: "/menu",
                                  helperText: "Paste the page path or web address.",
                                ),
                              ),
                            ],
                            const SizedBox(height: 14),
                            CampaignImageField(
                              label: "Banner photo",
                              controller: _imageUrl,
                              keyName: "campaign-hero-image",
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        _buildDiscountCard(),
                        const SizedBox(height: 12),
                        ValueListenableBuilder<TextEditingValue>(
                          valueListenable: _slug,
                          builder: (context, value, _) {
                            final design = splashDesignForSlug(value.text);
                            final label = design.label.isEmpty ? design.id : design.label;
                            return _EditorCard(
                              icon: Icons.phone_android_rounded,
                              title: "Opening screen",
                              subtitle: "Full-screen picture customers see when the app opens.",
                              children: [
                                CampaignImageField(
                                  label: "Opening screen photo",
                                  controller: _splashImage,
                                  keyName: "campaign-splash-image",
                                  tall: true,
                                  fallbackAsset: design.asset,
                                ),
                                const SizedBox(height: 10),
                                Text(
                                  "No photo? Customers will see the built-in “$label” screen. It also decides the Enter Shop button style and snow effect.",
                                  style: const TextStyle(color: muted, fontSize: 11.5, height: 1.4),
                                ),
                              ],
                            );
                          },
                        ),
                        const SizedBox(height: 12),
                        _buildOfferPopupCard(),
                        const SizedBox(height: 12),
                        _EditorCard(
                          icon: Icons.palette_outlined,
                          title: "Colours",
                          subtitle: "Recolours buttons, the top bar and highlights. Page backgrounds stay cream.",
                          children: [
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                for (final preset in campaignColorPresets)
                                  ChoiceChip(
                                    key: ValueKey("campaign-preset-${preset.name}"),
                                    label: Text(preset.name),
                                    selected: _primary == preset.primary && _accent == preset.accent,
                                    showCheckmark: false,
                                    visualDensity: VisualDensity.compact,
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                                    labelPadding: const EdgeInsets.symmetric(horizontal: 2),
                                    onSelected: (_) => setState(() {
                                      _primary = preset.primary;
                                      _accent = preset.accent;
                                    }),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            Container(
                              key: const ValueKey("campaign-preview-chrome"),
                              width: double.infinity,
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                              decoration: BoxDecoration(color: _primary, borderRadius: BorderRadius.circular(12)),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      "Preview",
                                      style: TextStyle(
                                        color: readableTextOn(_primary, preferred: paper),
                                        fontWeight: FontWeight.w600,
                                        fontSize: 13,
                                      ),
                                    ),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                    decoration: BoxDecoration(color: _accent, borderRadius: BorderRadius.circular(999)),
                                    child: Text(
                                      "Highlight",
                                      style: TextStyle(
                                        color: readableTextOn(_accent, preferred: paper),
                                        fontWeight: FontWeight.w700,
                                        fontSize: 10.5,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 14),
                            _CampaignColorField(
                              label: "Main colour",
                              caption: "Buttons, top bar and banner. Tap the square to pick.",
                              value: _primary,
                              keyName: "campaign-primary",
                              onChanged: (color) => setState(() => _primary = color),
                            ),
                            const SizedBox(height: 14),
                            _CampaignColorField(
                              label: "Highlight colour",
                              caption: "Badges and small highlights. Tap the square to pick.",
                              value: _accent,
                              keyName: "campaign-accent",
                              onChanged: (color) => setState(() => _accent = color),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        _EditorCard(
                          icon: Icons.view_list_outlined,
                          title: "Extra sections",
                          trailing: TextButton.icon(
                            key: const ValueKey("campaign-add-section"),
                            onPressed: _addSection,
                            style: TextButton.styleFrom(
                              foregroundColor: Theme.of(context).colorScheme.primary,
                              backgroundColor: Theme.of(context).colorScheme.primary.withValues(alpha: 0.10),
                              minimumSize: const Size(0, 34),
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              visualDensity: VisualDensity.compact,
                              shape: const StadiumBorder(),
                              textStyle: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                            ),
                            icon: const Icon(Icons.add_rounded, size: 17),
                            label: const Text("Add"),
                          ),
                          children: [
                            if (_sections.isEmpty)
                              Container(
                                padding: const EdgeInsets.all(13),
                                decoration: BoxDecoration(color: cream, borderRadius: BorderRadius.circular(12), border: Border.all(color: line)),
                                child: const Row(
                                  children: [
                                    Icon(Icons.layers_outlined, size: 18, color: muted),
                                    SizedBox(width: 10),
                                    Expanded(
                                      child: Text(
                                        "Nothing extra yet. Add text, a photo banner, products, offers or an opening screen.",
                                        style: TextStyle(color: muted, fontSize: 11.5, height: 1.4),
                                      ),
                                    ),
                                  ],
                                ),
                              )
                            else ...[
                              for (var index = 0; index < _sections.length; index++) _sectionRow(index),
                              const SizedBox(height: 2),
                              const Text(
                                "Tap a section to edit it. Use the arrows to reorder; changes apply when you save.",
                                style: TextStyle(color: muted, fontSize: 10.5, height: 1.4),
                              ),
                            ],
                          ],
                        ),
                      ],
                    ),
                  ),
                  _buildActionBar(canPublish),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildOfferPopupCard() {
    return _EditorCard(
      icon: Icons.picture_in_picture_outlined,
      title: "Offer popup",
      subtitle: "A campaign popup shown when customers open the app.",
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    "Show campaign popup",
                    style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14, color: ink),
                  ),
                  SizedBox(height: 3),
                  Text(
                    "Uses the main banner headline, message, button and photo above. The popup appears once per app open; after 3 views customers can choose Don't show again.",
                    style: TextStyle(fontSize: 11.5, color: muted, height: 1.4),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Switch.adaptive(
              key: const ValueKey("campaign-offer-popup-toggle"),
              value: _offerPopup,
              onChanged: (value) => setState(() {
                _offerPopup = value;
                _sections.removeWhere((section) => section["type"] == "offerPopup");
                if (value) _sections.add({"type": "offerPopup"});
                _error = null;
              }),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildDiscountCard() {
    final percent = _parsedDiscountPercent() ?? 0;
    final showScope = percent > 0;
    return _EditorCard(
      icon: Icons.local_offer_outlined,
      title: "Campaign discount",
      subtitle: "Lowers menu prices automatically while the campaign is live.",
      children: [
        const _FieldLabel("Percent off"),
        const SizedBox(height: 6),
        TextField(
          key: const ValueKey("campaign-discount-percent"),
          controller: _discountPercent,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(
            hintText: "0",
            suffixText: "%",
            helperText: "Whole number from 1 to 100. Leave 0 for a theme-only campaign.",
          ),
          onChanged: (_) => setState(() {}),
        ),
        if (showScope) ...[
          const SizedBox(height: 12),
          const _FieldLabel("Applies to"),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _discountScopeChip("all", "Whole menu"),
              _discountScopeChip("categories", "Selected categories"),
              _discountScopeChip("products", "Selected products"),
            ],
          ),
          const SizedBox(height: 10),
          if (_discountScope == "categories") _buildCategoryChoices(),
          if (_discountScope == "products") _buildProductChoices(),
          const SizedBox(height: 8),
          const Text(
            "Offers and campaign discounts never stack: customers pay the lower of the two prices. Orders use the server price.",
            style: TextStyle(color: muted, fontSize: 11, height: 1.4),
          ),
        ],
      ],
    );
  }

  Widget _discountScopeChip(String key, String label) {
    return ChoiceChip(
      key: ValueKey("campaign-discount-scope-$key"),
      label: Text(label),
      selected: _discountScope == key,
      showCheckmark: false,
      visualDensity: VisualDensity.compact,
      onSelected: (_) => setState(() => _discountScope = key),
    );
  }

  Widget _buildCategoryChoices() {
    if (_catalogLoading && !_catalogLoaded) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 8),
        child: Row(children: [SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)), SizedBox(width: 10), Text("Loading the menu…", style: TextStyle(color: muted, fontSize: 12))]),
      );
    }
    if (_catalogError != null && !_catalogLoaded) {
      return Row(
        children: [
          Expanded(child: Text("Could not load categories. ${_catalogError!}", style: const TextStyle(color: brand, fontSize: 11.5))),
          TextButton(onPressed: () { setState(() => _catalogError = null); _loadCatalog(); }, child: const Text("Try again")),
        ],
      );
    }
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final category in _categories)
          FilterChip(
            key: ValueKey("campaign-discount-category-${category.id}"),
            label: Text(category.name),
            selected: _discountCategoryIds.contains(category.id),
            onSelected: (selected) => setState(() {
              if (selected) {
                _discountCategoryIds.add(category.id);
              } else {
                _discountCategoryIds.remove(category.id);
              }
            }),
          ),
      ],
    );
  }

  Widget _buildProductChoices() {
    if (_catalogLoading && !_catalogLoaded) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 8),
        child: Row(children: [SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)), SizedBox(width: 10), Text("Loading the menu…", style: TextStyle(color: muted, fontSize: 12))]),
      );
    }
    if (_catalogError != null && !_catalogLoaded) {
      return Row(
        children: [
          Expanded(child: Text("Could not load products. ${_catalogError!}", style: const TextStyle(color: brand, fontSize: 11.5))),
          TextButton(onPressed: () { setState(() => _catalogError = null); _loadCatalog(); }, child: const Text("Try again")),
        ],
      );
    }
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final product in _products)
          FilterChip(
            key: ValueKey("campaign-discount-product-${product.id}"),
            label: Text(product.name),
            selected: _discountProductIds.contains(product.id),
            onSelected: (selected) => setState(() {
              if (selected) {
                _discountProductIds.add(product.id);
              } else {
                _discountProductIds.remove(product.id);
              }
            }),
          ),
      ],
    );
  }

  Widget _buildActionBar(bool canPublish) {
    final primary = Theme.of(context).colorScheme.primary;
    return Container(
      decoration: const BoxDecoration(
        color: paper,
        border: Border(top: BorderSide(color: line)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_error != null) ...[
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(color: brand.withValues(alpha: 0.10), borderRadius: BorderRadius.circular(12)),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Padding(
                        padding: EdgeInsets.only(top: 1),
                        child: Icon(Icons.error_outline_rounded, size: 16, color: brand),
                      ),
                      const SizedBox(width: 8),
                      Expanded(child: Text(_error!, style: const TextStyle(color: brand, fontSize: 12.5, height: 1.4))),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
              ],
              if (canPublish)
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        key: const ValueKey("campaign-save"),
                        style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(50), backgroundColor: paper),
                        onPressed: _saving ? null : () => _save(publish: false),
                        child: _saving
                            ? SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: primary))
                            : const Text("Save draft"),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: FilledButton(
                        key: const ValueKey("campaign-save-publish"),
                        style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(50)),
                        onPressed: _saving ? null : () => _save(publish: true),
                        child: _saving
                            ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: paper))
                            : const Text("Save & publish"),
                      ),
                    ),
                  ],
                )
              else
                FilledButton(
                  key: const ValueKey("campaign-save"),
                  style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(50)),
                  onPressed: _saving ? null : () => _save(publish: false),
                  child: _saving
                      ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: paper))
                      : const Text("Save changes"),
                ),
              if (_editing) ...[
                const SizedBox(height: 4),
                TextButton(
                  key: const ValueKey("campaign-reset"),
                  onPressed: _saving ? null : _reset,
                  style: TextButton.styleFrom(foregroundColor: brand, minimumSize: const Size.fromHeight(40)),
                  child: const Text("Reset campaign to draft with no discount"),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _sectionRow(int index) {
    final section = _sections[index];
    final type = section["type"] as String? ?? "";
    final title = (section["title"] as String? ?? "").trim();
    final primary = Theme.of(context).colorScheme.primary;
    return Container(
      key: ValueKey("campaign-section-row-$index"),
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(color: cream, borderRadius: BorderRadius.circular(12), border: Border.all(color: line)),
      child: Row(
        children: [
          Expanded(
            child: InkWell(
              key: ValueKey("campaign-section-edit-$index"),
              onTap: () => _editSection(index),
              borderRadius: BorderRadius.circular(12),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(9, 8, 2, 8),
                child: Row(
                  children: [
                    Container(
                      width: 30,
                      height: 30,
                      decoration: BoxDecoration(color: primary.withValues(alpha: 0.10), borderRadius: BorderRadius.circular(9)),
                      alignment: Alignment.center,
                      child: Icon(_sectionIcon(type), size: 16, color: primary),
                    ),
                    const SizedBox(width: 9),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title.isEmpty ? campaignSectionLabel(type) : title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12.5, color: ink),
                          ),
                          const SizedBox(height: 1),
                          Text(campaignSectionLabel(type), style: const TextStyle(color: muted, fontSize: 10.5)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          IconButton(
            key: ValueKey("campaign-section-up-$index"),
            tooltip: "Move section up",
            onPressed: index == 0 ? null : () => _moveSection(index, -1),
            style: IconButton.styleFrom(
              minimumSize: const Size(34, 38),
              maximumSize: const Size(34, 38),
              padding: EdgeInsets.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              foregroundColor: ink,
              disabledForegroundColor: muted.withValues(alpha: 0.3),
            ),
            icon: const Icon(Icons.keyboard_arrow_up_rounded, size: 21),
          ),
          IconButton(
            key: ValueKey("campaign-section-down-$index"),
            tooltip: "Move section down",
            onPressed: index == _sections.length - 1 ? null : () => _moveSection(index, 1),
            style: IconButton.styleFrom(
              minimumSize: const Size(34, 38),
              maximumSize: const Size(34, 38),
              padding: EdgeInsets.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              foregroundColor: ink,
              disabledForegroundColor: muted.withValues(alpha: 0.3),
            ),
            icon: const Icon(Icons.keyboard_arrow_down_rounded, size: 21),
          ),
          IconButton(
            key: ValueKey("campaign-section-remove-$index"),
            tooltip: "Remove section",
            onPressed: () => _removeSection(index),
            style: IconButton.styleFrom(
              minimumSize: const Size(34, 38),
              maximumSize: const Size(34, 38),
              padding: EdgeInsets.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              foregroundColor: brand,
            ),
            icon: const Icon(Icons.delete_outline_rounded, size: 18),
          ),
          const SizedBox(width: 2),
        ],
      ),
    );
  }
}

IconData _sectionIcon(String? type) => switch (type) {
      "productCarousel" => Icons.view_carousel_outlined,
      "offerGrid" => Icons.local_offer_outlined,
      "textBlock" => Icons.notes_rounded,
      "banner" => Icons.image_outlined,
      "splash" => Icons.auto_awesome_outlined,
      _ => Icons.widgets_outlined,
    };

ThemeData _editorTheme(BuildContext context) {
  final base = Theme.of(context);
  final primary = base.colorScheme.primary;
  OutlineInputBorder outline(Color color, [double width = 1]) => OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: color, width: width),
      );
  return base.copyWith(
    inputDecorationTheme: base.inputDecorationTheme.copyWith(
      filled: true,
      fillColor: cream,
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 13, vertical: 13),
      hintStyle: TextStyle(color: muted.withValues(alpha: 0.75), fontSize: 13.5),
      helperStyle: const TextStyle(color: muted, fontSize: 11, height: 1.35),
      errorStyle: const TextStyle(color: brand, fontSize: 11.5, height: 1.35),
      border: outline(line),
      enabledBorder: outline(line),
      focusedBorder: outline(primary, 1.5),
      errorBorder: outline(brand),
      focusedErrorBorder: outline(brand, 1.5),
    ),
  );
}

class _EditorCard extends StatelessWidget {
  const _EditorCard({
    required this.icon,
    required this.title,
    this.subtitle,
    this.trailing,
    required this.children,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 15),
      decoration: BoxDecoration(
        color: paper,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: primary.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(11),
                ),
                alignment: Alignment.center,
                child: Icon(icon, size: 18, color: primary),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15, color: ink, height: 1.2)),
                    if (subtitle != null) ...[
                      const SizedBox(height: 2),
                      Text(subtitle!, style: const TextStyle(color: muted, fontSize: 11.5, height: 1.35)),
                    ],
                  ],
                ),
              ),
              if (trailing != null) ...[
                const SizedBox(width: 8),
                trailing!,
              ],
            ],
          ),
          const SizedBox(height: 13),
          ...children,
        ],
      ),
    );
  }
}

class _FieldLabel extends StatelessWidget {
  const _FieldLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(text, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12.5, color: ink));
  }
}

class _PickerField extends StatelessWidget {
  const _PickerField({super.key, required this.value, required this.icon, required this.onTap});

  final String value;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    return Material(
      color: cream,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: const BorderSide(color: line)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          height: 46,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Row(
              children: [
                Icon(icon, size: 16, color: primary),
                const SizedBox(width: 7),
                Expanded(
                  child: Text(
                    value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: ink, fontSize: 13, fontWeight: FontWeight.w600),
                  ),
                ),
                const Icon(Icons.expand_more_rounded, color: muted, size: 17),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Full-page editor for one campaign section. Supports every section type the
/// customer app renders and preserves unknown extra fields on existing rows.
class CampaignSectionEditorPage extends StatefulWidget {
  const CampaignSectionEditorPage({super.key, required this.type, this.initial});

  final String type;
  final Map<String, dynamic>? initial;

  @override
  State<CampaignSectionEditorPage> createState() => _CampaignSectionEditorPageState();
}

class _CampaignSectionEditorPageState extends State<CampaignSectionEditorPage> {
  late final Map<String, dynamic> _initial = Map<String, dynamic>.from(widget.initial ?? const {});
  late final TextEditingController _title;
  late final TextEditingController _body;
  late final TextEditingController _href;
  late final TextEditingController _image;
  late String _hrefDestination;
  late List<String> _productIds;
  late List<String> _offerIds;
  List<Product> _products = const [];
  List<Offer> _offers = const [];
  bool _loadingChoices = false;
  String? _choicesError;
  String? _error;

  bool get _isText => widget.type == "textBlock";
  bool get _isBanner => widget.type == "banner";
  bool get _isProducts => widget.type == "productCarousel";
  bool get _isOffers => widget.type == "offerGrid";
  bool get _isSplash => widget.type == "splash";

  @override
  void initState() {
    super.initState();
    _title = TextEditingController(text: _initial["title"] as String? ?? "");
    _body = TextEditingController(text: _initial["body"] as String? ?? "");
    _href = TextEditingController(text: _initial["href"] as String? ?? "");
    _hrefDestination = campaignDestinationChoiceFor(_href.text, allowNone: true);
    _image = TextEditingController(text: _initial["imageUrl"] as String? ?? "");
    _productIds = ((_initial["productIds"] as List?) ?? const []).whereType<String>().toList();
    _offerIds = ((_initial["offerIds"] as List?) ?? const []).whereType<String>().toList();
    if (_isProducts || _isOffers) _loadChoices();
  }

  @override
  void dispose() {
    for (final controller in [_title, _body, _href, _image]) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _loadChoices() async {
    setState(() {
      _loadingChoices = true;
      _choicesError = null;
    });
    try {
      if (_isProducts) {
        final menu = await contentRepository.menu();
        if (!mounted) return;
        setState(() => _products = menu.products);
      } else {
        final offers = await contentRepository.offers();
        if (!mounted) return;
        setState(() => _offers = offers);
      }
    } catch (error) {
      if (mounted) setState(() => _choicesError = apiErrorMessage(error));
    } finally {
      if (mounted) setState(() => _loadingChoices = false);
    }
  }

  void _toggleProduct(String id) {
    setState(() {
      if (_productIds.contains(id)) {
        _productIds.remove(id);
      } else {
        _productIds.add(id);
      }
      _error = null;
    });
  }

  void _toggleOffer(String id) {
    setState(() {
      if (_offerIds.contains(id)) {
        _offerIds.remove(id);
      } else {
        _offerIds.add(id);
      }
      _error = null;
    });
  }

  void _submit() {
    final title = _title.text.trim();
    if ((_isText || _isBanner) && title.isEmpty) {
      setState(() => _error = "Enter a section title.");
      return;
    }
    if (_isProducts && _productIds.isEmpty) {
      setState(() => _error = "Choose at least one product.");
      return;
    }
    if (_isOffers && _offerIds.isEmpty) {
      setState(() => _error = "Choose at least one offer.");
      return;
    }
    final result = Map<String, dynamic>.from(_initial);
    result["type"] = widget.type;
    result["title"] = title;
    if (_isText) {
      result["body"] = _body.text.trim();
    } else if (_isBanner) {
      result["imageUrl"] = _image.text.trim();
      result["href"] = _href.text.trim();
      if ((result["href"] as String).isEmpty) result.remove("href");
    } else if (_isProducts) {
      result["productIds"] = _productIds;
    } else if (_isOffers) {
      result["offerIds"] = _offerIds;
    } else if (_isSplash) {
      final imageUrl = _image.text.trim();
      if (imageUrl.isEmpty) {
        result.remove("imageUrl");
      } else {
        result["imageUrl"] = imageUrl;
      }
      if (title.isEmpty) result.remove("title");
    }
    Navigator.pop(context, result);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: ShopTopBar(
        title: "Edit ${campaignSectionLabel(widget.type).toLowerCase()}",
        subtitle: "ADMIN CONSOLE",
        accentSubtitle: true,
      ),
      body: SafeArea(
        child: Theme(
          data: _editorTheme(context),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
            children: [
              Container(
                padding: const EdgeInsets.fromLTRB(14, 14, 14, 15),
                decoration: BoxDecoration(color: paper, borderRadius: BorderRadius.circular(20), border: Border.all(color: line)),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const _FieldLabel("Title"),
                    const SizedBox(height: 6),
                    TextField(
                      key: const ValueKey("section-title"),
                      controller: _title,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: InputDecoration(
                        hintText: _isProducts || _isOffers || _isSplash ? "Optional name for your list" : "e.g. Warm from the oven",
                        helperText: _isProducts || _isOffers || _isSplash ? "Optional. Helps you spot this section in the list." : null,
                      ),
                    ),
                    if (_isText) ...[
                      const SizedBox(height: 12),
                      const _FieldLabel("Paragraph"),
                      const SizedBox(height: 6),
                      TextField(
                        key: const ValueKey("section-body"),
                        controller: _body,
                        maxLines: 5,
                        minLines: 3,
                        textCapitalization: TextCapitalization.sentences,
                        decoration: const InputDecoration(hintText: "Write the message customers will read."),
                      ),
                    ] else if (_isBanner) ...[
                      const SizedBox(height: 14),
                      CampaignImageField(
                        label: "Banner photo",
                        controller: _image,
                        keyName: "section-image",
                      ),
                      const SizedBox(height: 14),
                      const _FieldLabel("Where the banner goes"),
                      const SizedBox(height: 6),
                      DropdownButtonFormField<String>(
                        key: const ValueKey("section-href-destination"),
                        initialValue: _hrefDestination,
                        isExpanded: true,
                        style: const TextStyle(fontSize: 14, color: ink),
                        icon: const Icon(Icons.expand_more_rounded, color: muted),
                        decoration: const InputDecoration(contentPadding: EdgeInsets.symmetric(horizontal: 13, vertical: 4)),
                        items: [
                          const DropdownMenuItem(value: "", child: Text("No link")),
                          for (final destination in campaignDestinations)
                            DropdownMenuItem(value: destination.$1, child: Text(destination.$2)),
                          const DropdownMenuItem(value: campaignCustomDestination, child: Text("Another link")),
                        ],
                        onChanged: (value) {
                          if (value == null) return;
                          final wasCustom = _hrefDestination == campaignCustomDestination;
                          setState(() {
                            _hrefDestination = value;
                            if (value == campaignCustomDestination) {
                              if (!wasCustom) _href.text = "";
                            } else {
                              _href.text = value;
                            }
                            _error = null;
                          });
                        },
                      ),
                      if (_hrefDestination == campaignCustomDestination) ...[
                        const SizedBox(height: 12),
                        const _FieldLabel("Link"),
                        const SizedBox(height: 6),
                        TextField(
                          key: const ValueKey("section-href"),
                          controller: _href,
                          decoration: const InputDecoration(
                            hintText: "/menu",
                            helperText: "Paste the page path or web address.",
                          ),
                        ),
                      ],
                    ] else if (_isProducts) ...[
                      const SizedBox(height: 14),
                      const _FieldLabel("Choose products to show"),
                      const SizedBox(height: 8),
                      if (_loadingChoices)
                        const Center(child: Padding(padding: EdgeInsets.all(20), child: CircularProgressIndicator()))
                      else if (_choicesError != null)
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(_choicesError!, style: const TextStyle(color: brand, fontSize: 12)),
                            const SizedBox(height: 8),
                            OutlinedButton(onPressed: _loadChoices, child: const Text("Try again")),
                          ],
                        )
                      else
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final product in _products)
                              FilterChip(
                                key: ValueKey("section-product-${product.id}"),
                                label: Text(product.name),
                                selected: _productIds.contains(product.id),
                                visualDensity: VisualDensity.compact,
                                onSelected: (_) => _toggleProduct(product.id),
                              ),
                          ],
                        ),
                      if (_productIds.isNotEmpty) ...[
                        const SizedBox(height: 10),
                        Text("${_productIds.length} selected, in the order chosen.", style: const TextStyle(color: muted, fontSize: 11)),
                      ],
                    ] else if (_isOffers) ...[
                      const SizedBox(height: 14),
                      const _FieldLabel("Choose offers to show"),
                      const SizedBox(height: 8),
                      if (_loadingChoices)
                        const Center(child: Padding(padding: EdgeInsets.all(20), child: CircularProgressIndicator()))
                      else if (_choicesError != null)
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(_choicesError!, style: const TextStyle(color: brand, fontSize: 12)),
                            const SizedBox(height: 8),
                            OutlinedButton(onPressed: _loadChoices, child: const Text("Try again")),
                          ],
                        )
                      else
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final offer in _offers)
                              FilterChip(
                                key: ValueKey("section-offer-${offer.id}"),
                                label: Text(offer.title),
                                selected: _offerIds.contains(offer.id),
                                visualDensity: VisualDensity.compact,
                                onSelected: (_) => _toggleOffer(offer.id),
                              ),
                          ],
                        ),
                      if (_offerIds.isNotEmpty) ...[
                        const SizedBox(height: 10),
                        Text("${_offerIds.length} selected.", style: const TextStyle(color: muted, fontSize: 11)),
                      ],
                    ] else if (_isSplash) ...[
                      const SizedBox(height: 14),
                      CampaignImageField(
                        label: "Opening screen photo",
                        controller: _image,
                        keyName: "section-splash-image",
                        tall: true,
                      ),
                      const SizedBox(height: 10),
                      const Text(
                        "Shown full-screen when the app opens. Leave it empty to use the built-in picture for this campaign code (for example, a code containing “christmas”).",
                        style: TextStyle(color: muted, fontSize: 11.5, height: 1.4),
                      ),
                    ] else
                      const Padding(
                        padding: EdgeInsets.only(top: 12),
                        child: Text(
                          "This kind of section can't be edited in full here. You can still rename, move or remove it; its other details are kept.",
                          style: TextStyle(color: muted, fontSize: 12, height: 1.45),
                        ),
                      ),
                    if (_error != null) ...[
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                        decoration: BoxDecoration(color: brand.withValues(alpha: 0.10), borderRadius: BorderRadius.circular(10)),
                        child: Text(_error!, style: const TextStyle(color: brand, fontSize: 12.5, height: 1.4)),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(color: paper, border: Border(top: BorderSide(color: line))),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
            child: FilledButton(
              key: const ValueKey("section-save"),
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(50)),
              onPressed: _submit,
              child: const Text("Save section"),
            ),
          ),
        ),
      ),
    );
  }
}
