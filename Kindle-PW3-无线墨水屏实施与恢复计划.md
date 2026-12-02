# Kindle PW3 无线墨水屏实施与恢复计划

把闲置 Kindle 改成一块靠电池运行的桌面状态屏，通过 Wi‑Fi 显示 Agent 工作状态和系统消息。实施以现有亚马逊固件为基线，设备端负责定时唤醒、取图、刷屏和再次休眠，Mac 负责收集消息和排版。

## 设备基线

| 项目 | 已确认和待验证事项 |
| --- | --- |
| 型号 | Kindle Paperwhite 第 7 代（PW3，2015 年 Wi‑Fi 版），USB 序列号前缀 `G090G1` |
| 固件 | USB 卷报告 `5.16.2.1.1 (409747 002)`。亚马逊为这一机型列出的最新版是 `5.16.2.1.1`。实施以该版本为准。 [亚马逊固件列表](https://digprjsurvey.amazon.com/csad/help/node/GKMQC26VQQMM8XSW?theme=light) |
| 第三方程序运行权限 | 已越狱并验证。2026‑11‑30 用 WinterBreak2 v1.1.0 触发，设备运行 jb.sh v2.6.0，越狱后固件仍为 `5.16.2.1.1`。`documents` 下的 `.sh` 脚本点开即以 `root` 运行，`fbink` 1.25.0 已随 KMC 安装。 [WinterBreak2](https://kindlemodding.org/jailbreaking/WinterBreak2) · [Scriptlets](https://kindlemodding.org/kindle-dev/scriptlets.html) · [同型号看板实测项目](https://github.com/estcarisimo/paperwhite-weather#architecture) |
| 显示和休眠 | 使用 `1072 × 1448` 灰阶 PNG，设备上已有 `fbink` 1.25.0 可用。看板客户端采用 kindle-dash-pw3 v0.3.0，通过资料库脚本启动，不需要 KUAL。上游只在 `5.11.1.1` 上实测，当前固件上的取图、自动唤醒和电池表现以本机测试为准。 [低功耗看板项目](https://github.com/pusi77/kindle-dash-pw3) |

## 准备与实施

1. **建立原系统基线。** 给 Kindle 充电，确认能进入首页、触摸可用、Mac 能识别 USB 存储卷。记录设备信息中的固件版本和起始电量。准备可靠的充电头、支持数据传输的线和 Kindle 能加入的局域网。
2. **确认实施前提。** 设备端看板需要已有的第三方程序运行权限。确认重启后能进入原装首页、固件版本仍是 `5.16.2.1.1`，并能启动一个独立的第三方程序。这一阶段的交付物是一次实际启动验证。已于 2026‑11‑30 完成：越狱后重启进入原装首页，固件版本未变，`kindle-device/documents/jb-verify.sh` 在设备上以 `root` 运行并启动了 `fbink`。
3. **先跑通单次无线取图。** Mac 在局域网提供一张带时间戳的 `1072 × 1448` 灰阶 PNG，例如通过 `/dash.png` 提供。先用同一 Wi‑Fi 下的另一台设备访问，确认图片可以取到。Kindle 配置该地址，拔掉 USB 后运行项目的 `Dashboard Test`，核对字迹、方向和时间戳，再退出检查原装首页。 [看板安装与配置](https://github.com/pusi77/kindle-dash-pw3#install) 2026‑11‑30：安装脚本 `tools/deploy-dashboard.sh` 已就绪并在 FAT32 镜像上测过；`Dashboard Test` 换成了画完停留 20 秒的版本，原版画完立即退出，来不及看清画面。待在设备上运行，操作步骤见 [README](README.md#在-kindle-上运行看板测试已完成)。已完成（2026‑11‑30）：首次尝试时 Wi‑Fi 关着，脚本等 30 秒后放弃、画面空白；开启 Wi‑Fi 后 `Dashboard Test` 取图并整屏显示成功，`battery.log` 记录 `fetch=ok wifi_s=1`、电量 99%。
4. **再验证低功耗循环（当前步骤）。** 第一轮用电池供电，手动启动看板，每 `15` 分钟刷新。至少看见三次连续的「休眠 → 唤醒 → 重连 Wi‑Fi → 取新图 → 休眠」，并实际验证一次停止看板后返回首页。期间让 Mac 短暂离线，确认 Kindle 保留上次画面，服务恢复后可在后续轮次自动追上。 [看板唤醒机制](https://github.com/pusi77/kindle-dash-pw3#what-changed-compared-to-upstream) · [停止看板](https://github.com/pusi77/kindle-dash-pw3#stop--recover) 运行期间不要把 Kindle 接到电脑上，电脑会把它切到 USB 驱动器模式并终止循环。退出机制：`kindle-device/dashboard/` 下的补丁——休眠中被提前唤醒（比闹钟提前 30 秒以上，无论按电源键还是插上充电器/电脑）即恢复原装界面并退出。2026‑12‑01 已在设备上验证两次，「实际验证一次停止看板后返回首页」已达成，长按 40 秒重启只作兜底；`start.sh` 也会核对残留的进程号，强停后不再挡住下次启动。充电中不真正休眠（一次充电休眠失败引发了自动重启，现已禁止）；布防或休眠失败时看板安全退出而不带病运行。同日电池实机验证通过：连续三轮「休眠 → 按点唤醒 → 重连 Wi‑Fi → 取图 → 再休眠」，两轮唤醒准点（17:00、17:15），退出后回到原装主页。Mac 短暂离线一轮与整日耗电测量待补。
5. **接入真实事件。** 先接一条 Codex 状态和一条备份或构建结果。屏上按「需要处理、正在运行、最近结果」排版，保留事件时间和最近取图时间。Codex 桌面端先验证 Hooks 覆盖的事件。脚本启动的 Codex 可读取 `codex exec --json` 的开始、结束和失败事件。把「本轮结束」和任务来源明确报告的「任务完成」分别显示。 [Codex Hooks](https://learn.chatgpt.com/docs/hooks) · [Codex JSON 事件](https://learn.chatgpt.com/docs/non-interactive-mode#make-output-machine-readable) 2026‑12‑01 第一版上线：看板显示 zcode / codex / dsh 三个 Agent 的运行状态与上次活动时间（进程 + 状态目录检测，零配置、取图时实时算）；「最近事件」区已就绪（`tools/agent-event.sh` 写 `kindle-lan-test/events.jsonl`），待接 Codex Hooks 与任务脚本，系统消息以 `system` 事件呈现。
6. **调到实际使用节奏。** 2026‑12‑01 定为每 `5` 分钟刷新（`INTERVAL_MINUTES=5`）。按此间隔记录一个工作日的电量、成功刷新次数和最长延迟，用相同工作时段的数据判断充电频率能否接受。紧急消息继续由 Mac 通知。

## 失败后的恢复

恢复顺序以**能否进入原装首页**和**Mac 能否识别设备**为判断依据。若 Kindle 正显示系统更新进度，保持供电并等更新结束，再判断启动状态。

| 表现 | 处理 | 恢复判据 |
| --- | --- | --- |
| 能进原装首页，但第三方程序打不开 | 暂停看板部署。正常重启一次，核对版本、触摸和 USB。需要复查越狱状态时把 `tools/jb-verify.sh` 拷到 Kindle 的 `documents/` 运行。 | 原装首页和设置可访问，能正常重启，`JB Verify` 能运行。 |
| 看板能显示，但时间戳一直不变 | 先从同一 Wi‑Fi 的另一台设备请求 PNG。若图片正常，再看 Kindle 上 `dashboard/logs/dash.log` 里 Wi‑Fi 重连和取图的记录，区分单次取图与休眠唤醒问题。 | 更新后的图片能在计划轮次出现，Mac 离线恢复后能重新刷新。 |
| 卡在一帧或触摸无响应 | 看板运行时原装界面是停掉的，画面不随触摸变化属于正常。要退出看板，长按电源键约 `40` 秒重启，重启后看板不会自动启动。不是在看板运行中，按亚马逊说明长按电源键约 `40` 秒后松开，观察指示灯和启动画面。 | 设备能回到原装首页。停留的墨水屏画面只作为线索，结合指示灯和 USB 识别判断。 [亚马逊重启说明](https://digprjsurvey.amazon.com/csad/help/node/G9WDGDTCSDQMSU7Z) |
| 反复重启或进不了首页，但 Mac 能识别 USB | 记录 USB 显示为设备还是可挂载存储卷，以及是否反复断连。停止部署和反复启动。根据启动表现向 Kindle 支持或维修人员确认恢复办法。 | 能连续启动并停留在原装首页，USB 连接稳定。 |
| 进不了首页，Mac 也识别不到设备 | 用可靠的充电头和线排除供电问题，换已验证能传数据的线和端口，再按官方方法重启一次。仍无反应时，进入维修诊断。 | 至少重新出现充电指示、启动画面或 USB 枚举之一，再按新表现选择恢复路径。 |

### 恢复出厂与官方更新

**恢复出厂适用于还能进入设置、需要重置用户环境的情况。** 它会解除账号注册并清除本地内容，恢复系统权限或回滚系统级改动仍需单独确认。 [亚马逊恢复出厂说明](https://digprjsurvey.amazon.com/csad/help/node/G4EWAYLEKM2UGFAC)

**越狱后不要直接恢复出厂。** 越狱改写了设备上的恢复出厂脚本，它会先把已停用的更新程序改回原名。官方建议在越狱设备上重置前先向社区确认，撤销越狱另有专门流程。 [Recovering From a Reset](https://kindlemodding.org/jailbreaking/faq/recovering-from-a-reset.html) · [Unjailbreaking Your Kindle](https://kindlemodding.org/jailbreaking/faq/unjailbreaking.html)

**官方手动更新依赖设备仍能进入设置并启动更新。** 如果恢复路径确实需要官方更新，只选亚马逊列表中 **Kindle Paperwhite (7th Generation)** 的固件包。该固件包已备份在 `backup/firmware/`，来源与校验值见《越狱记录与离线备份》。官方文档说明的是安装更新，当前版本的同版重装能力尚未验证。 [亚马逊手动更新说明](https://digprjsurvey.amazon.com/csad/help/node/GFAE5G5UGCYA25DW)

## 交付验收

- 固件仍为 `5.16.2.1.1`，原装首页、触摸和正常重启通过测试。
- 拔掉 USB 后，连续三轮自动唤醒并取到新图。Mac 短暂离线恢复后，Kindle 能继续更新。
- 至少一条真实 Codex 状态和一条系统消息已在屏幕上核对，时间戳可辨认。
- 手动停止看板可以返回原装首页。已记录工作日耗电和实际刷新延迟，供确定最终刷新间隔。
