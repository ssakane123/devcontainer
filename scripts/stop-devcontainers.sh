#!/usr/bin/env bash
# 起動中の devcontainer (devcontainer.local_folder ラベル付き) をすべて停止する。
# compose 構成 (python-egress) は proxy も含めプロジェクトごと stop する。コンテナは削除しない。
# 使い方: scripts/stop-devcontainers.sh [-y]   (-y: 確認を省略)
set -u

if ! docker info >/dev/null 2>&1; then
  echo "🔴 docker に到達できない" >&2
  exit 2
fi

filter=label=devcontainer.local_folder
ids=$(docker ps -q --filter "$filter")
if [ -z "$ids" ]; then
  echo "動いている devcontainer はありません"
  exit 0
fi

docker ps --filter "$filter" --format 'table {{.Names}}\t{{.Label "devcontainer.local_folder"}}'
if [ "${1:-}" != "-y" ]; then
  read -r -p "停止しますか? (起動中の claude セッションも終了する) [y/N] " ans
  [ "$ans" = "y" ] || exit 1
fi

rc=0
projs=""
for id in $ids; do
  proj=$(docker inspect -f '{{ index .Config.Labels "com.docker.compose.project" }}' "$id")
  if [ -n "$proj" ]; then projs="$projs $proj"; else docker stop "$id" || rc=1; fi
done
for proj in $(printf '%s\n' $projs | sort -u); do
  docker compose -p "$proj" stop || rc=1
done

exit "$rc"
