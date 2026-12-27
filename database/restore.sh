#!/usr/bin/env bash

set -Eeuo pipefail
umask 077

if [[ $# -lt 3 || $# -gt 6 ]]; then
    echo "Usage: $0 <database> <mysql_user> <backup_dir> [--fresh|--create|--resume|--dry-run] [threads] [--ignore-version]"
    exit 1
fi

DATABASE="$1"
MYSQL_USER="$2"
BACKUP_DIR="$3"
shift 3
MODE="--dry-run"
THREADS="4"
IGNORE_VERSION="false"
mode_set=false
threads_set=false
for arg in "$@"; do
    case "$arg" in
        --fresh|--create|--resume|--dry-run)
            if $mode_set; then echo "ERROR: Specify one mode."; exit 1; fi
            MODE="$arg"; mode_set=true ;;
        --ignore-version)
            if [[ "$IGNORE_VERSION" == true ]]; then echo "ERROR: Duplicate version override."; exit 1; fi
            IGNORE_VERSION=true ;;
        *)
            if $threads_set || [[ ! "$arg" =~ ^[1-9][0-9]*$ ]]; then
                echo "ERROR: Invalid argument: $arg"; exit 1
            fi
            THREADS="$arg"; threads_set=true ;;
    esac
done

MYSQL_SOCKET="/var/run/mysqld/mysqld.sock"
EXPECTED_HOST="HOST_NAME-staging"

if [[ "$(hostname -s)" != "$EXPECTED_HOST" ]]; then
    echo "ERROR: Restore is only allowed on $EXPECTED_HOST."
    exit 1
fi
if [[ ! "$DATABASE" =~ ^[a-zA-Z0-9_-]+$ ]] || (( ${#DATABASE} > 64 )); then
    echo "ERROR: Invalid database name."
    exit 1
fi
case "${DATABASE,,}" in
    mysql|sys|information_schema|performance_schema)
        echo "ERROR: System schemas cannot be restored."
        exit 1 ;;
esac
if [[ ! -d "$BACKUP_DIR" ]]; then
    echo "ERROR: Backup directory does not exist."
    exit 1
fi
BACKUP_DIR=$(realpath "$BACKUP_DIR")
if [[ ! -f "$BACKUP_DIR/@.done.json" ]]; then
    echo "ERROR: Backup is incomplete."
    exit 1
fi

# Prevent concurrent restores started by this script.
exec 9>/run/lock/HOST_NAME-mysql-restore.lock
flock -n 9 || { echo "Another restore is already running."; exit 1; }
START_TIME=$(date +%s)
# Grow the buffer pool only when the server has RAM to spare.
MEM_AVAILABLE_MB=$(awk '/^MemAvailable:/ {print int($2 / 1024)}' /proc/meminfo)
export DATABASE BACKUP_DIR MODE THREADS IGNORE_VERSION MEM_AVAILABLE_MB

echo "========================================"
echo "MySQL parallel restore"
echo "Database: $DATABASE"
echo "User:     $MYSQL_USER"
echo "Threads:  $THREADS"
echo "Backup:   $BACKUP_DIR"
echo "Mode:     $MODE"
echo "Ignore version: $IGNORE_VERSION"
echo "========================================"
du -sh "$BACKUP_DIR"
free -h
df -h /var/lib/mysql

if [[ "$MODE" == "--fresh" ]]; then
    echo "WARNING: Database $DATABASE will be deleted after preflight."
    read -r -p "Type DROP $DATABASE to continue: " CONFIRMATION
    if [[ "$CONFIRMATION" != "DROP $DATABASE" ]]; then
        echo "Restore cancelled."
        exit 1
    fi
fi

mysqlsh \
    --mysql \
    --js \
    --local-infile=ON \
    --user="$MYSQL_USER" \
    --password \
    --socket="$MYSQL_SOCKET" \
    --execute='
        const database = os.getenv("DATABASE");
        const backupDir = os.getenv("BACKUP_DIR");
        const mode = os.getenv("MODE");
        const uuid = String(session.runSql("SELECT @@server_uuid").fetchOne()[0]);
        if (!/^[a-zA-Z0-9-]+$/.test(uuid)) throw new Error("Invalid server UUID");
        const progressFile = backupDir + "/.load-progress-" + uuid + "-" + database + ".json";
        const exists = Number(session.runSql(
            "SELECT COUNT(*) FROM information_schema.SCHEMATA WHERE SCHEMA_NAME = ?", [database]
        ).fetchOne()[0]) > 0;
        if (mode === "--create" && exists) throw new Error("Target database already exists");
        if (mode === "--create" && os.path.isfile(progressFile)) {
            throw new Error("Progress file already exists; choose --resume or --fresh after review");
        }
        if (mode === "--resume" && (!exists || !os.path.isfile(progressFile))) {
            throw new Error("Resume requires the target database and its matching progress file");
        }
        const options = {
            schema: database,
            threads: Number(os.getenv("THREADS")),
            backgroundThreads: 2,
            skipBinlog: true,
            deferTableIndexes: "fulltext",
            loadIndexes: true,
            sessionInitSQL: [
                "SET SESSION innodb_ddl_buffer_size = 268435456"
            ],
            ignoreVersion: os.getenv("IGNORE_VERSION") === "true",
            maxBytesPerTransaction: "64M",
            showProgress: true,
            progressFile: progressFile
        };
        if (options.ignoreVersion) println("WARNING: Version checks are bypassed; compatibility is not guaranteed.");
        // Existing objects are expected before a fresh restore. This option is
        // used only in preflight, never for the actual import.
        const preflight = Object.assign({}, options, {
            dryRun: true,
            ignoreExistingObjects: mode === "--fresh" || mode === "--dry-run"
        });
        if (mode !== "--resume") preflight.progressFile = "";
        {
            // Runtime-only changes; every original value is put back in finally.
            const GiB = 1024 * 1024 * 1024;
            const original = {};
            const getGlobal = (name) => Number(session.runSql("SELECT @@GLOBAL." + name).fetchOne()[0]);
            const setGlobal = (name, value) => {
                original[name] = getGlobal(name);
                println("Setting " + name + ": " + original[name] + " -> " + value);
                session.runSql("SET GLOBAL " + name + " = " + value);
            };
            const raiseGlobal = (name, value) => {
                if (getGlobal(name) < value) setGlobal(name, value);
            };
            let cleanupFailed = false;
            try {
                setGlobal("local_infile", 1);
                println("Running loader preflight (no schema/data changes).");
                util.loadDump(backupDir, preflight);
                if (mode !== "--dry-run") {
                    setGlobal("innodb_flush_log_at_trx_commit", 2);
                    raiseGlobal("innodb_redo_log_capacity", 4 * GiB);
                    if (Number(os.getenv("MEM_AVAILABLE_MB")) >= 3072) {
                        raiseGlobal("innodb_buffer_pool_size", 4 * GiB);
                    } else {
                        println("Less than 3 GiB RAM available; buffer pool left unchanged.");
                    }
                    if (mode === "--fresh") {
                        session.runSql("SET SESSION sql_log_bin = 0");
                        session.runSql("DROP DATABASE IF EXISTS `" + database + "`");
                        options.resetProgress = true;
                    }
                    util.loadDump(backupDir, options);
                    println("Restore completed successfully.");
                }
            } finally {
                for (const name of Object.keys(original).reverse()) {
                    try {
                        session.runSql("SET GLOBAL " + name + " = " + original[name]);
                    } catch (e) {
                        cleanupFailed = true;
                        println("ERROR restoring " + name + " to " + original[name] + ": " + e);
                    }
                }
                if (cleanupFailed) throw new Error("Could not restore all MySQL settings; check them manually");
                println("Original MySQL settings restored.");
            }
        }
    '

DURATION=$(( $(date +%s) - START_TIME ))
echo "========================================"
echo "Operation successful"
echo "Duration: $((DURATION / 60))m $((DURATION % 60))s"
echo "========================================"
