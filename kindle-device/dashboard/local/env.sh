#!/bin/sh
# shellcheck disable=SC2034  # variables are used by dash.sh, which sources this file
# 本项目的看板设置，由 Kindle 上的 dashboard/dash.sh 读取。KEY=value 形式，
# 在下一次启动看板时生效。这是项目里的正本，部署时会覆盖 Kindle 上的同名文件。

# Mac 上看板服务的地址。换成你 Mac 当前的局域网 IP（示例地址不会通）。
DASH_URL="http://192.168.1.10:8765/dash.png"

# 每 N 分钟刷新一次。N 必须能整除 60（1,2,3,4,5,6,10,12,15,20,30），或者为 60。
# 2026-12-01 定为 5：状态最多延迟 5 分钟，估计每天 ~9% 电。
INTERVAL_MINUTES=5

# 刷新时段，本地时间的小时，cron 写法。时段之外显示 sleeping.png，并一觉睡到下一个时段开始。
# "7-22" 表示 07:00 到 22:45 之间按间隔刷新。
ACTIVE_HOURS="7-22"

# ACTIVE_HOURS 使用的时区。设备时钟本身保持 UTC。
TIMEZONE="Asia/Shanghai"

# 每 N 次更新做一次整屏闪烁刷新，减轻残影。
FULL_DISPLAY_REFRESH_RATE=4

# 休眠中比闹钟提前这么多秒以上醒来（按电源键或插上充电器/电脑），退出循环回到原装界面。
# 想边充电边显示，先插好电再启动看板。设为 0 关闭该功能。
#WAKE_EXIT_TOLERANCE=30

# 以下为可选项，保持注释即不启用。

# 服务端需要令牌时填写，会以 "Authorization: Bearer <token>" 请求头发送。
#DASH_TOKEN=""

# 用完整的 cron 表达式覆盖 INTERVAL_MINUTES 和 ACTIVE_HOURS，例如工作日每半小时：
#REFRESH_SCHEDULE="*/30 7-22 * * MON-FRI"
