#!/usr/bin/env bash
set -euo pipefail

version=${1:?Укажите версию без v}
[[ $version =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || exit 1
registry=${JCR_HOST:?Укажите адрес учебного JCR}
server=${JFROG_SERVER_ID:?Укажите профиль JFrog CLI для JCR_HOST}
source_image="$registry/docker/r0kko/pipeline-lab:$version"
stage="$registry/docker-staging-local/pipeline-lab:$version"
release="$registry/docker-release-local/pipeline-lab:$version"

docker pull --platform linux/amd64 "$source_image"
docker tag "$source_image" "$stage"
docker push "$stage"
docker pull --platform linux/amd64 "$stage"

id=$(docker run --rm -d -p 127.0.0.1::8000 --platform linux/amd64 "$stage")
trap 'docker stop -t 2 "$id" >/dev/null' EXIT
port=$(docker port "$id" 8000/tcp)
bash "$(dirname "$0")/smoke.sh" "$version" "http://$port"

jf rt docker-promote pipeline-lab docker-staging-local docker-release-local \
  --source-tag="$version" --target-tag="$version" --copy=true --server-id="$server"
for repo in docker-staging-local docker-release-local; do
  jf rt s "$repo/pipeline-lab/$version/" --fail-no-op --server-id="$server"
done
docker pull --platform linux/amd64 "$release"

digest() {
  docker image inspect "$1" --format '{{json .RepoDigests}}' |
    jq -er --arg repo "${1%:*}@" '.[] | select(startswith($repo)) | split("@")[1]'
}

stage_digest=$(digest "$stage")
release_digest=$(digest "$release")
[[ $stage_digest =~ ^sha256:[0-9a-f]{64}$ ]]
test "$stage_digest" = "$release_digest"
printf 'staging = release = %s\n' "$release_digest"
