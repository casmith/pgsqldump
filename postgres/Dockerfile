FROM alpine:3.25

# pg_dump refuses to dump a server newer than itself, so the client major must
# be >= the servers being backed up (PostgreSQL 18 today). Pin it explicitly:
# plain postgresql-client follows Alpine's default and is 16 on Alpine 3.24.
ARG PG_MAJOR=18

RUN apk add --no-cache "postgresql${PG_MAJOR}-client" bash

COPY lib/common.sh postgres/dump.sh /
ENTRYPOINT ["/dump.sh"]
