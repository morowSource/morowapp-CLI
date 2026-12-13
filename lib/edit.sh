#!/usr/bin/env bash
# Редактор файлов приложения через neovim (VSCode-бинды) на сервере.
#
# Использование:
#   morowctl edit <app-slug>        # редактировать бандл приложения
#   morowctl edit --user            # редактировать личную папку
#
# Открывает neovim на сервере в каталоге файлов, с конфигом VSCode-биндов.
# Требует neovim на сервере (apt install neovim).

cmd_edit() {
  local scope="app" slug=""
  for arg in "$@"; do
    case "$arg" in
      --user) scope="user" ;;
      *) slug="$arg" ;;
    esac
  done

  remote_check || exit 1

  local target
  if [ "$scope" = "user" ]; then
    target="$REMOTE_DATA_DIR/userfiles"
    info "Редактор: личная папка пользователя"
  else
    [ -z "$slug" ] && { err "укажи slug приложения: morowctl edit <slug>"; exit 1; }
    # Найдём app_id по slug.
    local app_id
    app_id="$(morow_ssh "sqlite3 $REMOTE_DATA_DIR/morow.db \"SELECT id FROM apps WHERE slug='$slug' AND status!='deleted' LIMIT 1;\"" 2>/dev/null)"
    [ -z "$app_id" ] && { err "приложение '$slug' не найдено"; exit 1; }
    target="$REMOTE_APP_DIR/current/bundles/$app_id"
    info "Редактор: приложение $slug ($app_id)"
  fi

  # Установить конфиг neovim (VSCode-бинды), если ещё нет.
  if [ -f "$SCRIPT_DIR/nvim/init.lua" ]; then
    morow_ssh "mkdir -p ~/.config/nvim"
    morow_scp "$SCRIPT_DIR/nvim/init.lua" "$MOROW_USER@$MOROW_HOST:~/.config/nvim/init.lua" >/dev/null 2>&1
  fi

  # Проверить наличие neovim.
  if ! morow_ssh "command -v nvim >/dev/null 2>&1"; then
    warn "neovim не установлен на сервере. Устанавливаю..."
    morow_ssh "apt-get install -y neovim >/dev/null 2>&1 || true"
  fi

  info "Открываю neovim (Ctrl+S — сохранить, Ctrl+Q — выйти)..."
  # -t требует TTY; используем ssh -t
  sshpass -e ssh -t -o StrictHostKeyChecking=no "$MOROW_USER@$MOROW_HOST" \
    "cd '$target' 2>/dev/null || { echo 'каталог не найден: $target'; exit 1; }; nvim ."
}
