#!/bin/sh

# db-info.sh - Display PostgreSQL database information
# Usage: sh db-info.sh  OR  bash db-info.sh  OR  ./db-info.sh

# Load environment variables
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
ENV_FILE="$SCRIPT_DIR/../.env"

if [ ! -f "$ENV_FILE" ]; then
    echo "Error: .env file not found at $ENV_FILE"
    exit 1
fi

. "$ENV_FILE"

echo "================================================"
echo "PostgreSQL Database Information"
echo "================================================"
echo ""

# Connection info
echo "Connection Information:"
echo "  Host: 127.0.0.1"
echo "  Port: 5432"
echo "  Database: $POSTGRES_DB"
echo "  User: $POSTGRES_USER"
echo ""

# Container status
echo "Container Status:"
docker ps --filter name=postgres-server --format "  Name: {{.Names}}\n  Status: {{.Status}}\n  Image: {{.Image}}"
echo ""

# Database list
echo "Databases:"
PGPASSWORD="$POSTGRES_PASSWORD" psql -h 127.0.0.1 -p 5432 -U "$POSTGRES_USER" -d "$POSTGRES_DB" -t -A \
    -c "SELECT datname FROM pg_database WHERE datistemplate = false ORDER BY datname;" 2>/dev/null | sed 's/^/  - /'
echo ""

# Table count in current database
echo "Tables in $POSTGRES_DB:"
TABLE_COUNT=$(PGPASSWORD="$POSTGRES_PASSWORD" psql -h 127.0.0.1 -p 5432 -U "$POSTGRES_USER" -d "$POSTGRES_DB" -t -A \
    -c "SELECT COUNT(*) FROM information_schema.tables WHERE table_schema = 'public';" 2>/dev/null)
echo "  Total tables: $TABLE_COUNT"
echo ""

if [ "$TABLE_COUNT" -gt 0 ] 2>/dev/null; then
    echo "  Tables:"
    PGPASSWORD="$POSTGRES_PASSWORD" psql -h 127.0.0.1 -p 5432 -U "$POSTGRES_USER" -d "$POSTGRES_DB" -t -A \
        -c "SELECT table_name FROM information_schema.tables WHERE table_schema = 'public' ORDER BY table_name;" 2>/dev/null | sed 's/^/    - /'
    echo ""
fi

# Database size
echo "Database Size:"
PGPASSWORD="$POSTGRES_PASSWORD" psql -h 127.0.0.1 -p 5432 -U "$POSTGRES_USER" -d "$POSTGRES_DB" -t \
    -c "SELECT pg_size_pretty(pg_database_size('$POSTGRES_DB'));" 2>/dev/null | sed 's/^/  /'
echo ""

# PostgreSQL version
echo "PostgreSQL Version:"
PGPASSWORD="$POSTGRES_PASSWORD" psql -h 127.0.0.1 -p 5432 -U "$POSTGRES_USER" -d "$POSTGRES_DB" -t \
    -c "SELECT version();" 2>/dev/null | sed 's/^/  /'
echo ""

# Volume info
echo "Volume Directories:"
echo "  Data: $(du -sh ../data 2>/dev/null | cut -f1) (./data)"
echo "  Backup: $(du -sh ../backup 2>/dev/null | cut -f1) (./backup)"
echo "  Database-backup: $(du -sh ../database-backup 2>/dev/null | cut -f1) (./database-backup)"
echo "  Logs: $(du -sh ../logs 2>/dev/null | cut -f1) (./logs)"
echo ""

echo "================================================"
