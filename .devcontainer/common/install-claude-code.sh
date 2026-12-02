#!/bin/bash
# 注意: このファイルの CLAUDE_CODE_VERSION は update-pins ワークフロー (pin-updater) が書き換える。
# pin-updater は ${NAME} 形式の参照しか解釈できないため、ここでは $(...) / バッククォート /
# ${NAME:-...} 形式のパラメータ展開を使わないこと (使うと更新が失敗する)。
# HOME が未設定なら set -u の時点で ${HOME} の参照が失敗する。
set -euo pipefail

CLAUDE_CODE_VERSION=2.1.334

curl -fsSL https://claude.ai/install.sh | bash -s -- "${CLAUDE_CODE_VERSION}"

# "2.1.332 (Claude Code)" のような出力の先頭がピン留めしたバージョンであることを確認する
if ! "${HOME}/.local/bin/claude" --version | grep -q "^${CLAUDE_CODE_VERSION} "; then
    echo "FATAL: claude version pin not honoured." >&2
    echo "  requested: ${CLAUDE_CODE_VERSION}" >&2
    echo "  installed:" >&2
    "${HOME}/.local/bin/claude" --version >&2
    echo "  The install.sh argv contract changed; see docs/design.md §2.4." >&2
    exit 1
fi
echo "claude ${CLAUDE_CODE_VERSION} installed (pinned)"
