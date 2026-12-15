#!/bin/sh

set -eu

: "${POSTGRES_DB:?}"
: "${POSTGRES_USER:?}"
: "${POSTGRES_PASSWORD:?}"
: "${POSTGRES_PORT:?}"

: "${POSTGRES_ADMIN_USER:?}"
: "${POSTGRES_ADMIN_PASSWORD:?}"

: "${POSTGRES_ANALYTICS_DB:?}"
: "${POSTGRES_ANALYTICS_USER:?}"
: "${POSTGRES_ANALYTICS_PASSWORD:?}"

: "${POSTGRES_ANALYTICS_VIEW_USER:?}"
: "${POSTGRES_ANALYTICS_VIEW_PASSWORD:?}"

: "${POSTGRES_ML_DB:?}"
: "${POSTGRES_ML_USER:?}"
: "${POSTGRES_ML_PASSWORD:?}"
: "${POSTGRES_ML_VIEW_USER:?}"
: "${POSTGRES_ML_VIEW_PASSWORD:?}"

export PGHOST="${POSTGRES_HOST:-postgres}"
export PGPORT="$POSTGRES_PORT"
export PGUSER="$POSTGRES_ADMIN_USER"
export PGPASSWORD="$POSTGRES_ADMIN_PASSWORD"
export PGDATABASE=postgres
export PGCONNECT_TIMEOUT=10

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"

exec psql \
    --no-psqlrc \
    --no-password \
    --set=ON_ERROR_STOP=1 \
    --file="$SCRIPT_DIR/provision.sql"
