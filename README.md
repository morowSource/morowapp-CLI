# morowctl

CLI для управления платформой **morowApps** на сервере.

## Установка одной командой

```bash
curl -fsSL https://raw.githubusercontent.com/morowSource/morowapp-CLI/main/install.sh | sh
```

Устанавливает `morowctl` в `/opt/morowctl` (или `~/.morowctl`) и кладёт симлинк в PATH.

### Вручную

```bash
git clone https://github.com/morowSource/morowapp-CLI.git
cd morowapp-CLI
sh install.sh
```

## Настройка

Секреты задаются через переменные окружения или `~/.morowctl.env`:

```bash
cat > ~/.morowctl.env <<'ENV'
export MOROW_HOST=your.server.ip
export MOROW_PASS=your-root-password
ENV
```

Требуется `sshpass`:
```bash
apt install sshpass
```

## Команды

```
morowctl help

ДЕПЛОЙ
  deploy [--web] [--docs] [--backend]   Собрать и задеплоить
  rollback [N]                          Откатить на N релизов
  releases                              Список релизов
  status                                Статус и здоровье

УПРАВЛЕНИЕ
  restart / logs / env / set-env

ПОЛЬЗОВАТЕЛИ
  users / user-add / user-verify / user-role / user-del / user-pass

ПРИЛОЖЕНИЯ
  apps / app-del / app-owner / seed
  edit SLUG | --user                    Редактор файлов (neovim, VSCode-бинды)

БАЗА
  db / limits / pull-db
```

## Примеры

```bash
morowctl status
morowctl deploy
morowctl rollback 1
morowctl users
morowctl user-add dev@example.com developer
morowctl logs -f
```

## Вайбкодинг

Гайд для ИИ-агентов (описание сервиса, публикация, CLI):

```bash
curl -s https://apps.morow.lol/vibecode.md
```

## Лицензия

MIT
