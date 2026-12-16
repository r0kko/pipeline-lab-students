# Перенос образа из staging в release

## Проверка в staging

В JCR создадим два локальных репозитория Docker. Укажем `JCR_HOST=localhost:18081` и `JFROG_SERVER_ID=pipeline-jcr`. Порт `8081` занят другим экземпляром Artifactory.

Запустим `bash scripts/promote.sh 0.1.0`. Скрипт скачает образ через виртуальный репозиторий `docker`, отправит его в `docker-staging-local` и запустит в отдельном контейнере. Проверим, что `/health` вернул `ok`, а `/` — версию `0.1.0`. При ошибке проверка остановит скрипт до копирования.

## Копирование в release

Передадим JFrog CLI имя образа, исходный и целевой репозитории. Через `--source-tag` выберем одну версию, в `--target-tag` оставим тот же номер. Флаг `--copy=true` сохранит образ в staging. По умолчанию Artifactory перемещает его.

```bash
jf rt docker-promote pipeline-lab docker-staging-local docker-release-local \
  --source-tag=0.1.0 --target-tag=0.1.0 --copy=true --server-id=pipeline-jcr
```

```text
11:45:29 [Info] Promoted image pipeline-lab to: docker-release-local repository.
```

Запросим через `jf rt s` список файлов в `docker-release-local/pipeline-lab/0.1.0/`.

```text
manifest.json
sha256__157713193363ec9ef651719e40e1668e3ec145db3c6bd228f6f3bbdca258e442
sha256__286d8c291daa64125703b22c3d009462bcae0b630eaa16ad5b934502c4917233
sha256__30cf67d7101c07c55eef20970bc403fbde5f8600c2c4c38b4881a2da4fffb0b6
sha256__40748add9f4f6f944f334cbfc286590d6e93f60fb06f6ee7ffa1b894080ad861
sha256__608ae7808b51f0ceb2585ae3ba44c4e0c72aa356751e19f8826ec17079c7ee47
sha256__acf46be10b7f5e42afd12500ea9cccd914a01dccfadd192ea72b35423c814237
sha256__d02c0062750edd0f6856dd86dfff271727193644c9ca059b6256af9e445b400a
sha256__e06bbf7aa6046fc5a12a8cb0f0bc9fbcf2b29ac997b05400460647a21f16f16e
sha256__e3e428093f5e80791498526d73a46eabf0e69575dc10897cf47aa99120e41712
```

Сверим имена, размеры и SHA-256 файлов в обоих репозиториях. Совпали все десять файлов — манифест, конфигурация и восемь слоёв. Digest манифеста также совпал с GHCR.

```text
sha256:5c1119d5c3b398de7f7372384605a299c42bb6b9963caca60ccca2ddf28a7633
```

## Запуск из release

В `docker-compose.deploy.yml` укажем release. Запустим `bash scripts/deploy.sh 0.1.0`. Скрипт передаст версию через `APP_VERSION` и поднимет контейнер без пересборки.

```yaml
services:
  app:
    image: ${JCR_HOST:-localhost:8081}/docker-release-local/pipeline-lab:${APP_VERSION:?Set APP_VERSION}
    platform: linux/amd64
    ports:
      - "127.0.0.1:8080:8000"
    restart: unless-stopped
```

Проверим адрес образа через `docker inspect`, затем оба адреса приложения на порту `8080`. Контейнер работает без перезапусков, оба запроса вернули HTTP 200.

```text
localhost:18081/docker-release-local/pipeline-lab:0.1.0
/health   {"status":"ok"}
/         {"service":"demo-app","version":"0.1.0"}
```

## Чем перенос отличается от прямого docker push

При прямом `docker push` в release можно по ошибке отправить другую локальную сборку. При переносе Artifactory копирует уже проверенный образ внутри реестра. Право загружать сборки в staging и право выпускать их в release можно выдать разным пользователям.

## Проверка в GitHub Actions

В прогоне № 22 Trivy обнаружил `CVE-2026-150246` в `login.defs` и `passwd`. Обновим оба пакета до `1:4.17.5-0+deb13u1`. В прогоне № 23 прошли Ruff, три теста и Trivy. У `latest` и тега с SHA коммита один digest. В smoke-тесте приложение вернуло статус `ok` и полный SHA коммита `ae2e5ec`. Образ `0.1.0` сохранил прежний digest.

<div><hr></div>

# Задание 6. Promotion: staging → release

**Что делаем:** заводим в Artifactory два локальных docker-репозитория
и проводим образ через контроль качества: сначала staging, после
проверки — release. Деплой в прод должен ходить только в release.

## Что сделать

1. Создайте локальные репозитории `docker-staging-local` и
   `docker-release-local` (Administration → Repositories → Add →
   Local Repository → Docker).
2. Доставьте образ в staging. Адрес — тот же `localhost:8081`,
   имя репозитория — часть пути:

   ```bash
   docker login localhost:8081     # креды Artifactory
   docker pull localhost:8081/docker/<логин>/pipeline-lab:latest
   docker tag localhost:8081/docker/<логин>/pipeline-lab:latest \
              localhost:8081/docker-staging-local/pipeline-lab:____   # версия релиза
   docker push localhost:8081/docker-staging-local/pipeline-lab:____
   ```

3. Проведите promotion через jfrog CLI. Разберитесь с синтаксисом
   `jf rt docker-promote --help`: какие три аргумента у команды,
   что делает `--source-tag` и зачем нам `--copy` (по умолчанию
   образ **перемещается**, а мы хотим копию).
4. Убедитесь, что образ появился в release-репозитории
   (UI или `jf rt s "docker-release-local/"`).
5. Переключите деплой: в `docker-compose.deploy.yml` замените
   репозиторий на release (`localhost:8081/docker-release-local/...`,
   тег — версия), поднимите и проверьте `curl`.

## Вопрос на подумать (письменно)

Чем promotion отличается от простого `docker push` сразу в release?
Что мы выигрываем?

## В отчёт

- вывод `jf rt docker-promote` и список файлов release-репозитория;
- обновлённый `docker-compose.deploy.yml`;
- ответ на вопрос.
