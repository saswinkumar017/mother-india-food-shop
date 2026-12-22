-- Catalogue image correction. The old cookies.jpg asset is a tea/jalebi scene,
-- not cookies; reuse the authentic butter-biscuits photo already bundled for
-- the other counter biscuits until dedicated artwork is supplied. Local only
-- until the owner reviews and applies it.
UPDATE products
SET image_url = '/images/butter-biscuits.jpg'
WHERE id IN ('special-coconut-biscuit', 'special-cookies');
