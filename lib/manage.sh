#!/usr/bin/env bash
# Управление сервисом.

cmd_status() {
  remote_check || exit 1
  info "Статус morowApps на $MOROW_HOST"
  morow_ssh "
    echo -n '  сервис:   '; systemctl is-active $REMOTE_SERVICE
    echo -n '  health:   '; curl -s -m 5 http://127.0.0.1:$REMOTE_PORT/api/health
    echo
    pid=\$(systemctl show -p MainPID --value $REMOTE_SERVICE)
    echo -n '  RSS:      '; ps -o rss= -p \$pid 2>/dev/null | awk '{printf \"%.1f MB\n\", \$1/1024}'
    echo -n '  uptime:   '; systemctl show -p ActiveEnterTimestamp --value $REMOTE_SERVICE
    echo -n '  релиз:    '; basename \$(readlink -f $REMOTE_APP_DIR/current) 2>/dev/null
    echo -n '  RAM free: '; free -h | awk 'NR==2{print \$7}'
    echo -n '  disk:     '; df -h / | awk 'NR==2{print \$4\" свободно (\"\$5\" занято)\"}'
    echo -n '  caddy:    '; systemctl is-active caddy
    echo -n '  stalwart: '; systemctl is-active stalwart
  "
}

cmd_restart() {
  remote_check || exit 1
  info "Перезапуск..."
  morow_ssh "systemctl restart $REMOTE_SERVICE; sleep 2; curl -s -m 5 http://127.0.0.1:$REMOTE_PORT/api/health"
  echo
  ok "Перезапущено"
}

cmd_logs() {
  local follow=0 n=50
  for arg in "$@"; do
    case "$arg" in
      -f|--follow) follow=1 ;;
      *) [[ "$arg" =~ ^[0-9]+$ ]] && n="$arg" ;;
    esac
  done
  remote_check || exit 1
  if [ "$follow" -eq 1 ]; then
    morow_ssh "journalctl -u $REMOTE_SERVICE -f -n $n"
  else
    morow_ssh "journalctl -u $REMOTE_SERVICE --no-pager -n $n"
  fi
}

cmd_env() {
  remote_check || exit 1
  info "Конфигурация (секреты скрыты):"
  morow_ssh "grep -vE 'SECRET|ENC_KEY|PASS|TOKEN' $REMOTE_ENV | grep -v '^#' | grep ."
}

cmd_set_env() {
  local kv="$1"
  [ -z "$kv" ] && { err "использование: set-env KEY=VALUE"; exit 1; }
  local key="${kv%%=*}"
  remote_check || exit 1
  info "Устанавливаю $key..."
  morow_ssh "
    if grep -q '^$key=' $REMOTE_ENV; then
      sed -i 's|^$key=.*|$kv|' $REMOTE_ENV
    else
      echo '$kv' >> $REMOTE_ENV
    fi
    systemctl restart $REMOTE_SERVICE
    sleep 2
    curl -s -m 5 http://127.0.0.1:$REMOTE_PORT/api/health
  "
  echo
  ok "Готово"
}
