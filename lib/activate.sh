#!/usr/bin/env bash
# Атомарная активация релиза на сервере.
#
# Проблема, которую решаем:
#   - Внутри релиза артефакты (web, docs-dist, morowapps) могли быть
#     СИМЛИНКАМИ на предыдущий релиз (когда артефакт не пересобирался).
#   - Рабочие пути /opt/morowapps/web -> current/web создавали ВЛОЖЕННЫЙ
#     симлинк (web -> current/web -> <release>/web), из-за чего повторный
#     деплой ломал раздачу и приходилось чинить руками.
#
# Решение:
#   1. Материализуем артефакты: если внутри релиза симлинк — разворачиваем
#      его в реальные файлы (cp -a --dereference), чтобы релиз был
#      самодостаточным.
#   2. Переключаем current АТОМАРНО через временный симлинк + mv -T.
#   3. Рабочие симлинки пересоздаём с -n (не заходим внутрь директорий).
#   4. Проверка здоровья; при провале — автооткат на предыдущий релиз.

RELEASES_DIR="/opt/morowapps/releases"

# Развернуть симлинк-артефакт в реальные файлы внутри релиза.
# $1 — путь к артефакту внутри релиза (например .../release/web)
_materialize() {
  local p="$1"
  [ -L "$p" ] || return 0        # не симлинк — ок
  local real
  real="$(readlink -f "$p")"
  [ -e "$real" ] || { rm -f "$p"; return 0; }   # битая ссылка — убираем
  rm -f "$p"
  cp -a --dereference "$real" "$p"
}

# Атомарно переключить current на указанный релиз.
# $1 — имя релиза (например 20261213-120000)
_switch_current() {
  local ts="$1"
  local base="/opt/morowapps"
  ln -sfn "$RELEASES_DIR/$ts" "$base/.current.tmp"
  mv -T "$base/.current.tmp" "$base/current"
}

# Пересоздать рабочие симлинки (не заходя внутрь директорий).
_refresh_worklinks() {
  local base="/opt/morowapps"
  ln -sfn "$base/current/morowapps" "$base/morowapps"
  ln -sfn "$base/current/web" "$base/web"
  ln -sfn "$base/current/docs-dist" "$base/docs-dist"
}
