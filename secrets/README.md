# Local secrets

Nothing in this folder is committed. Put the Firebase service account JSON here only on a trusted machine, for example:

```
secrets/service-account.json
```

## API Worker (FCM push)

The Cloudflare Worker reads FCM credentials from its own secrets/environment at
send time. Never commit them, never expose them as `NEXT_PUBLIC_*`, and never
put them in the mobile app.

For local API development (`apps/api/.dev.vars`, git-ignored), either provide
the whole file:

```dotenv
FIREBASE_SERVICE_ACCOUNT_JSON={"type":"service_account",...}
```

or the split variables:

```dotenv
FIREBASE_CLIENT_EMAIL=firebase-adminsdk-...@<project-id>.iam.gserviceaccount.com
FIREBASE_PRIVATE_KEY="-----BEGIN PRIVATE KEY-----\n...\n-----END PRIVATE KEY-----\n"
FIREBASE_PROJECT_ID=<project-id>
```

`FIREBASE_PROJECT_ID` is optional when using split variables; it is derived from
the service-account email.

For the deployed Worker, set the same value as a Worker secret:

```powershell
pnpm --dir apps/api exec wrangler secret put FIREBASE_SERVICE_ACCOUNT_JSON
# paste the full service-account JSON when prompted
```

Then apply the notifications migration before sending:

```powershell
pnpm --dir apps/api exec wrangler d1 migrations apply mother-india-dev --remote
```

## Web dev (optional legacy variables)

The original web scripts also read the service account from environment
variables (PowerShell example):

```powershell
$env:FIREBASE_CLIENT_EMAIL = (Get-Content secrets/service-account.json | ConvertFrom-Json).client_email
$env:FIREBASE_PRIVATE_KEY = (Get-Content secrets/service-account.json | ConvertFrom-Json).private_key
pnpm dev
```

Never put these values in `NEXT_PUBLIC_*` variables or in client code. The public
Firebase web config lives in `apps/web/.env.local` and is safe to expose; the
service account is not. The mobile `apps/mobile/android/app/google-services.json`
is public Firebase client configuration, separate from the server service
account.
