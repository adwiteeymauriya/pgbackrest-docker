#!/bin/bash
set -e

# pgBackRest Docker Entrypoint
# Handles configuration setup and command execution

CONFIG_FILE="/etc/pgbackrest/pgbackrest.conf"

# Generate configuration from environment variables if no config file exists
# Uses PBR_* prefix to avoid conflicts with pgBackRest's native PGBACKREST_* parsing
generate_config() {
    if [ ! -f "$CONFIG_FILE" ] && [ -n "$PBR_STANZA" ]; then
        echo "Generating pgbackrest.conf from environment variables..."

        local STANZA="$PBR_STANZA"
        local REPO_TYPE="${PBR_REPO_TYPE:-posix}"
        local REPO_PATH="${PBR_REPO_PATH:-/var/lib/pgbackrest}"
        local REPO_S3_ENDPOINT="$PBR_REPO_S3_ENDPOINT"
        local REPO_S3_BUCKET="$PBR_REPO_S3_BUCKET"
        local REPO_S3_REGION="${PBR_REPO_S3_REGION:-us-east-1}"
        local REPO_S3_KEY="$PBR_REPO_S3_KEY"
        local REPO_S3_KEY_SECRET="$PBR_REPO_S3_KEY_SECRET"
        local REPO_AZURE_ACCOUNT="$PBR_REPO_AZURE_ACCOUNT"
        local REPO_AZURE_CONTAINER="$PBR_REPO_AZURE_CONTAINER"
        local REPO_AZURE_KEY="$PBR_REPO_AZURE_KEY"
        local REPO_GCS_BUCKET="$PBR_REPO_GCS_BUCKET"
        local REPO_GCS_KEY="$PBR_REPO_GCS_KEY"
        local RETENTION_FULL="${PBR_RETENTION_FULL:-4}"
        local RETENTION_DIFF="${PBR_RETENTION_DIFF:-7}"
        local COMPRESS_TYPE="${PBR_COMPRESS_TYPE:-gz}"
        local COMPRESS_LEVEL="${PBR_COMPRESS_LEVEL:-3}"
        local PROCESS_MAX="${PBR_PROCESS_MAX:-2}"
        local LOG_LEVEL_CONSOLE="${PBR_LOG_LEVEL_CONSOLE:-info}"
        local LOG_LEVEL_FILE="${PBR_LOG_LEVEL_FILE:-detail}"
        local PG_HOST="$PBR_PG_HOST"
        local PG_PORT="${PBR_PG_PORT:-5432}"
        local PG_PATH="${PBR_PG_PATH:-/var/lib/postgresql/data}"
        local PG_USER="${PBR_PG_USER:-postgres}"

        cat > "$CONFIG_FILE" <<EOF
[global]
# Repository configuration
repo1-type=${REPO_TYPE}
EOF

        # S3/B2 configuration
        if [ "$REPO_TYPE" = "s3" ]; then
            cat >> "$CONFIG_FILE" <<EOF
repo1-s3-endpoint=${REPO_S3_ENDPOINT}
repo1-s3-bucket=${REPO_S3_BUCKET}
repo1-s3-region=${REPO_S3_REGION}
repo1-s3-key=${REPO_S3_KEY}
repo1-s3-key-secret=${REPO_S3_KEY_SECRET}
repo1-path=${REPO_PATH}
EOF
        elif [ "$REPO_TYPE" = "azure" ]; then
            cat >> "$CONFIG_FILE" <<EOF
repo1-azure-account=${REPO_AZURE_ACCOUNT}
repo1-azure-container=${REPO_AZURE_CONTAINER}
repo1-azure-key=${REPO_AZURE_KEY}
repo1-path=${REPO_PATH}
EOF
        elif [ "$REPO_TYPE" = "gcs" ]; then
            cat >> "$CONFIG_FILE" <<EOF
repo1-gcs-bucket=${REPO_GCS_BUCKET}
repo1-gcs-key=${REPO_GCS_KEY}
repo1-path=${REPO_PATH}
EOF
        else
            cat >> "$CONFIG_FILE" <<EOF
repo1-path=${REPO_PATH}
EOF
        fi

        # Retention settings
        cat >> "$CONFIG_FILE" <<EOF

# Retention
repo1-retention-full=${RETENTION_FULL}
repo1-retention-diff=${RETENTION_DIFF}

# Compression
compress-type=${COMPRESS_TYPE}
compress-level=${COMPRESS_LEVEL}

# Process settings
process-max=${PROCESS_MAX}

# Log settings
log-level-console=${LOG_LEVEL_CONSOLE}
log-level-file=${LOG_LEVEL_FILE}

EOF

        # Stanza configuration
        cat >> "$CONFIG_FILE" <<EOF
[${STANZA}]
pg1-path=${PG_PATH}
EOF

        # Add pg-host only if specified (otherwise uses local mode)
        if [ -n "$PG_HOST" ]; then
            cat >> "$CONFIG_FILE" <<EOF
pg1-host=${PG_HOST}
pg1-port=${PG_PORT}
pg1-user=${PG_USER}
EOF
        else
            # Local mode - use socket path if specified
            if [ -n "${PBR_PG_SOCKET_PATH}" ]; then
                echo "pg1-socket-path=${PBR_PG_SOCKET_PATH}" >> "$CONFIG_FILE"
            fi
            # Always add user for database connections
            echo "pg1-user=${PG_USER}" >> "$CONFIG_FILE"
        fi

        echo "Configuration generated at $CONFIG_FILE"
    fi
}

# Main entrypoint logic
main() {
    generate_config

    # If config file exists, display version
    if [ -f "$CONFIG_FILE" ]; then
        echo "pgBackRest version: $(pgbackrest version)"
        echo "Configuration: $CONFIG_FILE"
    fi

    # Execute the command
    exec "$@"
}

main "$@"
