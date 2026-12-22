-- Remove regular-customer privileges: member pricing, regular-only offers,
-- privilege card, credit balance/ledger, settlements and adjustments.
-- Keeps orders, customers, shared offers/campaigns, audit and notifications.

-- Regular-only offers disappear; every remaining offer is visible to everyone.
DELETE FROM offers WHERE audience = 'regular';
DROP INDEX IF EXISTS idx_offers_audience_window;
ALTER TABLE offers DROP COLUMN audience;

-- Member price ceiling is gone; product price is the only price.
ALTER TABLE products DROP COLUMN regular_price_paise;

-- Credit ledger, settlement and adjustment history are no longer part of the shop.
DROP TABLE IF EXISTS ledger;
ALTER TABLE orders DROP COLUMN ledger_entry_id;
ALTER TABLE customers DROP COLUMN balance_paise;
ALTER TABLE customers DROP COLUMN oldest_unpaid_at;

-- Settings lose the settlement discount rate and credit limit.
UPDATE settings
SET payload = json_remove(payload, '$.discountRateBps', '$.creditLimitPaise')
WHERE id = 'shop';

-- Strip regular-only sections and the privilege-card text block from campaigns.
UPDATE campaigns
SET sections = COALESCE(
  (
    SELECT json_group_array(json(value))
    FROM (
      SELECT value
      FROM json_each(campaigns.sections)
      WHERE json_extract(value, '$.type') <> 'regularOffers'
        AND NOT (
          json_extract(value, '$.type') = 'textBlock'
          AND json_extract(value, '$.title') = 'The privilege card'
        )
      ORDER BY key
    )
  ),
  '[]'
);
