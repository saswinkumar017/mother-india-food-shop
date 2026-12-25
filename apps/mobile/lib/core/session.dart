import "package:flutter_riverpod/flutter_riverpod.dart";

/// Demo role. Production replaces this with a Firebase ID token + Firestore role.
final roleProvider = StateProvider<String>((ref) => "guest");

bool isAdmin(String role) => role == "admin" || role == "developer";
bool isMember(String role) => role == "regular" || isAdmin(role);
