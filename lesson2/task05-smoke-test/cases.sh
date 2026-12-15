#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")/../.."
cases=lesson2/task05-smoke-test
version=51c0cfea4ebedabf546160674060884b8052e5cc
digest=sha256:24bdf9aac5e89b9731b09144edfa02861f359f4d0be64391f691169a404ea2ee
ref="ghcr.io/r0kko/pipeline-lab@$digest"

if ! docker image inspect "$ref" >/dev/null 2>&1; then
  docker pull --platform linux/amd64 "$ref" >/dev/null
fi
docker image inspect "$ref" --format '{{json .RepoDigests}}' |
  jq -e --arg ref "$ref" 'index($ref) != null' >/dev/null
echo "Образ: $ref"

cid=
stop() {
  if [[ -n "$cid" ]]; then
    docker stop -t 2 "$cid" >/dev/null
    cid=
  fi
}
trap stop EXIT

start() {
  cid=$(docker run --rm -d --platform linux/amd64 -p 127.0.0.1::8000 "$@" "$ref")
  url="http://$(docker port "$cid" 8000/tcp)"
  for _ in {1..30}; do
    if curl -fsS --max-time 2 -o /dev/null "$url/" 2>/dev/null; then break; fi
    sleep 0.3
  done
  status=$(curl -sS --max-time 3 -o /dev/null -w '%{http_code}' "$url/health")
  echo "GET /health   HTTP $status"
}

check() {
  local expected=$1 rc=0
  echo "Ожидаемая версия: $expected"
  bash "$cases/smoke.sh" "$expected" "$url" || rc=$?
  echo "Код возврата: $rc"
  test "$rc" -eq "$2"
}

start
test "$status" = 200
check "$version" 0
check 0.9.9 1
stop

start --mount "type=bind,src=$PWD/$cases/health-error.py,dst=/app/app.py,readonly"
test "$status" = 500
check "$version" 1
