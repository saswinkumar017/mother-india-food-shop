import "package:flutter/material.dart";

import "../../core/api_client.dart";
import "../../core/theme.dart";

/// Formats a request/row count with thousands separators without relying on
/// locale setup on the device.
String formatCloudflareCount(int value) {
  if (value < 0) return "0";
  final digits = value.toString();
  final buffer = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) buffer.write(",");
    buffer.write(digits[i]);
  }
  return buffer.toString();
}

double cloudflareUsageProgress(int used, int limit) {
  if (limit <= 0) return 0;
  return (used / limit).clamp(0.0, 1.0).toDouble();
}

class AdminCloudflareUsagePage extends StatefulWidget {
  const AdminCloudflareUsagePage({super.key});

  @override
  State<AdminCloudflareUsagePage> createState() =>
      _AdminCloudflareUsagePageState();
}

class _AdminCloudflareUsagePageState extends State<AdminCloudflareUsagePage> {
  late Future<Map<String, dynamic>> _data =
      apiClient.get("/admin/cloudflare-usage");

  Future<void> _refresh() async {
    setState(() {
      _data = apiClient.get("/admin/cloudflare-usage");
    });
    try {
      await _data;
    } catch (_) {
      // The FutureBuilder below renders the retry message.
    }
  }

  static int _int(Map<String, dynamic> data, String key) {
    final value = data[key];
    return value is num ? value.toInt() : 0;
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Map<String, dynamic>>(
      future: _data,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting &&
            !snapshot.hasData) {
          return Center(
              child: CircularProgressIndicator(color: surfaceAccent(context)));
        }
        if (snapshot.hasError) {
          return ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                    color: paper,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: line)),
                child: Column(
                  children: [
                    const Icon(Icons.cloud_off_rounded, size: 34, color: muted),
                    const SizedBox(height: 10),
                    const Text("Usage unavailable",
                        style: TextStyle(
                            fontWeight: FontWeight.w700, fontSize: 16)),
                    const SizedBox(height: 6),
                    Text(apiErrorMessage(snapshot.error!),
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                            color: muted, fontSize: 12.5, height: 1.4)),
                    const SizedBox(height: 14),
                    OutlinedButton(
                        onPressed: _refresh,
                        style: surfaceOutlinedButtonStyle(context),
                        child: const Text("Try again")),
                  ],
                ),
              ),
            ],
          );
        }
        final data = snapshot.data ?? const <String, dynamic>{};
        final limits = (data["limits"] as Map?)?.cast<String, dynamic>() ??
            const <String, dynamic>{};
        final day = data["day"] as String? ?? "";
        final requests = _int(data, "apiRequestsToday");
        final requestLimit = _int(limits, "workerRequestsPerDay");
        final remaining = requestLimit > requests ? requestLimit - requests : 0;
        final progress = cloudflareUsageProgress(requests, requestLimit);
        final percent = requestLimit > 0
            ? (requests * 100 / requestLimit).toStringAsFixed(1)
            : "0";
        final note = data["trackingNote"] as String? ?? "";
        final limitRows = <({String label, String value})>[
          (
            label: "Worker requests",
            value: "${formatCloudflareCount(requestLimit)} / day"
          ),
          (
            label: "Worker CPU",
            value: "${_int(limits, "workerCpuMsPerInvocation")} ms / invocation"
          ),
          (
            label: "D1 rows read",
            value:
                "${formatCloudflareCount(_int(limits, "d1RowsReadPerDay"))} / day"
          ),
          (
            label: "D1 rows written",
            value:
                "${formatCloudflareCount(_int(limits, "d1RowsWrittenPerDay"))} / day"
          ),
          (
            label: "D1 database size",
            value: "${_int(limits, "d1StorageMb")} MB"
          ),
          (
            label: "D1 total storage",
            value: "${_int(limits, "d1TotalStorageGb")} GB"
          ),
          (
            label: "Daily reset",
            value: limits["resetUtc"] as String? ?? "00:00 UTC"
          ),
        ];
        return RefreshIndicator(
          color: surfaceAccent(context),
          onRefresh: _refresh,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
            children: [
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [maroon, Color.lerp(maroon, marigold, 0.3)!],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(22),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text("TODAY · $day",
                        style: TextStyle(
                            color: paper.withValues(alpha: 0.75),
                            fontSize: 10.5,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1.2)),
                    const SizedBox(height: 12),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        Text(formatCloudflareCount(requests),
                            style: const TextStyle(
                                color: paper,
                                fontSize: 34,
                                fontWeight: FontWeight.w800,
                                height: 1)),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.only(bottom: 3),
                            child: Text(
                                "/ ${formatCloudflareCount(requestLimit)} API requests",
                                style: TextStyle(
                                    color: paper.withValues(alpha: 0.85),
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600)),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: LinearProgressIndicator(
                        value: progress,
                        minHeight: 10,
                        backgroundColor: paper.withValues(alpha: 0.22),
                        valueColor: AlwaysStoppedAnimation<Color>(
                            progress > 0.8 ? const Color(0xFFFFD180) : paper),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                            child: Text(
                                "${formatCloudflareCount(remaining)} requests left today",
                                style: const TextStyle(
                                    color: paper,
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w600))),
                        Text("$percent% used",
                            style: TextStyle(
                                color: paper.withValues(alpha: 0.82),
                                fontSize: 11.5)),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.fromLTRB(15, 13, 15, 13),
                decoration: BoxDecoration(
                    color: paper,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: line)),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.info_outline_rounded,
                        size: 17, color: surfaceMuted(context)),
                    const SizedBox(width: 9),
                    Expanded(
                        child: Text(
                            note.isEmpty
                                ? "Requests are counted by this API for today in UTC."
                                : note,
                            style: const TextStyle(
                                color: muted, fontSize: 11.5, height: 1.45))),
                  ],
                ),
              ),
              const SizedBox(height: 22),
              const Padding(
                padding: EdgeInsets.only(left: 2, bottom: 8),
                child: Text("CLOUDFLARE FREE-PLAN LIMITS",
                    style: TextStyle(
                        color: muted,
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.2)),
              ),
              Container(
                decoration: BoxDecoration(
                    color: paper,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: line)),
                child: Column(
                  children: [
                    for (var i = 0; i < limitRows.length; i++) ...[
                      Padding(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 12),
                        child: Row(
                          children: [
                            Expanded(
                                child: Text(limitRows[i].label,
                                    style: const TextStyle(
                                        color: ink, fontSize: 13))),
                            Text(limitRows[i].value,
                                style: const TextStyle(
                                    color: muted,
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w600)),
                          ],
                        ),
                      ),
                      if (i != limitRows.length - 1)
                        const Divider(height: 1, color: line),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                "App usage is tracked per UTC day. Cloudflare's own dashboard remains the source of truth for account-wide quotas and D1 reads/writes.",
                style: TextStyle(color: muted, fontSize: 11.5, height: 1.45),
              ),
            ],
          ),
        );
      },
    );
  }
}
