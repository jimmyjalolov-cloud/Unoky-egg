#!/usr/bin/env bash
# Резервная копия базы UNOKY перед обновлением (миграции применяются при старте сервера).
#
#   Docker (прод):   tools/backup-db.sh                 # берёт базу из контейнера postgres docker-compose.prod.yml
#   Свой сервер:     DATABASE_URL=postgres://... tools/backup-db.sh
#
# Копия: backups/unoky-ГГГГММДД-ЧЧММСС.sql.gz (каталог можно сменить: BACKUP_DIR=/путь).
# Хранится KEEP последних копий (по умолчанию 14). Восстановление — в конце файла.
set -euo pipefail

BACKUP_DIR="${BACKUP_DIR:-$(cd "$(dirname "$0")/.." && pwd)/backups}"
KEEP="${KEEP:-14}"
COMPOSE_FILE="${COMPOSE_FILE:-docker-compose.prod.yml}"
STAMP="$(date +%Y%m%d-%H%M%S)"
OUT="$BACKUP_DIR/unoky-$STAMP.sql.gz"

mkdir -p "$BACKUP_DIR"
chmod 700 "$BACKUP_DIR"   # в копии личные данные игроков — только владельцу сервера
umask 077

if [ -n "${DATABASE_URL:-}" ]; then
  echo "Копия по DATABASE_URL → $OUT"
  pg_dump --no-owner --no-privileges "$DATABASE_URL" | gzip -9 > "$OUT.tmp"
else
  echo "Копия из контейнера postgres ($COMPOSE_FILE) → $OUT"
  docker compose -f "$COMPOSE_FILE" exec -T postgres sh -c 'pg_dump --no-owner --no-privileges -U "$POSTGRES_USER" "$POSTGRES_DB"' | gzip -9 > "$OUT.tmp"
fi

# Пустая или оборванная копия не должна выглядеть как удачная
if ! gzip -t "$OUT.tmp" || [ "$(gzip -dc "$OUT.tmp" | head -c 4096 | wc -c)" -lt 100 ]; then
  rm -f "$OUT.tmp"
  echo "ОШИБКА: копия пустая или повреждена — обновление не продолжайте" >&2
  exit 1
fi
mv "$OUT.tmp" "$OUT"
echo "Готово: $(du -h "$OUT" | cut -f1)  $OUT"

# Старые копии: оставляем KEEP последних
ls -1t "$BACKUP_DIR"/unoky-*.sql.gz 2>/dev/null | tail -n +"$((KEEP + 1))" | xargs -r rm -f

# Восстановление (ОСТОРОЖНО: перезапишет данные):
#   gunzip -c backups/unoky-....sql.gz | docker compose -f docker-compose.prod.yml exec -T postgres sh -c 'psql -U "$POSTGRES_USER" "$POSTGRES_DB"'
#   gunzip -c backups/unoky-....sql.gz | psql "$DATABASE_URL"
