#!/bin/bash
set -euo pipefail

# shellcheck source=lib/common.sh
. /usr/local/lib/deuce/lib/common.sh

FILE=${FILE:-${MYSQL_ENV_RESTORE_FILE:-}}
FLAGS=${FLAGS:-}

load_connection MYSQL
require_env DB_USER DB_PASS DB_HOST FILE

export MYSQL_PWD="${DB_PASS}"
read_dump() {
  case ${FILE} in
    # Check the whole archive first, so a corrupt one is never half restored.
    *.gz) gzip -t "${FILE}" && gzip -dc "${FILE}" ;;
    *) cat "${FILE}" ;;
  esac
}

# DB_NAME is optional: ALL_DATABASES dumps select their own database.
# shellcheck disable=SC2086
read_dump | mariadb ${FLAGS} --user="${DB_USER}" --host="${DB_HOST}" "$@" ${DB_NAME:+"${DB_NAME}"}
