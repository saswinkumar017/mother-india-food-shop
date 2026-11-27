import "package:cloud_firestore/cloud_firestore.dart";

/// Public content and a signed-in user's own records are read directly from
/// Firestore. All writes still go through the server-owned /api/v1 contract.
class FirestoreRepository {
  FirebaseFirestore get _db => FirebaseFirestore.instance;

  Future<Map<String, dynamic>> doc(String path) async {
    final snapshot = await _db.doc(path).get();
    return (snapshot.data() ?? <String, dynamic>{}).cast<String, dynamic>();
  }

  Future<List<QueryDocumentSnapshot<Map<String, dynamic>>>> ownRows({
    required String collection,
    required String uid,
    String orderBy = "createdAt",
  }) async {
    final snapshot = await _db
        .collection(collection)
        .where("userId", isEqualTo: uid)
        .orderBy(orderBy, descending: true)
        .get();
    return snapshot.docs.cast<QueryDocumentSnapshot<Map<String, dynamic>>>();
  }
}

final firestoreRepository = FirestoreRepository();
