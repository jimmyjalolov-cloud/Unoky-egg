# Запуск Unoky и подключение бота (для разработчика)

Всё приложение — игра (Mini App), API, WebSocket и бот — работает в **одном** Node.js-процессе.
Рядом нужны PostgreSQL 16 и Redis 7. Бот работает через long polling (вебхук не нужен).

## 1. Бот в @BotFather

1. `/newbot` → имя и username (например `unokybot`). Сохраните **токен**.
2. `/newapp` → выберите бота, укажите адрес `https://ваш-домен`, короткое имя `app`
   (тогда ссылки вида `t.me/unokybot/app` тоже будут открывать игру). Это необязательно:
   кнопка меню «Играть» и кнопки в сообщениях бота настраиваются сервером сами.
3. Свой Telegram ID (для админки) — у @userinfobot.

## 2. Сервер (Docker, рекомендуется)

Нужен VPS с Docker и домен, A-запись которого указывает на этот сервер. Порты 80 и 443 открыты.

```bash
cp .env.prod.example .env.prod
```

Заполните `.env.prod`: `DOMAIN`, `POSTGRES_PASSWORD`, `BOT_TOKEN`, `BOT_USERNAME`, `ADMIN_TELEGRAM_ID`. Затем:

```bash
docker compose -f docker-compose.prod.yml --env-file .env.prod up -d --build
```

Caddy сам получит HTTPS-сертификат для домена. Миграции базы применяются автоматически при старте.
Проверка: `https://ваш-домен/api/health` → `{"ok":true}`, в логах `docker compose -f docker-compose.prod.yml logs app` — «Бот @… запущен».

Обновление после изменений в коде. **Сначала резервная копия базы** — миграции применяются автоматически при старте нового контейнера:

```bash
tools/backup-db.sh
```

Скрипт кладёт сжатую копию в `backups/` (последние 14), проверяет, что она не пустая, и завершается ошибкой, если копия не удалась —
тогда обновление не продолжайте. Без Docker: `DATABASE_URL=postgres://... tools/backup-db.sh`. Восстановление описано в конце скрипта.

```bash
git pull
```

```bash
docker compose -f docker-compose.prod.yml --env-file .env.prod up -d --build
```

## 3. Без Docker (свой хостинг)

```bash
npm ci
```

```bash
VITE_BOT_USERNAME=unokybot npm run build -w @unoky/web
```

Переменные окружения сервера (см. `.env.example`): `DATABASE_URL`, `REDIS_URL`, `BOT_TOKEN`, `BOT_USERNAME`,
`WEBAPP_URL=https://ваш-домен`, `ADMIN_TELEGRAM_ID`, `WEB_DIST=apps/web/dist`, `MEDIA_DIR=/постоянная/папка`, `NODE_ENV=production`.

Перед каждым обновлением: `DATABASE_URL=... tools/backup-db.sh` (резервная копия базы до миграций).

```bash
npm start -w @unoky/server
```

Поставьте перед ним любой HTTPS-прокси (nginx/Caddy) на порт 3000. Для `/ws` нужен проброс WebSocket
(в nginx: `proxy_set_header Upgrade $http_upgrade; proxy_set_header Connection "upgrade";`).

## 4. Что проверить после запуска

1. Откройте бота → `/start` → «Открыть игру ✨». Должен открыться онбординг.
2. Пройдите онбординг, отправьте приглашение второму аккаунту → у второго в чате бота кнопка «Принять приглашение 🐣».
3. Профиль → «🛠 Админ-панель» видна только админу (`ADMIN_TELEGRAM_ID`). Подробности — ADMIN_GUIDE.md.
4. Админ-команды в боте: `/stats`, `/give <id> <монеты>`, `/ban <id>`, `/unban <id>`, `/broadcast <текст>`, `/reports`.

## Важно

- `DEV_AUTH` в продакшене не работает (при `NODE_ENV=production` вход только через подпись Telegram), но лучше держать `DEV_AUTH=0`.
- Загруженные картинки и 3D-модели лежат в томе `media` (`/data/media`) — делайте его резервную копию вместе с базой.
- Комнаты онлайн-игр и приглашения хранятся в памяти процесса: запускайте **один** экземпляр `app`.
  Для нескольких экземпляров их нужно перенести в Redis.
- Новогоднее оформление включается само с 1 декабря по 10 января (игрок может выключить в настройках).
