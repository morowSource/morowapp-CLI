#!/bin/sh
# morowctl — установка одной командой.
#
#   curl -fsSL https://raw.githubusercontent.com/morowSource/morowapp-CLI/main/install.sh | sh
#
# Или из локальной копии репозитория: sh install.sh
set -eu

REPO="morowSource/morowapp-CLI"
BRANCH="${MOROW_CLI_BRANCH:-main}"
DEST="${MOROW_BIN_DIR:-/usr/local/bin}"
BIN="morowctl"

echo "→ Устанавливаю morowctl…"

# 1. Скачиваем репозиторий (если запущено не из него).
if [ -f "./morowctl" ] && [ -d "./lib" ]; then
  SRC="$(pwd)"
  echo "  Использую локальную копию: $SRC"
else
  tmp="$(mktemp -d)"
  echo "  Скачиваю $REPO@$BRANCH…"
  if command -v git >/dev/null 2>&1; then
    git clone --depth 1 --branch "$BRANCH" "https://github.com/$REPO.git" "$tmp/cli" >/dev/null 2>&1
  else
    url="https://github.com/$REPO/archive/refs/heads/$BRANCH.tar.gz"
    if command -v curl >/dev/null 2>&1; then
      curl -fsSL "$url" | tar -xz -C "$tmp"
    elif command -v wget >/dev/null 2>&1; then
      wget -qO- "$url" | tar -xz -C "$tmp"
    else
      echo "Нужен git, curl или wget" >&2; exit 1
    fi
    mv "$tmp/morowapp-CLI-$BRANCH" "$tmp/cli"
  fi
  SRC="$tmp/cli"
fi

# 2. Ставим в каталог с обёрткой (lib/ рядом с бинарём).
PREFIX="${MOROW_PREFIX:-/opt/morowctl}"
if [ ! -w "$(dirname "$PREFIX")" ] 2>/dev/null; then
  PREFIX="$HOME/.morowctl"
fi

rm -rf "$PREFIX"
mkdir -p "$PREFIX"
cp -r "$SRC/." "$PREFIX/"
chmod +x "$PREFIX/morowctl"

# 3. Симлинк в PATH.
LINK="$DEST/$BIN"
if [ -w "$DEST" ] 2>/dev/null; then
  ln -sf "$PREFIX/morowctl" "$LINK"
else
  mkdir -p "$HOME/.local/bin"
  LINK="$HOME/.local/bin/$BIN"
  ln -sf "$PREFIX/morowctl" "$LINK"
  echo "  $HOME/.local/bin не в PATH? Добавь: export PATH=\"\$HOME/.local/bin:\$PATH\""
fi

echo "✓ Установлено: $LINK"
echo "  Настройка: создай ~/.morowctl.env с MOROW_HOST и MOROW_PASS"
echo "  Проверка:  morowctl help"
