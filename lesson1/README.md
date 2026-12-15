# Приложение Flask и первый запуск CI

## Исходный код

Разделим код и отчёты. Условия и результаты оставим в `pipeline-lab-students`. Приложение и рабочий процесс GitHub Actions разместим в `r0kko/pipeline-lab`. В первом коммите `358516c` семь файлов, включая Dockerfile и три теста приложения.

![Первый пуш приложения](first-push.png)

## Проверка Python

На Python 3.12 запустим Ruff и pytest. В приложении два маршрута. Тесты сверят статус и тело ответа `/`, а также JSON у `/health`. При отправке коммита `1716551` эти же проверки выполнились на GitHub.

```text
All checks passed!
3 passed in 0.14s
```

![Запуск lint-test на GitHub](tests.png)

# Сборка Docker и проверка CRITICAL

## Запуск после тестов

Свяжем задачи через `needs: lint-test`. В `APP_VERSION` передадим полный SHA коммита. В прогоне `f378fe0` раннер собрал образ на базе `python:3.8-slim`.

![Сборка приложения в GitHub Actions](build.png)

## Почему остановился следующий прогон

Для Trivy зададим уровень CRITICAL и код возврата 1. В прогоне `7bba88c` тесты прошли, а проверка образа завершилась ошибкой. В отчёте Trivy девять записей CRITICAL для пакетов Debian 12.7.

![Отказ Trivy в Actions](trivy-failed.png)

# Результат сканирования образа

## Что показал журнал GitHub Actions

Откроем сводку из шага Trivy в прогоне № 3. Ниже показан фрагмент журнала, полученного через GitHub CLI. В `trivy-3.8.txt` сохранены сводка и код выхода.

![Сводка Trivy из журнала прогона 3](scan.png)

## Смена базового образа

Заменим `FROM python:3.8-slim` на `FROM python:3.12-slim`. В прогоне № 4 обе задачи прошли. В таблице Trivy у Debian 13.8 и проверенных пакетов Python по нулю записей CRITICAL. Проверку HIGH разберём отдельно в задании 3.

![GitHub Actions после обновления образа](trivy-fixed.png)

# Публикация образа в GHCR

## Сверка до присвоения тегов

В первом запуске публикации `616c000` Buildx загрузил образ в реестр без тегов. Код сравнивал digest манифеста с digest конфигурации внутри него. Они относятся к разным объектам. Шаг завершился с кодом 1, поэтому `latest` не появился.

Сравним значение `digest` шага сборки, проверенной Trivy, со значением `digest` шага отправки. Только после совпадения двух манифестов присвоим теги командой `docker buildx imagetools create`.

```bash
[[ "$CHECKED_DIGEST" =~ ^sha256:[0-9a-f]{64}$ ]] || exit 1
test "$CHECKED_DIGEST" = "$DIGEST"
ref="$IMAGE@$DIGEST"
```

После правки прогон `e14571c` завершился успешно. У тегов с полным SHA и `latest` один манифест.

```text
sha256:ff769edc2106706b316a9793d873523ae8e08beebb63b99f20bd9b3240565435
```

![Образ и теги в GitHub Container Registry](ghcr.png)

## Стенд JFrog

Проверим службу и редакцию продукта. Изолированный экземпляр отвечает на порту 8081, веб-интерфейс — на 8082. PostgreSQL хранит данные отдельно от стенда предыдущей лабораторной.

```text
GET /artifactory/api/system/ping       HTTP 200   OK
GET /artifactory/api/system/licenses   HTTP 200   JCR Edition
```

# Загрузка через Artifactory и запуск приложения

## Как настроим JCR

Зададим адрес `http://localhost:8081`. Для публичного пакета GHCR оставим анонимное чтение. В JCR создадим удалённый репозиторий `docker-ghcr` с адресом `https://ghcr.io` и включим его в виртуальный репозиторий `docker`.

![Репозитории Docker в JCR](jcr-repos.png)

## Проверка на порту 8080

Скачаем `latest` через JCR. К этому моменту в `main` уже был коммит `d31e76d`. Запустим скачанный образ без пересборки и сверим ответ с SHA коммита.

```bash
docker pull --platform linux/amd64 localhost:8081/docker/r0kko/pipeline-lab:latest
docker compose -f lesson1/docker-compose.deploy.yml \
  -p ipr-pipeline-deploy15 up -d --pull never --no-build
```

```text
curl -fsS http://localhost:8080/health
{"status":"ok"}
curl -fsS http://localhost:8080/
{"service":"demo-app","version":"d31e76dab21f109a140debdc5f67a19efd84514f"}
```

В выводе `docker compose ps` оставим три столбца. Полная строка и результат сверки с кэшем `docker-ghcr-cache` приведены в `results.txt`.

```text
SERVICE  STATUS  PORTS
app  Up 1 second  127.0.0.1:8080->8000/tcp
```

Манифест в GHCR и копия в кэше JCR совпали по SHA-256. После проверки остановим приложение и освободим порт.

<div><hr></div>

# Занятие 1 — собираем пайплайн вместе с преподавателем

**Что делаем:** проходим всю цепочку от коммита до работающего
приложения. Преподаватель показывает шаг на экране — вы повторяете
у себя. Не отставайте: каждый шаг опирается на предыдущий.

**Итог занятия:**

```
git push → GitHub Actions: lint → test → build → Trivy → push в GHCR
                                                        ↓
                            Artifactory (remote-репозиторий, кэширует GHCR)
                                                        ↓
                            docker compose pull → up → curl /health
```

---

## Шаг 0. Подготовка

**0.1. Свой репозиторий на GitHub.** Создайте **пустой** репозиторий
(без README!) с именем `pipeline-lab` — имя должно быть строчными
буквами, это важно для реестра образов. Затем выгрузите код:

```bash
cd pipeline-lab-students
git init
git add .
git commit -m "init: демо-приложение и стенд"
git branch -M main
git remote add origin git@github.com:<ВПИШИТЕ логин>/pipeline-lab.git
git push -u origin main
```

**0.2. Стенд реестра.** В этой лаборатории — JFrog Container Registry
(JCR): бесплатная версия Artifactory с поддержкой docker-репозиториев
(artifactory-oss из прошлой лабы их не поддерживает). Если стенд
прошлой лабы ещё запущен — сначала остановите его там
(`docker compose down`), иначе порты займет он. Затем:

```bash
docker compose up -d
```

Дождитесь, пока откроется http://localhost:8082 (admin / password).
Контейнера два: сам реестр и его PostgreSQL — JCR хранит данные
в базе, как и Artifactory из прошлой лабы.

**0.3. Токен для GHCR.** GitHub → Settings → Developer settings →
Personal access tokens → Tokens (classic) → Generate new token.
Права: `read:packages`, `write:packages`. Сохраните токен в заметки —
он понадобится в шаге 5 для Artifactory.

**0.4. jfrog CLI** уже настроен с прошлой лабораторной. Проверьте:

```bash
jf c show
```

Если пусто — добавьте заново: `jf c add` (URL http://localhost:8082).

**В отчёт:** скриншот пустого репозитория на GitHub после первого пуша.

---

## Шаг 1. Локальный прогон — то, что CI будет делать за нас

Пайплайн не должен делать ничего, чего вы не можете сделать руками.
Сначала руками:

```bash
cd app
python3 -m venv venv
. venv/bin/activate
pip install -r requirements-dev.txt
ruff check .
pytest tests -v
```

Всё зелёное? Посмотрите на приложение глазами:

```bash
python -m flask --app app run --port 8000 &
curl localhost:8000
curl localhost:8000/health
kill %1
```

**Вопрос преподавателю (устно):** зачем запускать это локально,
если то же самое сделает CI?

---

## Шаг 2. Первый workflow: lint + test

Создайте файл `.github/workflows/ci.yml`. Набирайте сами, а не
копируйте — обсуждаем каждую строку с преподавателем:

```yaml
name: ci

on:
  push:
    branches: [main]

permissions:
  contents: read

jobs:
  lint-test:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4

      - uses: actions/setup-python@v5
        with:
          python-version: "3.12"

      - run: pip install -r app/requirements-dev.txt

      - run: ruff check app

      - run: pytest app/tests -v
```

```bash
git add .github/workflows/ci.yml
git commit -m "ci: lint и тесты"
git push
```

Откройте вкладку **Actions** на GitHub. Найдите прогон, зайдите
внутрь, разверните шаги. Найдите в логе строку `3 passed`.

**Обсуждаем:** что такое `on`, `jobs`, `runs-on`; почему шаги
`uses`, а не только `run`.

**В отчёт:** скриншот зелёного прогона во вкладке Actions.

---

## Шаг 3. Собираем Docker-образ в CI

Добавьте в конец файла вторую джобу:

```yaml
  docker:
    needs: lint-test
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4

      - name: Build image
        run: |
          docker build --build-arg APP_VERSION=${{ github.sha }} \
            -t ghcr.io/<ВПИШИТЕ логин>/pipeline-lab:${{ github.sha }} app
```

Пушим, смотрим прогон. Пока образ просто собирается и остаётся
на раннере — мы проверяем, что Dockerfile вообще рабочий.

**Обсуждаем:** `needs` — зачем; что такое `github.sha`; почему тег
образа — это хэш коммита, а не `latest`.

---

## Шаг 4. Trivy: сканируем образ и чиним

В джобу `docker` между сборкой и концом добавьте шаг сканирования:

```yaml
      - name: Scan image with Trivy
        uses: aquasecurity/trivy-action@v0.36.0
        with:
          image-ref: ghcr.io/<ВПИШИТЕ логин>/pipeline-lab:${{ github.sha }}
          severity: CRITICAL
          exit-code: "1"
```

Пушим. **Пайплайн должен упасть.** Это ожидаемо: наш Dockerfile
наследует `python:3.8-slim` — образу много лет, поддержка прекращена.

Разбираем с преподавателем отчёт Trivy в логе:
- что такое CVE и severity;
- чем `CRITICAL` отличается от `MEDIUM`;
- почему `exit-code: "1"` роняет пайплайн — и почему это хорошо.

Пока смотрим только `CRITICAL`. На HIGH тоже будут находки (их
десятки даже на свежем образе) — **как жить с ними, разберём
на занятии 2** в задании про `.trivyignore`.

**Чиним.** Откройте `app/Dockerfile` и замените первую строку:

```dockerfile
FROM python:3.____-slim
```

(актуальную версию подскажет преподаватель — возьмите свежий
стабильный Python). Пушим:

```bash
git add app/Dockerfile
git commit -m "fix: свежий базовый образ, уходим от CVE"
git push
```

Пайплайн зелёный. **Вывод:** сканер уязвимостей — часть пайплайна,
а не отдельная процедура «когда-нибудь потом».

**В отчёт:** скриншот упавшего прогона с отчётом Trivy и скриншот
зелёного прогона после починки.

---

## Шаг 5. Публикуем образ в GHCR

Образ нужно где-то хранить. Используем GitHub Container Registry
(ghcr.io) — он бесплатен и рядом с кодом.

**5.1.** Добавьте в начало workflow рядом с `permissions`:

```yaml
permissions:
  contents: read
  packages: write
```

**5.2.** В джобу `docker` после сканирования добавьте логин и пуш:

```yaml
      - name: Login to GHCR
        uses: docker/login-action@v3
        with:
          registry: ghcr.io
          username: ${{ github.actor }}
          password: ${{ secrets.GITHUB_TOKEN }}

      - name: Push image
        uses: docker/build-push-action@v6
        with:
          context: app
          push: true
          build-args: APP_VERSION=${{ github.sha }}
          tags: |
            ghcr.io/<ВПИШИТЕ логин>/pipeline-lab:${{ github.sha }}
            ghcr.io/<ВПИШИТЕ логин>/pipeline-lab:latest
```

`GITHUB_TOKEN` создавать не нужно — GitHub выдаёт его каждому прогону
автоматически. Образ пересоберётся из кэша (секунды) и уедет в GHCR.
Ручной `docker push` здесь не используем: с токеном GitHub Actions
он отвечает `denied`, а action делает то же самое надёжно. Пушим.

**5.3.** Проверьте: GitHub → ваш профиль → вкладка **Packages** —
там появился пакет `pipeline-lab`. Откройте его и сделайте **public**
(Package settings → Change visibility) — иначе Artifactory не
сможет его скачать без лишней возни.

**Обсуждаем:** чем реестр образов отличается от git-репозитория;
почему пушим два тега.

**В отчёт:** скриншот страницы пакета в GHCR с двумя тегами.

---

## Шаг 6. Artifactory перед деплоем: единая точка входа

Договорённость «как в большой компании»: машины, где работает
приложение, ходят **только в Artifactory**, наружу — никогда.
Artifactory сам забирает образы из GHCR и кэширует у себя.

**6.0. Мастер первого запуска (один раз).** При первом входе в UI
(http://localhost:8082, admin / password) запустится мастер настройки:

- примите **EULA** — без этого docker-API отвечает 503;
- на шаге **Base URL** укажите `http://localhost:8081` — именно через
  этот адрес мы будем ходить за образами;
- шаг создания репозиториев **пропустите** (Skip) — свои создадим
  сейчас сами и разберёмся, что к чему.

Если мастер уже пройден раньше — просто проверьте Base URL:
Administration → General → Settings → Base URL.

**6.1. Remote-репозиторий.** UI → Administration → Repositories →
Add Repositories → Remote Repository → Docker:

- Repository Key: `docker-ghcr`
- URL: `https://ghcr.io`
- User Name: ваш логин GitHub
- Password / Access Token: токен из шага 0.3

**6.2. Virtual-репозиторий.** Add Repositories → Virtual Repository →
Docker:

- Repository Key: `docker`
- В список Included добавьте `docker-ghcr` — виртуальный репозиторий
  станет единой точкой входа поверх него.

**6.3. Проверяем pull-through.** Образы забираем path-методом:
адрес `localhost:8081`, а имя репозитория — часть пути образа:

```bash
docker login localhost:8081   # логин/пароль от Artifactory
docker pull localhost:8081/docker/<ВПИШИТЕ логин>/pipeline-lab:latest
```

Образ скачался. Теперь найдите его в UI Artifactory: Application →
Artifactory → Packages — он лежит в кэше `docker-ghcr`. **Artifactory
сходил в GHCR за вас и сохранил копию.**

---

## Шаг 7. Деплой

Скопируйте шаблон и впишите свои значения:

```bash
cp templates/docker-compose.deploy.yml deploy/docker-compose.yml  # или просто в корень
```

```yaml
services:
  app:
    image: localhost:8081/docker/<ВПИШИТЕ логин>/pipeline-lab:latest
    container_name: demo-app
    ports:
      - "8080:8000"
    restart: unless-stopped
```

```bash
docker compose -f docker-compose.deploy.yml up -d
curl localhost:8080/health
curl localhost:8080
```

В поле `version` — хэш вашего коммита. Сверьте с `git log --oneline`.

**Цепочка замкнулась:** коммит → проверки → скан → реестр →
Artifactory → работающий контейнер.

**В отчёт:** вывод `curl localhost:8080` и `docker compose ps`.

---

## Если не получилось

- `repository name must be lowercase` — в имени образа есть заглавные
  буквы (логин GitHub или имя репо). Впишите их строчными.
- Trivy падает с `TOOMANYREQUESTS` — GitHub ограничивает скачивание
  базы уязвимостей. Подождите пару минут и перезапустите джобу кнопкой
  Re-run.
- `denied: permission_denied` при пуше — нет шага Login to GHCR или
  нет `packages: write` в permissions.
- `docker pull localhost:8081/...` отвечает 404 — проверьте, что пакет
  в GHCR публичный, а в remote-репозитории верные логин и токен.
- `docker pull` отвечает 503 `must accept the EULA` — примите EULA
  в веб-интерфейсе (мастер первого запуска) и повторите.
- push/push падает с TLS-ошибкой — добавьте `localhost:8081` в
  insecure-registries (Docker Desktop: Settings → Docker Engine;
  colima: секция `docker:` в `~/.colima/default/colima.yaml`)
  и перезапустите Docker.
