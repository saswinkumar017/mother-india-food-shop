-- Refresh the built-in New Year 2027 campaign to the Midnight & Gold
-- teal/gold palette and copy. Status is intentionally untouched so the
-- publish/unpublish toggle remains the single switch.
UPDATE campaigns
SET name = 'New Year 2027 - Midnight & Gold',
    theme = '{"primary":"#184B4E","accent":"#E9C47E","surface":"#102C32","onSurface":"#FFF4D7"}',
    hero = '{"title":"A sweeter new beginning.","subtitle":"Midnight & Gold · New Year 2027","imageUrl":"","ctaLabel":"Explore the counter","ctaHref":"/menu"}',
    sections = '[{"type":"splash","title":"New Year 2027 Midnight & Gold launch screen"},{"type":"textBlock","title":"Midnight & Gold","body":"Celebrate the little joys. Share something freshly baked."}]',
    updated_at = 1767225600000
WHERE id = 'camp-new-year-2027-midnight' AND slug = 'new-year-2027-midnight';
