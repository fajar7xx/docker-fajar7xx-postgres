#!/bin/sh

# backup.sh - Backup PostgreSQL database
# Usage: sh backup.sh [output_directory]  OR  bash backup.sh  OR  ./backup.sh

# Load environment variables
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
ENV_FILE="$SCRIPT_DIR/../.env"

if [ ! -f "$ENV_FILE" ]; then
    echo "Error: .env file not found at $ENV_FILE"
    exit 1
fi

. "$ENV_FILE"

# Create temp pgpass to avoid password in process list
PGPASS_TMP="/tmp/pgpass_backup_$$"
trap 'rm -f "$PGPASS_TMP"' EXIT
echo "127.0.0.1:5432:$POSTGRES_DB:$POSTGRES_USER:$POSTGRES_PASSWORD" > "$PGPASS_TMP"
chmod 600 "$PGPASS_TMP"
export PGPASSFILE="$PGPASS_TMP"

# Default backup directory
if [ -n "$1" ]; then
    BACKUP_DIR="$1"
else
    BACKUP_DIR="$SCRIPT_DIR/../backup"
fi

mkdir -p "$BACKUP_DIR"

TIMESTAMP=$(date +%Y%m%d_%H%M%S)
BACKUP_FILE="$BACKUP_DIR/backup_${POSTGRES_DB}_${TIMESTAMP}.sql"
BACKUP_FILE_GZ="${BACKUP_FILE}.gz"

echo "================================================"
echo "PostgreSQL Database Backup"
echo "================================================"
echo "Database: $POSTGRES_DB"
echo "User: $POSTGRES_USER"
echo "Output: $BACKUP_FILE_GZ"
echo "================================================"
echo ""

echo "Starting backup..."

pg_dump -h 127.0.0.1 -p 5432 -U "$POSTGRES_USER" \
    --no-owner \
    --no-privileges \
    --format=plain \
    "$POSTGRES_DB" > "$BACKUP_FILE"

if [ $? -eq 0 ]; then
    echo "Backup completed"

    # Verify backup integrity
    BACKUP_SIZE=$(wc -c < "$BACKUP_FILE")
    if [ "$BACKUP_SIZE" -lt 100 ]; then
        echo "ERROR: Backup file is suspiciously small ($BACKUP_SIZE bytes). Keeping for inspection."
        FILE_SIZE=$(du -h "$BACKUP_FILE" | cut -f1)
        echo "File: $(basename "$BACKUP_FILE")"
        echo "Size: $FILE_SIZE"
        echo "Location: $BACKUP_DIR"
        exit 1
    fi

    # Check for pg_dump SQL header
    HEADER=$(head -c 5 "$BACKUP_FILE")
    if [ "$HEADER" != "--" ] && [ "$HEADER" != "PGDMP" ]; then
        echo "ERROR: Backup file has unexpected format. Keeping for inspection."
        exit 1
    fi

    echo "Compressing backup..."
    gzip "$BACKUP_FILE"

    if [ $? -eq 0 ]; then
        FILE_SIZE=$(du -h "$BACKUP_FILE_GZ" | cut -f1)
        echo "Compression completed"
        echo ""
        echo "================================================"
        echo "Backup Summary"
        echo "================================================"
        echo "File: $(basename "$BACKUP_FILE_GZ")"
        echo "Size: $FILE_SIZE"
        echo "Location: $BACKUP_DIR"
        echo "================================================"

        # Retention: keep last 7 daily backups
        KEEP_COUNT=7
        cd "$BACKUP_DIR" || exit 1
        ls -t backup_*.sql.gz 2>/dev/null | tail -n +$((KEEP_COUNT + 1)) | while read -r old; do
            echo "Removing old backup: $old"
            rm -f "$old"
        done
    else
        echo "Compression failed, keeping uncompressed backup"
        FILE_SIZE=$(du -h "$BACKUP_FILE" | cut -f1)
        echo "File: $(basename "$BACKUP_FILE")"
        echo "Size: $FILE_SIZE"
    fi
else
    echo "Backup failed!"
    exit 1
fi
