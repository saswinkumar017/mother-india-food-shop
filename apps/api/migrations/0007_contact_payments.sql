-- Owner-published contact and payment details. These are public business
-- data, not secrets: they appear on the visit screen and in the UPI intent.
UPDATE settings
SET payload = json_set(
  payload,
  '$.whatsappNumber', '8667834495',
  '$.upiId', 'uvijayaragavan03@okaxis'
)
WHERE id = 'shop';
