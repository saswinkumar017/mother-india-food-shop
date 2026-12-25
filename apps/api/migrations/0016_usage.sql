-- Daily API request counter shown to developers alongside Cloudflare plan limits.
CREATE TABLE IF NOT EXISTS usage_daily (
  day          TEXT PRIMARY KEY,
  api_requests INTEGER NOT NULL DEFAULT 0,
  updated_at   INTEGER NOT NULL
);
