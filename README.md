# pgBackRest Docker Image

A lightweight Alpine-based pgBackRest Docker image for reliable PostgreSQL backup and restore. Supports S3-compatible storage (AWS S3, Backblaze B2, MinIO), Azure Blob, and GCS.

**Image size: ~80MB** (Alpine-based)

## Quick Start

```bash
docker pull amauriya/pgbackrest:latest
```

## Usage

### Environment Variables

All environment variables use the `PBR_` prefix to avoid conflicts with pgBackRest's native environment variable parsing.

#### Repository Configuration (S3/B2)

| Variable | Description | Default |
|----------|-------------|---------|
| `PBR_REPO_TYPE` | Repository type: `posix`, `s3`, `azure`, `gcs` | `posix` |
| `PBR_REPO_S3_ENDPOINT` | S3 endpoint (e.g., `s3.eu-central-003.backblazeb2.com`) | - |
| `PBR_REPO_S3_BUCKET` | S3 bucket name | - |
| `PBR_REPO_S3_REGION` | S3 region | `us-east-1` |
| `PBR_REPO_S3_KEY` | S3 access key | - |
| `PBR_REPO_S3_KEY_SECRET` | S3 secret key | - |
| `PBR_REPO_PATH` | Path within repository | `/var/lib/pgbackrest` |

#### PostgreSQL Configuration

| Variable | Description | Default |
|----------|-------------|---------|
| `PBR_STANZA` | Stanza name (required for config generation) | - |
| `PBR_PG_HOST` | PostgreSQL host (omit for local mode) | - |
| `PBR_PG_PORT` | PostgreSQL port | `5432` |
| `PBR_PG_PATH` | PostgreSQL data path | `/var/lib/postgresql/data` |
| `PBR_PG_USER` | PostgreSQL user | `postgres` |
| `PBR_PG_SOCKET_PATH` | PostgreSQL socket path (for local mode) | - |

#### Retention & Compression

| Variable | Description | Default |
|----------|-------------|---------|
| `PBR_RETENTION_FULL` | Full backup retention count | `4` |
| `PBR_RETENTION_DIFF` | Differential backup retention count | `7` |
| `PBR_COMPRESS_TYPE` | Compression: `none`, `gz` | `gz` |
| `PBR_COMPRESS_LEVEL` | Compression level (1-9) | `3` |
| `PBR_PROCESS_MAX` | Parallel processes | `2` |

### Docker Compose Example (S3/B2)

```yaml
services:
  pgbackrest:
    image: amauriya/pgbackrest:latest
    container_name: pgbackrest
    environment:
      # Stanza name
      PBR_STANZA: mydb

      # PostgreSQL connection
      PBR_PG_HOST: postgres
      PBR_PG_PORT: 5432
      PBR_PG_PATH: /var/lib/postgresql/data
      PBR_PG_USER: postgres

      # B2 Storage (S3-compatible)
      PBR_REPO_TYPE: s3
      PBR_REPO_S3_ENDPOINT: s3.eu-central-003.backblazeb2.com
      PBR_REPO_S3_BUCKET: my-backup-bucket
      PBR_REPO_S3_REGION: eu-central-003
      PBR_REPO_S3_KEY: ${B2_KEY_ID}
      PBR_REPO_S3_KEY_SECRET: ${B2_APPLICATION_KEY}
      PBR_REPO_PATH: /pgbackrest/mydb

      # Retention
      PBR_RETENTION_FULL: 4
      PBR_RETENTION_DIFF: 7
    volumes:
      # Mount PostgreSQL data (read-only for backups)
      - postgres_data:/var/lib/postgresql/data:ro
    networks:
      - db-network
    command: ["pgbackrest", "backup", "--stanza=mydb", "--type=full"]
```

### Docker Compose Example (Local Mode)

For setups where pgBackRest runs alongside PostgreSQL with shared volumes:

```yaml
services:
  postgres:
    image: postgres:16
    volumes:
      - postgres_data:/var/lib/postgresql/data
      - postgres_socket:/var/run/postgresql
    command:
      - postgres
      - -c
      - archive_mode=on
      - -c
      - wal_level=replica

  pgbackrest:
    image: amauriya/pgbackrest:latest
    environment:
      PBR_STANZA: mydb
      PBR_PG_PATH: /var/lib/postgresql/data
      PBR_PG_SOCKET_PATH: /var/run/postgresql
      PBR_REPO_TYPE: posix
      PBR_REPO_PATH: /var/lib/pgbackrest/repo
    volumes:
      - postgres_data:/var/lib/postgresql/data:ro
      - postgres_socket:/var/run/postgresql
      - pgbackrest_repo:/var/lib/pgbackrest/repo
```

### Commands

```bash
# Create stanza
docker run --rm pgbackrest pgbackrest stanza-create --stanza=mydb

# Full backup
docker run --rm pgbackrest pgbackrest backup --stanza=mydb --type=full

# Incremental backup
docker run --rm pgbackrest pgbackrest backup --stanza=mydb --type=incr

# Differential backup
docker run --rm pgbackrest pgbackrest backup --stanza=mydb --type=diff

# List backups
docker run --rm pgbackrest pgbackrest info --stanza=mydb

# Verify backup
docker run --rm pgbackrest pgbackrest verify --stanza=mydb

# Restore
docker run --rm pgbackrest pgbackrest restore --stanza=mydb --target-timeline=latest
```

### Custom Configuration

You can mount your own configuration file instead of using environment variables:

```yaml
volumes:
  - ./pgbackrest.conf:/etc/pgbackrest/pgbackrest.conf:ro
```

When a configuration file is mounted, environment variables are ignored.

### PostgreSQL Configuration Requirements

For full PITR (Point-in-Time Recovery), PostgreSQL must be configured for archiving:

```sql
-- postgresql.conf
archive_mode = on
archive_command = 'pgbackrest --stanza=mydb archive-push %p'
```

## Building

```bash
docker build -t amauriya/pgbackrest:latest .
docker push amauriya/pgbackrest:latest
```

## License

MIT License - see [LICENSE](LICENSE) for details.
