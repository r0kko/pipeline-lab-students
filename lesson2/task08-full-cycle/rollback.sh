#!/usr/bin/env bash
set -euo pipefail

# Запускаем из корня pipeline-lab. Для репетиции используем отдельный проект.
repo="${JCR_HOST:?Укажите адрес учебного JCR}/docker-release-local/pipeline-lab"
compose=(docker compose -p pipeline-lab -f docker-compose.deploy.yml)
export APP_VERSION=1.0.0
url=http://127.0.0.1:8080
from=1.0.1
now_ms() { python3 -c 'import time; print(time.monotonic_ns() // 1000000)'; }

verify() {
  local cid
  cid=$("${compose[@]}" ps -q app)
  test "$(docker inspect --format '{{.Config.Image}}' "$cid")" = "$repo:$1"
  test "$(docker inspect --format '{{.Image}}' "$cid")" = "$2"
  bash scripts/smoke.sh "$1" "$url"
}

switch_to() {
  export APP_VERSION=$1
  "${compose[@]}" up -d --no-build --pull never app
}

if [[ ${1:-} == --rehearsal ]]; then
  from=0.2.0
  original=$(docker image inspect --format '{{.Id}}' "$repo:1.0.0")
  port=$(python3 -c 'import socket
with socket.socket() as sock:
    sock.bind(("127.0.0.1", 0))
    print(sock.getsockname()[1])')
  [[ $port -gt 1024 && $port != 8080 ]]
  url="http://127.0.0.1:$port"
  project="pipeline-lab-check-$(python3 -c 'import secrets; print(secrets.token_hex(6))')"
  cfg=$(mktemp)
  sed "s/127\.0\.0\.1:8080:8000/127.0.0.1:$port:8000/" docker-compose.deploy.yml > "$cfg"
  compose=(docker compose -p "$project" -f "$cfg")
  grep -Fq "127.0.0.1:$port:8000" "$cfg"
  trap '"${compose[@]}" down >&2; rm -f "$cfg"' EXIT
  printf 'Репетиция на %s, образы из docker-release-local\n' "$url"
  switch_to 1.0.0
  verify 1.0.0 "$original"
  printf 'Исходный ID: %s\n' "$original"
  switch_to "$from"
  candidate=$(docker image inspect --format '{{.Id}}' "$repo:$from")
  verify "$from" "$candidate" >/dev/null
else
  original=${1:?Передайте исходный ID или --rehearsal}
fi

start=$(now_ms)
export APP_VERSION=1.0.0
if [[ $("${compose[@]}" config --images) != "$repo:1.0.0" ||
      $(docker image inspect --format '{{.Id}}' "$repo:1.0.0") != "$original" ]]; then
  echo 'Проверьте Compose и локальную копию исходного образа' >&2
  exit 1
fi

updated=$(docker image inspect --format '{{.Id}}' "$repo:$from")
[[ -n "$updated" && "$updated" != "$original" ]]
printf 'Перед откатом\n'
verify "$from" "$updated"
switch_to 1.0.0
printf 'После отката\n'
verify 1.0.0 "$original"
elapsed=$(( $(now_ms) - start ))
printf 'Восстановлен %s:1.0.0\nID образа: %s\nОткат, мс: %s\n' "$repo" "$original" "$elapsed"
if (( elapsed >= 60000 )); then
  echo 'Откат занял минуту или больше' >&2
  exit 1
fi
