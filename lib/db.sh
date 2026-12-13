#!/usr/bin/env bash
# Управление пользователями, приложениями, лимитами (через SQLite на сервере).

REMOTE_DB="/var/lib/morowapps/morow.db"

# Запустить python-скрипт на сервере (передаётся через stdin).
remote_py() {
  morow_ssh "python3 -" <<PYEOF
import sqlite3
DB = "$REMOTE_DB"
$1
PYEOF
}

cmd_users() {
  remote_check || exit 1
  info "Пользователи:"
  remote_py "
c = sqlite3.connect(DB)
print('%-32s %-10s %-6s %-6s' % ('EMAIL','ROLE','PLAN','VERIF'))
print('-'*58)
for r in c.execute('SELECT email, role, plan, email_verified FROM users ORDER BY created_at'):
    print('%-32s %-10s %-6s %-6s' % (r[0], r[1], r[2], 'да' if r[3] else 'нет'))
print()
print('всего:', c.execute('SELECT COUNT(*) FROM users').fetchone()[0])
"
}

cmd_user_add() {
  local email="$1" role="${2:-user}"
  [ -z "$email" ] && { err "использование: user-add EMAIL [role]"; exit 1; }
  remote_check || exit 1
  local pass
  pass="$(head -c 12 /dev/urandom | base64 | tr -d '/+=' | head -c 16)"
  info "Создаю $email ($role)..."
  remote_py "
import time, os
try:
    from argon2 import PasswordHasher
except ImportError:
    print('NEED_ARGON2'); raise SystemExit
h = PasswordHasher().hash('$pass')
now = int(time.time())
uid = os.urandom(8).hex()
c = sqlite3.connect(DB)
c.execute('INSERT INTO users (id,email,password_hash,display_name,role,plan,email_verified,created_at,updated_at) VALUES (?,?,?,?,?,?,1,?,?)',
          (uid, '$email', h, '$email'.split('@')[0], '$role', 'free', now, now))
c.commit()
print('OK', uid)
"
  echo "  пароль: $pass"
}

cmd_user_verify() {
  local email="$1"
  [ -z "$email" ] && { err "использование: user-verify EMAIL"; exit 1; }
  remote_check || exit 1
  remote_py "
c = sqlite3.connect(DB)
c.execute('UPDATE users SET email_verified=1 WHERE email=?', ('$email',))
c.commit()
print('OK')
"
  ok "Email подтверждён: $email"
}

cmd_user_role() {
  local email="$1" role="$2"
  [ -z "$role" ] && { err "использование: user-role EMAIL ROLE"; exit 1; }
  remote_check || exit 1
  remote_py "
c = sqlite3.connect(DB)
c.execute('UPDATE users SET role=? WHERE email=?', ('$role','$email'))
c.commit()
print('OK')
"
  ok "Роль $email → $role"
}

cmd_user_del() {
  local email="$1"
  [ -z "$email" ] && { err "использование: user-del EMAIL"; exit 1; }
  remote_check || exit 1
  warn "Удаляю $email (каскадно приложения, сессии, ключи)..."
  remote_py "
c = sqlite3.connect(DB)
c.execute('PRAGMA foreign_keys=ON')
c.execute('DELETE FROM users WHERE email=?', ('$email',))
c.commit()
print('OK')
"
  ok "Удалён: $email"
}

cmd_user_pass() {
  local email="$1" pass="$2"
  [ -z "$pass" ] && { err "использование: user-pass EMAIL PASSWORD"; exit 1; }
  remote_check || exit 1
  remote_py "
from argon2 import PasswordHasher
c = sqlite3.connect(DB)
c.execute('UPDATE users SET password_hash=? WHERE email=?', (PasswordHasher().hash('$pass'), '$email'))
c.commit()
print('OK')
"
  ok "Пароль обновлён: $email"
}

cmd_apps() {
  remote_check || exit 1
  info "Приложения:"
  remote_py "
c = sqlite3.connect(DB)
print('%-14s %-24s %-11s %-28s' % ('SLUG','NAME','STATUS','OWNER'))
print('-'*80)
for r in c.execute('''SELECT a.slug, a.name, a.status, COALESCE(u.email,'—')
                      FROM apps a LEFT JOIN users u ON u.id=a.owner_id
                      WHERE a.status!='deleted' ORDER BY a.created_at'''):
    print('%-14s %-24s %-11s %-28s' % (r[0], r[1][:23], r[2], r[3]))
"
}

cmd_app_del() {
  local slug="$1"
  [ -z "$slug" ] && { err "использование: app-del SLUG"; exit 1; }
  remote_check || exit 1
  remote_py "
c = sqlite3.connect(DB)
c.execute(\"UPDATE apps SET status='deleted' WHERE slug=?\", ('$slug',))
c.commit()
print('OK')
"
  ok "Приложение удалено: $slug"
}

cmd_app_owner() {
  local slug="$1" email="$2"
  [ -z "$email" ] && { err "использование: app-owner SLUG EMAIL"; exit 1; }
  remote_check || exit 1
  remote_py "
c = sqlite3.connect(DB)
c.execute('UPDATE apps SET owner_id=(SELECT id FROM users WHERE email=?) WHERE slug=?', ('$email','$slug'))
c.commit()
print('OK')
"
  ok "Владелец $slug → $email"
}

cmd_seed() {
  remote_check || exit 1
  info "Наполняю каталог демо-приложениями..."
  morow_ssh "cd $REMOTE_APP_DIR && bash seed_prod.sh 2>&1" | tail -15
}

cmd_db() {
  remote_check || exit 1
  info "Таблицы в БД:"
  remote_py "
c = sqlite3.connect(DB)
print(' ', [r[0] for r in c.execute(\"SELECT name FROM sqlite_master WHERE type='table'\")])
print('  users:', c.execute('SELECT COUNT(*) FROM users').fetchone()[0])
print('  apps: ', c.execute(\"SELECT COUNT(*) FROM apps WHERE status!='deleted'\").fetchone()[0])
print()
print('  Для локальной копии: morowctl pull-db')
"
}

cmd_limits() {
  remote_check || exit 1
  info "Лимиты тарифов:"
  morow_ssh "curl -s http://127.0.0.1:$REMOTE_PORT/api/plans" | python3 -c "
import sys, json
d = json.load(sys.stdin)
for p in d['plans']:
    print(f\"  {p['id']:<6} app={p['max_app_bytes']//1048576}MB traffic={p['monthly_traffic']//1048576}MB apps={p['max_apps'] or '∞'} idle={p['idle_timeout_s']}s price={p['price_stars']}⭐\")
" 2>/dev/null
}

cmd_set_limit() {
  warn "Лимиты заданы в коде (models.rs). Меняй там и делай 'morowctl deploy --backend'."
  dim "  Файл: $LOCAL_BACKEND/src/models.rs → fn limits()"
}
