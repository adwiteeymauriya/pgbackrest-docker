# pgBackRest Docker Image (Alpine)
# Generic pgBackRest container for PostgreSQL backups
# Supports S3-compatible storage (AWS S3, Backblaze B2, MinIO, etc.)
#
# References:
# - https://github.com/woblerr/docker-pgbackrest
# - https://pkgs.alpinelinux.org/package/edge/community/x86/pgbackrest

FROM alpine:3.23

LABEL maintainer="flaredog"
LABEL org.opencontainers.image.title="pgBackRest"
LABEL org.opencontainers.image.description="Reliable PostgreSQL Backup & Restore"
LABEL org.opencontainers.image.source="https://github.com/pgbackrest/pgbackrest"

# Install pgBackRest and dependencies from Alpine community repo
RUN apk add --no-cache \
    pgbackrest \
    postgresql17-client \
    postgresql16-client \
    postgresql15-client \
    bash \
    ca-certificates \
    tzdata

# Create pgbackrest user and directories
# Remove default config so entrypoint can generate a fresh one
RUN addgroup -S pgbackrest && adduser -S -G pgbackrest -h /home/pgbackrest pgbackrest \
    && mkdir -p \
    /etc/pgbackrest \
    /var/log/pgbackrest \
    /var/lib/pgbackrest \
    /var/spool/pgbackrest \
    && rm -f /etc/pgbackrest/pgbackrest.conf \
    && chown -R pgbackrest:pgbackrest \
    /etc/pgbackrest \
    /var/log/pgbackrest \
    /var/lib/pgbackrest \
    /var/spool/pgbackrest \
    /home/pgbackrest

# Copy entrypoint script
COPY --chmod=755 docker-entrypoint.sh /usr/local/bin/

# Set working directory
WORKDIR /var/lib/pgbackrest

# Run as pgbackrest user
USER pgbackrest

ENTRYPOINT ["docker-entrypoint.sh"]
CMD ["pgbackrest", "version"]
