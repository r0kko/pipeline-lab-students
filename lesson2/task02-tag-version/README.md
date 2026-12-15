# Версия приложения из Git-тега

## Правила для main и релизов

В `main` передадим в приложение полный SHA и присвоим образу теги `sha-<SHA>` и `latest`. В запуске по `v0.1.0` уберём букву `v`. Релиз получит тег `0.1.0`. По пункту 2 задания `latest` обновим только при отправке коммита в `main`.

```yaml
- name: Определить версию
  id: vars
  run: |
    set -euo pipefail
    version="$GITHUB_SHA"
    tag="sha-$GITHUB_SHA"
    if [[ "$GITHUB_REF_TYPE" == tag ]]; then
      [[ "$GITHUB_REF_NAME" =~ ^v[0-9]+\.[0-9]+\.[0-9]+$ ]] || exit 1
      version="${GITHUB_REF_NAME#v}"
      tag="$version"
    fi
    echo "version=$version" >> "$GITHUB_OUTPUT"
    echo "tag=$tag" >> "$GITHUB_OUTPUT"
- uses: docker/metadata-action@v5
  id: meta
  with:
    images: ${{ env.IMAGE }}
    flavor: latest=false
    tags: |
      type=sha,format=long,enable=${{ github.ref_type == 'branch' }}
      type=semver,pattern={{version}}
      type=raw,value=latest,enable=${{ github.ref == 'refs/heads/main' }}
```

## Что появилось в GHCR

У тега `0.1.0` свой манифест. Теги `latest` и `sha-d31e76d…` по-прежнему указывают на сборку ветки `main`.

![Версии пакета в GHCR](ghcr-release.png)

## Проверка релиза через JCR

Скачаем `localhost:8081/docker/r0kko/pipeline-lab:0.1.0` и запустим его через Compose. Проверим ответ без подстановки переменных при запуске.

```text
curl -fsS http://localhost:8080/health
{"status":"ok"}
curl -fsS http://localhost:8080/
{"service":"demo-app","version":"0.1.0"}
```

<div><hr></div>

# Задание 2. Версия из git-тега

**Что делаем:** учим пайплайн реагировать на релизные теги.
Пуш тега `v1.2.3` должен давать образ с тегами `1.2.3` и `latest`.

## Что сделать

1. Workflow должен запускаться и по тегам: добавьте в `on.push`
   секцию `tags`. Маска — `v*` (ВПИШИТЕ её сами).
2. Подключите `docker/metadata-action@v5` — он сам собирает список
   тегов образа. Нужны правила:
   - тег `sha-<хэш>` на каждый коммит (тип `sha`);
   - семвер из git-тега (тип `semver`, шаблон `{{version}}`);
   - `latest` — только для ветки main (тип `raw` с условием `enable`).
3. Уберите ручной `docker tag`/`docker push` из шага Push, если он
   мешает — теги теперь приходят из metadata-action (его output
   `tags` принимает и build-push-action, и ваш ручной push).
4. Обратите внимание: build-arg `APP_VERSION` тоже должен стать
   человеческим — передайте туда версию релиза, когда прогон
   идёт по тегу (подсказка: `github.ref_name`).

## Проверка

```bash
git tag v0.1.0
git push origin v0.1.0
```

В GHCR у пакета должны появиться теги `0.1.0` и `latest`.
Скачайте образ через Artifactory и убедитесь, что `/` отвечает
версией `0.1.0`.

## В отчёт

- фрагмент workflow с metadata-action;
- скриншот списка тегов пакета в GHCR;
- вывод `curl localhost:8080` с версией из тега.
