# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project Overview

pgBackRest Docker image - a lightweight Alpine-based container (~80MB) providing pgBackRest for PostgreSQL backup and restore. Supports S3-compatible storage (AWS, Backblaze B2, MinIO), Azure Blob, GCS, and local POSIX repositories.

## Build and Test Commands

```bash
# Build image locally
docker build -t amauriya/pgbackrest:latest .

# Run E2E tests (from repo root)
cd tests && ./e2e-test.sh

# Push to Docker Hub
docker push amauriya/pgbackrest:latest
```

## Architecture

```
docker-entrypoint.sh (reads PBR_* env vars)
         ↓
Generates /etc/pgbackrest/pgbackrest.conf
         ↓
Executes pgbackrest command
         ↓
Connects to PostgreSQL (remote TCP or local socket)
         ↓
Stores backups to configured backend (POSIX/S3/Azure/GCS)
```

**Key files:**
- `Dockerfile` - Alpine 3.21 base with pgBackRest and PostgreSQL clients (15, 16, 17)
- `docker-entrypoint.sh` - Config generator from environment variables
- `tests/e2e-test.sh` - 11-test E2E suite covering full backup workflow
- `tests/docker-compose.test.yml` - Test environment (PostgreSQL 16 + pgBackRest)

## Configuration System

Environment variables use `PBR_` prefix. Config is auto-generated from env vars when:
1. No `/etc/pgbackrest/pgbackrest.conf` exists
2. `PBR_STANZA` is set

If custom config is mounted, env vars are ignored.

**Required:** `PBR_STANZA` (stanza name)

**Storage types:** Set `PBR_REPO_TYPE` to `posix`, `s3`, `azure`, or `gcs`

**Deployment modes:**
- Remote: Set `PBR_PG_HOST` for TCP connection
- Local: Omit `PBR_PG_HOST`, optionally set `PBR_PG_SOCKET_PATH`

## CI/CD

GitHub Actions workflow (`.github/workflows/ci.yml`):
- Runs E2E tests on all PRs and pushes
- Builds multi-platform images (amd64/arm64) on main/tags
- Pushes to Docker Hub as `amauriya/pgbackrest`

## Container Details

- User: `pgbackrest` (non-root)
- Config dir: `/etc/pgbackrest`
- Log dir: `/var/log/pgbackrest`
- Cache/metadata: `/var/lib/pgbackrest`
- Spool: `/var/spool/pgbackrest`
