#!/usr/bin/env bash
set -euo pipefail

cd "${1:?Укажите путь к pipeline-lab}"
: "${JCR_HOST:?Укажите адрес учебного JCR}"
old=0.1.0
new=0.2.0
url=http://127.0.0.1:8080
repo="$JCR_HOST/docker-release-local/pipeline-lab"
compose=(docker compose -p pipeline-lab -f docker-compose.deploy.yml)
export APP_VERSION=$old

now_ms() { python3 -c 'import time; print(time.monotonic_ns() // 1000000)'; }

verify() {
  local version=$1 expected=$2 cid image health info
  cid=$("${compose[@]}" ps -q app)
  image=$(docker inspect --format '{{.Image}}' "$cid")
  test "$image" = "$expected"
  test "$(docker inspect --format '{{.Config.Image}}' "$cid")" = "$repo:$version"
  for _ in {1..100}; do
    if health=$(curl -fs --max-time 2 "$url/health"); then break; fi
    sleep 0.1
  done
  test -n "$health"
  jq -e '.status == "ok"' <<<"$health" >/dev/null
  info=$(curl -fsS --max-time 3 "$url/")
  jq -e --arg v "$version" --arg new "$new" '
    .service == "demo-app" and .version == $v and
    (if $v == $new then .health_url == "/health" else (has("health_url") | not) end)
  ' <<<"$info" >/dev/null
  printf 'Version: %s\nGET /health %s\nGET / %s\nContainer ID: %s\nImage ID: %s\n' \
    "$version" "$health" "$info" "$cid" "$image"
}

switch_to() {
  export APP_VERSION=$1
  "${compose[@]}" up -d --no-build --pull never app
  verify "$1" "$2"
}

old_id=$(docker image inspect "$repo:$old" --format '{{.Id}}')
new_id=$(docker image inspect "$repo:$new" --format '{{.Id}}')
test "$old_id" != "$new_id"
verify "$old" "$old_id"

trap 'switch_to "$old" "$old_id"' EXIT
start=$(now_ms)
switch_to "$new" "$new_id"
ready=$(now_ms)
printf 'Начало обновления, мс: %s\nОбновление, мс: %s\n' "$start" "$((ready - start))"
rollback=$(now_ms)
switch_to "$old" "$old_id"
done_ms=$(now_ms)
trap - EXIT
printf 'Откат, мс: %s\nИсходный образ восстановлен\n' "$((done_ms - rollback))"
