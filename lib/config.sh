#!/usr/bin/env bash
# Конфигурация подключения и путей.
# Секреты НЕ хранятся здесь — задаются через переменные окружения.

# Загрузить локальный env-файл, если есть (не коммитится).
[ -f "$HOME/.morowctl.env" ] && source "$HOME/.morowctl.env"

# Сервер (настрой под себя)
export MOROW_HOST="${MOROW_HOST:-}"
export MOROW_USER="${MOROW_USER:-root}"
export MOROW_PASS="${MOROW_PASS:-}"          # задай через env или ~/.morowctl.env
export MOROW_DOMAIN="${MOROW_DOMAIN:-apps.morow.lol}"

# Пути на сервере
export REMOTE_APP_DIR="/opt/morowapps"
export REMOTE_DATA_DIR="/var/lib/morowapps"
export REMOTE_ENV="/etc/morowapps/env"
export REMOTE_SERVICE="morowapps"
export REMOTE_PORT="8081"

# Локальные исходники
export LOCAL_ROOT="${LOCAL_ROOT:-$HOME/mapp}"
export LOCAL_BACKEND="$LOCAL_ROOT/backend"
export LOCAL_WEB="$LOCAL_ROOT/web"
export LOCAL_DOCS_DIST="$LOCAL_ROOT/docs-dist"
export LOCAL_DOCS_SRC="${LOCAL_DOCS_SRC:-$HOME/morowapps-docs}"

if [ -z "$MOROW_HOST" ] || [ -z "$MOROW_PASS" ]; then
  echo "Ошибка: задай MOROW_HOST и MOROW_PASS (через env или ~/.morowctl.env)" >&2
  exit 1
fi

# sshpass -e читает пароль из переменной SSHPASS.
export SSHPASS="$MOROW_PASS"

# SSH-обёртка
morow_ssh() {
  sshpass -e ssh -o StrictHostKeyChecking=no -o ConnectTimeout=15 \
    "$MOROW_USER@$MOROW_HOST" "$@"
}

morow_scp() {
  sshpass -e scp -o StrictHostKeyChecking=no "$@"
}

# Цвета
if [ -t 1 ]; then
  C_GREEN='\033[0;32m'; C_RED='\033[0;31m'; C_YELLOW='\033[0;33m'
  C_BLUE='\033[0;34m'; C_DIM='\033[2m'; C_RESET='\033[0m'
else
  C_GREEN=''; C_RED=''; C_YELLOW=''; C_BLUE=''; C_DIM=''; C_RESET=''
fi

ok()   { echo -e "${C_GREEN}✓${C_RESET} $*"; }
err()  { echo -e "${C_RED}✗${C_RESET} $*" >&2; }
info() { echo -e "${C_BLUE}→${C_RESET} $*"; }
warn() { echo -e "${C_YELLOW}!${C_RESET} $*"; }
dim()  { echo -e "${C_DIM}$*${C_RESET}"; }
