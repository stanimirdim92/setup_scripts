# Production: DB_NAME-main-db

Run the diagnostics first. Do not start a backup while memory is critically low.

MySQL is 9.7.0, 9.7.2 or 9.7.4, depending on the server.

## 1. Diagnostics

### System

```bash
free -h
swapon --show
vmstat 1 10
ps -eo pid,comm,rss,%mem --sort=-rss | head -20
ps -C mysqld,mysqlsh -o pid,comm,rss,%mem,%cpu
findmnt -t tmpfs
df -hT /tmp /dev/shm /var/lib/mysql /var/backups
ipcs -m
grep -E 'MemAvailable|Shmem|Swap|AnonPages|SReclaimable|Unevictable' /proc/meminfo
journalctl -k --since '2 hours ago' | grep -Ei 'oom|out of memory|killed process'
```

### MySQL

Prompts for the password.

```bash
mysql -uroot -p <<'SQL'
SHOW GLOBAL VARIABLES WHERE Variable_name IN (
  'innodb_buffer_pool_size','innodb_buffer_pool_instances','max_connections',
  'temptable_max_ram','temptable_max_mmap','tmp_table_size','max_heap_table_size',
  'sort_buffer_size','join_buffer_size','read_buffer_size','read_rnd_buffer_size',
  'thread_cache_size','table_open_cache'
);
SHOW GLOBAL STATUS WHERE Variable_name IN (
  'Max_used_connections','Threads_connected','Threads_running','Threads_cached','Uptime'
);
SELECT EVENT_NAME,
  ROUND(CURRENT_NUMBER_OF_BYTES_USED/1048576,2) AS current_mb,
  ROUND(HIGH_NUMBER_OF_BYTES_USED/1048576,2) AS peak_mb
FROM performance_schema.memory_summary_global_by_event_name
ORDER BY CURRENT_NUMBER_OF_BYTES_USED DESC LIMIT 25;
SHOW FULL PROCESSLIST;
SQL
```

Existing swap is 8 GiB. Keep the 20.25 GiB buffer pool unless diagnostics justify changes.

## 2. Backup

Run commands individually from the directory containing `backup.sh`.

Defaults: 6 threads, 128M chunks, unlimited rate, disk-backed `/var/backups/mysql`.

```bash
chmod +x backup.sh
```

Local backup only:

```bash
./backup.sh DB_NAME root
```

Backup and transfer (replace `STAGING_IP` or use a resolvable staging hostname):

```bash
STAGING_HOST="USER_NAME@STAGING_IP" ./backup.sh DB_NAME root
```

## 3. Manual transfer

Select an existing completed backup and use a **new** destination.

```bash
BACKUP_DIR=/var/backups/mysql/DB_NAME_YYYY-MM-DD_HH-MM-SS
STAGING_HOST=USER_NAME@STAGING_IP
DEST=/usr/local/www/USER_NAME/mysql-backups/$(basename "$BACKUP_DIR")
```

`@.done.json` marks a complete backup, so it is transferred last.

```bash
test -f "$BACKUP_DIR/@.done.json" && ssh -p 7722 "$STAGING_HOST" "test \"\$(hostname -s)\" = DB_NAME-staging && mkdir -p /usr/local/www/USER_NAME/mysql-backups && mkdir '$DEST'" && \
rsync -avh --partial --info=progress2 -e 'ssh -p 7722' --exclude='@.done.json' "$BACKUP_DIR/" "$STAGING_HOST:$DEST/" && \
rsync -avh -e 'ssh -p 7722' "$BACKUP_DIR/@.done.json" "$STAGING_HOST:$DEST/"
```

## 4. Monitor

Run each in a separate terminal.

```bash
watch -n 2 'free -h; ps -C mysqld,mysqlsh -o pid,comm,rss,%mem,%cpu'
```

```bash
vmstat 1
```

```bash
iostat -xz 1
```
