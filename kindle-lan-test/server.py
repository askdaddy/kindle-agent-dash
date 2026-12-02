import argparse
import json
import os
import sys
from datetime import datetime, timedelta
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from io import BytesIO
from pathlib import Path
from urllib.parse import urlsplit
from zoneinfo import ZoneInfo

from PIL import Image, ImageDraw, ImageFont

# -I 隔离模式不会把脚本目录放进模块路径，手动补上，保证能导入同目录的 agent_status
sys.path.insert(0, str(Path(__file__).resolve().parent))
import agent_status

WIDTH, HEIGHT = 1072, 1448
BEIJING = ZoneInfo("Asia/Shanghai")
HEITI = "/System/Library/Fonts/STHeiti Medium.ttc"
MENLO = "/System/Library/Fonts/Menlo.ttc"
EVENTS_FILE = Path(__file__).resolve().parent / "events.jsonl"
WEEKDAYS = "一二三四五六日"
AGENT_NAMES = {"zcode": "zcode", "codex": "codex", "dsh": "dsh", "system": "系统"}
STATE_NAMES = {"running": "进行中", "done": "完成", "failed": "失败", "message": "消息"}

# 名字前的 agent 图标：直接用各自 Mac 应用的图标，转灰阶、进程内缓存。
# codex 备选顺序里不放 electron.icns——那是通用 Electron 图标，不是品牌图标。
AGENT_ICONS = {
    "zcode": ["/Applications/ZCode.app/Contents/Resources/icon.icns"],
    "codex": [
        "/Applications/ChatGPT.app/Contents/Resources/icon-chatgpt.icns",
        "/Applications/ChatGPT.app/Contents/Resources/app.icns",
    ],
    "dsh": ["/Applications/DeepSeek Harness.app/Contents/Resources/icon.icns"],
}
ICON_SIZE = 52
_icon_cache = {}


def agent_icon(key):
    paths = AGENT_ICONS.get(key, [])
    if not paths:
        return None
    if key not in _icon_cache:
        _icon_cache[key] = None
        for path in paths:
            if not os.path.exists(path):
                continue
            try:
                icon = Image.open(path).convert("L")
                icon = icon.resize((ICON_SIZE, ICON_SIZE), Image.LANCZOS)
                _icon_cache[key] = icon
                break
            except OSError:
                continue
    return _icon_cache[key]

PAGE = """<!doctype html>
<html lang="zh-CN">
<head>
  <meta charset="utf-8">
  <meta name="viewport" content="width=device-width, initial-scale=1">
  <title>Kindle Agent 看板</title>
  <style>
    html, body { margin: 0; padding: 0; background: #fff; }
    img { display: block; width: 100%; max-width: 1072px; height: auto; margin: 0 auto; }
  </style>
</head>
<body>
  <img src="/dash.png" alt="三个 Agent 的状态看板：ZCode、Codex、DSH 的运行状态、上次活动时间和最近事件">
</body>
</html>
""".encode("utf-8")


def read_events(now, limit=9, within_hours=48):
    """事件日志里最近 within_hours 小时的最后 limit 条，新的在前。"""
    if not EVENTS_FILE.is_file():
        return []
    try:
        lines = EVENTS_FILE.read_text(encoding="utf-8").splitlines()
    except OSError:
        return []
    events = []
    for line in lines[-64:]:
        try:
            event = json.loads(line)
            when = datetime.fromtimestamp(event["ts"], BEIJING)
        except (ValueError, KeyError, TypeError):
            continue
        if now - when <= timedelta(hours=within_hours):
            event["when"] = when
            events.append(event)
    events.reverse()
    return events[:limit]


def describe_minutes(minutes_ago):
    if minutes_ago is None:
        return "暂无活动记录"
    if minutes_ago < 1:
        return "刚刚"
    if minutes_ago < 60:
        return f"{minutes_ago} 分钟前"
    if minutes_ago < 60 * 24:
        return f"{minutes_ago // 60} 小时前"
    return f"{minutes_ago // (60 * 24)} 天前"


def render_dashboard(now):
    agents = agent_status.collect(now)
    events = read_events(now, limit=9)

    image = Image.new("L", (WIDTH, HEIGHT), 255)
    draw = ImageDraw.Draw(image)
    left, right = 76, WIDTH - 76

    def label(x, y, value, size, font_path=HEITI, shade=0, anchor="lt"):
        font = ImageFont.truetype(font_path, size)
        draw.text((x, y), value, font=font, fill=shade, anchor=anchor)

    draw.rectangle((22, 22, WIDTH - 23, HEIGHT - 23), outline=0, width=4)

    # 头部一行：左日期 + 时钟。右上角特意留空——系统在关闭无线时会往那个角落
    # 画飞行模式图标（看板每轮休眠前关 Wi-Fi），时钟放右侧会被它挡住。
    label(left, 64, f"{now.strftime('%Y-%m-%d')} 星期{WEEKDAYS[now.weekday()]}", 40, shade=100)
    label(left + 430, 56, now.strftime("%H:%M"), 68, MENLO)
    draw.line((left, 136, right, 136), fill=0, width=3)

    # 三个 agent 的状态：名称 + 运行状态 + 两行详情（在干什么 / 结果与时间）
    y = 176
    for index, agent in enumerate(agents):
        name_x = left
        icon = agent_icon(agent["key"])
        if icon is not None:
            image.paste(icon, (left, y + 4))
            name_x = left + 68
        label(name_x, y, agent["name"], 58, MENLO)
        state_text, state_shade = ("运行中", 0) if agent["running"] else ("未运行", 130)
        label(560, y + 8, state_text, 52, shade=state_shade)
        if agent["headline"]:
            label(left, y + 96, agent["headline"], 38, shade=30)
            if agent["subline"]:
                label(left, y + 146, agent["subline"], 38, shade=120)
            elif agent["last_active"]:
                label(left, y + 146, f"上次活动 {agent['last_active']} · {describe_minutes(agent['minutes_ago'])}", 38, shade=120)
        else:
            if agent["last_active"]:
                label(left, y + 96, f"上次活动 {agent['last_active']} · {describe_minutes(agent['minutes_ago'])}", 38, shade=60)
            else:
                label(left, y + 96, describe_minutes(None), 38, shade=120)
        y += 240
        if index < len(agents) - 1:
            draw.line((left, y - 28, right, y - 28), fill=210, width=2)
    draw.line((left, y - 13, right, y - 13), fill=0, width=3)

    # 最近事件（最多 9 条，48 小时内的）
    label(left, y + 16, "最近事件", 42, shade=110)
    line_y = y + 66
    if events:
        for event in events:
            name = AGENT_NAMES.get(event.get("agent"), event.get("agent", "?"))
            state = STATE_NAMES.get(event.get("state"), event.get("state", "?"))
            text = f"{event['when'].strftime('%H:%M')}  {name} {state}"
            if event.get("msg"):
                text += f" · {event['msg']}"
            shade = 0 if event.get("state") == "failed" else 70
            label(left, line_y, text, 34, shade=shade)
            line_y += 47
    else:
        label(left, line_y, "（暂无。用 tools/agent-event.sh 记录事件）", 34, shade=150)

    output = BytesIO()
    image.save(output, format="PNG")
    return output.getvalue()


class DashboardHandler(BaseHTTPRequestHandler):
    def do_GET(self):
        path = urlsplit(self.path).path
        if path == "/":
            body, content_type = PAGE, "text/html; charset=utf-8"
        elif path == "/dash.png":
            body, content_type = render_dashboard(datetime.now(BEIJING)), "image/png"
        else:
            self.send_error(404)
            return

        self.send_response(200)
        self.send_header("Content-Type", content_type)
        self.send_header("Content-Length", str(len(body)))
        self.send_header("Cache-Control", "no-store, no-cache, must-revalidate")
        self.send_header("Pragma", "no-cache")
        self.end_headers()
        self.wfile.write(body)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description="Serve the Kindle agent dashboard")
    parser.add_argument("--bind", required=True, help="Mac LAN IPv4 address")
    parser.add_argument("--port", type=int, default=8765)
    args = parser.parse_args()
    with ThreadingHTTPServer((args.bind, args.port), DashboardHandler) as server:
        print(f"Kindle dashboard: http://{args.bind}:{args.port}/", flush=True)
        server.serve_forever()
