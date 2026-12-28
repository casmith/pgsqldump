#!/bin/bash
set -euo pipefail

# shellcheck source=lib/common.sh
. /usr/local/lib/deuce/lib/common.sh

FLAGS=${FLAGS:-}
OUT_DIR=${OUT_DIR:-/mysqldump}
ALL_DATABASES=${ALL_DATABASES:-}
IGNORE_DATABASE=${IGNORE_DATABASE:-}
TS=$(date +%Y%m%dT%H%M%S)

load_connection MYSQL
require_env DB_USER DB_PASS DB_HOST
[[ -n ${ALL_DATABASES} ]] || require_env DB_NAME
load_retention

export MYSQL_PWD="${DB_PASS}"

if [[ -z ${ALL_DATABASES} ]]; then
  # shellcheck disable=SC2086
  write_dump "${OUT_DIR}/${DB_NAME}_${TS}.sql.gz" \
    mariadb-dump ${FLAGS} --user="${DB_USER}" --host="${DB_HOST}" "$@" "${DB_NAME}"
  prune_dumps "${OUT_DIR}/${DB_NAME}_"
  exit 0
fi

# Assign first: a failure inside a here-string or loop would go unnoticed.
databases=$(mariadb --user="${DB_USER}" --host="${DB_HOST}" --batch --skip-column-names -e "SHOW DATABASES")

# Carry on past a database that fails, but still fail the run at the end.
failed=()
dumped=0
while IFS= read -r db; do
  case ${db} in
    '' | information_schema | performance_schema | mysql | sys | _*) continue ;;
  esac
  [[ ${db} != "${IGNORE_DATABASE}" ]] || continue
  echo "Dumping database: ${db}"
  # shellcheck disable=SC2086
  if write_dump "${OUT_DIR}/${db}-${TS}.sql.gz" \
    mariadb-dump ${FLAGS} --user="${DB_USER}" --host="${DB_HOST}" "$@" --databases "${db}"; then
    dumped=$((dumped + 1))
    prune_dumps "${OUT_DIR}/${db}-"
  else
    failed+=("${db}")
  fi
done <<<"${databases}"

if [[ ${#failed[@]} -gt 0 ]]; then
  echo "Failed to dump: ${failed[*]}" >&2
  exit 1
fi
if [[ ${dumped} -eq 0 ]]; then
  echo "No databases to dump" >&2
  exit 1
fi
