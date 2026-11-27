import "package:flutter/material.dart";

import "../../core/auth_service.dart";
import "../../core/content_repository.dart";
import "../../core/firestore_repository.dart";
import "../../core/theme.dart";

class CardPage extends StatefulWidget {
  const CardPage({super.key});

  @override
  State<CardPage> createState() => _CardPageState();
}

class _CardData {
  const _CardData({required this.user, required this.entries});

  final Map<String, dynamic>? user;
  final List<Map<String, dynamic>> entries;
}

class _CardPageState extends State<CardPage> {
  late Future<_CardData> _data = _load();

  Future<_CardData> _load() async {
    final uid = authService.current.value?.uid ?? "";
    final user = await _userRecord(uid);
    List<Map<String, dynamic>> entries = const [];
    try {
      final rows = await firestoreRepository.ownRows(collection: "ledger", uid: uid);
      entries = rows.map((row) => row.data()).toList();
    } catch (_) {
      entries = const [];
    }
    return _CardData(user: user, entries: entries);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Privilege card"),
        actions: [
          IconButton(
            tooltip: "Refresh",
            onPressed: () => setState(() => _data = _load()),
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: FutureBuilder<_CardData>(
        future: _data,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator(color: brand));
          }
          final data = snapshot.data ?? const _CardData(user: null, entries: []);
          final balance = data.user?["balancePaise"] as int? ?? 0;
          final creditLimit = data.user?["creditLimitPaise"] as int? ?? 500000;
          final name = authService.current.value?.name ?? "Member";
          return RefreshIndicator(
            color: brand,
            onRefresh: () async {
              setState(() => _data = _load());
              await _data;
            },
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 110),
              children: [
                _PrivilegeCard(name: name, balance: balance, creditLimit: creditLimit),
                const SizedBox(height: 22),
                Row(
                  children: [
                    Text("Statement", style: Theme.of(context).textTheme.titleLarge),
                    const Spacer(),
                    Text("${data.entries.length} entries", style: const TextStyle(color: muted, fontSize: 12)),
                  ],
                ),
                const SizedBox(height: 10),
                if (data.entries.isEmpty)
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
                  for (final entry in data.entries) _EntryTile(entry: entry),
              ],
            ),
          );
        },
      ),
    );
  }
}

Future<Map<String, dynamic>?> _userRecord(String uid) async {
  try {
    return await contentRepository.user(uid);
  } catch (_) {
    return null;
  }
}

class _PrivilegeCard extends StatelessWidget {
  const _PrivilegeCard({required this.name, required this.balance, required this.creditLimit});

  final String name;
  final int balance;
  final int creditLimit;

  @override
  Widget build(BuildContext context) {
    final used = creditLimit == 0 ? 0.0 : (balance / creditLimit).clamp(0.0, 1.0);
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
                child: const Text("REGULAR", style: TextStyle(color: maroon, fontSize: 9, fontWeight: FontWeight.w800, letterSpacing: 1)),
              ),
            ],
          ),
          const SizedBox(height: 28),
          const Text("Outstanding", style: TextStyle(color: Color(0xFFD8BFA9), fontSize: 11, letterSpacing: 1.2)),
          const SizedBox(height: 4),
          Text(formatPaise(balance), style: const TextStyle(color: cream, fontSize: 38, fontWeight: FontWeight.w700, height: 1)),
          const SizedBox(height: 18),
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
          Row(
            children: [
              Text("Limit ${formatPaise(creditLimit)}", style: const TextStyle(color: Color(0xFFD8BFA9), fontSize: 11)),
              const Spacer(),
              const Text("10% settlement discount", style: TextStyle(color: marigold, fontSize: 11, fontWeight: FontWeight.w600)),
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
    final isCredit = paid > 0;
    final amount = isCredit ? paid + discount : charge;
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
