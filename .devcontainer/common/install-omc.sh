#!/bin/bash
set -euo pipefail

OMC_VERSION=5.8.10

npm install -g "oh-my-claude-sisyphus@${OMC_VERSION}"

echo "omc ${OMC_VERSION} installed (pinned)"
