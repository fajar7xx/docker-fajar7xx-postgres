#!/bin/sh

# Create default 'postgres' superuser using password from environment
# This runs automatically on first container start with empty data

psql -v ON_ERROR_STOP=1 --username "$POSTGRES_USER" --dbname "$POSTGRES_DB" <<-EOSQL
    -- Temporarily disable statement logging to prevent password leakage
    SET LOCAL log_statement = 'none';
    DO \$\$
    BEGIN
        IF NOT EXISTS (SELECT FROM pg_roles WHERE rolname = 'postgres') THEN
            CREATE USER postgres WITH SUPERUSER PASSWORD '$POSTGRES_PASSWORD';
        END IF;
    END
    \$\$;
    CREATE EXTENSION IF NOT EXISTS pg_stat_statements;
EOSQL
