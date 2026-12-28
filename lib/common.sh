# shellcheck shell=bash
# Shared by the dump and restore scripts of every engine.

# Read connection settings, falling back to the <prefix>_ENV_* variants.
load_connection() {
  local prefix=$1 var fallback
  for var in DB_USER DB_PASS DB_NAME DB_HOST; do
    fallback="${prefix}_ENV_${var}"
    printf -v "${var}" '%s' "${!var:-${!fallback:-}}"
  done
}

require_env() {
  local var
  for var in "$@"; do
    if [[ -z ${!var:-} ]]; then
      echo "Missing ${var} env variable" >&2
      exit 1
    fi
  done
}

load_retention() {
  # Delete a database's dumps older than RETENTION_DAYS after a successful dump.
  # Unset or 0 keeps everything. The newest KEEP_MIN dumps are never deleted.
  RETENTION_DAYS=${RETENTION_DAYS:-0}
  KEEP_MIN=${KEEP_MIN:-3}
  if ! [[ ${RETENTION_DAYS} =~ ^[0-9]+$ && ${KEEP_MIN} =~ ^[0-9]+$ ]]; then
    echo "RETENTION_DAYS and KEEP_MIN must be whole numbers" >&2
    exit 1
  fi
}

partial=
trap '[[ -z ${partial} ]] || rm -f "${partial}"' EXIT

# write_dump <file> <command...>
# Gzip the command's output to a temporary file and only rename it into place
# once everything succeeds, so a failed run never leaves a truncated dump that
# looks valid. Failures are checked explicitly because errexit is suspended when
# the caller tests the result.
write_dump() {
  local final=$1
  shift
  partial="${final}.partial"
  if ! "$@" | gzip -c >"${partial}" || ! gzip -t "${partial}"; then
    echo "$1 failed; not keeping ${final}" >&2
    rm -f "${partial}"
    return 1
  fi
  if [[ $(gzip -dc "${partial}" | head -c 1 | wc -c) -eq 0 ]]; then
    echo "$1 produced no output" >&2
    rm -f "${partial}"
    return 1
  fi
  mv "${partial}" "${final}" || return 1
  echo "Wrote ${final} ($(wc -c <"${final}") bytes)"
}

# prune_dumps <path prefix, up to the timestamp>
prune_dumps() {
  local prefix=$1 f dumps
  [[ ${RETENTION_DAYS} -gt 0 ]] || return 0
  # Match the whole timestamp, so pruning "app" never touches "app_test" dumps.
  local d='[0-9]'
  local ts="${d}${d}${d}${d}${d}${d}${d}${d}T${d}${d}${d}${d}${d}${d}"
  # Newest first; skip the KEEP_MIN newest, then delete the rest if old enough.
  # shellcheck disable=SC2086,SC2012
  mapfile -t dumps < <(ls -1t "${prefix}"${ts}.sql.gz 2>/dev/null || true)
  for f in "${dumps[@]:${KEEP_MIN}}"; do
    if [[ -n $(find "${f}" -mtime +"${RETENTION_DAYS}" 2>/dev/null) ]]; then
      rm -f "${f}"
      echo "Deleted ${f} (older than ${RETENTION_DAYS} days)"
    fi
  done
}
