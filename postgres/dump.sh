#!/bin/bash
set -euo pipefail

# shellcheck source=lib/common.sh
. /usr/local/lib/deuce/lib/common.sh

FLAGS=${FLAGS:-}
OUT_DIR=${OUT_DIR:-/pgsqldump}
TS=$(date +%Y%m%dT%H%M%S)

load_connection PGSQL
require_env DB_USER DB_PASS DB_HOST DB_NAME
load_retention

export PGPASSWORD="${DB_PASS}"
# shellcheck disable=SC2086
write_dump "${OUT_DIR}/${DB_NAME}_${TS}.sql.gz" \
  pg_dump ${FLAGS} --username="${DB_USER}" --dbname="${DB_NAME}" --host="${DB_HOST}" "$@"
prune_dumps "${OUT_DIR}/${DB_NAME}_"
