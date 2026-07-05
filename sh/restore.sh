#!/bin/sh

# restore.sh - Restore single SQL file to PostgreSQL database
# Usage: sh restore.sh <sql_file>  OR  bash restore.sh <sql_file>  OR  ./restore.sh <sql_file>

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
ENV_FILE="$SCRIPT_DIR/../.env"

if [ ! -f "$ENV_FILE" ]; then
    echo "Error: .env file not found at $ENV_FILE"
    exit 1
fi

. "$ENV_FILE"

if [ -z "$1" ]; then
    echo "Usage: $0 <sql_file>"
    echo "Example: $0 database-backup/mydatabase.sql"
    exit 1
fi

SQL_FILE="$1"

if [ ! -f "$SQL_FILE" ]; then
    echo "Error: SQL file not found: $SQL_FILE"
    exit 1
fi

# Create temp pgpass to avoid password in process list
PGPASS_TMP="/tmp/pgpass_restore_$$"
trap 'rm -f "$PGPASS_TMP"' EXIT
echo "127.0.0.1:5432:$POSTGRES_DB:$POSTGRES_USER:$POSTGRES_PASSWORD" > "$PGPASS_TMP"
chmod 600 "$PGPASS_TMP"
export PGPASSFILE="$PGPASS_TMP"

FILE_SIZE=$(du -h "$SQL_FILE" | cut -f1)
FILE_NAME=$(basename "$SQL_FILE")

echo "================================================"
echo "PostgreSQL Database Restore"
echo "================================================"
echo "File: $FILE_NAME"
echo "Size: $FILE_SIZE"
echo "Database: $POSTGRES_DB"
echo "User: $POSTGRES_USER"
echo "================================================"
echo ""

printf "Continue with restore? (y/n): "
read -r REPLY

if [ "$REPLY" != "y" ] && [ "$REPLY" != "Y" ]; then
    echo "Restore cancelled"
    exit 1
fi

echo "Restoring database..."

case "$SQL_FILE" in
    *.gz)
        gunzip -c "$SQL_FILE" | psql -h 127.0.0.1 -p 5432 -U "$POSTGRES_USER" -d "$POSTGRES_DB"
        ;;
    *)
        psql -h 127.0.0.1 -p 5432 -U "$POSTGRES_USER" -d "$POSTGRES_DB" < "$SQL_FILE"
        ;;
esac

if [ $? -eq 0 ]; then
    echo "Restore completed successfully!"
    echo "Database: $POSTGRES_DB"
else
    echo "Restore failed!"
    exit 1
fi
