#!/usr/bin/env bash
# Обёртки для удалённых команд и проверок.

# Проверить, что сервер доступен.
remote_check() {
  if ! morow_ssh "echo ok" >/dev/null 2>&1; then
    err "Сервер $MOROW_HOST недоступен"
    return 1
  fi
  return 0
}

# Проверить здоровье сервиса.
remote_health() {
  morow_ssh "curl -s -m 5 http://127.0.0.1:$REMOTE_PORT/api/health" 2>/dev/null
}

# Выполнить команду на сервере (обёртка с обработкой ошибок).
cmd_ssh() {
  remote_check || exit 1
  morow_ssh "$@"
}

# Скачать БД локально.
cmd_pull_db() {
  local out="${1:-/tmp/morow-$(date +%Y%m%d-%H%M%S).db}"
  remote_check || exit 1
  info "Копирую БД на сервере (с учётом WAL)..."
  morow_ssh "python3 -c \"
import sqlite3
src=sqlite3.connect('/var/lib/morowapps/morow.db')
dst=sqlite3.connect('/tmp/morow-snapshot.db')
src.backup(dst)
dst.close(); src.close()
print('snapshot ok')
\""
  info "Скачиваю $out..."
  morow_scp "$MOROW_USER@$MOROW_HOST:/tmp/morow-snapshot.db" "$out" 2>&1 | tail -1
  morow_ssh "rm -f /tmp/morow-snapshot.db"
  ok "БД сохранена: $out ($(du -h "$out" | cut -f1))"
}
