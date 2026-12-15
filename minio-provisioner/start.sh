#! /bin/bash

set -e

: "${MINIO_ENDPOINT:?}"

: "${MINIO_USER:?}"
: "${MINIO_PASSWORD:?}"

: "${MINIO_ML_USER:?}"
: "${MINIO_ML_PASSWORD:?}"

mc alias set storage "$MINIO_ENDPOINT" "$MINIO_USER" "$MINIO_PASSWORD"

mc admin user add storage "$MINIO_ML_USER" "$MINIO_ML_PASSWORD"

mc admin policy create storage ml-readonly policies/ml-readonly.json

mc admin policy attach storage ml-readonly --user "$MINIO_ML_USER"
