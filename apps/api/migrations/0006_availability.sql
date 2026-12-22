-- Three-state availability: Available, Sold Out, Temporarily Unavailable.
-- `is_available` stays as the compatibility boolean for older clients and is
-- kept in sync (available = 1, everything else = 0).
ALTER TABLE products ADD COLUMN availability TEXT NOT NULL DEFAULT 'available'
  CHECK (availability IN ('available', 'sold_out', 'temporarily_unavailable'));

UPDATE products
SET availability = CASE WHEN is_available = 1 THEN 'available' ELSE 'sold_out' END;
