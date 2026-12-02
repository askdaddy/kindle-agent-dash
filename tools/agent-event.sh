#!/bin/sh
# 往看板事件日志里记一条 agent 事件（JSON 行）。Codex Hooks、任务脚本、备份任务
# 都可以用它上报结果，看板的「最近事件」区会显示最近几条。
# 用法：
#   sh tools/agent-event.sh <zcode|codex|dsh|system> <running|done|failed|message> ["说明文字"]
set -eu

ROOT=$(cd "$(dirname "$0")/.." && pwd)
LOG=$ROOT/kindle-lan-test/events.jsonl

[ $# -ge 2 ] || { echo "用法：$0 <zcode|codex|dsh|system> <running|done|failed|message> [说明]" >&2; exit 2; }
agent=$1
state=$2
msg=${3:-}

case $agent in
zcode | codex | dsh | system) ;;
*) echo "agent 需是 zcode / codex / dsh / system" >&2; exit 2 ;;
esac
case $state in
running | done | failed | message) ;;
*) echo "state 需是 running / done / failed / message" >&2; exit 2 ;;
esac

python3 -I - "$LOG" "$agent" "$state" "$msg" <<'PY'
import json
import sys
import time

path, agent, state, msg = sys.argv[1:5]
event = {"ts": int(time.time()), "agent": agent, "state": state, "msg": msg}
with open(path, "a", encoding="utf-8") as f:
    f.write(json.dumps(event, ensure_ascii=False) + "\n")
PY
echo "已记录：$agent $state $msg"
