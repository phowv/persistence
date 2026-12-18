ALTER TABLE photo.photo
ADD COLUMN likes_count BIGINT NOT NULL DEFAULT 0;

UPDATE photo.photo AS p
SET likes_count = (
    SELECT COUNT(*)
    FROM photo.photo_likes pl
    WHERE pl.photo_uuid = p.photo_uuid
);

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
    COALESCE(p.likes_count, 0) AS likes_count,
    TRUE AS is_available,
    p.created_at,
    COALESCE(p.modified_date, p.created_at) AS updated_at,
    p.took_at
FROM photo.photo p
JOIN users.users u ON u.user_uuid = p.owner_uuid
WHERE p.access_level = 'public'
  AND u.is_active = TRUE;

DROP VIEW IF EXISTS ml_export.likes;
DROP TABLE photo.photo_likes;
