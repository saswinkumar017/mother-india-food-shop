import "package:flutter/material.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";

import "app.dart";
import "core/auth_service.dart";
import "core/preferences.dart";
import "core/supabase_config.dart";

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await loadPreferences();
  await initSupabase();
  await authService.init();
  runApp(const ProviderScope(child: MotherIndiaApp()));
}
