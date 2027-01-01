import "dart:async";

import "package:flutter/material.dart";

import "../../core/app_update.dart";
import "../../core/app_update_card.dart";
import "../../core/auth_service.dart";
import "../../core/floating_nav_bar.dart";
import "../../core/preferences.dart";
import "../../core/shop_chrome.dart";
import "../../core/theme.dart";

class ProfilePage extends StatefulWidget {
  const ProfilePage({
    super.key,
    required this.onOpenOrders,
    required this.onOpenOffers,
    required this.onOpenVisit,
    this.onAdminView,
    this.updateController,
  });

  final VoidCallback onOpenOrders;
  final VoidCallback onOpenOffers;
  final VoidCallback onOpenVisit;
  final VoidCallback? onAdminView;

  /// Optional override for widget tests; defaults to an owned controller.
  final AppUpdateController? updateController;

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  late final AppUpdateController _update;
  bool _ownsUpdate = false;

  @override
  void initState() {
    super.initState();
    _ownsUpdate = widget.updateController == null;
    _update = widget.updateController ?? AppUpdateController();
    if (_update.phase == AppUpdatePhase.idle) unawaited(_update.check());
  }

  @override
  void dispose() {
    if (_ownsUpdate) _update.dispose();
    super.dispose();
  }

  Future<void> _signOut(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text("Sign out?"),
        content: const Text("Your orders stay with the shop. You can sign back in any time."),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text("Stay")),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text("Sign out")),
        ],
      ),
    );
    if (ok == true) await authService.signOut();
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<AuthUser?>(
      valueListenable: authService.current,
      builder: (context, user, _) {
        if (user == null) return const SizedBox.shrink();
        // Badges and switches sit straight on the campaign surface.
        final badge = surfaceAccent(context);
        return ListenableBuilder(
          listenable: _update,
          builder: (context, _) {
            final installed = _update.installed;
            return Scaffold(
              appBar: const ShopTopBar(title: "Profile", subtitle: "MOTHER INDIA"),
              body: ListView(
                // Keep the sign-out action clear of the bottom navigation bar.
                padding: EdgeInsets.fromLTRB(20, 4, 20, floatingNavClearance(context)),
                children: [
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: paper,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: line),
                      boxShadow: [
                        BoxShadow(color: ink.withValues(alpha: 0.04), blurRadius: 14, offset: const Offset(0, 5)),
                      ],
                    ),
                    child: Row(
                      children: [
                        CircleAvatar(
                          radius: 28,
                          backgroundColor: badge,
                          child: Text(
                            initialsOf(user.name),
                            style: TextStyle(color: readableTextOn(badge), fontSize: 18, fontWeight: FontWeight.w700),
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                user.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context)
                                    .textTheme
                                    .titleLarge
                                    ?.copyWith(color: Theme.of(context).colorScheme.onSurface),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                user.email,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.72),
                                  fontSize: 12.5,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                decoration: BoxDecoration(
                                  color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.10),
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  user.isDeveloper
                                      ? "Developer"
                                      : user.isAdmin
                                          ? "Administrator"
                                          : "Customer",
                                  style: TextStyle(
                                    color: Theme.of(context).colorScheme.primary,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    height: 1.1,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 26),
                  _SectionLabel("Your account"),
                  _Tile(
                      icon: Icons.receipt_long_rounded,
                      title: "My orders",
                      subtitle: "Preorders and pickup slots",
                      onTap: widget.onOpenOrders),
                  _Tile(
                      icon: Icons.local_offer_rounded,
                      title: "Offers",
                      subtitle: "What the counter is running",
                      onTap: widget.onOpenOffers),
                  const SizedBox(height: 18),
                  _SectionLabel("Preferences"),
                  ValueListenableBuilder<bool>(
                    valueListenable: tamilEnabled,
                    builder: (context, tamil, _) => Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      decoration: _tileCardDecoration(),
                      clipBehavior: Clip.antiAlias,
                      child: Material(
                        color: Colors.transparent,
                        child: SwitchListTile(
                          value: tamil,
                          onChanged: setTamil,
                          activeThumbColor: readableTextOn(badge),
                          activeTrackColor: badge,
                          inactiveThumbColor: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.9),
                          inactiveTrackColor: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.28),
                          contentPadding: const EdgeInsets.symmetric(horizontal: 12),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                          secondary: Container(
                            width: 38,
                            height: 38,
                            decoration: BoxDecoration(
                              color: Theme.of(context).colorScheme.secondary.withValues(alpha: 0.18),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Icon(Icons.translate_rounded, color: badge, size: 19),
                          ),
                          title: const Text(
                            "Tamil product names",
                            style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14, color: ink),
                          ),
                          subtitle: const Text(
                            "Show தமிழ் names on the counter",
                            style: TextStyle(fontSize: 12, color: muted),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  _SectionLabel("App updates"),
                  AppUpdateCard(controller: _update, autoCheck: false),
                  const SizedBox(height: 8),
                  _Tile(
                    icon: Icons.info_outline_rounded,
                    title: "About Mother India",
                    subtitle: installed == null ? "App information and version" : "Version ${installed.versionName}",
                    onTap: () => _about(context),
                  ),
                  const SizedBox(height: 18),
                  _SectionLabel("The shop"),
                  _Tile(
                      icon: Icons.store_mall_directory_rounded,
                      title: "Visit the shop",
                      subtitle: "Address, hours and directions",
                      onTap: widget.onOpenVisit),
                  if (widget.onAdminView != null) ...[
                    const SizedBox(height: 18),
                    _SectionLabel("Administration"),
                    _Tile(
                      icon: Icons.admin_panel_settings_rounded,
                      title: "Open admin console",
                      subtitle: "Orders, catalogue and customers",
                      onTap: widget.onAdminView!,
                    ),
                  ],
                  const SizedBox(height: 24),
                  OutlinedButton.icon(
                    onPressed: () => _signOut(context),
                    icon: const Icon(Icons.logout_rounded, size: 18),
                    label: const Text("Sign out"),
                    style: surfaceOutlinedButtonStyle(context),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    "Mother India Food Shop · made for the counter",
                    textAlign: TextAlign.center,
                    style:
                        TextStyle(color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.6), fontSize: 11),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  void _about(BuildContext context) {
    showAboutDialog(
      context: context,
      applicationName: "Mother India Food Shop",
      applicationVersion: _update.installed?.versionName ?? "—",
      applicationIcon: Padding(
        padding: const EdgeInsets.all(8),
        child: BrandMark(
          size: 52,
          ringColor: Theme.of(context).colorScheme.primary.withValues(alpha: 0.25),
        ),
      ),
      children: const [
        Text(
          "A family counter for sweets, halwa, savouries and hot bakery. Preorder and pick up fresh at the shop.",
          style: TextStyle(fontSize: 13, height: 1.5),
        ),
      ],
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 4, 2, 10),
      child: Text(
        text,
        style: Theme.of(context)
            .textTheme
            .titleLarge
            ?.copyWith(fontSize: 17, color: Theme.of(context).colorScheme.onSurface),
      ),
    );
  }
}

BoxDecoration _tileCardDecoration() => BoxDecoration(
      color: paper,
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: line),
      boxShadow: [BoxShadow(color: ink.withValues(alpha: 0.035), blurRadius: 12, offset: const Offset(0, 4))],
    );

class _Tile extends StatelessWidget {
  const _Tile({required this.icon, required this.title, required this.subtitle, required this.onTap});

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: _tileCardDecoration(),
      clipBehavior: Clip.antiAlias,
      child: Material(
        color: Colors.transparent,
        child: ListTile(
          onTap: onTap,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          contentPadding: const EdgeInsets.symmetric(horizontal: 12),
          leading: Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: scheme.secondary.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: scheme.primary, size: 19),
          ),
          // ListTile defaults to colorScheme.onSurface, which is light ink on
          // a dark campaign; this tile is paper, so pin the dark card inks.
          title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14, color: ink)),
          subtitle: Text(subtitle, style: const TextStyle(fontSize: 12, color: muted)),
          trailing: const Icon(Icons.chevron_right_rounded, color: muted, size: 21),
        ),
      ),
    );
  }
}
