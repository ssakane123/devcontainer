#!/usr/bin/env bash
# カレントディレクトリ (対象リポジトリ) に .devcontainer/{direct,egress} を配置する。
#   direct: egress proxy を使わない単一コンテナ / egress: proxy 経由でのみ外部へ出る Compose 構成
# テンプレートは .devcontainer/templates/{direct,egress}/ にあり、@@VAR@@ を対象リポジトリ向けの値に置換して置く。
#
# 使い方 (対象リポジトリのルートで実行):
#   <このリポジトリ>/scripts/init-devcontainer.sh [--lang <lang>] [--force]
#
#   --lang   言語 (python, math など)。既定は python。イメージ ghcr.io/ssakane123/devcontainer-<lang> を使う
#            (そのイメージが存在するかは確認しない)。
#   --force  既存の devcontainer.json / compose.yaml を置き換える。
#            allowlist.local.txt は既にあれば --force でも置き換えない。
#
# イメージのバージョンは環境変数で上書きできる (既定は 1):
#   IMAGE_VERSION=2 PROXY_IMAGE_VERSION=2 <このリポジトリ>/scripts/init-devcontainer.sh
set -euo pipefail

usage() { echo "usage: ${0##*/} [--lang <lang>] [--force]" >&2; exit 2; }

force=0
lang=python
while [ $# -gt 0 ]; do
  case "$1" in
    --force) force=1; shift ;;
    --lang) [ $# -ge 2 ] || usage; lang="$2"; shift 2 ;;
    --lang=*) lang="${1#--lang=}"; shift ;;
    *) usage ;;
  esac
done

tpl="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.devcontainer/templates" && pwd)"
case "$lang" in
  ""|*[!a-z0-9_-]*|[-_]*) echo "error: 不正な --lang '$lang' ([a-z0-9_-] のみ)" >&2; exit 2 ;;
esac
dest=.devcontainer
project="$(basename "$PWD")"

# compose のプロジェクト名は [a-z0-9_-] で英数字始まりのみ許される
compose_name="$(printf '%s' "$project" | tr 'A-Z' 'a-z' | sed 's/[^a-z0-9_-]/-/g; s/^[-_]*//')"
[ -n "$compose_name" ] || { echo "error: ディレクトリ名 '$project' から compose のプロジェクト名を作れない" >&2; exit 1; }

# render <template> <dest>
render() {
  local s
  s="$(cat "$1")"
  s="${s//@@LANG@@/$lang}"
  s="${s//@@PROJECT_NAME@@/$compose_name}"
  s="${s//@@WORKSPACE_FOLDER@@//workspaces/$project}"
  s="${s//@@IMAGE_VERSION@@/${IMAGE_VERSION:-1}}"
  s="${s//@@PROXY_IMAGE_VERSION@@/${PROXY_IMAGE_VERSION:-1}}"
  mkdir -p "$(dirname "$2")"
  printf '%s\n' "$s" >"$2"
  echo "wrote $2"
}

files=(direct/devcontainer.json egress/devcontainer.json egress/compose.yaml)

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
if [ -e "$dest/egress/allowlist.local.txt" ]; then
  echo "keep $dest/egress/allowlist.local.txt (既存)"
else
  cp "$tpl/egress/allowlist.local.txt" "$dest/egress/allowlist.local.txt"
  echo "wrote $dest/egress/allowlist.local.txt"
fi
