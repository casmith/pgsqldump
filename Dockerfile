FROM alpine:3.25

# pg_dump refuses to dump a server newer than itself, so the client major must
# be >= the servers being backed up (PostgreSQL 18 today). Pin it explicitly:
# plain postgresql-client follows Alpine's default, which can be older.
ARG PG_MAJOR=18

# MariaDB client (Alpine's mysql-client is only an alias for it).
# mariadb-connector-c carries the caching_sha2_password plugin MySQL 8+ needs.
RUN apk add --no-cache bash "postgresql${PG_MAJOR}-client" mariadb-client mariadb-connector-c

COPY lib/ /usr/local/lib/deuce/lib/
COPY postgres/ /usr/local/lib/deuce/postgres/
COPY mysql/ /usr/local/lib/deuce/mysql/
COPY deuce /usr/local/bin/
ENTRYPOINT ["deuce"]
