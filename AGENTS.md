# AGENTS.md

给在本仓库工作的 coding agent 读。目标：**不依赖任何会话记忆，仅凭本文档加仓库文件，就能理解项目、安全开发、并复现当前部署状态。** 给人看的入门在 [README](README.md)；所有踩过的坑在[问题记录](问题记录.md)，动手前至少速读一遍。

## 项目是什么

把一台越狱后的 Kindle Paperwhite 3 变成低功耗桌面状态屏，显示本机三个 coding agent（ZCode、Codex、DSH）的实时状态：

```
Mac                                    Kindle PW3（已越狱）
├─ kindle-lan-test/server.py            ├─ /mnt/us/dashboard/dash.sh（打补丁的循环）
│   每次被请求时：                       │   每 5 分钟：唤醒 → 连 Wi-Fi → 取图
│   1. agent_status.collect()           │   → eips 刷屏 → 关 Wi-Fi → RTC 休眠
│      解析 ~/.zcode ~/.codex ~/.dsh    │
│      的进程与会话记录（只读）          ├─ /mnt/us/documents/Start Dashboard.sh
│   2. Pillow 渲染 1072×1448 灰阶 PNG   │   （资料库入口，点开即以 root 运行）
└─ GET /dash.png ←──────────────────────┘
```

通信只有这一个 HTTP 请求，双向都不需要外网。退出看板 = 休眠中按一下电源键。

## 环境事实（硬约束，不要试图改变）

| 项 | 值 |
| --- | --- |
| 设备 | Kindle Paperwhite 3（第 7 代，2015 Wi‑Fi 版），平台代号 `kindlepw2`，屏幕 1072×1448、8 位灰阶、16 灰阶 |
| 固件 | `5.16.2.1.1 (409747 002)`——该机型最终固件，OTA 已被越狱停用 |
| 越狱 | WinterBreak2 v1.1.0 触发、jb.sh v2.6.0 安装 KMC（含 `kpm`、`fbink` 1.25.0、`gandalf`/`su`、sh_integration） |
| Mac | macOS（zsh 为默认 shell，注意与 bash 的分词差异）；Python 3.11.9、Pillow 12.1.1 |
| 网络 | Mac 有本地 Clash 代理（`127.0.0.1:7897`）。**测 Kindle 可达性必须加 `--noproxy '*'` 并清空代理环境变量**，否则结果失真 |
| 存储 | Kindle 以 FAT32 挂在 `/Volumes/KINDLE`。FAT32 没有扩展属性（会产生 `._*` 伴生文件）、没有执行位 |

## 目录结构

| 路径 | 内容 |
| --- | --- |
| `kindle-lan-test/server.py` | Mac 端看板服务：渲染 PNG、提供 `/` 和 `/dash.png` |
| `kindle-lan-test/agent_status.py` | 三个 agent 的状态检测（进程 + 会话记录解析），可独立运行输出 JSON。**"进行中"类信息一律验活**：ZCode presence 行按 pid 验活、Codex 任务看 rollout 文件 30 分钟时效（见问题记录 #26） |
| `kindle-device/` | **按 Kindle 上 `/mnt/us` 的目录结构**存放要部署到设备的文件 |
| `kindle-device/dashboard/dash.sh`、`start.sh` | 对 kindle-dash-pw3 v0.3.0 打过补丁的循环与启动脚本（补丁清单见下） |
| `kindle-device/dashboard/local/env.sh` | 看板配置正本（仓库里是示例 IP） |
| `tools/deploy-dashboard.sh` | 部署器：校验安装包 → 拷贝 → 逐文件回读比对 → 清残留 → 弹出 |
| `tools/agent-event.sh` | 向事件日志写一条记录（供外部脚本/Hook 调用） |
| `tools/test-dash-wake-exit.sh` | rtc_sleep 唤醒判断的逻辑测试（7 项，不碰设备） |
| `tools/test-deploy-dashboard.sh` | 部署器回归测试（23 项，跑在 FAT32 磁盘镜像上，不碰真机） |
| `tools/jb-verify.sh` | 越狱状态检查脚本（平时不在设备上，需要时拷回 `documents/`） |
| `tools/verify_backup.sh`、`tools/offline_trigger.py` | 本地备份的校验与越狱触发的离线重放 |
| `backup/` | **本地离线存档，不随仓库分发**（开源使用需自建，见"从零复现"） |
| `diagnostics/` | **本地诊断存档，不入库**（含设备序列号与个人阅读记录） |
| `Kindle-PW3-*.md`、`问题记录.md` | 计划、越狱记录、踩坑记录 |

## 当前部署状态（复现目标）

Mac 侧：

- `server.py` 以 `python3 -B kindle-lan-test/server.py --bind <Mac 局域网 IP> --port 8765` 常驻运行（后台 + `kindle-lan-test/server.log`，该日志 gitignore）。
- 数据全部在每次 `GET /dash.png` 时实时计算，无后台轮询。

Kindle 侧（`/mnt/us` 即 USB 卷根）：

- `dashboard/`：打补丁的 `dash.sh`、`start.sh`、上游的 `next-wakeup`/`sleeping.png`/`local/fetch-dashboard.sh`、`local/env.sh`、`logs/`、`battery.log`。
- `documents/Start Dashboard.sh`：唯一入库的资料库入口（Kit 自带的 `Dashboard Test.sh` 被刻意移除）。
- `DISABLE_CORE_DUMP`、`DISABLE_CORE_DUMP_ALERT`：关闭崩溃收集弹窗的空标记文件。
- `libkh/bin/fbink`、`documents/JAILBROKEN.txt`：越狱产物（jb.sh 生成）。

生效配置（`kindle-device/dashboard/local/env.sh`）：

| 变量 | 值 | 说明 |
| --- | --- | --- |
| `DASH_URL` | `http://192.168.1.10:8765/dash.png`（示例） | **部署前必须改成 Mac 真实 IP**；设备上已部署的那份是真实 IP |
| `INTERVAL_MINUTES` | `5` | 必须整除 60。耗电预估 ~9%/天 |
| `ACTIVE_HOURS` | `7-22` | 时段外显示 sleeping.png 睡到下一个时段 |
| `TIMEZONE` | `Asia/Shanghai` | 设备时钟本身是 UTC |
| `FULL_DISPLAY_REFRESH_RATE` | `4` | 每 4 次整屏闪烁一次防残影 |
| `WAKE_EXIT_TOLERANCE` | （注释，默认 30 秒） | 提前唤醒超过该值视为手动唤醒 |

## 对上游 kindle-dash-pw3 v0.3.0 的补丁清单

`kindle-device/dashboard/dash.sh`（逐条，都有 `Project patch` 注释）：

1. **唤醒即退出**：从 `echo mem` 返回时比闹钟提前 `WAKE_EXIT_TOLERANCE` 秒以上 → `restore_and_exit`（安全退出并重启原装界面）。
2. **闹钟布防校验**：写入 `wakealarm` 后必须**读回自己的值**才休眠（上游只查非空，会被别家占用的 RTC 坑到——见问题记录 #5）。
3. **失败即退出**：布防失败或 `mem` 写入失败 → `restore_and_exit`，绝不带病运行。
4. **充电时不休眠**：保留上游 `on_power` 守卫（充电中休眠曾引发设备自发重启）。
5. **休眠前必关 Wi‑Fi**：防网络流量把设备假唤醒。
6. **崩溃残留清扫**：每轮和退出前删 `documents/` 里的 `cvm_*crash*`、`KPPMainAppV2_*crash*`、`[A-Z][a-z][a-z]_[0-9][0-9]_*`（日期命名）。
7. **启动前等 3 秒**：让脚本宿主退干净再停 framework（否则弹"应用程序错误"）。
8. 退出时自删 `dash.pid`。

`start.sh`：pid 存活校验升级为 `/proc/<pid>/cmdline` 包含 `dash.sh`（防 pid 复用误判"已在运行"）。

部署器（`tools/deploy-dashboard.sh`）在上游安装包之外做的事：哈希校验、`kindle-device/` 覆盖、移除旧测试入口与崩溃残留、写 `DISABLE_CORE_DUMP*` 标记、清 FAT32 伴生文件、逐文件回读比对、`--keep-env` 保护设备现有配置。

## 开发工作流

**改动任何设备侧文件（dash.sh / start.sh / env.sh / 部署器）**：

```bash
sh tools/test-dash-wake-exit.sh        # 7 项逻辑测试
sh tools/test-deploy-dashboard.sh      # 23 项部署回归（FAT32 镜像，不碰真机）
# 全绿后，接好 Kindle（USB 驱动器模式）：
sh tools/deploy-dashboard.sh --eject
```

**改动 Mac 侧（server.py / agent_status.py）**：

```bash
python3 -I kindle-lan-test/agent_status.py     # 看检测输出是否合理
# 临时端口起服务自测（不占用生产 8765）：
python3 -I kindle-lan-test/server.py --bind 127.0.0.1 --port 18770 &
curl -sS --noproxy '*' -o /tmp/dash.png http://127.0.0.1:18770/dash.png
# PNG 必须是 mode=L、1072×1448；用分区像素密度校验版式（见 server.py 各版式段落坐标）
# 重启生产服务：
pid=$(lsof -nP -iTCP:8765 -sTCP:LISTEN | tail -n +2 | awk '{print $2}' | head -1)
kill "$pid"   # 先 ps -p 确认是本项目的 server.py
nohup python3 -B kindle-lan-test/server.py --bind <IP> --port 8765 > kindle-lan-test/server.log 2>&1 &
```

Mac 侧改动**不需要动 Kindle**：看板下一轮取图自动生效。

**记录事件**（外部脚本/Hook 的接入点）：`sh tools/agent-event.sh <zcode|codex|dsh|system> <running|done|failed|message> "说明"`，写入 `kindle-lan-test/events.jsonl`（gitignore 的运行期数据），看板显示最近 9 条、48 小时内的。

## 从零复现部署（完整步骤）

0. **前提**：目标设备已越狱（本仓库不含越狱；流程与校验见《Kindle-PW3-越狱记录与离线备份》）。验证方法：接 USB 后卷上有 `documents/JAILBROKEN.txt` 与 `libkh/bin/fbink`。
1. **重建 `backup/`**（仓库不含）：下载 [kindle-dash-pw3 v0.3.0](https://github.com/pusi77/kindle-dash-pw3/releases) 的 `kindle-dash-pw3-v0.3.0.tgz`，放到 `backup/dashboard/kindle-dash-pw3/pw3-v0.3.0/`（SHA-256 `969f2402…b9e5a4`，见越狱记录文档）。部署器只依赖这一个文件。
2. **配置**：把 `kindle-device/dashboard/local/env.sh` 的 `DASH_URL` 改成 Mac 当前局域网 IP（`ipconfig getifaddr en0` 或 README 的 Wi‑Fi 接口写法）。
3. **启动 Mac 服务**（见上节命令），本机 `curl --noproxy '*'` 验证 `/dash.png` 返回 200。
4. **部署**：Kindle 接 USB → `sh tools/deploy-dashboard.sh --eject`（自动校验、清理、弹出）。
5. **设备侧启动**：拔线 → 确认 Wi‑Fi 已连接（**必须**，飞行模式下脚本等 30 秒即放弃）→ 资料库点 **Start Dashboard**。
6. **验证**：约半分钟出图；等 5 分钟应自动刷新；`battery.log` 每轮新增一行 `fetch=ok`。之后接 USB 读 `dashboard/logs/dash.log`，应看到 `Going to suspend` 且**没有** `Couldn't arm our own RTC alarm` / `Suspend failed`。
7. **退出**：画面静止 1 分钟以上 → 按一下电源键 → 约半分钟回原装主页。兜底：长按电源 40 秒重启（重启后看板不自动启动）。

## 红线（不要做）

- 不把 `backup/`、`diagnostics/`、`events.jsonl`、`server.log` 提交进 git（`.gitignore` 已配，别改掉）。
- 不提交真实 IP、序列号、个人数据。仓库约定用示例 IP `192.168.1.10`；脱敏细节见问题记录"开源准备"一节。
- 不部署未经两套测试的设备侧改动。
- 不移除"充电不休眠"与"失败即退出"守卫（各自对应一次真实事故）。
- 看板醒着的约 30 秒窗口内不要把 Kindle 接电脑（硬终止循环、界面冻住，只能 40 秒重启）。
- 不动设备上的 `DISABLE_CORE_DUMP*` 标记（除非按问题记录 #11 的流程临时开回来抓崩溃证据）。
- 休眠中插线 = 退出指令；想边充电边显示，先插电再启动。

## 速查：Kindle 关键事实

- 资料库里的 `.sh` 以 root 运行；文件头 `# Name:` 是资料库名，`# DontUseFBInk` 关闭输出回显。
- 自带浏览器叫「**体验版网页浏览器**」，入口在主页右上角 `⋯` 菜单。
- 日志与 FAT 时间戳都是 **UTC**（+8 = 北京时间）；`battery.log` 行格式：`时间 batt=电量 fetch=ok/fail wifi_s=秒`。
- 停原装界面用 upstart 的 `stop framework`，恢复用 `start framework`（cvm 被 TERM 结束时系统会做崩溃收集，因此有 DISABLE 标记与自动清扫）。
- RTC 是 `/sys/class/rtc/rtc1/wakealarm`（rtc0 留给 powerd）；写绝对 epoch，写 0 清除，被占用时写入报 `Device or resource busy`。
- 弹出可能被 loginwindow 拒绝：`diskutil unmount force /Volumes/KINDLE && diskutil eject disk4`。
- Kindle 不经 Mac 代理；其 USB 口在显示器/扩展坞那路曾出现存储无响应（重插即好）。

## 文档地图

| 文档 | 读者 |
| --- | --- |
| [README](README.md) | 人：项目介绍、使用、排查 |
| 本文档 | agent：复现与开发所需的全部事实 |
| [实施与恢复计划](Kindle-PW3-无线墨水屏实施与恢复计划.md) | 步骤规划与设备异常恢复分支 |
| [越狱记录与离线备份](Kindle-PW3-越狱记录与离线备份.md) | 越狱过程、备份清单与校验值 |
| [问题记录](问题记录.md) | 全部踩坑：现象 → 根因 → 解决 → 预防 |
