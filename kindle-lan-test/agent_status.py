"""检测本机三个 agent（ZCode、Codex、DSH）的状态。

被 server.py 在每次渲染 /dash.png 时调用；也可以单独运行看 JSON：
    python3 -I kindle-lan-test/agent_status.py

每个 agent 提供三层信号，全部只读、取图时实时计算：
  running      进程里能找到该 agent（桌面 App 或 CLI 会话）。
  last_active  其状态目录里最新文件的修改时间——每条命令、每个会话都会触碰。
  headline     内容行：正在干什么（会话标题 / 项目名 / 任务状态），来自各家的
               结构化会话记录；subline 是补充行（会话数、结果、时间）。
"""

import json
import os
import shutil
import sqlite3
import subprocess
import tempfile
from datetime import datetime, timedelta
from pathlib import Path

from zoneinfo import ZoneInfo

BEIJING = ZoneInfo("Asia/Shanghai")

# 进程匹配任一模式即算运行中；活动目录取其中最新文件的 mtime。
AGENTS = [
    {
        "key": "zcode",
        "name": "ZCode",
        "process": ["/Applications/ZCode.app", ".zcode/cli"],
        "activity": ["~/.zcode/cli"],
    },
    {
        "key": "codex",
        "name": "Codex",
        "process": ["bin/codex", "/Applications/ChatGPT.app"],
        "activity": ["~/.codex/sessions", "~/.codex/.codex-global-state.sqlite"],
    },
    {
        "key": "dsh",
        "name": "DSH",
        "process": ["/Applications/DeepSeek Harness.app"],
        "activity": ["~/.dsh/sessions"],
    },
]

MAX_TITLE = 18
MAX_SUBTITLE = 24
MAX_DEPTH = 4
MAX_FILES = 20000
RECENT_DAYS = 7
OUTCOME_NAMES = {"completed": "已完成", "failed": "失败", "aborted": "中止"}
TURN_NAMES = {"completed": "完成", "failed": "失败", "aborted": "中止", "cancelled": "取消"}


def _expand(path):
    return Path(os.path.expanduser(path))


def _trim(text, limit=MAX_TITLE):
    text = " ".join((text or "").split())
    return text[:limit] + "…" if len(text) > limit else text


def _hhmm(when):
    return when.strftime("%H:%M")


def process_running(patterns):
    """任一进程命令行包含某个模式，就算这个 agent 在运行。"""
    for pattern in patterns:
        result = subprocess.run(
            ["pgrep", "-f", pattern], capture_output=True, text=True
        )
        if result.returncode == 0 and result.stdout.strip():
            return True
    return False


def newest_activity(paths):
    """这些路径（文件或目录）里最新文件的修改时间，没有则返回 None。"""
    newest = None
    seen = 0
    for path in paths:
        base = _expand(path)
        if base.is_file():
            candidates = [base]
        elif base.is_dir():
            candidates = []
            for dirpath, _dirnames, filenames in os.walk(base):
                depth = Path(dirpath).relative_to(base).parts
                if len(depth) >= MAX_DEPTH:
                    continue
                for filename in filenames:
                    candidates.append(Path(dirpath) / filename)
                    seen += 1
                    if seen > MAX_FILES:
                        break
                if seen > MAX_FILES:
                    break
        else:
            continue
        for candidate in candidates:
            try:
                mtime = candidate.stat().st_mtime
            except OSError:
                continue
            if newest is None or mtime > newest:
                newest = mtime
    if newest is None:
        return None
    return datetime.fromtimestamp(newest, BEIJING)


def _recent_files(root, pattern, now, days=RECENT_DAYS, limit=8):
    """root 下按修改时间取最新的几个匹配文件，太久远的不要。"""
    files = []
    try:
        for path in Path(root).rglob(pattern):
            try:
                mtime = path.stat().st_mtime
            except OSError:
                continue
            if now - datetime.fromtimestamp(mtime, BEIJING) <= timedelta(days=days):
                files.append((mtime, path))
    except OSError:
        return []
    files.sort(reverse=True)
    return [path for _mtime, path in files[:limit]]


def _pid_alive(pid):
    """presence 表里的行不会随进程退出清理，必须验活（2026-12-02 实测有 11 月的僵尸行）。"""
    if not pid:
        return False
    result = subprocess.run(
        ["ps", "-p", str(pid), "-o", "pid="], capture_output=True, text=True
    )
    return result.returncode == 0 and result.stdout.strip() != ""


def zcode_rich():
    """ZCode CLI 的会话库：活跃会话（presence 表，按进程验活）与最近会话的标题/结果。"""
    db = Path.home() / ".zcode" / "cli" / "db" / "db.sqlite"
    if not db.is_file():
        return None
    snapshot = Path(tempfile.mkdtemp(prefix="zcode-db-"))
    try:
        for suffix in ("", "-wal", "-shm"):
            source = Path(str(db) + suffix)
            if source.is_file():
                shutil.copyfile(source, snapshot / ("db" + suffix))
        connection = sqlite3.connect(f"file:{snapshot / 'db'}?mode=ro", uri=True)
        active = connection.execute(
            """
            SELECT s.title, s.time_updated, p.process_id FROM session s
            JOIN session_runtime_presence p ON p.session_id = s.id
            WHERE s.time_deleted IS NULL
            ORDER BY s.time_updated DESC
            """
        ).fetchall()
        active = [row for row in active if _pid_alive(row[2])]
        if active:
            title = _trim(active[0][0]) or "（无标题）"
            more = f"共 {len(active)} 个会话进行中" if len(active) > 1 else "会话进行中"
            return f"进行中 · {title}", more
        row = connection.execute(
            """
            SELECT title, last_outcome, time_updated FROM session
            WHERE time_deleted IS NULL
            ORDER BY time_updated DESC LIMIT 1
            """
        ).fetchone()
        if row:
            title = _trim(row[0]) or "（无标题）"
            outcome = OUTCOME_NAMES.get(row[1] or "", "")
            when = _hhmm(datetime.fromtimestamp((row[2] or 0) / 1000, BEIJING))
            sub = " · ".join(part for part in (outcome, when) if part)
            return f"最近 · {title}", sub
        return None
    except (sqlite3.Error, OSError):
        return None
    finally:
        shutil.rmtree(snapshot, ignore_errors=True)


def codex_rich():
    """Codex 的 rollout 事件流：任务进行中 / 最近完成，以及最近一条用户指令。"""
    sessions = Path.home() / ".codex" / "sessions"
    rollouts = _recent_files(sessions, "rollout-*.jsonl", datetime.now(BEIJING))
    if not rollouts:
        return None
    rollout = rollouts[0]

    def scan(lines):
        starts, dones, user_texts = [], [], []
        for raw in lines:
            try:
                item = json.loads(raw)
            except (ValueError, TypeError):
                continue
            payload = item.get("payload", {})
            kind = payload.get("type")
            if kind in ("task_started", "task_complete"):
                try:
                    when = datetime.fromisoformat(
                        str(item.get("timestamp", "")).replace("Z", "+00:00")
                    ).astimezone(BEIJING)
                except ValueError:
                    continue
                (starts if kind == "task_started" else dones).append(when)
            if kind == "message" and payload.get("role") == "user":
                for piece in payload.get("content", []):
                    if isinstance(piece, dict) and piece.get("text"):
                        user_texts.append(piece["text"])
                        break
        return starts, dones, user_texts

    def tail_bytes(path, size):
        with open(path, "rb") as handle:
            handle.seek(0, os.SEEK_END)
            length = handle.tell()
            handle.seek(max(0, length - size))
            return handle.read().splitlines()

    def head_bytes(path, size):
        with open(path, "rb") as handle:
            return handle.read(size).splitlines()

    # 长会话里一次任务跨几千行，任务事件要扫更大的尾部；标题优先取最近的指令。
    starts, dones, texts = scan(tail_bytes(rollout, 4 * 1024 * 1024))
    if not texts:
        _starts, _dones, head_texts = scan(head_bytes(rollout, 128 * 1024))
        texts = head_texts
    title = _trim(texts[-1], MAX_SUBTITLE) if texts else ""
    last_start = max(starts, default=None)
    last_done = max(dones, default=None)
    # 文件 30 分钟没动静就不再自称"进行中"：会话异常退出时不写 task_complete，
    # 否则状态会永远停在进行中（与 ZCode 僵尸 presence 行同一类问题）。
    mtime = datetime.fromtimestamp(rollout.stat().st_mtime, BEIJING)
    active_file = datetime.now(BEIJING) - mtime <= timedelta(minutes=30)
    if last_start is not None and (last_done is None or last_start > last_done):
        if active_file:
            headline = f"任务进行中 · 始于 {_hhmm(last_start)}"
        else:
            headline = f"最近活动 {_hhmm(mtime)} · 无完成记录"
    elif last_done is not None:
        headline = f"最近完成 · {_hhmm(last_done)}"
    else:
        return (f"最近 · {title}", "") if title else None
    return headline, title


def dsh_rich():
    """DSH 的会话流：项目名（目录名）和上一轮 turn 的结果与时间。"""
    zstd = shutil.which("zstd")
    sessions = Path.home() / ".dsh" / "sessions"
    files = _recent_files(sessions, "session.v4.jsonl.zstd", datetime.now(BEIJING))
    if not files:
        return None
    session_file = files[0]
    # 目录名是工作目录路径把 / 换成 -（项目名里的 - 也在其中），剥掉已知前缀后整段显示
    name = session_file.parent.parent.name.strip("-")
    for prefix in ("Users-seven-Workspace-Labs-", "Users-seven-Workspace-", "Users-seven-"):
        if name.startswith(prefix):
            name = name[len(prefix):]
            break
    project = _trim(name, 18)

    label, when = "", None
    if zstd and session_file.stat().st_size < 64 * 1024 * 1024:
        result = subprocess.run(
            [zstd, "-dc", str(session_file)], capture_output=True, timeout=30
        )
        for raw in result.stdout.splitlines()[-16:]:
            try:
                item = json.loads(raw)
            except (ValueError, TypeError):
                continue
            if item.get("type") == "turn/end":
                when = datetime.fromtimestamp(item["time"] / 1000, BEIJING)
                kind = (item.get("data", {}).get("reason") or {}).get("kind", "")
                label = TURN_NAMES.get(kind, "结束")
    headline = f"最近 · {project}" if project else ""
    sub = " · ".join(part for part in (f"上一轮{label}" if label else "", _hhmm(when) if when else "") if part)
    return (headline, sub) if headline else None


RICH = {"zcode": zcode_rich, "codex": codex_rich, "dsh": dsh_rich}


def collect(now=None):
    """返回每个 agent 的状态列表，供渲染。"""
    if now is None:
        now = datetime.now(BEIJING)
    agents = []
    for spec in AGENTS:
        last_active = newest_activity(spec["activity"])
        minutes_ago = None
        if last_active is not None:
            minutes_ago = int((now - last_active).total_seconds() // 60)
        headline, subline = None, None
        try:
            rich = RICH[spec["key"]]()
        except (OSError, ValueError, subprocess.SubprocessError):
            rich = None
        if rich:
            headline, subline = rich
        agents.append(
            {
                "key": spec["key"],
                "name": spec["name"],
                "running": process_running(spec["process"]),
                "last_active": _hhmm(last_active) if last_active else None,
                "minutes_ago": minutes_ago,
                "headline": headline,
                "subline": subline,
            }
        )
    return agents


if __name__ == "__main__":
    print(json.dumps(collect(), ensure_ascii=False, indent=2))
