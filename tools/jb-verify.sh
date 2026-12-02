#!/bin/sh
# Name: JB Verify
# Author: kindle dashboard project
# 只读检查越狱状态：不修改系统，只把结果写到 USB 存储根目录的 jb-verify.log。
# 放进 Kindle 的 documents 目录，在资料库中点开即可运行。

LOG=/mnt/us/jb-verify.log

run() {
    echo ""
    echo "\$ $1"
    {
        echo ""
        echo "\$ $1"
    } >> "$LOG"
    # shellcheck disable=SC2086  # 这里需要按参数展开命令
    $1 2>&1 | tee -a "$LOG"
    return 0
}

{
    echo "=== jb verify: $(date) ==="
    echo "id: $(id)"
} | tee "$LOG"

run "cat /var/local/kmc/version"
run "cat /var/local/jailbreak.txt"
run "ls -l /var/local/mkk"
run "ls -l /usr/bin/otaupd* /usr/bin/otav3*"
echo ""
echo "(pidof 下面没有输出 = OTA 进程没有在运行)"
{
    echo ""
    echo "(pidof 下面没有输出 = OTA 进程没有在运行)"
} >> "$LOG"
run "pidof otaupd otav3"
run "ls -l /etc/uks"
run "ls -l /PRE_GM_DEBUGGING_FEATURES_ENABLED__REMOVE_AT_GMC /MNTUS_EXEC"
run "/var/local/kmc/bin/fbink -V"

echo ""
echo "=== done ===" | tee -a "$LOG"
sleep 8
