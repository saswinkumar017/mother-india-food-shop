import "package:flutter/material.dart";
import "package:shared_preferences/shared_preferences.dart";

import "../../core/images.dart";
import "../../core/models.dart";
import "../../core/theme.dart";

/// Number of times a campaign popup is shown before the "Don't show again"
/// action is added.
const campaignPopupDontShowAgainAfter = 3;

const _shownPrefix = "campaign_popup.shown.";
const _dismissedPrefix = "campaign_popup.dismissed.";

String _shownKey(String campaignId) => "$_shownPrefix$campaignId";
String _dismissedKey(String campaignId) => "$_dismissedPrefix$campaignId";

/// Records one display of a campaign popup and says whether it should be shown
/// and whether the customer has now seen it enough to opt out.
Future<({bool show, bool showDontShowAgain})> claimCampaignPopupView(String campaignId) async {
  final prefs = await SharedPreferences.getInstance();
  if (prefs.getBool(_dismissedKey(campaignId)) == true) {
    return (show: false, showDontShowAgain: false);
  }
  final shownBefore = prefs.getInt(_shownKey(campaignId)) ?? 0;
  await prefs.setInt(_shownKey(campaignId), shownBefore + 1);
  return (show: true, showDontShowAgain: shownBefore >= campaignPopupDontShowAgainAfter);
}

/// Never shows this campaign's popup again on this device.
Future<void> dismissCampaignPopupForever(String campaignId) async {
  final prefs = await SharedPreferences.getInstance();
  await prefs.setBool(_dismissedKey(campaignId), true);
}

enum CampaignPopupResult { open, dontShowAgain }

/// Campaign popup shown once per app entry until the visitor chooses
/// "Don't show again". Uses the campaign's hero content so the admin edits it
/// once in the campaign editor.
class CampaignPopupDialog extends StatelessWidget {
  const CampaignPopupDialog({
    super.key,
    required this.campaign,
    required this.showDontShowAgain,
    required this.hasAction,
  });

  final Campaign campaign;
  final bool showDontShowAgain;
  final bool hasAction;

  @override
  Widget build(BuildContext context) {
    final c = context.shop;
    final scheme = Theme.of(context).colorScheme;
    final hero = campaign.hero;
    final title = hero.title.trim().isEmpty ? campaign.name : hero.title.trim();
    final subtitle = hero.subtitle.trim();
    final image = hero.imageUrl.trim();
    final ctaLabel = hero.ctaLabel.trim();
    final discount = campaign.discountPercent.clamp(0, 100);
    final badgeColor = scheme.secondary;
    final badgeText = readableTextOn(badgeColor, preferred: scheme.primary);

    Widget closeButton(Color background, Color foreground) => Material(
          color: background,
          shape: const CircleBorder(),
          clipBehavior: Clip.antiAlias,
          child: IconButton(
            key: const Key("campaign-popup-close"),
            tooltip: "Close",
            onPressed: () => Navigator.of(context).pop(),
            icon: Icon(Icons.close_rounded, color: foreground, size: 21),
          ),
        );

    Widget discountBadge() => Container(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
          decoration: BoxDecoration(
            color: badgeColor,
            borderRadius: BorderRadius.circular(999),
          ),
          child: Text(
            "$discount% OFF",
            style: TextStyle(
              color: badgeText,
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.3,
            ),
          ),
        );

    return Dialog(
      key: const Key("campaign-popup-dialog"),
      backgroundColor: c.card,
      surfaceTintColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 22, vertical: 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      clipBehavior: Clip.antiAlias,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (image.isNotEmpty)
                SizedBox(
                  height: 190,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      CounterImage(path: image, radius: 0),
                      Positioned(
                        top: 8,
                        right: 8,
                        child: closeButton(Colors.black.withValues(alpha: 0.42), Colors.white),
                      ),
                      if (discount > 0)
                        Positioned(left: 16, bottom: 14, child: discountBadge()),
                    ],
                  ),
                )
              else
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 8, 0),
                  child: Row(
                    children: [
                      if (discount > 0) discountBadge(),
                      const Spacer(),
                      closeButton(Colors.transparent, c.muted),
                    ],
                  ),
                ),
              Padding(
                padding: EdgeInsets.fromLTRB(20, image.isNotEmpty ? 18 : 12, 20, 18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                            color: scheme.onSurface,
                            fontWeight: FontWeight.w700,
                            height: 1.2,
                          ),
                    ),
                    if (subtitle.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Text(
                        subtitle,
                        style: TextStyle(color: c.muted, fontSize: 14, height: 1.45),
                      ),
                    ],
                    if (hasAction && ctaLabel.isNotEmpty) ...[
                      const SizedBox(height: 20),
                      FilledButton.icon(
                        key: const Key("campaign-popup-open"),
                        onPressed: () => Navigator.of(context).pop(CampaignPopupResult.open),
                        icon: const Icon(Icons.arrow_forward_rounded, size: 19),
                        label: Text(ctaLabel),
                      ),
                    ],
                    if (showDontShowAgain) ...[
                      const SizedBox(height: 8),
                      TextButton(
                        key: const Key("campaign-popup-dont-show-again"),
                        onPressed: () => Navigator.of(context).pop(CampaignPopupResult.dontShowAgain),
                        child: const Text("Don't show again"),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
