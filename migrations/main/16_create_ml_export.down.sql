DROP TRIGGER trg_sync_ml_session ON sessions.sessions;

DROP FUNCTION users.sync_ml_session();

DROP VIEW ml_export.sessions;

DROP TABLE users.ml_sessions;

DROP VIEW ml_export.users;

DROP VIEW ml_export.items;

ALTER TABLE users.users
DROP COLUMN ml_user_id;
