#!/usr/bin/env bash
set -euo pipefail

version=${1:?Укажите ожидаемую версию}
url=${2:-http://127.0.0.1:8000}

for attempt in {1..15}; do
  if health=$(curl -fsS --max-time 3 "$url/health"); then
    break
  fi
  if [[ $attempt == 15 ]]; then
    echo "Проверка /health не прошла" >&2
    exit 1
  fi
  sleep 1
done

printf '%s\n' "$health"
jq -e '.status == "ok"' <<<"$health" >/dev/null
info=$(curl -fsS --max-time 3 "$url/")
printf '%s\n' "$info"
jq -e --arg version "$version" \
  '.service == "demo-app" and .version == $version' <<<"$info" >/dev/null
