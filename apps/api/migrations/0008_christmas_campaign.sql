-- Christmas campaign with a campaign launch screen.
-- Draft on purpose: the owner publishes it when the season starts, which also
-- switches every customer surface to its evergreen palette.
INSERT OR IGNORE INTO campaigns
  (id, name, slug, status, published_at, published_by, starts_at, ends_at, theme, hero, sections, version, updated_at)
VALUES
  ('camp-christmas', 'Christmas at the counter', 'christmas-at-the-counter', 'draft', NULL, NULL,
   1796083200000, 1799193600000,
   '{"primary":"#0B3D2E","accent":"#D4AF37","surface":"#14503C","onSurface":"#FBF3E3"}',
   '{"title":"Christmas at the counter","subtitle":"Plum cake, rose cookies and warm wishes from our family to yours.","imageUrl":"/images/hero-festive-sweets.jpg","ctaLabel":"See the menu","ctaHref":"/menu"}',
   '[{"type":"splash","title":"Christmas launch screen"},{"type":"textBlock","title":"Christmas at the counter","body":"Plum cake, rose cookies and festival sweets, made fresh through the season."}]',
   1, 1764604800000);
