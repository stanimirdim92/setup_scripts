# Staging: DB_NAME-staging

MySQL is 9.7.0, 9.7.2 or 9.7.4, depending on the server.

## 1. Diagnostics

Run these first.

```bash
hostname -s
free -h
swapon --show
vmstat 1 10
df -h /var/lib/mysql /usr/local/www/USER_NAME
mysqlsh --version
```

```bash
mysql -uroot -p <<'SQL'
SELECT VERSION();
SHOW GLOBAL VARIABLES WHERE Variable_name IN (
  'innodb_buffer_pool_size','innodb_redo_log_capacity','innodb_flush_log_at_trx_commit',
  'innodb_doublewrite','innodb_io_capacity','innodb_io_capacity_max',
  'innodb_ddl_buffer_size','local_infile'
);
SHOW GLOBAL STATUS WHERE Variable_name IN (
  'Innodb_log_waits','Innodb_buffer_pool_wait_free','Innodb_buffer_pool_pages_dirty',
  'Innodb_buffer_pool_pages_free','Threads_connected'
);
SQL
```

## 2. Select a backup

Find completed backups:

```bash
find /usr/local/www/USER_NAME/mysql-backups -name '@.done.json' -print
```

Run from the directory containing `restore.sh`. Replace `TIMESTAMP` with the actual backup directory name:

```bash
chmod +x restore.sh
BACKUP_DIR=/usr/local/www/USER_NAME/mysql-backups/DB_NAME_TIMESTAMP
```

## 3. Restore

| Mode | Use when | Target database |
|---|---|---|
| `--dry-run` | Checking a dump before loading it | Not changed |
| `--create` | Loading into a new database | Must not exist |
| `--fresh` | Replacing an existing database | **Dropped** and reloaded |
| `--resume` | Continuing an interrupted restore | Must be the partially loaded one |

### Dry run

Checks loader metadata and options without loading. It temporarily enables `local_infile` if necessary, then restores it. It permits existing objects during this check, and it cannot prove full compatibility between server versions.

```bash
./restore.sh DB_NAME root "$BACKUP_DIR" --dry-run 4
```

If the version check blocks the operation, review compatibility first. Add `--ignore-version` explicitly to the dry run and to the chosen restore only after accepting the risk. It does not convert incompatible SQL or data.

```bash
./restore.sh DB_NAME root "$BACKUP_DIR" --dry-run 4 --ignore-version
```

### Create

Requires that the target database does not exist. Use an account that can see all databases, and prevent concurrent schema changes.

```bash
./restore.sh DB_NAME_test root "$BACKUP_DIR" --create 4 --ignore-version
```

### Fresh

> **Destructive: this drops the target database.**

1. Stop application traffic, Horizon and the scheduler.
2. Preserve staging data.
3. Verify the backup.
4. Run the command, then type the requested confirmation.

A loader preflight runs before the database is dropped.

```bash
./restore.sh DB_NAME root "$BACKUP_DIR" --fresh 4 --ignore-version
```

### Resume

- Use the same dump, server and target after an interrupted restore.
- Do not change the partially loaded database or dump.
- Keep the progress file. Resume requires the target-specific progress file created by this script.
- Progress files created by the old script are not used automatically.

```bash
./restore.sh DB_NAME root "$BACKUP_DIR" --resume 4 --ignore-version
```

### Temporary MySQL settings

During `--create`, `--fresh` and `--resume`, the script changes these settings at runtime and puts the original values back at the end:

| Setting | Value during the load |
|---|---|
| `local_infile` | `ON` (also during `--dry-run`) |
| `innodb_flush_log_at_trx_commit` | `2` |
| `innodb_redo_log_capacity` | At least 4 GiB |
| `innodb_buffer_pool_size` | At least 4 GiB, if 3 GiB of RAM is available at the start |

## 4. Monitor

Run each in a separate terminal during the restore.

```bash
vmstat 1
```

```bash
iostat -xz 1
```

```bash
top -H -p $(pidof mysqld)
```

## 5. After the restore

The script restores global settings on ordinary errors, but cannot guarantee cleanup after a crash, forced kill, server loss, or failed `SET`. Check them manually.

Verify settings, schema and application behavior before restarting workers:

```bash
mysql -uroot -p <<'SQL'
SELECT @@GLOBAL.innodb_flush_log_at_trx_commit, @@GLOBAL.local_infile,
  @@GLOBAL.innodb_redo_log_capacity, @@GLOBAL.innodb_buffer_pool_size;
SELECT TABLE_SCHEMA, COUNT(*) AS tables_count
FROM information_schema.TABLES
WHERE TABLE_SCHEMA='DB_NAME'
GROUP BY TABLE_SCHEMA;
SQL
```

Normal durability, if staging previously had flush=0:

```bash
mysql -uroot -p -e 'SET GLOBAL innodb_flush_log_at_trx_commit=1;'
```

Disable `local_infile` if not otherwise required:

```bash
mysql -uroot -p -e 'SET GLOBAL local_infile=OFF;'
```
