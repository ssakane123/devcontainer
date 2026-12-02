#!/bin/bash
# Notification / Stop hook: Ghostty 等へ OSC 777 のデスクトップ通知を terminalSequence で返す。常に exit 0。
jq -c '{terminalSequence: ("\u001b]777;notify;Claude Code;" + ((.message // "作業が完了しました") | gsub("[[:cntrl:];]"; " ")) + "\u0007")}' || true
