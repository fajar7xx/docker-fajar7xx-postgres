#!/bin/sh

# restore-all.sh - Restore all SQL files from database-backup folder
# Usage: sh restore-all.sh  OR  bash restore-all.sh  OR  ./restore-all.sh

# Load environment variables
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
ENV_FILE="$SCRIPT_DIR/../.env"
BACKUP_DIR="$SCRIPT_DIR/../database-backup"

if [ ! -f "$ENV_FILE" ]; then
    echo "Error: .env file not found at $ENV_FILE"
    exit 1
fi

. "$ENV_FILE"

# Create temp pgpass and temp file list
PGPASS_TMP="/tmp/pgpass_restoreall_$$"
TEMP_LIST="/tmp/restore_files_$$"
trap 'rm -f "$PGPASS_TMP" "$TEMP_LIST"' EXIT
echo "127.0.0.1:5432:$POSTGRES_DB:$POSTGRES_USER:$POSTGRES_PASSWORD" > "$PGPASS_TMP"
chmod 600 "$PGPASS_TMP"
export PGPASSFILE="$PGPASS_TMP"

# Check if backup directory exists
if [ ! -d "$BACKUP_DIR" ]; then
    echo "Error: Backup directory not found: $BACKUP_DIR"
    exit 1
fi

find "$BACKUP_DIR" -type f \( -name "*.sql" -o -name "*.sql.gz" \) | sort > "$TEMP_LIST"

FILE_COUNT=$(wc -l < "$TEMP_LIST")
FILE_COUNT=$(echo "$FILE_COUNT" | tr -d ' ')

if [ "$FILE_COUNT" -eq 0 ]; then
    echo "Error: No SQL files found in $BACKUP_DIR"
    rm -f "$TEMP_LIST"
    exit 1
fi

echo "================================================"
echo "PostgreSQL Batch Restore"
echo "================================================"
echo "Backup Directory: $BACKUP_DIR"
echo "Target Database: $POSTGRES_DB"
echo "Files Found: $FILE_COUNT"
echo "================================================"
echo ""
echo "Files to restore:"

counter=1
while read -r file; do
    if [ -n "$file" ]; then
        FILE_NAME=$(basename "$file")
        FILE_SIZE=$(du -h "$file" | cut -f1)
        echo "  $counter. $FILE_NAME ($FILE_SIZE)"
        counter=$((counter + 1))
    fi
done < "$TEMP_LIST"

echo ""
echo "================================================"
echo ""
printf "This will restore all files. Continue? (y/n): "
read -r REPLY

if [ "$REPLY" != "y" ] && [ "$REPLY" != "Y" ]; then
    echo "Restore cancelled"
    exit 1
fi

echo ""
SUCCESS_COUNT=0
FAILED_COUNT=0
FAILED_FILES=""
CURRENT=0

while read -r SQL_FILE; do
    if [ -z "$SQL_FILE" ]; then
        continue
    fi

    CURRENT=$((CURRENT + 1))
    FILE_NAME=$(basename "$SQL_FILE")

    echo "================================================"
    echo "[$CURRENT/$FILE_COUNT] Processing: $FILE_NAME"
    echo "================================================"

    case "$SQL_FILE" in
        *.gz)
            gunzip -c "$SQL_FILE" 2>/dev/null | \
                psql -h 127.0.0.1 -p 5432 -U "$POSTGRES_USER" -d "$POSTGRES_DB" 2>/dev/null
            ;;
        *)
            psql -h 127.0.0.1 -p 5432 -U "$POSTGRES_USER" -d "$POSTGRES_DB" < "$SQL_FILE" 2>/dev/null
            ;;
    esac

    if [ $? -eq 0 ]; then
        echo "Success: $FILE_NAME"
        SUCCESS_COUNT=$((SUCCESS_COUNT + 1))
    else
        echo "Failed: $FILE_NAME"
        FAILED_COUNT=$((FAILED_COUNT + 1))
        if [ -z "$FAILED_FILES" ]; then
            FAILED_FILES="$FILE_NAME"
        else
            FAILED_FILES="$FAILED_FILES, $FILE_NAME"
        fi
    fi
    echo ""
done < "$TEMP_LIST"

echo "================================================"
echo "Restore Summary"
echo "================================================"
echo "Successful: $SUCCESS_COUNT"
echo "Failed: $FAILED_COUNT"
echo "Total: $FILE_COUNT"

if [ $FAILED_COUNT -gt 0 ] && [ -n "$FAILED_FILES" ]; then
    echo ""
    echo "Failed files: $FAILED_FILES"
fi

echo "================================================"
