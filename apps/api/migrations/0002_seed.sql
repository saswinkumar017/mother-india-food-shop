-- Synthetic, repeatable local/demo data. No customer or financial real data.
-- All timestamps are fixed so a fresh D1 and a restart produce the same seed.

INSERT OR IGNORE INTO settings (id, payload, version, updated_at) VALUES (
  'shop',
  '{"name":"Mother India","phone":"+91 431 000 0000","address":"Woraiur, Tiruchirappalli","hours":"08:00 - 21:00","mapUrl":"","appDownloadUrl":"","whatsappNumber":"914310000000","discountRateBps":1000,"creditLimitPaise":10000000,"defaultTheme":{"primary":"#8b1e2d","accent":"#d98e04","surface":"#fff9ef","onSurface":"#2b1a12"}}',
  1,
  1764604800000
);

-- Customer identities are provisioned by Supabase and mapped in D1 on first
-- sign-in. Tests insert their own synthetic fixtures in src/test-setup.ts.

INSERT OR IGNORE INTO categories (id, slug, name, name_ta, sort_order, is_active) VALUES
  ('cat-snacks', 'snacks', 'Snacks', 'தின்பண்�x�"்�"ள்', 1, 1),
  ('cat-sweets', 'sweets', 'Sweets', '�!னிப்பு�"ள்', 2, 1);

INSERT OR IGNORE INTO products (id, slug, name, name_ta, description, description_ta, category_id, price_paise, regular_price_paise, image_url, is_available, sort_order, tags, is_featured) VALUES
  ('p-murukku', 'murukku', 'Murukku', 'முறு�"்�"ு', 'Crisp sesame murukku', '', 'cat-snacks', 8000, 7500, '/images/murukku.jpg', 1, 1, '["bestseller"]', 1),
  ('p-laddu', 'laddu', 'Laddu', 'ல�x்�xு', 'Fresh gram flour laddu', '', 'cat-sweets', 12000, NULL, '/images/laddu.jpg', 1, 2, '["festive"]', 1),
  ('p-cake', 'cake', 'Celebration Cake', '�"�!�"்', 'Odd-paise demo price for rounding checks', '', 'cat-sweets', 200009, NULL, '/images/chocolate-cake.jpg', 1, 3, '[]', 0);

INSERT OR IGNORE INTO offers (id, title, title_ta, description, audience, kind, percent_bps, flat_off_paise, product_ids, starts_at, ends_at, is_active, banner_image_url, sort_order) VALUES
  ('o-public-10', 'Ten percent off', 'பத்து �aதவ௬தம்', 'Public introductory offer', 'public', 'percent', 1000, NULL, '[]', 1704067200000, 4102444800000, 1, '', 1),
  ('o-regular-500', 'Member laddu offer', '�0றுப்பினர் �aலு�"��', 'Flat off on laddu for regulars', 'regular', 'flat', NULL, 500, '["p-laddu"]', 1704067200000, 4102444800000, 1, '', 2);

INSERT OR IGNORE INTO campaigns (id, name, slug, status, published_at, published_by, starts_at, ends_at, theme, hero, sections, version, updated_at) VALUES
  ('camp-demo', 'Demo festival', 'demo-festival', 'draft', NULL, NULL, 1704067200000, 4102444800000,
   '{"primary":"#8b1e2d","accent":"#d98e04","surface":"#fff9ef","onSurface":"#2b1a12"}',
   '{"title":"Festival at Mother India","subtitle":"Fresh from the counter","imageUrl":"/images/diya.jpg","ctaLabel":"See the menu","ctaHref":"/menu"}',
   '[]', 1, 1764604800000);
