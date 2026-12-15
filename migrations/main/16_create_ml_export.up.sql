ALTER TABLE users.users
ADD COLUMN ml_user_id UUID NOT NULL
DEFAULT gen_random_uuid() UNIQUE;

CREATE VIEW ml_export.users
WITH (security_barrier = true) AS
SELECT
    ml_user_id AS user_id,
    created_at,
    is_active
FROM users.users;

CREATE TABLE users.ml_sessions (
    session_uuid UUID PRIMARY KEY,
    user_ml_id UUID NOT NULL REFERENCES users.users(ml_user_id) ON DELETE CASCADE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX idx_ml_sessions_user_ml_id
    ON users.ml_sessions (user_ml_id);

CREATE VIEW ml_export.sessions
WITH (security_barrier = true) AS
SELECT
    session_uuid AS session_id,
    user_ml_id AS user_id
FROM users.ml_sessions;

CREATE FUNCTION users.sync_ml_session()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    INSERT INTO users.ml_sessions (
        session_uuid,
        user_ml_id
    )
    SELECT
        NEW.session_uuid,
        u.ml_user_id
    FROM users.users u
    WHERE u.user_uuid = NEW.user_uuid
    ON CONFLICT (session_uuid) DO NOTHING;

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_sync_ml_session
AFTER INSERT ON sessions.sessions
FOR EACH ROW
EXECUTE FUNCTION users.sync_ml_session();

INSERT INTO users.ml_sessions (
    session_uuid,
    user_ml_id
)
SELECT
    s.session_uuid,
    u.ml_user_id
FROM sessions.sessions s
JOIN users.users u ON u.user_uuid = s.user_uuid
ON CONFLICT (session_uuid) DO NOTHING;

CREATE VIEW ml_export.items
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
