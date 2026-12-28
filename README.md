# deuce
One docker image for dumping and restoring remote PostgreSQL and MySQL/MariaDB
databases. Handy for kubernetes.

## Usage
`casmith/deuce <command> <engine> [client args...]`

| Command | What it does |
|---|---|
| `dump postgres` | runs `pg_dump`, writes `/pgsqldump/<DB_NAME>_<timestamp>.sql.gz` |
| `dump mysql` | runs `mariadb-dump`, writes `/mysqldump/<DB_NAME>_<timestamp>.sql.gz`, or `<database>-<timestamp>.sql.gz` for each database with `ALL_DATABASES` |
| `unflush postgres` | restores `FILE` (plain or `.gz`), using `psql` for plain SQL and `pg_restore` for `-Fc`/`-Ft`/`-Fd` dumps |
| `unflush mysql` | pipes `FILE` (plain or `.gz`) into `mariadb` |

`restore` is an alias for `unflush`.

```sh
docker run --rm -v "$PWD/backups:/pgsqldump" \
  -e DB_HOST=db -e DB_USER=app -e DB_PASS=secret -e DB_NAME=app \
  casmith/deuce dump postgres
```

In kubernetes, set `args: ["dump", "postgres"]` on the container.

## Moving from the old images
Environment variables and output paths are unchanged; swap the image and add the
command. The old images are no longer updated.

| Old image | Now |
|---|---|
| `casmith/pgsqldump` | `casmith/deuce dump postgres` |
| `casmith/pgsqlrestore` | `casmith/deuce unflush postgres` |
| `casmith/mysqldump` | `casmith/deuce dump mysql` |
| `casmith/mysqlrestore` | `casmith/deuce unflush mysql` |

## Environment
| Variable | Purpose |
|---|---|
| `DB_HOST`, `DB_USER`, `DB_PASS`, `DB_NAME` | connection (`PGSQL_ENV_*` / `MYSQL_ENV_*` variants also accepted) |
| `FLAGS` | extra flags for the dump or restore client, e.g. `-Fc` for `pg_dump` or `--single-transaction` for `mariadb-dump` |
| `FILE` | restore only: dump file to restore |
| `OUT_DIR` | dump only: output directory (default `/pgsqldump` or `/mysqldump`) |
| `RETENTION_DAYS` | dump only: after a successful dump, delete that database's dumps older than N days (unset or `0` keeps everything) |
| `KEEP_MIN` | dump only: the newest N dumps of a database are never deleted by retention (default `3`) |
| `ALL_DATABASES` | MySQL dump only: dump every non-system database |
| `IGNORE_DATABASE` | MySQL dump only: with `ALL_DATABASES`, skip this one |

## Failure handling
The dump is written to a `.partial` file and renamed into place only when the dump
client and `gzip` both succeed, the archive passes `gzip -t`, and it isn't empty. Any
failure exits non-zero, so the Kubernetes job is marked failed instead of leaving
a truncated dump behind. Retention runs only after a successful dump. With
`ALL_DATABASES`, the remaining databases are still dumped after one fails.

## PostgreSQL restore
`FLAGS` goes to whichever client reads the dump: `psql` for plain SQL (the
`pg_dump` default), `pg_restore` for the archive formats. A plain SQL restore
stops at the first error. Parallel restore (`-j`) needs an uncompressed file, so
`gunzip` the dump first.

## PostgreSQL version
`pg_dump` cannot dump a server newer than itself. The client major is pinned
with the `PG_MAJOR` build arg (18); raise it before upgrading servers past it.
A newer client still dumps and restores older servers.

## MySQL TLS
The MariaDB client verifies server certificates. For a MySQL server with a
self-signed certificate, set `FLAGS=--skip-ssl-verify-server-cert`. `FLAGS` does
not apply to the database listing `ALL_DATABASES` does; mount a client config
in `/etc/my.cnf.d/` for that.

## Releases
Versions come from conventional commits (`feat:` → minor, `fix:` → patch) and
are tagged in git by CI, which also moves `latest`. Dependabot proposes Alpine and
action updates.
