# Kindle PW3 无线墨水屏看板

把一台越狱后的 Kindle Paperwhite 3 变成每天只耗百分之几电的桌面状态屏：Mac 上的服务实时检测本机各个 coding agent（ZCode、Codex、DSH）的会话状态，渲染成 `1072 × 1448` 灰阶图；Kindle 每 5 分钟自动醒来、取图、刷屏、再睡回去。想退出时按一下电源键。

**前提与风险**

- 设备端要求 Kindle 已越狱。**本项目不提供越狱**，越狱请参考 [KindleModding](https://kindlemodding.org/)（本项目设备当时使用 WinterBreak2）。
- 适配对象是 2015 年的 Paperwhite 第 7 代（PW3），固件 `5.16.2.1.1 (409747 002)`。其他机型/固件未测试。
- 改设备有变砖风险。动手前先读[实施与恢复计划](Kindle-PW3-无线墨水屏实施与恢复计划.md)里的恢复分支。
- Mac 与 Kindle 需在同一局域网。

## 当前进度

截至 2026 年 11 月 30 日，Mac 已能提供带北京时间、中文示例和灰阶条的测试图，并用 Kindle 自带浏览器验证了局域网连通。同日 Kindle 已越狱，第三方程序运行权限已通过一次实际启动验证，看板客户端已装到 Kindle 并跑通单次取图与显示。

| 项目 | 状态 |
| --- | --- |
| Kindle 型号和固件 | 已从 USB 识别为 2015 年款 PW3 Wi‑Fi 版（Paperwhite 第 7 代），序列号前缀 `G090G1`。USB 卷记录的版本与亚马逊为该机型列出的 `5.16.2.1.1` 一致。 [亚马逊固件列表](https://digprjsurvey.amazon.com/csad/help/node/GKMQC26VQQMM8XSW?theme=light) |
| Mac 测试服务 | 已实现并验证页面、PNG、北京时间和重复请求时的时间戳变化。 |
| Kindle 越狱 | 已完成并验证。WinterBreak2 v1.1.0 触发，设备上运行的是 jb.sh v2.6.0；固件仍为 `5.16.2.1.1`，OTA 已停用。 |
| 设备端看板客户端 | kindle-dash-pw3 v0.3.0 已装到 Kindle，`Dashboard Test` 单次取图与显示已跑通：Wi‑Fi 已连接时取图 1 秒，电量 99%。首次尝试时 Wi‑Fi 关着，脚本等 30 秒后放弃、画面空白，过程都记进了日志。 |
| Kindle 低功耗看板 | 已验证（2026‑12‑01 电池实机）：休眠、按点自动唤醒并刷新（两轮准点）、Wi‑Fi 重连取图、按电源键退出并回到原装主页。待测：Mac 短暂离线时的表现和整日耗电。 |
| 真实 Agent 和系统消息 | 已上线（2026‑12‑01，v2）：三个 Agent 各显示运行状态 + 会话标题/项目 + 任务进行中或最近完成，直接解析本地会话记录，零配置、取图时实时算。待接：事件类结果（`tools/agent-event.sh` 已就绪，等 Hooks 等来源调用）。 |

## 项目文件

| 文件 | 用途 |
| --- | --- |
| [AGENTS.md](AGENTS.md) | 给 agent 读：环境事实、补丁清单、复现部署的完整步骤、红线。 |
| [问题记录.md](问题记录.md) | 踩过的所有坑：现象 → 根因 → 解决 → 预防。 |
| [kindle-lan-test/server.py](kindle-lan-test/server.py) | Mac 上运行的看板服务：渲染 `1072 × 1448` 灰阶 PNG，显示三个 Agent 的状态。 |
| [kindle-lan-test/agent_status.py](kindle-lan-test/agent_status.py) | 检测 ZCode / Codex / DSH 的进程与最近活动，渲染时实时调用。 |
| [kindle-device/](kindle-device) | 要放到 Kindle 上的文件，按 Kindle 存储的目录结构存放。`documents/` 是资料库里的脚本，`dashboard/local/env.sh` 是看板设置，`dashboard/dash.sh` 和 `dashboard/start.sh` 是打过补丁的版本（唤醒即退出、启动前核对残留进程号），安装时覆盖安装包原版。 |
| [tools/](tools) | 在 Mac 上运行的工具。`deploy-dashboard.sh` 把看板客户端装到 Kindle 并逐个回读校验；`agent-event.sh` 向看板记一条事件；`test-deploy-dashboard.sh` 在 FAT32 镜像上回归测试部署；`test-dash-wake-exit.sh` 测试退出判断的逻辑；`verify_backup.sh` 校验备份；`offline_trigger.py` 离线重放越狱触发页面。 |
| [kindle-device/jb-verify-2026-11-30.log](kindle-device/jb-verify-2026-11-30.log) | 越狱当天在设备上运行 `JB Verify` 的输出，记录当时的验证结果。 |
| [Kindle PW3 无线墨水屏实施与恢复计划](Kindle-PW3-无线墨水屏实施与恢复计划.md) | 设备端准备、低功耗测试、失败后的恢复分支和最终验收。 |
| [Kindle PW3 越狱记录与离线备份](Kindle-PW3-越狱记录与离线备份.md) | 越狱过程、验证证据、`backup/` 的内容清单、校验方法和重做步骤。 |
| [diagnostics/](diagnostics) | 设备生成的诊断数据存档。2026‑12‑01 原装界面连续崩溃的四份报告（原因分析和当时的处理见排查表）。 |
| [backup/](backup/README.md) | 本地离线存档（**不随仓库分发**）：官方原厂固件、越狱发布包、`jb.sh`、看板客户端安装包、相关源码快照、KindleModding wiki 全站镜像、Pillow 安装包。开源使用时需自行下载 [kindle-dash-pw3 v0.3.0](https://github.com/pusi77/kindle-dash-pw3/releases) 的 tgz 放到 `backup/dashboard/kindle-dash-pw3/pw3-v0.3.0/`（SHA-256 见《越狱记录与离线备份》），`tools/deploy-dashboard.sh` 依赖它。 |

## 用浏览器查看测试图

这一步只用 Kindle 自带的浏览器，用来确认局域网连通和灰阶显示效果。

1. 让 Kindle 与 Mac 接入同一个能互访的局域网。
2. 在 Kindle 原装浏览器打开 [看板页](http://192.168.1.10:8765/)（示例地址，换成你 Mac 当前的局域网 IP）。这台设备上它叫「体验版网页浏览器」，入口在主页右上角的 `⋯` 菜单。也可以直接打开 [看板 PNG](http://192.168.1.10:8765/dash.png)。切换网络或 IP 变化后，使用服务重新启动时打印的地址。
3. 确认时间、中文和边框都能看清。隔几秒手动刷新，检查时间戳是否更新，再检查从黑到白的灰阶条是否可分辨。

测试页使用 `http://` 和简单 HTML，可直接通过原装浏览器验证。服务期间需保持 Mac 开机且能通过局域网访问。每次请求 PNG 时，Mac 重新绘制当时的北京时间。

## 在 Mac 上启动和停止

使用 macOS、Python 和 Pillow。当前实测环境为 **Python 3.11.9** 与 **Pillow 12.1.1**。渲染使用 macOS 自带的华文黑体和 Menlo 字体。从项目目录执行以下命令。

如果当前 Python 缺少 Pillow，用项目内的虚拟环境安装。已有可用环境时可跳过。离线环境可以用 `backup/mac/` 里保存的安装包，命令见《越狱记录与离线备份》。

```bash
python3 -m venv .venv
source .venv/bin/activate
python -m pip install Pillow
```

先确认现有服务是否在监听。该命令会显示进程 PID 和绑定地址，已有测试服务可直接使用。

```bash
lsof -nP -iTCP:8765 -sTCP:LISTEN
```

启动时用 Mac 当前 Wi‑Fi 的 IPv4 地址绑定服务。若需要用有线网络，可直接将 `lan_ip` 设为 Kindle 可达的 Mac 局域网地址。

```bash
wifi_interface="$(networksetup -listallhardwareports | awk '/^Hardware Port: Wi-Fi$/ { getline; print $2; exit }')"
lan_ip="$(ipconfig getifaddr "$wifi_interface")"
python3 -B kindle-lan-test/server.py --bind "$lan_ip" --port 8765
```

前台运行时，用 `Ctrl+C` 停止。如果服务在后台运行，先用 `lsof` 查看 PID，再用 `ps -p <PID> -o command=` 确认对应的是本项目的 `kindle-lan-test/server.py`，然后用 `kill <PID>` 停止该进程。端口被其他服务占用时，改用空闲端口并按新的终端输出访问。

## 服务接口

| 请求 | 响应 |
| --- | --- |
| `GET /` | `200`，UTF‑8 页面，内嵌 `/dash.png`。 |
| `GET /dash.png` | `200`，`1072 × 1448`、8 位灰阶 PNG：三个 Agent 的运行状态、上次活动时间和最近事件，每次请求实时检测。 |
| 其他 `GET` 路径 | `404`。工作区文件不会通过这个服务公开。 |

页面和图片都发送禁止缓存的响应头，便于手动刷新验证。服务只绑定传入的本地地址，当前用于可信局域网。

## 看板数据从哪来

| 数据 | 来源 |
| --- | --- |
| 运行中 / 未运行 | 进程检测：ZCode（App 或 CLI 会话）、Codex（桌面或 `codex` CLI）、DSH（DeepSeek Harness） |
| 在干什么 | 各家的本地会话记录，只读、实时解析：ZCode 会话库（`~/.zcode/cli/db`：会话标题、活跃会话数、最近结果）；Codex rollout 事件流（`task_started`/`task_complete`：任务进行中/最近完成、最近一条指令）；DSH 会话流（项目名、上一轮完成/失败与时间） |
| 最近事件 | `kindle-lan-test/events.jsonl`，用 `tools/agent-event.sh` 记录，保留 24 小时。例如：`sh tools/agent-event.sh codex done "修复完成"` |

以上全部在 Kindle 每次取图时实时检测，不需要后台进程。

## 在 Kindle 上运行看板测试（已完成）

实施计划第 3 步用过两个资料库入口做验证：`Dashboard Test`（单次取图并显示）和 `JB Verify`（越狱状态检查）。两者已于 2026‑12‑01 从资料库移除，只保留 `Start Dashboard`，需要时可从项目里恢复：`Dashboard Test.sh` 在备份的安装包里，`jb-verify.sh` 在 [tools/jb-verify.sh](tools/jb-verify.sh)，拷到 Kindle 的 `documents/` 即可。

当时的验证结论：Wi‑Fi 已连接时取图 1 秒、整屏显示正确、脚本以 `root` 运行。Wi‑Fi 关闭时脚本等 30 秒后放弃，画面空白。

安装和配置的现行做法（改动配置或升级时同样适用）：

1. 在 Mac 上启动服务，地址见「用浏览器查看测试图」一节。
2. Kindle 接上 Mac，在 USB 驱动器模式下安装：

   ```bash
   sh tools/deploy-dashboard.sh --eject
   ```

   脚本会校验安装包，把 `dashboard/` 和资料库脚本拷到 Kindle，逐个文件回读比对，移除旧的测试入口，最后弹出。卷名不是 `KINDLE` 时加 `--kindle <挂载路径>`。

3. 确认 `kindle-device/dashboard/local/env.sh` 里的 `DASH_URL` 是 Mac 当前的地址。Mac 的 IP 变了就改这个文件再重新部署。`--keep-env` 会保留 Kindle 上已有的设置。
4. 拔掉 USB 线，确认 Kindle 连着与 Mac 同一个局域网的 Wi‑Fi，点开 **Start Dashboard**。

运行记录在 Kindle 的 `dashboard/logs/dash.log` 和 `dashboard/battery.log` 里，重新接上 USB 就能在 Mac 上读。`battery.log` 每次刷新记一行：时间、电量、取图结果、Wi‑Fi 开启的秒数（UTC 时间，加 8 小时是北京时间）。

**Wi‑Fi 一定要先连上再点。** 脚本自己开启 Wi‑Fi 的能力有限：实测飞行模式或 Wi‑Fi 关闭时，它等 30 秒就放弃，那一轮画面不更新。失败也会记进日志。

## 越狱后的设备状态

2026 年 11 月 30 日用 WinterBreak2 越狱，当天在设备上运行 `JB Verify` 脚本核对过以下各项。

| 项目 | 已验证的状态 |
| --- | --- |
| 固件和权限 | 固件仍为 `5.16.2.1.1`。`documents` 下的 `.sh` 脚本会进入资料库，点开后以 `root` 运行，输出显示在屏幕上。脚本开头的 `# Name:` 注释是资料库里显示的名称。 [Scriptlets](https://kindlemodding.org/kindle-dev/scriptlets.html) |
| 已装组件 | KMC v2.6.0 位于 `/var/local/kmc`，随附 `fbink` 1.25.0、包管理器 `kpm` 和提权入口 `su`。USB 存储上可见 `libkh/bin/fbink` 和 `documents/JAILBROKEN.txt`，后者写有 `jb.sh v2.6.0` 和 `Winterbreak2 Jailbreak`。 |
| 系统更新 | `otaupd` 和 `otav3` 已改名为 `.bck`，不再运行，固件不会自动更新。 |

使用时有几点与越狱前不同。

- **恢复出厂不要直接做。** 越狱改写了恢复出厂脚本，官方建议重置前先问社区。 [Recovering From a Reset](https://kindlemodding.org/jailbreaking/faq/recovering-from-a-reset.html) · [Unjailbreaking Your Kindle](https://kindlemodding.org/jailbreaking/faq/unjailbreaking.html)
- **Kindle 不经过 Mac 的代理。** Mac 上的 Clash 代理只对 Mac 自己生效。当前 Wi‑Fi 下 Kindle 能直连 `kindlemodding.org`；`github.com` 直连超时，`kpm` 安装包下载失败时，换一个能直连 GitHub 的网络再试。
- **USB 读取卡住时先重新插拔。** Kindle 接在显示器或扩展坞那一路 USB‑C 口时，Mac 上出现过存储停止响应，重新插拔后恢复。
- **弹出被拒时先强制卸载。** `diskutil eject` 偶尔会被系统的 loginwindow 挡住：先 `diskutil unmount force <挂载路径>`，再 `diskutil eject <磁盘>`。
- **需要复查越狱状态时。** 把 [tools/jb-verify.sh](tools/jb-verify.sh) 拷到 Kindle 的 `documents/` 并弹出，在资料库点开（名称 `JB Verify`），再接回 USB 读取根目录的 `jb-verify.log`。该脚本只读取状态，不修改系统；平时不装在设备上。
- **外部资源不可达时用 `backup/`。** 固件、越狱用到的文件、看板客户端和文档都有离线副本。先运行 `sh tools/verify_backup.sh` 校验，再按《越狱记录与离线备份》操作。

## 排查访问问题

| 表现 | 先检查什么 |
| --- | --- |
| Mac 也打不开页面 | 用 `lsof` 确认端口有监听。核对当前 IP 与启动日志是否一致。如果 IP 已换，使用新地址重启服务，并更新 `kindle-device/dashboard/local/env.sh` 里的 `DASH_URL`。 |
| Mac 能打开，Kindle 打不开 | 确认地址以 `http://` 开头，IP 和端口与 Mac 一致。用同一 Wi‑Fi 下的手机测试同一地址，区分 Kindle 问题和局域网设备间访问问题。 |
| 页面能打开，但图片空白 | 直接打开 `/dash.png`。如果仍打不开，在 Mac 上检查服务终端或日志中对应的请求状态。 |
| 画面有内容，但时间不变 | 等几秒后手动刷新，或在 `/dash.png` 后加不同的查询参数，例如 `/dash.png?t=2`，再查看生成时间。 |
| 点开 Start Dashboard 后很快弹回资料库 | 看 Kindle 上的 `dashboard/logs/dash.log`：若反复出现 `Couldn't arm our own RTC alarm`，说明 RTC 闹钟被别的进程占用，脚本退化为醒着计时（画面仍按计划刷新，但电源键无效），此时用长按电源键 40 秒退出。点开瞬间没反应则看 `dash.log` 有没有新记录，没有说明脚本没跑起来。 |
| 原装界面异常、书打不开、弹「应用程序错误」 | 多半是看板停启或进程冻结后，`documents/` 里积累了崩溃收集文件（两种命名：`cvm_*` / `KPPMainAppV2_*` 开头，或日期开头如 `Dec_01_…`），被资料库索引后诱发连锁崩溃（2026‑12‑01 实测：原装界面连崩三次）。接上 USB 跑一次 `tools/deploy-dashboard.sh` 会自动清掉它们，再重启一次设备即可恢复。当时的报告存档在 [diagnostics/](diagnostics/2026-12-01-framework-crashes)。 |
| 看板停在旧画面 | 先确认 Mac 仍开机，服务也在监听。用浏览器打开 `/dash.png` 排查 Mac 一侧；Mac 正常而 Kindle 不刷新时，看 Kindle 上 `dashboard/logs/` 里的日志。 |

## 低功耗阶段和恢复

低功耗循环用同一个客户端，通过资料库里的 **Start Dashboard** 启动。它会停掉原装界面，按计划唤醒、联网、取图、再次休眠。当前刷新间隔为 **5 分钟**（2026‑12‑01 定，改 `kindle-device/dashboard/local/env.sh` 的 `INTERVAL_MINUTES`；估计每天 ~9% 电）。测试中暂时断开图片源，确认服务恢复后 Kindle 会继续刷新。 [低功耗看板项目](https://github.com/pusi77/kindle-dash-pw3)

退出和恢复的方式，来自我们给 `dashboard/dash.sh` 和 `dashboard/start.sh` 打的补丁：

- **退出**：休眠中按一下电源键，约半分钟内恢复原装界面并结束循环，日志记一行 `exiting on manual wake`。2026‑12‑01 已在设备上验证过两次。
- **休眠中插线也会退出。** 充电器或电脑都会唤醒休眠中的看板并触发退出；接电脑时顺带进入 USB 驱动器模式，可以直接读日志。
- **边充电边显示：可以，但退出先拔电。** 充电时设备不真正休眠（充电中尝试休眠失败曾引发一次自动重启，2026‑12‑01 起已禁止），期间按电源键无效；拔掉充电器，等它进入休眠后按电源键即可退出。
- **休眠失败会安全退出。** 闹钟布防或休眠写入一旦失败，看板直接恢复原装界面并退出（日志记 `Couldn't arm our own RTC alarm` 或 `Suspend failed`），不再带病运行；重点一次 Start Dashboard 即可继续。
- **每轮约 30 秒的醒着窗口（取图和等待期）听不见电源键**，这个窗口内接电脑也会硬终止循环：界面会停在最后一帧、触摸无反应，长按电源键 40 秒重启恢复。休眠中接电脑则会干净退出并进入 USB 模式。等画面静止超过一分钟再操作。
- **启动时不再弹「应用程序错误」。** 原版在脚本宿主还没退干净时就停掉原装界面，系统会闪一个报错框再看板才出现；现在启动前先等 3 秒。循环每轮和退出前还会自动清扫崩溃报告文件，2026‑12‑01 那种连锁崩溃不会再积累。
- **「bug 收集」弹窗已关闭。** 越狱为开放调试功能给设备打了调试标记，每次停原装界面都会触发系统收集崩溃信息并弹一个「正在收集调试信息」的框。部署脚本会在 Kindle 根目录维护两个空标记文件 `DISABLE_CORE_DUMP` 和 `DISABLE_CORE_DUMP_ALERT` 关闭它——这是崩溃收集器自身认可的开关，删掉文件即恢复默认。代价是真崩溃时不再生成报告文件。 [MobileRead 讨论](https://www.mobileread.com/forums/showthread.php?t=365536)
- **兜底**：长按电源键约 40 秒重启。重启后看板不会自动启动，设备回到原装界面。

判断规则：休眠中比闹钟提前 30 秒以上醒来即视为手动唤醒。容差可在 `kindle-device/dashboard/local/env.sh` 里用 `WAKE_EXIT_TOLERANCE` 调整，设为 0 关闭。`start.sh` 启动前会核对 `dash.pid` 里的进程号确实还是看板，强停后的残留不会再挡住启动。

遇到设备异常时，先判断能否进入原装首页以及 Mac 能否识别 USB。普通界面卡死时可按亚马逊的重启方法处理。若设备正在更新，保持供电并等待更新结束。反复重启或同时失去 USB 识别时，按实施计划的恢复分支处理。 [亚马逊重启说明](https://digprjsurvey.amazon.com/csad/help/node/G9WDGDTCSDQMSU7Z) · [实施与恢复计划](Kindle-PW3-无线墨水屏实施与恢复计划.md#失败后的恢复)

## 致谢

- [pusi77/kindle-dash-pw3](https://github.com/pusi77/kindle-dash-pw3)：设备端看板客户端。RTC 定时唤醒、Wi-Fi 循环、休眠等核心机制全部来自它；本项目对其 `dash.sh` / `start.sh` 打了补丁（见 `kindle-device/dashboard/`）：休眠被提前唤醒即安全退出、闹钟布防校验、失败即退出、崩溃残留自动清扫。
- [KindleModding](https://kindlemodding.org/) 社区：越狱方案与文档；上游 [pascalw/kindle-dash](https://github.com/pascalw/kindle-dash)。

## 许可证

[MIT](LICENSE)。`backup/`（第三方固件与发布包的本地存档）和 `diagnostics/`（本机崩溃报告）不随仓库分发。
