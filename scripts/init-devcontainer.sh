#!/usr/bin/env bash
# カレントディレクトリ (対象リポジトリ) に .devcontainer/{python,python-egress} を配置する。
# テンプレートは .devcontainer/templates/ にあり、@@VAR@@ を対象リポジトリ向けの値に置換して置く。
#
# 使い方 (対象リポジトリのルートで実行):
#   <このリポジトリ>/scripts/init-devcontainer.sh [--force]
#
#   --force  既存の devcontainer.json / compose.yaml を置き換える。
#            allowlist.local.txt は既にあれば --force でも置き換えない。
#
# イメージのバージョンは環境変数で上書きできる (既定は 1):
#   IMAGE_VERSION=2 PROXY_IMAGE_VERSION=2 <このリポジトリ>/scripts/init-devcontainer.sh
set -euo pipefail

force=0
case "${1-}" in
  "") ;;
  --force) force=1 ;;
  *) echo "usage: ${0##*/} [--force]" >&2; exit 2 ;;
esac

tpl="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.devcontainer/templates" && pwd)"
dest=.devcontainer
project="$(basename "$PWD")"

# compose のプロジェクト名は [a-z0-9_-] で英数字始まりのみ許される
compose_name="$(printf '%s' "$project" | tr 'A-Z' 'a-z' | sed 's/[^a-z0-9_-]/-/g; s/^[-_]*//')"
[ -n "$compose_name" ] || { echo "error: ディレクトリ名 '$project' から compose のプロジェクト名を作れない" >&2; exit 1; }

# render <template> <dest>
render() {
  local s
  s="$(cat "$1")"
  s="${s//@@PROJECT_NAME@@/$compose_name}"
  s="${s//@@WORKSPACE_FOLDER@@//workspaces/$project}"
  s="${s//@@IMAGE_VERSION@@/${IMAGE_VERSION:-1}}"
  s="${s//@@PROXY_IMAGE_VERSION@@/${PROXY_IMAGE_VERSION:-1}}"
  mkdir -p "$(dirname "$2")"
  printf '%s\n' "$s" >"$2"
  echo "wrote $2"
}

files=(python/devcontainer.json python-egress/devcontainer.json python-egress/compose.yaml)

# 何も書く前に衝突を確認する (--force なしで既存ファイルがあれば全体を中止)
if [ "$force" -eq 0 ]; then
  for f in "${files[@]}"; do
    if [ -e "$dest/$f" ]; then
      echo "error: $dest/$f が既に存在する (置き換えるには --force)" >&2
      exit 1
    fi
  done
fi

for f in "${files[@]}"; do
  render "$tpl/$f" "$dest/$f"
done

# 対象リポジトリ固有の allowlist は既存のものを優先する
if [ -e "$dest/python-egress/allowlist.local.txt" ]; then
  echo "keep $dest/python-egress/allowlist.local.txt (既存)"
else
  cp "$tpl/allowlist.local.txt" "$dest/python-egress/allowlist.local.txt"
  echo "wrote $dest/python-egress/allowlist.local.txt"
fi
