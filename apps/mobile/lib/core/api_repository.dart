import "api_client.dart";
import "local_cache.dart";

/// A small API-backed replacement for the former Firestore own-record reads.
/// Failed reads are surfaced as errors; callers decide how to show them.
class ApiRepository {
  Future<List<Map<String, dynamic>>> ownRows({
    required String collection,
    required String uid,
  }) async {
    if (uid.isEmpty) return const [];
    final response = await apiClient.get("/me");
    final key = collection == "ledger" ? "ledger" : "orders";
    final rows = (response[key] as List?) ?? const [];
    return rows.whereType<Map>().map((row) => Map<String, dynamic>.from(row)).toList();
  }

  Future<Map<String, dynamic>> doc(String path) async {
    final segments = path.split("/");
    if (segments.isEmpty) return <String, dynamic>{};
    final name = segments.last;
    final data = await localCache.read(LocalCache.publicScope, name);
    if (data != null) return data.data;
    final response = await apiClient.get("/content/$name");
    final payload = response["payload"];
    return payload is Map ? Map<String, dynamic>.from(payload) : <String, dynamic>{};
  }
}

final apiRepository = ApiRepository();
