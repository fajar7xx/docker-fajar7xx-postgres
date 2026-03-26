#!/bin/sh

# connect.sh - Quick connect to PostgreSQL database
# Usage: sh connect.sh [user]  OR  bash connect.sh  OR  ./connect.sh

# Load environment variables
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
ENV_FILE="$SCRIPT_DIR/../.env"

if [ ! -f "$ENV_FILE" ]; then
    echo "Error: .env file not found at $ENV_FILE"
    exit 1
fi

. "$ENV_FILE"

# Determine user (default to POSTGRES_USER, or use parameter)
if [ -n "$1" ]; then
    USER="$1"
else
    USER="$POSTGRES_USER"
fi

echo "================================================"
echo "Connecting to PostgreSQL"
echo "================================================"
echo "Database: $POSTGRES_DB"
echo "User: $USER"
echo "Host: 127.0.0.1:5432"
echo "================================================"
echo ""

# Connect to database
PGPASSWORD="$POSTGRES_PASSWORD" psql -h 127.0.0.1 -p 5432 -U "$USER" -d "$POSTGRES_DB"
