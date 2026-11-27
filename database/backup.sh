#!/usr/bin/env bash

set -Eeuo pipefail
umask 077

if [[ $# -lt 2 || $# -gt 3 ]]; then
    echo "Usage: $0 <database> <mysql_user> [threads]"
    exit 1
fi

DATABASE="$1"
MYSQL_USER="$2"
THREADS="${3:-4}"

MYSQL_SOCKET="/var/run/mysqld/mysqld.sock"
BACKUP_ROOT="${BACKUP_ROOT:-/var/backups/mysql}"
CHUNK_SIZE="${CHUNK_SIZE:-128M}"
MAX_RATE="${MAX_RATE:-0}"

EXPECTED_HOST="HOST_NAME-main-db"
if [[ "$(hostname -s)" != "$EXPECTED_HOST" ]]; then
    echo "ERROR: Backup is only allowed on $EXPECTED_HOST."
    exit 1
fi

TIMESTAMP=$(date +%Y-%m-%d_%H-%M-%S)

if [[ ! "$DATABASE" =~ ^[a-zA-Z0-9_-]+$ ]] || (( ${#DATABASE} > 64 )); then
    echo "Invalid database name."
    exit 1
fi

if [[ ! "$THREADS" =~ ^[1-9][0-9]*$ ]]; then
    echo "Invalid thread count."
    exit 1
fi

BACKUP_DIR="${BACKUP_ROOT}/${DATABASE}_${TIMESTAMP}"

STAGING_HOST="${STAGING_HOST:-}"
STAGING_DIR="${STAGING_DIR:-/usr/local/www/USER_NAME/mysql-backups}"
STAGING_PORT="${STAGING_PORT:-7722}"

# Remote paths are used in SSH commands; accept only simple absolute paths.
if [[ -n "$STAGING_HOST" ]]; then
    if [[ ! "$STAGING_HOST" =~ ^[a-zA-Z0-9_][a-zA-Z0-9_.-]*@[a-zA-Z0-9][a-zA-Z0-9.-]*$ ]] ||
       [[ ! "$STAGING_DIR" =~ ^/[a-zA-Z0-9_./-]+$ ]] ||
       [[ "/$STAGING_DIR/" == *"/../"* ]] ||
       [[ ! "$STAGING_PORT" =~ ^[1-9][0-9]{0,4}$ ]] || (( 10#$STAGING_PORT > 65535 )); then
        echo "ERROR: Invalid staging host, directory, or SSH port."
        exit 1
    fi
fi

START_TIME=$(date +%s)

mkdir -p "$BACKUP_ROOT"

FILESYSTEM=$(findmnt -n -o FSTYPE -T "$BACKUP_ROOT")

if [[ "$FILESYSTEM" == "tmpfs" || "$FILESYSTEM" == "ramfs" ]]; then
    echo "ERROR: Backup destination is RAM-backed."
    exit 1
fi

# Prevent multiple concurrent backups
exec 9>"${BACKUP_ROOT}/.${DATABASE}.lock"
flock -n 9 || {
    echo "Another backup is already running."
    exit 1
}

export DATABASE BACKUP_DIR THREADS CHUNK_SIZE MAX_RATE

echo "========================================"
echo "MySQL parallel backup"
echo "Database:    $DATABASE"
echo "User:        $MYSQL_USER"
echo "Threads:     $THREADS"
echo "Chunk size:  $CHUNK_SIZE"
echo "Rate/thread: $MAX_RATE"
echo "Destination: $BACKUP_DIR"
echo "========================================"

df -h "$BACKUP_ROOT"
free -h

mysqlsh \
    --mysql \
    --js \
    --user="$MYSQL_USER" \
    --password \
    --socket="$MYSQL_SOCKET" \
    --execute='
        util.dumpSchemas(
            [os.getenv("DATABASE")],
            os.getenv("BACKUP_DIR"),
            {
                threads: Number(os.getenv("THREADS")),
                compression: "zstd",
                chunking: true,
                bytesPerChunk: os.getenv("CHUNK_SIZE"),
                maxRate: os.getenv("MAX_RATE"),
                consistent: true,
                showProgress: true
            }
        );
    '

if [[ ! -f "$BACKUP_DIR/@.done.json" ]]; then
    echo "ERROR: Backup is incomplete."
    exit 1
fi

echo "Backup size:"
du -sh "$BACKUP_DIR"

if [[ -n "$STAGING_HOST" ]]; then
    echo "Transferring backup..."

    ssh -p "$STAGING_PORT" "$STAGING_HOST" \
        "test \"\$(hostname -s)\" = HOST_NAME-staging && mkdir -p -- '$STAGING_DIR' && test \"\$(findmnt -n -o FSTYPE -T '$STAGING_DIR')\" != tmpfs && test \"\$(findmnt -n -o FSTYPE -T '$STAGING_DIR')\" != ramfs && mkdir -- '$STAGING_DIR/$(basename "$BACKUP_DIR")'"

    rsync -avh \
        --partial \
        -e "ssh -p $STAGING_PORT" \
        --info=progress2 \
        --exclude='@.done.json' \
        "$BACKUP_DIR/" \
        "$STAGING_HOST:$STAGING_DIR/$(basename "$BACKUP_DIR")/"

    # Transfer completion marker last
    rsync -avh \
        -e "ssh -p $STAGING_PORT" \
        "$BACKUP_DIR/@.done.json" \
        "$STAGING_HOST:$STAGING_DIR/$(basename "$BACKUP_DIR")/"

    echo "Transfer completed."
fi

DURATION=$(( $(date +%s) - START_TIME ))

echo "========================================"
echo "Backup successful"
echo "Duration: $((DURATION / 60))m $((DURATION % 60))s"
echo "Location: $BACKUP_DIR"
echo "========================================"
