# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Overview

Docker Compose setup for a PostgreSQL 18 server, bound to localhost (`127.0.0.1:5432`). Follows the same structure as the sibling `docker-apps/mariadb` project.

## Commands

```bash
# Start/stop
docker compose up -d
docker compose down

# View logs
docker compose logs -f postgres

# Shell into container
docker exec -it postgres-server bash

# Quick connect via psql
sh sh/connect.sh            # connect as POSTGRES_USER
sh sh/connect.sh postgres   # connect as specific user

# Backup & Restore
sh sh/backup.sh              # backup POSTGRES_DB to ./backup/
sh sh/backup.sh /tmp         # backup to custom directory
sh sh/restore.sh <file.sql>  # restore single SQL file

# Batch restore
sh sh/restore-all.sh                # restore all SQL files into POSTGRES_DB
sh sh/restore-all-databases.sh      # restore each SQL file as its own database

# Database info
sh sh/db-info.sh
```

## Project Structure

- `docker-compose.yml` — single PostgreSQL 18 service on `postgres-network`
- `.env` / `.env.example` — `POSTGRES_PASSWORD`, `POSTGRES_DB`, `POSTGRES_USER`
- `sh/` — utility scripts (connect, backup, restore, db-info); all source `.env` via relative path
- `initdb/` — SQL/shell scripts run on first boot via `/docker-entrypoint-initdb.d/`
- `data/` — PostgreSQL data volume, mounted at `/var/lib/postgresql` (PG18+ uses versioned subdir `18/docker/`; gitignored)
- `backup/` — backup output directory (gitignored)
- `database-backup/` — SQL dump files for batch restore (gitignored)

## Conventions

- All shell scripts use `#!/bin/sh` (POSIX-compatible), load `.env` relative to script location
- Port binding is localhost-only (`127.0.0.1:5432`) for security
- `shm_size: 256mb` set per official docs to prevent shared memory errors
- Backup scripts use `pg_dump` with `--no-owner --no-privileges` for portability
- Restore scripts support both `.sql` and `.sql.gz` files
- `restore-all-databases.sh` expects filename format `dump-<dbname>-<timestamp>.sql`
