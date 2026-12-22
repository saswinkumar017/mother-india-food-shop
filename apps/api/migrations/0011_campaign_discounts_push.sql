-- Campaign percentage discounts and automated campaign-change pushes.
-- Percent discounts apply to selected product ids and/or category ids; both
-- empty means the whole menu. Pricing is still computed on the server from
-- integer paise (see domain.ts bestPrice).
ALTER TABLE campaigns ADD COLUMN discount_percent INTEGER NOT NULL DEFAULT 0
  CHECK (discount_percent >= 0 AND discount_percent <= 100);
ALTER TABLE campaigns ADD COLUMN discount_product_ids TEXT NOT NULL DEFAULT '[]';
ALTER TABLE campaigns ADD COLUMN discount_category_ids TEXT NOT NULL DEFAULT '[]';

-- Scheduled transition marks make start/expiry one-shot even if the cron runs
-- more than once at the same minute.
CREATE TABLE IF NOT EXISTS campaign_transition_marks (
  campaign_id  TEXT NOT NULL,
  transition   TEXT NOT NULL CHECK (transition IN ('started', 'expired')),
  effective_at INTEGER NOT NULL,
  created_at   INTEGER NOT NULL,
  PRIMARY KEY (campaign_id, transition, effective_at)
);

-- Transactional outbox for customer-visible campaign changes. The event row is
-- written in the same D1 batch as the campaign change; delivery happens after
-- commit and can be retried without duplicating the notification or re-sending
-- already delivered devices.
CREATE TABLE IF NOT EXISTS campaign_event_outbox (
  id             TEXT PRIMARY KEY,
  dedupe_key     TEXT NOT NULL UNIQUE,
  campaign_id    TEXT NOT NULL,
  campaign_name  TEXT NOT NULL,
  revision       INTEGER NOT NULL,
  transition     TEXT NOT NULL CHECK (transition IN ('activated', 'started', 'edited', 'deactivated', 'reset', 'expired')),
  title          TEXT NOT NULL,
  body           TEXT NOT NULL,
  link_payload   TEXT,
  status         TEXT NOT NULL DEFAULT 'pending' CHECK (status IN ('pending', 'done')),
  attempts       INTEGER NOT NULL DEFAULT 0,
  available_at   INTEGER NOT NULL,
  last_error     TEXT,
  notification_id TEXT,
  created_at     INTEGER NOT NULL,
  processed_at   INTEGER
);

CREATE INDEX IF NOT EXISTS idx_campaign_outbox_pending
  ON campaign_event_outbox(status, available_at, created_at);

-- Campaigns that were already published before automation existed are treated
-- as already announced so the first cron pass never pushes a retroactive
-- "now live" or "has ended" alert for a long-running or stale campaign.
INSERT OR IGNORE INTO campaign_transition_marks (campaign_id, transition, effective_at, created_at)
  SELECT id, 'started', starts_at, CAST(strftime('%s', 'now') AS INTEGER) * 1000
  FROM campaigns
  WHERE status = 'published' AND starts_at <= CAST(strftime('%s', 'now') AS INTEGER) * 1000;

INSERT OR IGNORE INTO campaign_transition_marks (campaign_id, transition, effective_at, created_at)
  SELECT id, 'expired', ends_at, CAST(strftime('%s', 'now') AS INTEGER) * 1000
  FROM campaigns
  WHERE status = 'published' AND ends_at <= CAST(strftime('%s', 'now') AS INTEGER) * 1000;

UPDATE campaigns
  SET status = 'draft', published_at = NULL, version = version + 1
  WHERE status = 'published' AND ends_at <= CAST(strftime('%s', 'now') AS INTEGER) * 1000;
