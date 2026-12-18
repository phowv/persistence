CREATE TABLE photo.photo_likes (
    user_uuid UUID NOT NULL REFERENCES users.users(user_uuid) ON DELETE CASCADE,
    photo_uuid UUID NOT NULL REFERENCES photo.photo(photo_uuid) ON DELETE CASCADE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    PRIMARY KEY (user_uuid, photo_uuid)
);

CREATE INDEX idx_photo_likes_photo_uuid
    ON photo.photo_likes(photo_uuid);

CREATE OR REPLACE VIEW ml_export.items
WITH (security_barrier = true) AS
SELECT
    p.photo_uuid AS photo_id,
    u.ml_user_id AS owner_id,
    COALESCE(p.title, '') AS title,
    COALESCE(p.description, '') AS description,
    ARRAY(
        SELECT DISTINCT t.tag_name
        FROM photo.photo_tags pt
        JOIN photo.tag t ON t.tag_uuid = pt.tag_uuid
        WHERE pt.photo_uuid = p.photo_uuid
          AND t.tag_name IS NOT NULL
        ORDER BY t.tag_name
    ) AS tags,
    p.owner_uuid::TEXT AS bucket_name,
    COALESCE(NULLIF(p.medium_filename, ''), p.filename) AS object_key,
    (
        SELECT COUNT(*)
        FROM photo.photo_likes pl
        WHERE pl.photo_uuid = p.photo_uuid
    ) AS likes_count,
    TRUE AS is_available,
    p.created_at,
    COALESCE(p.modified_date, p.created_at) AS updated_at,
    p.took_at
FROM photo.photo p
JOIN users.users u ON u.user_uuid = p.owner_uuid
WHERE p.access_level = 'public'
  AND u.is_active = TRUE;

ALTER TABLE photo.photo
DROP COLUMN likes_count;

CREATE VIEW ml_export.likes
WITH (security_barrier = true) AS
SELECT
    u.ml_user_id AS user_id,
    pl.photo_uuid AS photo_id,
    pl.created_at
FROM photo.photo_likes pl
JOIN users.users u ON u.user_uuid = pl.user_uuid
JOIN ml_export.items i ON i.photo_id = pl.photo_uuid
WHERE u.is_active = TRUE;
