#!/bin/sh
# 在 FAT32 磁盘镜像上回归测试 tools/deploy-dashboard.sh，不碰真实的 Kindle。
# 在项目根目录执行：sh tools/test-deploy-dashboard.sh
#
# 每次运行会新建一个镜像，挂在一个临时目录上，往里面放一个假的 system/version.txt
# 和旧版本遗留的测试脚本，然后按下面的顺序跑部署脚本并逐项断言。结束时会卸载并删除镜像。
set -u

ROOT=$(cd "$(dirname "$0")/.." && pwd)
DEPLOY=$ROOT/tools/deploy-dashboard.sh

if ! command -v hdiutil >/dev/null 2>&1; then
    echo "需要 macOS 的 hdiutil" >&2
    exit 2
fi

WORK=$(mktemp -d)
MNT=$WORK/kindle
IMG=$WORK/test.dmg
mkdir -p "$MNT"
cleanup() {
    hdiutil detach "$MNT" -quiet 2>/dev/null
    rm -rf "$WORK"
}
trap cleanup EXIT

hdiutil create -quiet -fs "MS-DOS FAT32" -size 96m -volname KINDLETEST -ov "$IMG" || exit 2
hdiutil attach -quiet -nobrowse -mountpoint "$MNT" "$IMG" 2>/dev/null || exit 2
mkdir -p "$MNT/system" "$MNT/documents"
printf 'Kindle 5.16.2.1.1 (409747 002)\n' >"$MNT/system/version.txt"
printf 'fake book\n' >"$MNT/documents/a-book.txt"
# 旧版本部署过的测试入口：部署后应该被移除
printf 'stale\n' >"$MNT/documents/Dashboard Test.sh"
printf 'stale\n' >"$MNT/documents/jb-verify.sh"
# 崩溃收集器的两种命名残留：部署后也应该被移除
printf 'stale\n' >"$MNT/documents/Dec_01_16.48.38_2026.txt"
printf 'stale\n' >"$MNT/documents/cvm_123_002-juno_crash_Dec_01_10.00.00_2026.txt"

pass=0
failed=0
check() {
    if [ "$2" = "$3" ]; then
        pass=$((pass + 1))
        echo "  PASS  $1 ($2)"
    else
        failed=$((failed + 1))
        echo "  FAIL  $1: got '$2', expected '$3'"
    fi
}
# 我们自己的文件在 FAT32 上会有的伴生文件，正常应该一个都不剩
our_sidecars() {
    n=0
    for f in "$MNT/._dashboard" "$MNT/dashboard/._dashboard" "$MNT/dashboard/._local" \
        "$MNT/documents/._Start Dashboard.sh" "$MNT/documents/._Dashboard Test.sh" "$MNT/documents/._jb-verify.sh"; do
        [ -e "$f" ] && n=$((n + 1))
    done
    echo "$n"
}

echo "== 1 首次安装（含清理旧测试入口） =="
out=$(sh "$DEPLOY" --kindle "$MNT" 2>&1)
rc=$?
echo "$out" | sed 's/^/  | /'
check "退出码" "$rc" 0
check "残留的伴生文件" "$(our_sidecars)" 0
check "dash.sh 与项目里的补丁版一致" "$(shasum -a 256 "$MNT/dashboard/dash.sh" | cut -c1-12)" "$(shasum -a 256 "$ROOT/kindle-device/dashboard/dash.sh" | cut -c1-12)"
check "start.sh 与项目里的补丁版一致" "$(shasum -a 256 "$MNT/dashboard/start.sh" | cut -c1-12)" "$(shasum -a 256 "$ROOT/kindle-device/dashboard/start.sh" | cut -c1-12)"
kit_hash=$(tar -xzOf "$ROOT/backup/dashboard/kindle-dash-pw3/pw3-v0.3.0/kindle-dash-pw3-v0.3.0.tgz" ./dashboard/dash.sh | shasum -a 256 | cut -c1-12)
ours_hash=$(shasum -a 256 "$ROOT/kindle-device/dashboard/dash.sh" | cut -c1-12)
check "补丁版与安装包原版不同" "$([ "$ours_hash" != "$kit_hash" ] && echo yes)" "yes"
check "documents 里只剩 Start Dashboard 一个脚本" "$(find "$MNT/documents" -name '*.sh' | wc -l | tr -d ' ')_$(basename "$(find "$MNT/documents" -name '*.sh')")" "1_Start Dashboard.sh"
check "崩溃收集已关闭（两个标记文件）" "$([ -f "$MNT/DISABLE_CORE_DUMP" ] && [ -f "$MNT/DISABLE_CORE_DUMP_ALERT" ] && echo yes)" "yes"
check "日期命名的崩溃残留被移除" "$([ -e "$MNT/documents/Dec_01_16.48.38_2026.txt" ] && echo yes || echo no)" "no"
check "应用名命名的崩溃残留被移除" "$([ -e "$MNT/documents/cvm_123_002-juno_crash_Dec_01_10.00.00_2026.txt" ] && echo yes || echo no)" "no"
check "别人的文件原样保留" "$(ls -A "$MNT/documents" | grep -c -e '^a-book\.txt$')" 1

echo "== 2 --keep-env 保留设备上的设置 =="
python3 -I -c 'import sys; p=sys.argv[1]; s=open(p).read().replace("192.168.1.10","10.0.0.9"); open(p,"w").write(s)' "$MNT/dashboard/local/env.sh"
printf 'junk' >"$MNT/documents/._a-book.txt"
out=$(sh "$DEPLOY" --kindle "$MNT" --keep-env 2>&1)
rc=$?
echo "$out" | grep -E '保留|DASH_URL|没有|失败' | sed 's/^/  | /'
check "退出码" "$rc" 0
check "设备上的设置被保留" "$(grep -c '10.0.0.9' "$MNT/dashboard/local/env.sh")" 1
check "别人的伴生文件原样保留" "$(ls -A "$MNT/documents" | grep -c -e '^\._a-book\.txt$')" 1
check "残留的伴生文件" "$(our_sidecars)" 0

echo "== 3 不带 --keep-env 时以项目里的设置为准 =="
out=$(sh "$DEPLOY" --kindle "$MNT" 2>&1)
rc=$?
check "退出码" "$rc" 0
check "设置被换回项目的版本" "$(grep -c '192.168.1.10' "$MNT/dashboard/local/env.sh")" 1
check "再次部署没有多套一层目录" "$(ls -d "$MNT/dashboard/dashboard" 2>/dev/null | wc -l | tr -d ' ')" 0
check "测试入口没有被重新装回去" "$(ls "$MNT/documents" | grep -c -e 'Dashboard Test' -e 'jb-verify')" 0

echo "== 4 拷坏的文件会被发现 =="
# 用一个假的 shasum 模拟某个文件拷过去以后内容不对。只对设备一侧的路径生效，
# 否则暂存目录和设备两侧的哈希会变成同一个错值，反而检不出来。
FAKEBIN=$WORK/bin
mkdir -p "$FAKEBIN"
printf '#!/bin/sh\nT="%s/documents/Start Dashboard.sh"\ncase "$*" in *"$T") echo "0000  $*"; exit 0 ;; esac\nexec /usr/bin/shasum "$@"\n' "$MNT" >"$FAKEBIN/shasum"
chmod +x "$FAKEBIN/shasum"
out=$(PATH="$FAKEBIN:$PATH" sh "$DEPLOY" --kindle "$MNT" 2>&1)
rc=$?
echo "$out" | sed 's/^/  | /'
check "退出码" "$rc" 1
check "点名了出问题的文件" "$(echo "$out" | grep -c '校验失败：documents/Start Dashboard.sh')" 1

echo "== 5 目标不是 Kindle =="
out=$(sh "$DEPLOY" --kindle /tmp 2>&1)
rc=$?
check "退出码" "$rc" 1

echo "== 6 --eject =="
out=$(sh "$DEPLOY" --kindle "$MNT" --eject 2>&1)
rc=$?
check "退出码" "$rc" 0
sleep 1
check "卷已卸载" "$(mount | grep -c "$MNT")" 0

echo "结果：$pass 项通过，$failed 项失败"
[ "$failed" = 0 ] || exit 1
