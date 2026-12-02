# Kindle PW3 越狱记录与离线备份

记录 2026‑11‑30 这台 Kindle Paperwhite 3 的越狱过程和验证证据，并说明 `backup/` 里保存了哪些外部文件、怎么校验，以及外部资源不可达时怎么重做。越狱后的设备状态见 [README](README.md#越狱后的设备状态)。

## 设备与结果

| 项目 | 内容 |
| --- | --- |
| 型号 | Kindle Paperwhite 3（第 7 代，2015 Wi‑Fi 版），平台代号 `kindlepw2`，序列号前缀 `G090G1` |
| 固件 | 越狱前后都是 `5.16.2.1.1 (409747 002)`，是该机型的最后一个固件版本 |
| 方法 | WinterBreak2 v1.1.0 触发，设备上运行 `jb.sh` v2.6.0 |
| 结果 | 成功。USB 上的标记和设备上的实际运行都已核对 |

## 备份了什么

全部在 `backup/` 目录下，目录说明见 [backup/README.md](backup/README.md)。**`backup/` 与 `diagnostics/` 都是本地存档，不随开源仓库分发**（后者含设备序列号与个人阅读记录）；开源使用时需按本文档的来源与校验值自行下载。

### 官方原厂固件

| 项目 | 内容 |
| --- | --- |
| 文件 | `backup/firmware/update_kindle_all_new_paperwhite_5.16.2.1.1.bin`，258 MB |
| 格式 | 文件头 `SP01`，Kindle 官方更新包的签名封装 |
| 来源 | [亚马逊固件列表页](https://www.amazon.com/gp/help/customer/display.html?nodeId=GKMQC26VQQMM8XSW)上此机型的按钮指向 `amazon.com/update_Kindle_Paperwhite_7th_Gen`，再以 301 跳转到 `s3.amazonaws.com/firmwaredownloads/`，全程 HTTPS |
| SHA‑256 | `e72dc88dc1b61406d0ef2c3ab65604a1e257eba3e140e8e02ba10737a808d869` |
| 凭证 | 同目录的 `SOURCE.txt` 记录了完整链路、服务器响应头和另外三种哈希；`amazon-firmware-page-2026-11-30.html` 是当时的页面原文 |

亚马逊没有公布官方校验值，也没有找到独立来源可以交叉比对。这份文件的可信度来自上面的链路。包内带有亚马逊的数字签名，可用 KindleTool 验证，本次没有做。

### 越狱用到的文件

| 文件 | 版本 | SHA‑256 | 怎么核对过 |
| --- | --- | --- | --- |
| `jailbreak/winterbreak2/v1.1.0/wb2.zip` | v1.1.0 | `9e859709…d04cfdf` | 与 GitHub 发布页公布的 digest 一致 |
| `jailbreak/winterbreak2/v1.1.0/extracted/winterbreak2/dialoger.html` | v1.1.0 | `9d42a3c8…7a6bbd5` | 由上面的压缩包解出，与拷到 Kindle 上的那份一致 |
| `jailbreak/jb.sh/v2.6.0/jb.sh` | v2.6.0 | `6af19734…16c3420` | 脚本部分与源码快照重建的结果逐字节一致 |
| `jailbreak/jb.sh/v2.6.0/kmc-payload/` | v2.6.0 | 见 `checksums.sha256` | 从 `jb.sh` 内嵌载荷解出，是装进设备 `/var/local/kmc` 的那批文件 |
| `jailbreak/winterbreak2/v1.0.0/wb2.zip` | v1.0.0 | `932ff113…b2ae2e2` | 与 GitHub digest 一致。旧版流程，v1.1.0 已不需要其中的其他文件 |
| `jailbreak/winterbreak/v2.1.0/WinterBreak.tar.gz` | v2.1.0 | `dc04fff5…09eb850d` | 与 GitHub digest 一致。备用方案 |
| `jailbreak/winterbreak/v1.7.0/WinterBreak.tar.gz` | v1.7.0 | `e947c57e…e2ff391` | GitHub 对这个旧资产没有公布 digest，只核对了大小 |
| `jailbreak/trigger/wb2.html` | 2026‑11‑30 抓取 | 见 `checksums.sha256` | `penguins184.xyz/wb2` 的页面原文 |
| `jailbreak/trigger/wb2p-response-headers.txt` | 2026‑11‑30 抓取 | 见 `checksums.sha256` | `penguins184.xyz/wb2p` 的响应头原文，触发逻辑在 `Content-Disposition` 的文件名里 |

完整的哈希都在 `backup/checksums.sha256` 和 `backup/upstream-digests.sha256` 里。

### 源码快照

| 仓库 | 版本 | commit |
| --- | --- | --- |
| KindleModding/jb.sh | v2.6.0 | `4f88a1f8` |
| KindleModding/Winterbreak2 | v1.1.0 | `40a14252` |
| KindleModding/WinterBreak | v2.1.0 | `6791d07f` |
| KindleModding/sh_integration | master | `adb7ef5c` |
| KindleModding/kindlemodding.github.io（wiki 源码） | main | `2b7a091c` |
| pusi77/kindle-dash-pw3（看板客户端） | main | `87279e1c` |
| estcarisimo/paperwhite-weather（同机型案例） | main | `0b424e77` |

完整 commit、文件大小和哈希见 `backup/sources/SOURCES.txt`。源码快照只用于追溯，运行时不需要。

### 文档镜像

`backup/docs/kindlemodding.org/` 是 KindleModding wiki 在 2026‑11‑30 的全站镜像，共 143 个页面、92 张图片，链接已改为本地路径，用浏览器打开其中的 `index.html` 即可离线阅读。镜像时有 4 个链接返回 404，都是网站自己指向旧地址的失效链接。

与这次越狱和日后恢复最相关的页面：

| 用途 | 镜像内路径 |
| --- | --- |
| 本次使用的方法 | `jailbreaking/WinterBreak2/index.html` |
| 备用方法 | `jailbreaking/WinterBreak/index.html` |
| 选哪种方法 | `jailbreak-wizard.html`、`kindle-hacking/models-table.html` |
| 在 Kindle 上运行脚本 | `kindle-dev/scriptlets.html` |
| 越狱之后 | `jailbreaking/whats-next/index.html`、`jailbreaking/whats-next/installing-homebrew.html` |
| 恢复、重置、撤销越狱 | `jailbreaking/faq/kindle-recovery.html`、`jailbreaking/faq/recovering-from-a-reset.html`、`jailbreaking/faq/unjailbreaking.html` |
| 手动下载固件 | `firmware-and-flashing/downloading-updates.html` |
| 调试命令 | `kindle-hacking/debug-commands.html` |

`backup/docs/github-issues/` 保存了 [WinterBreak issue #63](https://github.com/KindleModding/WinterBreak/issues/63) 的原文，其中记录了同机型、同固件上两种方法的结果。

### 看板客户端

| 文件 | 版本 | SHA‑256 | 怎么核对过 |
| --- | --- | --- | --- |
| `dashboard/kindle-dash-pw3/pw3-v0.3.0/kindle-dash-pw3-v0.3.0.tgz` | pw3‑v0.3.0 | `969f2402…b9e5a4` | 与 GitHub 发布页公布的 digest 一致 |
| `dashboard/kindle-dash/upstream-v1.0.0-beta.4/kindle-dash-v1.0.0-beta.4.tgz` | v1.0.0‑beta.4 | `3bdf2626…fa76889` | GitHub 没有公布 digest。其中的 `next-wakeup` 与上面安装包里的是同一个文件 |

第一个是设备端看板客户端的安装包，由 `tools/deploy-dashboard.sh` 安装。它是最新一个附带安装包的版本，更新的 v0.4.0 在 GitHub 上没有安装包。来源与说明见 `backup/dashboard/SOURCE.txt`。

### Mac 端依赖

`backup/mac/wheels/pillow-12.1.1-cp311-cp311-macosx_11_0_arm64.whl` 是 [server.py](kindle-lan-test/server.py) 依赖的 Pillow，对应 Python 3.11 和 Apple 芯片。`backup/mac/requirements.txt` 固定了版本。离线安装：

```bash
python3 -m pip install --no-index --find-links backup/mac/wheels -r backup/mac/requirements.txt
```

Python 3.11.9 本身和 macOS 自带的字体没有备份。

### 工具

读写备份的工具放在项目的 `tools/` 目录，不放在备份里。

| 文件 | 用途 |
| --- | --- |
| [tools/verify_backup.sh](tools/verify_backup.sh) | 按 `checksums.sha256` 和 `upstream-digests.sha256` 校验整个备份 |
| [tools/offline_trigger.py](tools/offline_trigger.py) | 在局域网内重放 WinterBreak2 的触发页面，并提供备份的 `jb.sh`。**没有在 Kindle 上实测过** |

## 校验备份

在项目根目录执行：

```bash
sh tools/verify_backup.sh
```

输出“备份完整”表示所有文件与备份时一致。固件有 258 MB，校验需要几秒。

## 越狱过程

以下是在 2026‑11‑30 实际执行的步骤。

1. **核对设备。** USB 存储里 `system/version.txt` 的内容是 `Kindle 5.16.2.1.1 (409747 002)`；USB 序列号前缀 `G090G1` 对应型号表里的 Paperwhite 3 Wi‑Fi 版；剩余空间 2.6 GiB；根目录没有越狱残留，也没有 `*.bin`。
2. **选定方法。** 固件低于 5.16.4，在 WinterBreak2 支持范围内，而且不需要注册亚马逊账号。同机型同固件上，原版 WinterBreak 有人失败，WinterBreak2 成功。
3. **准备触发文件。** 下载 `wb2.zip` v1.1.0，SHA‑256 与 GitHub digest 一致。压缩包里只有 `winterbreak2/dialoger.html` 一个文件。
4. **审阅将要以 root 运行的脚本。** `dialoger.html` 只有一段脚本，让系统服务执行 `curl -L https://kindlemodding.org/jb.sh | JB_HEADER="Winterbreak2 Jailbreak" sh`。取回 `jb.sh` v2.6.0，读完约 415 行逻辑，并把内嵌载荷解出来读了其中的全部 shell 脚本。7 个 ARM 二进制没有审。
5. **确认网络。** Mac 的流量走本机 Clash 代理，Kindle 不走。关掉代理后测试，`penguins184.xyz` 和 `kindlemodding.org` 都能直连，也都支持 TLS 1.2。
6. **把触发文件放到 Kindle。** 用 `cp -X` 拷到根目录的 `winterbreak2/dialoger.html`，回读 SHA‑256 一致，删掉 macOS 生成的 `._` 伴生文件，然后 `diskutil eject` 弹出。
7. **在 Kindle 上触发。** 拔掉 USB 线，连接 Wi‑Fi，打开体验版网页浏览器，访问 `https://penguins184.xyz/wb2`，点 **Jailbreak**。屏幕出现日志，结尾是 `Restarting Kindle`，设备自动重启。
8. **验证。** 见下一节。
9. **收尾。** 删除 Kindle 上的 `winterbreak2/` 和验证日志；`jb-verify.sh` 当时留在资料库里（名称 `JB Verify`），2026‑12‑01 起移回项目的 `tools/jb-verify.sh`，需要复查时再拷回设备。

过程中有一次意外：Kindle 接在显示器或扩展坞那一路 USB‑C 口时，Mac 上读取它的存储卡住了几分钟，那个口同时在反复重试 DisplayPort 连接。拔下重新插上后恢复，没有影响设备。

## 验证证据

| 检查 | 结果 | 来源 |
| --- | --- | --- |
| `documents/JAILBROKEN.txt` | 写有 `jb.sh v2.6.0` 和 `Winterbreak2 Jailbreak`。这是 `jb.sh` 重启前写的最后一步 | USB 存储 |
| `libkh/bin/fbink` | SHA‑256 与内嵌载荷解出的 `fbink` 一致，说明设备上运行的就是备份的这份 `jb.sh` | USB 存储，`c023d625…4894a` |
| 固件 | 仍是 `5.16.2.1.1 (409747 002)` | USB 存储 |
| 运行权限 | 验证脚本以 `root`（`uid=0`）运行 | `jb-verify.log` |
| KMC | `/var/local/kmc/version` 为 `v2.6.0` | `jb-verify.log` |
| 系统更新 | `otaupd`、`otav3` 只剩 `.bck` 备份，进程没有在运行 | `jb-verify.log` |
| 越狱公钥 | `/etc/uks/pubdevkey01.pem` 在位 | `jb-verify.log` |
| 第三方程序 | `fbink` 1.25.0 实际启动，识别出 PaperWhite 3 和 1072×1448 的屏幕 | `jb-verify.log` |

`jb-verify.log` 是 jb-verify.sh（现 [tools/jb-verify.sh](tools/jb-verify.sh)）在设备上运行后的输出，副本在 [kindle-device/jb-verify-2026-11-30.log](kindle-device/jb-verify-2026-11-30.log)。

## 需要重做时

前提是设备固件为 `5.16.2.1.1`、电量充足。先校验备份：

```bash
sh tools/verify_backup.sh
```

### 资源仍在线

与上面的过程相同：

1. 把 `backup/jailbreak/winterbreak2/v1.1.0/extracted/winterbreak2/dialoger.html` 拷到 Kindle 根目录的 `winterbreak2/` 下。用 `cp -X` 拷贝，再执行 `xattr -c` 清除扩展属性，否则 macOS 会在 FAT32 卷上生成 `._` 伴生文件。
2. 回读确认 SHA‑256 是 `9d42a3c8…7a6bbd5`，然后弹出 Kindle。
3. 在 Kindle 上访问 `https://penguins184.xyz/wb2`，点 **Jailbreak**，等它自动重启。
4. 按上面的证据表验证。

### 触发网站不可达

触发部分不是文件，而是 `penguins184.xyz` 返回的一个 HTTP 响应。它的原文已抓取在 `jailbreak/trigger/`，`offline_trigger.py` 能在局域网内重放它，并提供备份的 `jb.sh`。**这条路没有在 Kindle 上实测过。**

1. 在 Mac 上启动服务，`<局域网 IP>` 换成 Mac 当前的地址：

   ```bash
   python3 -I tools/offline_trigger.py --bind <局域网 IP> --port 8766
   ```

2. 生成离线版的 `dialoger.html`，放到 Kindle 根目录。它只把取脚本的地址从 `kindlemodding.org` 换成了这个服务，其余与原版逐字节相同：

   ```bash
   python3 -I tools/offline_trigger.py --write-dialoger /Volumes/KINDLE/winterbreak2/dialoger.html --server <局域网 IP> --port 8766
   diskutil eject /Volumes/KINDLE
   ```

3. Kindle 连上与 Mac 同一个局域网的 Wi‑Fi，不需要外网。在体验版网页浏览器打开 `http://<局域网 IP>:8766/wb2`，点 **Jailbreak**。
4. Mac 端的服务日志里如果出现 Kindle 对 `/jb.sh` 的请求，说明触发和取脚本这两步都走通了。之后按证据表验证。

在已经越狱且版本一致的设备上，`jb.sh` 检测到已越狱会直接退出，不会重启，所以这一条也可以在当前设备上用来单独验证触发链路。

### 备用方法

WinterBreak2 不起作用时，换原版 WinterBreak，见 `backup/docs/kindlemodding.org/jailbreaking/WinterBreak/index.html`。它需要 Kindle 已注册亚马逊账号，发布包在 `backup/jailbreak/winterbreak/`。不要把两套方法的残留文件混在一起用。

## 没有纳入备份的内容

| 内容 | 说明 |
| --- | --- |
| KPM 软件包和仓库 | KOReader 等没有用到，也没有备份。`kpm` 本体在 `kmc-payload/` 里 |
| FBInk、KPM 的源码 | 设备上用的是 `kmc-payload/` 里的二进制，源码没有备份 |
| KindleTool | 验证固件签名、解包固件时需要，没有备份 |
| 设备分区的完整镜像 | 需要在设备上以 root 导出，本次没有做 |
| Kindle 上的个人数据 | 书籍和设置不在备份范围内 |
| Python 运行时和字体 | Mac 端的 Python 3.11.9 与系统字体没有备份 |
