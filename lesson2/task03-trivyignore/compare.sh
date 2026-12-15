#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")/../.."
base=lesson2/task03-trivyignore
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT

# Сравним с образом из прогона 49473680384, даже если latest уже изменился.
image=ghcr.io/r0kko/pipeline-lab@sha256:9c3154eb4edde3f6fde754d78d1c269c1b336ee28853c1c0f1a763fc76dd2b05
revision=d31e76dab21f109a140debdc5f67a19efd84514f
trivy image --download-db-only --no-progress
trivy --version

mkdir -p "$work/app/tests"
cp app/app.py app/requirements*.txt "$work/app/"
cp app/tests/test_app.py "$work/app/tests/"
cp "$base/Dockerfile" "$work/app/"
docker buildx build --platform linux/amd64 --provenance=false --quiet \
  --build-arg "APP_VERSION=$revision" --output "type=docker,dest=$work/fixed.tar" \
  "$work/app" >/dev/null

scan() {
  local label=$1 severity=$2 rc=0
  shift 2
  trivy image --skip-db-update --scanners vuln --quiet --format json \
    --severity "$severity" --exit-code 1 "$@" > "$work/report.json" || rc=$?

  # Код 1 может означать сбой запуска. Проверим, что Trivy вернул отчёт.
  jq -e --argjson rc "$rc" '
    (.Results | length > 0) and
    ([.Results[] | .Vulnerabilities[]?] | if length > 0 then $rc == 1 else $rc == 0 end)
  ' "$work/report.json" >/dev/null
  printf '%s   %s   exit=%s\n' "$label" "$severity" "$rc"
  jq -r '
    [.Results[] | .Vulnerabilities[]?] as $v |
    "Число записей: \($v | length)",
    ($v | group_by([.Severity,.Status])[] |
      "  \(.[0].Severity) \(.[0].Status): \(length)")
  ' "$work/report.json"
}

remote=(--image-src remote --platform linux/amd64 "$image")
local_image=(--input "$work/fixed.tar")
echo "$image"
scan "До обновления" CRITICAL "${remote[@]}"
scan "До обновления" CRITICAL,HIGH "${remote[@]}"
scan "До обновления, --ignore-unfixed" CRITICAL,HIGH --ignore-unfixed "${remote[@]}"
jq -r '.Results[] | .Vulnerabilities[]? |
  [.VulnerabilityID,.PkgName,.InstalledVersion,.FixedVersion] | @tsv' "$work/report.json"

scan "После обновления" CRITICAL,HIGH "${local_image[@]}"
scan "После обновления, --ignore-unfixed" CRITICAL,HIGH \
  --ignore-unfixed --ignorefile "$base/.trivyignore" "${local_image[@]}"
jq -e '[.Results[] | .Vulnerabilities[]?] | length == 0' "$work/report.json" >/dev/null
