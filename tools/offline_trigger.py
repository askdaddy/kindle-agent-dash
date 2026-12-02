"""离线重放 WinterBreak2 的触发页面。

用途：penguins184.xyz 或 kindlemodding.org 不可达时，在局域网内提供
  /wb2   触发页面（备份时保存的 wb2.html）
  /wb2p  触发响应（按备份时抓取的 wb2p-response-headers.txt 重放）
  /jb.sh 备份的 jb.sh v2.6.0

状态：没有在 Kindle 上实测过。重放的是 2026-11-30 抓取到的响应。

用法：
  python3 -I tools/offline_trigger.py --bind <Mac 局域网 IP> [--port 8766]
  python3 -I tools/offline_trigger.py --write-dialoger <Kindle 根目录>/winterbreak2/dialoger.html \
      --server <Mac 局域网 IP> [--port 8766]

--write-dialoger 生成一份 dialoger.html，把取脚本地址从 kindlemodding.org 换成本服务。
原版在 trigger 目录之外的 winterbreak2/v1.1.0/extracted 里，不会被改动。
"""

import argparse
import re
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from urllib.parse import urlsplit

BACKUP = Path(__file__).resolve().parent.parent / "backup"
PAGE = BACKUP / "jailbreak" / "trigger" / "wb2.html"
CAPTURE = BACKUP / "jailbreak" / "trigger" / "wb2p-response-headers.txt"
JB_SH = BACKUP / "jailbreak" / "jb.sh" / "v2.6.0" / "jb.sh"
ORIGINAL_DIALOGER = BACKUP / "jailbreak" / "winterbreak2" / "v1.1.0" / "extracted" / "winterbreak2" / "dialoger.html"
ORIGINAL_SCRIPT_URL = "https://kindlemodding.org/jb.sh"
# 原响应里与触发有关的响应头，其他（Cloudflare、缓存协商等）不重放。
REPLAY_HEADERS = ("content-type", "content-disposition", "access-control-allow-origin", "cache-control")


def captured_headers():
    """从抓取文件里取出要重放的响应头。文件里可能有多段响应，取最后一段。"""
    blocks = re.split(r"\r?\n\r?\n", CAPTURE.read_text(encoding="utf-8", errors="replace").strip())
    headers = {}
    for line in blocks[-1].splitlines():
        if ":" not in line or line.startswith("HTTP/"):
            continue
        name, value = line.split(":", 1)
        name = name.strip().lower()
        if name in REPLAY_HEADERS:
            headers[name] = value.strip()
    missing = [name for name in ("content-type", "content-disposition") if name not in headers]
    if missing:
        raise SystemExit(f"抓取文件里缺少响应头 {missing}：{CAPTURE}")
    return headers


def page_bytes():
    return PAGE.read_bytes()


class TriggerHandler(BaseHTTPRequestHandler):
    headers_to_replay = {}

    def do_GET(self):
        path = urlsplit(self.path).path
        if path in ("/", "/wb2"):
            self.send_body(page_bytes(), "text/html; charset=utf-8")
        elif path == "/wb2p":
            # 原响应的正文为空，触发逻辑全在文件名里。
            self.send_response(200)
            for name, value in self.headers_to_replay.items():
                self.send_header(name, value)
            self.send_header("Content-Length", "0")
            self.end_headers()
        elif path == "/jb.sh":
            self.send_body(JB_SH.read_bytes(), "text/x-shellscript; charset=utf-8")
        else:
            self.send_error(404)

    def send_body(self, body, content_type):
        self.send_response(200)
        self.send_header("Content-Type", content_type)
        self.send_header("Content-Length", str(len(body)))
        self.send_header("Cache-Control", "no-store")
        self.end_headers()
        self.wfile.write(body)


def write_dialoger(destination, server, port):
    # 按字节替换：原版是 CRLF 换行，生成的文件除了地址以外应与原版完全一致。
    original = ORIGINAL_DIALOGER.read_bytes()
    script_url = ORIGINAL_SCRIPT_URL.encode("ascii")
    if original.count(script_url) != 1:
        raise SystemExit(f"原版 dialoger.html 里 {ORIGINAL_SCRIPT_URL} 的出现次数不是 1，停止")
    offline = original.replace(script_url, f"http://{server}:{port}/jb.sh".encode("ascii"))
    target = Path(destination)
    if target.exists():
        raise SystemExit(f"目标已存在，不覆盖：{target}")
    target.parent.mkdir(parents=True, exist_ok=True)
    target.write_bytes(offline)
    print(f"已写入 {target}")
    print(f"脚本地址已换为 http://{server}:{port}/jb.sh")


def main():
    parser = argparse.ArgumentParser(description="Replay the WinterBreak2 trigger pages on the LAN")
    parser.add_argument("--bind", help="Mac 局域网 IPv4 地址，用于启动服务")
    parser.add_argument("--port", type=int, default=8766)
    parser.add_argument("--write-dialoger", metavar="PATH", help="不启动服务，只生成离线版 dialoger.html")
    parser.add_argument("--server", help="配合 --write-dialoger：写进 dialoger.html 的 Mac 局域网 IP")
    args = parser.parse_args()

    if args.write_dialoger:
        if not args.server:
            parser.error("--write-dialoger 需要 --server")
        write_dialoger(args.write_dialoger, args.server, args.port)
        return

    if not args.bind:
        parser.error("需要 --bind")
    for required in (PAGE, CAPTURE, JB_SH):
        if not required.is_file():
            raise SystemExit(f"缺少备份文件：{required}")
    TriggerHandler.headers_to_replay = captured_headers()
    with ThreadingHTTPServer((args.bind, args.port), TriggerHandler) as server:
        print(f"WinterBreak2 离线触发页：http://{args.bind}:{args.port}/wb2", flush=True)
        server.serve_forever()


if __name__ == "__main__":
    main()
