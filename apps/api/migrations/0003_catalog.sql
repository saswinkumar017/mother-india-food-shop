-- Full synthetic catalogue for the Mother India storefront.
-- Replaces the three-product demo seed with the shop's counter menu.
-- Run once after 0002_seed.sql; existing orders keep their item snapshots.

INSERT INTO settings (id, payload, version, updated_at) VALUES ('shop', '{"name":"Mother India Food Shop","phone":"+91 431 000 0000","address":"Woraiyur, Tiruchirappalli, Tamil Nadu 620003","hours":"Daily, 8:00 AM - 9:00 PM","mapUrl":"https://maps.google.com/?q=Woraiyur+Tiruchirappalli+Mother+India+Food+Shop","appDownloadUrl":"/app","whatsappNumber":"914310000000","discountRateBps":1000,"creditLimitPaise":500000,"defaultTheme":{"primary":"#7e1d2d","accent":"#d99a1e","surface":"#fbf3e3","onSurface":"#2a1a13"}}', 1, 1764604800000)
  ON CONFLICT(id) DO UPDATE SET payload = excluded.payload, version = settings.version + 1, updated_at = excluded.updated_at;

DELETE FROM offers;
DELETE FROM products;
DELETE FROM categories;

INSERT INTO categories (id, slug, name, name_ta, sort_order, is_active) VALUES
  ('cat-sweets', 'sweets', 'Sweets', 'இனிப்புகள்', 1, 1),
  ('cat-halwa', 'halwa', 'Halwa Family', 'அல்வா வகைகள்', 2, 1),
  ('cat-savouries', 'savouries', 'Murukku & Savouries', 'முறுக்கு & கார வகைகள்', 3, 1),
  ('cat-bakery', 'bakery', 'Bakery', 'பேக்கரி', 4, 1);

INSERT INTO products (id, slug, name, name_ta, description, description_ta, category_id, price_paise, regular_price_paise, image_url, is_available, sort_order, tags, is_featured) VALUES
  ('sweet-bread-320', 'sweet-bread-320', 'Sweet Bread 320 g', 'இனிப்பு பிரெட் 320 கி', 'Soft, lightly sweet milk bread baked each morning.', '', 'cat-bakery', 5500, 5000, '/images/bread-loaf.jpg', 1, 1, '["bread"]', 0),
  ('wheat-bread-320', 'wheat-bread-320', 'Wheat Bread 320 g', 'கோதுமை பிரெட் 320 கி', 'Whole wheat sandwich bread with a soft crumb.', '', 'cat-bakery', 5500, 5000, '/images/wheat-bread.jpg', 1, 2, '["bread"]', 0),
  ('salt-bread-320', 'salt-bread-320', 'Salt Bread 320 g', 'உப்பு பிரெட் 320 கி', 'Savoury pull-apart bread for tea and breakfast.', '', 'cat-bakery', 5500, 5000, '/images/bread-loaf.jpg', 1, 3, '["bread"]', 0),
  ('coconut-bun-300', 'coconut-bun-300', 'Coconut Bun 300 g', 'தேங்காய் பன் 300 கி', 'Pillowy buns filled with fresh coconut and cardamom.', '', 'cat-bakery', 6500, 5900, '/images/coconut-bun.jpg', 1, 4, '["bun"]', 0),
  ('badam-butter-biscuit', 'badam-butter-biscuit', 'Badam Butter Biscuit', 'பாதாம் வெண்ணெய் பிஸ்கட்', 'Crumbly butter biscuit studded with roasted almonds.', '', 'cat-bakery', 13000, 11700, '/images/butter-biscuits.jpg', 1, 5, '["biscuit"]', 1),
  ('pista-butter-biscuit', 'pista-butter-biscuit', 'Pista Butter Biscuit', 'பிஸ்தா வெண்ணெய் பிஸ்கட்', 'Butter biscuit with pistachio and a pinch of salt.', '', 'cat-bakery', 13000, 11700, '/images/butter-biscuits.jpg', 1, 6, '["biscuit"]', 0),
  ('ghee-biscuit', 'ghee-biscuit', 'Ghee Biscuit', 'நெய் பிஸ்கட்', 'Short, rich biscuit made with pure ghee.', '', 'cat-bakery', 13000, 11700, '/images/butter-biscuits.jpg', 1, 7, '["biscuit"]', 0),
  ('butter-coconut-biscuit', 'butter-coconut-biscuit', 'Butter Coconut Biscuit', 'வெண்ணெய் தேங்காய் பிஸ்கட்', 'Butter biscuit with toasted coconut through the dough.', '', 'cat-bakery', 13000, 11700, '/images/butter-biscuits.jpg', 1, 8, '["biscuit"]', 0),
  ('special-coconut-biscuit', 'special-coconut-biscuit', 'Special Coconut Biscuit', 'ஸ்பெஷல் தேங்காய் பிஸ்கட்', 'The counter favourite: crisp edges, coconut centre.', '', 'cat-bakery', 12000, 10800, '/images/cookies.jpg', 1, 9, '["biscuit"]', 0),
  ('butter-salt-biscuit', 'butter-salt-biscuit', 'Butter Salt Biscuit', 'வெண்ணெய் உப்பு பிஸ்கட்', 'Salty butter biscuit, made for evening coffee.', '', 'cat-bakery', 13000, 11700, '/images/butter-biscuits.jpg', 1, 10, '["biscuit"]', 0),
  ('chocolate-cream-cake-piece', 'chocolate-cream-cake-piece', 'Chocolate Fresh Cream Cake', 'சாக்லேட் ஃப்ரெஷ் க்ரீம் கேக்', 'A single slice of chocolate sponge and fresh cream.', '', 'cat-bakery', 6000, 5400, '/images/chocolate-cake.jpg', 1, 11, '["cake"]', 1),
  ('chocolate-ice-cake-kg', 'chocolate-ice-cake-kg', 'Chocolate Fresh Cream Ice Cake', 'சாக்லேட் ஐஸ் கேக்', 'Whole chocolate ice cake, finished to order.', '', 'cat-bakery', 80000, 72000, '/images/chocolate-cake.jpg', 1, 12, '["cake"]', 0),
  ('white-cream-cake-piece', 'white-cream-cake-piece', 'White Fresh Cream Cake', 'ஒயிட் ஃப்ரெஷ் க்ரீம் கேக்', 'Vanilla sponge layered with light fresh cream.', '', 'cat-bakery', 6000, 5400, '/images/white-cake.jpg', 1, 13, '["cake"]', 0),
  ('white-ice-cake-kg', 'white-ice-cake-kg', 'White Fresh Cream Ice Cake', 'ஒயிட் ஐஸ் கேக்', 'Whole vanilla ice cake for celebrations.', '', 'cat-bakery', 80000, 72000, '/images/white-cake.jpg', 1, 14, '["cake"]', 0),
  ('red-velvet-piece', 'red-velvet-piece', 'Red Velvet Cake', 'ரெட் வெல்வெட் கேக்', 'Red velvet slice with a cream cheese finish.', '', 'cat-bakery', 7000, 6300, '/images/red-velvet-cake.jpg', 1, 15, '["cake"]', 0),
  ('red-velvet-kg', 'red-velvet-kg', 'Red Velvet Ice Cake', 'ரெட் வெல்வெட் ஐஸ் கேக்', 'Whole red velvet ice cake, chilled and ready.', '', 'cat-bakery', 90000, 81000, '/images/red-velvet-cake.jpg', 1, 16, '["cake"]', 0),
  ('butter-cream-cake-kg', 'butter-cream-cake-kg', 'Butter Cream Cake', 'பட்டர் க்ரீம் கேக்', 'Classic butter cream cake in the design of your choice.', '', 'cat-bakery', 50000, 45000, '/images/white-cake.jpg', 1, 17, '["cake"]', 0),
  ('butter-rusk', 'butter-rusk', 'Butter Rusk', 'பட்டர் ரஸ்க்', 'Twice-baked rusk with real butter, perfect with tea.', '', 'cat-bakery', 9000, 8100, '/images/rusk.jpg', 1, 18, '["rusk"]', 0),
  ('wheat-rusk', 'wheat-rusk', 'Wheat Rusk', 'கோதுமை ரஸ்க்', 'Whole wheat rusk, crisp and lightly sweet.', '', 'cat-bakery', 9000, 8100, '/images/rusk.jpg', 1, 19, '["rusk"]', 0),
  ('bread-crumbs', 'bread-crumbs', 'Bread Crumbs', 'பிரட் க்ரம்ஸ்', 'Oven-dried crumbs for cutlets and coatings.', '', 'cat-bakery', 12000, 10800, '/images/rusk.jpg', 1, 20, '["rusk"]', 0),
  ('biryani-bread-rusk', 'biryani-bread-rusk', 'Biryani Bread Rusk', 'பிரியாணி பிரட் ரஸ்க்', 'The sturdy rusk that holds up to hot biryani.', '', 'cat-bakery', 10000, 9000, '/images/rusk.jpg', 1, 21, '["rusk"]', 0),
  ('khoa-bun', 'khoa-bun', 'Butter Milk Khoa Bun', 'பட்டர் மில்க் கோவா பன்', 'Soft bun enriched with khoa and a brush of butter.', '', 'cat-bakery', 4500, 4100, '/images/coconut-bun.jpg', 1, 22, '["bun"]', 0),
  ('butter-jam-bun', 'butter-jam-bun', 'Bun Butter Jam', 'பன் பட்டர் ஜாம்', 'School-holiday favourite: bun, butter, sweet jam.', '', 'cat-bakery', 4500, 4100, '/images/coconut-bun.jpg', 1, 23, '["bun"]', 0),
  ('veg-puff', 'veg-puff', 'Veg Puffs', 'வெஜ் பப்ஸ்', 'Flaky puff filled with spiced potato and peas.', '', 'cat-bakery', 2300, 2100, '/images/veg-puff.jpg', 1, 24, '["hot"]', 1),
  ('egg-puff', 'egg-puff', 'Egg Puffs', 'எக் பப்ஸ்', 'Flaky puff wrapped around a masala egg.', '', 'cat-bakery', 2500, 2300, '/images/egg-puff.jpg', 1, 25, '["hot"]', 0),
  ('special-mixture-sheet', 'special-mixture-sheet', 'Special Mixture', 'ஸ்பெஷல் மிக்சர்', 'House mixture with peanuts, sev, curry leaf and boondi.', '', 'cat-savouries', 12000, 10800, '/images/mixture.jpg', 1, 26, '["mixture"]', 1),
  ('pepper-sev', 'pepper-sev', 'Special Pepper Sev', 'ஸ்பெஷல் மிளகு சேவ்', 'Fine sev tossed with cracked pepper and salt.', '', 'cat-savouries', 12000, 10800, '/images/pepper-sev.jpg', 1, 27, '["sev"]', 0),
  ('omum-sev', 'omum-sev', 'Special Omum Sev', 'ஸ்பெஷல் ஓமம் சேவ்', 'Ajwain-scented sev with a clean, savoury crunch.', '', 'cat-savouries', 10000, 9000, '/images/pepper-sev.jpg', 1, 28, '["sev"]', 0),
  ('regular-mixture-sheet', 'regular-mixture-sheet', 'Regular Mixture', 'ரெகுலர் மிக்சர்', 'The everyday mixture, kept simple and crisp.', '', 'cat-savouries', 10000, 9000, '/images/mixture.jpg', 1, 29, '["mixture"]', 0),
  ('butter-elladai', 'butter-elladai', 'Butter Elladai', 'பட்டர் எள்ளடை', 'Sesame-rich elladai pressed thin and fried crisp.', '', 'cat-savouries', 12000, 10800, '/images/murukku.jpg', 1, 30, '["murukku"]', 0),
  ('home-murukku', 'home-murukku', 'Home Murukku', 'வீட்டு முறுக்கு', 'Hand-twisted rice and lentil murukku, small batch.', '', 'cat-savouries', 12000, 10800, '/images/murukku.jpg', 1, 31, '["murukku"]', 1),
  ('rippon-pakkoda', 'rippon-pakkoda', 'Butter Rippon Pakkoda', 'பட்டர் ரிப்பன் பக்கோடா', 'Ribbon pakkoda with butter for a softer bite.', '', 'cat-savouries', 10000, 9000, '/images/pakoda.jpg', 1, 32, '["pakkoda"]', 0),
  ('onion-pakkoda', 'onion-pakkoda', 'Homely Onion Pakkoda', 'வெங்காய பக்கோடா', 'Onion-heavy pakkoda, fried dark and crisp.', '', 'cat-savouries', 10000, 9000, '/images/pakoda.jpg', 1, 33, '["pakkoda"]', 0),
  ('cashew-pakkoda', 'cashew-pakkoda', 'Cashew Pakkoda', 'முந்திரி பக்கோடா', 'Savoury clusters generously loaded with cashews.', '', 'cat-savouries', 20000, 18000, '/images/pakoda.jpg', 1, 34, '["pakkoda"]', 0),
  ('ashoka-halwa', 'ashoka-halwa', 'Special Ashoka Halwa', 'ஸ்பெஷல் அசோகா அல்வா', 'Wheat, moong dal and ghee cooked down to a glossy halwa.', '', 'cat-halwa', 14000, 12600, '/images/halwa-wheat.jpg', 1, 35, '["halwa"]', 1),
  ('wheat-halwa-sheet', 'wheat-halwa-sheet', 'Special Wheat Halwa', 'ஸ்பெஷல் கோதுமை அல்வா', 'Slow-cooked wheat halwa with cashew and ghee.', '', 'cat-halwa', 14000, 12600, '/images/halwa-wheat.jpg', 1, 36, '["halwa"]', 0),
  ('carrot-halwa-sheet', 'carrot-halwa-sheet', 'Special Carrot Halwa', 'ஸ்பெஷல் கேரட் அல்வா', 'Carrot, milk and ghee reduced until deep orange.', '', 'cat-halwa', 14000, 12600, '/images/halwa-carrot.jpg', 1, 37, '["halwa"]', 1),
  ('moong-dal-halwa', 'moong-dal-halwa', 'Moong Dal Halwa', 'பாசிப்பயறு அல்வா', 'Roasted moong dal and ghee, cooked to a golden crumb.', '', 'cat-halwa', 14000, 12600, '/images/halwa-moong.jpg', 1, 38, '["halwa"]', 0),
  ('badam-halwa', 'badam-halwa', 'Badam Halwa', 'பாதாம் அல்வா', 'Almond-rich halwa with raisins and a little ghee.', '', 'cat-halwa', 16000, 14400, '/images/halwa-badam.jpg', 1, 39, '["halwa"]', 1),
  ('ghee-mysore-pak', 'ghee-mysore-pak', 'Ghee Mysore Pak', 'நெய் மைசூர் பாக்', 'Soft, ghee-rich Mysore pak made fresh every morning.', '', 'cat-sweets', 11500, 10400, '/images/mysore-pak.jpg', 1, 40, '["ghee","sweet"]', 1),
  ('diwali-laddu', 'diwali-laddu', 'Festive Laddu', 'பண்டிகை லட்டு', 'Hand-rolled laddu with roasted gram and cardamom.', '', 'cat-sweets', 9000, 8100, '/images/laddu.jpg', 1, 41, '["festive","laddu"]', 1),
  ('mini-jangiri', 'mini-jangiri', 'Mini Jangiri', 'மினி ஜாங்கிரி', 'Small urad dal jangiri soaked in cardamom syrup.', '', 'cat-sweets', 13000, 11700, '/images/jangiri.jpg', 1, 42, '["sweet"]', 0),
  ('regular-laddu', 'regular-laddu', 'Regular Laddu', 'லட்டு', 'The counter laddu: gram flour, sugar and ghee.', '', 'cat-sweets', 13000, 11700, '/images/laddu.jpg', 1, 43, '["laddu"]', 0),
  ('moti-laddu', 'moti-laddu', 'Moti Laddu', 'மோதி லட்டு', 'Pearl-sized boondi laddu with a soft, syrupy centre.', '', 'cat-sweets', 15000, 13500, '/images/laddu.jpg', 1, 44, '["laddu"]', 0),
  ('mini-chandrakala', 'mini-chandrakala', 'Mini Chandrakala', 'மினி சந்திரகலா', 'Sweet crescent stuffed with khoa and nuts.', '', 'cat-sweets', 15000, 13500, '/images/chandrakala.jpg', 1, 45, '["sweet"]', 0),
  ('jalebi', 'jalebi', 'Fresh Jalebi', 'ஜிலேபி', 'Crisp, syrup-soaked jalebi made through the day.', '', 'cat-sweets', 8000, 7200, '/images/hero-jalebi.jpg', 1, 46, '["festive","jalebi"]', 1),
  ('special-cookies', 'special-cookies', 'Special Cookies', 'ஸ்பெஷல் குக்கீஸ்', 'Buttery bakery cookies baked in small batches.', '', 'cat-sweets', 10000, 9000, '/images/cookies.jpg', 1, 47, '["bakery","cookie"]', 0),
  ('rose-milk', 'rose-milk', 'Ice Cold Rose Milk', 'ரோஸ் மில்க்', 'Chilled milk with rose syrup, served over ice.', '', 'cat-sweets', 5000, 4500, '/images/rose-milk.jpg', 1, 48, '["drink"]', 0),
  ('pista-milk', 'pista-milk', 'Ice Cold Pista Milk', 'பிஸ்தா மில்க்', 'Chilled pistachio milk, lightly sweet.', '', 'cat-sweets', 5000, 4500, '/images/pista-milk.jpg', 1, 49, '["drink"]', 0),
  ('vanilla-milk', 'vanilla-milk', 'Ice Cold Vanilla Milk', 'வெனிலா மில்க்', 'Cold vanilla milk for a hot afternoon.', '', 'cat-sweets', 5000, 4500, '/images/vanilla-milk.jpg', 1, 50, '["drink"]', 0),
  ('chocolate-milk', 'chocolate-milk', 'Ice Cold Chocolate Milk', 'சாக்லேட் மில்க்', 'Rich chocolate milk, shaken and served cold.', '', 'cat-sweets', 5000, 4500, '/images/chocolate-milk.jpg', 1, 51, '["drink"]', 0),
  ('badam-milk', 'badam-milk', 'Ice Cold Badam Milk', 'பாதாம் மில்க்', 'Almond milk with saffron and cardamom.', '', 'cat-sweets', 5000, 4500, '/images/badam-milk.jpg', 1, 52, '["drink"]', 0);

INSERT INTO offers (id, title, title_ta, description, audience, kind, percent_bps, flat_off_paise, product_ids, starts_at, ends_at, is_active, banner_image_url, sort_order) VALUES
  ('o-festival-public', 'Festival sweetness', 'பண்டிகை இனிப்பு', '10% off our sweet counter through the festival season.', 'public', 'percent', 1000, NULL, '["ghee-mysore-pak","diwali-laddu","mini-jangiri","regular-laddu","moti-laddu","mini-chandrakala","jalebi","special-cookies","rose-milk","pista-milk","vanilla-milk","chocolate-milk","badam-milk"]', 1704067200000, 4102444800000, 1, '/images/hero-festive-sweets.jpg', 1),
  ('o-bakery-morning', 'Bakery morning', 'பேக்கரி காலை சலுகை', 'Rs 10 off every rusk and bread loaf before noon.', 'public', 'flat', NULL, 1000, '["sweet-bread-320","wheat-bread-320","salt-bread-320","butter-rusk","wheat-rusk","bread-crumbs","biryani-bread-rusk"]', 1704067200000, 4102444800000, 1, '/images/rusk.jpg', 2),
  ('o-regular-halwa', 'Regulars'' halwa treat', 'அல்வா விசேஷம்', 'An extra 5% on the halwa family, just for regulars.', 'regular', 'percent', 500, NULL, '["ashoka-halwa","wheat-halwa-sheet","carrot-halwa-sheet","moong-dal-halwa","badam-halwa"]', 1704067200000, 4102444800000, 1, '/images/halwa-carrot.jpg', 3),
  ('o-regular-mysore', 'Mysore pak for members', 'மைசூர் பாக் சலுகை', 'Rs 15 off a 250 g pack of ghee Mysore pak.', 'regular', 'flat', NULL, 1500, '["ghee-mysore-pak"]', 1704067200000, 4102444800000, 1, '/images/mysore-pak.jpg', 4),
  ('o-regular-cake', 'Cake for the table', 'கேக் விசேஷம்', '5% off whole cakes, for regular customers.', 'regular', 'percent', 500, NULL, '["chocolate-cream-cake-piece","chocolate-ice-cake-kg","white-cream-cake-piece","white-ice-cake-kg","red-velvet-piece","red-velvet-kg","butter-cream-cake-kg"]', 1704067200000, 4102444800000, 1, '/images/chocolate-cake.jpg', 5);

DELETE FROM campaigns;
INSERT INTO campaigns (id, name, slug, status, published_at, published_by, starts_at, ends_at, theme, hero, sections, version, updated_at) VALUES
  ('camp-festival', 'Festival of sweets', 'festival-of-sweets', 'published', 1764604800000, 'seed', 1704067200000, 4102444800000, '{"primary":"#7e1d2d","accent":"#d99a1e","surface":"#fbf3e3","onSurface":"#fff8e7"}', '{"title":"A little sweetness, every day","subtitle":"Halwa, mysore pak and murukku, made fresh at our counter.","imageUrl":"/images/hero-festive-sweets.jpg","ctaLabel":"See the menu","ctaHref":"/menu"}', '[{"type":"productCarousel","title":"From the counter","productIds":["ghee-mysore-pak","carrot-halwa-sheet","home-murukku","jalebi"]},{"type":"offerGrid","title":"For everyone","offerIds":["o-festival-public","o-bakery-morning"]},{"type":"regularOffers","title":"Extra for regulars"},{"type":"textBlock","title":"The privilege card","body":"Regular customers settle monthly and get 10% off the full outstanding balance."},{"type":"banner","title":"Get the app","imageUrl":"/images/shop-counter.jpg","href":"/app"}]', 1, 1764604800000),
  ('camp-bakery', 'Morning bakery', 'morning-bakery', 'draft', NULL, NULL, 1704067200000, 4102444800000, '{"primary":"#7e1d2d","accent":"#d99a1e","surface":"#fbf3e3","onSurface":"#fff8e7"}', '{"title":"Warm from the oven","subtitle":"Breads, rusks and puffs, baked before the shutters open.","imageUrl":"/images/shop-counter.jpg","ctaLabel":"See the menu","ctaHref":"/menu"}', '[{"type":"productCarousel","title":"Morning bakes","productIds":["sweet-bread-320","butter-rusk","veg-puff","egg-puff"]},{"type":"offerGrid","title":"Before noon","offerIds":["o-bakery-morning"]},{"type":"textBlock","title":"Baked here, daily","body":"Our bakery runs on the same morning schedule as the sweet counter."}]', 1, 1764604800000);

-- Verification: 4 categories, 52 products, 5 offers, 2 campaigns.
SELECT (SELECT COUNT(*) FROM categories) AS categories, (SELECT COUNT(*) FROM products) AS products, (SELECT COUNT(*) FROM offers) AS offers, (SELECT COUNT(*) FROM campaigns) AS campaigns;
