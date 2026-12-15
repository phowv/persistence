#! /bin/bash

export PGPASSWORD="$POSTGRES_ADMIN_PASSWORD"

if [ -n "$MIGRATION_VERSION" ]; then
  echo "Migrating to version $MIGRATION_VERSION"
  migrate -path=/migrations/main/ -database="postgres://${POSTGRES_ADMIN_USER}:${POSTGRES_ADMIN_PASSWORD}@${POSTGRES_HOST}:${POSTGRES_PORT}/${POSTGRES_DB}?sslmode=disable" goto $MIGRATION_VERSION
else
  echo "Migrating up"
  migrate -path=/migrations/main/ -database="postgres://${POSTGRES_ADMIN_USER}:${POSTGRES_ADMIN_PASSWORD}@${POSTGRES_HOST}:${POSTGRES_PORT}/${POSTGRES_DB}?sslmode=disable" up
fi

if [ -n "$ANALYTICS_MIGRATION_VERSION" ]; then
  echo "Migrating analytics db to version $ANALYTICS_MIGRATION_VERSION"
  migrate -path=/migrations/analytics/ -database="postgres://${POSTGRES_ADMIN_USER}:${POSTGRES_ADMIN_PASSWORD}@${POSTGRES_HOST}:${POSTGRES_PORT}/${POSTGRES_ANALYTICS_DB}?sslmode=disable" goto $ANALYTICS_MIGRATION_VERSION
else
  echo "Migrating analytics db up"
  migrate -path=/migrations/analytics/ -database="postgres://${POSTGRES_ADMIN_USER}:${POSTGRES_ADMIN_PASSWORD}@${POSTGRES_HOST}:${POSTGRES_PORT}/${POSTGRES_ANALYTICS_DB}?sslmode=disable" up
fi

if [ -n "$ML_MIGRATION_VERSION" ]; then
  echo "Migrating ml db to version $ML_MIGRATION_VERSION"
  migrate -path=/migrations/ml/ -database="postgres://${POSTGRES_ADMIN_USER}:${POSTGRES_ADMIN_PASSWORD}@${POSTGRES_HOST}:${POSTGRES_PORT}/${POSTGRES_ML_DB}?sslmode=disable" goto $ML_MIGRATION_VERSION
else
  echo "Migrating ml db up"
  migrate -path=/migrations/ml/ -database="postgres://${POSTGRES_ADMIN_USER}:${POSTGRES_ADMIN_PASSWORD}@${POSTGRES_HOST}:${POSTGRES_PORT}/${POSTGRES_ML_DB}?sslmode=disable" up
fi

