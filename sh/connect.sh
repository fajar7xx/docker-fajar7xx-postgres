#!/bin/sh

# connect.sh - Quick connect to PostgreSQL database
# Usage: sh connect.sh [user]  OR  bash connect.sh  OR  ./connect.sh

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
ENV_FILE="$SCRIPT_DIR/../.env"

if [ ! -f "$ENV_FILE" ]; then
    echo "Error: .env file not found at $ENV_FILE"
    exit 1
fi

. "$ENV_FILE"

if [ -n "$1" ]; then
    USER="$1"
else
    USER="$POSTGRES_USER"
fi

# Create temp pgpass to avoid password in process list
PGPASS_TMP="/tmp/pgpass_connect_$$"
trap 'rm -f "$PGPASS_TMP"' EXIT
echo "127.0.0.1:5432:$POSTGRES_DB:$USER:$POSTGRES_PASSWORD" > "$PGPASS_TMP"
chmod 600 "$PGPASS_TMP"
export PGPASSFILE="$PGPASS_TMP"

echo "================================================"
echo "Connecting to PostgreSQL"
echo "================================================"
echo "Database: $POSTGRES_DB"
echo "User: $USER"
echo "Host: 127.0.0.1:5432"
echo "================================================"
echo ""

psql -h 127.0.0.1 -p 5432 -U "$USER" -d "$POSTGRES_DB"
