-- Campaign media uploaded from the admin app (hero and banner images).
-- Images are kept in D1 as compressed blobs (the mobile editor resizes before
-- upload) and served by the Worker's public GET /api/v1/media/:id route.
CREATE TABLE IF NOT EXISTS media (
  id           TEXT PRIMARY KEY,
  content_type TEXT NOT NULL CHECK (content_type IN ('image/jpeg', 'image/png', 'image/webp')),
  size         INTEGER NOT NULL,
  data         BLOB NOT NULL,
  created_by   TEXT NOT NULL,
  created_at   INTEGER NOT NULL
);
