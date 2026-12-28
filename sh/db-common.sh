#!/bin/sh

pgpass_escape() {
    printf '%s\n' "$1" | sed 's/[:\\]/\\&/g'
}

setup_pgpass() {
    PG_WORK_DIR=$(mktemp -d) || return 1
    trap 'rm -rf "$PG_WORK_DIR"' EXIT
    PGPASSFILE="$PG_WORK_DIR/pgpass"
    export PGPASSFILE

    (
        umask 077
        printf '127.0.0.1:5432:%s:%s:%s\n' \
            "$1" "$(pgpass_escape "$POSTGRES_USER")" "$(pgpass_escape "$POSTGRES_PASSWORD")" > "$PGPASSFILE"
    )
}

restore_psql() {
    psql -h 127.0.0.1 -p 5432 -U "$POSTGRES_USER" -X -w -v ON_ERROR_STOP=1 "$@"
}

restore_sql() (
    case "$2" in
        *.gz)
            # A FIFO lets a POSIX shell check both exit statuses without buffering the dump.
            fifo="$PG_WORK_DIR/restore.sql"
            mkfifo "$fifo" || exit 1
            trap 'rm -f "$fifo"' EXIT
            gzip -dc -- "$2" > "$fifo" &
            gzip_pid=$!
            sql_status=0
            gzip_status=0
            restore_psql -d "$1" < "$fifo" || sql_status=$?
            wait "$gzip_pid" || gzip_status=$?
            [ "$sql_status" -eq 0 ] || exit "$sql_status"
            exit "$gzip_status"
            ;;
        *)
            restore_psql -d "$1" < "$2"
            ;;
    esac
)
