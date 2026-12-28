FROM alpine:3.25

# MariaDB client (Alpine's mysql-client is only an alias for it).
# mariadb-connector-c carries the caching_sha2_password plugin MySQL 8+ needs.
RUN apk add --no-cache mariadb-client mariadb-connector-c bash

COPY lib/common.sh mysql/dump.sh /
ENTRYPOINT ["/dump.sh"]
