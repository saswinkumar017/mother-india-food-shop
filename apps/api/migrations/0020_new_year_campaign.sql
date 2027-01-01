-- Built-in New Year 2027 Midnight campaign.
-- Static app-side campaign: seeded as a draft so the owner can only publish or
-- unpublish it. The schedule window is wide on purpose because the campaign
-- has no schedule editor; the publish/unpublish toggle is the single switch.
INSERT OR IGNORE INTO campaigns
  (id, name, slug, status, published_at, published_by, starts_at, ends_at, theme, hero, sections, version, updated_at)
VALUES
  ('camp-new-year-2027-midnight', 'New Year 2027 - Midnight at the Counter', 'new-year-2027-midnight',
   'draft', NULL, NULL, 1735689600000, 4102444800000,
   '{"primary":"#4C111C","accent":"#F3CF92","surface":"#190D10","onSurface":"#FFF3DF"}',
   '{"title":"Happy New Year 2027","subtitle":"Midnight at the Counter","imageUrl":"","ctaLabel":"See the menu","ctaHref":"/menu"}',
   '[{"type":"splash","title":"New Year 2027 launch screen"},{"type":"textBlock","title":"Midnight at the Counter","body":"A sweet start to 2027, fresh from our family to yours."}]',
   1, 1767225600000);
