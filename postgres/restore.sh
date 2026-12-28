#!/bin/bash
set -euo pipefail

# shellcheck source=lib/common.sh
. /usr/local/lib/deuce/lib/common.sh

FILE=${FILE:-${PGSQL_ENV_RESTORE_FILE:-}}
FLAGS=${FLAGS:-}

load_connection PGSQL
require_env DB_USER DB_PASS DB_HOST FILE

export PGPASSWORD="${DB_PASS}"
connection=(--username="${DB_USER}" --host="${DB_HOST}" --dbname="${DB_NAME}")

# Directory-format dumps are read by pg_restore directly.
if [[ -d ${FILE} ]]; then
  # shellcheck disable=SC2086
  exec pg_restore ${FLAGS} "${connection[@]}" "$@" "${FILE}"
fi

reader="cat"
if [[ ${FILE} == *.gz ]]; then
  # Check the whole archive first, so a corrupt one is never half restored.
  gzip -t "${FILE}"
  reader="gzip -dc"
fi

# pg_restore only reads pg_dump's archive formats; plain SQL, pg_dump's default,
# has to go through psql. head closing the pipe early is expected, hence || true.
magic=$(${reader} "${FILE}" | head -c 7 | tr -d '\0' || true)
case ${magic} in
  PGDMP* | toc.dat)
    if [[ ${FILE} == *.gz ]]; then
      # shellcheck disable=SC2086
      gzip -dc "${FILE}" | pg_restore ${FLAGS} "${connection[@]}" "$@"
    else
      # By path, not stdin: parallel restore (-j) needs a seekable file.
      # shellcheck disable=SC2086
      pg_restore ${FLAGS} "${connection[@]}" "$@" "${FILE}"
    fi
    ;;
  '')
    echo "${FILE} is missing or empty" >&2
    exit 1
    ;;
  *)
    # shellcheck disable=SC2086
    ${reader} "${FILE}" | psql --no-psqlrc --quiet --set=ON_ERROR_STOP=1 ${FLAGS} "${connection[@]}" "$@"
    ;;
esac
