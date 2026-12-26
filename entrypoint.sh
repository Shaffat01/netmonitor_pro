#!/bin/sh
# ---------------------------------------------------------
#  First-run bootstrap for NetMonitor Pro
#  - creates the data directory
#  - seeds nodes.db from the bundled snapshot (297 nodes)
#    ONLY if the volume does not have a database yet
# ---------------------------------------------------------
set -e

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
SEED_DB="${SEED_DB:-$SCRIPT_DIR/seed/nodes.db}"
DB_DIR="${DB_DIR:-/data}"
mkdir -p "$DB_DIR" "${UPLOAD_FOLDER:-$DB_DIR/uploads}"

if [ ! -f "$DB_DIR/nodes.db" ]; then
    if [ -f "$SEED_DB" ]; then
        echo "[ENTRYPOINT] No database found -> seeding from bundled snapshot ($SEED_DB)"
        cp "$SEED_DB" "$DB_DIR/nodes.db"
    else
        echo "[ENTRYPOINT] No database found -> starting with an empty database"
    fi
else
    echo "[ENTRYPOINT] Using existing database: $DB_DIR/nodes.db"
fi

echo "[ENTRYPOINT] DATABASE_URL=${DATABASE_URL}"
echo "[ENTRYPOINT] Starting: $*"

exec "$@"
