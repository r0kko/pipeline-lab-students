#!/usr/bin/env bash
set -euo pipefail

version=${1:?Укажите версию без v}
[[ $version =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || exit 1
: "${JCR_HOST:?Укажите адрес учебного JCR}"
export APP_VERSION=$version

cd "$(dirname "$0")/.."
compose=(docker compose -p pipeline-lab -f docker-compose.deploy.yml)
"${compose[@]}" pull app
"${compose[@]}" up -d --no-build --pull never app
bash scripts/smoke.sh "$version" http://127.0.0.1:8080
"${compose[@]}" ps
