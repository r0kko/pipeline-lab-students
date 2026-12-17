# Выпуск 1.0.1 и откат на 1.0.0

## Сборка по Git-тегу

Проверим [прогон № 24](https://github.com/r0kko/pipeline-lab/actions/runs/49808271624) в `main`. В `.github/workflows` остался один файл `ci.yml`. В `.trivyignore` перечислены обновлённые пакеты, исключений по CVE нет.

Поставим тег `v1.0.0` на коммит `bec703b`. В [прогоне № 26](https://github.com/r0kko/pipeline-lab/actions/runs/49898502538) прошли Ruff, четыре теста, сборка, Trivy, публикация в GHCR и проверка запущенного образа. Номер версии получим из Git-тега без буквы `v` и передадим в сборку через `APP_VERSION`.

```bash
git tag v1.0.0 bec703b02fba5bd25ceb6b21c21175e95836755a
git push origin refs/tags/v1.0.0
```

## Запуск 1.0.0 из release

Из корня `pipeline-lab` скачаем образ через виртуальный репозиторий `docker` в JCR. Запустим его в staging и проверим `/health` и `/`. Передадим `--copy=true` в `jf rt docker-promote`, чтобы сохранить копию в staging. После запуска из release сверим версию и сохраним ID образа.

```bash
export JCR_HOST=localhost:18081 JFROG_SERVER_ID=pipeline-jcr
bash scripts/promote.sh 1.0.0
bash scripts/deploy.sh 1.0.0
APP_VERSION=1.0.0 docker compose -p pipeline-lab -f docker-compose.deploy.yml ps
original=$(docker inspect --format '{{.Image}}' pipeline-lab-app-1)
```

```text
pipeline-lab-app-1  localhost:18081/docker-release-local/pipeline-lab:1.0.0  Up 1 second
curl -fsS http://127.0.0.1:8080/health
{"status":"ok"}
curl -fsS http://127.0.0.1:8080/
{"health_url":"/health","service":"demo-app","version":"1.0.0"}
```

## Обновление до 1.0.1

На том же коммите создадим тег `v1.0.1`. Отправим его в GitHub и дождёмся окончания [прогона № 27](https://github.com/r0kko/pipeline-lab/actions/runs/50022582123). Образ собрался в Actions. В smoke-тесте версия совпала с тегом, а `latest` остался на сборке ветки `main`.

```bash
git tag v1.0.1 v1.0.0
git push origin refs/tags/v1.0.1
```

Скопируем проверенный образ из staging в release и переключим сервис на порту `8080`. Для каждой версии сверим манифест в GHCR, кэше JCR, staging и release. Контрольные суммы совпали во всех четырёх местах. В staging и release также совпали имена, размеры и SHA-256 всех 11 файлов каждой версии.

```bash
bash scripts/promote.sh 1.0.1
bash scripts/deploy.sh 1.0.1
```

## Возврат на исходный образ

Передадим скрипту сохранённый ID. Проверим `1.0.1`, вернём локальный образ `1.0.0` через Compose с флагами `--no-build --pull never` и повторим запросы. Сравним ответы `/` до и после отката.

```bash
bash ../pipeline-lab-students/lesson2/task08-full-cycle/rollback.sh "$original"
```

```text
{"health_url":"/health","service":"demo-app","version":"1.0.1"}
{"health_url":"/health","service":"demo-app","version":"1.0.0"}
```

Откат занял 4,749 с при лимите 60 с. Время включает обе проверки и пересоздание контейнера. В обоих случаях `/health` вернул `ok`. ID восстановленного образа совпал с исходным.

## Снимки по чек-листу

![В каталоге .github/workflows остался только ci.yml.](workflows.png)

![В .trivyignore указаны обновлённые пакеты. Исключений по CVE нет.](trivyignore.png)

![На коммите bec703b прошли проверки main и обоих релизов.](actions.png)

![Для обеих версий Compose выбрал docker-release-local на порту 18081.](deploy.png)

![После отката приложение вернуло 1.0.0. На восстановление ушло 4,749 с.](rollback.png)

<div><hr></div>

# Задание 8. Полный цикл с нуля (зачётное)

**Что делаем:** прогоняем всю цепочку целиком, без подсказок,
как на реальной работе. Задание закрывает лабораторную.

## Сценарий

В компанию пришёл новый разработчик. Ему выдали ваш репозиторий
и сказали: «выкати версию 1.0.0 и задеплой её из release-репозитория».

1. Убедитесь, что пайплайн зелёный на main (lint, test, build,
   Trivy, push, smoke).
2. Выпустите релиз `v1.0.0` (git-тег). Проверьте, что в GHCR
   появились правильные теги, а в Artifactory — закэшированный образ.
3. Проведите образ `1.0.0` через staging в release (task06).
4. Задеплойте из **release**-репозитория. Проверки:
   - `curl localhost:8080/health` → `{"status":"ok"}`;
   - `curl localhost:8080` → версия `1.0.0`;
   - `docker compose -f docker-compose.deploy.yml ps` → контейнер Up.
5. Покажите преподавателю живьём: меняете версию на `1.0.1`,
   вся цепочка проходит без ручной сборки, деплой показывает
   новую версию.

## Чек-лист самопроверки

- [ ] в репозитории нет сломанных/лишних workflow (broken.yml удалён);
- [ ] `.trivyignore` с осмысленным комментарием;
- [ ] пайплайн зелёный по тегу и по ветке;
- [ ] deploy-файл смотрит в release-репозиторий Artifactory;
- [ ] откат к `1.0.0` занимает меньше минуты.

## В отчёт

По одному скриншоту на каждый пункт чек-листа.
