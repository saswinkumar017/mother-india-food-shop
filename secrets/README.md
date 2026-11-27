# Local secrets

Nothing in this folder is committed. Put the Firebase service account JSON here only on a trusted machine, for example:

```
secrets/service-account.json
```

Then point the server environment at it (PowerShell example):

```powershell
$env:FIREBASE_CLIENT_EMAIL = (Get-Content secrets/service-account.json | ConvertFrom-Json).client_email
$env:FIREBASE_PRIVATE_KEY = (Get-Content secrets/service-account.json | ConvertFrom-Json).private_key
pnpm dev
```

Never put these values in `NEXT_PUBLIC_*` variables or in client code. The public Firebase web config lives in `apps/web/.env.local` and is safe to expose; the service account is not.
