import "package:flutter/material.dart";
import "package:intl/intl.dart";

import "../../core/auth_service.dart";
import "../../core/content_repository.dart";
import "../../core/models.dart";
import "../../core/theme.dart";

class CardPage extends StatefulWidget {
  const CardPage({super.key, this.active = true});

  /// Balance and ledger change at the counter, so the card reloads whenever
  /// its tab becomes active instead of showing the snapshot from sign-in.
  final bool active;

  @override
  State<CardPage> createState() => _CardPageState();
}

class _CardData {
  const _CardData({required this.account, required this.shop});

  final PrivateSnapshot? account;
  final Shop shop;
}

class _CardPageState extends State<CardPage> {
  late Future<_CardData> _data = _load();

  @override
  void didUpdateWidget(covariant CardPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!oldWidget.active && widget.active) {
      setState(() => _data = _load(refresh: true));
    }
  }

  Future<_CardData> _load({bool refresh = false}) async {
    final uid = authService.current.value?.uid ?? "";
    final results = await Future.wait<Object?>([
      contentRepository.me(refresh: refresh, uid: uid),
      contentRepository.shop(refresh: refresh),
    ]);
    return _CardData(account: results[0] as PrivateSnapshot?, shop: results[1] as Shop);
  }

  Future<void> _reload() async {
    setState(() => _data = _load(refresh: true));
    await _data;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Privilege card"),
        actions: [
          IconButton(
            tooltip: "Refresh",
            onPressed: _reload,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: FutureBuilder<_CardData>(
        future: _data,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting && !snapshot.hasData) {
            return const Center(child: CircularProgressIndicator(color: brand));
          }
          final account = snapshot.data?.account;
          final shop = snapshot.data?.shop ?? Shop.fallback;
          if (account == null) {
            return RefreshIndicator(
              color: brand,
              onRefresh: _reload,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(28),
                children: [
                  const SizedBox(height: 60),
                  const Icon(Icons.cloud_off_rounded, size: 46, color: muted),
                  const SizedBox(height: 14),
                  const Text(
                    "Balance unavailable",
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    "The card could not be read, so no balance is shown. This is not a ₹0 balance.",
                    textAlign: TextAlign.center,
                    style: TextStyle(color: muted, fontSize: 13, height: 1.5),
                  ),
                  const SizedBox(height: 20),
                  Center(child: OutlinedButton(onPressed: _reload, child: const Text("Try again"))),
                ],
              ),
            );
          }
          final balance = account.balancePaise;
          final limit = shop.creditLimitPaise;
          final name = authService.current.value?.name ?? "Member";
          final role = (account.customer?["role"] as String?) ?? authService.current.value?.role ?? "regular";
          final memberLabel = role == "admin" ? "OWNER" : "REGULAR";
          final entries = account.ledger;
          return RefreshIndicator(
            color: brand,
            onRefresh: _reload,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 110),
              children: [
                _PrivilegeCard(
                  name: name,
                  balance: balance,
                  creditLimit: limit,
                  discountBps: shop.discountRateBps,
                  memberLabel: memberLabel,
                ),
                const SizedBox(height: 22),
                Row(
                  children: [
                    Text("Statement", style: Theme.of(context).textTheme.titleLarge),
                    const Spacer(),
                    Text("${entries.length} entries", style: const TextStyle(color: muted, fontSize: 12)),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  "Saved ${DateFormat("dd MMM · hh:mm a").format(account.savedAt.toLocal())}",
                  style: const TextStyle(color: muted, fontSize: 11),
                ),
                const SizedBox(height: 10),
                if (entries.isEmpty)
                  Container(
                    padding: const EdgeInsets.all(22),
                    decoration: BoxDecoration(color: paper, borderRadius: BorderRadius.circular(18), border: Border.all(color: line)),
                    child: Column(
                      children: [
                        const Icon(Icons.receipt_long_outlined, color: muted, size: 34),
                        const SizedBox(height: 10),
                        const Text("No entries yet.", style: TextStyle(fontWeight: FontWeight.w600)),
                        const SizedBox(height: 4),
                        const Text(
                          "Charges appear here when an order is completed at the counter, and settlements when you clear the card.",
                          textAlign: TextAlign.center,
                          style: TextStyle(color: muted, fontSize: 12, height: 1.5),
                        ),
                      ],
                    ),
                  )
                else
                  for (final entry in entries) _EntryTile(entry: entry),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _PrivilegeCard extends StatelessWidget {
  const _PrivilegeCard({
    required this.name,
    required this.balance,
    required this.creditLimit,
    required this.discountBps,
    required this.memberLabel,
  });

  final String name;
  final int? balance;
  final int creditLimit;
  final int discountBps;
  final String memberLabel;

  @override
  Widget build(BuildContext context) {
    final used = creditLimit <= 0 || balance == null ? null : (balance! / creditLimit).clamp(0.0, 1.0);
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        gradient: const LinearGradient(colors: [maroon, Color(0xFF7A101C), brand], begin: Alignment.topLeft, end: Alignment.bottomRight),
        borderRadius: BorderRadius.circular(26),
        boxShadow: [BoxShadow(color: maroon.withValues(alpha: 0.28), blurRadius: 28, offset: const Offset(0, 14))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                padding: const EdgeInsets.all(5),
                decoration: const BoxDecoration(color: cream, shape: BoxShape.circle),
                child: Image.asset("assets/logo.png", fit: BoxFit.contain),
              ),
              const SizedBox(width: 10),
              const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text("MOTHER INDIA", style: TextStyle(color: marigold, fontSize: 10, fontWeight: FontWeight.w700, letterSpacing: 3)),
                  Text("Privilege card", style: TextStyle(color: Color(0xFFEBD9C6), fontSize: 11)),
                ],
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(color: marigold, borderRadius: BorderRadius.circular(999)),
                child: Text(memberLabel, style: const TextStyle(color: maroon, fontSize: 9, fontWeight: FontWeight.w800, letterSpacing: 1)),
              ),
            ],
          ),
          const SizedBox(height: 28),
          const Text("Outstanding", style: TextStyle(color: Color(0xFFD8BFA9), fontSize: 11, letterSpacing: 1.2)),
          const SizedBox(height: 4),
          Text(
            balance == null ? "—" : formatPaise(balance!),
            style: const TextStyle(color: cream, fontSize: 38, fontWeight: FontWeight.w700, height: 1),
          ),
          const SizedBox(height: 18),
          if (used != null) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: LinearProgressIndicator(
                value: used,
                minHeight: 6,
                backgroundColor: Colors.white.withValues(alpha: 0.16),
                valueColor: const AlwaysStoppedAnimation(marigold),
              ),
            ),
            const SizedBox(height: 8),
          ],
          Row(
            children: [
              Text(
                creditLimit > 0 ? "Limit ${formatPaise(creditLimit)}" : "Limit set at the counter",
                style: const TextStyle(color: Color(0xFFD8BFA9), fontSize: 11),
              ),
              const Spacer(),
              Text(
                discountBps > 0
                    ? "${(discountBps / 100).toStringAsFixed(discountBps % 100 == 0 ? 0 : 1)}% settlement discount"
                    : "Settlement discount at the counter",
                style: const TextStyle(color: marigold, fontSize: 11, fontWeight: FontWeight.w600),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(child: Text(name.toUpperCase(), style: const TextStyle(color: cream, fontSize: 12, letterSpacing: 2))),
              const Icon(Icons.contactless_rounded, color: marigold, size: 22),
            ],
          ),
        ],
      ),
    );
  }
}

class _EntryTile extends StatelessWidget {
  const _EntryTile({required this.entry});

  final Map<String, dynamic> entry;

  @override
  Widget build(BuildContext context) {
    final type = entry["type"] as String? ?? "charge";
    final charge = entry["chargePaise"] as int? ?? 0;
    final paid = entry["paidPaise"] as int? ?? 0;
    final discount = entry["discountPaise"] as int? ?? 0;
    final balanceAfter = entry["balanceAfterPaise"] as int?;
    // A credit adjustment stores its value in discountPaise with charge 0, so
    // `paid > 0` alone renders it as +₹0.00. A settlement also clears a
    // discount; the amount removed from the card is paid + discount.
    final isCredit = charge == 0 && (paid > 0 || discount > 0);
    final amount = isCredit ? paid + discount : charge;
    final note = entry["note"] as String? ?? "";
    final label = switch (type) {
      "settlement" => "Settlement",
      "adjustment" => "Adjustment",
      _ => "Counter charge",
    };
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(color: paper, borderRadius: BorderRadius.circular(16), border: Border.all(color: line)),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: (isCredit ? leaf : brand).withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(isCredit ? Icons.south_west_rounded : Icons.north_east_rounded, size: 18, color: isCredit ? leaf : brand),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5)),
                if (type == "settlement" && paid > 0)
                  Text(
                    discount > 0 ? "Paid ${formatPaise(paid)} · ${formatPaise(discount)} off" : "Paid ${formatPaise(paid)}",
                    style: const TextStyle(color: muted, fontSize: 11),
                  ),
                if (type == "adjustment" && note.isNotEmpty)
                  Text(note, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: muted, fontSize: 11)),
                Text(
                  balanceAfter == null ? type : "Balance ${formatPaise(balanceAfter)}",
                  style: const TextStyle(color: muted, fontSize: 11),
                ),
              ],
            ),
          ),
          Text(
            "${isCredit ? "−" : "+"}${formatPaise(amount)}",
            style: TextStyle(color: isCredit ? leaf : brand, fontWeight: FontWeight.w700, fontSize: 13.5),
          ),
        ],
      ),
    );
  }
}
