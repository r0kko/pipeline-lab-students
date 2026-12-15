# Кэш зависимостей и слоёв Docker

## Когда меняется ключ

Добавим в ключ pip два файла. `requirements-dev.txt` подключает `requirements.txt`. Если изменить только версию Flask, кэш pip должен получить другой ключ.

```yaml
- uses: actions/setup-python@v5
  with:
    python-version: "3.12"
    cache: pip
    cache-dependency-path: |
      app/requirements-dev.txt
      app/requirements.txt
```

```yaml
- uses: docker/setup-buildx-action@v3
- name: Собрать образ
  id: build
  uses: docker/build-push-action@v6
  with:
    context: app
    load: true
    provenance: false
    tags: local/pipeline-lab:checked
    build-args: APP_VERSION=${{ github.sha }}
    cache-from: type=gha
    cache-to: type=gha,mode=max
```

## Порядок сборки

Сначала скопируем список зависимостей и установим пакеты. Затем добавим код. Тогда при правке приложения BuildKit сможет повторно использовать слой с пакетами. Для публикации используем тот же Buildx, чтобы повторно использовать собранные слои. Перед присвоением тегов сверим digest манифестов.

## Время задания docker

```text
ab559e0    59 с    https://github.com/r0kko/pipeline-lab/actions/runs/49473314038
a0fe01e    44 с    https://github.com/r0kko/pipeline-lab/actions/runs/49473509045
```

Второй коммит меняет только README. Продолжительность уменьшилась на 15 с. BuildKit взял из кэша четыре слоя, включая установку зависимостей. Экспорт кэша занял 1,1 с вместо 8,9 с. Отдельно в `lint-test` восстановился кэш pip.

## Выдержки из журналов Actions

![Установка зависимостей и экспорт кэша в запусках 7 и 8](cache-log.png)

# Сравнение двух запусков сборки

## Первый запуск с кэшем

![Первый запуск с кэшем](cache1.png)

## Запуск после правки README

![Повторный запуск](cache2.png)

<div><hr></div>

# Задание 1. Кэшируем зависимости и слои

**Что делаем:** ускоряем пайплайн. Сейчас каждый прогон ставит
pip-зависимости с нуля и собирает образ без кэша.

## Часть А. Кэш pip

У `actions/setup-python` есть встроенный кэш. Найдите в документации
(или вспомните лекцию по CI/CD) параметры `cache` и
`cache-dependency-path` и добавьте их в шаг setup-python так, чтобы
кэш строился по файлу `app/requirements-dev.txt`.

## Часть Б. Кэш Docker-слоёв

Переведите сборку образа на `docker/build-push-action@v6`:
вместо ручного `docker build` используйте связку
`docker/setup-buildx-action@v3` + `docker/build-push-action@v6`
с параметрами:

```yaml
cache-from: type=gha
cache-to: type=gha,mode=max
```

Остальное (теги, build-arg) перенесите в параметры action —
`tags:` и `build-args:`. Пуш пока оставьте ручным шагом или
перенесите в action через `push: true` — решите сами и обоснуйте
в отчёте, почему так лучше.

## Проверка

Запушьте и дождитесь прогона. Затем запушьте ещё один коммит
(например, строчку в README) и сравните время джоб.

## В отчёт

- фрагмент итогового `ci.yml` с кэшами;
- время джобы `docker` до и после (скриншоты логов);
- одно предложение: почему второй прогон быстрее.
