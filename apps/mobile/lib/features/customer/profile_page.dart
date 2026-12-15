import "package:flutter/material.dart";

import "../../core/auth_service.dart";
import "../../core/preferences.dart";
import "../../core/theme.dart";

class ProfilePage extends StatelessWidget {
  const ProfilePage({
    super.key,
    required this.onOpenCard,
    required this.onOpenOrders,
    required this.onOpenOffers,
    required this.onOpenVisit,
    this.onAdminView,
  });

  final VoidCallback onOpenCard;
  final VoidCallback onOpenOrders;
  final VoidCallback onOpenOffers;
  final VoidCallback onOpenVisit;
  final VoidCallback? onAdminView;

  Future<void> _signOut(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text("Sign out?"),
        content: const Text("Your card and orders stay with the shop. You can sign back in any time."),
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
        return Scaffold(
          appBar: AppBar(title: const Text("Profile")),
          body: ListView(
            // Keep the sign-out action clear of the bottom navigation bar.
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 120),
            children: [
              Row(
                children: [
                  CircleAvatar(
                    radius: 32,
                    backgroundColor: maroon,
                    child: Text(initialsOf(user.name), style: const TextStyle(color: paper, fontSize: 20, fontWeight: FontWeight.w700)),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(user.name, style: Theme.of(context).textTheme.titleLarge),
                        const SizedBox(height: 2),
                        Text(user.email, style: const TextStyle(color: muted, fontSize: 12.5)),
                        const SizedBox(height: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                          decoration: BoxDecoration(
                            color: (user.isAdmin ? leaf : marigold).withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            user.isAdmin
                                ? "ADMINISTRATOR"
                                : user.role == "regular"
                                    ? "REGULAR MEMBER"
                                    : "PENDING APPROVAL",
                            style: TextStyle(
                              color: user.isAdmin ? leaf : const Color(0xFF8A5A00),
                              fontSize: 9,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 1,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              _SectionLabel("Your account"),
              _Tile(icon: Icons.credit_card_rounded, title: "Privilege card", subtitle: "Balance and statement", onTap: onOpenCard),
              _Tile(icon: Icons.receipt_long_rounded, title: "My orders", subtitle: "Preorders and pickup slots", onTap: onOpenOrders),
              _Tile(icon: Icons.local_offer_rounded, title: "Offers", subtitle: "What the counter is running", onTap: onOpenOffers),
              const SizedBox(height: 18),
              _SectionLabel("Preferences"),
              ValueListenableBuilder<bool>(
                valueListenable: tamilEnabled,
                builder: (context, tamil, _) => SwitchListTile(
                  value: tamil,
                  onChanged: setTamil,
                  activeThumbColor: paper,
                  activeTrackColor: brand,
                  contentPadding: EdgeInsets.zero,
                  secondary: const Icon(Icons.translate_rounded, color: maroon),
                  title: const Text("Tamil product names", style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                  subtitle: const Text("Show தமிழ் names on the counter", style: TextStyle(fontSize: 12)),
                ),
              ),
              _Tile(icon: Icons.info_outline_rounded, title: "About Mother India", subtitle: "Version 0.1.0", onTap: () => _about(context)),
              const SizedBox(height: 18),
              _SectionLabel("The shop"),
              _Tile(icon: Icons.store_mall_directory_rounded, title: "Visit the shop", subtitle: "Address, hours and directions", onTap: onOpenVisit),
              if (onAdminView != null) ...[
                const SizedBox(height: 18),
                _SectionLabel("Administration"),
                _Tile(
                  icon: Icons.admin_panel_settings_rounded,
                  title: "Open admin console",
                  subtitle: "Orders, settlement and catalogue",
                  onTap: onAdminView!,
                ),
              ],
              const SizedBox(height: 24),
              OutlinedButton.icon(
                onPressed: () => _signOut(context),
                icon: const Icon(Icons.logout_rounded, size: 18),
                label: const Text("Sign out"),
                style: OutlinedButton.styleFrom(foregroundColor: brand, side: const BorderSide(color: Color(0x33A5121F))),
              ),
              const SizedBox(height: 14),
              const Text(
                "Mother India Food Shop · made for the counter",
                textAlign: TextAlign.center,
                style: TextStyle(color: muted, fontSize: 11),
              ),
            ],
          ),
        );
      },
    );
  }

  void _about(BuildContext context) {
    showAboutDialog(
      context: context,
      applicationName: "Mother India Food Shop",
      applicationVersion: "0.1.0",
      applicationIcon: Padding(
        padding: const EdgeInsets.all(8),
        child: Image.asset("assets/logo.png", width: 52, height: 52),
      ),
      children: const [
        Text(
          "A family counter for sweets, halwa, savouries and hot bakery. Preorder, keep a running card, and settle at the shop.",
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
      padding: const EdgeInsets.only(bottom: 8, left: 2),
      child: Text(
        text.toUpperCase(),
        style: const TextStyle(color: muted, fontSize: 10.5, fontWeight: FontWeight.w700, letterSpacing: 1.4),
      ),
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({required this.icon, required this.title, required this.subtitle, required this.onTap});

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(color: paper, borderRadius: BorderRadius.circular(16), border: Border.all(color: line)),
      child: ListTile(
        onTap: onTap,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        leading: Icon(icon, color: maroon, size: 22),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
        subtitle: Text(subtitle, style: const TextStyle(fontSize: 12)),
        trailing: const Icon(Icons.chevron_right_rounded, color: muted),
      ),
    );
  }
}
