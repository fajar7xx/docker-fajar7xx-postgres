#!/bin/sh

# db-info.sh - Display PostgreSQL database information
# Usage: sh db-info.sh  OR  bash db-info.sh  OR  ./db-info.sh

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
ENV_FILE="$SCRIPT_DIR/../.env"

if [ ! -f "$ENV_FILE" ]; then
    echo "Error: .env file not found at $ENV_FILE"
    exit 1
fi

. "$ENV_FILE"

# Create temp pgpass
PGPASS_TMP="/tmp/pgpass_info_$$"
trap 'rm -f "$PGPASS_TMP"' EXIT
echo "127.0.0.1:5432:$POSTGRES_DB:$POSTGRES_USER:$POSTGRES_PASSWORD" > "$PGPASS_TMP"
chmod 600 "$PGPASS_TMP"
export PGPASSFILE="$PGPASS_TMP"

echo "================================================"
echo "PostgreSQL Database Information"
echo "================================================"
echo ""

echo "Connection Information:"
echo "  Host: 127.0.0.1"
echo "  Port: 5432"
echo "  Database: $POSTGRES_DB"
echo "  User: $POSTGRES_USER"
echo ""

echo "Container Status:"
docker ps --filter name=postgres-server --format "  Name: {{.Names}}\n  Status: {{.Status}}\n  Image: {{.Image}}"
echo ""

echo "Databases:"
psql -h 127.0.0.1 -p 5432 -U "$POSTGRES_USER" -d "$POSTGRES_DB" -t -A \
    -c "SELECT datname FROM pg_database WHERE datistemplate = false ORDER BY datname;" 2>/dev/null | sed 's/^/  - /'
echo ""

echo "Tables in $POSTGRES_DB:"
TABLE_COUNT=$(psql -h 127.0.0.1 -p 5432 -U "$POSTGRES_USER" -d "$POSTGRES_DB" -t -A \
    -c "SELECT COUNT(*) FROM information_schema.tables WHERE table_schema = 'public';" 2>/dev/null)
echo "  Total tables: $TABLE_COUNT"
echo ""

if [ "$TABLE_COUNT" -gt 0 ] 2>/dev/null; then
    echo "  Tables:"
    psql -h 127.0.0.1 -p 5432 -U "$POSTGRES_USER" -d "$POSTGRES_DB" -t -A \
        -c "SELECT table_name FROM information_schema.tables WHERE table_schema = 'public' ORDER BY table_name;" 2>/dev/null | sed 's/^/    - /'
    echo ""
fi

echo "Database Size:"
psql -h 127.0.0.1 -p 5432 -U "$POSTGRES_USER" -d "$POSTGRES_DB" -t \
    -c "SELECT pg_size_pretty(pg_database_size('$POSTGRES_DB'));" 2>/dev/null | sed 's/^/  /'
echo ""

echo "PostgreSQL Version:"
psql -h 127.0.0.1 -p 5432 -U "$POSTGRES_USER" -d "$POSTGRES_DB" -t \
    -c "SELECT version();" 2>/dev/null | sed 's/^/  /'
echo ""

echo "Volume Directories:"
echo "  Data: $(du -sh ../data 2>/dev/null | cut -f1) (./data)"
echo "  Backup: $(du -sh ../backup 2>/dev/null | cut -f1) (./backup)"
echo "  Database-backup: $(du -sh ../database-backup 2>/dev/null | cut -f1) (./database-backup)"
echo "  Logs: $(du -sh ../logs 2>/dev/null | cut -f1) (./logs)"
echo ""

echo "================================================"
