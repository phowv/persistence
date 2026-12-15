\set ON_ERROR_STOP on
\set ECHO none

\getenv admin_user POSTGRES_ADMIN_USER

\getenv main_db POSTGRES_DB
\getenv main_user POSTGRES_USER
\getenv main_password POSTGRES_PASSWORD

\getenv photos_ml_view_user POSTGRES_PHOTOS_ML_VIEW_USER
\getenv photos_ml_view_password POSTGRES_PHOTOS_ML_VIEW_PASSWORD

\getenv analytics_db POSTGRES_ANALYTICS_DB
\getenv analytics_user POSTGRES_ANALYTICS_USER
\getenv analytics_password POSTGRES_ANALYTICS_PASSWORD
\getenv analytics_view_user POSTGRES_ANALYTICS_VIEW_USER
\getenv analytics_view_password POSTGRES_ANALYTICS_VIEW_PASSWORD

\getenv ml_db POSTGRES_ML_DB
\getenv ml_user POSTGRES_ML_USER
\getenv ml_password POSTGRES_ML_PASSWORD
\getenv ml_view_user POSTGRES_ML_VIEW_USER
\getenv ml_view_password POSTGRES_ML_VIEW_PASSWORD

SELECT pg_advisory_lock(724019);

SELECT (
    current_database() = 'postgres'
    AND current_user = :'admin_user'
    AND (
        SELECT count(DISTINCT name) = 3
            AND bool_and(name ~ '^[a-zA-Z0-9_]{1,63}$')
            AND bool_and(name NOT IN ('postgres', 'template0', 'template1'))
        FROM (VALUES (:'main_db'), (:'analytics_db'), (:'ml_db')) AS databases(name)
    )
    AND (
        SELECT count(DISTINCT name) = 7
            AND bool_and(octet_length(name) BETWEEN 1 AND 63)
            AND bool_and(btrim(name) <> '')
            AND bool_and(name !~ '^pg_')
        FROM (
            VALUES
                (:'admin_user'),
                (:'main_user'),
                (:'photos_ml_view_user'),
                (:'analytics_user'),
                (:'analytics_view_user'),
                (:'ml_user'),
                (:'ml_view_user')
        ) AS roles(name)
    )
) AS valid_config
\gset

\if :valid_config
\else
    DO $$ BEGIN
        RAISE EXCEPTION 'Invalid provisioning configuration';
    END $$;
\endif

SELECT format(
    'CREATE ROLE %I WITH LOGIN PASSWORD %L NOSUPERUSER NOCREATEDB NOCREATEROLE NOREPLICATION NOBYPASSRLS',
    name,
    password
)
FROM (
    VALUES
        (:'main_user', :'main_password'),
        (:'photos_ml_view_user', :'photos_ml_view_password'),
        (:'analytics_user', :'analytics_password'),
        (:'analytics_view_user', :'analytics_view_password'),
        (:'ml_user', :'ml_password'),
        (:'ml_view_user', :'ml_view_password')
) AS roles(name, password)
WHERE NOT EXISTS (
    SELECT 1 FROM pg_roles WHERE rolname = roles.name
)
\gexec

SELECT NOT EXISTS (
    SELECT 1
    FROM pg_roles
    WHERE rolname IN (
        :'main_user', :'photos_ml_view_user',
        :'analytics_user', :'analytics_view_user',
        :'ml_user', :'ml_view_user'
    )
    AND (
        rolsuper OR rolcreatedb OR rolcreaterole OR rolreplication
        OR rolbypassrls OR NOT rolcanlogin
    )
) AND NOT EXISTS (
    SELECT 1
    FROM pg_auth_members m
    JOIN pg_roles r ON r.oid = m.member
    WHERE r.rolname = :'photos_ml_view_user'
) AS valid_roles
\gset

\if :valid_roles
\else
    DO $$ BEGIN
        RAISE EXCEPTION 'Existing application roles have incompatible privileges or ML export role has memberships';
    END $$;
\endif

SELECT format('CREATE DATABASE %I OWNER %I', name, :'admin_user')
FROM (VALUES (:'main_db'), (:'analytics_db'), (:'ml_db')) AS databases(name)
WHERE NOT EXISTS (
    SELECT 1 FROM pg_database WHERE datname = databases.name
)
\gexec

SELECT NOT EXISTS (
    SELECT 1 FROM pg_database
    WHERE datname IN (:'main_db', :'analytics_db', :'ml_db')
      AND pg_get_userbyid(datdba) <> :'admin_user'
) AS valid_owners
\gset

\if :valid_owners
\else
    DO $$ BEGIN
        RAISE EXCEPTION 'Existing databases have incompatible owners';
    END $$;
\endif

BEGIN;

REVOKE ALL ON DATABASE :"main_db", :"analytics_db", :"ml_db" FROM PUBLIC;

REVOKE ALL ON DATABASE :"main_db", :"analytics_db", :"ml_db"
FROM :"main_user", :"photos_ml_view_user", :"analytics_user", :"analytics_view_user", :"ml_user", :"ml_view_user";

GRANT CONNECT ON DATABASE :"main_db" TO :"main_user", :"photos_ml_view_user";
GRANT CONNECT ON DATABASE :"analytics_db" TO :"analytics_user", :"analytics_view_user";
GRANT CONNECT ON DATABASE :"ml_db" TO :"ml_user", :"ml_view_user";

COMMIT;

SELECT pg_advisory_unlock(724019);

\connect :main_db

BEGIN;

SELECT pg_advisory_xact_lock(724019);

CREATE SCHEMA IF NOT EXISTS migrate AUTHORIZATION :"admin_user";
CREATE SCHEMA IF NOT EXISTS ml_export AUTHORIZATION :"admin_user";

REVOKE ALL ON SCHEMA public FROM PUBLIC;

ALTER DEFAULT PRIVILEGES FOR ROLE :"admin_user"
GRANT USAGE ON SCHEMAS TO :"main_user";

ALTER DEFAULT PRIVILEGES FOR ROLE :"admin_user"
GRANT SELECT, INSERT, UPDATE, DELETE ON TABLES TO :"main_user";

ALTER DEFAULT PRIVILEGES FOR ROLE :"admin_user"
GRANT USAGE, SELECT ON SEQUENCES TO :"main_user";

SELECT format(
    'GRANT USAGE ON SCHEMA %1$I TO %2$I;
     GRANT SELECT, INSERT, UPDATE, DELETE ON ALL TABLES IN SCHEMA %1$I TO %2$I;
     GRANT USAGE, SELECT ON ALL SEQUENCES IN SCHEMA %1$I TO %2$I;',
    nspname, :'main_user'
)
FROM pg_namespace
WHERE nspname !~ '^pg_'
  AND nspname NOT IN ('information_schema', 'migrate')
\gexec

ALTER DEFAULT PRIVILEGES FOR ROLE :"admin_user"
REVOKE ALL ON SCHEMAS FROM :"photos_ml_view_user";

ALTER DEFAULT PRIVILEGES FOR ROLE :"admin_user"
REVOKE ALL ON TABLES FROM :"photos_ml_view_user";

ALTER DEFAULT PRIVILEGES FOR ROLE :"admin_user"
REVOKE ALL ON SEQUENCES FROM :"photos_ml_view_user";

ALTER DEFAULT PRIVILEGES FOR ROLE :"admin_user"
REVOKE ALL ON SCHEMAS FROM PUBLIC;

SELECT format(
    'ALTER DEFAULT PRIVILEGES FOR ROLE %1$I IN SCHEMA %2$I REVOKE ALL ON TABLES FROM %3$I;
     ALTER DEFAULT PRIVILEGES FOR ROLE %1$I IN SCHEMA %2$I REVOKE ALL ON SEQUENCES FROM %3$I;
     REVOKE ALL ON ALL TABLES IN SCHEMA %2$I FROM %3$I;
     REVOKE ALL ON ALL SEQUENCES IN SCHEMA %2$I FROM %3$I;
     REVOKE ALL ON SCHEMA %2$I FROM PUBLIC, %3$I;',
    :'admin_user', nspname, :'photos_ml_view_user'
)
FROM pg_namespace
WHERE nspname !~ '^pg_'
  AND nspname <> 'information_schema'
\gexec

SELECT NOT EXISTS (
    SELECT 1
    FROM pg_namespace n
    WHERE n.nspname !~ '^pg_'
      AND n.nspname NOT IN ('information_schema', 'ml_export')
      AND (has_schema_privilege(:'photos_ml_view_user', n.oid, 'USAGE')
           OR has_schema_privilege(:'photos_ml_view_user', n.oid, 'CREATE'))
) AND NOT EXISTS (
    SELECT 1
    FROM pg_namespace
    WHERE nspname = 'ml_export'
      AND pg_get_userbyid(nspowner) <> :'admin_user'
) AND NOT EXISTS (
    SELECT 1
    FROM pg_class c
    JOIN pg_namespace n ON n.oid = c.relnamespace
    WHERE n.nspname = 'ml_export'
      AND c.relkind <> 'v'
) AND NOT EXISTS (
    SELECT 1
    FROM pg_proc p
    JOIN pg_namespace n ON n.oid = p.pronamespace
    WHERE n.nspname = 'ml_export'
) AS valid_export
\gset

\if :valid_export
\else
    DO $$ BEGIN
        RAISE EXCEPTION 'Unsafe ML export schema or unexpected source schema access';
    END $$;
\endif

REVOKE ALL ON ALL TABLES IN SCHEMA ml_export FROM PUBLIC;

GRANT USAGE ON SCHEMA ml_export TO :"photos_ml_view_user";
GRANT SELECT ON ALL TABLES IN SCHEMA ml_export TO :"photos_ml_view_user";

ALTER DEFAULT PRIVILEGES FOR ROLE :"admin_user"
IN SCHEMA ml_export
GRANT SELECT ON TABLES TO :"photos_ml_view_user";

REVOKE ALL ON SCHEMA migrate FROM PUBLIC, :"main_user", :"photos_ml_view_user";

SELECT format('REVOKE ALL ON TABLE public.schema_migrations FROM %I, %I',
    :'main_user', :'photos_ml_view_user')
WHERE to_regclass('public.schema_migrations') IS NOT NULL
\gexec

COMMIT;

\connect :analytics_db

BEGIN;

SELECT pg_advisory_xact_lock(724019);

CREATE SCHEMA IF NOT EXISTS migrate AUTHORIZATION :"admin_user";

REVOKE ALL ON SCHEMA public FROM PUBLIC;

ALTER DEFAULT PRIVILEGES FOR ROLE :"admin_user"
GRANT USAGE ON SCHEMAS TO :"analytics_user", :"analytics_view_user";

ALTER DEFAULT PRIVILEGES FOR ROLE :"admin_user"
GRANT INSERT ON TABLES TO :"analytics_user";

ALTER DEFAULT PRIVILEGES FOR ROLE :"admin_user"
GRANT USAGE ON SEQUENCES TO :"analytics_user";

ALTER DEFAULT PRIVILEGES FOR ROLE :"admin_user"
GRANT SELECT ON TABLES TO :"analytics_view_user";

ALTER DEFAULT PRIVILEGES FOR ROLE :"admin_user"
GRANT SELECT ON SEQUENCES TO :"analytics_view_user";

SELECT format(
    'GRANT USAGE ON SCHEMA %1$I TO %2$I, %3$I;
     GRANT INSERT ON ALL TABLES IN SCHEMA %1$I TO %2$I;
     GRANT USAGE ON ALL SEQUENCES IN SCHEMA %1$I TO %2$I;
     GRANT SELECT ON ALL TABLES IN SCHEMA %1$I TO %3$I;
     GRANT SELECT ON ALL SEQUENCES IN SCHEMA %1$I TO %3$I;',
    nspname, :'analytics_user', :'analytics_view_user'
)
FROM pg_namespace
WHERE nspname !~ '^pg_'
  AND nspname NOT IN ('information_schema', 'migrate')
\gexec

REVOKE ALL ON SCHEMA migrate FROM PUBLIC, :"analytics_user", :"analytics_view_user";

SELECT format('REVOKE ALL ON TABLE public.schema_migrations FROM %I, %I',
    :'analytics_user', :'analytics_view_user')
WHERE to_regclass('public.schema_migrations') IS NOT NULL
\gexec

COMMIT;

\connect :ml_db

BEGIN;

SELECT pg_advisory_xact_lock(724019);

CREATE SCHEMA IF NOT EXISTS migrate AUTHORIZATION :"admin_user";

REVOKE ALL ON SCHEMA public FROM PUBLIC;

ALTER DEFAULT PRIVILEGES FOR ROLE :"admin_user"
GRANT USAGE ON SCHEMAS TO :"ml_user", :"ml_view_user";

ALTER DEFAULT PRIVILEGES FOR ROLE :"admin_user"
GRANT SELECT, INSERT, UPDATE, DELETE ON TABLES TO :"ml_user";

ALTER DEFAULT PRIVILEGES FOR ROLE :"admin_user"
GRANT USAGE, SELECT ON SEQUENCES TO :"ml_user";

ALTER DEFAULT PRIVILEGES FOR ROLE :"admin_user"
GRANT SELECT ON TABLES TO :"ml_view_user";

ALTER DEFAULT PRIVILEGES FOR ROLE :"admin_user"
GRANT SELECT ON SEQUENCES TO :"ml_view_user";

SELECT format(
    'GRANT USAGE ON SCHEMA %1$I TO %2$I, %3$I;
     GRANT SELECT, INSERT, UPDATE, DELETE ON ALL TABLES IN SCHEMA %1$I TO %2$I;
     GRANT USAGE, SELECT ON ALL SEQUENCES IN SCHEMA %1$I TO %2$I;
     GRANT SELECT ON ALL TABLES IN SCHEMA %1$I TO %3$I;
     GRANT SELECT ON ALL SEQUENCES IN SCHEMA %1$I TO %3$I;',
    nspname, :'ml_user', :'ml_view_user'
)
FROM pg_namespace
WHERE nspname !~ '^pg_'
  AND nspname NOT IN ('information_schema', 'migrate')
\gexec

REVOKE ALL ON SCHEMA migrate FROM PUBLIC, :"ml_user", :"ml_view_user";

SELECT format('REVOKE ALL ON TABLE public.schema_migrations FROM %I, %I',
    :'ml_user', :'ml_view_user')
WHERE to_regclass('public.schema_migrations') IS NOT NULL
\gexec

COMMIT;

\echo PostgreSQL provisioning completed successfully
