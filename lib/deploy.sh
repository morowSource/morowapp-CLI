#!/usr/bin/env bash
# Деплой и откат.

RELEASES_DIR="/opt/morowapps/releases"

# Собрать и задеплоить.
cmd_deploy() {
  local do_backend=0 do_web=0 do_docs=0
  local any=0
  for arg in "$@"; do
    case "$arg" in
      --backend) do_backend=1; any=1 ;;
      --web)     do_web=1; any=1 ;;
      --docs)    do_docs=1; any=1 ;;
    esac
  done
  [ "$any" -eq 0 ] && { do_backend=1; do_web=1; do_docs=1; }

  remote_check || exit 1

  if [ "$do_backend" -eq 1 ]; then
    info "Сборка backend (release)..."
    ( cd "$LOCAL_BACKEND" && source "$HOME/.cargo/env" 2>/dev/null; cargo build --release 2>&1 | tail -1 )
    [ -f "$LOCAL_BACKEND/target/release/morowapps" ] || { err "сборка backend не удалась"; exit 1; }
    ok "backend собран"
  fi

  if [ "$do_web" -eq 1 ]; then
    info "Сборка web..."
    ( cd "$LOCAL_WEB" && npm run build 2>&1 | tail -1 )
    ok "web собран"
  fi

  if [ "$do_docs" -eq 1 ]; then
    info "Сборка документации..."
    node "$LOCAL_ROOT/tools/build-docs.mjs" "$LOCAL_DOCS_SRC" "$LOCAL_DOCS_DIST" 2>&1 | tail -1
    ok "документация собрана"
  fi

  # Создать релиз на сервере.
  local ts
  ts="$(date +%Y%m%d-%H%M%S)"
  info "Создаю релиз $ts на сервере..."
  morow_ssh "mkdir -p $RELEASES_DIR/$ts"

  # Всегда включаем бинарник: если не собирали — берём из текущего релиза.
  if [ "$do_backend" -eq 0 ]; then
    info "Бинарник не собирался — беру из текущего релиза"
    morow_ssh "
      if [ -e $REMOTE_APP_DIR/current/morowapps ]; then
        cp -f $REMOTE_APP_DIR/current/morowapps $RELEASES_DIR/$ts/morowapps
        chmod +x $RELEASES_DIR/$ts/morowapps
      fi
    "
  fi

  # Копировать артефакты в релиз.
  if [ "$do_backend" -eq 1 ]; then
    morow_scp "$LOCAL_BACKEND/target/release/morowapps" "$MOROW_USER@$MOROW_HOST:$RELEASES_DIR/$ts/morowapps" 2>&1 | tail -1
  fi
  if [ "$do_web" -eq 1 ]; then
    morow_ssh "rm -rf $RELEASES_DIR/$ts/web"
    morow_scp -r "$LOCAL_WEB/dist" "$MOROW_USER@$MOROW_HOST:$RELEASES_DIR/$ts/web" 2>&1 | tail -1
  fi
  if [ "$do_docs" -eq 1 ]; then
    morow_ssh "rm -rf $RELEASES_DIR/$ts/docs-dist"
    morow_scp -r "$LOCAL_DOCS_DIST" "$MOROW_USER@$MOROW_HOST:$RELEASES_DIR/$ts/docs-dist" 2>&1 | tail -1
  fi

  # Активировать релиз (симлинк current).
  info "Активирую релиз..."
  morow_ssh "
    set -e
    chmod +x $RELEASES_DIR/$ts/morowapps 2>/dev/null || true
    # Текущие артефакты, которых нет в этом релизе, переносим из предыдущего.
    if [ -L $REMOTE_APP_DIR/current ]; then
      prev=\$(readlink -f $REMOTE_APP_DIR/current)
      for item in morowapps web docs-dist; do
        if [ ! -e $RELEASES_DIR/$ts/\$item ] && [ -e \$prev/\$item ]; then
          ln -s \$prev/\$item $RELEASES_DIR/$ts/\$item
        fi
      done
    fi
    ln -sfn $RELEASES_DIR/$ts $REMOTE_APP_DIR/current
    # Обновить рабочие пути.
    ln -sfn $REMOTE_APP_DIR/current/morowapps $REMOTE_APP_DIR/morowapps
    ln -sfn $REMOTE_APP_DIR/current/web $REMOTE_APP_DIR/web
    ln -sfn $REMOTE_APP_DIR/current/docs-dist $REMOTE_APP_DIR/docs-dist
    systemctl restart $REMOTE_SERVICE
    sleep 3
  "

  # Проверка здоровья.
  local health
  health="$(remote_health)"
  if echo "$health" | grep -q '"status":"ok"'; then
    ok "Задеплоено: релиз $ts"
    dim "  $health"
  else
    err "Сервис не поднялся после деплоя! Откатываю..."
    cmd_rollback 1
    exit 1
  fi
}

# Откат на N релизов назад.
cmd_rollback() {
  local n="${1:-1}"
  remote_check || exit 1
  info "Откат на $n релиз(ов) назад..."

  morow_ssh "
    set -e
    cd $RELEASES_DIR
    # Список релизов по убыванию даты.
    mapfile -t rels < <(ls -1d */ 2>/dev/null | sed 's#/##' | sort -r)
    if [ \${#rels[@]} -lt 2 ]; then
      echo 'NO_PREV'
      exit 0
    fi
    target=\${rels[$n]}
    echo \"target=\$target\"
    ln -sfn $RELEASES_DIR/\$target $REMOTE_APP_DIR/current
    ln -sfn $REMOTE_APP_DIR/current/morowapps $REMOTE_APP_DIR/morowapps
    ln -sfn $REMOTE_APP_DIR/current/web $REMOTE_APP_DIR/web
    ln -sfn $REMOTE_APP_DIR/current/docs-dist $REMOTE_APP_DIR/docs-dist
    systemctl restart $REMOTE_SERVICE
    sleep 3
  " | tee /tmp/morow-rollback.out

  if grep -q 'NO_PREV' /tmp/morow-rollback.out; then
    warn "Предыдущих релизов нет — откатывать некуда"
    return
  fi

  local health
  health="$(remote_health)"
  if echo "$health" | grep -q '"status":"ok"'; then
    ok "Откат выполнен"
    dim "  $health"
  else
    err "Сервис не поднялся после отката"
  fi
}

# Список релизов.
cmd_releases() {
  remote_check || exit 1
  info "Релизы:"
  morow_ssh "
    cd $RELEASES_DIR 2>/dev/null || { echo 'нет релизов'; exit 0; }
    current=\$(basename \$(readlink -f $REMOTE_APP_DIR/current) 2>/dev/null)
    for d in \$(ls -1d */ 2>/dev/null | sed 's#/##' | sort -r); do
      mark=''
      [ \"\$d\" = \"\$current\" ] && mark=' ← текущий'
      size=\$(du -sh \$d 2>/dev/null | cut -f1)
      echo \"  \$d  (\$size)\$mark\"
    done
  "
}
