import "package:supabase_flutter/supabase_flutter.dart";

/// Client-visible configuration only. No secret key belongs in this app.
/// The defaults match the deployed Supabase project; override with
/// `--dart-define` when pointing a build at another project.
const supabaseUrl = String.fromEnvironment(
  "SUPABASE_URL",
  defaultValue: "https://vgzljfpexywexhozubsz.supabase.co",
);
const supabasePublishableKey = String.fromEnvironment(
  "SUPABASE_PUBLISHABLE_KEY",
  defaultValue: "sb_publishable_GmsxS9i1OE2b8Jc6pBgEJA_QXUGxRH0",
);

/// Android OAuth redirect. Register the matching callback in Supabase URL
/// Configuration before using the Google button.
///
/// The scheme must not contain underscores: Google's OAuth redirect handling
/// mangles underscore schemes, after which Supabase cannot match the URL
/// against the allowlist and silently falls back to the site URL.
/// See https://github.com/supabase/auth/issues/2447.
const authRedirect = String.fromEnvironment(
  "SUPABASE_REDIRECT",
  defaultValue: "com.motherindia.foodshop.mobile://auth/callback",
);

bool get hasSupabaseConfig => supabaseUrl.isNotEmpty && supabasePublishableKey.isNotEmpty;

Future<void> initSupabase() async {
  if (!hasSupabaseConfig) return;
  await Supabase.initialize(
    url: supabaseUrl,
    publishableKey: supabasePublishableKey,
    authOptions: const FlutterAuthClientOptions(
      authFlowType: AuthFlowType.pkce,
      autoRefreshToken: true,
    ),
  );
}
